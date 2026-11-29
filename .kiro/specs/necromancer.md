# Necromancer — Feature Specification

## 1. Requirements

### Functional requirements

#### FR-1: Shared voice engine
- The app opens a bidirectional Amazon Nova 2.5 Sonic (Bedrock) audio session.
- A `summon(spirit)` call swaps the persona prompt and tool set without dropping the audio connection.
- The transcript and evidence panel update in real time during every turn.
- Each tool result exposes `source`, `content`, and `summary` fields.

#### FR-2: Enron Ghost
- `search_emails(query)` returns ranked email matches from an FTS5 index of the CMU Enron dataset.
- `read_email(message_id)` returns the full headers and body of a specific email.
- `who_wrote_to(person, date_range)` returns all emails sent to or from that person in the range.
- Every spoken claim includes sender, date, and a verbatim quote from the retrieved email.
- If no matching emails are found, the spirit says "The trail goes cold."

#### FR-3: Wayback Medium
- `list_snapshots(url, year)` returns available CDX snapshot records for a URL and year.
- `read_snapshot(url, timestamp)` fetches and returns the text content of a specific snapshot.
- The spirit speaks in character from the archived page content, citing snapshot URL and timestamp.
- At least one curated historical website transformation is available as a demo preset.
- Fetched snapshots are cached locally to survive rate limits and network issues.

#### FR-4: Grid Ghost
- `current_stage()` returns the current load-shedding stage and start time.
- `next_outage(area)` returns the next scheduled outage for a given area code.
- `replay_outage(fixture_id)` returns a pre-recorded outage fixture for demo purposes.
- The Grid Ghost can inject an alert turn into the voice stream without a user prompt.
- All time and stage values are reported verbatim from the data source, never rounded or guessed.

#### FR-5: 2D Mascot
- A white ghost sprite with idle, listening, speaking, summoning, and alert animation states.
- Spirit summons change the costume via a declarative JSON appearance config (no prompt changes).
- Transitions never obscure the evidence panel during active evidence display.
- `prefers-reduced-motion` is respected; surprise sounds are disabled by default.
- At least two spirit appearances swap without reloading the voice session.

#### FR-6: Evidence panel
- A panel adjacent to the transcript always shows the raw source of the last cited claim.
- For emails: displays sender, date, subject, and the quoted passage.
- For snapshots: displays the archived URL, timestamp, and a text excerpt.
- For grid data: displays stage, area, and scheduled time exactly as returned by the tool.

### Non-functional requirements

#### NFR-1: Grounding
No spirit may assert a fact not returned by a tool. Grounding rules are defined in
`.kiro/steering/grounding.md` and enforced by tests.

#### NFR-2: Latency
The spirit acknowledges tool calls within 2 seconds of receiving a question (a spoken filler phrase).
Full tool-call round trips should complete within 10 seconds for cached data.

#### NFR-3: Demo reliability
All demo paths (the five canonical demo questions) must work with locally cached data.
No demo path depends on a live external API that could fail on recording day.

#### NFR-4: Repository
The `.kiro/` directory is committed at the repo root.
No secrets or credentials appear in Git history.
Reused code from Jozi Buddy is disclosed in the README.

#### NFR-5: Cost control
Judging runs 16 Dec 2026 to 29 Jan 2027, so any public deployment is exposed for about six weeks.
Bedrock voice sessions are billed by usage and the audio stream runs for the whole session, so cost
grows with the number and length of sessions. No public URL may expose live voice without an access
code, a per-session time limit, an idle timeout and a hard daily cap. Searching the Enron index costs
almost nothing and may stay available when live voice is paused.

---

## 2. Design

### Architecture overview

```
Browser UI
├── Mascot component      (2D sprite, CSS animation, appearance engine)
├── Transcript panel      (rolling live turns)
└── Evidence panel        (raw source document)
        │  WebSocket / WebRTC
        ▼
Backend (Python or Node.js — TBD)
├── Voice session manager (Nova Sonic bidirectional stream)
├── Summon controller     (swaps persona + tools)
├── Spirit router
│   ├── EnronSpirit       (FTS5 search, email reader)
│   ├── WaybackSpirit     (CDX lookup, snapshot fetch, local cache)
│   └── GridSpirit        (EskomSePush API + replay fixture)
└── Appearance emitter    (emits appearance-config events to UI)
```

