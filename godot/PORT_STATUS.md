# Port status: who is doing what

**Taking over mid-port? Read `HANDOFF.md` first.**

The live list of the phase 2 port PRs (`PORT.md` has what each one is). Anyone, Kevin, Christian or either Claude, can
pick up from here. Update this file when a PR opens, merges or changes hands.

## How the branches fit together
- `claude/port-stack` = PRs 1, 2, 3 and 21 merged together (conflicts already fixed, all checks pass). New port PRs
  branch from it and use it as their PR base until those four reach `main`.
- Merge order into `main`: #84 (PORT.md), #85 (PR 1), #87 (PR 2), #88 (PR 3), #86 (PR 21). The same small conflicts will come
  up again (`.gitignore`, `sync_assets.mjs` asset lists: keep both; `main.gd`'s check chain: rooms check, then player
  check). Or merge `claude/port-stack` once instead, which already has them fixed. After that, retarget the open port PRs to `main`.

## PRs
| # | Port PR | Branch | GitHub PR | State |
|---|---------|--------|-----------|-------|
| 1 | GameState, save, settings | `claude/port-gamestate` | #85 | in review |
| 2 | The cabin and its furniture | `claude/port-cabin` | #87 | in review |
| 3 | Player, hands, interaction, HUD | `claude/port-player` | #88 | in review |
| 21 | Title, splash, intro, cheats | `claude/port-title-318a53` | #86 | in review |
| 4 | Night clock, sky, lights | `claude/port-sky-d2c3c0` | #90 | in review |
| 5 | Fire, wood, warmth | `claude/port-fire-7f37ef` | #89 | in review |
| 6 | Guests: arrive, sit, needs, leave | `claude/port-guests` | #91 | in review |
| 7 | Cooking | `claude/port-cooking-67c1be` | #92 | in review |
| 8 | Cocoa, cookies, mugs | `claude/port-cocoa-f253f7` | #95 | in review |
| 9 | Night flow and the morning | `claude/port-nightflow-533c8d` | #93 | in progress |
| 10 | The shop and upgrades | `claude/port-shop-6d5648` | #94 | in review |
| 12 | Conversations and quests | `claude/port-quests-bc1951` | #96 | in review |
| 11 | Biscuit the cat | `claude/port-cat-0d5bed` | #98 | in review |
| 14 | Visitors outside | `claude/port-visitors-fcbac6` | #99 | in review |
| 16 | The pond and fishing | `claude/port-pond-1a5973` | #97 | in review |
| 19 | Decorating and movable decor | `claude/port-decor-7c5c09` | #100 | in review |
| 13 | Story beats and specials | `claude/port-story-*` (from #96) | | in progress |
| 15 | Snow and the yard | `claude/port-yard-*` (from #96) | | in progress |
| 17 | Outbuildings | `claude/port-outbuildings-*` (from #96) | | in progress |
| 18 | The notebook | `claude/port-notebook-*` (from #96) | | in progress |
| 20, 22, 23 | Tutorial, audio, parity playtest | | | not started (start after 13-18) |
| - | Restyle panels ported before the UI-parity rule | | | not started |
| 16 | The pond and fishing | `claude/port-pond-1a5973` | #97 | in review |
| 11-15, 17-20, 22, 23 | | | | not started |
| 11 | Biscuit the cat | `claude/port-cat-0d5bed` | #98 | in review |
| 12-20, 22, 23 | | | | not started |
| 14 | Visitors outside | `claude/port-visitors-fcbac6` | #99 | in review |
| 11-13, 15-20, 22, 23 | | | | not started (11, 12, 16, 19 may be in progress, see `gh pr list`) |
| 19 | Decorating and movable decor | `claude/port-decor-7c5c09` | draft | in review |
| 11-18, 20, 22, 23 | | | | not started |

`gh pr list --search "Port PR"` shows the real numbers and branches.

## Resuming someone else's PR (tokens ran out, end of day)
Every port session opens a **draft PR right after its first commit**, pushes after each working step, and keeps a
**"Status" section** in the PR description: what is done, what is left, how to run its check. So to take one over:
1. `git fetch`, then `gh pr checkout <number>`.
2. Setup if this machine hasn't got it yet: Godot 4.7.2 exactly, `node godot/tools/sync_assets.mjs`,
   `godot_console --path godot --headless --import` (details in `README.md`).
3. Start a fresh Claude session with: "Continue port PR <n> (`godot/PORT.md` item <n>). Read the Status section of
   GitHub PR #<number> and `godot/PORT_STATUS.md`, then finish what is left."
4. Before stopping, push, and update the PR's Status section.

## Rules for parallel port sessions
- Each system is its own script (`fire.gd`, `guests.gd`, `cooking.gd`, `sky.gd`...). Shared files only get a one-line
  hook: `mountain_inn.gd` adds the node, `main.gd` calls a `check_<system>.gd` from the `--check` chain,
  `sync_assets.mjs` adds a name to the list, `README.md` gets its own section.
- Never edit another open PR's own script; if you need something from it, note it in your PR's Status.
- All four checks must exit 0: `-- --check`, `-- --inn --check`, `-- --road --check`, `-- --title --check`.
- Godot's re-import rewrites `.import` files with only line-ending changes; don't commit those.
