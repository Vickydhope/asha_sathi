"""A2UI v1.0 message builders for the ANC home-visit form."""

from __future__ import annotations

import json
from typing import Any

from anc_state import DANGER_SIGN_CODES, STEPS, AncVisitState
from i18n import bi, local, widget_labels

VERSION = "1.0"
# One catalog = A2UI basic components + ANC widgets (frontend/lib/.../medical_catalog.dart).
CATALOG_ID = "https://intake.dev/catalogs/anc/v1/catalog.json"
PANEL_SURFACE = "visit_panel"  # persistent live record; the app docks it beside the step
SUMMARY_SURFACE = "visit_summary"


def msg(kind: str, body: dict[str, Any]) -> dict[str, Any]:
    return {"version": VERSION, kind: body}


def bind(path: str) -> dict[str, str]:
    return {"@path": path}


def _text(cid: str, text: str, variant: str = "body") -> dict:
    return {"id": cid, "component": "Text", "text": text, "variant": variant}


def _field(cid: str, label: str, path: str, variant: str = "shortText", placeholder: str = "") -> dict:
    c = {"id": cid, "component": "TextField", "label": label, "value": bind(path), "variant": variant}
    if placeholder:
        c["placeholder"] = placeholder
    return c



def _step_body(step: str, s: AncVisitState) -> tuple[list[dict], list[str]]:
    """(all components, top-level child ids) for a step, labelled in the visit language."""
    L = s.lang
    if step == "mother":
        comps = [
            _field("f_name", bi("name", L), "/woman_name"),
            _field("f_age", bi("age", L), "/age", variant="number"),
            {"id": "f_month", "component": "PregnancyMonthPicker", "label": bi("month_q", L),
             "value": bind("/pregnancy_month"), "labels": widget_labels(L)},
            _field("f_checkups", bi("checkups_q", L), "/anc_checkups_done", variant="number"),
        ]
        return comps, [c["id"] for c in comps]
    if step == "vitals":
        # One field per row: bilingual labels stay readable on phones.
        # No example numbers as placeholders: in a clinical form they read like real values.
        comps = [_field("f_sys", bi("bp_sys", L), "/bp_systolic", "number"),
                 _field("f_dia", bi("bp_dia", L), "/bp_diastolic", "number"),
                 _field("f_hb", "Hb (g/dL)", "/hb", "number"),
                 _field("f_wt", bi("weight_kg", L), "/weight_kg", "number")]
        return comps, [c["id"] for c in comps]
    if step == "danger_signs":
        comps = [_text("hint", bi("bp_hint", L))] if s.bp_high() else []
        comps += [
            {"id": "f_signs", "component": "SymptomChipGroup", "label": bi("signs_q", L),
             "options": [{"label": bi(code, L), "value": code} for code in DANGER_SIGN_CODES],
             "value": bind("/danger_signs")},
            _text("none_hint", bi("none_hint", L), "caption"),
        ]
        return comps, [c["id"] for c in comps]
    if step == "medicines":
        comps = [_text("hint", bi("hb_hint", L, hb=f"{s.hb:g}"))] if s.hb is not None and s.hb < 11 else []
        comps.append({"id": "f_ifa", "component": "CheckBox", "label": bi("ifa", L), "value": bind("/ifa_taking")})
        if (s.pregnancy_month or 0) >= 4:
            comps.append({"id": "f_ca", "component": "CheckBox", "label": bi("calcium", L),
                          "value": bind("/calcium_taking")})
        comps.append({"id": "f_td", "component": "ChoicePicker", "label": bi("td", L),
                      "variant": "mutuallyExclusive", "displayStyle": "chips",
                      "options": [{"label": str(n), "value": str(n)} for n in range(3)],
                      "value": bind("/td_doses")})
        return comps, [c["id"] for c in comps]
    if step == "birth_plan":
        comps = [
            _field("f_place", bi("place_q", L), "/delivery_place"),
            {"id": "f_transport", "component": "CheckBox", "label": bi("transport", L),
             "value": bind("/transport_arranged")},
        ]
        return comps, [c["id"] for c in comps]
    raise ValueError(f"unknown step {step}")