### Module boundaries

**Voice engine** (`voice/`): manages the Bedrock stream, turn sequencing, filler phrases, and
barge-in handling. It knows nothing about spirits.

**Spirit modules** (`spirits/enron/`, `spirits/wayback/`, `spirits/grid/`): implement the tool
functions and the persona prompt string. They know nothing about the voice stream.

**Appearance engine** (`mascot/`): reads appearance JSON configs and drives the 2D sprite. It
knows nothing about spirit logic.

**UI** (`ui/`): displays the transcript, evidence panel, and mascot. It receives events from the
backend over a WebSocket; it does not contain business logic.

### Key data flows

**User asks Enron Ghost a question:**
1. Nova Sonic transcribes speech → emits user turn text.
2. Spirit router sends turn + Enron tools to Nova Sonic.
3. Nova Sonic calls `search_emails`; spirit says filler phrase.
4. Tool returns `{ source, content, summary }`.
5. Spirit speaks `summary`; evidence panel shows `content`.
6. Appearance emitter sends `{ spirit: "enron", animation: "summon" }` to UI.

**User summons a spirit:**
1. User says "Summon the Wayback Medium."
2. `summon("wayback")` swaps prompt and tools; emits `{ spirit: "wayback", animation: "shapeshifting" }`.
3. Mascot crossfades to Wayback costume; voice session remains live.

**Grid Ghost proactive alert (replay mode):**
1. Replay fixture triggers on a timer or manual button press.
2. Backend injects an alert message into the Nova Sonic stream.
3. Spirit speaks the alert; evidence panel shows the fixture entry.
4. Mascot enters `alert` state.

### Technology choices

| Component | Choice | Rationale |
|---|---|---|
| Voice model | Amazon Nova 2.5 Sonic (Bedrock) | Required for hackathon; Nova Sonic supports bidirectional streaming |
| Email index | SQLite FTS5 | Ships with Python; no server required; handles 500k emails well |
| Wayback API | Wayback Machine CDX + `id_` raw endpoints | Official, free, documented |
| Grid API | EskomSePush REST API + local JSON fixture | Free tier; replay protects the demo |
| Mascot rendering | CSS transforms + sprite swap | Runs in any browser; no WebGL required for 2D MVP |
| Backend language | Python | Existing Jozi Buddy voice core; boto3 is first-class for Bedrock |
| Frontend | Vanilla JS or React (minimal) | Keep dependencies lean for a demo project |

---

## 3. Implementation tasks

### Milestone 0 — Foundation (Days 1–2: 18–19 Nov)
- [x] **T0.1** Create public GitHub repository; commit `.kiro/` directory.
- [x] **T0.2** Create `.gitignore` (exclude `data/enron/`, `data/wayback/`, `.env`, `__pycache__`, `node_modules`).
- [x] **T0.3** Write `README.md` with project description, setup instructions, and Jozi Buddy voice-core disclosure.
- [x] **T0.4** Confirm `sqlite3` FTS5 support: `python3 -c "import sqlite3; print(sqlite3.sqlite_version)"`.
- [x] **T0.5** Bedrock Nova Sonic access confirmed with a real call (21 Nov 2026): `scripts/nova_smoke_test.py` got text and audio back from `amazon.nova-2-5-sonic` in **us-east-1** (not offered in eu-west-1). Needs Python 3.12+ (`.venv` via uv), the CRT transport (`awscrt`), and a continuously streaming audio block for text turns.
- [x] **T0.6** (user reports credits already granted) Request Kiro credits (deadline 1 Dec 2026).

