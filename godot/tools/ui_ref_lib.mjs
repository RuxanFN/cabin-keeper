// Shared harness for the 1.0 UI reference shots: serves cabin-keeper/ over http, launches headless Chrome on a scratch profile
// (so the real save is never touched), and drives the real game over CDP. Used by ui_ref.mjs.
import http from 'http'; import fs from 'fs'; import path from 'path'; import os from 'os'; import { spawn } from 'child_process';
const root = decodeURIComponent(new URL('../../cabin-keeper/', import.meta.url).pathname).replace(/^\/([A-Za-z]:)/, '$1');
const mime = { '.html':'text/html', '.js':'text/javascript', '.json':'application/json', '.svg':'image/svg+xml', '.png':'image/png', '.mp3':'audio/mpeg', '.glb':'model/gltf-binary' };
export async function start() {
  const srv = http.createServer((q, r) => {
    const p = path.join(root, decodeURIComponent(q.url.split('?')[0]).replace(/^\/$/, '/cabin-keeper.html'));
    fs.readFile(p, (e, d) => { if (!e && p.endsWith('cabin-keeper.html')) d = Buffer.from(d.toString().replace('window.__CK = { openDecor,', 'window.__CK = { convoStart, nbNote, openNotebook, closeNotebook, pause, resume, openShop, closeShop, openAdmin, closeAdmin, renderTutCard, get tutView(){ return tutView; }, toggleHud, openDecor,')); if (e) { r.writeHead(404); r.end(); } else { r.writeHead(200, { 'content-type': mime[path.extname(p)] || 'application/octet-stream' }); r.end(d); } });
  });
  await new Promise(r => srv.listen(8099, r));
  const chrome = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe'].find(fs.existsSync);
  const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'ckref-'));
  const proc = spawn(chrome, ['--headless=new', '--remote-debugging-port=9444', '--user-data-dir=' + prof, '--window-size=1280,720', '--mute-audio', '--autoplay-policy=no-user-gesture-required', 'http://127.0.0.1:8099/'], { stdio: 'ignore' });
  let list; for (let i = 0; i < 50; i++) { try { list = await (await fetch('http://127.0.0.1:9444/json')).json(); if (list.find(t => t.type === 'page')) break; } catch {} await new Promise(r => setTimeout(r, 300)); }
  const ws = new WebSocket(list.find(t => t.type === 'page').webSocketDebuggerUrl);
  await new Promise(r => ws.onopen = r);
  let id = 0; const pend = {};
  ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) pend[m.id](m); };
  const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
  const ev = async js => { const r = (await send('Runtime.evaluate', { expression: js, awaitPromise: true, returnByValue: true })); if (r.result.exceptionDetails) console.log('JS error', JSON.stringify(r.result.exceptionDetails).slice(0, 300)); return r.result.result?.value; };
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
  await send('Page.enable');
  const shot = async file => { const r = await send('Page.captureScreenshot', { format: 'png' }); fs.writeFileSync(file, Buffer.from(r.result.data, 'base64')); console.log('saved', file); };
  const close = () => { try { ws.close(); proc.kill(); srv.close(); } catch {} };
  return { send, ev, sleep, shot, close };
}