def step_components(step: str, s: AncVisitState) -> list[dict]:
    comps, top = _step_body(step, s)
    applicable = [sid for sid, _ in STEPS if s.step_applies(sid)]
    n, total = applicable.index(step) + 1, len(applicable) + 1  # + review
    L = s.lang
    return [
        {"id": "root", "component": "Card", "child": "col"},
        {"id": "col", "component": "Column", "children": ["counter", "title", "say", *top, "continue"]},
        # Self-explanatory header: where she is, what this step is, what to say.
        _text("counter", f"{local('step_n', L, n=n, total=total)} · {local('speak_or_fill', L)}", "caption"),
        _text("title", f"### {local(f'step_{step}', L)}"),
        {"id": "say", "component": "SayHint", "text": local(f"say_{step}", L)},
        *comps,
        {"id": "continue", "component": "Button", "child": "continue_label", "variant": "primary",
         "action": {"event": {"name": "submit_step", "context": {"step": step}}}},
        _text("continue_label", bi("continue", s.lang)),
    ]


def panel_components(lang: str) -> list[dict]:
    return [{
        "id": "root", "component": "AncRecordPanel", "labels": widget_labels(lang),
        "womanName": bind("/woman_name"), "age": bind("/age"), "month": bind("/pregnancy_month"),
        "checkups": bind("/anc_checkups_done"),
        "bpSystolic": bind("/bp_systolic"), "bpDiastolic": bind("/bp_diastolic"),
        "hb": bind("/hb"), "weight": bind("/weight_kg"),
        "dangerSigns": bind("/danger_sign_labels"), "dangerAsked": bind("/danger_asked"),
        "medicines": bind("/medicines_summary"), "deliveryPlace": bind("/delivery_place"),
        "risk": bind("/risk"), "progress": bind("/progress"), "nextVisit": bind("/next_visit"),
        "lastVisit": bind("/last_visit"),
    }]


def summary_components(lang: str) -> list[dict]:
    return [{
        "id": "root", "component": "VisitSummaryCard", "labels": widget_labels(lang),
        "womanName": bind("/woman_name"), "month": bind("/pregnancy_month"),
        "risk": bind("/risk"), "nextVisit": bind("/next_visit"), "records": bind("/records"),
        "confirmed": bind("/is_confirmed"), "savedNote": bind("/saved_note"),
        # The ASHA picks the date herself; the rules only suggest one.
        "nextVisitDate": bind("/next_visit_date"), "suggestedNextVisit": bind("/suggested_next_visit"),
        "dateAction": {"event": {"name": "set_next_visit", "context": {"step": "summary"}}},
        "action": {"event": {"name": "confirm_visit", "context": {"step": "summary"}}},
    }]


PICKER_SURFACE = "step_patient"


def picker_components(patients: list[dict[str, Any]], lang: str, done: int = 0) -> list[dict]:
    """First phase of a visit: choose a woman from the ASHA's own list, or add a new one.

    done > 0 (visits already saved this session): the list holds only the remaining women.
    """
    def subtitle(p: dict[str, Any]) -> str:
        parts = []
        if p.get("age"):
            parts.append(f"{p['age']} {local('years', lang)}")
        if p.get("current_month"):
            parts.append(f"{local('month', lang)} {p['current_month']}")
        if p.get("village"):
            parts.append(p["village"])
        return " · ".join(parts)

    rows = [{
        "id": p["id"], "name": p["name"], "subtitle": subtitle(p), "risk": p.get("last_risk") or "",
        "lastVisit": (f"{local('last_visit', lang)}: {p['last_visit_at'][:10]}" if p.get("last_visit_at")
                      else local("never_visited", lang)),
    } for p in patients]
    return [
        {"id": "root", "component": "Card", "child": "col"},
        {"id": "col", "component": "Column", "children": ["hint", "title", "say", "picker"]},
        _text("hint", local("pick_hint", lang), "caption"),
        _text("title", f"### {local('pick_remaining', lang)} · {done} {local('visits_done', lang)}" if done
              else f"### {local('pick_title', lang)}"),
        {"id": "say", "component": "SayHint", "text": local("say_pick", lang)},
        {"id": "picker", "component": "PatientPicker", "patients": rows,
         "labels": widget_labels(lang) | ({"no_patients": local("all_visited", lang)} if done else {}),
         "value": bind("/selected_patient"),
         # The picker writes the tapped id to /selected_patient, then runs this action; the context
         # reads that path, so the agent receives which woman was chosen.
         "action": {"event": {"name": "select_patient", "context": {"patient_id": bind("/selected_patient")}}},
         "newAction": {"event": {"name": "new_patient", "context": {}}}},
    ]