### Milestone 1 — Enron data pipeline (Days 2–3: 19–20 Nov)
- [x] **T1.1** Download the CMU Enron email dataset (~2.6 GB) to `data/enron/` (gitignored).
- [x] **T1.2** `spirits/enron/extract.py` (safe extraction) and `spirits/enron/ingest.py` (maildir -> SQLite FTS5; evidence_id, source_path, content-hash dedupe, failure log, `--limit`, `--retry`).
- [x] **T1.3** Write `spirits/enron/tools.py`: implement `search_emails`, `read_email`, `who_wrote_to`.
- [x] **T1.4** Write unit tests for all three Enron tools in `tests/test_enron_tools.py`.
- [x] **T1.5** Enron demo questions checked against the real index (20 Nov 2026). Findings: Raptor questions return specific, cited emails (407 mention Raptor). Skilling, Lay and Fastow have almost no *sent* mail in the dataset (66 / 21 / 8), so ask what was sent *to* them (`recipient` filter) and never phrase answers as "Lay said". Keyword search matches word stems, so "losses" also returns unrelated "loss" emails; the voice prompt must read the excerpt, not assume relevance. Follow-up (live run): the model guessed `klay@enron.com` and got the cold trail; added the `find_person` address-lookup tool and a persona rule against guessing addresses. Re-run live: "What was Ken Lay told about Raptor?" now resolves `kenneth.lay@enron.com` and quotes lay-k/inbox/422. verbatim.

### Milestone 2 — Voice core + Enron ghost end-to-end (Days 4–6: 21–23 Nov)
- [x] **T2.1** Port or adapt the Nova Sonic bidirectional session from Jozi Buddy into `voice/session.py`. (Written fresh, nothing copied from Jozi Buddy; live-verified with typed questions.)
- [x] **T2.2** Implement `voice/summon.py`: `summon(spirit)` swaps persona prompt and tool set. (Done as a handover: a new Bedrock stream is opened under the same engine session, so transcript, state and UI events carry over. Verified with offline fake-stream tests only; a live summon swap has not been run. Only the Enron spirit is registered so far.) Update 25 Nov: a live summon from the Enron Ghost (real index) to the Wayback Medium ran against real Bedrock after the grounding fixes (`scripts/live_wayback_e2e.py`): spirit events enron then wayback, states passed through summoning, no engine or protocol violations, no errors. Typed input only; barge-in and a summon during a real microphone session are untested.
- [x] **T2.3** Wire Enron tools into the session; test a voice question end-to-end. (Live run: typed question, Nova Sonic audio reply; no microphone.)
- [x] **T2.4** Add transcript and evidence-panel event emitters to the voice session.
- [x] **T2.5** Build the minimal web UI: static HTML with transcript and evidence panel (no mascot yet). (`ui/`, merged; the mascot slot is now wired too. Covered by 22 node tests and an event-log replay through the validator; it has not been opened in a real browser, and microphone and playback are untested.) Update 25 Nov: opened in headless Chromium against the real server with a live typed question (status connected, 0 protocol issues, 18.5 s of audio received, evidence panel showed the email); not tried in Firefox or Safari.
- [x] **T2.6** Confirm grounding rule holds: spoken output cites sender, date, and verbatim quote. Follow-up 25 Nov (browser run): the spirit attributed a forwarded sentence to the forwarding sender (Olson) when Sherron Watkins wrote it. Fixed: `search_emails` now flags excerpts that contain or follow a forwarded/quoted-message marker (`forwarded`, `forward_marker`, `forwarded_from` verbatim from the From header) and the persona forbids attributing forwarded words to the sender. Live re-run now says Olson's email "quoted Sherron Watkins in a forwarded message". Limit: detection only knows the two marker styles seen in this dataset (`-----Original Message-----`, `--- Forwarded by ...`); other quoting styles (e.g. `>` prefixes) are not detected.

