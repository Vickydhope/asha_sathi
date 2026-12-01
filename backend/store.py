"""Saathi profiles, patient lists and saved visits in SQLite (standard library only).

One file at DB_PATH, shared by the agent (writes visits) and the API server (reads them).
WAL mode lets both processes use it at once.
"""

from __future__ import annotations

import json
import os
import sqlite3
import uuid
from datetime import date, datetime, timezone
from typing import Any

SCHEMA = """
CREATE TABLE IF NOT EXISTS ashas (
  id TEXT PRIMARY KEY, name TEXT NOT NULL, village TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS patients (
  id TEXT PRIMARY KEY, asha_id TEXT NOT NULL REFERENCES ashas(id),
  name TEXT NOT NULL, age INTEGER, village TEXT NOT NULL DEFAULT '',
  pregnancy_month INTEGER, month_recorded_on TEXT, anc_checkups INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS visits (
  id TEXT PRIMARY KEY, patient_id TEXT NOT NULL REFERENCES patients(id),
  asha_id TEXT NOT NULL REFERENCES ashas(id), lang TEXT NOT NULL, created_at TEXT NOT NULL,
  risk_level TEXT NOT NULL, next_visit TEXT NOT NULL, record_json TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS visits_by_asha ON visits(asha_id, created_at DESC);
CREATE INDEX IF NOT EXISTS patients_by_asha ON patients(asha_id, name);
"""

# Fictional demo data: two ASHAs, each with her own list.
DEMO_ASHAS = [
    ("asha-sunanda", "Sunanda Patil", "Rampur", [
        ("Sunita Devi", 24, "Rampur", 8, 3), ("Rekha Yadav", 19, "Rampur", 5, 2),
        ("Pooja Shinde", 27, "Khedgaon", 3, 1), ("Anjali Pawar", 31, "Rampur", 7, 4),
        ("Kavita Jadhav", 22, "Khedgaon", 6, 2), ("Meera Kale", 36, "Rampur", 9, 5),
    ]),
    ("asha-meena", "Meena Kumari", "Shivpur", [
        ("Lakshmi Gupta", 25, "Shivpur", 4, 1), ("Radha Verma", 21, "Shivpur", 7, 3),
        ("Neha Singh", 28, "Bhavanpur", 2, 0), ("Savita Mishra", 33, "Shivpur", 6, 3),
        ("Priya Sharma", 20, "Bhavanpur", 8, 4), ("Geeta Kumari", 30, "Shivpur", 5, 2),
    ]),
]


