// Copies the 1.0 game's models into the Godot project as .gltf (they are glTF JSON with embedded buffers already).
// Run from anywhere: node godot/tools/sync_assets.mjs. The copies are gitignored; cabin-keeper/assets stays the source.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url));
const from = path.join(here, '..', '..', 'cabin-keeper', 'assets');
const to = path.join(here, '..', 'assets', 'models');
for (const name of ['cabin', 'trees', 'furniture', 'decor', 'extras', 'items', 'props', 'pond', 'cat', 'notebook']) {
  fs.copyFileSync(path.join(from, name + '.json'), path.join(to, name + '.gltf'));
  console.log('copied', name + '.gltf');
}
// The fireplace loop (title, splash crackle) goes to godot/assets/sfx.
fs.mkdirSync(path.join(here, '..', 'assets', 'sfx'), { recursive: true });
fs.copyFileSync(path.join(from, 'sfx', 'fireplace.mp3'), path.join(here, '..', 'assets', 'sfx', 'fireplace.mp3'));
console.log('copied', 'sfx/fireplace.mp3');
// 1.0's three songs are gone from 2.0; the copies this script used to make are gitignored and would still be exported.
for (const f of ['cozy-winter.mp3', 'lofi-winter.mp3', 'winter-morning.mp3'])
  for (const ext of ['', '.import']) fs.rmSync(path.join(here, '..', 'assets', 'music', f + ext), { force: true });
