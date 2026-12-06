// 1.0's mini-game pads as reference PNGs (112x80): slices the pad code straight out of cabin-keeper.html ("Hands-on moments"
// up to updateMinigames), runs it in headless Chrome with fixed state, and saves each pad's canvas. tools/pad_shots.gd draws the
// same scenes with PadArt and diffs them pixel by pixel.  node godot/tools/pad_ref.mjs   (then: godot_console --headless --path godot --script tools/pad_shots.gd)
import fs from 'fs'; import path from 'path'; import os from 'os'; import { spawn } from 'child_process';
const here = path.dirname(decodeURIComponent(new URL(import.meta.url).pathname).replace(/^\/([A-Za-z]:)/, '$1'));
const html = fs.readFileSync(path.join(here, '../../cabin-keeper/cabin-keeper.html'), 'utf8');
const a = html.indexOf('/* ---------- Hands-on moments'), b = html.indexOf('function updateMinigames(dt, t)');
const pad = html.slice(a, b);
const out = path.join(here, '../screenshots/pads'); fs.mkdirSync(out, { recursive: true });
const scenes = fs.readFileSync(path.join(here, 'pad_scenes.js'), 'utf8');
const js = `(() => {
  const N = { time:3, logKind:null, axeStreak:2, boilT:0, potDish:'soup', potQ:2, seasonN:1, doughType:'choc' }, settings = { sens:1 }, keys = {};
  let swing = null; const RECIPES = { soup:{ color:0xC9792E } };
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v)), lerp = (a, b, t) => a + (b - a) * t, smoother = x => x * x * x * (x * (x * 6 - 15) + 10);
  let seed = 7; const R = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const cv = document.createElement('canvas'); cv.width = 112; cv.height = 80;
  const fake = { hidden:true, dataset:{}, style:{}, classList:{ add(){}, remove(){}, toggle(){} }, offsetWidth:0, querySelector:() => ({ innerHTML:'', style:{} }), querySelectorAll:() => [] };
  const $ = s => s.includes('canvas') ? cv : fake;
  const window = { requestIdleCallback: () => 0 };
  ${pad}
  MG.axeSeed = 1;
  const shots = {};
  const snap = name => { shots[name] = cv.toDataURL('image/png'); };
  ${scenes}
  return shots;
})()`;
const chrome = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe'].find(fs.existsSync);
const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'ckpad-'));
const proc = spawn(chrome, ['--headless=new', '--remote-debugging-port=9445', '--user-data-dir=' + prof, 'about:blank'], { stdio: 'ignore' });
let list; for (let i = 0; i < 50; i++) { try { list = await (await fetch('http://127.0.0.1:9445/json')).json(); if (list.find(t => t.type === 'page')) break; } catch {} await new Promise(r => setTimeout(r, 300)); }
const ws = new WebSocket(list.find(t => t.type === 'page').webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
const res = await new Promise(r => { ws.onmessage = e => r(JSON.parse(e.data)); ws.send(JSON.stringify({ id:1, method:'Runtime.evaluate', params:{ expression:js, returnByValue:true } })); });
if (res.result.exceptionDetails) console.log('JS error', JSON.stringify(res.result.exceptionDetails).slice(0, 600));
for (const [k, v] of Object.entries(res.result.result.value || {})) { fs.writeFileSync(path.join(out, 'ref_' + k + '.png'), Buffer.from(v.split(',')[1], 'base64')); console.log('saved ref_' + k); }
ws.close(); proc.kill();
