# ASHA Saathi: feature set for the finale build

## Context
The hackathon prototype (submitted 30 Nov) proves one loop well: an ANC home visit by voice in
hi/mr/en, fixed-rule danger signs, a patient list per ASHA, saved visits and generated paperwork.
The finale asks for the "full version". You chose three focus areas: **more visit types, a
supervisor view and field reality**. Govt integration (RCH/ABHA) is left out.

The aim is to show that Saathi covers an ASHA's **whole working day**, not one form, and that an
ANM can act on what she records. That story beats adding more depth to ANC.

## Recommended features (in build order)

### P0: must have for the finale
1. **Visit-type engine + PNC/newborn (HBNC) visit**
   - Today `AncVisitState` (`backend/anc_state.py`) holds the steps, `required_fields`, `risk`,
     `suggested_next_visit` and `generated_records`. `a2ui.py` and `agent.py` import it directly.
   - Add `hbnc_state.py` with the same method names (mother: bleeding, fever, breastfeeding;
     baby: weight, temperature, feeding, jaundice, cord, breathing). HBNC schedule: day 3, 7, 14,
     21, 28 and 42 for home births (day 1 too). Fixed danger rules, the same as ANC.
   - Pick the class from a dict `{"anc": AncVisitState, "hbnc": HbncVisitState}` in `agent.py`.
     Use no base class (duck typing). `a2ui.py`'s `_step_body` switches on field type, not on ANC.
   - Labels go in the same `i18n.T` table so the three languages stay in step.
   - Patient lifecycle: when an ANC woman is past month 9 or marked delivered, she moves to the
     HBNC list. Add a `stage` column to `patients` in `store.py`.
2. **"Today" screen (the ASHA's due list)**
   - Start screen: who is due or overdue today across ANC and HBNC, sorted by risk. Built from
     `visits.next_visit_date` + the HBNC day schedule. One endpoint: `GET /api/due?asha=`.
   - Starting a visit from a row skips the "who is this for" step.
3. **ANM supervisor view** (web, in the same Flutter app, own route `AppRoute.supervisor`)
   - A list of her ASHAs → high and urgent women, overdue visits, open referrals.
   - **Referral follow-up loop:** each urgent visit creates a `referrals` row (open → reached PHC
     → closed). The ANM or the ASHA's next visit closes it. This is the "it gets acted on" proof.
   - Read-only otherwise. Add an `anms` table and an `ashas.anm_id` column. Seed 1 ANM over the
     2 demo ASHAs.

### P1: field reality (strong demo value)
4. **Offline capture with sync**
   - Voice needs the network, so offline works as **tap-only form mode**: the same A2UI steps
     render from local rules. Easiest path: port the rules to Dart, or ship the step JSON ahead
     of time.
   - Queue confirmed visits in `shared_preferences` (already a dependency) and POST them when
     online. Add `POST /api/visits` (idempotent by client UUID).
   - Show an offline banner and a "3 visits waiting to sync" chip.
5. **Low-bandwidth voice fallback**: on a poor network, drop to push-to-talk with a shorter
   endpointing delay, and keep captions. Mostly config in `agent.py` (`ENDPOINTING_MIN_DELAY`).
6. **Low-literacy UX pass**: big icon chips for danger signs and newborn signs (pictograms),
   each step read aloud on tap, and Android as the main target (`flutter build apk`).

### P2: only if time remains
7. **Immunisation visit** (a third visit type on the same engine; proves the engine is generic).
8. **Monthly ASHA incentive summary**: count the visits that earn incentives under the NHM norms.
   ASHAs care a lot about this, and it is cheap because the data is already in `visits`.
9. Family planning counselling visit.

## What not to build
- No generic form builder or "visit type DSL". Two to three hand-written state classes are
  simpler and safer for clinical rules.
- No new database. SQLite plus a few tables is enough for the finale.
- No auth system. Keep the ASHA and ANM pickers in Settings, and say in the deck that
  real login comes with the state rollout.

## Critical files
- `backend/anc_state.py`: the pattern to copy for `hbnc_state.py`
- `backend/a2ui.py`: make `_step_body` / `step_components` / `render_messages` take any state
- `backend/agent.py`: lines 74 and 179 build `AncVisitState`; choose the class by visit type
- `backend/store.py`: `patients.stage`, `referrals`, `anms`, due-list query
- `backend/token_server.py`: `/api/due`, `/api/referrals`, `POST /api/visits`, supervisor endpoints
- `backend/i18n.py`: HBNC + supervisor labels in hi/mr/en
- `frontend/lib/features/`: add `today/` and `supervisor/` features next to `intake/`
  (Clean Architecture, Bloc, an `AppRoute` enum entry each)

## Verification
- Backend self-checks, the same style as now: `uv run python hbnc_state.py` (asserts on
  schedule and danger rules), `uv run python store.py`, and extend `test_visit_flow.py` so that
  ANC delivered → HBNC list → urgent newborn → referral opened → closed.
- `export_fixture.py` + `frontend/test/a2ui_contract_test.dart` for the HBNC surfaces in all 3
  languages.
- Manual demo script: ASHA "Today" list → HBNC visit with a newborn danger sign → ANM view
  shows the open referral → mark it reached. Then go offline (DevTools) → tap-only visit →
  back online → it syncs.
