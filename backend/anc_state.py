"""ANC (antenatal care) home-visit state: validation, branching, risk and follow-up.

Deterministic on purpose: the LLM only extracts values; these rules decide what to
ask next and how risky the pregnancy looks. Thresholds are prototype values and
must be reviewed against current MoHFW/NHM and state protocols before field use.
"""

from __future__ import annotations

import re
from datetime import date, timedelta
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field, ValidationError, field_validator

from i18n import Lang, bi

# Labels live in i18n.T under the same keys.
DANGER_SIGN_CODES = ["severe_headache", "blurred_vision", "swelling", "bleeding", "convulsions",
                     "reduced_movement", "water_leak", "abdominal_pain", "fever", "breathlessness"]
DangerSign = Literal[
    "severe_headache", "blurred_vision", "swelling", "bleeding", "convulsions",
    "reduced_movement", "water_leak", "abdominal_pain", "fever", "breathlessness",
]
PRE_ECLAMPSIA_SIGNS = {"severe_headache", "blurred_vision", "swelling"}
URGENT_SIGNS = {"bleeding", "convulsions", "reduced_movement", "water_leak", "abdominal_pain"}
NONE_WORDS = {"none", "no", "nahi", "nahin", "नहीं", "कुछ नहीं", "kuch nahi", "n/a",
              "नाही", "काही नाही", "kahi nahi"}

# (step id, fields). A step renders while any of its *required* fields is missing.
# Titles are i18n keys "step_<id>".
STEPS: list[tuple[str, list[str]]] = [
    ("mother", ["woman_name", "age", "pregnancy_month", "anc_checkups_done"]),
    ("vitals", ["bp_systolic", "bp_diastolic", "hb", "weight_kg"]),
    ("danger_signs", ["danger_signs"]),
    ("medicines", ["ifa_taking", "calcium_taking", "td_doses"]),
    ("birth_plan", ["delivery_place", "transport_arranged"]),
]
STEP_FIELDS = dict(STEPS)


class Risk(BaseModel):
    level: Literal["normal", "high", "urgent"] = "normal"
    reasons: list[str] = []
    action: str = ""


