"""Write frontend/test/fixtures/backend_batches.json (the A2UI contract test input)."""

import json
from datetime import date, timedelta
from pathlib import Path

from a2ui import render_messages
from anc_state import AncVisitState
from i18n import LANGS

PICKER_PATIENTS = [
    {"id": "p-sunita", "name": "Sunita Devi", "age": 24, "current_month": 8, "village": "Rampur",
     "last_visit_at": "2026-11-20T10:00:00+00:00", "last_risk": "high"},
    {"id": "p-rekha", "name": "Rekha Yadav", "age": 19, "current_month": 5, "village": "Rampur"},
]

UPDATES = [
    {},
    {"woman_name": "Sunita Devi", "age": 24, "pregnancy_month": 8, "anc_checkups_done": 3},
    {"bp_systolic": 150, "bp_diastolic": 100, "hb": 9.5, "weight_kg": 54},
    {"danger_signs": ["severe_headache"]},
    {"ifa_taking": True, "calcium_taking": True, "td_doses": 2},
    {"delivery_place": "PHC Rampur", "transport_arranged": True},
    {"next_visit_date": (date.today() + timedelta(days=30)).isoformat()},  # the ASHA picks the date
    {"is_confirmed": True},
]

if __name__ == "__main__":
    fixture = {}
    for lang in LANGS:  # one full visit per language, starting with the patient picker
        state = AncVisitState(lang=lang)
        surface, picker = render_messages(state, None, picker=PICKER_PATIENTS)
        batches = [picker]
        for update in UPDATES:
            state.merge(update)
            surface, messages = render_messages(state, surface, panel_ready=True)
            batches.append(messages)
        # After saving: "another visit or finish?"
        surface, messages = render_messages(state, surface, panel_ready=True, done=True)
        batches.append(messages)
        fixture[lang] = batches
    out = Path(__file__).parent.parent / "frontend/test/fixtures/backend_batches.json"
    out.write_text(json.dumps(fixture, indent=1, ensure_ascii=False))
    print(f"wrote {len(UPDATES) + 2} batches x {len(fixture)} languages to {out}")
