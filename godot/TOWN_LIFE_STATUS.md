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
| 0 | Design, plan, this file | Opus | `claude/npc-ai-daily-routines-d258d6` | (this draft PR) | in review |
| 1 | Town navmesh, places table, `TownLife` shell | Opus | (set when opened) | | in progress (Kevin's Claude, started 2026-12-12) |
| 2 | Clerks, opening hours, closing up, met-count save | Sonnet | | | not started |
| 3 | Regulars on timetables, near and far | Opus | | | not started |
| 4 | Talking and getting to know them | Sonnet | | | not started |
| 5 | Background crowd | Sonnet | | | not started |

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
