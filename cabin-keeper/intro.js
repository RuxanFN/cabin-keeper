/* =========================================================
   Cabin Keeper: the opening.
   Five pixel-art scenes painted in code, then scaled up by a whole number so every art pixel is the same
   size on any screen. Nothing here touches the 3D scene or the save; the game hands in an audio adapter
   and gets a callback when the player continues or skips.

   How the art is made
   - Everything is painted into a "Paint" buffer as (material, light level) pairs, not colours.
   - Each material has a cool (moonlit) ramp and a warm (firelit) ramp of hand-picked colours.
   - A scene's light function adds levels and warmth per pixel, and the resolve step turns that into
     ramp colours with 2x2 ordered dithering at the edges. So window light on snow, firelight on logs and
     moonlight on peaks all come from the same small palette, and the scenes stay cohesive.
   ========================================================= */

export const INTRO_SEEN_KEY = 'cabin-keeper-intro-seen';

/* ---------- palette ---------- */
const rgb = h => { const n = parseInt(h.slice(1), 16); return (0xff000000 | ((n & 0xff) << 16) | (n & 0xff00) | (n >> 16)) >>> 0; };
const M = [null], MI = {};
function defMat(name, cool, warm = cool, opt = {}){
  if (cool.length !== warm.length) throw new Error('ramp length mismatch: ' + name);
  MI[name] = M.length; M.push({ name, cool:cool.map(rgb), warm:warm.map(rgb), n:cool.length, bayer:!!opt.bayer });
}
// night sky, top to horizon
defMat('sky', ['#090818', '#0d0c20', '#111129', '#161633', '#1b1c3e', '#212349', '#282a54', '#30315e', '#3a3868', '#463f71', '#544779', '#634f80'], undefined, { bayer:true });
// moonlit snow, and the same snow in window light
defMat('snow',
  ['#14172e', '#1b2040', '#232a51', '#2e3762', '#3b4674', '#4c5986', '#617097', '#7b8aad', '#99a9c6', '#bccade', '#dfe7f2', '#f6f9fd'],
  ['#2a1824', '#3b2129', '#522c30', '#6b3a38', '#864b40', '#a15e49', '#bb7553', '#d38f61', '#e5ab76', '#f1c793', '#f9e0b8', '#fff4df']);
// far mountains seen through cold air
defMat('haze', ['#191a3a', '#1f2145', '#262950', '#2e325b', '#373c66', '#424771', '#4f527b', '#5e5f86', '#6f6e92', '#82809f'], undefined, { bayer:true });
defMat('rock', ['#0b0b1a', '#111226', '#181a31', '#20233d', '#2a2e4a', '#363a57'], ['#1a0f12', '#26161a', '#331f20', '#432a28', '#553631', '#6a453b']);
defMat('pine',
  ['#05080f', '#080d18', '#0c1322', '#111a2d', '#172338', '#1e2d44', '#273950'],
  ['#100a0a', '#1a110e', '#251912', '#322316', '#402e1b', '#4f3a20', '#5f4726']);
// round logs and planks outside (cool) / lit by a window or the hearth (warm)
defMat('log',
  ['#0c0910', '#130e17', '#1c1520', '#261c29', '#312431', '#3d2e3a', '#4a3943', '#58454d'],
  ['#1a0c09', '#2b140d', '#401f12', '#572b17', '#70391d', '#8c4b25', '#a8602f', '#c27a3d']);
// log end grain
defMat('grain',
  ['#1b1419', '#2a1f24', '#3a2c2e', '#4c3a39', '#5f4a45', '#735b52'],
  ['#3a1e12', '#5a2f18', '#7c4520', '#9e5f2c', '#bd7c3d', '#d69a52']);
defMat('stone',
  ['#0e0e16', '#161620', '#1f1f2b', '#2a2a37', '#363644', '#444352', '#53525f', '#64626e'],
  ['#1c1210', '#2b1c18', '#3b2821', '#4d352b', '#614536', '#775643', '#8e6a52', '#a68063']);
defMat('glass', ['#3a1408', '#5e230d', '#8a3812', '#b55419', '#d97624', '#f09b38', '#fbbf56', '#ffdc84', '#fff1bf']);
defMat('wax', ['#3b2a22', '#5e4637', '#8a6d55', '#b3977a', '#d6bd9d', '#efdcc0', '#fff4e2']);
defMat('paper', ['#3a2a22', '#5f4837', '#86694f', '#a88b69', '#c5aa84', '#dcc6a0', '#ece0c0', '#f7efdb']);
defMat('ink', ['#1b1214', '#2b1d1f', '#3d2a2a']);
defMat('iron', ['#08080c', '#101016', '#191920', '#24242c', '#30303a'], ['#140c0a', '#1f1410', '#2c1d16', '#3b281d', '#4b3425']);
defMat('rug',
  ['#0f0a14', '#170e1c', '#211325', '#2c172d', '#381c35', '#45223c', '#522843'],
  ['#1f0a0c', '#330f12', '#4c161a', '#661e21', '#812829', '#9b3631', '#b4483a']);
defMat('wool', ['#121620', '#1b2130', '#262e40', '#323c51', '#404b62', '#505b72'], ['#1e1712', '#30241a', '#463522', '#5d472c', '#765b37', '#8f7043']);
// extra rug wools, matched to the game's ringed rug
defMat('sage', ['#14160f', '#22271a', '#343d28', '#4a5739', '#62724c', '#7d8e62', '#98a87b']);
defMat('plum', ['#16101a', '#251a2b', '#382a3f', '#4d3b55', '#644f6c', '#7d6885', '#97839d']);
defMat('ochre', ['#22120c', '#3a1f14', '#56301e', '#764329', '#965936', '#b37147', '#cc8a5a']);
defMat('cream', ['#1a1c2c', '#2a2d40', '#3e4156', '#555870', '#6e7189', '#8a8da2'], ['#3c2a22', '#5e4434', '#836149', '#a8805f', '#c9a17a', '#e4c39b']);

/* ---------- small helpers ---------- */
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const ease = t => t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
function rng(seed){ let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map(v => (v + .5) / 16);
const bayer = (x, y) => BAYER[(y & 3) * 4 + (x & 3)];
const B2 = [.125, .625, .875, .375];
const b2 = (x, y) => B2[(y & 1) * 2 + (x & 1)];
// value noise
function hash2(x, y){ let h = Math.imul(x, 374761393) + Math.imul(y, 668265263) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
function vnoise(x, y){
  const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
  const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
  const a = hash2(xi, yi), b = hash2(xi + 1, yi), c = hash2(xi, yi + 1), d = hash2(xi + 1, yi + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
function fbm(x, y, oct = 5){ let s = 0, a = .5, f = 1, n = 0; for (let i = 0; i < oct; i++){ s += vnoise(x * f, y * f) * a; n += a; a *= .5; f *= 2.03; } return s / n; }
function ridged(x, y, oct = 5){ let s = 0, a = .5, f = 1, n = 0; for (let i = 0; i < oct; i++){ const r = 1 - Math.abs(vnoise(x * f, y * f) * 2 - 1); s += r * r * a; n += a; a *= .5; f *= 2.1; } return s / n; }

/* ---------- pixel buffers ---------- */
class Pix {
  constructor(w, h){
    this.w = w; this.h = h;
    this.c = document.createElement('canvas'); this.c.width = w; this.c.height = h;
    this.x = this.c.getContext('2d');
    this.img = this.x.createImageData(w, h); this.u = new Uint32Array(this.img.data.buffer);
  }
  commit(){ this.x.putImageData(this.img, 0, 0); return this; }
  set(x, y, c){ x |= 0; y |= 0; if (x >= 0 && y >= 0 && x < this.w && y < this.h) this.u[y * this.w + x] = c; }
  get(x, y){ x |= 0; y |= 0; return x >= 0 && y >= 0 && x < this.w && y < this.h ? this.u[y * this.w + x] : 0; }
  copyFrom(src){ this.u.set(src.u); }
}

class Paint {
  constructor(w, h){ this.w = w; this.h = h; this.m = new Uint8Array(w * h); this.l = new Float32Array(w * h); }
  put(x, y, mat, lvl){
    x |= 0; y |= 0; if (x < 0 || y < 0 || x >= this.w || y >= this.h) return;
    const i = y * this.w + x; this.m[i] = typeof mat === 'string' ? MI[mat] : mat; this.l[i] = typeof lvl === 'function' ? lvl(x, y) : lvl;
  }
  mat(x, y){ x |= 0; y |= 0; return x >= 0 && y >= 0 && x < this.w && y < this.h ? this.m[y * this.w + x] : 0; }
  lvl(x, y){ x |= 0; y |= 0; return x >= 0 && y >= 0 && x < this.w && y < this.h ? this.l[y * this.w + x] : 0; }
  span(y, x0, x1, mat, lvl){ for (let x = Math.round(x0); x <= Math.round(x1); x++) this.put(x, y, mat, lvl); }
  rect(x0, y0, x1, y1, mat, lvl){ for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) this.put(x, y, mat, lvl); }
  // scanline polygon fill with pixel centres
  poly(pts, mat, lvl){
    let y0 = Infinity, y1 = -Infinity; for (const p of pts){ y0 = Math.min(y0, p[1]); y1 = Math.max(y1, p[1]); }
    for (let y = Math.floor(y0); y <= Math.ceil(y1); y++){
      const yc = y + .5, xs = [];
      for (let i = 0; i < pts.length; i++){
        const a = pts[i], b = pts[(i + 1) % pts.length];
        if ((a[1] <= yc && b[1] > yc) || (b[1] <= yc && a[1] > yc)) xs.push(a[0] + (yc - a[1]) / (b[1] - a[1]) * (b[0] - a[0]));
      }
      xs.sort((p, q) => p - q);
      for (let k = 0; k + 1 < xs.length; k += 2) for (let x = Math.ceil(xs[k] - .5); x <= Math.floor(xs[k + 1] - .5); x++) this.put(x, y, mat, lvl);
    }
  }
  ellipse(cx, cy, rx, ry, mat, lvl){
    for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++){
      const dx = (x + .5 - cx) / rx, dy = (y + .5 - cy) / ry; if (dx * dx + dy * dy <= 1) this.put(x, y, mat, lvl);
    }
  }
  line(x0, y0, x1, y1, mat, lvl){
    const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
    for (let i = 0; i <= n; i++) this.put(Math.round(lerp(x0, x1, i / n)), Math.round(lerp(y0, y1, i / n)), mat, lvl);
  }
  // tidy noisy shading: each pixel takes the median level of its same-material neighbours, snapped to half steps
  tidy(r = 1){
    const W = this.w, H = this.h, out = new Float32Array(this.l), buf = [];
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++){
      const i = y * W + x, m = this.m[i]; if (!m) continue;
      buf.length = 0;
      for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++){ const xx = x + dx, yy = y + dy; if (xx < 0 || yy < 0 || xx >= W || yy >= H) continue; const j = yy * W + xx; if (this.m[j] === m) buf.push(this.l[j]); }
      buf.sort((a, b) => a - b); out[i] = Math.round(buf[buf.length >> 1] * 2) / 2;
    }
    this.l = out; return this;
  }
  /* Turn (material, level) into colours. light(x, y, o, m) may add levels (o.add) and warmth (o.w, 0..1). */
  resolve(pix, light, smoothLight = false){
    const W = this.w, o = { add:0, w:0 };
    for (let y = 0; y < this.h; y++) for (let x = 0; x < W; x++){
      const i = y * W + x, m = this.m[i];
      if (!m){ pix.u[i] = 0; continue; }
      const mm = M[m]; o.add = 0; o.w = 0;
      if (light) light(x, y, o, m);
      const L = this.l[i] + o.add;
      let idx;
      if (mm.bayer || (smoothLight && o.add !== 0)) idx = Math.floor(L + bayer(x, y));
      else { const q = Math.round(L * 2) / 2; idx = Math.floor(q + (((x + y) & 1) ? .5 : 0)); }
      idx = idx < 0 ? 0 : idx >= mm.n ? mm.n - 1 : idx;
      const w = Math.round(o.w * 4) / 4;
      pix.u[i] = (w > b2(x, y) ? mm.warm : mm.cool)[idx];
    }
    return pix.commit();
  }
}

/* ---------- reusable painted things ---------- */

/* A snowy pine, 16-bit style: stacked drooping tiers, dark on the shadow side, snow resting on each tier.
   side: +1 when the light comes from the right. */
function pine(P, x, base, h, { seed = 1, snow = 1, lit = 1, side = 1, lvl = 0, trunk = true } = {}){
  const r = rng(seed), tiers = Math.max(3, Math.round(h / 7.5)), top = base - h, w = h * .34;
  const tierH = (h * .9) / tiers;
  const trunkH = Math.max(2, Math.round(h * .1)), tw = Math.max(1, Math.round(h / 22));
  if (trunk) for (let y = base - trunkH - 2; y <= base; y++) for (let k = -tw; k <= tw - (tw > 1 ? 1 : 0); k++) P.put(x + k, y, 'log', 1 + (k * side > 0 ? 1 : 0) + lvl);
  for (let t = 0; t < tiers; t++){
    const ty = top + t * tierH * .92, by = ty + tierH * 1.45;
    const hw0 = .8 + w * (t / tiers) * .55, hw1 = w * ((t + 1) / tiers) * (.92 + r() * .16) + 1.2;
    const jag = [];
    for (let k = 0; k < 12; k++) jag.push(r());
    const tierSnow = snow * (.45 + r() * .75), lumpSeed = r() * 100;
    for (let y = Math.floor(ty); y <= Math.ceil(by); y++){
      const f = (y - ty) / (by - ty); if (f < 0 || f > 1) continue;
      let hw = lerp(hw0, hw1, Math.pow(f, .85));
      for (let x2 = Math.floor(x - hw - 1); x2 <= Math.ceil(x + hw + 1); x2++){
        const dx = x2 + .5 - x, ax = Math.abs(dx) / Math.max(hw, .5);
        // the drooping lower edge has little branch tips
        const tipN = Math.floor((dx + hw + 3) / 2.6) % 12, tip = jag[tipN];
        const lowEdge = 1 - (1 - f) * 6 - (tip > .55 ? .12 : 0);
        if (ax > 1.02 || (f > .82 && ax > 1 - (f - .82) * 1.6 * (tip + .3)) || (lowEdge > ax + .55 && f > .86)) continue;
        const s = dx * side;
        // shadow side dark, lit rim a little brighter
        let l = 1.5 + lvl + (s > 0 ? 1 : 0) + (s > hw * .55 ? 1 : 0) * lit + (ax < .25 ? .5 : 0) - (f > .8 ? .5 : 0);
        P.put(x2, y, 'pine', l);
        // snow sits on the upper surface of each tier, heavier on the lit side
        if (snow > 0){
          const lump = vnoise(x2 * .45 + lumpSeed, y * .3) * .25;
          const upper = f < .1 + .22 * tierSnow * (s > 0 ? 1 : .5) + lump - (ax > .8 ? .12 : 0), lip = f > .76 && f < .88 && ax > .5 && tip > .62 - tierSnow * .25;
          if ((upper && ax < .98 && (s > -hw * .4 || f < .08)) || (lip && s > 0)) P.put(x2, y, 'snow', (s > 0 ? 8.5 : 6) + (f < .08 ? 1 : 0) + (s > hw * .5 ? .5 : 0) + lvl);
        }
      }
    }
  }
  // a cap of snow on the very top
  if (snow > 0){ P.put(x, top - 1, 'snow', 9 + lvl); P.put(x, top, 'snow', 9 + lvl); }
}

/* ---------- the scenes ---------- */
const AW = 512, AH = 240, CX = 256, CY = 120;   // every scene layer is painted at this size; the safe area is the middle 320x180