### Milestone 3 — 2D Mascot (Days 7–8: 24–25 Nov)
- [x] **T3.1** Export transparent-background base sprite from reference images (or trace manually): `mascot/assets/sprites/idle.png`. (945x1216 RGBA cut-out of the source art, viewed on a light background; a web-sized `idle_web.png` is alongside. The original PNGs are untouched.)
- [ ] **T3.2** Produce `blink.png`, `talk_open.png`, `talk_closed.png`, `summon.png` from the same character. (NOT MET: needs new artwork. Blink is an eyelid overlay, talking is an overlay approximation, summon is a glow and aura with no raised hands. See `mascot/README.md` for the artwork wish list. Deferred; the overlays are the demo fallback.)
- [x] **T3.3** Build the appearance engine: reads appearance JSON config, applies CSS classes and palette changes. (Built as `mascot/mascot.js` plus `mascot/appearance.py` and `appearance.schema.json`, not `appearance.js`. Costume swap works without reloading; covered by Python and node tests.)
- [x] **T3.4** Connect mascot state to voice session events: idle → listening → speaking → summoning. (`ui/mascot-slot.js`, tested with `tests/js/mascot_slot.test.js` and a replayed event log. Not seen live with a microphone or speaker.) Update 25 Nov: in a real browser the mascot state followed the voice session (idle, listening, speaking, listening, speaking, listening). Fake microphone (a beep, not speech) proved getUserMedia, the audio worklet and the /io upload path (93 frames, 190 KB in 6 s). NOT verified: real human speech, audible playback, barge-in, a live summon swap.
- [x] **T3.5** Add Enron costume JSON. (At `mascot/costumes/enron.json`, validated against the schema; also default, wayback and grid costumes.)
- [x] **T3.6** Test that mascot transitions do not obscure the evidence panel. (`scripts/browser_check.py layout` in headless Chromium: 0 overlaps with the transcript or evidence panel across 6 mascot states x 4 viewports (1280x800 to 390x844), and 0 running animations under prefers-reduced-motion. The check was shown able to fail: breaking the mascot's CSS on purpose produced 11 overlaps. Limits: Chromium only, short synthetic mock content.)

### Milestone 4 — Wayback Medium (Days 9–11: 26–28 Nov)
- [x] **T4.1** Implement `spirits/wayback/tools.py`: `list_snapshots` and `read_snapshot` using CDX API.
- [x] **T4.2** Build local snapshot cache: download and store one curated historical site (e.g., pets.com 1999). (Cached `http://www.pets.com/` at `20000617112828` via `scripts/prewarm_wayback.py`; the 1999 capture was mostly navigation links. The cache is gitignored and must be rebuilt on a fresh checkout.)
- [x] **T4.3** Write `spirits/wayback/persona.py`: Wayback Medium persona prompt. (The persona lives in `spirits/wayback/spirit.py`, not `persona.py`; it names no colours or props.)
- [x] **T4.4** Add `summon("wayback")` path; test a voice question end-to-end. (One live run, typed input, no microphone: the summon from a stub Enron spirit (no index in the worktree) reached the Wayback Medium, and the question got a `read_snapshot` call, a snapshot evidence event, the right URL and timestamp (spoken digit by digit) and a quote that matches the cached text. Not clean: the post-summon greeting was flagged by the engine as a grounding violation, a false positive because the summon result counts as cold. Not verified: microphone, speaker, a summon with the real Enron tools, list_snapshots live, any site other than pets.com. Report: `.agents/tasks/wayback-spirit/artifacts/report_wayback.md`, not committed.) Re-run 25 Nov after the review fixes: summon then `read_snapshot`; the spoken URL and the 14-digit timestamp matched the tool result and both quoted spans are verbatim in the cached snapshot. Limits: the test question itself names the URL and timestamp, so the natural demo path ("summon pets.com in 1999" requiring `list_snapshots` first) has not been run live; the spoken timestamp is read digit by digit, which is slow to listen to; the reply is accurate but not very in-character. Polish (wayback-polish): the natural path (`list_snapshots` then `read_snapshot`) works offline from `scripts/prewarm_wayback.py --demo`, replies are in character with a spoken date instead of 14 digits, and the grounding check covers spoken dates; see `.agents/tasks/wayback-polish/report.md`.
- [x] **T4.5** Add Wayback costume JSON and browser-trim overlay sprite: `costumes/wayback/retro_1999.json`. (Costume is `mascot/costumes/wayback.json`, palette from the cached page. No separate browser-trim overlay sprite was made; the `browser_halo` and `pixel_accents` props are used.)
- [x] **T4.6** Write unit tests for Wayback tools; verify cached-only paths work offline.

### Milestone 5 — Grid Ghost (Days 12–13: 29–30 Nov)
- [x] **T5.1** Create `data/fixtures/grid_replay.json`: a realistic past outage record.
- [x] **T5.2** Implement `spirits/grid/tools.py`: `replay_outage`, `current_stage`, `next_outage`.
- [x] **T5.3** Implement proactive alert injection into the Nova Sonic stream (replay mode first). (`VoiceSession.alert()` summons the Grid Ghost, injects an engine-written cross-modal text turn, then hands back; `POST /alert` and the `/io` message `{"type":"alert"}` trigger it. Replay only. Tested against the fake stream; the spike ran live, the finished path was not run live.) Live check 25 Nov (`scripts/live_demo_moment.py`, typed input, real Bedrock and real Enron index): an Enron answer, then the replay alert interrupting, then an Enron follow-up. Spirits went grid then enron, states summoning, alert, speaking, listening; the spoken stage, area and time matched the record ("six PM on thirty November twenty twenty six") and the replay disclosure was spoken; grid evidence was emitted; no violations or errors. Found and fixed by this run: an alert fired while a tool call was still running switched spirits and lost the pending answer (alert wait now holds for in-flight tools, with a 30 s cap; tested). Not verified: that race live (the cold-disk delay did not recur once the cache was warm), barge-in with real speech, real microphone.
- [x] **T5.4** Add Grid Ghost costume JSON: `costumes/grid/amber_alert.json`. (The costume is `mascot/costumes/grid.json`, amber with the `alert` animation; the spec path was not created.)
- [ ] **T5.5** Obtain EskomSePush API key; test `current_stage` live (bonus; do not block demo on this).
- [x] **T5.6** Write unit tests for Grid tools; confirm replay works offline.

### Milestone 6 — Demo polish and submission (Days 14–17: 1–4 Dec)
- [ ] **T6.1** Run the full three-minute demo script end-to-end; fix any failures.
- [ ] **T6.2** Record the demo video (under 3 minutes, YouTube).
- [ ] **T6.3** Polish README: description, setup, Kiro story, disclosure, demo video link.
- [x] **T6.4** Verify `.kiro/` is committed and all secrets are excluded from Git history. **Checked 29 Nov 2026 (42 commits):** all 7 `.kiro/` files are tracked and none is ignored; `gitleaks git` found no leaks; no `.env`, `.pem`, `var/` or usage log was ever committed (`.env.example` only ever held empty values); the `NECRO_*_CODE` and AWS key strings in history are variable names, not values. Re-run `gitleaks git --redact .` just before submitting.
- [ ] **T6.5** Submit on Devpost before 4 December 2026, 2:00 PM PT.
- [x] **T6.6** Add an open-source licence file (Devpost rule: detectable and shown in the repo's About section). (MIT, `LICENSE`, copyright holder is the GitHub account name `Katlego-tech`; change it if you want your legal name. Check on GitHub that the About box shows "MIT License".)
- [ ] **T6.7** Draft the "how Kiro was used" write-up (required; insufficient Kiro use can disqualify). Cover specs, steering, the grounding hook, and the multi-agent workflows with their reviews. Consider adding one or two more hooks first. **Hooks added 29 Nov 2026:** `events-contract-on-save` and `secrets-guard-before-commit` (tested: a clean commit passes; a staged fake AWS key and a staged `var/` file are blocked with exit 2). Draft write-up in `KIRO.md`; two TO CONFIRM items remain for the owner.
- [ ] **T6.8** (Yours) Best Student Project: the form asks for LinkedIn profiles, student emails, year and degree, school, and proof of enrolment may be requested. Have these ready.
- [ ] **T6.9** Video checks (rules: under 3 minutes, public on YouTube, no third-party trademarks or copyrighted music). Decide whether showing the archived pets.com page is acceptable; use no music or only music you own.
- [ ] **T6.10** Put the app URL and the JUDGE access code and instructions in the Devpost form (rules: free and unrestricted access until judging ends on 29 Jan 2027 at 1:00 pm PT; failure to provide access may disqualify). Depends on T7.8 and T7.10. The paste-ready template with placeholders is in the README under "What to paste in the Devpost form for judges". The real judge code goes only in the form.
- [ ] **T6.11** (Optional bonus prizes) A public blog post and a social post tagged #KiroweenHackathon26, both published before the deadline.

---

### Milestone 7 — Cost guardrails and public deployment (must be done before any public URL)
Context: the Nova Sonic price could not be confirmed from the official page (it loads its table with JavaScript) and third-party sources disagree, so measure real usage first and read the price from the Bedrock console. Do not publish a dollar figure that was not checked.
- [x] **T7.1** Log token usage per session: record the `usageEvent` totals (speech and text, input and output) plus session length to a local log, with no email or transcript content. Print a one-line summary when the session ends.
- [x] **T7.2** Session limits: configurable maximum session length (default 3 minutes, never above the 8-minute stream limit), idle timeout (default 60 seconds of silence), and close the Bedrock stream when the browser disconnects or the tab closes. Test with the fake stream.
- [x] **T7.3** Access code: `/io` and `/events` require a code from an environment variable (`NECRO_ACCESS_CODE`, listed in `.env.example`, never committed), compared in constant time. Tests for missing, wrong and correct codes.
- [x] **T7.4** Hard cap: a daily and an overall session limit. When reached, live voice is switched off and the UI gets a documented "paused" event (update `ui/EVENTS.md` and the validator together). Searching stays available. Built differently: typed search needs a live stream, so while paused the last transcript and evidence stay readable and a direct search endpoint was not built. The caps (daily 20, total 200) are provisional and to be set from T7.5.
- [ ] **T7.5** Measure one real session's token usage with T7.1, read the current price from the Bedrock console, and record the per-minute cost and the date it was checked. Set the caps from that number. Needs one measured session (see `scripts/live_guard_check.py` and `var/usage.jsonl`) plus the price read from the Bedrock console.
- [ ] **T7.6** (Yours) AWS Budgets alarm set well under the credit balance, with an action or a manual step that disables the app if it trips. This is the user's own AWS Budgets setup.
- [ ] **T7.7** Plan B page: the "live voice paused" state with the demo video link and a working evidence panel. The UI part is done (paused banner, video link from `--demo-video-url`, restart and code form); the demo video itself and its URL are still open.
- [ ] **T7.8** Choose and document hosting. The backend is a long-running WebSocket server and needs the 973 MB index on local disk, so it does not fit Vercel functions (the static `ui/` could). Prefer one AWS host with an IAM role instead of the `aws login` credentials export. Also check the Devpost rules: is a hosted app URL required, or are the video and the repo enough?
  - **Ready (25 Nov 2026), not launched:** the hosting kit is in `deploy/`: `RUNBOOK.md` (copy-paste commands, in order), `DECISIONS.md` (evidence), `bootstrap.sh` and `user-data.sh`, systemd units for the app and Caddy, `Caddyfile`, env templates (the access code is never in the repo; `set_access_code.sh` writes it on the box), `warm_index.sh` (cache warm-up), `update.sh` (deploy and rollback), `smoke_test.py` (no billed calls), and `iam/` (least-privilege policy: `bedrock:InvokeModel` on `arn:aws:bedrock:us-east-1::foundation-model/amazon.nova-2-5-sonic`, verified against the Service Authorization Reference). `voice/credentials.py` now reads the EC2 instance role from IMDSv2 (`NECRO_CREDENTIALS_SOURCE=imds`), with the `aws login` flow unchanged; tested offline against a fake metadata endpoint.
  - **Tested:** the smoke test passed against the real server behind real Caddy 2.11.9 on localhost (HTTPS, WebSocket upgrade, Origin check, wrong code, right code, paused state). **Not tested:** a real instance, Let's Encrypt issuance, arm64, the systemd units, and the first real Bedrock call with the role.
  - **Still needs you:** choose instance type and hostname, run the runbook (the kit is already on `master`, commit `d26e62f`), run the first billed session (also gives the T7.5 number).
  - **Devpost check (29 Nov 2026):** the official rules pages returned HTTP 403 to automated fetches, so this is UNCONFIRMED. Secondary sources and the 2025 Kiro blog all say a working app URL is required ("A URL to the working application for testing", free and unrestricted until 29 Jan 2027). Plan to host unless the owner reads otherwise on the rules page.
  - **Earlier note:** whether a hosted app URL is required is not answered here; a separate research task is checking it. If it is not required, the cut line in section 4 applies and nothing needs to be launched.
- [ ] **T7.9** Price and size the host before choosing it. (a) Measure the server's peak memory with the real 973 MB index and a few simulated sessions, so we know whether a 2 GB instance (t3.small) is enough. (b) Compare t3.small against a Graviton instance (e.g. t4g.small) and a flat-price Lightsail plan, using prices read from the AWS Pricing API or console on the day, and check that `awscrt` and the other pinned packages install on ARM before choosing Graviton. (c) Record the chosen host, its cost until 29 Jan 2027 and the date checked. **Result, checked 25 Nov 2026 (us-east-1, On-Demand, Linux, 66 days to 29 Jan 2027, 16 GB gp3, one public IPv4; full tables in `deploy/DECISIONS.md`):** (a) peak RSS 112 to 116 MiB with the real 973 MiB index under 5 browsers, 30 parallel searches and 12 start/stop rounds, no leak; the index adds 973 MiB of reclaimable page cache, so 2 GiB is enough (OS footprint on a real instance not measured). The cold-cache delay is `find_person` (8.97 s cold, 0.21 s warm); `deploy/warm_index.sh` fixes it. (b) t4g.small $37.31, t3.small $43.64, t3.medium $76.59, Lightsail 2 GB about $26 to $36 (no instance role, so long-lived keys). All 19 packages have Python 3.12 aarch64 wheels or are pure Python; not run on a real Graviton host. (c) **Recommendation by evidence: t4g.small ($37.31, plus Bedrock) with Caddy for HTTPS** ($0; CloudFront and ALB compared, ALB at least $35.64 and needs a domain); fall back to t3.small ($6.33 more) if arm64 fails the smoke test. Bedrock price and tokens per minute are still unknown (T7.5). Not chosen by the user yet, so this stays unticked. Reference estimate from 24 Nov 2026: t3.small about $33 + disk about $3.50 + IPv4 about $8 = about $44 (t3.medium about $77), plus Bedrock usage. A serverless redesign was considered and rejected: a voice session needs one long-lived process holding the Bedrock stream, so Lambda plus API Gateway WebSockets would need a message relay and a rewrite of `voice/server.py`, and it saves at most the fixed host cost.
- [ ] **T7.10** Judge access. Devpost requires free, unrestricted access until 29 Jan 2027, so judges must never hit the public caps. Add a second code, `NECRO_JUDGE_CODE` (never equal to the public code), whose sessions are not blocked by the public daily and total caps and have their own larger allowance, but are still bound by the per-session length and idle limits. Log judge sessions separately, compare in constant time, never log or emit the code, rate-limit wrong attempts, and put the code only in the Devpost form. Size the allowance from T7.5 (a measured session and the console price). Test that public caps pausing live voice does not block a judge session. Merged to `master` (commit `2b96f26`): `NECRO_JUDGE_CODE` (at least 12 characters, different from the public code), separate judge counters in the same caps file (placeholder 30 a day, 150 in total), judge session limits (300 s, idle 90 s), shared attempt limiting, `role` in the usage log, a file switch (`var/control/disable-judge`, `disable-public`) and an expiry (`NECRO_JUDGE_EXPIRES`, default end of 29 Jan 2027 PST). Offline tests pass; NOT done: the allowance is not sized from T7.5 (needs one measured session and the price the owner reads in the Bedrock console), and nothing was run against a deployed host or real Bedrock. Leave unticked until T7.5 sets the numbers and the owner has tried the judge code on the hosted URL.

## 4. Cut lines

| If behind on | Cut this | Keep this |
|---|---|---|
| Milestone 1–2 | Everything | Enron Ghost + voice core. Never cut. |
| Milestone 3 | Animated states; use static sprite | Evidence panel and transcript |
| Milestone 4 | Wayback Medium entirely | Enron Ghost |
| Milestone 5 | Grid Ghost entirely | Enron + Wayback |
| Milestone 5 | Live ESP API | Replay fixture |
| Milestone 3 | Calendar costumes | Base costume per spirit |
| Milestone 7 | T7.7 Plan B page, T7.8 hosting polish | T7.1 to T7.4 and T7.6. Never expose live voice without them; if they are not done, ship the video and repo only with no public voice URL. |

---

## 5. Canonical demo questions

These five questions must work with locally cached data before recording day.

1. "What did executives say about the Raptor transactions?" (Enron)
2. "What did Ken Lay know about the losses in 2001?" (Enron)
3. "Summon pets.com in 1999. What were you selling?" (Wayback)
4. "What was the front page of AltaVista in 1997?" (Wayback)
5. *(Grid replay button)* — trigger a past Stage 4 outage alert. (Grid)
