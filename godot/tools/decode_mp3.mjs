// Decodes an mp3 (or any format the browser reads) to a mono 16-bit WAV (44.1 kHz, or the rate given), so tools/bake_recorded_sfx.py can cut and
// shape recordings in Python. Run: node godot/tools/decode_mp3.mjs <in.mp3> <out.wav> [rate]   (needs Edge or Chrome, headless).
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { spawn } from 'node:child_process';
const [inp, outp, rate = "44100"] = process.argv.slice(2);
if (!inp || !outp) throw new Error('usage: node decode_mp3.mjs <in> <out.wav>');
const browser = ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe',
  'C:/Program Files/Google/Chrome/Application/chrome.exe', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].find(f => fs.existsSync(f));
if (!browser) throw new Error('no Edge or Chrome found');
const b64 = fs.readFileSync(inp).toString('base64');
const PAGE = `(async () => {
  const bin = Uint8Array.from(atob(${JSON.stringify(b64)}), c => c.charCodeAt(0)).buffer;
  const ab = await new OfflineAudioContext(1, ${+rate}, ${+rate}).decodeAudioData(bin);   // resampled to the rate asked for
  const n = ab.length, out = new Int16Array(n);
  for (let i = 0; i < n; i++) { let s = 0; for (let c = 0; c < ab.numberOfChannels; c++) s += ab.getChannelData(c)[i]; out[i] = Math.max(-1, Math.min(1, s / ab.numberOfChannels)) * 32767; }
  let str = ''; const u8 = new Uint8Array(out.buffer);
  for (let i = 0; i < u8.length; i += 32768) str += String.fromCharCode.apply(null, u8.subarray(i, i + 32768));
  return { sr: ab.sampleRate, pcm: btoa(str) };
})()`;
const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'decode-'));
const port = 9300 + Math.floor(Math.random() * 500);
const p = spawn(browser, ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${prof}`, 'about:blank']);
const sleep = ms => new Promise(r => setTimeout(r, ms));
let ws;
for (let i = 0; i < 80 && !ws; i++) {
  try { const t = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); const pg = t.find(x => x.type === 'page'); if (pg) ws = new WebSocket(pg.webSocketDebuggerUrl); } catch { await sleep(250); }
}
await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = m => { const j = JSON.parse(m.data); if (pend[j.id]) { pend[j.id](j); delete pend[j.id]; } };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const res = await send('Runtime.evaluate', { expression: PAGE, awaitPromise: true, returnByValue: true });
ws.close(); p.kill();
if (res.result.exceptionDetails) throw new Error(JSON.stringify(res.result.exceptionDetails).slice(0, 600));
const { sr, pcm } = res.result.result.value;
const data = Buffer.from(pcm, 'base64'), h = Buffer.alloc(44);
h.write('RIFF', 0); h.writeUInt32LE(36 + data.length, 4); h.write('WAVEfmt ', 8); h.writeUInt32LE(16, 16); h.writeUInt16LE(1, 20);
h.writeUInt16LE(1, 22); h.writeUInt32LE(sr, 24); h.writeUInt32LE(sr * 2, 28); h.writeUInt16LE(2, 32); h.writeUInt16LE(16, 34);
h.write('data', 36); h.writeUInt32LE(data.length, 40);
fs.writeFileSync(outp, Buffer.concat([h, data]));
console.log('decoded', inp, '->', outp, (data.length / 2 / sr).toFixed(2) + ' s');
try { fs.rmSync(prof, { recursive: true, force: true }); } catch { /* still held */ }
process.exit(0);
