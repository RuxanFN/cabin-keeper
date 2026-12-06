// Renders the parity views (tools/parity_views.json) in the 1.0 game over CDP, 1280x720.
// Needs a 1.0 Electron app built WITH window.__CK running with --remote-debugging-port=9333 and a fresh --user-data-dir
// (never your real save). See PARITY.md "How the shots are made". Usage: node tools/parity_ref.mjs <out dir> [view names...]
import fs from 'fs';
const out = process.argv[2], only = process.argv.slice(3);
const views = JSON.parse(fs.readFileSync(new URL('./parity_views.json', import.meta.url)));
const list = await (await fetch('http://127.0.0.1:9333/json')).json();
const ws = new WebSocket(list.find(t => t.type === 'page').webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) pend[m.id](m); };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async js => (await send('Runtime.evaluate', { expression: js, awaitPromise: true, returnByValue: true })).result;
const sleep = ms => new Promise(r => setTimeout(r, ms));
await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
if ((await ev('__CK.mode')).result.value === 'title') {   // title -> keeper -> intro -> skip
  await ev("document.querySelector('#btnStart').click()"); await sleep(1500);
  await ev("document.querySelector('#btnKeeperF').click()"); await sleep(3000);
  await ev("document.dispatchEvent(new KeyboardEvent('keydown',{code:'Escape',key:'Escape'}))"); await sleep(4000);
}
if ((await ev('__CK.mode')).result.value !== 'play') await ev("document.querySelector('#morningScreen').hidden = true; __CK.startNight(); 1");   // a left-over morning ledger: start a fresh night
await ev('__CK.N.time = 0; 1');
fs.mkdirSync(out, { recursive: true });
await ev("__CK.G.tutDone = true; __CK.SKY.cloud = 0.3; window.__camOverride = true; __CK.vmRoot.visible = false; if (__CK.hand) __CK.hand.visible = false; document.head.insertAdjacentHTML('beforeend', '<style>#tutCard,#tutArrow,#lockHint{display:none!important}</style>'); 1");
for (const v of views) {
  if (only.length && !only.includes(v.name)) continue;
  await ev(`__CK.SKY.hold = ${v.hour}; __CK.N.fire = 70; __CK.camera.fov = 68; __CK.camera.updateProjectionMatrix();
    __CK.camera.position.set(${v.eye}); __CK.camera.lookAt(${v.at}); __CK.camera.updateMatrixWorld(); 1`);
  await sleep(1800);
  await ev(`__CK.camera.position.set(${v.eye}); __CK.camera.lookAt(${v.at}); 1`);
  await sleep(300);
  const r = await send('Page.captureScreenshot', { format: 'png' });
  fs.writeFileSync(`${out}/${v.name}.png`, Buffer.from(r.result.data, 'base64'));
  console.log('saved', v.name);
}
await ev('__CK.SKY.hold = null; 1');
ws.close();
