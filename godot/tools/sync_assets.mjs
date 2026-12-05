// Copies the 1.0 game's models into the Godot project as .gltf (they are glTF JSON with embedded buffers already).
// Run from anywhere: node godot/tools/sync_assets.mjs. The copies are gitignored; cabin-keeper/assets stays the source.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url));
const from = path.join(here, '..', '..', 'cabin-keeper', 'assets');
const to = path.join(here, '..', 'assets', 'models');
for (const name of ['cabin', 'people', 'trees', 'furniture', 'decor', 'extras', 'items', 'props', 'pond']) {
for (const name of ['cabin', 'people', 'trees', 'furniture', 'decor', 'extras', 'items', 'props', 'cat']) {
  fs.copyFileSync(path.join(from, name + '.json'), path.join(to, name + '.gltf'));
  console.log('copied', name + '.gltf');
}
// Music tracks and the fireplace loop (title, splash crackle) go to godot/assets/music and godot/assets/sfx.
for (const [dir, files] of [['music', ['cozy-winter.mp3', 'lofi-winter.mp3', 'winter-morning.mp3']], ['sfx', ['fireplace.mp3']]]) {
  fs.mkdirSync(path.join(here, '..', 'assets', dir), { recursive: true });
  for (const f of files) {
    fs.copyFileSync(path.join(from, dir, f), path.join(here, '..', 'assets', dir, f));
    console.log('copied', dir + '/' + f);
  }
}
