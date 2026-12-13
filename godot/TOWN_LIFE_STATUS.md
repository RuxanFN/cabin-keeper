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
| 0 | Design, plan, this file | Opus | `claude/npc-ai-daily-routines-d258d6` | #218 (draft) | in review |
| 1 | Town navmesh, places table, `TownLife` shell | Opus | `claude/town-life-1-navmesh` | #220 | in review |
| 2 | Clerks, opening hours, closing up, met-count save | Sonnet | `claude/town-life-2-clerks` | #223 | in review |
| 3 | Regulars on timetables, near and far | Opus | `claude/town-life-3-regulars` | #225 (stacks on #223) | in review |
| 4 | Talking and getting to know them | Sonnet | `claude/town-life-4-talk` | #226 | merged |
| 5 | Background crowd | Sonnet | `claude/town-life-5-crowd` | #228 | merged |

## Next up: starting PR 2 (clerks, opening hours, closing up)
Anyone can start this, on Sonnet, in a fresh Claude Code session.

1. **Where to branch from:** if #220 is merged, `git pull` on `main` and branch from it. If it isn't, branch from
   `claude/town-life-1-navmesh` (`git fetch origin claude/town-life-1-navmesh`, `git switch -c claude/town-life-2-clerks
   origin/claude/town-life-1-navmesh`), open the PR against `main`, and say in it that it stacks on #220.
2. **Read:** Task 2 in `docs/superpowers/plans/2026-12-12-town-life.md`, the plan's Global Constraints and Review Focus 3
   (the keeper inside a shop at closing time), and the spec's Clerks section.
3. **What PR 1 already gives you** (`godot/data/town_places.gd`, `godot/scripts/town_life.gd`):
   - `TownPlaces.PLACES` with `<kind>_door_out`, `<kind>_door_in`, `<kind>_counter` and `<kind>_clerk` for bakery, grocery,
     cafe, diner, records, post and hardware.
   - `TownPlaces.is_open(kind, hour)`: shops close at 24, the diner at 26, and `gas` never closes.
   - `TownLife.to_world(place)`, `TownLife.path(from, to)`, and `check_town_life.gd`, which you extend.
4. **Things PR 1 settled that change Task 2:**
   - **Island clerks:** `post_clerk` and `gas_clerk` have `"island": true`. The post office counter runs wall to wall, so
     at midnight its clerk is freed out of view behind it instead of walking out (a counter flap in Blender is later polish).
   - **Gas station:** it has only `gas_door_out` and `gas_clerk` (behind the register, seen through the window; the door
     doesn't open). It never closes. `gas_station.gd` isn't a `shop.gd`, so give it the same clerk spawn there.
   - **The other five clerks** walk to `<kind>_door_out` at closing and are freed out of view. PR 3 turns that into a walk
     home.
   - **Navmesh:** agent radius is 0.2. If you move a counter or door, rebake with
     `godot_console --headless --path godot -- --inn --bake-town-nav`.
5. **Build it test-first** (the check, see it fail, then the code), run only the two checks, add the README note and the
   `--qa-town-life <dir>` shots (clerks at their counters, feet close-ups for clipping), fill in row 2 above, and open the
   PR with a Status section.

**Ready-to-paste prompt for a fresh Claude session (Sonnet):**

> Read `godot/TOWN_LIFE_STATUS.md` ("Next up: starting PR 2") and do Task 2 of
> `docs/superpowers/plans/2026-12-12-town-life.md` with superpowers:executing-plans: clerks in every shop and the gas
> station, opening hours, closing up at midnight (the diner at 2 AM), the `g.townMet` save. Branch as the status file says.
> Write the check first and see it fail. Run only the two checks. Push with `git push origin HEAD:<branch>`, open the PR
> against `main` with a Status section, and update row 2 of the status table. Only Task 2.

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
