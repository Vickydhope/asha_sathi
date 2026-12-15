# ASHA Saathi: voice-first ANC home visits for ASHA workers

ASHA workers write each pregnancy (ANC) home visit into a diary, a register, a due list and
sometimes a referral slip, often three to five times by hand. This app lets the ASHA **talk
through the visit while she is in the house**. A real-time voice agent fills in the form as she
speaks, flags danger signs immediately, and produces the paperwork at the end.

> **Run it:** `docker compose up --build`, wait 3–5 minutes on the first run, then open http://localhost:3000.
> No keys needed. See [How to run it](#how-to-run-it).

- **हिंदी, मराठी or English, chosen in Settings** (⚙️ on the start screen). The agent listens and speaks in that language, the whole form is labelled in it (with English alongside for Hindi and Marathi), and mixed speech still works: *"Sunita, 24 saal, aathva mahina, BP 150 by 100"* fills four fields at once.
- **Only the next relevant step** appears on screen. Each step is an A2UI v1.0 surface sent over LiveKit RPC.
- **Tap or type any time.** Voice and touch stay in sync, and the agent never re-asks something already answered.
- **Danger signs come from fixed rules, not the LLM.** For example, high BP plus headache, blurred vision or swelling is flagged as possible pre-eclampsia, with the action "refer to PHC today, call 108".
- **Each Saathi has her own list of women.** After *Start visit* the agent first asks *who* the visit is for. She says a name or taps it, and the form starts prefilled from that woman's record (name, age, month, last BP and Hb), or she adds a new woman. **Starting from a woman's card skips that question:** the visit opens on her prefilled form.
- **Every confirmed visit is saved** (SQLite in a Docker volume). The start screen's **Visits** section has two tabs:
  - **Upcoming:** her due list, one card per woman (from her latest visit), overdue and today first, urgent first on the same day. Each card shows *Today*, *Overdue* or the date, and has a **Start visit** button for that woman.
  - **Recent:** saved visits, newest first. Tap one for its details.
  - Above the tabs, a **Today strip** counts *Due today*, *Overdue* and *Urgent*. Tap a count to filter; an *Urgent only* chip filters either tab.
- **A woman's timeline.** Tap an Upcoming card (or *All her visits* on a visit) for her profile: age, month, ANC check-ups, latest risk, next due date, BP and Hb trend across visits, and every visit on a timeline.
- **"Try saying" card** on the start screen: five sample lines in the chosen language, so a first-time user knows what to say.
- **The ASHA chooses the next visit date.** The rules *suggest* one (today when urgent, 2 days when high risk, 30, 14 or 7 days by month). She taps *Use this date*, picks another, or says one, and she can change it until she confirms. *Confirm & save* stays disabled until a date is chosen.
- **The paperwork is generated:** ANC register entry, diary entry, due-list date, plus a referral slip or ANM alert when there's a risk.
- **Responsive UI:** a live visit record docked beside the form on tablet and desktop, and a collapsible header on phones. It has labels in the visit language, live captions, and light and dark themes.

> Clinical thresholds are prototype values for a demo. Review them against current MoHFW/NHM
> and state protocols before any field use.

**Architecture diagram:** [ASHA Saathi architecture (whiteboard)](https://claude.ai/artifact/36HasfjhxdCQTf9ZMqGftH)

```
 Flutter (web / Android / iOS / macOS)                         Python (LiveKit Agents 1.9)
┌───────────────────────────────────────────┐ audio (WebRTC) ┌────────────────────────────────────┐
│ VoiceStatusBar · CaptionsBar (lk.transcr.)│ ◀────────────▶ │ STT nova-3 multi → LLM → TTS (hi)  │
│                                           │                │   + Silero VAD                     │
│ A2uiSurface "visit_panel"  (live record)  │ RPC a2ui.render│ update_intake_ui(extracted_fields, │
│ A2uiSurface "step_<id>" / "visit_summary" │ ◀──────────────┤                  a2ui_messages)    │
│   ANC catalog: basic + PregnancyMonth-    │ {ok, errors[]} │   → AncVisitState (Pydantic)       │
│   Picker, SymptomChipGroup,               │ ──────────────▶│   → branching · risk · next visit  │
│   AncRecordPanel, VisitSummaryCard        │                │   → A2UI panel + next step         │
│ IntakeBridge ── taps / Continue / Confirm ┼─ RPC a2ui.user_action (+ a2uiRendererDataModel) ─▶│
└───────────────────────────────────────────┘                │   merge → [UI update] into context │
        ▲ GET /api/token                                     └────────────────────────────────────┘
        └──── token_server.py (holds the LiveKit keys; the app never does)
```

## How to run it

**You need:** Docker (Docker Desktop on Mac/Windows), an internet connection, and port 3000 free.
No API keys and no `.env` file are needed.

1. **Clone the repo**
   ```bash
   git clone https://github.com/Vickydhope/asha_sathi.git
   cd asha_sathi
   ```
2. **Start it**
   ```bash
   docker compose up --build
   ```
   The first run takes about **3–5 minutes** (it downloads the base images and installs Python packages).
   Later runs start in seconds.
3. **Open http://localhost:3000** in Chrome or Edge once the build has finished.

**What you will see without keys:** the start screen with two demo ASHAs and their patients. Pressing the
round *Start visit* button shows **"LiveKit key not set"**. That is expected: voice needs a LiveKit key.

**Stop it:** `Ctrl + C`, or `docker compose down` (add `-v` to also delete the saved visits).

### Turn on voice (optional)

```bash
cp .env.example .env     # fill in LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET (and SARVAM_API_KEY)
docker compose up --build
```

Allow microphone access when the browser asks. The mic works on `localhost` without HTTPS.

### Public HTTPS link (optional, for hosting on a server)

The mic only works over HTTPS. On a server with your `.env`, this also starts a free Cloudflare tunnel
(no domain or account needed):

```bash
docker compose --profile public up -d --build
docker compose logs tunnel | grep trycloudflare     # prints https://<random>.trycloudflare.com
```

The link changes whenever the `tunnel` container restarts. Anyone with it uses your LiveKit/Sarvam credits.

### If something goes wrong

| Problem | Fix |
|---|---|
| Page says "connection refused" | The build is still running. Wait until `docker compose` shows all three containers started |
| Port 3000 is already in use | `WEB_PORT=3100 docker compose up --build`, then open http://localhost:3100 |
| A different old app shows on :3000 | Hard-reload with Cmd/Ctrl + Shift + R (an old cached service worker) |

### What runs

| Service | What it does |
|---|---|
| `web` | The app on port **3000** (nginx), forwards `/api/*` to `token` |
| `token` | Gives the app a LiveKit token and serves patients and saved visits |
| `agent` | The voice agent. Without keys it logs "key not set" and waits |

The web app is served from `frontend/build/web`, a prebuilt `flutter build web --release` of `frontend/lib`,
so Docker does not need to download Flutter. To build it from source instead (about 5–10 minutes more), use
`build: { context: ./frontend, dockerfile: Dockerfile.source }` for the `web` service in `docker-compose.yml`.

## Environment variables

All of them live in `.env` (copy `.env.example`). The backend loads it from the repo root.

| Variable | Default | Purpose |
|---|---|---|
| `LIVEKIT_URL` / `LIVEKIT_API_KEY` / `LIVEKIT_API_SECRET` | – | LiveKit Cloud project (required for voice) |
| `SARVAM_API_KEY` | – | **Recommended.** Native Indian voice: Sarvam Saaras STT (`codemix`, built for Hinglish) and Bulbul v3 TTS (voice `ishita`). Without it, the LiveKit Inference models below are used |
| `SARVAM_SPEAKER` / `SARVAM_PACE` | `ishita` / `1.0` | Bulbul voice (female v3 voices include ishita, ritu, pooja, simran, kavya, shreya, priya, neha) and speed. The voice speaks the visit's language (`hi-IN`, `mr-IN` or `en-IN`) |
| `DEFAULT_LANGUAGE` | `hi` | Fallback visit language (`hi`, `mr`, `en`) when a manually created token has no `language` attribute |
| `SARVAM_STT_MODEL` / `SARVAM_TTS_MODEL` | `saaras:v3` / `bulbul:v3` | Sarvam model ids for speech-to-text and voice |
| `VOICE_PROVIDER` | `auto` | `auto` (or `sarvam`) = Sarvam when its key is set; `livekit` = always use LiveKit Inference. The app's Settings can override this per device (see [Voice](#voice-sarvam-and-livekit)) |
| `ENDPOINTING_MIN_DELAY` | `0.8` | Seconds of silence before her turn ends. Raise it if the agent cuts her off |
| `STT_MODEL` / `STT_LANGUAGE` | `deepgram/nova-3` / empty | Fallback speech-to-text. Empty = recognise in the visit language (`hi`, `mr`, `en`). `multi` handles Hindi-English code-switching but not Marathi |
| `LLM_MODEL` | `openai/gpt-4.1-mini` | Extraction and conversation (LiveKit Inference id) |
| `TTS_MODEL` / `TTS_VOICE` | `inworld/inworld-tts-2` / `Ashley` | Fallback voice: a warm, natural female voice that speaks Hindi and Marathi too (LiveKit Inference) |
| `VAD_ACTIVATION_THRESHOLD` / `VAD_MIN_SILENCE_DURATION` | `0.5` / `0.6` | Silero VAD (raise the silence duration for slower speakers) |
| `TOKEN_PORT` / `WEB_PORT` | `8000` / `3000` | Ports |

Only the three LiveKit keys are required: the LLM, and the fallback speech-to-text and voice, run
through **LiveKit Inference**, billed to your LiveKit Cloud project. `SARVAM_API_KEY` is optional and
adds the more natural Indian voice. Flutter build-time options (`--dart-define`): `TOKEN_ENDPOINT` (default
`/api/token`), and `LIVEKIT_URL` / `LIVEKIT_TOKEN` to prefill *Settings → Connect manually*.

| `DB_PATH` / `SEED_DEMO` / `DEFAULT_ASHA` | `saathi.db` (Docker: `/data/saathi.db`) / `true` / first ASHA | SQLite file for patients and visits. Seed 2 demo ASHAs × 6 women. ASHA used when a token has none |

Data lives in the `saathi-data` Docker volume, so it survives restarts and rebuilds. `docker compose down -v` wipes it.

## Local development (without Docker)

Prerequisites: Python 3.12+, [uv](https://docs.astral.sh/uv/), and Flutter 3.50+.

```bash
cp .env.example .env                                   # fill in LiveKit keys
cd backend && uv sync && uv run python agent.py dev    # terminal 1: voice agent
cd backend && uv run python token_server.py            # terminal 2: token server
cd frontend && flutter pub get && \
  flutter run -d chrome --dart-define=TOKEN_ENDPOINT=http://localhost:8000/api/token   # terminal 3
```

**Manual connect** (no token server). The visit language normally travels in the token as a
`language` participant attribute; a manual token without it uses `DEFAULT_LANGUAGE`.
`lk token create --join --room anc-test --identity asha --valid-for 24h`. Then paste the URL
and token into *Settings → Connect manually*.

## How it works

### Visit flow and branching (`backend/anc_state.py`)

| Step | Fields | Shown when |
|---|---|---|
| माँ की जानकारी · Mother | name, age, pregnancy month (1–9 picker), ANC check-ups so far | always |
| जाँच · Vitals | BP systolic and diastolic, Hb, weight | always |
| खतरे के संकेत · Danger signs | 10 signs as chips. "None" is a valid answer | always. If BP ≥ 140/90, a prompt to ask about headache, blurred vision and swelling |
| दवाइयाँ और टीके · Medicines | IFA, calcium, Td doses | calcium only from month 4. A low-Hb prompt if Hb < 11 |
| प्रसव की तैयारी · Birth plan | delivery place, transport | only from month 7 |
| पुष्टि · Review | `VisitSummaryCard` → Confirm & save | when nothing is missing |

`None` means "not asked yet" and `[]` means "asked, none". Values are validated one field at a
time (for example, month 11 or Hb 40 are rejected and returned to the LLM).

**Risk** (`AncVisitState.risk()`, fixed rules) uses three levels:

- **Urgent:** BP ≥ 160/110; BP ≥ 140/90 with headache, blurred vision or swelling; Hb < 7; or bleeding, convulsions, reduced baby movement, leaking water, or severe abdominal pain. The next visit is today, and a referral slip is generated.
- **High:** BP ≥ 140/90; Hb < 11; fever or breathlessness; or age under 18 or over 35. The next visit is in 2 days, with an ANM alert.
- **Normal:** the next visit is in 30 days, or 14 days from month 7, or 7 days in month 9.

### Patients and saved visits (`backend/store.py`, `backend/token_server.py`)

**Tables:**
- `ashas`
- `patients`: each row belongs to one ASHA. It stores the month recorded and the date it was recorded, so the current month is estimated as time passes.
- `visits`: the full record as JSON, plus risk and next visit date.

**Visit flow:**
1. **Choose a patient.** Started from a woman's card, the token carries `patient_id` and the agent opens on her form (it checks she is on that ASHA's list). Otherwise the agent gets her list (in its instructions and on screen as `PatientPicker`) and calls `choose_patient(patient_id | new_patient)`. A tap sends `select_patient` with its context bound to `/selected_patient`.
2. **Visit.** As before.
3. **Save.** This happens once, on confirm. A new woman is added to that ASHA's list.

**API:**
- `GET /api/token?lang=&asha=[&voice=sarvam|livekit&speaker=&pace=&stt=multi]`: the ASHA id and the optional voice settings travel as token attributes. Voice values are checked against fixed lists (`pace` 0.5–2.0); anything else gets a 400 with the reason
- `GET /api/token?…&patient=<id>`: start the visit for one woman. She must be on that ASHA's list, else 400
- `GET /api/ashas`
- `GET /api/visits?asha=[&limit=20]`: recent visits, newest first
- `GET /api/upcoming?asha=[&limit=50]`: her due list, each woman's latest visit by next-visit date (overdue first, then urgent before high before normal)
- `GET /api/patients/{id}`: one woman and all her visits (full records), newest first; 404 if unknown
- `GET /api/visits/{id}`

"Her latest visit" breaks ties on the save time (stored to the second) by insert order, so two visits saved in the same second still resolve to the newer one.

### Ending a visit (cost safeguards)

Speech-to-text is billed for every second the mic is connected, silence included, so no visit stays open by accident:

| When | What happens |
|---|---|
| The visit is **confirmed and saved** | Saathi says it's saved and asks: **another woman's visit, or finish?** (spoken, plus two buttons) |
| She says or taps **another visit** | The same session continues with the patient list, including anyone just added |
| She says or taps **finish**, or there's **no answer for `AFTER_SAVE_SECONDS` (30, counted down on the Finish button)** | A short goodbye, then the agent deletes the room. The app returns to the start screen showing *"Visit saved ✓"* with Recent visits refreshed |
| **No speech or taps** for `IDLE_MINUTES` (3) | Saathi says she's ending the visit. Ends without saving (only confirmed visits are saved) |
| The visit lasts longer than `MAX_VISIT_MINUTES` (20) | Ends without saving |
| The app or tab is **hidden for 60 s** | The app ends the visit. A quick switch to another app doesn't |
| The tab is closed | The agent session closes with the room |
| The voice provider fails (for example, credits exhausted) | The app shows a 12-second banner with the reason instead of going quiet |

**Text-to-speech is the biggest cost** (in testing it was about 90% of Sarvam spend, billed per character), so Saathi speaks briefly:
- Replies stay under about 80 characters.
- Taps get a one-word acknowledgement ("ठीक है") plus the next question, with no read-back.
- Risk is spoken as a 2–3 word cause plus the action (*"BP और सिरदर्द: आज ही PHC रेफ़र करें, 108 बुलाएँ"*); the full reasons stay on screen.
- Saathi is only interrupted when she's actually speaking.

### Voice: Sarvam and LiveKit

| Part | With `SARVAM_API_KEY` | Without it, or provider = LiveKit |
|---|---|---|
| Speech-to-text | Sarvam **Saaras v3** (`codemix` for hi/mr: Devanagari words, English terms like BP and Hb in Latin script) | LiveKit Inference **Deepgram nova-3**, in the visit language; `multi` for Hinglish (no Marathi) |
| Voice | Sarvam **Bulbul v3**, speaker `ishita` by default | LiveKit Inference **Inworld TTS-2**, voice `Ashley` |
| LLM | LiveKit Inference `gpt-4.1-mini` (always) | same |
| Turn detection | Silero VAD, runs locally (always) | same |

- **Automatic fallback.** With a Sarvam key, speech-to-text and voice are each a fallback chain: Sarvam first, then LiveKit Inference. If Sarvam fails mid-visit (an outage, or credits run out), the visit carries on in the LiveKit voice instead of ending. Sarvam isn't retried within a visit.
- **Settings in the app** (⚙️, saved on the device, used from the next visit):
  - *Provider:* Auto (the server's `VOICE_PROVIDER`), Sarvam, or LiveKit Inference.
  - *Sarvam:* speaker (ishita, ritu, pooja, simran, kavya, shreya, priya, neha) and speed (0.5–2.0×).
  - *LiveKit:* Hinglish speech recognition (Deepgram `multi`).
  - *Mute mic while Saathi speaks:* **on by default.** Background noise counts as an interruption, so without this Saathi pauses for about 2 seconds (the agent's false-interruption timeout) when the room is loud. With it on, the app turns the mic off while she speaks and back on as soon as she stops. Her own mute button still wins. Voice can't interrupt Saathi then, but taps can. Applies immediately, even mid-visit.

  The app sends these with the token request; the token server checks them and the agent checks them again, so a hand-made token can't pass anything else through. Anything not set uses `.env`.
- **Which voice is live.** During a visit, a chip at the end of the *Live visit capture* header shows the voice in use, e.g. **Sarvam · ishita** or **LiveKit · Ashley**. If Sarvam fails mid-visit it turns amber: **LiveKit · Ashley (Sarvam unavailable)**, and the agent logs it. The agent publishes this as the `saathi.voice` / `saathi.voice_fallback` participant attributes.
- **Privacy.** Session recording to LiveKit Cloud is switched off (`record=False`; livekit-agents records by default). Saathi stores no audio: speech is streamed to the speech-to-text provider and only the confirmed visit record is saved.
- **Limits and cost.** On LiveKit's free plan, Inference allows 5 concurrent speech-to-text and 5 voice connections, so at most 5 visits at the same time when using the LiveKit voice. Each visit holds one of each. Speech-to-text is billed per connected second and voice per character; see [Ending a visit](#ending-a-visit-cost-safeguards) for the safeguards.

### Agent (`backend/agent.py`)

- **`update_intake_ui(extracted_fields, a2ui_messages="")`** merges the fields the ASHA just spoke, then renders over `perform_rpc("a2ui.render")`. It returns `missing_fields`, `next_step`, `risk`, `risk_changed` and `next_visit`, plus any `validation_errors` and `render_errors`, so the LLM can fix its messages and retry. If the LLM passes custom `a2ui_messages`, they're sent verbatim.
- **`a2ui.user_action` RPC** handles taps on Continue or Confirm. It merges `a2uiRendererDataModel`, taking only the submitted step's fields so untouched widget defaults never count as answers. It then re-renders and adds a `[UI update]` system message to the chat context. The agent interrupts its speech and acknowledges the tap instead of asking again.
- **Instructions:** reply in short Devanagari Hindi with English health words kept as-is, ask one thing at a time, and say the urgent action **first** when risk becomes urgent.

### A2UI surfaces (`backend/a2ui.py`)

| Surface | Lifetime | Root component |
|---|---|---|
| `visit_panel` | the whole visit; data updates only | `AncRecordPanel`: name, age, month and progress bar, risk banner, vitals tiles, danger signs, medicines, delivery place, step progress, next visit |
| `step_<id>` | one per step. Same step: `updateDataModel` only (voice answers appear live). New step: `deleteSurface` → `createSurface` → `updateComponents` | `Card` → `Column` of basic components and ANC widgets |
| `visit_summary` | end of the visit | `VisitSummaryCard`: risk, next visit, generated paperwork, Confirm & save |

### Frontend (`/frontend`)

The frontend uses Clean Architecture, feature first: `core/{di,router,theme,error}` and
`features/intake/{domain,data,presentation}`. The rest of the stack is flutter_bloc, get_it +
injectable, go_router with an `AppRoute` enum, and dio. One light, cream theme. The fonts are bundled
in `frontend/assets/fonts`: Inter for UI text, Plus Jakarta Sans for headings and Noto Sans Devanagari
for Hindi/Marathi. Each weight is its own file, and nothing is fetched at runtime.

- **`data/intake_bridge.dart` (`IntakeBridge`):**
  - Registers `a2ui.render` and passes the messages to `MessageProcessor.processMessagesWithErrors`. It always answers `{"ok", "errors"}`, and also catches thrown `A2uiError`s.
  - Its outbound listener sends each action to `a2ui.user_action` with `a2uiRendererDataModel`.
  - Live captions come from `TranscriptionStreamReceiver` (`lk.transcription`), and agent state from the `lk.agent.state` attribute.
- **`presentation/catalog/anc_catalog.dart`:** one v1.0 catalog (`https://intake.dev/catalogs/anc/v1/catalog.json`) with every basic component plus `PregnancyMonthPicker`, `SymptomChipGroup`, `AncRecordPanel` and `VisitSummaryCard`.
- **`presentation/pages/intake_page.dart`:** the responsive layout.
  - At 900 px and wider, the form sits on the left and the record is docked on the right.
  - Narrower than that, the record becomes a collapsible header with a risk pill.
  - The month picker shows 9 buttons in one row on wide cards, and 3 rows of 3 (one per trimester) on phones.

### Languages (`backend/i18n.py`, `frontend/lib/features/intake/presentation/l10n.dart`)

| | हिंदी | मराठी | English |
|---|---|---|---|
| Speech-to-text (Sarvam Saaras) | `hi-IN`, codemix | `mr-IN`, codemix | `en-IN` |
| Voice (Sarvam Bulbul v3, ishita) | `hi-IN` | `mr-IN` | `en-IN` |
| Agent replies | everyday Hindi | everyday Marathi | simple Indian English |
| Form labels | हिंदी · English | मराठी · English | English |

1. The start screen sends the language chosen in Settings (`?lang=`) to the token server.
2. The token server puts `language` into the participant's attributes.
3. The agent reads it when the visit starts and picks the STT/TTS language, its instructions and the form vocabulary.

Every word the form shows (step titles, field labels, danger signs, risk reasons, generated records)
lives in one Python table, so the three languages can't drift apart. Without a Sarvam key, the
LiveKit Inference fallback handles Hindi and English well, but Marathi recognition is weak.

## Sample visit script (Hindi / Hinglish)

| # | ASHA says / does | Expected result |
|---|---|---|
| 0 | *(Settings → Saathi profile → Sunanda Patil)* | Her list of 6 women (Rampur / Khedgaon) |
| 1 | *(round Start visit button)* | The **patient list** appears and Saathi asks which woman the visit is for |
| 2 | "सुनीता देवी" *(or tap her)* | Her record loads (24 yrs, month 8, 3 ANC check-ups). The **Mother** step is skipped, so **Vitals** is next |
| 3 | "BP 150 by 100, Hb nau point paanch, wazan 54 kilo." | The BP and Hb tiles turn red and the risk is **High** (high BP, anaemia). The **Danger signs** card shows the "BP is high, ask about headache…" prompt |
| 4 | "हाँ, सिरदर्द रहता है।" | The *Severe headache* chip lights up and the risk becomes **Urgent: possible pre-eclampsia**. Saathi says "आज ही PHC रेफ़र करें, 108 बुलाएँ" first |
| 5 | *(tick IFA and calcium, tap Td **2**, tap Continue)* | `a2ui.user_action` → the agent acknowledges the tap and doesn't re-ask |
| 6 | "डिलीवरी PHC रामपुर में, गाड़ी का इंतज़ाम है।" | **Birth plan** step (month ≥ 7) done → **Visit summary** |
| 7 | *(Visit summary)* | Saathi **suggests** "today" (urgent) for the next visit and asks her to choose. *Confirm & save* is disabled |
| 8 | *(tap* **Use this date** *or* **Pick a date***), or say "परसों"* | The date is set and can still be changed |
| 9 | "हाँ, सही है" *or tap* **पुष्टि करें और सेव करें** | *Saved to her record*. The visit appears under **Recent visits**, and tapping it opens the details |

Try **Add new patient** too: the Mother step asks everything, and on confirm she joins that ASHA's list.

Also try month 3: the calcium and birth-plan steps are skipped and the progress list marks them *लागू नहीं* (not applicable).

**Marathi** (pick मराठी in Settings): *"सुनीता देवी, 24 वर्षे, आठवा महिना, तीन तपासण्या झाल्या."* → *"BP 150 बाय 100, Hb साडे नऊ, वजन 54 किलो."* → *"हो, डोकेदुखी आहे."* → urgent: *"आजच PHC/FRU ला रेफर करा, 108 बोलवा"*.

**English**: *"Sunita Devi, 24, eighth month, three check-ups done."* → *"BP 150 by 100, Hb 9.5, weight 54 kilos."* → *"Yes, she has a headache."* → urgent: *"Refer to PHC/FRU today, call 108"*.

## Tests

```bash
cd backend  && uv run python anc_state.py && uv run python a2ui.py   # branching, risk, merge, builder self-checks
cd backend  && uv run python store.py && uv run python test_visit_flow.py  # database, choose patient → confirm → saved once
cd backend  && uv run python export_fixture.py                       # refresh the contract fixture
cd frontend && flutter test
```

`frontend/test/a2ui_contract_test.dart` runs a full visit in each language (every message batch
the Python backend produces) through the real `MessageProcessor` with the ANC catalog. It checks that there are no A2UI
errors, renders each surface at desktop and phone widths, checks the summary's urgent risk and
generated referral slip. It also checks three interactions:
- tapping a month and *Continue* emits `submit_step` with the data model
- tapping a patient emits `select_patient` with her id
- *Confirm* stays disabled until the ASHA picks the next visit date