DONE_SURFACE = "visit_done"


def done_components(lang: str, seconds: int = 30) -> list[dict]:
    """After saving: record another woman's visit, or finish (closes by itself after a minute)."""
    def button(cid: str, label: str, event: str, variant: str) -> list[dict]:
        return [{"id": cid, "component": "Button", "child": f"{cid}_label", "variant": variant, "weight": 1,
                 "action": {"event": {"name": event, "context": {}}}},
                _text(f"{cid}_label", label)]
    return [
        {"id": "root", "component": "Card", "child": "col"},
        {"id": "col", "component": "Column", "children": ["title", "q", "say", "buttons", "auto"]},
        _text("title", f"### {local('done_title', lang)}"),
        _text("q", local("another_q", lang)),
        {"id": "say", "component": "SayHint", "text": local("say_another", lang)},
        {"id": "buttons", "component": "Row", "children": ["b_another", "b_finish"]},
        *button("b_another", bi("another_yes", lang), "another_visit", "primary"),
        # Counts down to the server's auto-close (same number), so she can see when it will close.
        {"id": "b_finish", "component": "CountdownButton", "label": bi("finish", lang), "seconds": seconds,
         "weight": 1, "action": {"event": {"name": "finish_session", "context": {}}}},
        _text("auto", local("auto_close", lang), "caption"),
    ]


def surface_id(step: str | None) -> str:
    return SUMMARY_SURFACE if step is None else f"step_{step}"


def _create(sid: str, components: list[dict]) -> list[dict]:
    return [
        msg("createSurface", {"surfaceId": sid, "catalogId": CATALOG_ID, "sendDataModel": True}),
        msg("updateComponents", {"surfaceId": sid, "components": components}),
    ]


def render_messages(state: AncVisitState, current_surface: str | None,
                    stale: set[str] | frozenset[str] = frozenset(),
                    panel_ready: bool = False,
                    picker: list[dict[str, Any]] | None = None,
                    extra: dict[str, Any] | None = None,
                    done: bool = False, done_seconds: int = 30,
                    picker_done: int = 0) -> tuple[str, list[dict]]:
    """Messages that bring the client to the visit's current screen.

    picker given: the patient-choice surface. Otherwise the state's next step (or the summary).
    Panel: created once, then data updates only.
    Same surface: data updates only (voice answers appear live).
    New surface: delete old/stale surfaces, create the new one.
    Deleting an unknown surface is a no-op in A2UI, so recreating is idempotent.
    extra: additional data-model values (e.g. last visit, saved note).
    """
    data = {**state.to_data_model(), "selected_patient": "", "last_visit": "", "saved_note": "", **(extra or {})}
    if done:
        sid, components = DONE_SURFACE, done_components(state.lang, done_seconds)
    elif picker is not None:
        sid, components = PICKER_SURFACE, picker_components(picker, state.lang, picker_done)
    else:
        step = state.next_step()
        sid = surface_id(step)
        components = summary_components(state.lang) if step is None else step_components(step, state)
    out: list[dict] = []
    if not panel_ready:
        out += [msg("deleteSurface", {"surfaceId": PANEL_SURFACE}), *_create(PANEL_SURFACE, panel_components(state.lang))]
    out.append(msg("updateDataModel", {"surfaceId": PANEL_SURFACE, "path": "/", "value": data}))
    if sid != current_surface:
        out += [msg("deleteSurface", {"surfaceId": s}) for s in sorted({*stale, current_surface, sid} - {None})]
        out += _create(sid, components)
    out.append(msg("updateDataModel", {"surfaceId": sid, "path": "/", "value": data}))
    return sid, out


