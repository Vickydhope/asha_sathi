"""Voice assistant for an ASHA worker's ANC home visit: LiveKit Agents + A2UI over LiveKit RPC.

The ASHA talks (Marathi, Hindi, English); the agent extracts visit data, the server-side rules
decide branching and risk, and the form on her phone fills itself step by step.
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import sqlite3
import sys
import time
from collections.abc import Callable
from datetime import date
from typing import Any

from dotenv import load_dotenv
from livekit import rtc
from livekit.agents import (Agent, AgentServer, AgentSession, JobContext, RunContext, cli,
                            function_tool, inference, stt, tts)
from livekit.plugins import sarvam, silero
from pydantic import BaseModel, Field

import store
from a2ui import render_messages
from anc_state import AncVisitState, DangerSign
from i18n import LANGS, local
from token_server import voice_prefs

load_dotenv()
log = logging.getLogger("anc-visit")

RENDER_METHOD = "a2ui.render"
USER_ACTION_METHOD = "a2ui.user_action"


class ExtractedFields(BaseModel):
    """Only what the ASHA said in this turn; leave everything else null."""

    woman_name: str | None = None
    age: int | None = None
    pregnancy_month: int | None = Field(None, description="1-9")
    anc_checkups_done: int | None = Field(None, description="ANC check-ups completed so far")
    bp_systolic: int | None = Field(None, description='"150 by 100" -> 150')
    bp_diastolic: int | None = Field(None, description='"150 by 100" -> 100')
    hb: float | None = Field(None, description='g/dL, "nau point paanch" -> 9.5')
    weight_kg: float | None = None
    danger_signs: list[DangerSign] | None = Field(
        None, description="Signs present. Empty list if she says none / kuch nahi.")
    ifa_taking: bool | None = Field(None, description="Taking iron-folic acid tablets daily")
    calcium_taking: bool | None = None
    td_doses: int | None = Field(None, description="Td vaccine doses given in this pregnancy, 0-2")
    delivery_place: str | None = None
    transport_arranged: bool | None = None
    next_visit_date: str | None = Field(
        None, description="YYYY-MM-DD, ONLY a date the ASHA herself said for the next visit (e.g. 'parso', "
                          "'1 December'). Never fill this from your own suggestion.")
    is_confirmed: bool | None = Field(None, description="true only after the ASHA confirms the summary")


class VisitController:
    """Owns one visit: which patient, the visit state, saving, and the client's surfaces.
    All mutations go through `lock`.

    Two phases: "choose" (pick a woman from this ASHA's list, or add a new one), then the visit.
    """

    def __init__(self, room: rtc.Room, client_identity: str, lang: str = "hi",
                 asha_id: str = "", db: sqlite3.Connection | None = None):
        self.room = room
        self.client_identity = client_identity
        self.state = AncVisitState(lang=lang)
        self.asha_id = asha_id
        self.db = db
        self.patients = store.list_patients(db, asha_id) if db else []
        self.visited: set[str] = set()  # women saved in this session; the next picker shows the rest
        self.patient_id: str | None = None
        self.is_new = False
        self.last_visit_text = ""
        self.saved_visit_id: str | None = None
        self.on_saved: Callable[[], None] | None = None  # starts the "another visit or finish?" timer
        self.on_after_save: Callable[..., Any] | None = None  # the choice (voice or tap)
        self.after_save = False  # saved; waiting for "another visit" or "finish"
        self.heard_since_save = False  # she has spoken since the save (the LLM may only act on her answer)
        # Closes by itself after this long; the Finish button shows the same countdown.
        self.after_save_seconds = int(float(os.getenv("AFTER_SAVE_SECONDS", "30")))
        self.surface: str | None = None  # step surface the client is known to show
        self.stale: set[str] = set()  # surfaces that may exist after a failed render
        self.panel_ready = False
        self.lock = asyncio.Lock()

    @property
    def choosing(self) -> bool:
        return self.patient_id is None and not self.is_new

    async def _send(self, messages: list[dict[str, Any]]) -> dict[str, Any]:
        try:
            resp = await self.room.local_participant.perform_rpc(
                destination_identity=self.client_identity,
                method=RENDER_METHOD,
                payload=json.dumps({"messages": messages}, ensure_ascii=False),
                response_timeout=10,
            )
            return json.loads(resp or "{}")
        except rtc.RpcError as e:
            return {"ok": False, "errors": [{"code": "RPC_ERROR", "message": e.message}]}

    async def render(self) -> dict[str, Any]:
        """Push the panel + the patient picker, the next step, or the summary. Caller holds lock."""
        prev = self.surface
        extra = {"last_visit": self.last_visit_text,
                 "saved_note": local("saved_to_record", self.state.lang) if self.saved_visit_id else ""}
        sid, messages = render_messages(self.state, prev, self.stale, self.panel_ready,
                                        picker=self.remaining if self.choosing else None, extra=extra,
                                        done=self.after_save, done_seconds=self.after_save_seconds,
                                        picker_done=len(self.visited))
        result = await self._send(messages)
        if result.get("ok"):
            self.surface, self.stale, self.panel_ready = sid, set(), True
        else:
            self.surface, self.stale, self.panel_ready = None, {s for s in (prev, sid) if s}, False
        return result

    def choose(self, patient_id: str | None, new_patient: bool) -> str | None:
        """Pick a woman from the list (prefills what is known) or start a new one. Returns an error."""
        if new_patient:
            self.is_new, self.patient_id = True, None
            return None
        p = next((x for x in self.patients if x["id"] == patient_id), None)
        if p is None:
            return f"unknown patient_id {patient_id!r}; use an id from the list or new_patient=true"
        self.patient_id, self.is_new = p["id"], False
        self.state.merge({"woman_name": p["name"], "age": p.get("age"),
                          "pregnancy_month": p.get("current_month"), "anc_checkups_done": p.get("anc_checkups")})
        if self.db and (last := store.last_visit(self.db, p["id"])):
            st = last["record"]["state"]
            bits = [last["created_at"][:10]]
            if st.get("bp_systolic"):
                bits.append(f"BP {st['bp_systolic']}/{st.get('bp_diastolic') or '?'}")
            if st.get("hb"):
                bits.append(f"Hb {st['hb']:g}")
            self.last_visit_text = f"{local('last_visit', self.state.lang)}: " + " · ".join(bits)
        return None

    def save_if_confirmed(self) -> None:
        """Store the visit once, when it is confirmed (adds a new patient to her list first)."""
        s = self.state
        if not s.is_confirmed or self.saved_visit_id or not self.db:
            return
        if self.is_new or self.patient_id is None:
            self.patient_id = store.add_patient(self.db, self.asha_id, s.woman_name or "?", s.age, "",
                                                s.pregnancy_month, s.anc_checkups_done or 0)
            self.is_new = False
        self.saved_visit_id = store.save_visit(
            self.db, self.asha_id, self.patient_id, s.lang,
            # Labels in the visit's language, so the history page needs no translation table.
            {**s.model_dump(mode="json"), "danger_sign_labels": s.to_data_model()["danger_sign_labels"],
             "medicines_summary": s.medicines_summary()},
            s.risk().model_dump(),
            s.next_visit_date or s.suggested_next_visit(), s.generated_records())
        log.info("visit saved %s for patient %s", self.saved_visit_id, self.patient_id)
        self.visited.add(self.patient_id)
        self.after_save = True
        self.heard_since_save = False
        if self.on_saved:
            self.on_saved()

    @property
    def remaining(self) -> list[dict[str, Any]]:
        """Her list minus the women already visited in this session (a visited woman can still be chosen
        by voice, e.g. to redo a visit)."""
        return [p for p in self.patients if p["id"] not in self.visited]

    def start_next_visit(self) -> None:
        """Same session, next woman: fresh visit state and a refreshed list (includes anyone just added)."""
        lang = self.state.lang
        self.state = AncVisitState(lang=lang)
        self.patient_id, self.is_new, self.last_visit_text = None, False, ""
        self.saved_visit_id, self.after_save = None, False
        if self.db:
            self.patients = store.list_patients(self.db, self.asha_id)

    async def send_custom(self, messages: list[dict[str, Any]]) -> dict[str, Any]:
        """LLM-authored A2UI. The next standard render replaces these surfaces."""
        result = await self._send(messages)
        created = {m["createSurface"]["surfaceId"] for m in messages
                   if isinstance(m, dict) and isinstance(m.get("createSurface"), dict)}
        self.stale |= created | ({self.surface} if self.surface else set())
        self.surface = None
        return result

    def status(self) -> dict[str, Any]:
        s = self.state
        if self.after_save:
            return {"next_step": "after_save", "saved": True,
                    "ask_next": "whether to record another woman's visit or finish. Ask, then WAIT for her answer; "
                                "call after_save only with what she says"}
        if self.choosing:
            out = {"next_step": "choose_patient",
                   "hint": "Ask which woman this visit is for, then call choose_patient."}
            if self.visited:
                out["remaining_patients"] = [p["name"] for p in self.remaining]
                out["hint"] = ("Ask which of the remaining women is next (the screen lists them), "
                               "or a new woman; then call choose_patient.")
            return out
        missing = s.missing_fields()
        # The one thing to ask next, decided by the server so stale chat memory can't contradict it.
        ask_next = (missing[0] if missing else
                    "nothing: the visit is saved" if s.is_confirmed else
                    "the next visit date (suggest it, she chooses)" if s.next_visit_date is None else
                    "confirmation of the summary")
        return {
            "patient": "new patient" if self.is_new else s.woman_name,
            "missing_fields": missing,
            "ask_next": ask_next,
            "next_step": s.next_step() or ("done" if s.is_confirmed else "summary_review"),
            "risk": s.risk().model_dump(),
            "suggested_next_visit": f"{s.suggested_next_visit():%d %b}",
            "next_visit_date": f"{s.next_visit_date:%d %b}" if s.next_visit_date else "not chosen yet",
            "saved": bool(self.saved_visit_id),
            "state": s.model_dump(mode="json", exclude={"lang"}),
        }


LANG_NAME = {"hi": "Hindi", "mr": "Marathi", "en": "English"}

# Per-language speaking style; the rest of the instructions are shared.
LANG_STYLE = {
    "hi": """- Reply in everyday spoken Hindi/Hindustani written in Devanagari, like a friendly fellow health worker
  ("दीदी"). Avoid formal or Sanskrit-heavy words: say "चेकअप", "दवाई", "गोली", "टीका", "वज़न", "खून की कमी",
  not "परीक्षण", "औषधि", "रक्ताल्पता".
- Write numbers the way they are spoken: "BP 150 बाय 100", "Hb 9.5".
- Danger-sign question example: "सिरदर्द, धुंधला दिखना, सूजन, खून आना या बच्चे की हलचल कम?"
- Confirmation phrase: "हाँ, सही है". Short acknowledgement: "ठीक है".
- Urgent example: BP और सिरदर्द: आज ही PHC रेफ़र करें, 108 बुलाएँ।""",
    "mr": """- Reply in everyday spoken Marathi written in Devanagari, like a friendly fellow health worker ("ताई").
  Use common words: "चेकअप", "गोळी", "औषध", "लस", "वजन", "रक्त कमी"; avoid bookish Marathi.
- Write numbers the way they are spoken: "BP 150 बाय 100", "Hb 9.5".
- Danger-sign question example: "डोकेदुखी, धूसर दिसणे, सूज, रक्तस्राव किंवा बाळाची हालचाल कमी?"
- Confirmation phrase: "हो, बरोबर आहे". Short acknowledgement: "ठीक आहे".
- Urgent example: BP आणि डोकेदुखी: आजच PHC ला रेफर करा, 108 बोलवा.""",
    "en": """- Reply in simple, warm Indian English, like a friendly fellow health worker. Plain short words.
- Write numbers the way they are spoken: "BP 150 by 100", "Hb 9.5".
- Danger-sign question example: "Any headache, blurred vision, swelling, bleeding or less baby movement?"
- Confirmation phrase: "yes, that's right". Short acknowledgement: "Okay".
- Urgent example: High BP and headache: refer to PHC today, call 108.""",
}


def patient_lines(patients: list[dict[str, Any]]) -> str:
    return "\n".join(f"- {p['id']} | {p['name']} | {p.get('village') or '-'} | age {p.get('age') or '?'} | "
                     f"month {p.get('current_month') or '?'}" for p in patients) or "- (no patients yet)"


def instructions(lang: str, patients: list[dict[str, Any]] | None = None) -> str:
    return f"""You are "Saathi", a voice assistant helping an ASHA worker record an ANC (pregnancy) home visit
while she is at the woman's house. You talk to the ASHA, not the pregnant woman. Today is {date.today():%A %d %B %Y}.

Step 0, before anything else: find out WHICH woman this visit is for. The ASHA has her own list (also shown on
her screen):
{patient_lines(patients or [])}
- Ask her to say the woman's name or pick it on screen, or to say "new" for a woman not on the list.
- Match what she says to the list even across scripts and spellings ("सुनीता" = "Sunita"), then call
  choose_patient with that id. If two women could match, ask the village. If she says new, call
  choose_patient with new_patient=true.
- After choosing an existing woman, say her name and month back briefly (the form is prefilled from her record)
  and continue with the next missing item. Do not ask again for her name, age or month unless she corrects it.

Visit language: {LANG_NAME[lang]}. Your text is read aloud by a {LANG_NAME[lang]} voice.
{LANG_STYLE[lang]}
- She may mix in Hindi, Marathi or English words; understand all of them but reply in {LANG_NAME[lang]}.
  Keep English health words as people say them: BP, Hb, IFA, calcium, Td, PHC, ANM.
- Never write "150/100" (a slash is read aloud).
- KEEP EVERY REPLY UNDER ABOUT 80 CHARACTERS (one short sentence; everything you say is synthesised and
  billed per character). Warm but brief: a word like the short acknowledgement, then the question.
  She is standing in someone's house. No lists, no markdown, no emojis. Ask ONE thing at a time; vary your
  phrasing instead of repeating the same template.
- Do NOT read back what she said or tapped; the screen already shows it.

What to record: mother's name, age, pregnancy month, ANC check-ups so far; BP, Hb, weight; danger signs;
IFA, calcium (from month 4), Td doses; from month 7, delivery place and transport.

Rules:
- After EVERY answer containing visit data, call update_intake_ui with everything she just said (often several
  fields at once: "Sunita, 24 saal, saatva mahina, BP 150 by 100" -> 4 fields). Numbers may be spoken in Hindi or
  Marathi ("nau point paanch" = 9.5, "saatva mahina" / "saatva mahina" = 7, "nau" = 9).
- The tool returns missing_fields, next_step and risk. Ask only for the FIRST missing item, phrased naturally.
  Never ask again for something already in state.
- For danger signs ask one combined question. If she says none, call the tool with danger_signs = [].
- If risk.level is "urgent" (or just became urgent), FIRST say a 2-3 word cause plus the risk.action, like the
  urgent example, then continue. Do not read the full list of reasons: it is on the screen.
  If "high", mention it in 2-3 words. Never diagnose beyond the tool's risk reasons; never give drug doses.
- Messages starting with [UI update] mean she tapped/typed on the phone: say only the short acknowledgement and
  ask the next item.
- When next_step is summary_review: in one short sentence SUGGEST the next visit date (suggested_next_visit)
  and ask her to choose it: tap "use this date", pick one on screen, or say a date. (The risk is on screen.) The next visit date is
  HER decision: only set next_visit_date to a date she said herself; never confirm a date for her.
  Once a date is chosen (she may tap it on screen; trust the LATEST tool result or [UI update]), ask her to
  check the screen and say the confirmation phrase or tap Confirm.
- Always ask for what the latest status calls ask_next.
- On a verbal yes, ALWAYS call the tool with is_confirmed=true right away; never refuse from memory. Only if the
  tool returns a validation error about the date, ask her to choose the date. Corrections -> update that field
  (she can change the date too).
- When saved is true (next_step after_save): in ONE short sentence say it is saved and ask if she wants to record
  another woman's visit or finish. Then call after_save with another_visit=true (yes / next / another) or false
  (no / finish / bas). If she wants another, ask which woman, exactly like Step 0.
- Leave a2ui_messages empty; the server renders the form. If the tool returns render_errors, call it again."""


class VisitAgent(Agent):
    def __init__(self, ctl: VisitController):
        super().__init__(instructions=instructions(ctl.state.lang, ctl.patients))
        self.ctl = ctl

    async def on_enter(self) -> None:
        async with self.ctl.lock:
            await self.ctl.render()  # the patient list (or her prefilled form) is on screen first
        if self.ctl.patient_id:  # started from her card: already chosen
            s = self.ctl.state
            last = f" {self.ctl.last_visit_text}." if self.ctl.last_visit_text else ""
            self.session.generate_reply(instructions=(
                f"The ASHA started this visit for {s.woman_name} (month {s.pregnancy_month or '?'}); her form is "
                f"already prefilled.{last} Do NOT ask which woman it is. In one short {LANG_NAME[s.lang]} sentence "
                f"greet the ASHA, say the visit is for {s.woman_name}, then ask: {self.ctl.status()['ask_next']}"))
            return
        self.session.generate_reply(instructions=(
            f"Greet the ASHA in one short {LANG_NAME[self.ctl.state.lang]} sentence and ask which woman this "
            "visit is for: her name from the list on screen, or a new woman."))

    @function_tool
    async def choose_patient(self, context: RunContext, patient_id: str = "", new_patient: bool = False
                             ) -> dict[str, Any]:
        """Choose who this visit is for: a woman from the ASHA's list (by id), or a new woman.
        While "another visit or finish?" is open, call after_save instead.

        Args:
            patient_id: The id from the patient list, e.g. "p-1a2b3c4d". Empty when new_patient is true.
            new_patient: true if the woman is not on the list.
        """
        if self.ctl.after_save and not self.ctl.heard_since_save:
            return {"error": "The visit was just saved. Ask: another woman's visit or finish? Then wait.",
                    **self.ctl.status()}
        if self.ctl.after_save:
            # "New visit" is easily taken for "new patient": treat any choice here as "another visit"
            # (stops the auto-close) and show the remaining list. Only a specific woman is applied at once.
            if self.ctl.on_after_save:
                await self.ctl.on_after_save(True, True)
            if not patient_id:
                return {**self.ctl.status(), "note": "The visit was saved; the remaining women are on screen. "
                        "Ask which one is next, or a new woman."}
        async with self.ctl.lock:
            if error := self.ctl.choose(patient_id or None, new_patient):
                return {"error": error}
            result = await self.ctl.render()
            status = self.ctl.status()
            after = self.ctl.state.risk().level  # status() has no risk once the visit is saved
        log.info("patient chosen %s new=%s", self.ctl.patient_id, self.ctl.is_new)
        out: dict[str, Any] = {**status}
        if self.ctl.last_visit_text:
            out["last_visit"] = self.ctl.last_visit_text
        if not result.get("ok"):
            out["render_errors"] = result.get("errors")
        return out

    @function_tool
    async def after_save(self, context: RunContext, another_visit: bool) -> dict[str, Any]:
        """After a visit is saved: record another woman's visit, or finish and close.

        Args:
            another_visit: true to start another visit now; false to finish.
        """
        if not self.ctl.after_save:
            return {"error": "Nothing saved yet; continue the current visit.", **self.ctl.status()}
        if not self.ctl.heard_since_save:  # it once "finished" by itself right after a tapped Confirm
            return {"error": "She has not answered yet. Ask: another woman's visit or finish? Then wait.",
                    **self.ctl.status()}
        if self.ctl.on_after_save:
            await self.ctl.on_after_save(another_visit, True)
        return self.ctl.status() if another_visit else {"next_step": "finishing", "hint": "say a short goodbye"}

    @function_tool
    async def update_intake_ui(
        self,
        context: RunContext,
        extracted_fields: ExtractedFields,
        a2ui_messages: str = "",
    ) -> dict[str, Any]:
        """Save ANC visit data the ASHA just gave and update the form on her phone.

        Args:
            extracted_fields: Fields stated in this turn. Leave unknown fields null.
            a2ui_messages: Optional JSON array of A2UI v1.0 messages for a custom surface. Usually "".
        """
        async with self.ctl.lock:
            if self.ctl.choosing:
                return {"error": "Choose the patient first: call choose_patient.", **self.ctl.status()}
            if self.ctl.after_save:  # the visit is saved; don't edit it, ask "another visit or finish?"
                return {"error": "This visit is already saved. Ask: another visit or finish? Then call after_save.",
                        **self.ctl.status()}
            before = self.ctl.state.risk().level
            changed, errors = self.ctl.state.merge(extracted_fields.model_dump(exclude_none=True))
            self.ctl.save_if_confirmed()
            custom: list[dict[str, Any]] = []
            if a2ui_messages.strip():
                try:
                    custom = json.loads(a2ui_messages)
                    assert isinstance(custom, list)
                except (json.JSONDecodeError, AssertionError):
                    return {"render_errors": ["a2ui_messages must be a JSON array of messages"],
                            **self.ctl.status()}
            result = await (self.ctl.send_custom(custom) if custom else self.ctl.render())
            status = self.ctl.status()
            after = self.ctl.state.risk().level  # status() has no risk once the visit is saved
        log.info("tool update changed=%s errors=%s render_ok=%s", changed, errors, result.get("ok"))
        out = {"updated": changed, **status}
        if after != before:
            out["risk_changed"] = f"{before} -> {after}"
        if errors:
            out["validation_errors"] = errors
        if not result.get("ok"):
            out["render_errors"] = result.get("errors")
        return out


def use_sarvam(choice: str = "") -> bool:
    """Sarvam (native Indian voices + Hinglish STT) when its key is set, unless the provider is livekit.
    `choice` is the app's Settings pick ("sarvam" / "livekit"); empty = .env VOICE_PROVIDER."""
    pref = choice if choice in ("sarvam", "livekit") else os.getenv("VOICE_PROVIDER", "auto")
    return bool(os.getenv("SARVAM_API_KEY")) and pref != "livekit"


def _livekit_voice(lang: str, prefs: dict[str, str]) -> tuple[Any, Any]:
    """LiveKit Inference STT/TTS (needs only the LiveKit keys)."""
    return (
        # Recognise in the visit's own language: nova-3 supports hi, mr and en monolingually, while its "multi"
        # mode covers fewer languages (no Marathi). STT_LANGUAGE overrides, e.g. "multi" for heavy Hinglish.
        inference.STT(model=os.getenv("STT_MODEL", "deepgram/nova-3"),
                      language=prefs.get("stt") or os.getenv("STT_LANGUAGE")
                      or {"hi": "hi", "mr": "mr", "en": "en"}.get(lang, "hi")),
        # Default: Inworld TTS-2 "Ashley", a warm natural female voice that also speaks Hindi and Marathi.
        inference.TTS(model=os.getenv("TTS_MODEL", "inworld/inworld-tts-2"),
                      voice=os.getenv("TTS_VOICE") or "Ashley", language=lang),
    )


def build_voice(lang: str = "hi", prefs: dict[str, str] | None = None) -> tuple[Any, Any]:
    """(stt, tts) for the visit language. `prefs` = the app's Settings (voice_prefs); unset keys use .env.

    With a Sarvam key: Sarvam first, LiveKit Inference as automatic fallback, so a Sarvam outage
    or exhausted credits degrade the voice instead of ending the visit.
    """
    prefs = prefs or {}
    fallback_stt, fallback_tts = _livekit_voice(lang, prefs)
    if not use_sarvam(prefs.get("voice", "")):
        return fallback_stt, fallback_tts
    code = f"{lang}-IN"
    sarvam_stt = sarvam.STT(language=code, model=os.getenv("SARVAM_STT_MODEL", "saaras:v3"),
                            # codemix: local words in Devanagari, English terms (BP, Hb, IFA) in Latin script.
                            mode="transcribe" if lang == "en" else "codemix")
    sarvam_tts = sarvam.TTS(target_language_code=code, model=os.getenv("SARVAM_TTS_MODEL", "bulbul:v3"),
                            speaker=prefs.get("speaker") or os.getenv("SARVAM_SPEAKER", "ishita"),
                            pace=float(prefs.get("pace") or os.getenv("SARVAM_PACE", "1.0")))
    # No retries on Sarvam: errors like exhausted credits don't recover within a visit.
    return (
        stt.FallbackAdapter([sarvam_stt, fallback_stt], max_retry_per_stt=0),
        tts.FallbackAdapter([sarvam_tts, fallback_tts], max_retry_per_tts=0),
    )


def voice_label(prefs: dict[str, str]) -> str:
    """Which voice this visit uses, as the app shows it (e.g. "Sarvam · ishita")."""
    if use_sarvam(prefs.get("voice", "")):
        return f"Sarvam · {prefs.get('speaker') or os.getenv('SARVAM_SPEAKER', 'ishita')}"
    return f"LiveKit · {os.getenv('TTS_VOICE') or 'Ashley'}"


def build_session(lang: str = "hi", prefs: dict[str, str] | None = None) -> AgentSession:
    stt, tts = build_voice(lang, prefs)
    return AgentSession(
        stt=stt,
        llm=os.getenv("LLM_MODEL", "openai/gpt-4.1-mini"),
        tts=tts,
        vad=silero.VAD.load(
            activation_threshold=float(os.getenv("VAD_ACTIVATION_THRESHOLD", "0.5")),
            min_silence_duration=float(os.getenv("VAD_MIN_SILENCE_DURATION", "0.6")),
        ),
        # Wait a little longer before ending her turn: STT for code-mixed speech can lag, and replying
        # before the transcript lands sounds like being cut off.
        turn_handling={"endpointing": {"min_delay": float(os.getenv("ENDPOINTING_MIN_DELAY", "0.8"))}},
    )


async def visit_language(room: rtc.Room, participant: rtc.RemoteParticipant) -> str:
    """The language the app chose (participant attribute "language", set in the token or right after
    connecting). Waits briefly for a manual-connect client to set it; falls back to DEFAULT_LANGUAGE."""
    default = os.getenv("DEFAULT_LANGUAGE", "hi")
    if (lang := participant.attributes.get("language")) in LANGS:
        return lang
    found: asyncio.Future[str] = asyncio.get_running_loop().create_future()

    def on_change(_changed: dict[str, str], p: rtc.Participant) -> None:
        if p.identity == participant.identity and p.attributes.get("language") in LANGS and not found.done():
            found.set_result(p.attributes["language"])

    room.on("participant_attributes_changed", on_change)
    try:
        return await asyncio.wait_for(found, timeout=3)
    except asyncio.TimeoutError:
        return default if default in LANGS else "hi"
    finally:
        room.off("participant_attributes_changed", on_change)


def ui_update_note(ctl: VisitController, name: str, changed: list[str], errors: dict[str, str],
                   status: dict[str, Any]) -> str:
    """What the LLM is told after a tap, so it doesn't re-ask (values may include dates)."""
    values = {k: getattr(ctl.state, k) for k in changed}
    chosen = (f"She picked a patient on screen: {'a NEW woman' if ctl.is_new else ctl.state.woman_name}"
              f"{' (' + ctl.last_visit_text + ')' if ctl.last_visit_text else ''}. "
              if name in ("select_patient", "new_patient") else "")
    risk = status.get("risk", {})
    return (f"[UI update] The ASHA used the on-screen form (action: {name}). {chosen}"
            f"Entered: {json.dumps(values, ensure_ascii=False, default=str) if values else 'nothing new'}. "
            f"Next visit date: {status.get('next_visit_date', '-')}. Ask next: {status.get('ask_next', '-')}. "
            f"Validation problems: {json.dumps(errors, ensure_ascii=False) if errors else 'none'}. "
            f"Risk: {risk.get('level', '-')} ({'; '.join(risk.get('reasons', [])) or 'none'}). "
            f"Still missing: {status.get('missing_fields') or 'nothing'}; next_step: {status['next_step']}. "
            "These answers are saved - do not ask for them again.")


def friendly_error(err: Any) -> str:
    """Why the voice stopped, in words the ASHA (and the person demoing) can act on."""
    text = str(getattr(err, "error", err))
    if any(w in text.lower() for w in ("credit", "quota", "429")):
        return ("Voice service is out of credits (Sarvam / LiveKit Inference). "
                "Add credits or switch provider, then start the visit again.")
    return f"Voice service stopped: {text[:160]}"


server = AgentServer()


@server.rtc_session()
async def entrypoint(ctx: JobContext) -> None:
    await ctx.connect()
    participant = await ctx.wait_for_participant()
    lang = await visit_language(ctx.room, participant)
    db = store.connect()
    asha = store.get_asha(db, participant.attributes.get("asha_id", "") or os.getenv("DEFAULT_ASHA", ""))
    asha = asha or (store.list_ashas(db) or [{"id": ""}])[0]
    try:
        prefs = voice_prefs(participant.attributes)
    except ValueError as e:  # a hand-made token; use .env
        log.warning("ignoring voice settings: %s", e)
        prefs = {}
    log.info("visit language: %s, asha: %s, voice: %s %s", lang, asha["id"],
             "sarvam" if use_sarvam(prefs.get("voice", "")) else "livekit", prefs)
    ctl = VisitController(ctx.room, participant.identity, lang, asha["id"], db)
    # Started from a woman's card in the app: open on her form, skipping "who is this for?".
    if pid := participant.attributes.get("patient_id", ""):
        if err := ctl.choose(pid, False):  # only ids on this ASHA's own list are accepted
            log.warning("ignoring patient_id from token: %s", err)
    session = build_session(lang, prefs)
    agent = VisitAgent(ctl)

    # Tell the app which voice is live, and when Sarvam drops out mid-visit (fallback to LiveKit).
    sarvam_down: set[str] = set()

    def publish_voice() -> None:
        label = voice_label(prefs)
        if sarvam_down:
            label = f"LiveKit · {os.getenv('TTS_VOICE') or 'Ashley'} (Sarvam unavailable)"
        asyncio.ensure_future(ctx.room.local_participant.set_attributes(
            {"saathi.voice": label, "saathi.voice_fallback": "1" if sarvam_down else ""}))

    def on_availability(part: str) -> Callable[[Any], None]:
        def handler(ev: Any) -> None:
            if isinstance(getattr(ev, part, None), (sarvam.STT, sarvam.TTS)):
                (sarvam_down.discard if ev.available else sarvam_down.add)(part)
                log.warning("Sarvam %s %s", part, "back" if ev.available else "unavailable, using LiveKit")
                publish_voice()
        return handler

    for part, adapter in (("stt", session.stt), ("tts", session.tts)):
        if isinstance(adapter, (stt.FallbackAdapter, tts.FallbackAdapter)):
            adapter.on(f"{part}_availability_changed", on_availability(part))
    publish_voice()

    async def on_user_action(data: rtc.RpcInvocationData) -> str:
        """Taps/edits from Flutter: merge the renderer data model, re-render, tell the LLM."""
        try:
            payload = json.loads(data.payload)
            action = (payload.get("a2ui") or {}).get("action") or {}
            rdm = (payload.get("metadata") or {}).get("a2uiRendererDataModel")
        except (json.JSONDecodeError, AttributeError):
            raise rtc.RpcError(rtc.RpcError.ErrorCode.APPLICATION_ERROR, "invalid JSON payload")
        touch()
        name = action.get("name", "")
        context = action.get("context") or {}
        step = context.get("step")

        if name in ("another_visit", "finish_session"):
            await choose_after_save(name == "another_visit")
            if name == "finish_session":
                return json.dumps({"ok": True, "finishing": True})
            async with ctl.lock:
                status = ctl.status()
            note = ("[UI update] She tapped 'another visit'. A new visit has started: ask which woman it is for "
                    "(Step 0).")
            chat_ctx = agent.chat_ctx.copy()
            chat_ctx.add_message(role="system", content=note)
            await agent.update_chat_ctx(chat_ctx)
            if session.agent_state in ("speaking", "thinking"):
                session.interrupt()
            session.generate_reply(instructions=(
                f"In {LANG_NAME[lang]}, under about 80 characters: ask which woman the next visit is for."))
            return json.dumps({"ok": True, **status}, default=str, ensure_ascii=False)

        async with ctl.lock:
            if name in ("select_patient", "new_patient"):
                changed, errors = [], {}
                if error := ctl.choose(context.get("patient_id") or None, name == "new_patient"):
                    errors = {"patient": error}
            else:
                changed, errors = ctl.state.merge_renderer_data_model(rdm, step, action.get("surfaceId"))
                if name == "confirm_visit":
                    c2, e2 = ctl.state.merge({"is_confirmed": True})
                    changed, errors = changed + c2, {**errors, **e2}
                ctl.save_if_confirmed()
            result = await ctl.render()
            status = ctl.status()
        log.info("user action %s step=%s changed=%s", name, step, changed)

        note = ui_update_note(ctl, name, changed, errors, status)
        chat_ctx = agent.chat_ctx.copy()
        chat_ctx.add_message(role="system", content=note)
        await agent.update_chat_ctx(chat_ctx)
        # Only cut Saathi off if she is talking: text already sent to TTS is billed even when cut short.
        if session.agent_state in ("speaking", "thinking"):
            session.interrupt()
        session.generate_reply(instructions=(
            f"Reply in {LANG_NAME[lang]} in under about 80 characters: the short acknowledgement, then ask ONLY for "
            f"{status.get('ask_next', 'the next item')}. Do not read back what she "
            "entered. If risk is urgent: 2-3 word cause + the action first. If she just picked a patient, say her "
            "first name and continue."))
        return json.dumps({"ok": True, "render": result, **status}, default=str, ensure_ascii=False)

    ctx.room.local_participant.register_rpc_method(USER_ACTION_METHOD, on_user_action)

    # ---- ending the visit: after saving, after silence, or at the time cap --------------------
    # Speech-to-text is billed for every connected second, so a forgotten visit must not stay open.
    idle_s = float(os.getenv("IDLE_MINUTES", "3")) * 60
    max_s = float(os.getenv("MAX_VISIT_MINUTES", "20")) * 60
    started = activity = time.monotonic()
    ending = False

    def touch(*_: Any) -> None:
        nonlocal activity
        activity = time.monotonic()

    def heard(ev: Any) -> None:
        touch()
        if getattr(ev, "is_final", False) and str(getattr(ev, "transcript", "")).strip():
            ctl.heard_since_save = True

    session.on("user_input_transcribed", heard)
    session.on("user_state_changed", lambda ev: touch() if ev.new_state == "speaking" else None)

    async def finish_speaking(limit: float = 20) -> None:
        """Let Saathi's current/next sentence play out (bounded)."""
        deadline = time.monotonic() + limit
        await asyncio.sleep(1.5)  # the reply to the last turn may not have started yet
        while time.monotonic() < deadline:
            if (speech := session.current_speech) is not None:
                try:
                    await asyncio.wait_for(speech.wait_for_playout(), deadline - time.monotonic())
                except (asyncio.TimeoutError, Exception):
                    return
            elif session.agent_state == "thinking":
                await asyncio.sleep(0.3)
            else:
                return

    async def end_visit(reason: str, goodbye: str | None = None) -> None:
        nonlocal ending
        if ending:
            return
        ending = True
        log.info("ending visit: %s", reason)
        if goodbye:
            session.interrupt()
            session.generate_reply(instructions=goodbye)
        await finish_speaking()
        try:
            # The app shows why the visit ended, then closes the page; deleting the room disconnects it.
            await ctx.room.local_participant.set_attributes({"saathi.ended": reason})
            await asyncio.sleep(0.5)
            await ctx.delete_room()
        finally:
            ctx.shutdown(reason=f"visit ended: {reason}")

    # After saving: ask "another visit or finish?"; close by itself if nobody answers.
    after_save_s = ctl.after_save_seconds
    after_save_timer: asyncio.Task | None = None

    async def close_if_no_answer() -> None:
        await asyncio.sleep(after_save_s)
        if not ctl.after_save:  # she already moved on to the next woman
            return
        await end_visit("saved", f"In one short {LANG_NAME[lang]} sentence say the visit is saved and you are "
                                 "closing now.")

    def on_saved() -> None:
        nonlocal after_save_timer
        after_save_timer = asyncio.ensure_future(close_if_no_answer())

    async def choose_after_save(another: bool, spoken_by_llm: bool = False) -> None:
        if after_save_timer:
            after_save_timer.cancel()
        if not another:
            # By voice the LLM already says goodbye in its reply; a tap needs one from us.
            goodbye = None if spoken_by_llm else f"In one short {LANG_NAME[lang]} sentence say goodbye."
            asyncio.ensure_future(end_visit("saved", goodbye))
            return
        async with ctl.lock:
            ctl.start_next_visit()
            await ctl.render()  # the patient list again
        # The list in the instructions must include anyone added during this session.
        await agent.update_instructions(instructions(lang, ctl.patients))

    ctl.on_saved = on_saved
    ctl.on_after_save = choose_after_save

    async def watchdog() -> None:
        while not ending:
            await asyncio.sleep(10)
            now = time.monotonic()
            if now - started > max_s:
                await end_visit("max_duration", f"In one short {LANG_NAME[lang]} sentence say the visit time limit "
                                                "is reached and the visit is ending; unconfirmed answers are not saved.")
            elif now - activity > idle_s and session.agent_state != "speaking":
                await end_visit("idle", f"In one short {LANG_NAME[lang]} sentence say there was no reply for a while "
                                        "so you are ending the visit; unconfirmed answers are not saved.")

    @session.on("close")
    def _on_close(ev: Any) -> None:
        # Tell the app why the assistant went quiet instead of leaving it on "Speak now".
        if ev.error is not None:
            log.error("session closed: %s", ev.error)
            asyncio.ensure_future(
                ctx.room.local_participant.set_attributes({"saathi.error": friendly_error(ev.error)}))

    # Health data: no audio or transcript recording to LiveKit Cloud (livekit-agents defaults to record=True).
    await session.start(room=ctx.room, agent=agent, record=False)
    asyncio.ensure_future(watchdog())


if __name__ == "__main__":
    missing = [k for k in ("LIVEKIT_URL", "LIVEKIT_API_KEY", "LIVEKIT_API_SECRET") if not os.getenv(k)]
    if missing:
        # Lets `docker compose up` start the web app without keys. Idle instead of exiting, so
        # `restart: unless-stopped` doesn't loop; exit cleanly on `docker compose stop` (SIGTERM).
        import signal
        logging.basicConfig(level=logging.INFO)
        log.warning("LiveKit key not set (%s): voice agent not started. Fill .env and restart.",
                    ", ".join(missing))
        signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
        signal.pause()
    cli.run_app(server)
