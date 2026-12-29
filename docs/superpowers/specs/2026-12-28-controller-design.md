# Controller, changeable keys and rumble

Kevin, 2026-12-28. From [[Wish list]].

**Why:** Steam players expect to plug in a controller (or use a Steam Deck) and to change keys.

## How it works
`scripts/keys.gd` (autoload `Keys`) stands between the devices and the game. The game keeps asking for its own keys (E, F, J...).

- **Controller:** each button is sent into the game as the key it stands for, by where the player is (walking, driving, a menu, the guitar, the arcade, a photo). Sticks walk and look; the triggers are the two mouse buttons, or the pedals.
- **Changed keys:** a real key is swapped for the game's key on the window's signal, before anything reads it. Picking a key that is taken swaps the two, so no action is ever left without one. Esc and F11 stay.
- **Prompts:** every key cap follows the device used last, and shows a changed key's own name.
- **Rumble:** tied to a few sounds (`Keys.RUMBLE`), with a switch in Settings.

## Other ways
- An action for every input, read in every file: about 45 keys in 35 files and every mini-game. Much more to break, same result for the player.
- Steam Input only: nothing outside Steam, and wrong prompts.

## Not in it
Mouse buttons on other keys, choosing controller buttons in the game (Steam does it), aim help.
