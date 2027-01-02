# Cabin Keeper vault

Shared design notes for **Cabin Keeper 2.0**, the new Godot 4.7.2 game in `godot/`. Not 1.0 (the frozen Three.js game): leave 1.0 out of this vault. Lives in the repo at `docs/`; open that folder as an Obsidian vault.

## Where things go
- `superpowers/specs/`: design docs, one per feature, `YYYY-MM-DD-name-design.md`.
- `superpowers/plans/`: implementation plans, `YYYY-MM-DD-name.md`.
- `WORLD_DESIGN.md`, `PERF.md`: the seamless world plan and performance numbers.
- `History/`: the old 1.0-to-2.0 port docs ([[PORT]], [[PORT_STATUS]], [[HANDOFF]], [[PARITY]]). Not needed for new work.
- `Notes/`: everything else: ideas, decisions, playtest notes, research. New notes land here.

## Rules
- Link notes with `[[wikilinks]]`; link a spec from its plan and back.
- Decisions go in a note with the date and who decided (Kevin, Christian).
- Code-side docs stay in `godot/` (`README.md`, `BUGS.md`, `TOWN_LIFE_STATUS.md`); this vault points to them, it does not copy them.

## Index
- Specs: [[2027-01-01-husky-kennel-design]], [[2027-01-01-zipline-home-design]], [[2027-01-01-breakfast-and-goodbyes-design]], [[2026-12-28-ski-hill-design]], [[2026-12-26-living-snow-design]], [[2026-12-25-mountain-highway-design]], [[2026-12-24-road-look-design]], [[2026-12-24-car-wrecks-design]], [[2026-12-23-six-improvements-design]], [[2026-12-23-shooting-stars-design]], [[2026-12-23-town-smoke-birds-gusts-design]], [[2026-12-23-town-cars-design]], [[2026-12-23-town-routines-design]], [[2026-12-24-valley-train-design]], [[2026-12-24-loading-screen-train-design]], [[2026-12-22-fishing-village-design]], [[2026-12-21-biscuit-ai-design]], [[2026-12-20-pixel-ui-design]], [[2026-12-19-mechanic-garage-design]], [[2026-12-19-town-homes-design]], [[2026-12-19-town-aware-busy-design]], [[2026-12-19-tree-felling-design]], [[2026-12-19-car-dents-design]], [[2026-12-12-town-life-design]], [[2026-12-12-mountains-design]]
- To do: [[Wish list]] (the current list; finished items are deleted)
- Decisions: [[Inn layout]] (which part of the room is for what)
- Ideas: [[Cozy game ideas]], [[Sound effects ideas]], [[Airstrip idea]] (parked)
- Open bugs: `godot/BUGS.md`
- Town-life status: `godot/TOWN_LIFE_STATUS.md`
