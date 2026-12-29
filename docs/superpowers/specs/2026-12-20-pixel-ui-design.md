# Pixel-art UI: wood and paper

> **The look was replaced on 2026-12-29 (Kevin):** see-through panels like Biscuit's list, not paper and planks. See "See-through UI" in `godot/README.md`. The layout and pixel-grid rules below still hold.

Kevin's pick, 2026-12-20. Godot 2.0 only. Mockup: `godot/screenshots/pixel_ui/mockup.png` (right column; left is the rejected look).

## Why

Only the logo and the Continue sign are real pixel art. Every other screen still has the 1.0 web look: smooth orange
buttons, rounded bars, thin floating text. The UI should look like the logo, feel cute and cozy, and sell the game in
Steam screenshots.

## Goals

- Panels are cream paper in a wood frame with snow and a holly sprig. Buttons are small planks like the Continue sign.
- The HUD keeps floating over the scene, with pixel icons and chunky bars.
- One pixel size on every screen, scaled in whole steps.
- A hand-drawn pixel icon for every carried item and shop upgrade.
- Small touches of life: buttons dip and shed snow, the heart beats when you are cold.
- A text size setting, and HUD text that reads on bright snow.

Not changing: what each screen does, its controls and wording, the logo, the Continue sign, the KC splash, the
handwritten notebook pages, and 1.0.

This would be a failure if the HUD hid the fire or the cat, long text became hard to read, or pixels came out at mixed sizes.

## Approaches

| | Trade-off |
|---|---|
| A. Everything on wood planks | Closest to the logo. Covers the view, blends into the log walls, and grain runs through the text. |
| **B. Floating HUD, paper panels in wood frames (picked)** | Keeps the view open and the text readable. Needs a second material, paper. |

How it is drawn: by code into small images, scaled up unsmoothed, as `ui/sign_btn.gd` already does. Separate PNG art would
need redrawing for every size; smooth `StyleBoxFlat` boxes cannot look like the logo.

## The look

- **Colours:** the logo's, from `SignBtn` (outline `#2E1E1A`, wood, snow, cream, gold, holly), plus paper `#FAECD0`, paper
  line `#E8D0A8`, ink `#4A2E24` and soft ink `#704A34`.
- **Pixel size:** 2 screen pixels up to 1080p and on Steam Deck, 3 at 1440p, 4 at 4K (window height / 480, rounded down,
  at least 2; it was height / 360 until Kevin found it too big, 2026-12-21). Today the HUD is the same few pixels on every screen, so it is tiny at 1440p and above; this fixes that.
- **Text:** Silkscreen, only at whole multiples of its 8-pixel grid, for all text (Kevin, 2026-12-25;
  sentences were Nunito until then), in ink on paper and cream over the scene. Both grow with the pixel size.
- **Buttons:** a plank with a lit top edge, dark lower edge and drop shadow. Main buttons carry snow. Selected: lighter wood
  and gold letters. Pressed: drops one pixel and sheds a little snow. Disabled: pale, flat wood.
- **Sliders, switches, tabs, scrollbars and key caps** are drawn from the same wood.
- **HUD:** a dark pixel outline on text and icons, plus a soft dark backing that only fades in when the scene behind is
  bright. No boards. Hotbar tiles are small wood squares; the picked one is lighter and raised.
- **Motion** is in whole pixels.
- **Text size:** Normal, Large or Largest, in Settings > Graphics, saved with the other settings. It grows the text; panels
  make room or scroll.

## How it is built

- `ui/pixel_ui.gd` (`PixelUi`) is the one shared place: the pixel size, the plank, paper-frame, bar and tile styles, and
  icon loading. `SignBtn`'s palette moves there, so there is one copy.
- `UiStyle`, `MenuBtn`, `BuyBtn` and `KbdLine` keep their names and calls and change how they draw, so every screen that
  uses them picks up the look.
- Existing icons in `assets/px/` are kept. Missing ones are added there in the same 16x16 style. The four smooth SVG icons
  in `assets/ui/` are replaced.
- Screens size themselves when opened. The HUD rebuilds when the window or text size changes.

## Order: three PRs, each playable

1. **Menus:** the shared style, title menu, save slots, settings (with text size), pause and shop, plus icons for every shop row.
   `CLAUDE.md` and `PORT.md` change from "the UI must look like 1.0's" to this design.
2. **HUD:** bars, clock and coins, hotbar, prompts, key hints, guest card, warnings, car HUD, item icons, bright-snow backing.
3. **The rest:** decorating, guide, morning ledger, tutorial cards, conversations, speech bubbles, mini-game pads, loading
   tips, arcade and car radio panels, cheats.

Between PRs the game mixes old and new screens.

## Checks

Each PR: fresh screenshots of every changed screen at 720p and 1440p, a look for clipped or overlapping text at Largest, and
one check, for the scene the PR touches (PR 1 ran two, under the old rule). A new assert covers the pixel size at 720p, 800p, 1080p, 1440p and 4K.

## Left to the builder

Exact icon drawings, spacing, grain, and how the HUD judges that the scene is bright (simplest method that does not cost frames).
