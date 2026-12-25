# Vinyl shelf and record player

Kevin, 2026-12-25: a shelf where you choose which record to play, you have to put it on the record player, and you can choose from the whole soundtrack. Approved the same day.

**Today:** E on the gramophone skips to the next of 15 songs in a fixed order. Nothing is chosen, nothing is handled.

## Approaches
1. **Lean in and flip (picked):** E at the shelf moves the view close; A/D slides sleeves out one by one with cover and title; E takes one. Shows the art, works on a small shelf.
2. Point at spines: quicker, but 15 thin spines are fiddly to aim at.
3. A paper list of titles: fastest, least like handling records.

## Design
- **Shelf:** a new Blender model on the back wall by the gramophone. It comes with the player (Teodor's gift or the record shop), fully stocked.
- **Records:** all 15 songs, the 12 of the soundtrack and the 3 older ones, each with its own cover.
- **Carrying:** the record you pick is in your mittens, as a carried thing in the hotbar; X puts it away. One at a time.
- **Playing:** E at the gramophone puts it on: disc down, needle down, the song starts and the disc turns. A record already on comes back to your hands. E with empty hands on a playing record takes it off.
- **Returning:** E at the shelf with a record in hand puts it back.
- **Song over:** the needle lifts and the night's own music returns. The record stays on; E plays it again.
- **Guests** who wished for music are happy once a record plays, as before.

## My calls
- The sleeve of the record on the player stands on top of the shelf, face out, so you see what is on.
- The player comes with "Cozy winter" on it, so E works at once (the tutorial's wish for music needs it).
- What is on the player is saved (`g.platter`). A record in your hands goes back to the shelf with a new night (`n.vinyl`).
- Leaning in is a menu to the rest of the game, like the shop: the clock waits.

**Not in it:** buying records one by one, repeat or shuffle, music that comes from the horn's direction.
