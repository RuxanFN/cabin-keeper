# Town life: status and how to resume

Townsfolk for Maplewood Falls (2.0): named regulars on timetables you get to know, a background crowd, and a clerk in every
shop with opening hours. Anyone, Kevin, Christian or either Claude, can pick up from here. Update this file when a PR opens,
merges or changes hands.

- **Design (approved by Kevin, 2026-12-12):** `docs/superpowers/specs/2026-12-12-town-life-design.md`
- **Plan (five PRs, one per session):** `docs/superpowers/plans/2026-12-12-town-life.md`
- **Decided with Kevin:** approach A (timetables over named places, real bodies only near the keeper); regulars + crowd +
  clerks; shops close at midnight, the diner at 2 AM, the gas station never. Christian owns the town, so he reviews.

## PRs
| # | Task (plan) | Model | Branch | GitHub PR | State |
|---|-------------|-------|--------|-----------|-------|
| 0 | Design, plan, this file | Opus | `claude/npc-ai-daily-routines-d258d6` | #218 | merged |
| 1 | Town navmesh, places table, `TownLife` shell | Opus | `claude/town-life-1-navmesh` | #220 | merged |
| 2 | Clerks, opening hours, closing up, met-count save | Sonnet | `claude/town-life-2-clerks` | #223 | merged |
| 3 | Regulars on timetables, near and far | Opus | `claude/town-life-3-regulars` | #225 | merged |
| 4 | Talking and getting to know them | Sonnet | `claude/town-life-4-talk` | #226 | merged |
| 5 | Background crowd | Sonnet | `claude/town-life-5-crowd` | #228 | merged |
| 6 | Sidewalks, idle routines, pairs and chats, keeper reactions (Kevin 2026-12-13) | Opus | `claude/npc-ai-town-2e373d` | #252 | merged |
| 7 | Aware and busy, PR 1: horn, car, storms (`docs/superpowers/specs/2026-12-19-town-aware-busy-design.md`) | Opus | `claude/npc-ai-improvements-d54cec` | #275 | open |
| 8 | Aware and busy, PR 2: activities with props (rod, knitting, cups, shopping bags; plan `docs/superpowers/plans/2026-12-19-town-busy-pr2.md`) | Opus | `claude/town-busy-props` | #276 | open, stacked on #275 |
| 9 | Aware and busy, PR 3: regulars stop and talk to each other (plan `docs/superpowers/plans/2026-12-19-town-meet-pr3.md`) | Sonnet | `claude/town-regulars-chat-af013b` | #278 | open, stacked on #276 |
| 10a | Town homes, 1 of 4: house 12, Hazel and June (`docs/superpowers/specs/2026-12-19-town-homes-design.md`, plan `docs/superpowers/plans/2026-12-19-town-homes-pr1.md`; changes the town generator: Christian to review) | Sonnet | `claude/town-home-first-13d074` | #279 | open, stacked on #275 and #276; Kevin looks before the rest |
| 10b | Town homes PR 2: a home and a 24-hour day for everyone (plan `docs/superpowers/plans/2026-12-19-town-homes-pr2-days.md`) | Sonnet | `claude/town-routines-bf6dc6` | #277 | open, stacked on #275, #276 and #278; checks `-- --inn --check`, `-- --check` |
| 10c | Town homes PR 3: all ten homes (plan `docs/superpowers/plans/2026-12-19-town-homes-pr3-all.md`), with #275 to #279 combined; Christian to review the house generator | Sonnet | `claude/town-homes-all-327f13` | | open, not played by hand; checks `-- --inn --check`, `-- --check`; left: polish (PR 4) |

## Done (2026-12-12)
All five PRs are merged into `main`. Left for later, from the PRs' deferred minors: crowd walkers can pass through
regulars and clerks (#228); a clerk walking home can be left as a stray body if the same clerk reappears at the counter
(#225); the panel still opens if a shop closes mid-greeting, and a busy conversation counts a meeting with no greeting
(#223). Nobody has played the whole of town life by hand yet.

## How to resume
1. `git pull` on `main`. Read the design, then the plan's Global Constraints, Review Focus and the task you're taking.
2. **Taking over an open PR:** `gh pr checkout <n>`, read its Status section (done, left, how to run its checks), finish what's
   left, keep the Status current, and push after every working step (`git push origin HEAD:<branch>`; plain `git push` can
   land on `main`).
3. **Starting the next task:** a fresh session, the model in the table, a branch from `main` (or from the previous task's
   branch until that one is merged; say so in the PR). Follow the task's steps: write the check first, see it fail, then
   build it.
4. **Checks: two only.** `godot_console --headless --path godot -- --inn --check` (drives to town and runs
   `check_town_life.gd`) and `godot_console --headless --path godot -- --check`.
5. **Before your tokens run out:** commit, push, and update the PR's Status section and the table above.
6. Each PR adds its entry to `godot/README.md` "System notes" and shows QA shots (`-- --inn --qa-town-life <dir>` from Task 2 on).
