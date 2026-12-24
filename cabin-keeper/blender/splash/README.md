# The KC Interactive splash
Biscuit and the snow globe, rendered with Cycles and played by `godot/scripts/boot.gd` and `splash.gd`. Run everything from the repo root.

1. **Biscuit's acting** (`boop3.gd` the story, `boop4.gd` the two waiting loops): keyed by hand, sprung, baked from the game's own rig.
   Copy one over `godot/tools/cat_shots.gd`, run `godot_console --path godot --audio-driver Dummy --fixed-fps 30 -- --inn --cat-shots <any folder>`,
   then restore `cat_shots.gd` from git. Writes `cat_act*` and `cat_loops*` here (not in git, about 45 MB).
2. **Frames** (`h.py`, which runs `h_fur.py` her coat, `h_scene.py` the globe, room and timing, `h_props.py`, `h_end.py` camera and render):
   `blender.exe -b --factory-startup --python cabin-keeper/blender/splash/h.py -- <out> 1920 1080 96 0-192`, and with `CLIP=l1` (at rest)
   and `CLIP=l2` (looking at you) in the environment, range `-15-90`. About 8 s a frame on an RTX 4080.
3. **Pack** (`pack.py`, graded by `grade.py`): `python cabin-keeper/blender/splash/pack.py <story> <l1> <l2> godot/assets/splash/globe.bin`.
4. **Sound**: `python cabin-keeper/blender/splash/stems.py godot/assets/splash` (the mix is in `sound2.py`; the fire is the game's own recording).

Moving the tap, the dive or the lights means changing the timing in `h_scene.py`, `boop3.gd`, `sound2.py` and `splash.gd` together.