if __name__ == "__main__":
    def kinds(ms):
        return [next(k for k in m if k != "version") for m in ms]

    s = AncVisitState()
    sid, m = render_messages(s, None)
    assert sid == "step_mother"
    assert kinds(m) == ["deleteSurface", "createSurface", "updateComponents", "updateDataModel",
                        "deleteSurface", "createSurface", "updateComponents", "updateDataModel"], kinds(m)
    for batch in (m,):
        for x in batch:
            if "updateComponents" in x:
                comps = x["updateComponents"]["components"]
                ids = {c["id"] for c in comps}
                refs = [r for c in comps for r in c.get("children", []) + ([c["child"]] if "child" in c else [])]
                assert all(r in ids for r in refs), refs
    s.merge({"woman_name": "Sunita"})
    _, m2 = render_messages(s, sid, panel_ready=True)
    assert kinds(m2) == ["updateDataModel", "updateDataModel"]  # same step, panel exists
    s.merge({"age": 24, "pregnancy_month": 6, "anc_checkups_done": 2, "bp_systolic": 150, "bp_diastolic": 100})
    sid2, m3 = render_messages(s, sid, panel_ready=True)
    assert sid2 == "step_vitals" and m3[1]["deleteSurface"]["surfaceId"] == "step_mother"
    s.merge({"hb": 9, "weight_kg": 50})
    _, m4 = render_messages(s, sid2, panel_ready=True)
    comps = next(x for x in m4 if "updateComponents" in x)["updateComponents"]["components"]
    assert any(c["id"] == "hint" for c in comps)  # high BP -> pre-eclampsia prompt
    for lang, word in (("mr", "पुढे · Continue"), ("en", "Continue")):
        _, ms = render_messages(AncVisitState(lang=lang), None)
        blob = json.dumps(ms, ensure_ascii=False)
        assert word in blob and ("माँ" not in blob), (lang, "labels must follow the visit language")
    pts = [{"id": "p-1", "name": "Sunita Devi", "age": 24, "current_month": 8, "village": "Rampur",
            "last_visit_at": "2026-11-20T10:00:00+00:00", "last_risk": "high"}]
    sid4, m5 = render_messages(AncVisitState(), None, picker=pts)
    comps = next(x for x in m5 if "updateComponents" in x and x["updateComponents"]["surfaceId"] == sid4)
    picker_c = next(c for c in comps["updateComponents"]["components"] if c["component"] == "PatientPicker")
    assert sid4 == "step_patient" and picker_c["patients"][0]["subtitle"] == "24 साल · महीना 8 · Rampur"
    assert picker_c["action"]["event"]["context"] == {"patient_id": {"@path": "/selected_patient"}}
    sid5, m6 = render_messages(AncVisitState(lang="mr"), "visit_summary", panel_ready=True, done=True)
    comps = next(x for x in m6 if "updateComponents" in x)["updateComponents"]["components"]
    events = [c["action"]["event"]["name"] for c in comps if c["component"] in ("Button", "CountdownButton")]
    assert sid5 == "visit_done" and events == ["another_visit", "finish_session"]
    assert next(c for c in comps if c["component"] == "CountdownButton")["seconds"] == 30
    deleted = [x["deleteSurface"]["surfaceId"] for x in m6 if "deleteSurface" in x]
    assert "visit_summary" in deleted  # summary replaced by the done card
    print("a2ui OK")
