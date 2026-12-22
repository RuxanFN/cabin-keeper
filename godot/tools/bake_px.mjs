// Bakes 1.0's hand-drawn pixel sprites (PXS, drawn by pxSprite in cabin-keeper.html) to PNGs in godot/assets/px/,
// as PORT.md's UI section plans. The sprites are plain data plus one pure function, so they run in Node's vm: no browser.
// Run: node godot/tools/bake_px.mjs   (re-run only if 1.0's sprites change; the PNGs are committed)
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const html = fs.readFileSync(path.join(here, '../../cabin-keeper/cabin-keeper.html'), 'utf8').split('\n');
const from = html.findIndex(l => l.startsWith('const PXP = {'));
const to = html.findIndex(l => l.startsWith('const _pxsCache'));
if (from < 0 || to < from) throw new Error('PXP .. _pxsCache not found in cabin-keeper.html');
const ctx = {};
vm.runInNewContext(html.slice(from, to).join('\n') + '\n;globalThis.out = { PXS, pxSprite };', ctx);
const { PXS, pxSprite } = ctx.out;
// 2.0-only sprites in the same palette (PXP), outlined by the same pxSprite: the car HUD's fuel can and speedometer
Object.assign(PXS, {
  fuel:['.s..........', '.sS..ssss...', '..sS.s..s...', '..RRRRRRRRR.', '.RrrRRRRRRRq', '.RrRrRRRRrRq', '.RrRRrRRrRRq', '.RrRRRrrRRRq', '.RrRRrRRrRRq', '.RrRrRRRRrRq', '.RRRRRRRRRqq', '..qqqqqqqqq.'],
  gauge:['....aaaa....', '..aassssaa..', '.asSRSSSSsa.', '.asSSRSSSSa.', 'asSSSSRSSSsa', 'asSSSSSyySsa', 'asSSSSSyySsa', 'asSSSSSSSSsa', '.asSSSSSSsa.', '..aSddddSa..', '...ad..da...'],
});

const crcTable = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = b => { let c = 0xFFFFFFFF; for (const x of b) c = crcTable[(c ^ x) & 255] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; };
const chunk = (type, data) => { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([len, td, c]); };
const rgba = s => {
  let m = /^#([0-9a-f]{6})$/i.exec(s); if (m){ const v = parseInt(m[1], 16); return [v >> 16, (v >> 8) & 255, v & 255, 255]; }
  m = /^rgba?\(([^)]+)\)$/.exec(s); if (m){ const p = m[1].split(',').map(Number); return [p[0], p[1], p[2], Math.round((p[3] ?? 1) * 255)]; }
  throw new Error('colour ' + s);
};
function png(grid){
  const N = grid.length, raw = Buffer.alloc(N * (1 + N * 4));
  grid.forEach((row, y) => row.forEach((c, x) => { if (c) Buffer.from(rgba(c)).copy(raw, y * (1 + N * 4) + 1 + x * 4); }));
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(N, 0); ihdr.writeUInt32BE(N, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
const dir = path.join(here, '../assets/px');
fs.mkdirSync(dir, { recursive: true });
let n = 0;
for (const name of Object.keys(PXS)){ if (name.startsWith('w_')) continue; /* bake_weather_icons.py draws these */ const g = pxSprite(name); if (!g) continue; fs.writeFileSync(path.join(dir, name + '.png'), png(g)); n++; }
console.log(`baked ${n} sprites to ${path.relative(process.cwd(), dir)}`);
