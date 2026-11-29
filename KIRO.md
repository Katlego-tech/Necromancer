# How Kiro was used

Necromancer was built spec-first. The `.kiro/` directory at the repo root holds the spec, five steering files and three hooks. This page describes what each did, using the files and the git history as the source.

## 1. Spec-driven development

`.kiro/specs/necromancer.md` has three parts: functional and non-functional requirements (FR-1 to FR-6, NFR-1 to NFR-5), a design (module boundaries, data flows, technology choices) and a task list in milestones M0 to M7, each task with an ID such as T2.2 or T7.10. It also holds cut lines and the five canonical demo questions.

The spec was the work queue. Tasks were built in milestone order, and each result was written back into the spec: ticked, with verification notes, or left unticked with a "NOT MET" note (for example T3.2, which needs new artwork). Three examples:

- **T2.2, `summon(spirit)`.** The design says a summon swaps persona and tools without dropping the session. Commit `75e60c5` added the voice engine core with fake Bedrock stream tests. Later, `docs: tick T2.2 and T2.5 in spec with verification notes` (`0706729`) recorded that the swap was verified offline only. A live summon run was added to the note on 25 Nov.
- **T4.2 to T4.5, Wayback Medium.** Commits `ce39232` (tools with disk cache), `e6f60f0` (pre-warmed pets.com snapshot and costume) and `e9eb4df` (docs and spec ticks T4.2-T4.5). The spec records that the 1999 capture was mostly navigation links, so the demo uses the June 2000 capture.
- **T7.10, judge access.** Added to the spec in `a40c7db` after the Devpost rules were read, then built in `2b96f26`. The spec leaves it unticked because the allowance is not yet sized from a measured session (T7.5).

## 2. Steering files

- `project.md`: the deadline, spirit priority (Enron must-have, Wayback should-have, Grid cut-first), repo rules (commit `.kiro/`, no secrets, disclose reused code) and the module layout.
- `grounding.md`: the core rule. A spirit may only assert what a tool returned, and each claim names its source (email: sender, date, verbatim quote; snapshot: URL and CDX timestamp; grid: stage, area and start time as returned). If a tool returns nothing, the spirit says the trail goes cold. It also separates appearance from evidence, so costumes never change what a spirit may say.
- `voice-engine.md`: the summon pattern, latency handling, and the tool contract (`source`, `content`, `summary`; the cold-trail result passed on unchanged).
- `mascot.md`: the 2D-first decision, mascot states, the appearance JSON schema and acceptance criteria.
- `risks.md`: set to manual inclusion. It lists known risks (search quality, latency, Wayback rate limits, scope) and the cut order.

The grounding rule shaped the code, not only the prompts. The engine checks spoken quotes, URLs, timestamps and spoken dates against tool results (`tests/test_grounding.py`, `tests/test_voice_grounding.py`, `tests/test_grid_grounding.py`). Commit `f524d7d` (flag forwarded excerpts so the spirit never attributes forwarded words to the sender) and `1bf3ed6` (`find_person`, so the spirit never guesses an address) both came from live runs that broke the rule.

## 3. Hooks

All three are v2 hooks in `.kiro/hooks/`.

**`grounding-check-on-save`.** File: `.kiro/hooks/grounding-check-on-save.json`. Trigger: `PostFileSave` on any file matching `spirits/.*\.py$`. Action: run `python3 -m unittest tests.test_grounding` and show the last 20 lines of output. Its stated purpose is to catch any spirit code path that bypasses tool return values.

It runs one test module, not the full suite. TO CONFIRM: how often the hook fired or caught a failure while building (the repo history does not record this).

**`events-contract-on-save`.** Trigger: `PostFileSave` on `ui/EVENTS.md`, the browser validator (`ui/protocol.js`, its tests, `ui/render.js`) or the Python event code (`voice/events.py`, `voice/protocol_check.py`, `voice/emitter.py`). Action: run `tests.test_voice_events` and `tests.test_ui_shell`, which include the node protocol tests. The spec (T7.4) requires the event document and the validator to change together, and this hook catches the case where only one of them changes.

**`secrets-guard-before-commit`.** Trigger: `PreToolUse` on the agent's shell tool. The script `scripts/hooks/secrets_guard.sh` exits at once unless the command contains `git commit` or `git push`. It then blocks the call (exit 2) if `.env`, a `.pem` file, anything under `var/` or the usage log is staged, or if `gitleaks` finds a secret in the staged changes (and, on a push, in the history). Without gitleaks it falls back to checking for AWS and private-key patterns. The repo is public, and the access codes and AWS credentials must never reach it (T6.4). These two hooks were added on 29 Nov 2026, near the end of the build.

## 4. Multi-agent workflow and reviews

The history shows work split into feature tasks, each followed by a check:

- Integration checks after feature groups: `92c6315`, `39754f0` and `b3261fe` are "cross-FEAT integration verification" commits, each recording that no seam fixes were needed.
- Review-fix commits: `a0e9923` (M7 review findings: disconnect timer vs stop, start job outliving client, auth on closed socket), `5be755d` (an unreadable control directory now fails closed), and `02be6c2` (Wayback persona, with review fixes).
- A live-run bug found by a rehearsal script: `5a80a7a` (the alert now waits for in-flight tool calls).
- The spec refers to per-task agent reports under `.agents/tasks/` (for example `wayback-spirit`, `wayback-polish`). These are not committed, and `.worktrees` and `.agents` are gitignored (`abdf7a3`).

TO CONFIRM: which agents or models did the building and reviewing, how many, and how Kiro (as opposed to other tools) took part in those runs. The repository does not say, so this page does not claim it.

## 5. What worked and what we would change

What worked:
- Writing the grounding rule first, then turning it into tests and a runtime check. Live runs found real violations, and each fix was a small commit.
- Cut lines in the spec made scope decisions quick (Grid Ghost last, replay before live API). The M7 cost guardrails were added to the spec (`aacfe7c`) before their code (`2aef204`).
- Writing "NOT verified" next to each ticked task kept the spec honest about what was only tested offline.

What we would change:
- Add hooks earlier. The event contract and secrets hooks came at the end; for most of the build only the grounding hook existed.
- Commit the agent reports, or summarise them in the spec, so the review trail is visible in the repo.
