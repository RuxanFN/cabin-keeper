// Bakes the window-wipe sounds from a real glass-cleaning recording (assets/sfx/source/glass_wipe.mp3, Christian's pick):
// - squeak_0..N: single cloth strokes cut out of it, softened to sit cosy in the cabin: pitched up a touch (cuter), the
//   rumble and the harsh top filtered off, a soft fade at each end, and quiet (peak -11 dBFS).
// - wipe_loop: a soft airy hush of cloth on glass under the strokes (filtered noise, seamless 1.2 s), its volume
//   follows the cloth's speed in frost.gd.
// Run: node godot/tools/bake_wipe.mjs   (needs Microsoft Edge or Chrome; it runs headless and quits). Updates index.json.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url));
const src = path.join(here, '..', 'assets', 'sfx', 'source');
const out = path.join(here, '..', 'assets', 'sfx', 'baked');
const browser = ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe',
  'C:/Program Files/Google/Chrome/Application/chrome.exe', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].find(f => fs.existsSync(f));
if (!browser) throw new Error('no Edge or Chrome found');

const PAGE = String.raw`(async () => {
  const SR = 32000;
  const buf = await new Promise((res, rej) => { const x = new XMLHttpRequest(); x.open('GET', 'glass_wipe.mp3'); x.responseType = 'arraybuffer'; x.onload = () => res(x.response); x.onerror = rej; x.send(); });
  const ab = await new OfflineAudioContext(1, 44100, 44100).decodeAudioData(buf);
  const ch = ab.getChannelData(0), sr = ab.sampleRate, W = Math.round(sr * 0.01);
  const rms = [];
  for (let i = 0; i + W <= ch.length; i += W) { let s = 0; for (let k = 0; k < W; k++) s += ch[i + k] ** 2; rms.push(Math.sqrt(s / W)); }
  // strokes: a loud peak, from where it rises out of the quiet to where it falls back
  const strokes = [];
  let last = -1e9;
  for (let i = 1; i < rms.length - 1; i++) {
    if (rms[i] < 0.2 || rms[i] < rms[i - 1] || rms[i] < rms[i + 1] || i - last < 35) continue;
    let a = i, b = i;
    while (a > 0 && i - a < 25 && rms[a] > 0.03) a--;
    while (b < rms.length - 1 && b - i < 55 && rms[b] > 0.025) b++;
    if (b - a >= 18) { strokes.push([a, b, rms[i]]); last = i; }
  }
  strokes.sort((p, q) => (q[1] - q[0]) - (p[1] - p[0]));
  const pick = strokes.slice(0, 6);
  const wav = (data) => {
    const n = data.length, b = new ArrayBuffer(44 + n * 2), v = new DataView(b);
    const s = (o, t) => { for (let i = 0; i < t.length; i++) v.setUint8(o + i, t.charCodeAt(i)); };
    s(0, 'RIFF'); v.setUint32(4, 36 + n * 2, true); s(8, 'WAVE'); s(12, 'fmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true);
    v.setUint16(22, 1, true); v.setUint32(24, SR, true); v.setUint32(28, SR * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true);
    s(36, 'data'); v.setUint32(40, n * 2, true);
    for (let i = 0; i < n; i++) v.setInt16(44 + i * 2, Math.max(-1, Math.min(1, data[i])) * 32767, true);
    let bin = ''; const u = new Uint8Array(b); for (let i = 0; i < u.length; i += 32768) bin += String.fromCharCode.apply(null, u.subarray(i, i + 32768));
    return btoa(bin);
  };
  const soften = async (seg, rate, peak) => {   // pitch up by rate, high-pass the rumble, low-pass the harsh top, soft ends
    const len = Math.ceil(seg.duration / rate * SR) + 64;
    const oc = new OfflineAudioContext(1, len, SR);
    const s = oc.createBufferSource(); s.buffer = seg; s.playbackRate.value = rate;
    const hp = oc.createBiquadFilter(); hp.type = 'highpass'; hp.frequency.value = 280; hp.Q.value = 0.6;
    const lp = oc.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 3000; lp.Q.value = 0.5;
    const pk = oc.createBiquadFilter(); pk.type = 'peaking'; pk.frequency.value = 2200; pk.Q.value = 1.0; pk.gain.value = -4;
    s.connect(hp).connect(lp).connect(pk).connect(oc.destination); s.start();
    const d = (await oc.startRendering()).getChannelData(0);
    const fi = Math.round(SR * 0.012), fo = Math.round(SR * 0.09);
    let m = 0;
    for (let i = 0; i < d.length; i++) {
      d[i] *= Math.min(1, i / fi) * Math.min(1, (d.length - 1 - i) / fo) ** 1.5;
      m = Math.max(m, Math.abs(d[i]));
    }
    for (let i = 0; i < d.length; i++) d[i] *= peak / m;
    return d;
  };
  const files = {};
  for (const [k, [a, b]] of pick.entries()) {
    const n = (b - a) * W, seg = new AudioBuffer({ length: n, sampleRate: sr, numberOfChannels: 1 });
    seg.copyToChannel(ch.slice(a * W, b * W), 0);
    files['squeak_' + k + '.wav'] = wav(await soften(seg, 1.12, 0.28));
  }
  // the loop: pink-ish noise through a wide glassy band, crossfaded end into start so it never clicks
  const L = Math.round(SR * 1.2), X = Math.round(SR * 0.3), oc = new OfflineAudioContext(1, L + X, SR);
  const nb = oc.createBuffer(1, L + X, SR), nd = nb.getChannelData(0);
  let p0 = 0, p1 = 0, p2 = 0;
  for (let i = 0; i < nd.length; i++) { const w = Math.random() * 2 - 1; p0 = .99765 * p0 + w * .099; p1 = .963 * p1 + w * .2965; p2 = .57 * p2 + w * 1.0526; nd[i] = (p0 + p1 + p2 + w * .1848) * .2; }
  const ns = oc.createBufferSource(); ns.buffer = nb;
  const bp = oc.createBiquadFilter(); bp.type = 'bandpass'; bp.frequency.value = 1700; bp.Q.value = 0.55;
  const lp2 = oc.createBiquadFilter(); lp2.type = 'lowpass'; lp2.frequency.value = 3800;
  ns.connect(bp).connect(lp2).connect(oc.destination); ns.start();
  const r = (await oc.startRendering()).getChannelData(0);
  const loop = new Float32Array(L);
  for (let i = 0; i < L; i++) loop[i] = r[i + X] * (i < X ? Math.sqrt(i / X) : 1) + (i < X ? r[i] * Math.sqrt(1 - i / X) : 0);
  let m = 0; for (const v of loop) m = Math.max(m, Math.abs(v));
  for (let i = 0; i < L; i++) loop[i] *= 0.16 / m;
  files['wipe_loop_0.wav'] = wav(loop);
  return { strokes: pick.map(([a, b, pk]) => [a / 100, (b - a) / 100, +pk.toFixed(2)]), files };
})()`;