/* Scene 1: the mountains at night. Rendered as a little voxel landscape so the peaks have real form. */
function paintMountainScene(){
  const L = {};
  // sky: deep at the top, violet at the horizon, a soft halo round the moon
  const MOON = [372, 50];
  { const P = new Paint(AW, AH);
    for (let y = 0; y < AH; y++) for (let x = 0; x < AW; x++){
      const d = Math.hypot(x - MOON[0], (y - MOON[1]) * 1.1);
      const halo = 2.6 * Math.exp(-d / 34) + 1.2 * Math.exp(-d / 110);
      P.put(x, y, 'sky', clamp(Math.pow(y / 168, 1.35) * 10.2 + halo, 0, 11.4));
    }
    const pix = P.resolve(new Pix(AW, AH));
    // thin moonlit clouds
    const r = rng(7);
    const cloud = (cx, cy, len, th, seed) => {
      for (let x = cx - len; x <= cx + len; x++){
        const f = 1 - Math.abs(x - cx) / len; if (f <= 0) continue;
        const top = cy - Math.round(th * Math.pow(f, .7) * (.55 + vnoise(x * .09 + seed, seed) * .9)), bot = cy + Math.round(th * .35 * f);
        for (let y = top; y <= bot; y++){
          const near = Math.exp(-Math.hypot(x - MOON[0], y - MOON[1]) / 70);
          const edge = y === top, body = (y - top) / Math.max(1, bot - top);
          if (f < .25 && ((x + y) & 1)) continue;          // feathered ends
          const c = edge ? (near > .3 ? '#a49fc4' : '#55578a') : body > .6 ? '#26285a' : (near > .3 ? '#6a6898' : '#34376b');
          pix.set(x, y, rgb(c));
        }
      }
    };
    cloud(318, 76, 54, 4, 1); cloud(452, 94, 34, 3, 2);
    // the moon
    for (let y = -12; y <= 12; y++) for (let x = -12; x <= 12; x++){
      const d = Math.hypot(x + .5, y + .5); if (d > 10.6) continue;
      const crater = vnoise((x + 30) * .35, (y + 30) * .35) > .62;
      let c = d > 9.4 ? '#d8dcef' : '#f3f1e6';
      if (crater) c = '#cfd2e6';
      if (x + y > 9 && d > 6.5) c = '#c3c6dd';
      pix.set(MOON[0] + x, MOON[1] + y, rgb(c));
    }
    // stars: fixed field, a few bright ones twinkle at runtime
    const stars = [];
    for (let i = 0; i < 260; i++){
      const x = (r() * AW) | 0, y = (Math.pow(r(), 1.6) * 150) | 0;
      if (Math.hypot(x - MOON[0], y - MOON[1]) < 30) continue;
      const b = r(); stars.push({ x, y, b, ph:r() * 6.28, sp:.6 + r() * 1.6 });
    }
    L.sky = { base:pix, stars };
  }
  // the mountains: heightfield seen from a low camera, lit by the moon from the upper right
  const peaks = [
    // u, v (depth), height, radius
    [-300, 1180, 560, 640], [-640, 1500, 430, 520], [220, 1050, 300, 420], [700, 1400, 520, 600], [1150, 1700, 430, 560],
    [-1300, 2600, 640, 900], [-200, 3100, 700, 1000], [900, 3300, 760, 1000], [1900, 2900, 600, 900], [-2300, 2900, 560, 900],
  ];
  const terrain = (u, v) => {
    let h = 18 + fbm(u * .004, v * .004, 3) * 50;
    for (const [pu, pv, ph, pr] of peaks){
      const d = Math.hypot(u - pu, (v - pv) * .85) / pr;
      if (d < 1) h = Math.max(h, ph * Math.pow(1 - d, 1.35));
    }
    const rn = ridged(u * .0052 + 3.1, v * .0052 + 1.7, 5);
    h += (rn - .45) * 150 * smooth(60, 380, h);
    return h;
  };
  const camH = 46, F = 232, HOR = 150;
  const Lm = [.82, .42, .38]; { const n = Math.hypot(...Lm); Lm[0] /= n; Lm[1] /= n; Lm[2] /= n; }
  const voxel = (near, far, isFar) => {
    const P = new Paint(AW, AH);
    for (let x = 0; x < AW; x++){
      const dir = (x + .5 - CX) / F; let ymin = AH;
      for (let v = near; v < far; v += 1.2 + v * .0035){
        const u = dir * v, h = terrain(u, v), y = HOR - (h - camH) * F / v;
        if (y >= ymin) continue;
        const e = 3 + v * .002, hu = (terrain(u + e, v) - terrain(u - e, v)) / (2 * e), hv = (terrain(u, v + e) - terrain(u, v - e)) / (2 * e);
        const nl = Math.hypot(hu, 1, hv), nx = -hu / nl, ny = 1 / nl, nz = -hv / nl;
        const dif = Math.max(0, nx * Lm[0] + ny * Lm[1] - nz * Lm[2]);
        const steep = 1 - ny;
        const haze = smooth(900, 3600, v);
        const top = Math.max(0, Math.ceil(y));
        let mat, lvl;
        if (isFar){ mat = 'haze'; lvl = 1 + Math.pow(dif, 1.2) * 6 * (1 - haze * .45) + haze * 1.2; }
        else if (steep > .55 + vnoise(u * .02, v * .02) * .2){ mat = 'rock'; lvl = .5 + dif * 4.2; }
        else { mat = 'snow'; lvl = 1.6 + Math.pow(dif, 1.4) * 9 - haze * 1.4; }
        for (let yy = top; yy < ymin; yy++){
          // snow brightens toward the top of each face (fresh powder on the ridgelines)
          P.put(x, yy, mat, lvl + (yy - top < 1 && mat !== 'rock' ? .5 : 0));
        }
        ymin = top;
      }
    }
    return P.tidy(1).resolve(new Pix(AW, AH));
  };
  L.far = voxel(2000, 4200, true);
  L.peaks = voxel(380, 2000, false);
  // a warm speck of window light up in the pass, far away
  L.speck = [300, 0];
  { // find the snow surface under x=300 on the peaks layer
    for (let y = 0; y < AH; y++) if (L.peaks.get(300, y)){ L.speck[1] = y + 3; break; }
  }
  // valley mist: a dithered band that hides where the peaks meet the valley
  { const pix = new Pix(AW, AH), cols = ['#2a2d58', '#33376a', '#3d4276'].map(rgb);
    for (let y = 100; y < 170; y++) for (let x = 0; x < AW; x++){
      const d = smooth(112, 136, y + (vnoise(x * .025, 3.7) - .5) * 16);
      if (d > .55 || (d > .3 && ((x + y) & 1))) pix.set(x, y, cols[y > 132 + (vnoise(x * .04, 1) - .5) * 8 ? 2 : y > 124 ? 1 : 0]);
    }
    L.mist = pix.commit();
  }
  // mid ground: low hills with forest
  { const P = new Paint(AW, AH), r = rng(31);
    const hill = x => 158 + Math.sin(x * .021 + 1) * 4 + Math.sin(x * .053) * 2 + (x > 300 ? -4 : 0) * smooth(260, 340, x);
    for (let x = 0; x < AW; x++){ const t = Math.round(hill(x)); for (let y = t; y < AH; y++) P.put(x, y, 'snow', y - t < 1 ? 6 : 4.5 - Math.min(1.5, (y - t) * .05)); }
    // forest bands along the hill crest, leaving the pass open
    for (let i = 0; i < 150; i++){
      const x = r() * AW; if (x > 272 && x < 332) continue;
      const h = 7 + r() * 10, b = Math.round(hill(x)) + 3 + r() * 6;
      pine(P, Math.round(x), Math.round(b), h, { seed:i * 13 + 5, snow:.7, lvl:-.5, trunk:false });
    }
    L.hills = P.resolve(new Pix(AW, AH));
  }
  // foreground: the snowfield, the path winding up toward the pass, trail posts, pines
  { const P = new Paint(AW, AH), r = rng(77);
    const ground = x => 176 + Math.sin(x * .013 + .4) * 5 + Math.sin(x * .041) * 2;
    for (let x = 0; x < AW; x++){ const t = Math.round(ground(x)); for (let y = t; y < AH; y++){ const d = y - t; P.put(x, y, 'snow', d < 1 ? 8.5 : 7 - Math.min(2.5, d * .045) + (vnoise(x * .08, y * .3) > .7 ? .5 : 0)); } }
    // the path: an S-curve that narrows with distance
    // the path through hand-placed bends (catmull-rom through these points, top to bottom)
    const PP = [[300, 174], [304, 178], [318, 186], [300, 198], [258, 210], [236, 222], [252, 236], [270, 248]];
    const path = y => {
      let i = 0; while (i < PP.length - 2 && PP[i + 1][1] < y) i++;
      const p0 = PP[Math.max(0, i - 1)], p1 = PP[i], p2 = PP[i + 1], p3 = PP[Math.min(PP.length - 1, i + 2)], t = clamp((y - p1[1]) / (p2[1] - p1[1]), 0, 1);
      const t2 = t * t, t3 = t2 * t;
      return .5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3);
    };
    for (let y = 176; y < AH; y++){
      const k = (y - 176) / (AH - 176), cx = path(y), hw = 1.5 + k * 16;
      for (let x = Math.floor(cx - hw - 2); x <= Math.ceil(cx + hw + 2); x++){
        const dx = x + .5 - cx;
        if (y < Math.round(ground(x))) continue;
        if (Math.abs(dx) <= hw){ const rut = Math.abs(Math.abs(dx) - hw * .45) < .6 + k * .6; P.put(x, y, 'snow', 5.5 - k * .5 + (Math.abs(dx) > hw - 1.5 ? -.5 : 0) - (rut ? 1 : 0)); }
        else if (dx > hw && dx < hw + 2) P.put(x, y, 'snow', 9.5);   // lit lip of the bank on the far side
        else if (dx < -hw && dx > -hw - 1.5) P.put(x, y, 'snow', 4.5);
      }
    }
    // trail posts with snow caps, leading the eye up the path
    const post = (x, base, h) => { for (let y = base - h; y <= base; y++){ P.put(x, y, 'log', 3); P.put(x + 1, y, 'log', 5); } P.put(x, base - h - 1, 'snow', 9); P.put(x + 1, base - h - 1, 'snow', 10); P.put(x - 1, base - h, 'snow', 8); P.put(x + 2, base - h, 'snow', 9); };
    post(Math.round(path(228) - 26), 228, 12); post(Math.round(path(204) + 18), 204, 8); post(Math.round(path(187) - 10), 187, 5);
    // little pines either side of the path
    const fp = [[132, 192, 46], [158, 186, 30], [104, 200, 60], [372, 186, 38], [400, 194, 54], [352, 182, 22], [190, 181, 16], [430, 188, 30], [60, 190, 40], [470, 196, 46]];
    for (const [x, b, h] of fp){
      for (let k = 0; k < h * 1.1; k++){ const y = b + Math.round(k * .12), w = Math.round((h * .2) * (1 - k / (h * 1.1)) + 1);
        for (let j = -w; j <= w; j++){ const xx = x - k, yy = y + j * .3 | 0; if (P.mat(xx, yy) === MI.snow && P.lvl(xx, yy) > 5) P.put(xx, yy, 'snow', P.lvl(xx, yy) - 2); } }
    }
    // soft drifts with lit crests
    for (const [dx, dy, len] of [[70, 214, 60], [360, 222, 80], [170, 232, 50], [430, 206, 40]]){
      for (let x = dx - len; x <= dx + len; x++){ const f = 1 - Math.abs(x - dx) / len, y = dy - Math.round(f * f * 3); if (P.mat(x, y) === MI.snow && P.lvl(x, y) > 5) P.put(x, y, 'snow', 9.5); if (P.mat(x, y + 1) === MI.snow) P.put(x, y + 1, 'snow', 8); for (let k = 2; k < 5; k++) if (P.mat(x - k, y + k) === MI.snow && P.lvl(x - k, y + k) > 5) P.put(x - k, y + k, 'snow', 5.5); }
    }
    fp.forEach(([x, b, h], i) => pine(P, x, b, h, { seed:i * 31 + 9, snow:1 }));
    // snowy mounds at the pine bases
    for (const [x, b, h] of fp){ for (let k = -h * .22; k <= h * .22; k++){ const y = Math.round(b - Math.cos(k / (h * .22) * 1.57) * 2); P.put(x + k, y, 'snow', 9); P.put(x + k, y + 1, 'snow', 8); } }
    L.field = P.resolve(new Pix(AW, AH));
  }
  // the nearest framing pines, almost silhouettes
  { const P = new Paint(AW, AH);
    pine(P, 44, 246, 150, { seed:91, snow:.8, lvl:-1 });
    pine(P, 486, 250, 128, { seed:57, snow:.8, lvl:-1 });
    L.near = P.resolve(new Pix(AW, AH));
  }
  return L;
}

/* Scene 2 (and the title): the cabin among the pines.
   Built like the game's 3D cabin: a long front under a deep porch roof on four posts, the door right of
   centre, a window to its left, a gable end with its own window, and a stone chimney. Drawn in a simple
   oblique projection: x runs along the front, z goes back (up and to the right), y is height. */
