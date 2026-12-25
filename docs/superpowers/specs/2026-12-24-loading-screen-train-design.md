# The train on the loading screen

Picture plus real train picked by Kevin, 2026-12-24. Built the same day. The train itself: [[2026-12-24-valley-train-design]].

![[valley-train/loading-screen.jpg]]

## Why
The loading screen shows the inn, which the title screen has just shown. The valley train is one of the best sights in the game, so the wait should show it off.

**Not in this:** the splash, the title screen, or the train's hours in the game.
**It fails if** the train slides over the bridge like a sticker, stutters, the picture looks blurry, or the load gets noticeably longer.

## What you see
- The valley from the lookout on a clear night: stars, moonlit peaks, bridge lamps, the train with lit windows and steam.
- The train is already coming into view as the screen fades in and rolls at its own speed (10 m/s) until the game is ready. If a slow load outlasts the crossing, the next one comes the same way (Kevin, 2026-12-25: never backwards).
- Light snow in front and a very slow zoom. One soft, distant whistle.
- Always the same clear night, whatever the weather or hour in the save.

## Approaches
- **A picture of the valley with the real train on it (chosen).** Sharp, quick to load, and the train can keep moving through the swap to the game. The camera angle is fixed.
- **A recorded video.** Free camera, but Godot's own format (Ogg Theora) is soft on night skies and snow, and it must be recorded again whenever the valley changes.
- **The real valley, live.** It is part of what is being loaded, so the player would wait for the loading screen itself.

## How it works
- **The pictures** come from the game, at 3840 pixels wide or more, with extra width for ultrawide screens: the valley with its bridge and no train, and a cut-out of whatever stands in front of the track (the near parapet, any trees). A dev flag takes both again when the valley changes, and saves the camera beside them, so train and picture cannot disagree.
- **The train** is the game's own model and code (`ValleyTrain`), without its bridge, hours or place in the world. It is drawn in a small world of its own (`SubViewport`), through the saved camera, between the two pictures.
- **`loading_screen.gd`** shows these layers in place of its camera on the title's inn. The title's 3D view stops drawing meanwhile, which leaves more of the graphics card for loading. The loading steps are not changed.
- The still that covered the swap is gone: the train rolls on through it. The load takes 20 to 26 s at 1920x1080, as before. It still holds a frame now and then; the longest was 0.7 to 1 s, the sled run's build, which is now made ahead on a worker thread and spread over frames.
- The train is loaded while the title is up, on a worker thread, so neither the splash nor the click on Play waits for it. The game needs the same files anyway.

## Order of work
1. **Smoothness first:** a rough version with a plain screenshot, timed through a real load. If the train visibly stutters, stop and show Kevin before making the final pictures.
2. The final pictures and the cut-out, then snow, zoom and whistle.
3. The title check also fails if the train is missing, does not move, or is left behind after the load.

## Checks
- `--title --check`, once, before the merge.
- Real pictures at 16:9 and ultrawide: early, middle and late in the load, with a close-up of the wheels on the bridge.
- Load time before and after, measured the same way.

## Polish pass (Kevin's list, 2026-12-24)
- **Light:** a golden headlight beam, a soft glow round the headlight (the carriages' windows are lit but light nothing around them: Kevin, 2026-12-24), steam that spreads and thins out over the carriages.
- **Depth:** blue haze by real distance, far mountains a little softer and greyer, northern lights that drift and breathe, snow in three depths.
- **Camera:** 6% in over a minute, then as slowly back, so a long load never sees it stop.
- **Tip:** words 20% larger in warm off-white, on a soft dark corner.
- **Progress:** a pixel railway instead of the bulbs. Gold behind the engine, dull blue ahead, a snowy halt with a signal that turns green when the game is ready.
- **No waiting for show:** the engine's last stretch plays while the picture fades into the game.

## My calls, not yet confirmed
Night rather than day; the lookout's angle; the inn view goes away entirely; the whistle sounds once.
