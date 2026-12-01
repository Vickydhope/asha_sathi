"""Small API server: LiveKit tokens (so the web app never holds keys) and saved visits.

GET /api/token?lang=hi|mr|en&asha=<id>[&patient=<id>][&voice=sarvam|livekit&speaker=..&pace=..&stt=multi]
    -> {"url", "token"} for a fresh visit room. The token carries the visit language, the ASHA id and the
    optional voice choices (see voice_prefs; unset = .env) as participant attributes; the agent
    auto-dispatches into every room.
    Without LiveKit keys: 503 "key not set".
GET /api/ashas                         -> [{id, name, village}]
GET /api/visits?asha=<id>&limit=20     -> recent visit summaries for that ASHA
GET /api/upcoming?asha=<id>&limit=50   -> her due list: each woman's latest visit, by next-visit date
GET /api/patients/<id>                 -> one woman and all her visits (full records), newest first
GET /api/visits/<id>                   -> one saved visit with its full record
"""

import os
import secrets
from collections.abc import Mapping

from aiohttp import web
from dotenv import load_dotenv
from livekit import api

import store

load_dotenv()
KEYS = ("LIVEKIT_URL", "LIVEKIT_API_KEY", "LIVEKIT_API_SECRET")
CORS = {"Access-Control-Allow-Origin": "*"}  # for `flutter run -d chrome` on another port
LANGS = {"hi", "mr", "en"}
# Sarvam Bulbul v3 female voices offered in Settings.
SPEAKERS = ("ishita", "ritu", "pooja", "simran", "kavya", "shreya", "priya", "neha")


def voice_prefs(q: Mapping[str, str]) -> dict[str, str]:
    """The app's voice choices from Settings, validated; only the ones set. Shared with the agent,
    which reads them back from the participant attributes. Raises ValueError for the app to show."""
    out: dict[str, str] = {}
    if v := q.get("voice", ""):
        if v not in ("sarvam", "livekit"):
            raise ValueError(f"unsupported voice {v!r}; use sarvam or livekit")
        out["voice"] = v
    if sp := q.get("speaker", ""):
        if sp not in SPEAKERS:
            raise ValueError(f"unknown Sarvam speaker {sp!r}")
        out["speaker"] = sp
    if pace := q.get("pace", ""):
        try:
            p = float(pace)
        except ValueError:
            p = 0.0
        if not 0.5 <= p <= 2.0:
            raise ValueError("pace must be between 0.5 and 2.0")
        out["pace"] = f"{p:g}"
    if s := q.get("stt", ""):
        if s != "multi":
            raise ValueError("stt must be 'multi' (Hinglish) or empty")
        out["stt"] = s
    return out
DB = web.AppKey("db", object)


def _json(data: object, status: int = 200) -> web.Response:
    return web.json_response(data, status=status, headers=CORS)


async def token(request: web.Request) -> web.Response:
    missing = [k for k in KEYS if not os.getenv(k)]
    if missing:
        return _json({"error": f"LiveKit key not set: {', '.join(missing)}. Add them to .env and restart."}, 503)
    lang = request.query.get("lang", "hi")
    if lang not in LANGS:
        return _json({"error": f"unsupported lang {lang!r}; use hi, mr or en"}, 400)
    try:
        prefs = voice_prefs(request.query)
    except ValueError as e:
        return _json({"error": str(e)}, 400)
    asha_id = request.query.get("asha", "")
    if asha_id and not store.get_asha(request.app[DB], asha_id):
        return _json({"error": f"unknown ASHA {asha_id!r}; choose your profile in Settings"}, 400)
    # Started from a woman's card: she must be on this ASHA's own list.
    patient_id = request.query.get("patient", "")
    if patient_id:
        p = store.get_patient(request.app[DB], patient_id)
        if not p or p["asha_id"] != asha_id:
            return _json({"error": f"unknown patient {patient_id!r} for this ASHA"}, 400)
    suffix = secrets.token_hex(3)
    jwt = (api.AccessToken(os.environ["LIVEKIT_API_KEY"], os.environ["LIVEKIT_API_SECRET"])
           .with_identity(f"asha-{suffix}")
           .with_name("ASHA")
           # The agent picks STT/TTS/labels from "language" and the patient list from "asha_id".
           .with_attributes({"language": lang, "asha_id": asha_id, **prefs,
                             **({"patient_id": patient_id} if patient_id else {})})
           .with_grants(api.VideoGrants(room_join=True, room=f"visit-{suffix}"))
           .to_jwt())
    return _json({"url": os.environ["LIVEKIT_URL"], "token": jwt})


async def ashas(request: web.Request) -> web.Response:
    return _json(store.list_ashas(request.app[DB]))


def _list_args(request: web.Request, default: int) -> tuple[str, int] | web.Response:
    """(asha_id, limit) for the visit lists, or a 400."""
    asha_id = request.query.get("asha", "")
    if not asha_id:
        return _json({"error": "asha is required"}, 400)
    try:
        limit = int(request.query.get("limit", "") or default)
    except ValueError:
        return _json({"error": "limit must be a number"}, 400)
    return asha_id, max(1, min(100, limit))


async def visits(request: web.Request) -> web.Response:
    args = _list_args(request, 20)
    return args if isinstance(args, web.Response) else _json(store.recent_visits(request.app[DB], *args))


async def upcoming(request: web.Request) -> web.Response:
    """Her due list: each woman's next visit, soonest and overdue first."""
    args = _list_args(request, 50)
    return args if isinstance(args, web.Response) else _json(store.upcoming_visits(request.app[DB], *args))


async def visit(request: web.Request) -> web.Response:
    v = store.get_visit(request.app[DB], request.match_info["id"])
    return _json(v) if v else _json({"error": "visit not found"}, 404)


async def patient(request: web.Request) -> web.Response:
    h = store.patient_history(request.app[DB], request.match_info["id"])
    return _json(h) if h else _json({"error": "patient not found"}, 404)


async def health(_: web.Request) -> web.Response:
    return _json({"ok": True, "keys_set": all(os.getenv(k) for k in KEYS)})


def app(db=None) -> web.Application:
    a = web.Application()
    a[DB] = db or store.connect()
    a.router.add_get("/api/token", token)
    a.router.add_get("/api/ashas", ashas)
    a.router.add_get("/api/visits", visits)
    a.router.add_get("/api/upcoming", upcoming)
    a.router.add_get("/api/patients/{id}", patient)
    a.router.add_get("/api/visits/{id}", visit)
    a.router.add_get("/api/health", health)
    return a


if __name__ == "__main__":
    web.run_app(app(), host="0.0.0.0", port=int(os.getenv("TOKEN_PORT", "8000")))