const CAB = { ox:166, oy:188, zx:.6, zy:.3, W:150, porch:12, depth:62, wallH:34, eaveY:27, ridgeY:64, ridgeZ:37 };
const pj = (x, y, z) => [CAB.ox + x + z * CAB.zx, CAB.oy - y - z * CAB.zy];
function paintCabinScene(mtn){
  const L = {}, C = CAB, W = C.W, Z0 = C.porch, Z1 = C.porch + C.depth;
  const r = rng(202);
  // window positions (also used for light)
  const WIN_F = { x0:30, x1:54, y0:11, y1:25 }, DOOR = { x0:88, x1:104, y1:25 }, WIN_G = { z0:Z0 + 22, z1:Z0 + 38, y0:11, y1:25 };
  const winF = pj((WIN_F.x0 + WIN_F.x1) / 2, 17, Z0), winG = pj(W, 17, (WIN_G.z0 + WIN_G.z1) / 2), door = pj((DOOR.x0 + DOOR.x1) / 2, 12, Z0), lantern = pj(DOOR.x1 + 6, 22, Z0 - .5);
  L.lights = { winF, winG, door, lantern };
  const eaveSY = pj(0, C.eaveY, -3)[1] + 3, gableX = pj(W, 0, Z0)[0];
  const lightFn = k => (x, y, o, m) => {
    if (m === MI.snow && y < eaveSY && x < gableX + 40) return;   // the roof never catches window light
    let w = 0;
    const add = (lx, ly, rx, ry, a) => { const d = Math.hypot((x - lx) / rx, (y - ly) / ry); if (d < 1){ const f = (1 - d) * (1 - d); w += f * a; } };
    const onWall = m !== MI.snow;
    add(winF[0], winF[1] + 2, (onWall ? 20 : 30) * k, (onWall ? 13 : 24) * k, 1.2);
    // the window's light falls out across the porch and the snow as a widening wedge
    { const dy = y - (C.oy + 1); if (dy > 0 && !onWall){ const hw = 14 + dy * 1.1, dx = Math.abs(x - (winF[0] + dy * .25)); if (dx < hw) w += (1 - dx / hw) * Math.max(0, 1 - dy / (26 * k)) * 1.3; } }
    add(winG[0], winG[1] + 1, (onWall ? 15 : 22) * k, (onWall ? 13 : 18) * k, 1.1);
    { const dy = y - (C.oy - 8); if (dy > -2 && !onWall){ const dx = x - (winG[0] + 6 + dy * 1.2), hw = 10 + dy * .6; if (Math.abs(dx) < hw) w += (1 - Math.abs(dx) / hw) * Math.max(0, 1 - (dy + 2) / (22 * k)) * 1.2; } }
    add(lantern[0], lantern[1], 18 * k, 18 * k, 1.3);
    add(door[0] + 4, C.oy + 5, 20 * k, 6 * k, .8);
    o.w = smooth(.12, .55, w); o.add = Math.min(w, 1.4) * (onWall ? 2 : 2.6);
  };
  // background: the same sky, then far peaks low on the horizon, then the forest behind the cabin
  { const P = new Paint(AW, AH);
    const ridge = x => 150 + Math.sin(x * .02) * 6 + Math.sin(x * .057 + 2) * 3;
    for (let x = 0; x < AW; x++){ const t = Math.round(ridge(x)); for (let y = t; y < AH; y++) P.put(x, y, 'snow', y - t < 1 ? 5.5 : 4); }
    for (let i = 0; i < 170; i++){ const x = r() * AW, h = 14 + r() * 26; pine(P, Math.round(x), Math.round(ridge(x) + 6 + r() * 10), h, { seed:i * 7 + 3, snow:.75, lvl:-.6, trunk:false }); }
    L.forest = P.resolve(new Pix(AW, AH));
  }
  // the cabin, the yard and the porch
  const P = new Paint(AW, AH);
  // ground: snow from behind the cabin to the bottom, a few drifts
  const gTop = pj(0, 0, Z1)[1] - 2;
  for (let y = Math.floor(gTop); y < AH; y++) for (let x = 0; x < AW; x++){
    const d = (y - gTop) / (AH - gTop);
    P.put(x, y, 'snow', 6 + d * 1.6 + (vnoise(x * .06, y * .2) > .72 ? .5 : 0) - (vnoise(x * .02, y * .05) < .3 ? .5 : 0));
  }
  // the gable end wall (lit by the moon): logs run back along z
  { const a = pj(W, 0, Z0), b = pj(W, 0, Z1), c = pj(W, C.wallH, Z1), d = pj(W, C.wallH, Z0), apex = pj(W, C.ridgeY - 3, C.ridgeZ);
    const logLvl = (x, y) => { const z = (x - C.ox - W) / C.zx, hy = C.oy - y - z * C.zy, k = ((hy % 4) + 4) % 4; return k < 1 ? 2.5 : k < 2.2 ? 4.5 : k < 3.2 ? 4 : 3; };
    P.poly([a, b, c, d], 'log', logLvl);
    P.poly([d, c, apex], 'log', (x, y) => { const k = ((x * 2 + y) % 6 + 6) % 6; return k < 1 ? 2.5 : 3.8; });   // board-and-batten gable
    // gable window
    const w0 = pj(W, WIN_G.y0, WIN_G.z0), w1 = pj(W, WIN_G.y0, WIN_G.z1), w2 = pj(W, WIN_G.y1, WIN_G.z1), w3 = pj(W, WIN_G.y1, WIN_G.z0);
    const f = (q, dz, dy) => [q[0] + dz * C.zx, q[1] - dy - dz * C.zy];
    P.poly([f(w0, -1.5, -1.5), f(w1, 1.5, -1.5), f(w2, 1.5, 1.5), f(w3, -1.5, 1.5)], 'log', 1.5);
    P.poly([w0, w1, w2, w3], 'glass', (x, y) => 5.5 + (y > (w0[1] + w2[1]) / 2 ? -.5 : .5));
    const mz = (WIN_G.z0 + WIN_G.z1) / 2; P.line(...pj(W, WIN_G.y0, mz), ...pj(W, WIN_G.y1, mz), 'log', 1.5); P.line(...pj(W, 18, WIN_G.z0), ...pj(W, 18, WIN_G.z1), 'log', 1.5);
    // log ends at the front-right corner
    for (let hy = 1; hy < C.wallH; hy += 4){ const [cx, cy] = pj(W + 1.5, hy + 1.5, Z0 - .5); P.ellipse(cx, cy, 2.2, 2.1, 'grain', 3.5); P.put(cx + .2, cy - .2, 'grain', 2); }
  }
  // porch floor and the recessed front wall
  { const fl = [pj(-3, 3, -1), pj(W + 3, 3, -1), pj(W + 3, 3, Z0), pj(-3, 3, Z0)];
    P.poly([pj(-3, 0, -1), pj(W + 3, 0, -1), pj(W + 3, 3, -1), pj(-3, 3, -1)], 'log', 2);   // porch fascia
    P.poly(fl, 'log', (x, y) => ((x - Math.round((C.oy - y) * 2)) % 7 === 0 ? 2.5 : 3.5));
    const wl = [pj(0, 3, Z0), pj(W, 3, Z0), pj(W, C.wallH, Z0), pj(0, C.wallH, Z0)];
    P.poly(wl, 'log', (x, y) => { const hy = C.oy - y - Z0 * C.zy, k = ((hy % 4) + 4) % 4; return (k < 1 ? 1 : k < 2.2 ? 3.4 : k < 3.2 ? 2.8 : 2); });
    // front window: frame, glass, cross, sill with snow
    const p0 = pj(WIN_F.x0, WIN_F.y0, Z0), p1 = pj(WIN_F.x1, WIN_F.y1, Z0);
    P.rect(Math.round(p0[0]) - 2, Math.round(p1[1]) - 2, Math.round(p1[0]) + 2, Math.round(p0[1]) + 1, 'log', 1);
    P.rect(Math.round(p0[0]), Math.round(p1[1]), Math.round(p1[0]), Math.round(p0[1]) - 1, 'glass', (x, y) => 6 + (y < p1[1] + 3 ? .5 : 0) - (x > p1[0] - 4 ? .5 : 0));
    const mx = Math.round((p0[0] + p1[0]) / 2), my = Math.round((p0[1] + p1[1]) / 2);
    P.rect(mx, Math.round(p1[1]), mx, Math.round(p0[1]) - 1, 'log', 1.5); P.rect(Math.round(p0[0]), my, Math.round(p1[0]), my, 'log', 1.5);
    // curtains tied back
    for (let y = Math.round(p1[1]); y < p0[1] - 2; y++){ P.put(p0[0] + (y > my + 2 ? 1 : 0), y, 'rug', 4.5); P.put(p1[0] - (y > my + 2 ? 1 : 0), y, 'rug', 4.5); }
    P.rect(Math.round(p0[0]) - 3, Math.round(p0[1]) + 1, Math.round(p1[0]) + 3, Math.round(p0[1]) + 1, 'log', 3);
    P.rect(Math.round(p0[0]) - 3, Math.round(p0[1]), Math.round(p1[0]) + 3, Math.round(p0[1]), 'snow', 8);
    // the door: planks, a little window, a wreath
    const d0 = pj(DOOR.x0, 3, Z0), d1 = pj(DOOR.x1, DOOR.y1, Z0);
    P.rect(Math.round(d0[0]) - 1, Math.round(d1[1]) - 1, Math.round(d1[0]) + 1, Math.round(d0[1]), 'log', 1);
    P.rect(Math.round(d0[0]), Math.round(d1[1]), Math.round(d1[0]), Math.round(d0[1]), 'log', (x) => ((x - d0[0]) % 4 < 1 ? 3 : 4.5));
    P.rect(Math.round(d0[0]) + 5, Math.round(d1[1]) + 3, Math.round(d1[0]) - 5, Math.round(d1[1]) + 7, 'glass', 6.5);
    P.put(d1[0] - 3, d0[1] - 10, 'iron', 4); P.put(d1[0] - 3, d0[1] - 11, 'iron', 3);
    const wc = [Math.round((d0[0] + d1[0]) / 2), Math.round(d1[1]) + 12];
    for (let a = 0; a < 6.28; a += .25){ const xx = wc[0] + Math.round(Math.cos(a) * 3.2), yy = wc[1] + Math.round(Math.sin(a) * 3.2); P.put(xx, yy, 'pine', 4 + (Math.sin(a * 3) > .3 ? 1.5 : 0)); }
    P.put(wc[0], wc[1] + 3, 'rug', 6); P.put(wc[0] - 1, wc[1] + 4, 'rug', 5); P.put(wc[0] + 1, wc[1] + 4, 'rug', 5);
    // log ends at the front-left corner
    for (let hy = 4; hy < C.wallH; hy += 4){ const [cx, cy] = pj(-1.5, hy + 1.5, Z0 - .5); P.ellipse(cx, cy, 2.2, 2.1, 'grain', 2.5); }
    // a stack of firewood under the window, and a bench
    for (let i = 0; i < 4; i++) for (let j = 0; j < 3 - (i > 1 ? 1 : 0); j++){ const [cx, cy] = pj(8 + j * 5 + (i % 2) * 2.5, 5 + i * 3.4, Z0 - 4); P.ellipse(cx, cy, 2.1, 1.8, 'grain', 3 + (r() > .5 ? .5 : 0)); P.put(cx, cy, 'grain', 1.5); }
    const lp = pj(DOOR.x1 + 6, 22, Z0 - .5);   // lantern on a hook
    P.rect(Math.round(lp[0]), Math.round(lp[1]) - 4, Math.round(lp[0]), Math.round(lp[1]) - 2, 'iron', 2);
    P.rect(Math.round(lp[0]) - 3, Math.round(lp[1]) - 2, Math.round(lp[0]) + 3, Math.round(lp[1]) - 1, 'iron', 2.5);
    P.rect(Math.round(lp[0]) - 2, Math.round(lp[1]), Math.round(lp[0]) + 2, Math.round(lp[1]) + 4, 'glass', 8.5);
  }
  // porch posts, front of everything below the roof
  for (const px of [1, 50, 99, 147]){
    const a = pj(px, 3, -1), b = pj(px, C.eaveY, -1);
    for (let y = Math.round(b[1]); y <= Math.round(a[1]); y++){ P.put(a[0] - 1, y, 'log', 2); P.put(a[0], y, 'log', 3.5); P.put(a[0] + 1, y, 'log', 4.5); }
    // snow banked at the foot of each post
    P.put(a[0] - 2, Math.round(a[1]) + 3, 'snow', 8); P.put(a[0] + 2, Math.round(a[1]) + 3, 'snow', 8);
  }
  // steps up to the door
  for (let i = 0; i < 2; i++){ const s0 = pj(DOOR.x0 - 4 + 0, 3 - i * 1.5 - 1.5, -1 - i * 3), s1 = pj(DOOR.x1 + 4, 3 - i * 1.5, -1 - i * 3); P.rect(Math.round(s0[0]), Math.round(s1[1]), Math.round(s1[0]), Math.round(s1[1]) + 2, 'log', 3.5 - i * .5); P.rect(Math.round(s0[0]), Math.round(s1[1]), Math.round(s1[0]), Math.round(s1[1]), 'snow', 7.5); }
  // the chimney, behind the ridge: grey stone with a cap
  { const cxw = W - 34, cz = C.ridgeZ + 10, base = C.ridgeY - 18, top = C.ridgeY + 14, wd = 10, dp = 7;
    const fa = pj(cxw, base, cz), fb = pj(cxw + wd, base, cz), fc = pj(cxw + wd, top, cz), fd = pj(cxw, top, cz), sb = pj(cxw + wd, base, cz + dp), sc = pj(cxw + wd, top, cz + dp);
    const brick = (x, y, side) => { const row = Math.floor((C.oy - y) / 3), off = row % 2 ? 2 : 0, mortar = (C.oy - y) % 3 < 1 || ((x + off) % 5 === 0 && !side); return mortar ? 1.5 : 3.5 + (hash2(x >> 2, row) > .7 ? .5 : 0) + (side ? 1.5 : 0); };
    P.poly([fa, fb, fc, fd], 'stone', (x, y) => brick(x, y, false));
    P.poly([fb, sb, sc, fc], 'stone', (x, y) => brick(x, y, true));
    const cap = [pj(cxw - 1.5, top, cz - 1.5), pj(cxw + wd + 1.5, top, cz - 1.5), pj(cxw + wd + 1.5, top, cz + dp + 1.5), pj(cxw - 1.5, top, cz + dp + 1.5)];
    P.poly(cap.map(q => [q[0], q[1] - 1]), 'stone', 5);
    P.poly(cap.map(q => [q[0], q[1] - 3]), 'snow', 9.5);
    P.poly([pj(cxw + 2, top, cz + 2), pj(cxw + wd - 2, top, cz + 2), pj(cxw + wd - 2, top, cz + dp - 2), pj(cxw + 2, top, cz + dp - 2)].map(q => [q[0], q[1] - 3]), 'stone', 0);
    L.chimney = pj(cxw + wd / 2, top + 3, cz + dp / 2);
  }
  // the roof: one long front plane, thick with snow, overhanging the porch
  { const e0 = pj(-6, C.eaveY, -3), e1 = pj(W + 6, C.eaveY, -3), r1 = pj(W + 6, C.ridgeY, C.ridgeZ), r0 = pj(-6, C.ridgeY, C.ridgeZ), b1 = pj(W + 6, C.eaveY, Z1 + 3);
    // fascia board along the eave and up the gable edge
    P.poly([[e0[0], e0[1]], [e1[0], e1[1]], [e1[0], e1[1] + 2], [e0[0], e0[1] + 2]], 'log', 1.5);
    P.poly([[e1[0], e1[1]], [r1[0], r1[1]], [b1[0], b1[1]], [b1[0], b1[1] + 2], [r1[0], r1[1] + 2.5], [e1[0] + 1, e1[1] + 2]], 'log', 2.5);
    // snow on the roof plane: brighter toward the ridge, soft ripples
    P.poly([e0, e1, r1, r0], 'snow', (x, y) => { const t = (y - r0[1]) / (e0[1] - r0[1]); let l = 8.6 - t * 2.2;
      // three long wind-carved crests, bright on top with a soft shadow under each
      for (const [c0, amp, ph] of [[.3, .05, 0], [.55, .06, 2], [.78, .04, 4]]){ const c = c0 + Math.sin(x * .045 + ph) * amp - (x - r0[0]) * .0002; const d = t - c; if (d > -.025 && d < 0) l += 1; else if (d >= 0 && d < .05) l -= .5; }
      if (t < .04) l = 10;
      return l; });
    // the snow's thickness shows along the gable edge, lit by the moon
    P.poly([[e1[0], e1[1] - 1], [r1[0], r1[1] - 1], [b1[0] + 1, b1[1] - 1], [b1[0] + 1, b1[1] + .5], [r1[0] + 1, r1[1] + 1.5], [e1[0] + 2, e1[1] + 1]], 'snow', 10.5);
    // a rounded overhang of snow along the eave, with icicles
    for (let x = Math.round(e0[0]); x <= Math.round(e1[0]) + 1; x++){
      const lump = Math.round(Math.sin(x * .55) * .8 + (hash2(x, 3) > .7 ? 1 : 0));
      for (let k = -1; k <= 1 + lump; k++) P.put(x, Math.round(e0[1]) + k, 'snow', k <= 0 ? 10 : 7.5 - k * .5);
      if (hash2(x, 9) > .66 && x > e0[0] + 2 && x < e1[0] - 1){ const len = 2 + Math.floor(hash2(x, 4) * 5); for (let k = 0; k < len; k++) P.put(x, Math.round(e0[1]) + 3 + lump + k, 'snow', k < len - 1 ? 9 : 7); }
    }
    L.ridge = r0;
  }
  // snow drifts banked against the porch and the gable wall
  for (let x = -10; x <= W + 30; x++){
    const [sx, sy] = pj(x, 0, -2), h = 2 + Math.round((Math.sin(x * .09) + 1) * 1.2 + hash2(x, 7));
    if (x > DOOR.x0 - 6 && x < DOOR.x1 + 6) continue;
    for (let k = 0; k < h; k++) P.put(sx, sy - k + 1, 'snow', k === h - 1 ? 9 : 7.5);
  }
  for (let z = Z0; z <= Z1 + 2; z++){ const [sx, sy] = pj(W + 2, 0, z); const h = 3 + Math.round(Math.sin(z * .2) + hash2(z, 2) * 1.5); for (let k = 0; k < h; k++){ P.put(sx, sy - k + 1, 'snow', k === h - 1 ? 10 : 8.5); P.put(sx + 1, sy - k + 1, 'snow', k === h - 1 ? 10 : 8.5); } }
  // The yard is laid out like the game's: world metres (x across, z toward the gate) to this projection.
  const M_ = 18, yd = (x3, z3, h = 0) => pj((x3 + 4.15) * M_, h * M_, -(z3 - 3.3) * M_ * .6);   // yard depth is squeezed a little so the gate sits in frame
  // pines only outside the fence, as in the game
  const yard = [[30, 214, 60], [58, 188, 46], [86, 170, 34], [404, 192, 58], [434, 206, 72], [470, 186, 48], [384, 176, 30], [6, 196, 52]];
  for (const [x, b, h] of yard){ for (let k = -h * .22; k <= h * .22; k++){ const y = Math.round(b - Math.cos(k / (h * .22) * 1.57) * 2); P.put(x + k, y, 'snow', 8.5); P.put(x + k, y + 1, 'snow', 7.5); } }
  yard.forEach(([x, b, h], i) => pine(P, x, b, h, { seed:i * 17 + 40, snow:1 }));
  // stepping stones from the porch steps down to the gate, and the trodden path beyond it
  { const a = pj((DOOR.x0 + DOOR.x1) / 2, 0, -8), b = yd(2.46, 10.9);
    for (let i = 0; i < 9; i++){ const t = (i + .5) / 9, x = lerp(a[0], b[0], t) + Math.sin(t * 5) * 3, y = lerp(a[1], b[1], t); P.ellipse(x, y, 3.2, 1.4, 'stone', 3.5 + (i % 2) * .5); P.span(Math.round(y - 1.4), x - 2, x + 1, 'stone', 5); }
    for (let y = Math.round(b[1]) + 2; y < AH; y++){ const k = (y - b[1]) / (AH - b[1]), cx = b[0] - k * 18, hw = 5 + k * 8; for (let x = Math.floor(cx - hw); x <= cx + hw; x++) if (P.mat(x, y) === MI.snow) P.put(x, y, 'snow', P.lvl(x, y) - 1.5 - (Math.abs(x - cx) > hw - 1 ? -.5 : 0)); }
  }
  // chopping block with the axe sunk in it
  { const [x, y] = yd(.9, 6.6);
    for (let k = 0; k < 6; k++) P.span(y - k, x - 4, x + 4, 'log', k < 1 ? 2 : 3 + (k > 3 ? .5 : 0));
    P.ellipse(x, y - 6, 4.5, 1.6, 'grain', 4.5); P.put(x, y - 6, 'grain', 3); P.put(x - 2, y - 6, 'grain', 3.5);
    P.line(x + 1, y - 7, x - 5, y - 15, 'grain', 5); P.line(x + 2, y - 7, x - 4, y - 15, 'grain', 3.5);
    P.rect(x, y - 9, x + 3, y - 7, 'iron', 4); P.put(x + 3, y - 9, 'iron', 4.5);
    P.span(y + 1, x - 5, x + 5, 'snow', 9);
  }
  // the snowman, with a red scarf and a carrot nose
  { const [x, y] = yd(4.6, 8.2);
    for (const [dy, r] of [[-6, 6.5], [-16, 5], [-24, 3.8]]) P.ellipse(x, y + dy, r, r, 'snow', (px, py) => 7.5 + (px > x + r * .2 ? 2 : px < x - r * .5 ? -1 : .8) + (py > y + dy + r * .5 ? -.5 : 0));
    P.put(x - 2, y - 25, 'ink', 0); P.put(x + 1, y - 25, 'ink', 0);
    P.put(x - 1, y - 23, 'glass', 4); P.put(x - 2, y - 23, 'glass', 3.5); P.put(x - 3, y - 23, 'glass', 3);
    P.span(y - 20, x - 4, x + 4, 'rug', 4.5); P.rect(x + 2, y - 20, x + 3, y - 15, 'rug', 3.5);
    for (const sy of [-17, -14, -11]) P.put(x, y + sy, 'ink', 0);
    P.line(x - 5, y - 17, x - 11, y - 21, 'log', 3); P.line(x + 5, y - 17, x + 10, y - 22, 'log', 3); P.put(x - 11, y - 22, 'log', 3); P.put(x + 11, y - 23, 'log', 3);
    P.span(y + 1, x - 7, x + 7, 'snow', 8.5);
  }
  // the split-rail fence round the yard, with the gate at the front (as in the game)
  { const post = (q, h, w = 2) => { const [x, y] = [Math.round(q[0]), Math.round(q[1])]; for (let k = 0; k < h; k++) for (let j = 0; j < w; j++) P.put(x + j, y - k, 'log', j === w - 1 ? 4.6 : 3); for (let j = -1; j <= w; j++) P.put(x + j, y - h, 'snow', j < 0 ? 8.5 : 10); P.span(y - h - 1, x, x + w - 1, 'snow', 10); };
    const rail = (a, b, h) => { const [x0, y0] = [a[0] + 1, a[1] - h], [x1, y1] = [b[0], b[1] - h]; P.line(x0, y0, x1, y1, 'log', 3.8); P.line(x0, y0 + 1, x1, y1 + 1, 'log', 2.2); P.line(x0, y0 - 1, x1, y1 - 1, 'snow', 9.5); };
    const fenceLine = (x0, z0, x1, z1, skip) => {
      const L = Math.hypot(x1 - x0, z1 - z0), n = Math.max(1, Math.round(L / 1.7)), pts = [];
      for (let k = 0; k <= n; k++) pts.push([lerp(x0, x1, k / n), lerp(z0, z1, k / n)]);
      for (let k = 0; k < n; k++){ const [xa, za] = pts[k], [xb, zb] = pts[k + 1]; if (skip && skip((xa + xb) / 2)) continue; const a = yd(xa, za), b = yd(xb, zb); rail(a, b, Math.round(.38 * M_)); rail(a, b, Math.round(.74 * M_)); }
      for (const [x, z] of pts) if (!skip || !skip(x)) post(yd(x, z), Math.round(.95 * M_));
    };
    fenceLine(-8.2, -4, -8.2, 11.2); fenceLine(8.2, -4, 8.2, 11.2);
    const gate = x => x > 1.64 && x < 3.28;
    fenceLine(-8.2, 11.2, 8.2, 11.2, x => gate(x));
    // the gate: two tall posts, a board arch with snow, and a closed leaf of boards
    const g0 = yd(1.64, 11.2), g1 = yd(3.28, 11.2), GH = Math.round(1.25 * M_);
    for (let b = 0; b < 5; b++){ const q = yd(1.88 + b * .29, 11.2), x = Math.round(q[0]); for (let k = 1; k < Math.round(.84 * M_); k++){ P.put(x, q[1] - k, 'log', b % 2 ? 3 : 4); P.put(x + 1, q[1] - k, 'log', b % 2 ? 2.4 : 3.4); } }
    for (const h of [.25, .7]) P.line(g0[0] + 3, g0[1] - Math.round(h * M_), g1[0] - 1, g1[1] - Math.round(h * M_), 'log', 2.4);
    post(g0, GH, 3); post(g1, GH, 3);
    P.rect(Math.round(g0[0]) - 2, Math.round(g0[1]) - GH - 2, Math.round(g1[0]) + 4, Math.round(g0[1]) - GH, 'log', 3.6);
    P.span(Math.round(g0[1]) - GH - 3, g0[0] - 2, g1[0] + 4, 'snow', 10); P.span(Math.round(g0[1]) - GH - 4, g0[0] - 1, g1[0] + 3, 'snow', 9);
  }
  // the red mailbox by the front fence
  { const [x, y] = yd(-5.2, 9.4), h = Math.round(1.1 * M_);
    for (let k = 0; k < h; k++){ P.put(x, y - k, 'log', 2.6); P.put(x + 1, y - k, 'log', 4); }
    P.rect(x - 4, y - h - 4, x + 5, y - h + 1, 'rug', (px) => px > x + 2 ? 5.5 : 4.5); P.span(y - h + 1, x - 4, x + 5, 'rug', 3);
    P.rect(x - 5, y - h - 6, x + 6, y - h - 5, 'snow', 10); P.put(x - 5, y - h - 4, 'snow', 8.5);
    P.rect(x + 6, y - h - 4, x + 6, y - h - 1, 'glass', 6); P.put(x + 7, y - h - 4, 'glass', 6.5);
  }
  // string lights along the porch eave (drawn live so they twinkle), like the cabin's bulbs in the game
  { const e0 = pj(-4, C.eaveY, -3), e1 = pj(W + 4, C.eaveY, -3), n = 46; L.bulbs = [];
    for (let i = 0; i <= n; i++){ const t = i / n, seg = (t * 9) % 1; L.bulbs.push([Math.round(lerp(e0[0], e1[0], t)), Math.round(e0[1] + 4 + Math.sin(seg * Math.PI) * 2.6), i % 5]); }
  }
  L.cabin = [.9, 1, 1.1].map(k => P.resolve(new Pix(AW, AH), lightFn(k)));
  // foreground: big dark pines that slide away as the camera moves in, and a snowbank
  { const F = new Paint(AW, AH);
    pine(F, 22, 262, 170, { seed:301, snow:.85, lvl:-1.2 });
    pine(F, 500, 266, 180, { seed:303, snow:.85, lvl:-1.2 });
    for (let x = 0; x < AW; x++){ const t = Math.round(232 + Math.sin(x * .03) * 4 + Math.abs(x - 256) * .05); for (let y = t; y < AH; y++) F.put(x, y, 'snow', y - t < 1 ? 6.5 : 4.5); }
    L.front = F.resolve(new Pix(AW, AH));
  }
  L.sky = mtn.sky; L.far = mtn.far; L.mist = mtn.mist;
  return L;
}