const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'bake-wipe-'));
const port = 9300 + Math.floor(Math.random() * 500);
const p = spawn(browser, ['--headless=new', `--remote-debugging-port=${port}`, '--allow-file-access-from-files', `--user-data-dir=${prof}`, 'about:blank']);
const sleep = ms => new Promise(r => setTimeout(r, ms));
let ws;
for (let i = 0; i < 80 && !ws; i++) {
  try { const t = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); const pg = t.find(x => x.type === 'page'); if (pg) ws = new WebSocket(pg.webSocketDebuggerUrl); } catch { await sleep(250); }
}
await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = m => { const j = JSON.parse(m.data); if (pend[j.id]) { pend[j.id](j); delete pend[j.id]; } };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
await send('Page.navigate', { url: 'file:///' + src.replace(/\\/g, '/') + '/' });
await sleep(1200);
const res = await send('Runtime.evaluate', { expression: PAGE, awaitPromise: true, returnByValue: true });
ws.close(); p.kill();
if (res.result.exceptionDetails) throw new Error(JSON.stringify(res.result.exceptionDetails).slice(0, 600));
const v = res.result.result.value;
for (const f of fs.readdirSync(out)) if (/^squeak_\d+\.wav$/.test(f) && !v.files[f]) fs.rmSync(path.join(out, f));
for (const [n, b64] of Object.entries(v.files)) fs.writeFileSync(path.join(out, n === 'wipe_loop_0.wav' ? 'wipe_loop.wav' : n), Buffer.from(b64, 'base64'));
const idx = JSON.parse(fs.readFileSync(path.join(out, 'index.json'), 'utf8'));
idx.squeak = Object.keys(v.files).filter(n => n.startsWith('squeak_')).length;
idx.wipe_loop = 1;
fs.writeFileSync(path.join(out, 'index.json'), JSON.stringify(idx, null, 1) + '\n');
console.log('strokes [start s, length s, peak rms]:', JSON.stringify(v.strokes), 'squeaks', idx.squeak);
try { fs.rmSync(prof, { recursive: true, force: true }); } catch { /* the browser may still hold its profile a moment */ }
process.exit(0);
