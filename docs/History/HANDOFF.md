# Handoff to Kevin's Claude (written 2026-12-04 by Christian's Claude, when its tokens ran low)

You are taking over the Godot 2.0 port. Read the root `CLAUDE.md`, `docs/History/PORT.md`, `docs/History/PORT_STATUS.md` and this file, in that order.

## Where things stand (updated after building stack-4)
- Finished and in review, all four checks passing: port PRs 1-22 (GitHub #85-#100 except #84 which is the plan, and #101 which is Kevin's CLAUDE.md note).
- Not started: 23 (parity playtest: play 1.0 and 2.0 side by side for three nights, list the differences, fix them in small PRs) and the restyle of panels ported before the UI-parity rule (see PORT.md). Everything else in PORT.md 1-22 is written and in review. Check `gh pr list --search "Port PR"` and Kevin's branches first, he may have started some.
- Lesson: six parallel sessions at once hit the usage limit before writing code. Run two or three at a time.

## Branches (the stack)
- `claude/port-stack` = PRs 1, 2, 3, 21. `claude/port-stack-2` = that + PRs 4, 5, 6, 7 (#90, #89, #91, #92). `claude/port-stack-3` = stack-2 + PRs 8, 10 (#95, #94). `claude/port-stack-4` = stack-3 + PRs 9, 12, 16, 11, 14, 19 (#93, #96, #97, #98, #99, #100); all four checks exit 0. All four checks exit 0 on each.
- PR 9 (#93) and PRs 11-17 branch from `claude/port-stack-2` / `-3`. When a new batch is ready, make `claude/port-stack-7` the same way: `git checkout -b claude/port-stack-7 origin/claude/port-stack-6`, merge each finished PR branch, fix conflicts, run all four checks, push. Start new sessions from it.
- Nothing is merged into `main` yet. Merge order in the end: #84, then the stack branches (merging the top `claude/port-stack-N` once is easier than the PRs one by one), then retarget the rest to `main`. The owner (RuxanFN) decides; do not merge without him.

## How to resume one PR
`gh pr checkout <n>`, then `node godot/tools/sync_assets.mjs` and `godot_console --path godot --headless --import`. Do what its Status says is left, update the Status, push after each working step. All four checks must exit 0 before it is ready: `-- --check`, `-- --inn --check`, `-- --road --check`, `-- --title --check`.

## Gotchas learned while merging
- Conflicts always come in the same files: `main.gd` (the check chain: keep every `check_*.gd` call, the sky check last because it raises `time_scale`), `mountain_inn.gd`, `README.md`, `PORT_STATUS.md`. Keep both sides, then tidy.
- `main.gd`'s `_try_finish` uses one flag, `_inn_done`, set after the last inn check. Don't add a second quit hold.
- `hands.gd`: PR 5 (fire) added `axe_pose`/`scoop`/the log and shovel animation, PR 7 (cooking) added `Hands.carried` and `item_name()`. Both must stay.
- After a keep-both merge, read the result of code files (`check_*.gd`, `sync_assets.mjs`): two PRs editing the same line leave duplicate lines that still parse badly or silently. Stack-4 needed four such fixes.
- Many files are CRLF on Windows. A regex merge helper must accept `\r\n`, or it silently leaves conflict markers in. Always `grep -rn '<<<<<<<' godot` before committing a merge.
- Godot's re-import rewrites `.import` files with line-ending changes only: don't commit those.
- The check fail-safe timer in `main.gd` counts real seconds (`create_timer(..., true, false, true)`), because the sky check runs at `time_scale` 120.
- A Claude session can only start other sessions in reply to a message the user types, not from a background notification. If you want parallel sessions, ask Christian or Kevin to send a message first.

## Open questions for the owner
- How faithful the look is: the sky matches 1.0 well by eye, but snow, ice and water shaders come with PRs 15 and 16, and nobody has compared 2.0 next to 1.0 yet (PR 23).
- Several upgrade effects in PR 10 are not wired until their systems exist (see its Status).
- Nothing here was played by hand for a full night. PR 23 is the parity playtest.

Stack-7 (claude/port-stack-7) = stack-6 + PRs 108 (parity), 109 (HUD), 110 (gameplay bugs). Open: see godot/BUGS.md unticked items (journal icons, resident/car glitches, pixel art, tutorial overlap). Next stack is stack-8.

Stack-8 (claude/port-stack-8) = stack-7 + latest of PRs 108, 109, 110 (parity-first work, see docs/History/PARITY.md). Next stack is stack-9.

Stack-10 QA pass (Christian's Claude, branch claude/port-qa-*): see BUGS.md section E and "QA pass 2/3" for what was fixed, verified and left. Any `--qa*` or `*shots` run now uses a scratch save, never the real one. Pass 3 tools: `tools/qa_walk.gd` (`--qa-walk`, `--qa-walk-in`: walks into every collider from 4 sides, reports stuck and slow frames), `tools/qa_click.gd` (`--qa-click`, real mouse clicks), `tools/qa_ground.gd` (`--qa-ground [dir]`: prop ground gaps, lights reaching the sauna, and renders `dir/views.json` for side-by-sides with 1.0; env `QA_HOUR`, `QA_DEER`). Older dev tools: `tools/qa_input.gd` (`-- --inn --qa-input <dir>`, real key presses through every screen and an audio list), `tools/qa_pick.gd` (`-- --inn --qa-pick`, aims at every prompt), `tools/qa_soak.gd` (`-- --inn --qa-soak N`, leak and growth counts per menu trip). Next: play a full night by hand (minigames, residents, quests, decorating, shop), the key caps on the Guide page, the 20 orphan MarginContainers per trip, and the yard-looking-at-the-woods frame time.

Night bot (Kevin's overnight queue, 2026-12-12): `tools/qa_night.gd`, `godot --screen 1 --audio-driver Dummy --path godot -- --inn --qa-night <dir> [--nights N] [--speed K] [--seed S]`. Plays whole nights unattended: stands the keeper by every Usable with an "E:" prompt (teleport, no path finding), aims and presses the real E, gives any panel or minigame a few seconds of real clicks, mouse circles and Space, then Esc, sleeps once the night is half over and everyone is settled (or near dawn), clicks "Light the fire" on the ledger. Logs engine errors and warnings (`OS.add_logger`, repeats counted once), dead prompts (E three times, no `used` and no change), panels Esc can't close, falls and frames over 100 ms. Writes `<dir>/report.md` and shots every 30 s; exit 1 on any problem. It does not solve minigames or walk, and so far it never serves a guest (it cooks before they arrive and the soup goes cold); F drinks a cocoa nobody wanted when the hands are full. A "PLAYED ... closed by itself" line only says the panel closed. First runs (3 nights, speed 3): no stuck panels, no dead prompts; engine messages it caught: "Another resource is loaded from path town_*.glb (possible cyclic resource inclusion)" at load, "BUG, indexing did not unpair geometries from light", and 60-80 frames over 100 ms a run (worst about 145 ms).