/* ---------- inside the cabin ----------
   Shared pieces for the letter and Biscuit scenes. Indoors the dark is warm and everything takes its
   light from the fire, a candle, or the cold blue of the window. */
function logWall(P, x0, x1, y0, y1, h = 8){
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++){
    const k = (y - y0) % h, row = Math.floor((y - y0) / h);
    // round log: dark gap, a lit top, the body, a shadowed underside; pale chinking between some logs
    if (k === 0) P.put(x, y, 'wax', .6);
    else if (k === 1) P.put(x, y, 'log', 1.2);
    else { const f = (k - 1) / (h - 1); P.put(x, y, 'log', 2.4 + Math.sin(f * Math.PI) * 1.3 - f * .9 + (hash2(Math.floor((x + row * 37) / 23), row) > .7 ? -.5 : 0) + (((x * 3 + row * 11) % 41) === 0 ? -.5 : 0)); }
  }
}
function plankFloor(P, x0, x1, y0, y1, vx, vy){
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++){
    const u = (x - vx) / (y - vy + 1e-3), d = (y - y0) / (y1 - y0 + 1);
    const plank = Math.floor(u * 5), edge = Math.abs(u * 5 - Math.round(u * 5)) < .03 + .04 / (1 + d * 6);
    const seam = Math.floor((y - y0) * (1 + d) / 9 + plank * .37) % 5 === 0 && ((y - y0) % 1 === 0) && hash2(plank, Math.floor((y - y0) / 6)) > .82;
    P.put(x, y, 'log', edge || seam ? .5 : 1.6 + (hash2(plank, 5) > .6 ? .5 : 0) + d * .4);
  }
}
/* Grey stone fireplace like the game's: a chimney breast, a dark wood mantel, an arched firebox and a hearth. */
function fireplace(P, x0, x1, top, floor, { boxW = .5, boxH = .45, mantel = .42 } = {}){
  const w = x1 - x0, cx = (x0 + x1) / 2, mY = Math.round(lerp(top, floor, mantel));
  const bx0 = Math.round(cx - w * boxW / 2), bx1 = Math.round(cx + w * boxW / 2), by0 = Math.round(floor - (floor - top) * boxH);
  const stones = (x, y, sx0, sy0) => {
    const row = Math.floor((y - sy0) / 5), off = row % 2 ? 4 : 0, col = Math.floor((x - sx0 + off) / 9), kx = (x - sx0 + off) % 9, ky = (y - sy0) % 5;
    if (ky === 0 || kx === 0) return .8;                       // mortar
    const v = hash2(col, row); return 3 + (ky === 1 ? 1 : 0) + (kx === 1 ? .5 : 0) - (ky === 4 ? .8 : 0) + (v > .7 ? .5 : v < .2 ? -.5 : 0);
  };
  // chimney breast (narrower above the mantel), then the body
  const nx0 = Math.round(x0 + w * .12), nx1 = Math.round(x1 - w * .12);
  for (let y = top; y < mY; y++) for (let x = nx0; x <= nx1; x++) P.put(x, y, 'stone', stones(x, y, nx0, top) - .3);
  for (let y = mY; y <= floor; y++) for (let x = x0; x <= x1; x++) P.put(x, y, 'stone', stones(x, y, x0, mY));
  // shadow down the right edge of the breast
  for (let y = top; y < mY; y++) P.put(nx1, y, 'stone', .5);
  // firebox: arched opening, sooty inside, iron grate
  for (let y = by0 - 4; y <= floor; y++) for (let x = bx0; x <= bx1; x++){
    const ax = (x + .5 - (bx0 + bx1) / 2) / ((bx1 - bx0) / 2), archY = by0 + (1 - Math.sqrt(Math.max(0, 1 - ax * ax))) * 5 - 4;
    if (y < archY) continue;
    const depth = (y - archY) / (floor - archY);
    P.put(x, y, 'stone', y < archY + 2 ? 1.5 : .2 + depth * .3);
  }
  // the arch's keystones, lit from inside
  for (let x = bx0 - 2; x <= bx1 + 2; x++){ const ax = (x + .5 - (bx0 + bx1) / 2) / ((bx1 - bx0) / 2 + 2); if (Math.abs(ax) > 1) continue; const y = Math.round(by0 + (1 - Math.sqrt(1 - ax * ax)) * 5 - 6); P.put(x, y, 'stone', 4.5); P.put(x, y + 1, 'stone', 3.5); }
  // mantel beam with a lit top edge
  P.rect(x0 - 6, mY - 5, x1 + 6, mY, 'log', 1.6);
  P.rect(x0 - 6, mY - 5, x1 + 6, mY - 5, 'log', 3.4);
  P.rect(x0 - 6, mY, x1 + 6, mY, 'log', .6);
  // hearth slab
  P.rect(x0 - 8, floor + 1, x1 + 8, floor + 6, 'stone', (x, y) => y === floor + 1 ? 4.5 : 3 - (y - floor) * .2 + (((x - x0) % 14) === 0 ? -1.5 : 0));
  P.rect(x0 - 8, floor + 6, x1 + 8, floor + 6, 'stone', 1);
  // logs on the grate (the flames are drawn live on top)
  const gy = floor - 3;
  P.rect(bx0 + 4, gy, bx1 - 4, gy + 1, 'iron', 2); for (let x = bx0 + 6; x <= bx1 - 6; x += 6) P.rect(x, gy - 2, x, gy + 2, 'iron', 2.5);
  P.ellipse(cx - 6, gy - 3, (bx1 - bx0) * .26, 3, 'log', 2.5); P.ellipse(cx + 7, gy - 4, (bx1 - bx0) * .24, 3, 'log', 2);
  P.ellipse(cx - 6 - (bx1 - bx0) * .24, gy - 3, 2, 3, 'grain', 3.5); P.ellipse(cx + 7 + (bx1 - bx0) * .22, gy - 4, 2, 3, 'grain', 3.5);
  return { fire:[cx, gy - 6], box:[bx0, by0, bx1, floor], mantelY:mY - 5 };
}
// live flames: noise-driven tongues, hottest low and centred, with sparks
function drawFire(pix, box, t, scale = 1){
  const [bx0, by0, bx1, floor] = box, cx = (bx0 + bx1) / 2, base = floor - 6, wid = (bx1 - bx0) * .42;
  const cols = ['#fff6c8', '#ffe08a', '#ffb648', '#f2822c', '#c9521e', '#7a2a14'].map(rgb);
  for (let x = Math.floor(cx - wid); x <= Math.ceil(cx + wid); x++){
    const ax = Math.abs(x + .5 - cx) / wid; if (ax > 1) continue;
    const env = Math.pow(1 - ax * ax, .8);
    const hgt = (8 + 16 * scale) * env * (.55 + vnoise(x * .32, t * 4.2) * .75 + vnoise(x * .9, t * 7.5) * .25);
    for (let k = 0; k < hgt; k++){
      const f = k / hgt, y = base - k;
      // tongues split near the top
      if (f > .55 && vnoise(x * .7 + 9, y * .35 - t * 9) > .62 + (1 - f) * .3) continue;
      const heat = (1 - f) * (1 - ax * .7);
      pix.set(x, y, cols[heat > .8 ? 0 : heat > .62 ? 1 : heat > .44 ? 2 : heat > .26 ? 3 : heat > .12 ? 4 : 5]);
    }
  }
  // embers glowing on the logs
  for (let x = Math.floor(cx - wid); x <= cx + wid; x++) if (vnoise(x * .6, t * 2) > .55) pix.set(x, base + 2 + (x & 1), cols[(vnoise(x, t * 3) * 3 | 0) + 2]);
  // sparks
  for (let i = 0; i < 4; i++){ const ph = (t * .7 + i * .27) % 1, sx = cx + Math.sin(i * 3.1 + t) * wid * .5 + ph * 3, sy = base - 10 - ph * 26 * scale; if (ph < .85) pix.set(sx, sy, cols[ph < .4 ? 1 : 3]); }
}
function drawCandleFlame(pix, x, y, t){
  const sway = Math.round(Math.sin(t * 2.3) * .6 + vnoise(t * 3, 1) - .5), tall = vnoise(t * 5, 2) > .5 ? 1 : 0;
  const c = ['#fff6d0', '#ffd772', '#f59a38', '#c8561c'].map(rgb);
  pix.set(x, y, c[2]); pix.set(x, y - 1, c[1]); pix.set(x + sway, y - 2, c[0]); pix.set(x + sway, y - 3, c[0]); pix.set(x + sway, y - 4 - tall, c[1]);
  pix.set(x - 1, y - 1, c[3]); pix.set(x + 1, y - 1, c[3]); pix.set(x + sway, y - 5 - tall, c[2]);
}
// interior light: fire and candle are warm; near the window the room goes cool blue
function roomLight(fires, cool, k){
  return (x, y, o, m) => {
    let w = 0;
    for (const [lx, ly, r, a] of fires){ const d = Math.hypot(x - lx, (y - ly) * 1.15) / (r * k); if (d < 1) w += (1 - d) * (1 - d) * a * k; }
    let c = 0; if (cool){ const d = Math.hypot(x - cool[0], y - cool[1]) / cool[2]; if (d < 1) c = (1 - d) * cool[3]; }
    // the room falls into shadow away from the light
    o.add = Math.min(w, 1.6) * 3.6 - 1.6 + c * 1.4;
    o.w = c > w * 1.6 ? (c > w * 2.6 ? 0 : .5) : 1;
  };
}
function paintLetterScene(){
  const L = {}, r = rng(303);
  const P = new Paint(AW, AH);
  P.rect(0, 0, AW - 1, 12, 'log', .8); P.rect(0, 12, AW - 1, 13, 'log', 2);   // ceiling beam
  logWall(P, 0, AW - 1, 14, 150);
  plankFloor(P, 0, AW - 1, 151, AH - 1, 256, 40);
  const fp = fireplace(P, 92, 214, 14, 150);
  // as in the game: the round wall clock left of the chimney, and the red kettle on the hearth
  wallClock(P, 262, 64, 9);
  kettle(P, 112, 155, 1.35);
  // the window: night outside, snow on the sill, curtains
  const WX0 = 322, WX1 = 388, WY0 = 44, WY1 = 108;
  L.window = [WX0 + 3, WY0 + 3, WX1 - 3, WY1 - 3];
  P.rect(WX0 - 5, WY0 - 5, WX1 + 5, WY1 + 7, 'log', 1.8);
  P.rect(WX0 - 4, WY0 - 4, WX1 + 4, WY0 - 4, 'log', 3.6);
  P.rect(WX0 - 7, WY1 + 4, WX1 + 7, WY1 + 7, 'log', 3); P.rect(WX0 - 7, WY1 + 4, WX1 + 7, WY1 + 4, 'log', 4.5);
  L.outside = new Pix(AW, AH);   // the view through the glass is painted separately (cool, unlit by the room)
  { const O = new Paint(AW, AH);
    for (let y = WY0; y <= WY1; y++) for (let x = WX0; x <= WX1; x++) O.put(x, y, 'sky', 3 + (y - WY0) / (WY1 - WY0) * 5);
    const hill = x => WY1 - 16 + Math.sin(x * .11) * 3;
    for (let x = WX0; x <= WX1; x++) for (let y = Math.round(hill(x)); y <= WY1; y++) O.put(x, y, 'snow', 5);
    for (const [x, h] of [[330, 26], [342, 18], [372, 30], [384, 20], [356, 14]]) pine(O, x, Math.round(hill(x)) + 3, h, { seed:x, snow:.8, lvl:-.5, trunk:false });
    for (let y = 0; y < AH; y++) for (let x = 0; x < AW; x++) if (x < WX0 || x > WX1 || y < WY0 || y > WY1) O.m[y * AW + x] = 0;
    O.resolve(L.outside);
    for (let x = WX0; x <= WX1; x++){ const h = 3 + Math.round(Math.sin(x * .3) * .8 + (x - WX0) % 7 / 6); for (let k = 0; k < h; k++) L.outside.set(x, WY1 - k, rgb(k === h - 1 ? '#dfe7f2' : '#99a9c6')); }
    L.outside.commit();
  }
  for (let y = WY0; y <= WY1; y++) for (let x = WX0; x <= WX1; x++) P.m[y * AW + x] = 0;   // hole for the glass
  // mullions
  P.rect((WX0 + WX1) >> 1, WY0, ((WX0 + WX1) >> 1) + 1, WY1, 'log', 2.2); P.rect(WX0, (WY0 + WY1) >> 1, WX1, ((WY0 + WY1) >> 1) + 1, 'log', 2.2);
  // curtains: soft red folds tied back at the sides
  for (const [cx, dir] of [[WX0 - 4, -1], [WX1 + 4, 1]]) for (let y = WY0 - 8; y <= WY1 + 14; y++){
    const tie = y > WY1 - 20 && y < WY1 - 16, wdt = tie ? 4 : 7 + Math.round(Math.sin((y - WY0) * .05) * 1.5);
    for (let k = 0; k < wdt; k++){ const x = cx - dir * 3 + dir * k; P.put(x, y, tie ? 'paper' : 'rug', tie ? 5 : 3 + Math.sin(k * 1.3) * 1.2 + (k === 0 ? -.8 : 0)); }
  }
  P.rect(WX0 - 14, WY0 - 9, WX1 + 14, WY0 - 8, 'iron', 2.5);   // curtain rod
  // pegs with a scarf and a lantern on the right wall
  P.rect(440, 70, 441, 72, 'log', 4); P.rect(470, 70, 471, 72, 'log', 4);
  for (let y = 72; y < 118; y++){ P.put(438 + Math.round(Math.sin(y * .2)), y, 'rug', y % 6 < 3 ? 4.5 : 3.5); P.put(439 + Math.round(Math.sin(y * .2)), y, 'rug', y % 6 < 3 ? 5 : 4); P.put(440 + Math.round(Math.sin(y * .2)), y, 'paper', y % 6 < 3 ? 5 : 4); }
  // a rocking chair half in shadow, right of the window
  { const cx = 430, cy = 150; P.rect(cx - 12, cy - 46, cx - 10, cy - 8, 'log', 2.5); P.rect(cx + 10, cy - 46, cx + 12, cy - 8, 'log', 2);
    for (let y = cy - 44; y < cy - 22; y += 4) P.rect(cx - 10, y, cx + 10, y + 1, 'log', 2.5);
    P.rect(cx - 15, cy - 20, cx + 15, cy - 17, 'log', 3); P.rect(cx - 14, cy - 17, cx - 12, cy - 4, 'log', 2); P.rect(cx + 12, cy - 17, cx + 14, cy - 4, 'log', 2);
    for (let x = cx - 22; x <= cx + 22; x++){ const y = cy - 2 - Math.round(((x - cx) / 22) ** 2 * 4); P.put(x, y, 'log', 3); P.put(x, y + 1, 'log', 1.8); }
    P.rect(cx - 13, cy - 24, cx + 13, cy - 20, 'sage', 3.5); P.rect(cx - 13, cy - 24, cx + 13, cy - 24, 'sage', 5); }   // the rocker's green cushion, as in the game
  L.fire = fp; L.firePt = [fp.fire[0], fp.fire[1]];
  L.bulbs = strand([[0, 40], [92, 44]]).concat(strand([[214, 42], [306, 36]]), strand([[400, 36], [AW, 42]]));
  const fires = k => [[fp.fire[0], fp.fire[1], 250, 1.15], [fp.fire[0], fp.fire[1] + 10, 70, .7]];
  L.room = [.9, 1, 1.08].map(k => P.resolve(new Pix(AW, AH), roomLight(fires(k).concat([[318, 168, 110, .6]]), null, k), true));
  // the table, in the foreground, with the letter
  { const T = new Paint(AW, AH);
    const topY = 172, frontY = 216;
    for (let y = topY; y <= frontY; y++){ const d = (y - topY) / (frontY - topY); const xl = 30 - d * 40, xr = 482 + d * 40;
      for (let x = Math.round(xl); x <= Math.round(xr); x++){ const row = Math.floor((y - topY) / 11), seam = (y - topY) % 11 === 0 && y > topY; const g = vnoise(x * .04, y * .9 + row * 5); T.put(x, y, 'grain', seam ? 1 : 3 + (hash2(row, 3) > .5 ? .5 : 0) + (g > .7 ? -.5 : g < .25 ? .5 : 0) + d * .4); } }
    T.rect(-10, topY - 1, AW + 10, topY - 1, 'grain', 4.5);
    T.rect(-10, frontY + 1, AW + 10, frontY + 6, 'grain', 1.6); T.rect(-10, frontY + 1, AW + 10, frontY + 1, 'grain', 4.2); T.rect(-10, frontY + 7, AW + 10, AH, 'log', .2);
    // envelope with a red wax seal, half under the letter
    T.poly([[150, 186], [204, 182], [207, 206], [153, 210]], 'paper', 4.5);
    T.poly([[150, 186], [204, 182], [178, 197]], 'paper', 5.5);
    T.ellipse(178, 197, 3.5, 3, 'rug', 5); T.put(177, 196, 'rug', 6.5); T.put(179, 198, 'rug', 3.5);
    // the letter itself
    const LT = [[192, 180], [272, 176], [279, 211], [198, 216]];
    T.poly(LT.map(([x, y]) => [x + 1, y + 2]), 'log', .8);   // its shadow
    T.poly(LT, 'paper', (x, y) => 6.5 + (x > 262 && y < 186 ? .5 : 0) - (y > 211 ? .5 : 0));
    // handwriting: rows of small loops and gaps
    for (let row = 0; row < 7; row++){
      const y0 = 185 + row * 4, x0 = 200 + row * .35 + (row === 0 ? 0 : 0), len = row === 0 ? 24 : row === 6 ? 22 : row === 5 ? 44 : 60 + (hash2(row, 1) * 10 | 0);
      const xs = row === 6 ? x0 + 36 : x0;
      let word = 0;
      for (let i = 0; i < len; i++){
        const x = xs + i, y = y0 - i * .048;
        if (word <= 0){ word = 4 + (hash2(row, i) * 9 | 0); if (i) continue; }
        word--;
        const ph = (i + row * 3) % 3, tall = hash2(row * 3, i) > .88;
        if (ph !== 1) T.put(x, y - (ph === 0 ? 1 : 0), 'ink', 1.5);
        if (tall) T.put(x, y - 2, 'ink', 1.5);
      }
    }
    // the folds of the paper
    for (let x = 196; x < 276; x++){ const y = Math.round(lerp(193, 191, (x - 196) / 80)); T.put(x, y, 'paper', 5.5); }
    // ink pot and quill
    T.ellipse(296, 196, 6, 2.5, 'log', .5); T.rect(291, 186, 301, 196, 'iron', 1.5); T.rect(292, 187, 292, 195, 'iron', 4); T.rect(300, 187, 301, 196, 'iron', .5); T.rect(293, 183, 299, 186, 'log', 2.5);
    for (let i = 0; i < 26; i++){ const x = 297 + i * .5, y = 184 - i * .95; T.put(x, y, 'paper', i < 4 ? 3 : 6); if (i > 6){ T.put(x - 1 - (i > 12 ? 1 : 0), y + .6, 'paper', 5); T.put(x + 1, y + .4, 'paper', 4.5); } }
    // candle in a brass holder
    T.ellipse(320, 199, 11, 3.5, 'glass', 2.5); T.ellipse(320, 198, 9, 2.5, 'glass', 4); T.rect(331, 195, 333, 199, 'glass', 2.5);
    T.rect(316, 174, 323, 197, 'wax', (x) => x < 318 ? 5.5 : x > 321 ? 3.5 : 4.5);
    T.rect(316, 174, 323, 174, 'wax', 6); T.put(317, 176, 'wax', 6); T.put(317, 177, 'wax', 5.5); T.put(322, 180, 'wax', 5); T.put(322, 181, 'wax', 4.5);
    T.rect(319, 171, 319, 173, 'ink', 0);
    L.candle = [319, 170];
    // a mug of tea, steam drawn live
    T.rect(352, 182, 366, 198, 'rug', (x) => x < 356 ? 5 : x > 362 ? 3 : 4); T.ellipse(359, 182, 7, 2, 'log', 1.5); T.ellipse(359, 182, 5.5, 1.2, 'grain', 2);
    for (let a = -1.4; a < 1.4; a += .2) T.put(368 + Math.round(Math.cos(a) * 4), 190 + Math.round(Math.sin(a) * 4), 'rug', 3.5);
    L.mug = [359, 179];
    L.table = [.9, 1, 1.08].map(k => T.resolve(new Pix(AW, AH), roomLight([[319, 172, 120, 1], [fp.fire[0], fp.fire[1], 330, .55]], null, k), true));
  }
  return L;
}