def _now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def connect(path: str | None = None) -> sqlite3.Connection:
    path = path or os.getenv("DB_PATH", "saathi.db")
    if os.path.dirname(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
    db = sqlite3.connect(path, timeout=10)
    db.row_factory = sqlite3.Row
    db.execute("PRAGMA journal_mode=WAL")
    db.execute("PRAGMA foreign_keys=ON")
    db.executescript(SCHEMA)
    if os.getenv("SEED_DEMO", "true").lower() != "false" and not db.execute("SELECT 1 FROM ashas").fetchone():
        seed(db)
    return db


def seed(db: sqlite3.Connection) -> None:
    today = date.today().isoformat()
    with db:
        for aid, name, village, patients in DEMO_ASHAS:
            db.execute("INSERT INTO ashas VALUES (?, ?, ?)", (aid, name, village))
            for pname, age, pvillage, month, checkups in patients:
                db.execute(
                    "INSERT INTO patients VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    (f"p-{uuid.uuid4().hex[:8]}", aid, pname, age, pvillage, month, today, checkups, _now()))


# ---- reads -------------------------------------------------------------------------------

def list_ashas(db: sqlite3.Connection) -> list[dict[str, Any]]:
    return [dict(r) for r in db.execute("SELECT id, name, village FROM ashas ORDER BY name")]


def get_asha(db: sqlite3.Connection, asha_id: str) -> dict[str, Any] | None:
    r = db.execute("SELECT id, name, village FROM ashas WHERE id = ?", (asha_id,)).fetchone()
    return dict(r) if r else None


def current_month(patient: dict[str, Any], today: date | None = None) -> int | None:
    """Month recorded at the last visit + whole months since, capped at 9."""
    month, on = patient.get("pregnancy_month"), patient.get("month_recorded_on")
    if not month or not on:
        return month
    today = today or date.today()
    recorded = date.fromisoformat(on)
    elapsed = (today.year - recorded.year) * 12 + today.month - recorded.month - (today.day < recorded.day)
    return max(1, min(9, month + max(0, elapsed)))


def list_patients(db: sqlite3.Connection, asha_id: str) -> list[dict[str, Any]]:
    """Her list, each with current month and last visit's risk/date."""
    rows = db.execute(
        """SELECT p.*, v.created_at AS last_visit_at, v.risk_level AS last_risk
           FROM patients p LEFT JOIN visits v ON v.id = (
             SELECT id FROM visits WHERE patient_id = p.id ORDER BY created_at DESC, rowid DESC LIMIT 1)
           WHERE p.asha_id = ? ORDER BY p.name""", (asha_id,))
    out = []
    for r in rows:
        p = dict(r)
        p["current_month"] = current_month(p)
        out.append(p)
    return out


def get_patient(db: sqlite3.Connection, patient_id: str) -> dict[str, Any] | None:
    r = db.execute("SELECT * FROM patients WHERE id = ?", (patient_id,)).fetchone()
    if not r:
        return None
    p = dict(r)
    p["current_month"] = current_month(p)
    return p


def last_visit(db: sqlite3.Connection, patient_id: str) -> dict[str, Any] | None:
    r = db.execute("SELECT * FROM visits WHERE patient_id = ? ORDER BY created_at DESC, rowid DESC LIMIT 1",
                   (patient_id,)).fetchone()
    return _visit(r) if r else None


def recent_visits(db: sqlite3.Connection, asha_id: str, limit: int = 20) -> list[dict[str, Any]]:
    rows = db.execute(
        """SELECT v.id, v.patient_id, p.name AS patient_name, p.village, v.created_at, v.risk_level,
                  v.next_visit, v.lang, json_extract(v.record_json, '$.state.pregnancy_month') AS month
           FROM visits v JOIN patients p ON p.id = v.patient_id
           WHERE v.asha_id = ? ORDER BY v.created_at DESC LIMIT ?""", (asha_id, limit))
    return [dict(r) for r in rows]


def upcoming_visits(db: sqlite3.Connection, asha_id: str, limit: int = 50) -> list[dict[str, Any]]:
    """Her due list: each woman's latest visit and the next-visit date it set, soonest (and overdue)
    first, urgent before high before normal on the same day. Same shape as recent_visits."""
    rows = db.execute(
        """SELECT v.id, v.patient_id, p.name AS patient_name, p.village, v.created_at, v.risk_level,
                  v.next_visit, v.lang, json_extract(v.record_json, '$.state.pregnancy_month') AS month
           FROM visits v JOIN patients p ON p.id = v.patient_id
           WHERE v.asha_id = ? AND v.id = (
             SELECT id FROM visits WHERE patient_id = v.patient_id ORDER BY created_at DESC, rowid DESC LIMIT 1)
           ORDER BY v.next_visit,
                    CASE v.risk_level WHEN 'urgent' THEN 0 WHEN 'high' THEN 1 ELSE 2 END
           LIMIT ?""", (asha_id, limit))
    return [dict(r) for r in rows]


def patient_history(db: sqlite3.Connection, patient_id: str) -> dict[str, Any] | None:
    """One woman and all her visits (full records), newest first."""
    patient = get_patient(db, patient_id)
    if not patient:
        return None
    rows = db.execute(
        "SELECT v.*, p.name AS patient_name, p.village FROM visits v JOIN patients p ON p.id = v.patient_id "
        "WHERE v.patient_id = ? ORDER BY v.created_at DESC, v.rowid DESC", (patient_id,))
    return {"patient": patient, "visits": [_visit(r) for r in rows]}


def get_visit(db: sqlite3.Connection, visit_id: str) -> dict[str, Any] | None:
    r = db.execute(
        "SELECT v.*, p.name AS patient_name, p.village FROM visits v JOIN patients p ON p.id = v.patient_id "
        "WHERE v.id = ?", (visit_id,)).fetchone()
    return _visit(r) if r else None


def _visit(r: sqlite3.Row) -> dict[str, Any]:
    v = dict(r)
    v["record"] = json.loads(v.pop("record_json"))
    return v


# ---- writes ------------------------------------------------------------------------------

def add_patient(db: sqlite3.Connection, asha_id: str, name: str, age: int | None, village: str = "",
                pregnancy_month: int | None = None, anc_checkups: int = 0) -> str:
    pid = f"p-{uuid.uuid4().hex[:8]}"
    with db:
        db.execute("INSERT INTO patients VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                   (pid, asha_id, name, age, village, pregnancy_month, date.today().isoformat(),
                    anc_checkups or 0, _now()))
    return pid


def save_visit(db: sqlite3.Connection, asha_id: str, patient_id: str, lang: str, state: dict[str, Any],
               risk: dict[str, Any], next_visit: date, records: list[str]) -> str:
    """Store one confirmed visit and refresh the patient's month, age and check-up count."""
    vid = f"v-{uuid.uuid4().hex[:10]}"
    record = {"state": state, "risk": risk, "records": records}
    with db:
        db.execute("INSERT INTO visits VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                   (vid, patient_id, asha_id, lang, _now(), risk.get("level", "normal"),
                    next_visit.isoformat(), json.dumps(record, ensure_ascii=False)))
        db.execute(
            """UPDATE patients SET pregnancy_month = COALESCE(?, pregnancy_month),
                 month_recorded_on = ?, age = COALESCE(?, age),
                 anc_checkups = MAX(anc_checkups, COALESCE(?, 0)) WHERE id = ?""",
            (state.get("pregnancy_month"), date.today().isoformat(), state.get("age"),
             state.get("anc_checkups_done"), patient_id))
    return vid


