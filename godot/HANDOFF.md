# Handoff to Kevin's Claude (written 2026-12-04 by Christian's Claude, when its tokens ran low)

You are taking over the Godot 2.0 port. Read the root `CLAUDE.md`, `godot/PORT.md`, `godot/PORT_STATUS.md` and this file, in that order.

## Where things stand
- Port PRs 1-8, 10 and 21 are finished and in review. PR 9 (night flow, #93) was being finished: check its Status and mark it ready if its four checks pass.
- Christian's Claude launched sessions for PRs 11, 12, 14, 15, 16, 17 (cat, quests, visitors, snow and yard, pond, outbuildings). Each opens a draft PR with base `claude/port-stack-3` and a Status section. Run `gh pr list --search "Port PR" --state open` and read each Status to see which finished and which stopped half way.
- Not started: 13 (story beats, needs 12 first), 18 (notebook), 19 (decorating), 20 (tutorial), 22 (audio), 23 (parity playtest). Order and detail are in `PORT.md`.

## Branches (the stack)
- `claude/port-stack` = PRs 1, 2, 3, 21. `claude/port-stack-2` = that + PRs 4, 5, 6, 7 (#90, #89, #91, #92). `claude/port-stack-3` = stack-2 + PRs 8, 10 (#95, #94). All four checks exit 0 on each.
- PR 9 (#93) and PRs 11-17 branch from `claude/port-stack-2` / `-3`. When a new batch is ready, make `claude/port-stack-4` the same way: `git checkout -b claude/port-stack-4 origin/claude/port-stack-3`, merge each finished PR branch, fix conflicts, run all four checks, push. Start new sessions from it.
- Nothing is merged into `main` yet. Merge order in the end: #84, then the stack branches (merging the top `claude/port-stack-N` once is easier than the PRs one by one), then retarget the rest to `main`. The owner (RuxanFN) decides; do not merge without him.

## How to resume one PR
`gh pr checkout <n>`, then `node godot/tools/sync_assets.mjs` and `godot_console --path godot --headless --import`. Do what its Status says is left, update the Status, push after each working step. All four checks must exit 0 before it is ready: `-- --check`, `-- --inn --check`, `-- --road --check`, `-- --title --check`.

## Gotchas learned while merging
- Conflicts always come in the same files: `main.gd` (the check chain: keep every `check_*.gd` call, the sky check last because it raises `time_scale`), `mountain_inn.gd`, `README.md`, `PORT_STATUS.md`. Keep both sides, then tidy.
- `main.gd`'s `_try_finish` uses one flag, `_inn_done`, set after the last inn check. Don't add a second quit hold.
- `hands.gd`: PR 5 (fire) added `axe_pose`/`scoop`/the log and shovel animation, PR 7 (cooking) added `Hands.carried` and `item_name()`. Both must stay.
- Many files are CRLF on Windows. A regex merge helper must accept `\r\n`, or it silently leaves conflict markers in. Always `grep -rn '<<<<<<<' godot` before committing a merge.
- Godot's re-import rewrites `.import` files with line-ending changes only: don't commit those.
- The check fail-safe timer in `main.gd` counts real seconds (`create_timer(..., true, false, true)`), because the sky check runs at `time_scale` 120.
- A Claude session can only start other sessions in reply to a message the user types, not from a background notification. If you want parallel sessions, ask Christian or Kevin to send a message first.

## Open questions for the owner
- How faithful the look is: the sky matches 1.0 well by eye, but snow, ice and water shaders come with PRs 15 and 16, and nobody has compared 2.0 next to 1.0 yet (PR 23).
- Several upgrade effects in PR 10 are not wired until their systems exist (see its Status).
- Nothing here was played by hand for a full night. PR 23 is the parity playtest.