function wallClock(P, x, y, r){
  P.ellipse(x, y, r + 1.5, r + 1.5, 'log', 2); P.ellipse(x, y, r, r, 'paper', (px, py) => 5.5 - (px + py > x + y + r * .6 ? 1 : 0));
  for (let a = 0; a < 12; a++){ const q = a / 12 * Math.PI * 2; P.put(x + Math.round(Math.cos(q) * (r - 1.5)), y + Math.round(Math.sin(q) * (r - 1.5)), 'ink', 1.5); }
  P.line(x, y, x + 3, y - 4, 'ink', 0); P.line(x, y, x - 1, y + Math.round(r * .7), 'ink', 0); P.put(x, y, 'iron', 4);
}
function kettle(P, x, base, k = 1){
  const w = Math.round(7 * k), h = Math.round(6 * k);
  P.ellipse(x, base - h * .55, w, h * .6, 'rug', (px, py) => 4.5 + (px < x - w * .3 ? 1 : 0) - (py > base - h * .3 ? 1 : 0));
  P.rect(x - Math.round(w * .5), base - h - 1, x + Math.round(w * .5), base - h, 'rug', 5);
  P.rect(x - 1, base - h - 3, x + 1, base - h - 2, 'iron', 3);
  P.line(x + w - 1, base - h * .6, x + w + Math.round(4 * k), base - h - 1, 'rug', 4.5);
  for (let a = Math.PI * 1.1; a < Math.PI * 1.9; a += .15) P.put(x + Math.round(Math.cos(a) * w * .7), base - h + Math.round(Math.sin(a) * h * .7), 'iron', 2.5);
  P.span(base, x - w, x + w, 'iron', .5);
}
// a sagging strand of the game's coloured bulbs between hooks
function strand(hooks){
  const out = [];
  for (let i = 0; i + 1 < hooks.length; i++){
    const [x0, y0] = hooks[i], [x1, y1] = hooks[i + 1], n = Math.max(2, Math.round((x1 - x0) / 7));
    for (let k = 0; k < n; k++){ const t = k / n; out.push([Math.round(lerp(x0, x1, t)), Math.round(lerp(y0, y1, t) + Math.sin(t * Math.PI) * 5), out.length % 5]); }
  }
  return out;
}
// the black pot on its crane over the fire, drawn after the flames
function drawPot(pix, box){
  const [bx0, by0, bx1, floor] = box, cx = Math.round((bx0 + bx1) / 2 + (bx1 - bx0) * .12), cy = Math.round(by0 + (floor - by0) * .48);
  const c = ['#0b0a0e', '#17151c', '#25222b', '#3b3540', '#6a5a50'].map(rgb), r = Math.round((bx1 - bx0) * .13);
  for (let y = cy - r * 3; y < cy - r + 1; y++) pix.set(cx, y, c[2]);                 // chain
  for (let x = cx; x <= bx1 - 2; x++) pix.set(x, cy - r * 3, c[2]);                    // crane arm
  for (let y = -r; y <= r; y++) for (let x = -r - 1; x <= r + 1; x++){
    const d = Math.hypot(x / (r + 1), y / r); if (d > 1 || y < -r * .55) continue;
    pix.set(cx + x, cy + y, c[x < -r * .4 && y < 0 ? 3 : d > .85 ? 0 : 1]);
  }
  for (let x = -r - 1; x <= r + 1; x++){ pix.set(cx + x, cy - Math.round(r * .55), c[x < 0 ? 4 : 3]); }
  for (let a = Math.PI; a < Math.PI * 2; a += .2) pix.set(cx + Math.round(Math.cos(a) * r * .9), cy - Math.round(r * .55) + Math.round(Math.sin(a) * r * .8), c[2]);
}
// indoors the bulbs are closer, so two pixels wide
function drawBulbs(pix, bulbs, t){ for (const [x, y, c] of bulbs){ const on = Math.sin(t * 1.6 + x * .7) > -.6; pix.set(x, y - 1, BULB[c][2]); pix.set(x + 1, y - 1, BULB[c][2]); for (const dx of [0, 1]){ pix.set(x + dx, y, BULB[c][on ? 0 : 1]); pix.set(x + dx, y + 1, BULB[c][1]); } } }

/* Scene 4: the hearth, close. A braided rug in front of a big fire, a basket of logs, Biscuit asleep. */
function paintHearthScene(){
  const L = {}, P = new Paint(AW, AH);
  logWall(P, 0, AW - 1, 0, 122, 9);
  plankFloor(P, 0, AW - 1, 123, AH - 1, 300, -40);
  const fp = fireplace(P, 92, 244, -20, 122, { boxW:.56, boxH:.5, mantel:.16 });
  // braided oval rug: rings of red, cream and blue wool
  const RC = [326, 184], RX = 92, RY = 24;
  for (let y = RC[1] - RY - 1; y <= RC[1] + RY + 1; y++) for (let x = RC[0] - RX - 1; x <= RC[0] + RX + 1; x++){
    const d = Math.hypot((x + .5 - RC[0]) / RX, (y + .5 - RC[1]) / RY); if (d > 1) continue;
    // six rings from the outside in, the same colours as the rug in the game
    const ring = Math.min(5, Math.floor((1 - d) * 6.4)), braid = ((x + y * 2) & 3) === 0;
    const mat = ['rug', 'paper', 'sage', 'cream', 'plum', 'ochre'][ring];
    P.put(x, y, mat, ({ rug:3, paper:2.4, sage:2.6, cream:2.6, plum:2.6, ochre:2.8 })[mat] + (braid ? -.6 : 0) + (d > .95 ? -1 : 0) + (Math.abs((1 - d) * 6.4 - Math.round((1 - d) * 6.4)) < .06 ? -.6 : 0));
  }
  // a basket of split logs on the right
  { const bx = 440, by = 170;
    for (let y = by - 22; y <= by; y++) for (let x = bx - 26; x <= bx + 26; x++){ const f = (y - (by - 22)) / 22, hw = 26 - f * 4; if (Math.abs(x - bx) > hw) continue; const weave = ((x + (Math.floor(y / 3) % 2) * 2) % 4 < 2); P.put(x, y, 'paper', (weave ? 3 : 2.2) - f * .6 + (Math.abs(x - bx) > hw - 2 ? -1 : 0)); }
    for (let i = 0; i < 7; i++){ const x = bx - 18 + (i % 4) * 11 + (i > 3 ? 5 : 0), y = by - 24 - (i > 3 ? 7 : 0); P.ellipse(x, y, 5, 4, 'log', 2.5); P.ellipse(x - 1, y, 3.5, 3, 'grain', 3.5); P.put(x - 1, y, 'grain', 2); }
    P.rect(bx - 27, by - 23, bx + 27, by - 21, 'paper', 3.5);
  }
  // fire tools leaning by the hearth
  for (let y = 74; y <= 126; y++){ P.put(260 + (y - 74) * .08, y, 'iron', 3); P.put(266 - (y - 74) * .04, y + 2, 'iron', 2.5); }
  P.rect(256, 124, 266, 128, 'iron', 2.5); P.ellipse(260, 72, 2, 2, 'iron', 4); P.ellipse(266, 75, 2, 2, 'iron', 3.5);
  // a small window on the right wall: the cold outside, kept at bay
  { const X0 = 356, X1 = 404, Y0 = 20, Y1 = 70;
    P.rect(X0 - 4, Y0 - 4, X1 + 4, Y1 + 6, 'log', 1.6); P.rect(X0 - 4, Y0 - 4, X1 + 4, Y0 - 4, 'log', 3.2); P.rect(X0 - 6, Y1 + 3, X1 + 6, Y1 + 6, 'log', 2.8); P.rect(X0 - 6, Y1 + 3, X1 + 6, Y1 + 3, 'log', 4);
    const O = new Paint(AW, AH);
    for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) O.put(x, y, 'sky', 3 + (y - Y0) / (Y1 - Y0) * 5);
    for (let x = X0; x <= X1; x++) for (let y = Y1 - 12 + Math.round(Math.sin(x * .13) * 2); y <= Y1; y++) O.put(x, y, 'snow', 5);
    for (const [x, h] of [[362, 22], [380, 14], [398, 26]]) pine(O, x, Y1 - 8, h, { seed:x + 1, snow:.8, lvl:-.5, trunk:false });
    for (let i = 0; i < AW * AH; i++){ const x = i % AW, y = (i / AW) | 0; if (x < X0 || x > X1 || y < Y0 || y > Y1) O.m[i] = 0; }
    L.outside = O.resolve(new Pix(AW, AH));
    for (let x = X0; x <= X1; x++){ const h = 2 + ((x * 7) % 3 === 0 ? 1 : 0); for (let k = 0; k < h; k++) L.outside.set(x, Y1 - k, rgb(k === h - 1 ? '#dfe7f2' : '#99a9c6')); }
    L.outside.commit(); L.window = [X0, Y0, X1, Y1];
    for (let y = Y0; y <= Y1; y++) for (let x = X0; x <= X1; x++) P.m[y * AW + x] = 0;
    P.rect((X0 + X1) >> 1, Y0, ((X0 + X1) >> 1) + 1, Y1, 'log', 2); P.rect(X0, (Y0 + Y1) >> 1, X1, ((Y0 + Y1) >> 1) + 1, 'log', 2);
    for (let i = 0; i < 8; i++){ P.put(X0 - 10 + (i % 2), Y0 + 6 + i * 2, 'pine', 3 + (i % 2)); P.put(X0 - 12 + (i % 3), Y0 + 7 + i * 2, 'pine', 2.5); }
    P.ellipse(X0 - 10, Y0 + 24, 2.5, 2.5, 'glass', 4); P.put(X0 - 10, Y0 + 26, 'glass', 2);
  }
  const fires = k => [[fp.fire[0], fp.fire[1], 330, 1.2], [fp.fire[0], fp.fire[1] + 8, 90, .8]];
  L.room = [.9, 1, 1.08].map(k => P.resolve(new Pix(AW, AH), roomLight(fires(k), null, k), true));
  kettle(P, 110, 127, 1.3);
  L.fire = fp; L.rug = RC;
  L.bulbs = strand([[0, 30], [92, 34]]).concat(strand([[246, 32], [342, 26]]), strand([[418, 26], [AW, 32]]));
  return L;
}

/* Biscuit: an orange tabby with a white chest and socks, built from a few soft shapes so she can breathe,
   wake, stretch and settle. Facing left (toward the fire); the head can turn to face the camera. */