if __name__ == "__main__":
    import tempfile

    with tempfile.TemporaryDirectory() as d:
        db = connect(os.path.join(d, "t.db"))
        ashas = list_ashas(db)
        assert [a["id"] for a in ashas] == ["asha-meena", "asha-sunanda"]
        pts = list_patients(db, "asha-sunanda")
        assert len(pts) == 6 and all(p["asha_id"] == "asha-sunanda" for p in pts)
        # Each ASHA has her own list.
        assert not ({p["id"] for p in pts} & {p["id"] for p in list_patients(db, "asha-meena")})
        # Month estimate moves forward and caps at 9.
        p = {"pregnancy_month": 5, "month_recorded_on": "2026-01-10"}
        assert current_month(p, date(2026, 3, 15)) == 7 and current_month(p, date(2027, 1, 1)) == 9
        assert current_month(p, date(2026, 2, 5)) == 5  # not a whole month yet
        # New patient + confirmed visit.
        pid = add_patient(db, "asha-sunanda", "Asha Test", 23, "Rampur", 4)
        vid = save_visit(db, "asha-sunanda", pid, "hi",
                         {"woman_name": "Asha Test", "age": 23, "pregnancy_month": 5, "anc_checkups_done": 2},
                         {"level": "high", "reasons": ["x"]}, date(2026, 12, 1), ["ANC register entry"])
        recent = recent_visits(db, "asha-sunanda")
        assert recent[0]["id"] == vid and recent[0]["patient_name"] == "Asha Test" and recent[0]["month"] == 5
        assert recent_visits(db, "asha-meena") == []
        p2 = get_patient(db, pid)
        assert p2["pregnancy_month"] == 5 and p2["anc_checkups"] == 2
        assert get_visit(db, vid)["record"]["risk"]["level"] == "high"
        assert last_visit(db, pid)["id"] == vid
        assert next(x for x in list_patients(db, "asha-sunanda") if x["id"] == pid)["last_risk"] == "high"
        # Upcoming: one row per woman (her latest visit), soonest first, urgent first on the same day.
        pid2 = add_patient(db, "asha-sunanda", "Bina Test", 30, "Rampur", 8)
        save_visit(db, "asha-sunanda", pid2, "hi", {"pregnancy_month": 8}, {"level": "normal"},
                   date(2026, 12, 5), [])
        vid3 = save_visit(db, "asha-sunanda", pid2, "hi", {"pregnancy_month": 8}, {"level": "urgent"},
                          date(2026, 12, 1), [])  # a later visit for the same woman replaces the first
        up = upcoming_visits(db, "asha-sunanda")
        assert [u["id"] for u in up] == [vid3, vid], up  # same day: urgent (Bina) before high (Asha)
        assert upcoming_visits(db, "asha-meena") == []
        # Her history: all her visits, newest first, with the full record.
        hist = patient_history(db, pid2)
        assert hist["patient"]["name"] == "Bina Test" and [v["id"] for v in hist["visits"]][0] == vid3
        assert len(hist["visits"]) == 2 and hist["visits"][0]["record"]["risk"]["level"] == "urgent"
        assert patient_history(db, "p-missing") is None
        # Re-opening does not re-seed.
        db.close()
        assert len(list_ashas(connect(os.path.join(d, "t.db")))) == 2
    print("store OK")