class AncVisitState(BaseModel):
    """None = not asked yet. [] = asked, answer was "none"."""

    model_config = ConfigDict(validate_assignment=True)

    lang: Lang = "hi"  # visit language: labels only, never changed by merge()

    woman_name: str | None = None
    age: int | None = Field(None, ge=12, le=55)
    pregnancy_month: int | None = Field(None, ge=1, le=9)
    anc_checkups_done: int | None = Field(None, ge=0, le=12)
    bp_systolic: int | None = Field(None, ge=60, le=250)
    bp_diastolic: int | None = Field(None, ge=30, le=160)
    hb: float | None = Field(None, ge=3, le=20)
    weight_kg: float | None = Field(None, ge=25, le=150)
    danger_signs: list[DangerSign] | None = None
    ifa_taking: bool | None = None
    calcium_taking: bool | None = None  # branch: from month 4
    td_doses: int | None = Field(None, ge=0, le=3)
    delivery_place: str | None = None  # branch: from month 7
    transport_arranged: bool | None = None  # branch: from month 7
    # Chosen by the ASHA herself (tap or her own words). The rules only *suggest* a date.
    next_visit_date: date | None = None
    is_confirmed: bool = False

    # ---- coercion ----------------------------------------------------------
    @field_validator("woman_name", "delivery_place", mode="before")
    @classmethod
    def _text(cls, v: Any) -> Any:
        return (v.strip() or None) if isinstance(v, str) else v

    @field_validator("age", "pregnancy_month", "anc_checkups_done", "bp_systolic",
                     "bp_diastolic", "td_doses", mode="before")
    @classmethod
    def _int(cls, v: Any) -> Any:
        if isinstance(v, list):  # ChoicePicker writes ["2"]
            v = v[0] if v else None
        if isinstance(v, str):
            v = v.strip()
            return round(float(v)) if v else None
        return round(v) if isinstance(v, float) else v

    @field_validator("hb", "weight_kg", mode="before")
    @classmethod
    def _float(cls, v: Any) -> Any:
        if isinstance(v, str):
            v = v.strip()
            return float(v) if v else None
        return v

    @field_validator("next_visit_date", mode="before")
    @classmethod
    def _date(cls, v: Any) -> Any:
        if isinstance(v, str):
            v = v.strip()[:10]  # "2026-12-01" or a date-time from the picker
            return date.fromisoformat(v) if v else None
        return v

    @field_validator("next_visit_date")
    @classmethod
    def _not_past(cls, v: date | None) -> date | None:
        if v is not None and v < date.today():
            raise ValueError("next visit date cannot be in the past")
        return v

    @field_validator("danger_signs", mode="before")
    @classmethod
    def _signs(cls, v: Any) -> Any:
        if isinstance(v, str):
            v = [] if v.strip().lower() in NONE_WORDS else re.split(r"[,;]", v)
        if isinstance(v, list):
            v = [str(s).strip() for s in v if str(s).strip() and str(s).strip().lower() not in NONE_WORDS]
            return list(dict.fromkeys(v))  # de-duplicate, keep order
        return v

    # ---- branching ----------------------------------------------------------
    def required_fields(self) -> list[str]:
        m = self.pregnancy_month or 0
        req = list(STEP_FIELDS["mother"]) + list(STEP_FIELDS["vitals"]) + ["danger_signs", "ifa_taking"]
        if m >= 4:
            req.append("calcium_taking")
        req.append("td_doses")
        if m >= 7:
            req += STEP_FIELDS["birth_plan"]
        return req

    def missing_fields(self) -> list[str]:
        return [f for f in self.required_fields() if getattr(self, f) is None]

    def next_step(self) -> str | None:
        missing = set(self.missing_fields())
        return next((sid for sid, fields in STEPS if missing & set(fields)), None)

    def step_applies(self, step: str) -> bool:
        return bool(set(STEP_FIELDS[step]) & set(self.required_fields()))

    def progress(self) -> list[dict[str, str]]:
        current, missing = self.next_step(), set(self.missing_fields())
        out = []
        for sid, fields in STEPS:
            status = ("skipped" if not self.step_applies(sid)
                      else "current" if sid == current
                      else "todo" if missing & set(fields)
                      else "done")  # steps answered early by voice show as done
            out.append({"id": sid, "title": bi(f"step_{sid}", self.lang), "status": status})
        review = "todo" if current is not None else "done" if self.is_confirmed else "current"
        out.append({"id": "review", "title": bi("step_review", self.lang), "status": review})
        return out

    # ---- clinical rules -------------------------------------------------------
    def bp_high(self) -> bool:
        return (self.bp_systolic or 0) >= 140 or (self.bp_diastolic or 0) >= 90

    def risk(self) -> Risk:
        urgent, high, L = [], [], self.lang
        signs = set(self.danger_signs or [])
        sys_, dia = self.bp_systolic or 0, self.bp_diastolic or 0
        bp = f"{sys_}/{dia}"
        if sys_ >= 160 or dia >= 110:
            urgent.append(bi("r_severe_bp", L, bp=bp))
        elif self.bp_high():
            if signs & PRE_ECLAMPSIA_SIGNS:
                urgent.append(bi("r_preeclampsia", L))
            else:
                high.append(bi("r_high_bp", L, bp=bp))
        if self.hb is not None:
            if self.hb < 7:
                urgent.append(bi("r_severe_anaemia", L, hb=f"{self.hb:g}"))
            elif self.hb < 11:
                high.append(bi("r_anaemia", L, hb=f"{self.hb:g}"))
        urgent += [bi(s, L) for s in sorted(signs & URGENT_SIGNS)]
        high += [bi(s, L) for s in sorted(signs - URGENT_SIGNS - PRE_ECLAMPSIA_SIGNS)]
        if self.age is not None and (self.age < 18 or self.age > 35):
            high.append(bi("r_age", L, age=self.age))
        if urgent:
            return Risk(level="urgent", reasons=urgent + high, action=bi("a_urgent", L))
        if high:
            return Risk(level="high", reasons=high, action=bi("a_high", L))
        return Risk(action=bi("a_normal", L))

    def suggested_next_visit(self, today: date | None = None) -> date:
        """The rules' suggestion; the ASHA decides (next_visit_date)."""
        today = today or date.today()
        level = self.risk().level
        if level == "urgent":
            return today
        if level == "high":
            return today + timedelta(days=2)
        m = self.pregnancy_month or 0
        return today + timedelta(days=7 if m >= 9 else 14 if m >= 7 else 30)

    def generated_records(self) -> list[str]:
        """Paperwork this one spoken visit replaces."""
        L = self.lang
        due = self.next_visit_date or self.suggested_next_visit()
        recs = [bi("rec_register", L), bi("rec_diary", L), bi("rec_due", L, date=f"{due:%d %b}")]
        level = self.risk().level
        if level != "normal":
            recs.append(bi("rec_referral" if level == "urgent" else "rec_anm", L))
        return recs

    # ---- merging ----------------------------------------------------------------
    def merge(self, updates: dict[str, Any]) -> tuple[list[str], dict[str, str]]:
        """Apply updates field-by-field; returns (changed, errors)."""
        changed, errors = [], {}
        # Apply the date before is_confirmed when both arrive in one update.
        for key, value in sorted(updates.items(), key=lambda kv: kv[0] == "is_confirmed"):
            if key not in type(self).model_fields or key == "lang" or value is None:
                continue
            if key == "is_confirmed" and value and self.missing_fields():
                errors[key] = "cannot confirm while required fields are missing"
                continue
            if key == "is_confirmed" and value and self.next_visit_date is None:
                errors[key] = "the ASHA must choose the next visit date first"
                continue
            before = getattr(self, key)
            try:
                setattr(self, key, value)
            except (ValidationError, ValueError) as e:
                errors[key] = (e.errors()[0]["msg"] if isinstance(e, ValidationError) else str(e))
                continue
            if getattr(self, key) != before:
                changed.append(key)
        return changed, errors

    def merge_renderer_data_model(self, rdm: dict[str, Any] | None, step: str | None,
                                  surface_id: str | None = None):
        """Merge `a2uiRendererDataModel` from Flutter, taking only the submitted step's
        fields so untouched widget defaults never count as answers.

        surface_id: the surface the action came from. Only its data model is read, so read-only
        copies on other surfaces (the record panel) can never overwrite what she just tapped.
        """
        allowed = set(STEP_FIELDS.get(step or "", [])) | ({"next_visit_date"} if step == "summary" else set())
        surfaces = (rdm or {}).get("surfaces") or {}
        models = [surfaces[surface_id]] if surface_id in surfaces else list(surfaces.values())
        merged: dict[str, Any] = {}
        for model in models:
            if isinstance(model, dict):
                merged.update({k: v for k, v in model.items() if k in allowed and v != ""})
        return self.merge(merged)

    def to_data_model(self) -> dict[str, Any]:
        def s(v: Any) -> str:
            return "" if v is None else f"{v:g}" if isinstance(v, float) else str(v)
        r = self.risk()
        return {
            "woman_name": self.woman_name or "", "age": s(self.age),
            "pregnancy_month": self.pregnancy_month or 0, "anc_checkups_done": s(self.anc_checkups_done),
            "bp_systolic": s(self.bp_systolic), "bp_diastolic": s(self.bp_diastolic),
            "hb": s(self.hb), "weight_kg": s(self.weight_kg),
            "danger_signs": self.danger_signs or [],
            "danger_sign_labels": [bi(c, self.lang) for c in self.danger_signs or []],
            "danger_asked": self.danger_signs is not None,
            "ifa_taking": bool(self.ifa_taking), "calcium_taking": bool(self.calcium_taking),
            "td_doses": [] if self.td_doses is None else [str(self.td_doses)],
            "delivery_place": self.delivery_place or "", "transport_arranged": bool(self.transport_arranged),
            "is_confirmed": self.is_confirmed,
            "risk": r.model_dump(),
            "next_visit_date": self.next_visit_date.isoformat() if self.next_visit_date else "",
            "suggested_next_visit": self.suggested_next_visit().isoformat(),
            "next_visit": (f"{self.next_visit_date:%d %b %Y}" if self.next_visit_date else
                           f"{bi('suggested', self.lang)}: {self.suggested_next_visit():%d %b %Y}"),
            "progress": self.progress(),
            "records": self.generated_records(),
            "medicines_summary": self.medicines_summary(),
        }

    def medicines_summary(self) -> str:
        parts = []
        if self.ifa_taking is not None:
            parts.append("IFA ✓" if self.ifa_taking else "IFA ✗")
        if self.calcium_taking is not None:
            parts.append("Calcium ✓" if self.calcium_taking else "Calcium ✗")
        if self.td_doses is not None:
            parts.append(f"Td {self.td_doses}")
        return " · ".join(parts)