const CATC = {
  line:'#2a1009', d1:'#6e2c12', d2:'#a64b1c', mid:'#d06d2a', lt:'#ec9440', hi:'#ffc06a',
  w0:'#a3877a', w1:'#e9d5bf', w2:'#fff3e2', eye:'#e3a52a', eyeHi:'#fff1b0', nose:'#e07f78', ear:'#d98a84',
};
const CC = Object.fromEntries(Object.entries(CATC).map(([k, v]) => [k, rgb(v)]));
const CAT_POSES = {
  // body ellipse [x, y, rx, ry, rot], chest/hip circles, head [x, y, r], legs [[ax, ay, bx, by, r] x4: far-front, far-back, near-front, near-back], tail points
  curl:{ body:[0, -10, 21, 10.5, 0], chest:[-12, -9, 8], hip:[11, -10, 9.5], head:[-19, -7, 7.5], turn:.25, tilt:.25, eyes:0,
    legs:[[-12, -6, -12, -6, 0], [10, -6, 10, -6, 0], [-14, -3, -20, -2, 2.6], [10, -4, 4, -2, 3]], tail:[[18, -7], [15, -2.5], [4, -1.5], [-8, -2], [-15, -4]], tailFront:1 },
  headup:{ body:[0, -10, 21, 10.5, 0], chest:[-12, -10, 8.5], hip:[11, -10, 9.5], head:[-20, -19, 7.5], turn:.1, tilt:0, eyes:0,
    legs:[[-12, -6, -12, -6, 0], [10, -6, 10, -6, 0], [-14, -3, -21, -2, 2.6], [10, -4, 4, -2, 3]], tail:[[18, -7], [15, -2.5], [4, -1.5], [-8, -2], [-15, -4]], tailFront:1 },
  stand:{ body:[1, -18, 18, 7.5, 0], chest:[-11, -18, 8], hip:[13, -18, 8.5], head:[-22, -27, 7.5], turn:.05, tilt:0, eyes:1,
    legs:[[-8, -14, -9, -1, 2.3], [16, -14, 17, -1, 2.5], [-12, -14, -13, -1, 2.6], [12, -14, 13, -1, 2.8]], tail:[[20, -20], [27, -27], [28, -36], [24, -42]] },
  stretch:{ body:[-1, -14, 19, 7, -.32], chest:[-14, -9, 7.5], hip:[13, -20, 8.5], head:[-25, -11, 7.5], turn:.05, tilt:.15, eyes:0, yawn:1,
    legs:[[-14, -6, -29, -1, 2.3], [16, -17, 17, -1, 2.5], [-16, -6, -32, -1, 2.6], [12, -17, 13, -1, 2.8]], tail:[[20, -23], [27, -31], [30, -40], [27, -47]] },
  sit:{ body:[4, -15, 10, 13, -1.4], chest:[-1, -21, 8], hip:[7, -9, 11], head:[-2, -33, 8], turn:.15, tilt:0, eyes:1,
    legs:[[-2, -14, -2, -1, 2.3], [13, -6, 7, -1, 3], [-6, -14, -6, -1, 2.6], [11, -5, 3, -1, 3.2]], tail:[[15, -4], [11, -1.5], [1, -1.5], [-8, -2], [-12, -4]], tailFront:1 },
  loaf:{ body:[2, -10, 18, 10.5, 0], chest:[-9, -11, 8.5], hip:[12, -10, 9.5], head:[-13, -21, 8], turn:1, tilt:0, eyes:.45,
    legs:[[-8, -5, -8, -5, 0], [10, -6, 10, -6, 0], [-10, -2, -16, -1, 2.6], [10, -4, 4, -2, 3]], tail:[[17, -7], [14, -2.5], [4, -1.5], [-7, -2], [-14, -4]], tailFront:1 },
};
CAT_POSES.siteFront = Object.assign({}, CAT_POSES.sit, { turn:1 });
function mixPose(a, b, t){
  const m = v => typeof v === 'number' ? null : v;
  const mix = (x, y) => Array.isArray(x) ? x.map((v, i) => mix(v, y[i] !== undefined ? y[i] : v)) : lerp(x, y, t);
  const out = {};
  for (const k of new Set([...Object.keys(a), ...Object.keys(b)])){
    const x = a[k] !== undefined ? a[k] : 0, y = b[k] !== undefined ? b[k] : 0;
    // the tail stays drawn in front for the whole move if either pose has it in front, so it never ducks behind the body mid-swing
    if (k === 'tailFront'){ out.tailFront = Math.max(x, y); continue; }
    if (k === 'tail'){ const n = Math.max(x.length, y.length), ex = i => x[Math.min(i, x.length - 1)], ey = i => y[Math.min(i, y.length - 1)]; out.tail = []; for (let i = 0; i < n; i++) out.tail.push(mix(ex(i), ey(i))); }
    else out[k] = mix(x, y);
  }
  void m; return out;
}
// the cat's timeline: [time, pose, ease-in seconds]
const CAT_TL = [[0, 'curl'], [4.3, 'headup', 1], [6.9, 'stand', 1], [8.3, 'stretch', .9], [10.5, 'stand', .8], [11.5, 'sit', .9], [12.6, 'siteFront', .7], [15.2, 'loaf', 1.4]];
function catPoseAt(t){
  let i = 0; while (i < CAT_TL.length - 1 && CAT_TL[i + 1][0] <= t) i++;
  const [t0, name] = CAT_TL[i], nxt = CAT_TL[i + 1];
  let p = CAT_POSES[name];
  // ease into each pose over its transition time
  const [tPrev] = CAT_TL[i], prev = i > 0 ? CAT_POSES[CAT_TL[i - 1][1]] : p, dur = CAT_TL[i][2] || .01;
  if (i > 0 && t - tPrev < dur) p = mixPose(prev, p, ease((t - tPrev) / dur));
  p = Object.assign({}, p);
  void t0; void nxt;
  // little lives on top of the poses
  const breathe = Math.sin(t * 2.2) * (name === 'curl' || name === 'loaf' ? .55 : .25);
  p.body = p.body.slice(); p.body[3] += breathe; p.body[1] -= breathe * .5;
  p.ear = (t > 3.2 && t < 3.7) ? Math.sin((t - 3.2) * 25) * .5 + .5 : 0;          // an ear flick before she wakes
  // eyes: open after waking, the odd blink, a slow blink when she looks at you
  let eyes = p.eyes;
  if (t > 5.6 && t < 6.9) eyes = t < 5.9 ? (t - 5.6) / .3 : 1;
  if (t > 6.3 && t < 6.45) eyes = 0;
  if (t > 13.4 && t < 14.4) eyes = t < 13.8 ? 1 - (t - 13.4) / .4 : t < 14.0 ? 0 : (t - 14) / .4;    // the slow blink
  if (t >= 15.2) eyes = lerp(1, .45, clamp((t - 15.2) / 1.2, 0, 1));
  p.eyes = eyes;
  p.yawn = (t > 8.9 && t < 10.1) ? Math.sin((t - 8.9) / 1.2 * Math.PI) : 0;
  // the tail tip keeps moving
  p.tail = p.tail.map(q => q.slice()); const tip = p.tail[p.tail.length - 1];
  tip[0] += Math.sin(t * 1.7) * (name === 'curl' || name === 'loaf' ? .6 : 1.6); tip[1] += Math.cos(t * 1.3) * .5;
  return p;
}
function drawCat(pix, ox, oy, p0, light = 1, SC = 1.5){
  const W = Math.ceil(90 * SC), H = Math.ceil(64 * SC), HX = Math.round(45 * SC), HY = Math.round(56 * SC), X0 = ox - HX, Y0 = oy - HY;
  const sc = v => Array.isArray(v) ? v.map(sc) : v * SC;
  const p = Object.assign({ tailFront:0 }, p0, { body:[...p0.body.slice(0, 4).map(v => v * SC), p0.body[4]], chest:sc(p0.chest), hip:sc(p0.hip), head:sc(p0.head), legs:p0.legs.map(l => l.map(v => v * SC)), tail:sc(p0.tail) });
  const id = new Int8Array(W * H).fill(-1);
  const segD = (px, py, ax, ay, bx, by) => { const vx = bx - ax, vy = by - ay, l2 = vx * vx + vy * vy || 1e-6, t = clamp(((px - ax) * vx + (py - ay) * vy) / l2, 0, 1); return [Math.hypot(px - ax - vx * t, py - ay - vy * t), t]; };
  const [hx, hy, hr] = p.head, turn = clamp(p.turn, 0, 1);
  const ears = () => {
    // two triangles; in profile the far ear sits behind and right
    const e1 = [lerp(-.25, -.55, turn) * hr, -.8 * hr], e2 = [lerp(.35, .55, turn) * hr, -.75 * hr];
    return [e1, e2].map(([ex, ey], k) => { const tw = (k === 0 ? p.ear : 0) * .25; return [[hx + ex - 3.4 * SC, hy + ey + 1.5 * SC], [hx + ex + 3.4 * SC, hy + ey + 1.5 * SC], [hx + ex + ((k === 0 ? -1 : 1) * (1 + turn) * .6 + tw * 6) * SC, hy + ey + (-5.5 + tw * 3) * SC]]; });
  };
  const inTri = (x, y, [a, b, c]) => { const s = (p1, p2) => (x - p2[0]) * (p1[1] - p2[1]) - (p1[0] - p2[0]) * (y - p2[1]); const d1 = s(a, b), d2 = s(b, c), d3 = s(c, a); return !((d1 < 0 || d2 < 0 || d3 < 0) && (d1 > 0 || d2 > 0 || d3 > 0)); };
  const E = ears();
  const muz = [hx + lerp(-.72, 0, turn) * hr, hy + .35 * hr];
  const parts = [];
  // 0 far legs, 1 tail, 2 body, 3 near legs, 4 head
  const [bx, by, brx, bry, brot] = p.body, cr = Math.cos(-brot), sr = Math.sin(-brot);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++){
    const px = x + .5 - HX, py = y + .5 - HY; let best = -1;
    // far legs
    for (const k of [0, 1]){ const [ax, ay, ex, ey, r] = p.legs[k]; if (r > 0 && segD(px, py, ax, ay, ex, ey)[0] < r) best = 0; }
    // tail
    for (let i = 0; i + 1 < p.tail.length; i++){ const [d, t] = segD(px, py, ...p.tail[i], ...p.tail[i + 1]); const rr = lerp(2.6, 1.7, (i + t) / (p.tail.length - 1)) * SC; if (d < rr && p.tailFront < .5) best = 1; }
    // body: ellipse + chest + hip
    { const dx = px - bx, dy = py - by, u = dx * cr - dy * sr, v = dx * sr + dy * cr; if ((u / brx) ** 2 + (v / bry) ** 2 < 1) best = 2; }
    if (Math.hypot(px - p.chest[0], py - p.chest[1]) < p.chest[2] || Math.hypot(px - p.hip[0], py - p.hip[1]) < p.hip[2]) best = 2;
    for (const k of [2, 3]){ const [ax, ay, ex, ey, r] = p.legs[k]; if (r > 0 && segD(px, py, ax, ay, ex, ey)[0] < r) best = 3; }
    if (p.tailFront >= .5) for (let i = 0; i + 1 < p.tail.length; i++){ const [d, t] = segD(px, py, ...p.tail[i], ...p.tail[i + 1]); if (d < lerp(2.6, 1.7, (i + t) / (p.tail.length - 1)) * SC) best = 5; }
    // head, muzzle, ears
    if (Math.hypot((px - hx) / (hr * 1.08), (py - hy) / hr) < 1 || Math.hypot((px - muz[0]) / (4.2 * SC), (py - muz[1]) / (3 * SC)) < 1 || inTri(px, py, E[0]) || inTri(px, py, E[1])) best = 4;
    id[y * W + x] = best;
  }
  const at = (x, y) => (x < 0 || y < 0 || x >= W || y >= H) ? -1 : id[y * W + x];
  const put = (x, y, c) => pix.set(X0 + x, Y0 + y, c);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++){
    const k = at(x, y); const px = x + .5 - HX, py = y + .5 - HY;
    if (k < 0){
      // outline round the whole silhouette
      if (at(x - 1, y) >= 0 || at(x + 1, y) >= 0 || at(x, y - 1) >= 0 || at(x, y + 1) >= 0) put(x, y, CC.line);
      continue;
    }
    // inner lines where a nearer part overlaps a farther one
    const nb = [at(x - 1, y), at(x + 1, y), at(x, y - 1), at(x, y + 1)];
    if (k === 5 && nb.some(n => n === 2 || n === 3)){ put(x, y, CC.line); continue; }
    if ((k === 4 || k === 3) && nb.some(n => n >= 0 && n < k && n !== 3 - (k === 4 ? 0 : 3))){ put(x, y, CC.line); continue; }
    if (k === 2 && nb.some(n => n === 0 || n === 1)){ put(x, y, CC.d1); continue; }
    // light comes from the fire on the left
    let lit = 0, c;
    if (k === 4){
      const nx = (px - hx) / hr, ny = (py - hy) / hr;
      lit = -nx * .8 - ny * .5;
      const inMuzzle = Math.hypot((px - muz[0]) / ((4.2 - turn * 1.2) * SC), (py - muz[1] - turn * .8 * SC) / ((3 - turn * .9) * SC)) < 1 || (turn > .6 && ny > .45 && Math.abs(nx) < .3);
      const inEar = inTri(px, py, E[0]) || inTri(px, py, E[1]);
      if (inMuzzle){ c = lit > -.1 ? CC.w2 : CC.w1; }
      else if (inEar){
        const shrink = T => { const cx = (T[0][0] + T[1][0] + T[2][0]) / 3, cy = (T[0][1] + T[1][1] + T[2][1]) / 3 + .6 * SC; return T.map(([a, b]) => [lerp(cx, a, .5), lerp(cy, b, .5)]); };
        const inner = turn > .45 && (inTri(px, py, shrink(E[0])) || inTri(px, py, shrink(E[1])));
        c = inner ? CC.ear : lit > 0 ? CC.lt : CC.mid; }
      else {
        // forehead stripes
        const stripe = ny < -.25 && Math.abs(Math.sin((nx - lerp(-.3, 0, turn)) * 7)) > .86;
        c = stripe ? CC.d2 : lit > .45 * light ? CC.hi : lit > -.1 ? CC.lt : lit > -.6 ? CC.mid : CC.d2;
      }
    } else if (k === 1 || k === 5){
      const seg = Math.round((px + py) * .35); c = seg % 2 ? CC.d2 : CC.mid; if (py < p.tail[0][1] - 6 * SC && px < p.tail[0][0] + 6 * SC) c = seg % 2 ? CC.mid : CC.lt;
    } else if (k === 0){ c = CC.d2; const [,, ex, ey] = p.legs[0]; if (py > Math.max(p.legs[0][3], p.legs[1][3]) - 3 * SC) c = CC.w0; void ex; void ey; }
    else if (k === 3){
      let leg = 2; { let bd = 1e9; for (const j of [2, 3]){ const d = segD(px, py, ...p.legs[j].slice(0, 4))[0]; if (d < bd){ bd = d; leg = j; } } }
      const L4 = p.legs[leg], sock = py > L4[3] - 3.5 * SC;
      const nx = (px - (L4[0] + L4[2]) / 2) / SC;
      c = sock ? (nx < 0 ? CC.w2 : CC.w1) : nx < -.8 ? CC.lt : nx < .8 ? CC.mid : CC.d2;
    } else {
      // body: tabby bands across the back, white belly and chest
      const dx = px - bx, dy = py - by, u = dx * cr - dy * sr, v = dx * sr + dy * cr;
      const nu = u / brx, nv = v / bry;
      lit = -nu * .55 - nv * .8;
      const belly = (Math.abs(p.body[4]) < .5 && nv > .74) || (Math.hypot(px - p.chest[0], py - p.chest[1]) < p.chest[2] * .85 && px < p.chest[0] - 2 * SC && py > p.chest[1]);
      const band = Math.sin(u / SC * .62 + Math.sin(v / SC * .4) * 1.2) > .55 && nv < .35;
      if (belly) c = lit > -.5 ? CC.w1 : CC.w0;
      else c = band ? (lit > .3 ? CC.mid : CC.d2) : lit > .55 * light ? CC.hi : lit > .05 ? CC.lt : lit > -.45 ? CC.mid : CC.d2;
    }
    put(x, y, c);
  }
  // face: eyes, nose, mouth
  const eye = (ex, ey) => {
    const X = Math.round(ex + HX), Y = Math.round(ey + HY);
    if (p.eyes > .7){ put(X, Y, CC.eye); put(X + 1, Y, CC.eye); put(X, Y + 1, CC.eye); put(X + 1, Y + 1, CC.line); put(X, Y - 1, CC.line); put(X + 1, Y - 1, CC.line); put(X, Y, CC.eyeHi); }
    else if (p.eyes > .3){ put(X, Y, CC.line); put(X + 1, Y, CC.line); put(X, Y + 1, CC.eye); put(X + 1, Y + 1, CC.eye); }
    else { put(X - 1, Y + 1, CC.line); put(X, Y, CC.line); put(X + 1, Y, CC.line); put(X + 2, Y + 1, CC.line); }   // a contented closed arc
  };
  const ey = hy - .05 * hr;
  if (turn < .5) eye(hx - .48 * hr - 1, ey);
  else { eye(hx - .42 * hr - 1, ey); eye(hx + .42 * hr - 1, ey); }
  const nX = Math.round(muz[0] + HX + (turn < .5 ? -2.5 * SC : 0)), nY = Math.round(muz[1] + HY - 1.5);
  put(nX, nY, CC.nose); put(nX + 1, nY, CC.nose); put(nX, nY + 1, CC.line);
  if (p.yawn > .2){ const h = Math.round(p.yawn * 3); for (let k = 0; k < h; k++){ put(nX - 1, nY + 2 + k, CC.line); put(nX, nY + 2 + k, k === h - 1 ? CC.line : CC.nose); put(nX + 1, nY + 2 + k, CC.line); } }
  else if (turn > .5){ put(nX - 1, nY + 2, CC.line); put(nX + 2, nY + 2, CC.line); }
  // whiskers, catching the firelight
  const wy = nY + 1, wx = nX;
  if (turn > .5){ for (const s of [-1, 1]) for (let k = 0; k < 2; k++) for (let j = 5; j < 9; j++) put(wx + (s < 0 ? 0 : 1) + s * j, wy + k * 2 + (j > 7 ? k : 0), CC.w1); }
  else { for (let k = 0; k < 2; k++) for (let j = 2; j < 7; j++) put(wx - j, wy + k * 2 + (j > 5 ? k : 0), j > 4 ? CC.w2 : CC.w1); }
}

/* Chimney smoke: soft puffs that rise, drift with the wind and thin out, drawn in whole art pixels. */
function drawSmoke(pix, x0, y0, t, { wind = 1, rate = 1.4, life = 6 } = {}){
  const cols = ['#9298bc', '#767ca6', '#5b608c', '#444873'].map(rgb);
  const n = Math.ceil(life * rate);
  for (let i = n; i >= 0; i--){
    const birth = Math.floor(t * rate) - i, age = t - birth / rate; if (age < 0 || age > life) continue;
    const k = age / life, h = hash2(birth, 77);
    const x = x0 + age * (2.2 + h) * wind + Math.sin(age * 1.2 + h * 6) * 2 * k, y = y0 - age * (6 - k * 2.2), rad = 2 + k * 6 + h * 1.5;
    for (let yy = Math.floor(y - rad); yy <= Math.ceil(y + rad); yy++) for (let xx = Math.floor(x - rad); xx <= Math.ceil(x + rad); xx++){
      const d = Math.hypot(xx + .5 - x, yy + .5 - y) / rad; if (d > 1) continue;
      const fade = k * 1.05 + d * d * .3 - .05; if (fade > bayer(xx + birth, yy)) continue;   // dissolves from the edges as it rises
      pix.set(xx, yy, cols[Math.min(3, Math.floor(k * 3 + (d > .6 ? 1 : 0) + ((xx - x) < -rad * .3 ? 0 : 0)))]);
    }
  }
}

/* ---------- stage: whole-number upscale with smooth, screen-pixel camera moves ---------- */
export class Stage {
  constructor(canvas){ this.cv = canvas; this.ctx = canvas.getContext('2d'); this.resize(); }
  resize(){
    const dpr = 1, W = Math.max(1, Math.round(this.cv.clientWidth * dpr)) || innerWidth, H = Math.max(1, Math.round(this.cv.clientHeight * dpr)) || innerHeight;
    this.cv.width = W; this.cv.height = H; this.W = W; this.H = H;
    // whole-number scale so every art pixel is the same size; never let the view run past the painted layers
    let s = Math.max(2, Math.round(H / 180));
    while (s > 1 && (W / s > AW - 40 || H / s > AH - 12)) s++;
    this.s = s; this.vw = W / s; this.vh = H / s;
    this.ctx.imageSmoothingEnabled = false;
  }
  // draw a layer canvas whose centre sits at the screen centre, shifted by (ox, oy) art pixels
  layer(c, ox = 0, oy = 0, alpha = 1){
    const s = this.s, x = Math.round(this.W / 2 + (-c.width / 2 - ox) * s), y = Math.round(this.H / 2 + (-c.height / 2 - oy) * s);
    this.ctx.globalAlpha = alpha; this.ctx.drawImage(c, x, y, c.width * s, c.height * s); this.ctx.globalAlpha = 1;
  }
  // art-space point (layer coordinates) to screen pixels, for things drawn straight onto the screen
  toScreen(ax, ay, ox = 0, oy = 0){ return [Math.round(this.W / 2 + (ax - AW / 2 - ox) * this.s), Math.round(this.H / 2 + (ay - AH / 2 - oy) * this.s)]; }
}

