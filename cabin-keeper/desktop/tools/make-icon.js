// Draws the app icon (a green tile with a little spreadsheet on it) and writes build/icon.ico + app/icon.png.
const fs = require('fs'), path = require('path'), zlib = require('zlib');

function render(size) {
  const ss = 4, N = size * ss, buf = new Float32Array(N * N * 4);
  const put = (x, y, c) => { const i = (y * N + x) * 4; const a = c[3]; for (let k = 0; k < 3; k++) buf[i + k] = buf[i + k] * (1 - a) + c[k] * a; buf[i + 3] = buf[i + 3] * (1 - a) + a; };
  const rrect = (x0, y0, x1, y1, r, c) => {
    for (let y = Math.max(0, Math.floor(y0 * N)); y < Math.min(N, Math.ceil(y1 * N)); y++)
      for (let x = Math.max(0, Math.floor(x0 * N)); x < Math.min(N, Math.ceil(x1 * N)); x++) {
        const px = (x + .5) / N, py = (y + .5) / N;
        const dx = Math.max(x0 + r - px, 0, px - (x1 - r)), dy = Math.max(y0 + r - py, 0, py - (y1 - r));
        if (dx * dx + dy * dy <= r * r) put(x, y, c);
      }
  };
  const hex = (h, a = 1) => [parseInt(h.slice(1, 3), 16) / 255, parseInt(h.slice(3, 5), 16) / 255, parseInt(h.slice(5, 7), 16) / 255, a];
  const night = hex('#1B2440'), snow = hex('#F4F0E8'), wood = hex('#8A5A36'), dark = hex('#4A2E1B'), glow = hex('#FFC46B'), smoke = hex('#C9D2E2', .9);
  rrect(0.03, 0.03, 0.97, 0.97, 0.2, night);                 // night tile
  for (const [x, y] of [[.2,.2],[.75,.16],[.6,.3],[.3,.38],[.85,.42],[.14,.55]]) rrect(x, y, x + .025, y + .025, .012, snow);
  rrect(0.03, 0.74, 0.97, 0.97, 0.12, snow); rrect(0.03, 0.74, 0.97, 0.85, 0, snow); // snowy ground
  rrect(0.58, 0.3, 0.68, 0.5, 0.01, dark);                   // chimney
  rrect(0.62, 0.17, 0.7, 0.25, 0.04, smoke); rrect(0.66, 0.1, 0.72, 0.16, 0.03, smoke);
  rrect(0.24, 0.52, 0.76, 0.78, 0.02, wood);                 // cabin walls
  for (let i = 0; i < 26; i++){ const t = i / 25, w = 0.31 * (1 - t); rrect(0.5 - w - .03, 0.5 - t * 0.2, 0.5 + w + .03, 0.5 - t * 0.2 + 0.018, 0, snow); } // snowy roof
  rrect(0.31, 0.58, 0.45, 0.68, 0.015, glow);                // warm window
  rrect(0.375, 0.58, 0.385, 0.68, 0, dark); rrect(0.31, 0.625, 0.45, 0.635, 0, dark);
  rrect(0.54, 0.6, 0.66, 0.78, 0.02, dark);                  // door
  // downsample
  const out = Buffer.alloc(size * size * 4);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    let r = 0, g = 0, b = 0, a = 0;
    for (let j = 0; j < ss; j++) for (let i = 0; i < ss; i++) { const k = ((y * ss + j) * N + x * ss + i) * 4; r += buf[k]; g += buf[k + 1]; b += buf[k + 2]; a += buf[k + 3]; }
    const n = ss * ss, o = (y * size + x) * 4, al = a / n;
    out[o] = al ? Math.round(r / n / al * 255) : 0; out[o + 1] = al ? Math.round(g / n / al * 255) : 0; out[o + 2] = al ? Math.round(b / n / al * 255) : 0; out[o + 3] = Math.round(al * 255);
  }
  return out;
}
function png(size, rgba) {
  const crcT = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; return c; });
  const crc = b => { let c = -1; for (const x of b) c = crcT[(c ^ x) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
  const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([l, td, c]); };
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(size, 0); ihdr.writeUInt32BE(size, 4); ihdr[8] = 8; ihdr[9] = 6;
  const raw = Buffer.alloc(size * (size * 4 + 1));
  for (let y = 0; y < size; y++) rgba.copy(raw, y * (size * 4 + 1) + 1, y * size * 4, (y + 1) * size * 4);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}
const sizes = [16, 24, 32, 48, 64, 128, 256];
const pngs = sizes.map(s => png(s, render(s)));
const header = Buffer.alloc(6); header.writeUInt16LE(0, 0); header.writeUInt16LE(1, 2); header.writeUInt16LE(sizes.length, 4);
let offset = 6 + 16 * sizes.length;
const dir = Buffer.concat(sizes.map((s, i) => { const e = Buffer.alloc(16); e[0] = s === 256 ? 0 : s; e[1] = s === 256 ? 0 : s; e.writeUInt16LE(1, 4); e.writeUInt16LE(32, 6); e.writeUInt32LE(pngs[i].length, 8); e.writeUInt32LE(offset, 12); offset += pngs[i].length; return e; }));
const root = path.join(__dirname, '..');
fs.writeFileSync(path.join(root, 'build', 'icon.ico'), Buffer.concat([header, dir, ...pngs]));
fs.writeFileSync(path.join(root, 'app', 'icon.png'), pngs[sizes.indexOf(256)]);
console.log('Wrote build/icon.ico and app/icon.png');
