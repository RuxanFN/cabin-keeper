# Tree felling, PR 1 (hits and the fall): implementation plan

> Executed natively with superpowers:executing-plans, one session, no subagents (Kevin's rule).

**Goal:** every blow carves the trunk, the swing and impact have weight, and the pine falls, lies there and is cut up.

**Architecture:** the yard pines move from `chopping.gd` into `Felling`. Each pine is three meshes made in Blender from
Kevin's tree (foot, bole, crown). `TrunkCut` rebuilds the bole from its wounds and splits it into stump and butt at the fall.

**Tech stack:** Godot 4.7.2, GDScript, Blender 5.3 (Steam).

**Spec:** `docs/superpowers/specs/2026-12-19-tree-felling-design.md`

## Global constraints

- Godot files only, never `cabin-keeper.html`. The block's swing and the axe pad do not change.
- No wood chips: snow and bark dust only. No ElevenLabs. Kevin's source tree and the wild pines do not change.
- `n.treeHp` starts at 5, or 4 with the sharp axe. In this PR every blow does 1.0 of work.
- Two checks: `--inn --check` and `-- --check`. Every run has a timeout and `--audio-driver Dummy --screen 1`.

## What reading the code changed from the spec

- Only `g` is written to disk, never `n`, so a night in progress is not saved to disk. The cuts and fallen pines live in
  `n.pines`, which brings the yard back when the scene is rebuilt in the same night.
- The boughs are lifted up a longer bare trunk (the old pine's way, `grow(lift=)`), not cut off: no holes in the crown.
- The growth rings are drawn through the wood by the bole's shader, so every cut shows them, whatever its angle. The root
  flare is the tree's own.

## Review focus

- E pressed during a swing, or while the pine is falling: ignored.
- The axe put away in mid-swing: no blow, no error.
- A pine with every direction blocked: it still falls, the least bad way, never through the cabin.
- A new night while a pine is falling or lying: it stands again, whole.
- The scene rebuilt with a pine half cut or lying: it comes back like that.

## Tasks

1. **Trimmed pines.** `build_tripo_pines.py`: `Tree_yard1`, `Tree_yard2` as `<name>Foot`, `<name>Bole`, `<name>Crown` in
   `yard_pines.glb`. The bole is a grid, `SEG` round by `ROWS` up, painted from the tree. Asserts: bare trunk over the band.
2. **`trunk_cut.gd`** (`TrunkCut`): `static bole(arrays, wounds) -> ArrayMesh`, `static split(arrays, wounds, y) -> [stump, butt]`,
   `static strike(wounds, ang, y, depth) -> int`. A wound is `[ang, y, depth]`. Shader `trunk_cut.gdshader`.
3. **`felling.gd`** (`Felling`): `start_swing(i)`, `hit_tree(i, ang, y)`, `fall_dir(i, want) -> Vector2`, `cut_up(i)`.
   `chopping.gd` loses the pines and lets only one of the two swing at a time.
4. **`hands.gd`:** `axe_pose.q` (a full turn) and `axe_pose.left` (the second hand).
5. **Impact:** 60 ms stop of the axe, kick, shudder, snow, sound by depth. **Fall:** hinge at the cut, timed so the recorded crash lands with it.
6. **Checks** in `check_felling.gd`, the callers, `tools/fell_shots.gd`, README notes, pull request.