/* ---------- falling snow, drawn straight to the screen in whole art pixels ---------- */
class Snowfall {
  constructor(n, { size = 1, speed = 10, drift = 3, seed = 1, color = '#dfe7f2', alpha = 1 } = {}){
    const r = rng(seed); this.p = []; this.size = size; this.speed = speed; this.drift = drift; this.color = color; this.alpha = alpha;
    for (let i = 0; i < n; i++) this.p.push({ x:r(), y:r(), ph:r() * 6.28, sp:.75 + r() * .5 });
  }
  draw(st, t, { clip = null } = {}){
    const c = st.ctx, s = st.s, vw = st.vw + 4, vh = st.vh + 4;
    c.fillStyle = this.color; c.globalAlpha = this.alpha;
    for (const p of this.p){
      const y = ((p.y * vh + t * this.speed * p.sp) % vh) - 2;
      const x = (((p.x * vw + Math.sin(t * .7 + p.ph) * this.drift + t * this.drift * .5) % vw) + vw) % vw - 2;
      const sx = Math.round(x * s), sy = Math.round(y * s);
      if (clip && !clip(x, y)) continue;
      c.fillRect(sx, sy, this.size * s, this.size * s);
    }
    c.globalAlpha = 1;
  }
}

/* ---------- scene definitions ---------- */
// the game's bulb colours: lit, dim, and the little cap
const BULB = ['#FF5A4E', '#6BD66B', '#FFD15C', '#5FA8FF', '#FF8AD0'].map(c => { const n = parseInt(c.slice(1), 16), d = '#' + [(n >> 16) & 255, (n >> 8) & 255, n & 255].map(v => Math.round(v * .45).toString(16).padStart(2, '0')).join(''); return [rgb(c), rgb(d), rgb('#1e2a1e')]; });
function makeScenes(){
  const S = {};
  const m = paintMountainScene();
  const skyWork = new Pix(AW, AH);
  const flakesFar = new Snowfall(90, { size:1, speed:5, drift:2, seed:3, color:'#8c97bd' });
  const flakesMid = new Snowfall(70, { size:1, speed:9, drift:4, seed:4, color:'#c9d3ea' });
  const flakesNear = new Snowfall(26, { size:2, speed:16, drift:6, seed:5, color:'#eef3fb' });
  S.mountain = {
    dur:12,
    draw(st, t){
      const k = ease(clamp(t / 12, 0, 1)), cx = lerp(16, -16, k), cy = lerp(4, -2, k);
      // stars twinkle
      skyWork.copyFrom(m.sky.base);
      for (const s of m.sky.stars){
        const tw = .5 + .5 * Math.sin(t * s.sp + s.ph);
        const c = s.b > .93 ? (tw > .5 ? '#ffffff' : '#bfc6e6') : s.b > .7 ? (tw > .3 ? '#aab2d8' : '#6c7299') : '#5a5f8c';
        skyWork.set(s.x, s.y, rgb(c));
        if (s.b > .975 && tw > .7){ for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) skyWork.set(s.x + dx, s.y + dy, rgb('#7d84b3')); }
      }
      skyWork.commit();
      st.layer(skyWork.c, cx * .05, cy * .05);
      st.layer(m.far.c, cx * .12, cy * .1);
      st.layer(m.peaks.c, cx * .2, cy * .16);
      st.layer(m.mist.c, cx * .25, cy * .2);
      // the far window light breathes a little
      { const [sx, sy] = st.toScreen(m.speck[0], m.speck[1], cx * .2, cy * .16), s = st.s, a = .75 + Math.sin(t * 1.3) * .2;
        st.ctx.globalAlpha = a * .35; st.ctx.fillStyle = '#f0a050'; st.ctx.fillRect(sx - s, sy, s * 3, s); st.ctx.fillRect(sx, sy - s, s, s * 3);
        st.ctx.globalAlpha = a; st.ctx.fillStyle = '#ffd58a'; st.ctx.fillRect(sx, sy, s, s); st.ctx.globalAlpha = 1; }
      flakesFar.draw(st, t);
      st.layer(m.hills.c, cx * .38, cy * .3);
      st.layer(m.field.c, cx * .62, cy * .5);
      flakesMid.draw(st, t);
      st.layer(m.near.c, cx * 1.1, cy * .8);
      flakesNear.draw(st, t);
    },
  };
  const cab = paintCabinScene(m), dyn = new Pix(AW, AH), skyWork2 = new Pix(AW, AH);
  const flick = t => { const n = vnoise(t * 3.1, 1.7) * .6 + vnoise(t * 7.3, 4.1) * .4; return n < .38 ? 0 : n < .62 ? 1 : 2; };
  const drawSky = (st, t, ox, oy) => {
    skyWork2.copyFrom(m.sky.base);
    for (const s of m.sky.stars){ const tw = .5 + .5 * Math.sin(t * s.sp + s.ph); skyWork2.set(s.x, s.y, rgb(s.b > .93 ? (tw > .5 ? '#ffffff' : '#bfc6e6') : s.b > .7 ? (tw > .3 ? '#aab2d8' : '#6c7299') : '#5a5f8c')); }
    skyWork2.commit(); st.layer(skyWork2.c, ox, oy);
  };
  // the cabin scene: cam = {x, y, push (0..1 how far the foreground has slid away)}
  const drawCabin = (st, t, cam) => {
    drawSky(st, t, cam.x * .05, cam.y * .05 - 26);
    st.layer(m.far.c, cam.x * .1, cam.y * .1 + 20);
    st.layer(cab.forest.c, cam.x * .3, cam.y * .25);
    flakesFar.draw(st, t);
    st.layer(cab.cabin[flick(t)].c, cam.x * .55, cam.y * .45);
    dyn.u.fill(0); drawSmoke(dyn, cab.chimney[0], cab.chimney[1], t + 20);
    for (const [x, y, c] of cab.bulbs){ const on = Math.sin(t * 1.6 + x * .7) > -.6; dyn.set(x, y - 1, BULB[c][2]); dyn.set(x, y, BULB[c][on ? 0 : 1]); if (on){ dyn.set(x, y + 1, BULB[c][1]); } }
    dyn.commit();
    st.layer(dyn.c, cam.x * .55, cam.y * .45);
    flakesMid.draw(st, t);
    // the foreground pines part as the camera moves in
    const p = cam.push;
    st.ctx.save(); st.ctx.beginPath(); st.ctx.rect(0, 0, st.W / 2, st.H); st.ctx.clip(); st.layer(cab.front.c, cam.x * 1.1 + p * 60, cam.y + p * 26); st.ctx.restore();
    st.ctx.save(); st.ctx.beginPath(); st.ctx.rect(st.W / 2, 0, st.W / 2, st.H); st.ctx.clip(); st.layer(cab.front.c, cam.x * 1.1 - p * 60, cam.y + p * 26); st.ctx.restore();
    flakesNear.draw(st, t);
  };
  S.cabin = {
    dur:12,
    draw(st, t){ const k = ease(clamp(t / 12, 0, 1)); drawCabin(st, t, { x:lerp(26, 14, k), y:lerp(-2, 4, k), push:k }); },
  };
  const let_ = paintLetterScene(), dyn2 = new Pix(AW, AH);
  const winFlakes = []; { const r = rng(9); for (let i = 0; i < 40; i++) winFlakes.push([r(), r(), .6 + r() * .8]); }
  S.letter = {
    dur:24,
    draw(st, t){
      const k = ease(clamp(t / 16, 0, 1)), cam = { x:lerp(-10, -4, k), y:lerp(-12, 10, k) }, f = flick(t);
      // the view out the window and its snow sit behind the room
      dyn2.u.fill(0); dyn2.u.set(let_.outside.u);
      const [a, b, c, d] = let_.window;
      for (const [fx, fy, sp] of winFlakes){ const x = a + ((fx * (c - a) + t * 3 * sp) % (c - a)), y = b + ((fy * (d - b) + t * 9 * sp) % (d - b)); dyn2.set(x, y, rgb(sp > 1 ? '#eef3fb' : '#9fb0d0')); }
      dyn2.commit(); st.layer(dyn2.c, cam.x * .4, cam.y * .4);
      st.layer(let_.room[f].c, cam.x * .4, cam.y * .4);
      dyn.u.fill(0); drawFire(dyn, let_.fire.box, t, .9); drawPot(dyn, let_.fire.box); drawBulbs(dyn, let_.bulbs, t); dyn.commit(); st.layer(dyn.c, cam.x * .4, cam.y * .4);
      st.layer(let_.table[f].c, cam.x, cam.y);
      dyn.u.fill(0); drawCandleFlame(dyn, let_.candle[0], let_.candle[1], t);
      for (let i = 0; i < 3; i++){ const ph = (t * .35 + i / 3) % 1, x = let_.mug[0] - 2 + i * 2 + Math.round(Math.sin(ph * 6 + i) * 1.5), y = let_.mug[1] - ph * 16; if (ph * 1.2 < 1 - bayer(x | 0, y | 0) * .5) dyn.set(x, y, rgb(ph < .5 ? '#b9a48c' : '#7d6a5c')); }
      dyn.commit(); st.layer(dyn.c, cam.x, cam.y);
    },
  };
  const hearth = paintHearthScene();
  S.hearth = {
    dur:19,
    draw(st, t){
      const k = ease(clamp(t / 19, 0, 1)), cam = { x:lerp(12, 22, k), y:lerp(-2, -7, k) }, f = flick(t);
      dyn2.u.fill(0); dyn2.u.set(hearth.outside.u);
      { const [a, b, c, d] = hearth.window; for (const [fx, fy, sp] of winFlakes){ const x = a + ((fx * (c - a) + t * 3 * sp) % (c - a)), y = b + ((fy * (d - b) + t * 9 * sp) % (d - b)); dyn2.set(x, y, rgb(sp > 1 ? '#eef3fb' : '#9fb0d0')); } }
      dyn2.commit(); st.layer(dyn2.c, cam.x, cam.y);
      st.layer(hearth.room[f].c, cam.x, cam.y);
      dyn.u.fill(0); drawFire(dyn, hearth.fire.box, t, 1.3); drawPot(dyn, hearth.fire.box); drawBulbs(dyn, hearth.bulbs, t);
      // the cat, posed at 12 frames a second like hand animation
      const tq = Math.floor(t * 12) / 12;
      // a soft shadow under her
      for (let x = -34; x <= 34; x++) for (let y = -3; y <= 3; y++) if ((x / 34) ** 2 + (y / 3.5) ** 2 < 1 && ((x + y) & 1)) dyn.set(hearth.rug[0] + 2 + x, hearth.rug[1] - 2 + y, rgb('#3a160e'));
      drawCat(dyn, hearth.rug[0], hearth.rug[1] - 3, catPoseAt(tq), f === 2 ? .9 : 1);
      dyn.commit(); st.layer(dyn.c, cam.x, cam.y);
    },
  };
  return S;
}

/* ---------- development hook: render one scene at a time ---------- */
export function devRender(canvas, name, t){
  const st = new Stage(canvas);
  const S = devRender.S || (devRender.S = makeScenes());
  st.ctx.fillStyle = '#000'; st.ctx.fillRect(0, 0, st.W, st.H);
  S[name].draw(st, t);
  return { s:st.s, vw:st.vw, vh:st.vh };
}

/* =========================================================
   Music: a short piece for felt piano, written for the opening.
   F major, 64 bpm, 16 bars; the left hand rolls gentle broken chords, the right hand sings a slow tune.
   ========================================================= */
const N_ = { C2:36, D2:38, E2:40, F2:41, G2:43, A2:45, Bb2:46, C3:48, D3:50, E3:52, F3:53, G3:55, A3:57, Bb3:58, C4:60, D4:62, E4:64, F4:65, G4:67, A4:69, Bb4:70, C5:72, D5:74, E5:76, F5:77 };
// bar chords as [bass, then the broken-chord notes]
const SCORE_LH = [
  ['F2', 'C3', 'F3', 'A3'], ['E2', 'C3', 'G3', 'C4'], ['D2', 'A2', 'D3', 'F3'], ['Bb2', 'F3', 'Bb3', 'D4'],
  ['A2', 'C3', 'F3', 'A3'], ['G2', 'D3', 'F3', 'Bb3'], ['C3', 'G3', 'Bb3', 'E4'], ['F2', 'C3', 'F3', 'A3'],
  ['Bb2', 'F3', 'Bb3', 'D4'], ['A2', 'C3', 'F3', 'A3'], ['G2', 'D3', 'G3', 'Bb3'], ['C3', 'G3', 'Bb3', 'E4'],
  ['D2', 'A2', 'D3', 'F3'], ['Bb2', 'F3', 'Bb3', 'D4'], ['C3', 'G3', 'C4', 'E4'], ['F2', 'C3', 'F3', 'A3'],
];
// melody per bar: [note, beats] (null = rest)
const SCORE_RH = [
  [[null, 1], ['A4', 1], ['C5', 2]], [['G4', 2], ['E4', 1], ['G4', 1]], [['F4', 3], ['A4', 1]], [['D5', 2], ['C5', 1], ['Bb4', 1]],
  [['A4', 2], ['G4', 1], ['F4', 1]], [['Bb4', 2], ['A4', 1], ['G4', 1]], [['G4', 2], ['E4', 2]], [['F4', 4]],
  [['F5', 2], ['D5', 2]], [['C5', 2], ['A4', 2]], [['Bb4', 1], ['A4', 1], ['G4', 2]], [['E4', 2], ['G4', 2]],
  [['A4', 2], ['F4', 1], ['A4', 1]], [['D5', 3], ['C5', 1]], [['C5', 2], ['Bb4', 1], ['E4', 1]], [['F4', 4]],
];
const BEAT = 60 / 64;
class IntroMusic {
  constructor(ad){
    this.ad = ad; const c = ad.ctx;
    this.level = 2;   // the piano leads the opening; the wind and fire sit underneath it
    this.out = c.createGain(); this.out.gain.value = 0;
    const warm = c.createBiquadFilter(); warm.type = 'lowpass'; warm.frequency.value = 3600; warm.Q.value = .4;
    this.out.connect(warm).connect(ad.music);
    this.verb = c.createGain(); this.verb.gain.value = .55; this.verb.connect(ad.verb);
    const n = c.sampleRate * .05, b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0);
    for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 3);
    this.hammer = b; this.bar = 0; this.on = false;
  }
  note(t, m, vel, dur){
    const c = this.ad.ctx, f = 440 * Math.pow(2, (m - 69) / 12);
    const g = c.createGain(); g.gain.value = 1; g.connect(this.out);
    const sv = c.createGain(); sv.gain.value = .6; g.connect(sv).connect(this.verb);
    const decay = clamp(3.4 * Math.pow(262 / f, .4), .9, 5);
    for (const [k, a] of [[1, 1], [2, .38], [3, .16], [4, .08], [5, .04], [6, .02]]){
      const o = c.createOscillator(), og = c.createGain(), pk = a * vel * .11 * (f * k > 4000 ? .4 : 1);
      o.frequency.value = f * k * (1 + .0004 * k * k); o.detune.value = (k === 1 ? (Math.random() - .5) * 4 : 0);
      og.gain.setValueAtTime(0, t); og.gain.linearRampToValueAtTime(pk, t + .006);
      og.gain.setTargetAtTime(0, t + .006, decay / (2.4 * Math.sqrt(k)));
      og.gain.setTargetAtTime(0, t + dur, .18);
      o.connect(og).connect(g); o.start(t); o.stop(t + dur + 1.4);
    }
    const h = c.createBufferSource(); h.buffer = this.hammer; const hf = c.createBiquadFilter(); hf.type = 'bandpass'; hf.frequency.value = 1400 + vel * 1200; hf.Q.value = .8;
    const hg = c.createGain(); hg.gain.value = vel * .018; h.connect(hf).connect(hg).connect(g); h.start(t);
  }
  start(){
    if (this.on) return; const c = this.ad.ctx;
    this.on = true; this.next = c.currentTime + .4; this.bar = 0;
    this.out.gain.cancelScheduledValues(c.currentTime); this.out.gain.setValueAtTime(this.out.gain.value, c.currentTime); this.out.gain.linearRampToValueAtTime(this.level, c.currentTime + 2.5);
  }
  stop(fade = 2.2){ if (!this.on) return; this.on = false; const c = this.ad.ctx; this.out.gain.cancelScheduledValues(c.currentTime); this.out.gain.setValueAtTime(this.out.gain.value, c.currentTime); this.out.gain.linearRampToValueAtTime(0, c.currentTime + fade); }
  tick(){
    if (!this.on) return; const c = this.ad.ctx;
    while (this.next < c.currentTime + .5){
      const t = this.next, i = this.bar % 16, loop = Math.floor(this.bar / 16), soft = loop > 0 ? .8 : 1;
      const lh = SCORE_LH[i].map(n => N_[n]);
      // bass on the downbeat, then a rolling pattern in eighths
      this.note(t, lh[0], .5 * soft, BEAT * 3.6);
      const pat = [1, 2, 3, 2, 1, 2, 3, 2];
      pat.forEach((k, j) => { if (j) this.note(t + j * BEAT / 2 + (Math.random() - .5) * .012, lh[k], (j % 2 ? .22 : .3) * soft, BEAT * 1.6); });
      let b = 0;
      for (const [n, len] of SCORE_RH[i]){ if (n) this.note(t + b * BEAT + .02, N_[n] + (loop % 2 ? 12 : 0) * 0, (b === 0 ? .62 : .5) * soft, len * BEAT * 1.05); b += len; }
      // the last bar of each pass gets a soft high octave to close the phrase
      if (i === 15) this.note(t + BEAT * 2, N_.F5, .28 * soft, BEAT * 3);
      this.next += BEAT * 4; this.bar++;
    }
  }
}

/* A typewriter, synthesised to match the game's dialog: a soft felted key tap with a small wooden knock under it,
   a muffled carriage return between paragraphs and a gentle margin bell at the end. It ticks on roughly every other
   letter (always on punctuation), so it patters instead of buzzing, and a lowpass keeps every click warm. */
