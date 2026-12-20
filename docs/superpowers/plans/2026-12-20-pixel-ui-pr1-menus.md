# Pixel UI PR 1: menus

> Built inline in one session (superpowers:executing-plans). Spec: `docs/superpowers/specs/2026-12-20-pixel-ui-design.md`.

**Goal:** the title, saves, settings, pause and shop in the wood-and-paper look, with a text size setting and an icon on every shop row.

**Architecture:** `ui/pixel_ui.gd` (`PixelUi`) holds the palette, the pixel size and one shared `Theme` whose boxes are painted
into small images and scaled up in whole steps. Screens use its type variations, so a window or text size change refills the theme
and every open menu follows. `MenuBtn` and `BuyBtn` keep their constructors.

**Constraints:** pixel size `max(2, min(height / 360, width / 640))`; Silkscreen only at multiples of 8 x a whole step; Nunito for
sentences; wording, controls, logo and Continue sign unchanged.

## Tasks
- [ ] `ui/pixel_ui.gd`: `step_for(size) -> int`, `px()`, `theme()`, `refresh()`, `fit(control, art_size, sep, with_text)`, `panel()`,
  `label(text, variation, align)`, `icon(name)`, `key(text)`, `wire(button)`. `SignBtn` takes its palette from here.
- [ ] `ui/menu_btn.gd`, `ui/buy_btn.gd`: planks from the theme; dip and shed snow when pressed; the main button's flame flickers.
- [ ] `scripts/title.gd`, `scripts/pause_menu.gd`: every view but the main one in a paper panel.
- [ ] `ui/settings_panel.gd`, `GameState.SETTINGS_DEF.text`: wood sliders, switches and tabs; Text size (Normal, Large, Largest).
- [ ] `ui/upgrade_board.gd` and `tools/bake_shop_icons.py`: shop rows with icons (`assets/px/up_<id>.png`).
- [ ] `check_upgrades.gd`: the pixel size at 720p, 800p, 1080p, 1440p and 4K; every upgrade has an icon.
- [ ] `CLAUDE.md`, `PORT.md`, `README.md`: the new UI rule and a system note.

## Review focus
- Text size or window changed while a menu is open: it relays out without reopening.
- Largest text at 720p: nothing clipped, Back still reachable (the lists scroll).
- A locked or sold-out shop row: says why, cannot be bought.
- Other screens that use `MenuBtn`/`BuyBtn` (decorate, morning, cheats, town shops) still fit.
- Keyboard only: focus visible on every control.
