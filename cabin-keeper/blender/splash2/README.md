# The KC Interactive splash

121 frames at 30 fps, 2560x1440, made from the game's own cat, cabin, pines, lantern, string lights and candles. The first version is in `../splash/`.

1. Run `build.py` inside Blender 5.3 (Text editor, or the MCP server). It builds the whole scene, in named collections, from `room.py`,
   `globe.py`, `cozy.py` (string lights, candles, the picture, the cocoa's steam), `biscuit.py` (keys from `biscuit_pose.json`, which `biscuit_pose.gd` writes from the game's cat rig), `snow.py`,
   `world.py` and `shot.py` (camera, lights, render settings). Save it here as `kc_splash.blend` (not in git).
2. Render: `blender -b kc_splash.blend -P render.py -- <this folder>/frames 100 <samples>`. A half-size preview: `preview 50 32`.
   To make her keys again (after a change to her rig), see the top of `biscuit_pose.gd`; the picture on the wall: `python picture.py`.
3. `python pack.py` writes `godot/assets/splash/globe.bin`; `python sound.py` writes `splash.wav`.
4. The Godot logo screen: `godot_screen.py`.
5. After packing new frames, `python blink.py` cuts her shut lids for the waiting first frame (`godot/shaders/splash_idle.gdshader`, whose
   positions are the first frame's pixels: check them too if the shot changed).

It ends in solid snow, never on a cabin of its own: the game's live menu comes out of that (`splash.gd CUT` is the last frame). The paw's
tap (frame 34) is timed in `snow.py` and `sound.py` too, and the dive's start (`shot.py GO`) in `boot.gd DIVE`.