class Typewriter {
  constructor(ad){
    this.ad = ad; const c = ad.ctx, n = c.sampleRate * .5, b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0);
    let l = 0; for (let i = 0; i < n; i++){ l = (l + .02 * (Math.random() * 2 - 1)) / 1.02; d[i] = l * 3.5; }   // brown noise: soft, no fizz
    this.noise = b; this.last = 0;
    this.out = c.createGain(); this.out.gain.value = .8;
    const warm = c.createBiquadFilter(); warm.type = 'lowpass'; warm.frequency.value = 3200; warm.Q.value = .5;
    this.out.connect(warm).connect(ad.sfxBus);
  }
  tone(t, f0, f1, dur, vol){
    const c = this.ad.ctx, o = c.createOscillator(), g = c.createGain(); o.type = 'sine';
    o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + dur);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol, t + .004); g.gain.exponentialRampToValueAtTime(.0001, t + dur);
    o.connect(g).connect(this.out); o.start(t); o.stop(t + dur + .02);
  }
  burst(t, { f, q = 1, type = 'bandpass', vol, dur, off = 0 }){
    const c = this.ad.ctx, s = c.createBufferSource(); s.buffer = this.noise;
    const fl = c.createBiquadFilter(); fl.type = type; fl.frequency.value = f; fl.Q.value = q;
    const g = c.createGain(); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol, t + .002); g.gain.exponentialRampToValueAtTime(.0001, t + dur);
    s.connect(fl).connect(g).connect(this.out); s.start(t, off); s.stop(t + dur + .02);
  }
  key(ch){
    const c = this.ad.ctx, t = c.currentTime + .005, j = Math.random(), heavy = /[.,!?]/.test(ch);
    if (ch === ' ' || (!heavy && t - this.last < .055)) return;   // spaces are silent, and taps never come faster than ~18 a second
    this.last = t;
    this.burst(t, { f:(heavy ? 1500 : 2000) + j * 500, type:'lowpass', q:.9, vol:heavy ? .13 : .09, dur:.03 + j * .012, off:j * .3 });   // the felted key
    this.tone(t, (heavy ? 260 : 330) + j * 60, heavy ? 190 : 250, .05, heavy ? .055 : .035);                                          // a small wooden knock
  }
  ret(){
    const c = this.ad.ctx, t = c.currentTime + .05;
    const s = c.createBufferSource(); s.buffer = this.noise; const f = c.createBiquadFilter(); f.type = 'bandpass'; f.Q.value = 2;
    f.frequency.setValueAtTime(900, t); f.frequency.linearRampToValueAtTime(2400, t + .28);
    const g = c.createGain(); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.05, t + .05); g.gain.linearRampToValueAtTime(0, t + .3);
    s.connect(f).connect(g).connect(this.out); s.start(t); s.stop(t + .32);
    this.burst(t + .3, { f:420, type:'lowpass', vol:.11, dur:.08 });
  }
  bell(){
    const c = this.ad.ctx, t = c.currentTime + .06;
    for (const [f, v, d] of [[1318, .03, 1.4], [2637, .006, .7], [1976, .01, 1]]){   // a soft, low ding, like the dialog's
      const o = c.createOscillator(), g = c.createGain(); o.frequency.value = f;
      g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + .004); g.gain.exponentialRampToValueAtTime(.0001, t + d);
      o.connect(g).connect(this.out); const vs = c.createGain(); vs.gain.value = .5; g.connect(vs).connect(this.ad.sfxVerb || this.ad.verb); o.start(t); o.stop(t + d + .05);
    }
  }
}

/* =========================================================
   Director: timeline, transitions, words on screen, input and sound.
   ========================================================= */
// Ada's letter: you've inherited her cabin
const LETTER = [
  'My dear,',
  "If you're reading this, then the cabin is yours now. I always hoped it would stay in the family, and there's no one I'd rather leave it to than you.",
  "I spent forty winters up here, keeping the fire going for whoever the snow sent my way. They were the happiest years of my life, and I hope the place brings you as much happiness as it brought me.",
  "There's always room for one more by the fire. Keep a pot on, keep the woodpile high, and always open the door.",
  "Take good care of the place. And look after Biscuit for me. She'll pretend she doesn't need you. She does.",
];
const SCENE_LINES = {
  mountain:'Somewhere beyond the mountain pass, there was a little cabin...',
  cabin:'For forty winters, your Grandma Ada kept its fire lit for any traveler the snow sent her way.',
  hearth:"You won't be alone up here.",
};
// ambience targets per scene: wind level, how open/bright the wind sounds, fire level
// (the wind sits a few dB under Ada's piano outdoors and is barely there indoors; the fire carries the inside scenes)
const AMB = { mountain:{ wind:.13, open:1, fire:0 }, cabin:{ wind:.11, open:.8, fire:.05 }, letter:{ wind:.04, open:0, fire:.5 }, hearth:{ wind:.03, open:0, fire:.8 } };

let SCENES = null;
// typed text keeps its full layout from the start: the rest of the line waits invisibly, so nothing jumps
function typed(el, n){ const full = el.dataset.full || ''; el.firstChild.textContent = full.slice(0, n); el.lastChild.textContent = full.slice(n); }
// Paint every scene ahead of time in small steps, so the intro starts without a pause.
export function prewarm(){
  if (SCENES || prewarm.busy) return;
  prewarm.busy = true;
  const idle = window.requestIdleCallback || (f => setTimeout(f, 60));
  idle(() => { try { SCENES = makeScenes(); } catch(e) { console.warn('intro paint failed', e); } prewarm.busy = false; }, { timeout:4000 });
}

export class Intro {
  /* opts: root (element to attach to), audio (adapter or null), onLock() to grab the mouse on a real key press,
     onDone(how) where how is 'continue' | 'skip'. It ends straight after Biscuit settles by the fire: no title card, no key to press. */
  constructor(opts){
    this.o = opts; this.t = 0; this.scene = 0; this.done = false; this.paused = false;
    this.order = ['mountain', 'cabin', 'letter', 'hearth'];
    const el = this.el = document.createElement('div');
    el.className = 'intro'; el.setAttribute('role', 'dialog'); el.setAttribute('aria-label', 'Opening');
    el.innerHTML = `
      <canvas class="intro-cv"></canvas>
      <div class="intro-vig"></div>
      <div class="intro-dim"></div>
      <div class="dialog intro-say" aria-live="polite"><div class="paper"><div class="line"><span></span><span class="ghost"></span></div></div></div>
      <div class="dialog intro-note" aria-live="polite"><div class="paper"><div class="lt-body"></div><p class="sig">All my love,<br>Grandma Ada</p><div class="more"><span>Click or E</span></div></div></div>
      <div class="intro-skip"><kbd>Space</kbd><span>next</span><kbd>Esc</kbd><span>skip</span></div>
      <div class="intro-black on"></div>`;
    (opts.root || document.body).appendChild(el);
    this.cv = el.querySelector('.intro-cv'); this.line = el.querySelector('.intro-say'); this.black = el.querySelector('.intro-black');
    this.letterEl = el.querySelector('.intro-note'); this.dim = el.querySelector('.intro-dim');
    const body = el.querySelector('.lt-body');
    this.paras = LETTER.map((txt, i) => { const p = document.createElement('p'); p.innerHTML = '<span></span><span class="ghost"></span>'; p.dataset.full = txt; typed(p, 0); if (i === 0) p.className = 'greet'; body.appendChild(p); return p; });
    this.sig = el.querySelector('.sig'); this.more = el.querySelector('.intro-note .more');
    this.st = new Stage(this.cv);
    this.bufA = document.createElement('canvas'); this.bufB = document.createElement('canvas');
    this.onKey = this.onKey.bind(this); this.onPointer = this.onPointer.bind(this); this.onResize = this.onResize.bind(this); this.loop = this.loop.bind(this);
    addEventListener('keydown', this.onKey, true);
    el.addEventListener('pointerdown', this.onPointer);
    addEventListener('resize', this.onResize);
    // audio
    const ad = opts.audio;
    if (ad && ad.ctx){ this.ad = ad; ad.pauseGameMusic(); this.music = new IntroMusic(ad); this.tw = new Typewriter(ad); this.amb = { wind:0, open:1, fire:0 }; }
    // paint (if the title screen hasn't already) behind the black, then begin
    requestAnimationFrame(() => requestAnimationFrame(() => {
      if (!SCENES) SCENES = makeScenes();
      this.S = SCENES; this.onResize(); this.start();
    }));
  }
  start(){
    this.t0 = performance.now(); this.sceneStart = 0; this.last = this.t0;
    this.black.classList.remove('on');      // fade in from black (CSS transition)
    if (this.music) this.music.start();
    this.enterScene(0);
    requestAnimationFrame(this.loop);
  }
  onResize(){
    this.st.resize();
    for (const b of [this.bufA, this.bufB]){ b.width = this.st.W; b.height = this.st.H; }
    // Bayer dissolve patterns: 17 coverage levels, one block per art pixel
    const s = this.st.s; this.pats = [];
    for (let lv = 0; lv <= 16; lv++){
      const c = document.createElement('canvas'); c.width = c.height = 4 * s; const x = c.getContext('2d'); x.fillStyle = '#000';
      for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) if (BAYER[j * 4 + i] * 16 < lv) x.fillRect(i * s, j * s, s, s);
      this.pats.push(this.st.ctx.createPattern(c, 'repeat'));
    }
  }
  get name(){ return this.order[this.scene]; }
  enterScene(i){
    this.scene = i; this.sceneStart = this.now(); this.lineShown = false; this.lineHidden = false;
    const n = this.name;
    this.line.classList.remove('on');
    if (n === 'letter'){ this.letterState = { shown:0, next:2.4, doneAt:0 }; }
  }
  now(){ return (performance.now() - this.t0) / 1000; }
  // move on to the next scene with a dithered dissolve; after the last one (Biscuit by the fire) the game begins.
  // byPlayer: a key or click asked for it, which is a real gesture, so the game may grab the mouse right away
  advance(byPlayer){
    if (this.trans) return;
    if (this.scene >= this.order.length - 1){ this.finish('continue', !!byPlayer); return; }
    if (this.name === 'letter'){ this.letterEl.classList.remove('on'); this.dim.classList.remove('on'); }
    this.line.classList.remove('on');
    const from = this.scene, fromStart = this.sceneStart;
    this.trans = { from, fromStart, start:this.now(), dur:1.3 };
    this.enterScene(from + 1);
  }
  loop(){
    if (this.done) return;
    requestAnimationFrame(this.loop);
    const T = this.now(), n = this.name, lt = T - this.sceneStart, sc = this.S[n];
    // draw the current scene, or dissolve from the previous one into it
    const st = this.st, ctx = st.ctx;
    if (this.trans){
      const k = (T - this.trans.start) / this.trans.dur;
      if (k >= 1) this.trans = null;
      else {
        const prev = this.S[this.order[this.trans.from]];
        this.drawTo(this.bufA, prev, T - this.trans.fromStart);
        this.drawTo(this.bufB, sc, lt);
        ctx.globalCompositeOperation = 'copy'; ctx.drawImage(this.bufA, 0, 0); ctx.globalCompositeOperation = 'source-over';
        const bx = this.bufB.getContext('2d'); bx.globalCompositeOperation = 'destination-in'; bx.fillStyle = this.pats[Math.round(clamp(k, 0, 1) * 16)]; bx.fillRect(0, 0, st.W, st.H); bx.globalCompositeOperation = 'source-over';
        ctx.drawImage(this.bufB, 0, 0);
      }
    }
    if (!this.trans){ ctx.fillStyle = '#05040a'; ctx.fillRect(0, 0, st.W, st.H); sc.draw(st, lt); }
    // words
    const line = SCENE_LINES[n];
    if (line){
      const [a, b] = n === 'hearth' ? [12.4, 18.2] : n === 'mountain' ? [2.2, 10.4] : [1.8, 10.6];
      if (lt > a && !this.lineShown){ const ln = this.line.querySelector('.line'); ln.dataset.full = line; typed(ln, 0); this.fitBox(this.line, ln); this.line.classList.add('on'); this.type(ln, 34); this.lineShown = true; }
      if (lt > b && !this.lineHidden){ this.line.classList.remove('on'); this.lineHidden = true; }
      if (lt > sc.dur) this.advance();
    }
    this.tickType(T);
    if (n === 'letter') this.tickLetter(lt);
    // sound
    if (this.ad){
      const tgt = AMB[n], k = 1 - Math.pow(.25, 1 / 60);
      for (const key of ['wind', 'open', 'fire']) this.amb[key] += (tgt[key] - this.amb[key]) * k;
      if (n === 'hearth' && lt > 15.6) this.purr(true);
      this.ad.amb(this.amb, T);
      if (this.music) this.music.tick();
    }
  }
  // Wrapped text leaves a box as wide as its unwrapped line; shrink it to the widest wrapped line instead.
  fitBox(box, ln){
    box.style.width = '';
    const r = document.createRange(); r.selectNodeContents(ln);
    let w = 0; for (const q of r.getClientRects()) w = Math.max(w, q.width);
    const pad = box.querySelector('.paper'), cs = getComputedStyle(pad);
    if (w) box.style.width = Math.ceil(w + parseFloat(cs.paddingLeft) + parseFloat(cs.paddingRight) + 2) + 'px';
  }
  drawTo(canvas, sc, t){
    const st = this.st, keep = st.ctx; st.ctx = canvas.getContext('2d'); st.ctx.imageSmoothingEnabled = false;
    st.ctx.fillStyle = '#05040a'; st.ctx.fillRect(0, 0, st.W, st.H); sc.draw(st, t); st.ctx = keep;
  }
  // the typewriter: the same pace and tick as the game's dialog
  type(el, rate, bell = true){ this.typing = { el, n:0, acc:0, rate, bell, full:el.dataset.full, last:this.now() }; }
  tickType(T){
    const ty = this.typing; if (!ty) return;
    ty.acc += (T - ty.last) * ty.rate; ty.last = T;
    while (ty.acc >= 1 && ty.n < ty.full.length){
      ty.acc--; ty.n++; const ch = ty.full[ty.n - 1];
      if (this.tw) this.tw.key(ch);
    }
    typed(ty.el, ty.n);
    if (ty.n >= ty.full.length){ this.typing = null; if (this.tw){ if (ty.bell) this.tw.bell(); else this.tw.ret(); } }
  }
  tickLetter(lt){
    const L = this.letterState;
    if (lt > 2 && !this.letterEl.classList.contains('on')){ this.letterEl.classList.add('on'); this.dim.classList.add('on'); }
    // type each paragraph in turn, with a breath between them
    if (L.shown < this.paras.length && lt > L.next && !this.typing){
      const p = this.paras[L.shown]; p.classList.add('on'); this.type(p, 38, L.shown === this.paras.length - 1);
      L.shown++; L.next = lt + .45;
    }
    if (L.shown === this.paras.length && !this.typing && !L.doneAt && lt > L.next){ this.sig.classList.add('on'); L.doneAt = lt; }
    if (L.doneAt && lt > L.doneAt + 1.2) this.more.classList.add('on');
    if (L.doneAt && lt > L.doneAt + 9) this.advance();
  }
  revealLetter(){
    const L = this.letterState; if (!L) return;
    if (!this.letterEl.classList.contains('on')){ this.letterEl.classList.add('on'); this.dim.classList.add('on'); }
    this.typing = null; this.paras.forEach(p => { p.classList.add('on'); typed(p, 1e9); }); this.sig.classList.add('on'); L.shown = this.paras.length;
    L.doneAt = this.now() - this.sceneStart; this.more.classList.add('on');
  }
  // a quiet purr once she settles
  purr(on){
    if (!this.ad || this.purring === on || (on && this.done)) return; this.purring = on;   // the frame that finishes the intro must not start it again
    const c = this.ad.ctx;
    if (on){
      const n = c.sampleRate * 2, b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0); let l = 0;
      for (let i = 0; i < n; i++){ l = (l + .04 * (Math.random() * 2 - 1)) / 1.04; d[i] = l * 4; }
      const src = c.createBufferSource(); src.buffer = b; src.loop = true;
      const lp = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 220;
      const am = c.createGain(); am.gain.value = .5; const lfo = c.createOscillator(); lfo.frequency.value = 24; const lg = c.createGain(); lg.gain.value = .5; lfo.connect(lg).connect(am.gain);
      const out = c.createGain(); out.gain.value = 0; out.gain.linearRampToValueAtTime(.32, c.currentTime + 1.5);
      src.connect(lp).connect(am).connect(out).connect(this.ad.ambBus); src.start(); lfo.start();
      this.purrNodes = { src, lfo, out };
    } else if (this.purrNodes){
      const { src, lfo, out } = this.purrNodes; out.gain.setTargetAtTime(0, c.currentTime, .3); src.stop(c.currentTime + 1.5); lfo.stop(c.currentTime + 1.5); this.purrNodes = null;
    }
  }
  onPointer(e){ e.preventDefault(); this.input(false, true); }
  onKey(e){
    if (this.done) return;
    // leave fullscreen, devtools and system shortcuts alone
    if (e.code === 'F11' || e.code === 'F12' || (e.altKey && e.code === 'Enter') || e.ctrlKey || e.metaKey) return;
    e.preventDefault(); e.stopImmediatePropagation();
    if (e.repeat) return;
    if (e.code === 'Escape'){ this.finish('skip', false); return; }
    this.input(true, false);
  }
  input(isKey){
    if (this.ad && this.ad.ctx.state === 'suspended') this.ad.ctx.resume();
    if (this.done || !this.S) return;
    const n = this.name, lt = this.now() - this.sceneStart;
    if (this.trans) return;
    if (n === 'letter'){ const L = this.letterState; if (L.doneAt) this.advance(); else if (lt > 1) this.revealLetter(); return; }
    if (this.typing && this.typing.el.closest('.intro-say')){ this.typing.n = this.typing.full.length; return; }
    if (lt > .8) this.advance(true);
    void isKey;
  }
  // end: fade to black, hand back to the game
  finish(how, canLock){
    if (this.done) return; this.done = true;
    try { localStorage.setItem(INTRO_SEEN_KEY, '1'); } catch(e) {}
    if (canLock && this.o.onLock) this.o.onLock();
    this.black.classList.add('on', 'slow');
    if (this.music) this.music.stop(2.4);
    this.purr(false);
    removeEventListener('keydown', this.onKey, true); removeEventListener('resize', this.onResize);
    // keep drawing under the fade so the snow doesn't freeze
    const keep = () => { if (!this.el.isConnected || this.gone) return; const T = this.now(); try { this.S[this.name].draw(this.st, T - this.sceneStart); } catch(e) {} requestAnimationFrame(keep); };
    requestAnimationFrame(keep);
    setTimeout(() => {
      this.o.onDone && this.o.onDone(how);
      if (this.ad) this.ad.resumeGameMusic();
      // reveal what's underneath (the game, or the title menu) through a second smooth fade
      this.gone = true; this.cv.style.visibility = 'hidden';
      this.el.querySelectorAll('.intro-letter, .intro-line, .intro-skip, .intro-vig, .intro-dim').forEach(n => { n.hidden = true; });
      requestAnimationFrame(() => { this.el.classList.add('leaving'); this.black.classList.remove('on'); });
      setTimeout(() => this.el.remove(), 1700);
    }, 1350);
  }
}