if __name__ == "__main__":
    s = AncVisitState()
    assert s.next_step() == "mother" and s.risk().level == "normal"
    s.merge({"woman_name": "Sunita", "age": "24", "pregnancy_month": 5, "anc_checkups_done": 2})
    assert "calcium_taking" in s.required_fields() and "delivery_place" not in s.required_fields()
    assert s.next_step() == "vitals"
    _, err = s.merge({"pregnancy_month": 11})
    assert "pregnancy_month" in err and s.pregnancy_month == 5
    s.merge({"bp_systolic": "150", "bp_diastolic": "100", "hb": "9.5", "weight_kg": 52})
    r = s.risk()
    assert r.level == "high" and len(r.reasons) == 2, r
    # High BP + headache escalates to urgent (pre-eclampsia rule).
    s.merge({"danger_signs": ["severe_headache"]})
    assert s.risk().level == "urgent" and s.suggested_next_visit() == date.today()
    # Flutter tap on the medicines step: ChoicePicker list -> int; other steps' fields ignored.
    rdm = {"version": "1.0", "surfaces": {"step_medicines": {
        "ifa_taking": True, "calcium_taking": False, "td_doses": ["1"], "woman_name": "X"}}}
    s.merge_renderer_data_model(rdm, "medicines")
    assert s.td_doses == 1 and s.ifa_taking is True and s.woman_name == "Sunita"
    assert s.missing_fields() == [] and s.next_step() is None
    # Month 8 adds the birth-plan branch.
    s.merge({"pregnancy_month": 8})
    assert s.next_step() == "birth_plan"
    _, err = s.merge({"delivery_place": "PHC Rampur", "transport_arranged": True, "is_confirmed": True})
    assert "is_confirmed" in err and not s.is_confirmed, "the ASHA must choose the date first"
    assert s.to_data_model()["next_visit"].startswith("सुझाव · Suggested: ")
    _, err = s.merge({"next_visit_date": "2020-01-01"})
    assert "next_visit_date" in err and s.next_visit_date is None  # no past dates
    picked = (date.today() + timedelta(days=3)).isoformat()
    s.merge({"next_visit_date": picked + "T00:00:00", "is_confirmed": True})  # picker format, same update
    assert s.is_confirmed and s.next_visit_date.isoformat() == picked
    assert s.is_confirmed and any("Referral" in x for x in s.generated_records())
    assert [p["status"] for p in s.progress()] == ["done"] * 5 + ["done"]
    # "none" answer for danger signs is an answer, not missing.
    u = AncVisitState()
    later = (date.today() + timedelta(days=5)).isoformat()
    stale = {"surfaces": {"visit_summary": {"next_visit_date": later}, "visit_panel": {"next_visit_date": ""}}}
    u.merge_renderer_data_model(stale, "summary", "visit_summary")
    assert u.next_visit_date.isoformat() == later
    t = AncVisitState(danger_signs="kuch nahi")
    assert t.danger_signs == [] and "danger_signs" not in t.missing_fields()
    m = AncVisitState(lang="mr", pregnancy_month=8, bp_systolic=165, bp_diastolic=112)
    assert m.risk().level == "urgent" and m.risk().reasons[0].startswith("खूप जास्त BP 165/112")
    assert m.progress()[0]["title"] == "आईची माहिती · Mother's details"
    e = AncVisitState(lang="en", hb=6.5)
    assert e.risk().reasons == ["Severe anaemia, Hb 6.5"] and e.risk().action.startswith("Refer to PHC")
    m.merge({"lang": "en"})
    assert m.lang == "mr", "merge must not switch language"
    print("anc_state OK")
