# Hackathon Rules — Build Requirements

Build a working prototype, not a full product (full version is built at the finale).
Submit three things (live link optional). **One submission only, by 30 Nov, 11:59 pm.**

## 1 · Code on GitHub
They start the app from this code. If it does not start, the build cannot move ahead.

- [ ] GitHub repo is **public**
- [ ] `docker-compose.yml` starts the app with one command
- [ ] App exposed on a port in `docker-compose.yml` (e.g. `ports: - 3000:3000`); that port shows the app, not a default server page
- [ ] App starts and shows its main screen **without any secret keys** (OpenAI, Google, etc.). Keys are not added for you; features needing one may show a "key not set" message
- [ ] If env vars are used, include `.env.example` with placeholder values; app must start **without** a `.env` file
- [ ] ~300+ lines of own code written during the hackathon (starter template with small changes will not pass)

## 2 · Demo video on YouTube
- [ ] Public or unlisted
- [ ] 3 minutes or less
- [ ] Shows the product working

## 3 · Pitch deck (PDF)
Judges read the words, not the pictures — write key points as text. Cover:

- [ ] **Problem and solution:** who has the problem and how the product solves it
- [ ] **Who it is for:** who the users are and how many there could be
- [ ] **What it depends on:** voice tools, AI models, other services used, and what happens if they get costly or stop working
- [ ] **Launch plan:** how to reach first users and grow

## 4 · Live link (optional)
- [ ] A link where anyone can try the product (self-hosted)
- Small bonus if it works; not having one never counts against you
