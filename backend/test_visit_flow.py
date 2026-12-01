"""Visit flow without LiveKit: choose patient -> prefill -> confirm -> saved once; new patient is added.

Run: uv run python test_visit_flow.py
"""

import asyncio
import os
import tempfile

os.environ.setdefault("LIVEKIT_API_KEY", "k")
os.environ.setdefault("LIVEKIT_API_SECRET", "s")

import store  # noqa: E402
from agent import VisitController  # noqa: E402


class _Participant:
    sent: list[str] = []

    async def perform_rpc(self, *, destination_identity, method, payload, response_timeout):
        self.sent.append(payload)
        return '{"ok": true, "errors": []}'


class _Room:
    local_participant = _Participant()


async def main() -> None:
    with tempfile.TemporaryDirectory() as d:
        db = store.connect(os.path.join(d, "t.db"))
        ctl = VisitController(_Room(), "client", "hi", "asha-sunanda", db)
        assert ctl.choosing and ctl.status()["next_step"] == "choose_patient"
        await ctl.render()
        assert '"PatientPicker"' in _Participant.sent[-1] and "Sunita Devi" in _Participant.sent[-1]

        # Existing woman: name/age/month/check-ups prefilled, so the visit starts at Vitals.
        sunita = next(p for p in ctl.patients if p["name"] == "Sunita Devi")
        assert ctl.choose("p-nope", False)  # unknown id -> error
        assert ctl.choose(sunita["id"], False) is None
        assert ctl.state.woman_name == "Sunita Devi" and ctl.state.pregnancy_month == sunita["current_month"]
        assert ctl.state.next_step() == "vitals"

        ctl.state.merge({"bp_systolic": 150, "bp_diastolic": 100, "hb": 9.5, "weight_kg": 54, "danger_signs": [],
                         "ifa_taking": True, "calcium_taking": True, "td_doses": 2,
                         "delivery_place": "PHC", "transport_arranged": True, "is_confirmed": True})
        ctl.save_if_confirmed()
        assert store.recent_visits(db, "asha-sunanda") == []  # no date chosen -> not confirmed, not saved
        ctl.state.merge({"next_visit_date": "2099-01-15", "is_confirmed": True})
        ctl.save_if_confirmed()
        ctl.save_if_confirmed()  # idempotent
        recent = store.recent_visits(db, "asha-sunanda")
        assert len(recent) == 1 and recent[0]["patient_name"] == "Sunita Devi" and recent[0]["risk_level"] == "high"
        assert recent[0]["next_visit"] == "2099-01-15"  # her date, not the suggestion
        await ctl.render()
        assert "इस महिला के रिकॉर्ड में सेव हुआ" in _Participant.sent[-1]  # saved note on the summary

        # Regression: a tapped date reaches the LLM (the note used to crash on the date object).
        from agent import ui_update_note
        tap = VisitController(_Room(), "client", "hi", "asha-sunanda", db)
        tap.choose(sunita["id"], False)
        tap.state.merge({"bp_systolic": 120, "bp_diastolic": 80, "hb": 12, "weight_kg": 55, "danger_signs": [],
                         "ifa_taking": True, "calcium_taking": True, "td_doses": 2,
                         "delivery_place": "PHC", "transport_arranged": True})
        assert tap.status()["ask_next"].startswith("the next visit date")
        rdm = {"surfaces": {"visit_panel": {"next_visit_date": ""},
                            "visit_summary": {"next_visit_date": "2099-03-01"}}}
        changed, errors = tap.state.merge_renderer_data_model(rdm, "summary")
        note = ui_update_note(tap, "set_next_visit", changed, errors, tap.status())
        assert "2099-03-01" in note and "confirmation of the summary" in note, note

        # After saving: "another visit or finish?", then a fresh visit in the same session.
        assert ctl.after_save and ctl.status()["next_step"] == "after_save"
        assert any('"another_visit"' in m and '"finish_session"' in m for m in _Participant.sent[-3:])
        # Regression: the confirming tool call itself used to crash (KeyError 'risk') right after the save,
        # and a later call must not edit the saved visit.
        from agent import ExtractedFields, VisitAgent
        tool = VisitAgent(ctl).update_intake_ui
        out = await tool(None, ExtractedFields(**{k: None for k in ExtractedFields.model_fields}))
        assert "already saved" in out["error"] and out["next_step"] == "after_save", out
        fresh = VisitController(_Room(), "client", "en", "asha-sunanda", db)
        fresh.choose(sunita["id"], False)
        fresh.state.merge({"bp_systolic": 120, "bp_diastolic": 80, "hb": 12, "weight_kg": 55, "danger_signs": [],
                           "ifa_taking": True, "calcium_taking": True, "td_doses": 2, "delivery_place": "PHC",
                           "transport_arranged": True, "next_visit_date": "2099-04-01"})
        fields = {k: None for k in ExtractedFields.model_fields} | {"is_confirmed": True}
        out = await VisitAgent(fresh).update_intake_ui(None, ExtractedFields(**fields))
        assert fresh.after_save and out["next_step"] == "after_save" and out["saved"], out

        # Regression: "new visit" heard as choose_patient(new_patient=True) while "another or finish?" was open
        # left the after-save phase running and the auto-close shut the page. Now it means "another visit".
        async def another(go: bool, spoken: bool) -> None:
            assert go
            ctl.start_next_visit()
        ctl.on_after_save = another
        out = await VisitAgent(ctl).choose_patient(None, "", True)
        assert "not answered" in out["error"] or "just saved" in out["error"], out  # she hasn't spoken yet
        out = await VisitAgent(ctl).after_save(None, False)
        assert "not answered" in out["error"] and ctl.after_save, out  # no self-made "finish" after a tap
        ctl.heard_since_save = True  # she said "new visit"
        out = await VisitAgent(ctl).choose_patient(None, "", True)
        assert not ctl.after_save and ctl.choosing and not ctl.is_new, out
        assert out["next_step"] == "choose_patient" and "Sunita Devi" not in out["remaining_patients"], out
        assert ctl.choosing and not ctl.after_save and ctl.saved_visit_id is None
        # The next picker lists only the women not visited yet in this session.
        assert sunita["id"] in ctl.visited and all(p["id"] != sunita["id"] for p in ctl.remaining)
        assert len(ctl.remaining) == len(ctl.patients) - 1
        assert "Sunita Devi" not in ctl.status()["remaining_patients"]
        await ctl.render()
        assert "Sunita Devi" not in _Participant.sent[-1] and "बाकी महिलाएँ · 1 विज़िट पूरी" in _Participant.sent[-1]
        assert ctl.choose(sunita["id"], False) is None  # still choosable by voice (redo a visit)
        ctl.start_next_visit()
        assert ctl.state.woman_name is None and ctl.state.lang == "hi"

        # Next visit for her shows the last visit: the "fresh" one (BP 120/80), saved after the 150/100
        # visit in the same second; ties on created_at go to the later insert.
        again = VisitController(_Room(), "client", "hi", "asha-sunanda", db)
        again.choose(sunita["id"], False)
        assert again.last_visit_text.startswith("पिछली विज़िट") and "BP 120/80" in again.last_visit_text

        # New woman: asked from scratch, added to the ASHA's list on confirm.
        new = VisitController(_Room(), "client", "en", "asha-sunanda", db)
        new.choose(None, True)
        assert not new.choosing and new.state.next_step() == "mother"
        new.state.merge({"woman_name": "Rani Test", "age": 22, "pregnancy_month": 3, "anc_checkups_done": 0,
                         "bp_systolic": 110, "bp_diastolic": 70, "hb": 11.5, "weight_kg": 48, "danger_signs": [],
                         "ifa_taking": True, "td_doses": 1, "next_visit_date": "2099-02-01", "is_confirmed": True})
        new.save_if_confirmed()
        names = [p["name"] for p in store.list_patients(db, "asha-sunanda")]
        assert "Rani Test" in names and len(names) == 7
        new.start_next_visit()
        assert "Rani Test" in [p["name"] for p in new.patients]  # just-added woman is in the next list
        assert "Rani Test" not in [p["name"] for p in store.list_patients(db, "asha-meena")]
    print("visit flow OK")


asyncio.run(main())
