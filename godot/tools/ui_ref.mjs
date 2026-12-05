// 1.0 UI reference shots for the UI parity pass: runs the real game in headless Chrome (ui_ref_lib.mjs), no save is touched
// (scratch profile), and writes one PNG per screen into <out dir>, named like the Godot side (tools/ui_shots.gd).
// Usage: node tools/ui_ref.mjs <out dir> [shot names...]
import fs from 'fs';
import { start } from './ui_ref_lib.mjs';
const out = process.argv[2], only = process.argv.slice(3);
fs.mkdirSync(out, { recursive: true });
const c = await start(); const { ev, sleep } = c;
const want = n => !only.length || only.includes(n);
const snap = async n => { if (want(n)) await c.shot(`${out}/${n}.png`); };
const key = k => ev(`document.dispatchEvent(new KeyboardEvent('keydown',{code:'${k}',key:'${k}',bubbles:true})); document.dispatchEvent(new KeyboardEvent('keyup',{code:'${k}',key:'${k}',bubbles:true})); 1`);
await sleep(9000);
// DOM metrics: rect + the text styles of every element matching a selector, into <out>/<shot>.json (the numbers the Godot side is built from)
const metrics = async (n, sels) => { const r = await ev(`JSON.stringify(${JSON.stringify(sels)}.flatMap(sel => [...document.querySelectorAll(sel)].filter(e => e.offsetParent || getComputedStyle(e).position === 'fixed').slice(0, 14).map(e => { const b = e.getBoundingClientRect(), s = getComputedStyle(e); return { sel, id: e.id, text: (e.childElementCount ? '' : e.textContent).slice(0, 40), x: +b.x.toFixed(1), y: +b.y.toFixed(1), w: +b.width.toFixed(1), h: +b.height.toFixed(1), font: s.fontFamily.split(',')[0], size: s.fontSize, weight: s.fontWeight, ls: s.letterSpacing, lh: s.lineHeight, color: s.color, shadow: s.textShadow, bg: s.backgroundColor, bgi: s.backgroundImage.slice(0, 90), pad: s.padding, br: s.borderRadius, bd: s.border, bsh: s.boxShadow.slice(0, 120), op: s.opacity }; })))`); if (r) fs.writeFileSync(`${out}/${n}.json`, JSON.stringify(JSON.parse(r), null, 1)); };
await ev("localStorage.clear(); 1");
await ev("document.head.insertAdjacentHTML('beforeend','<style>*{animation-duration:0s!important;transition-duration:0s!important}</style>'); 1");
await ev("(()=>{ const s=JSON.parse(localStorage.getItem('cabin-keeper-settings')||'{}'); s.music=0; s.amb=0; s.sfx=0; localStorage.setItem('cabin-keeper-settings', JSON.stringify(s)); })(); 1");
await sleep(1500);
await snap('title');
await metrics('title', ['.title .tname img', '.title .tbtn', '.title .tbtn.primary', '.title .tbtn.primary small']);
await sleep(3000);   // the title is busy while it enters: a click then is ignored
await ev("document.querySelector('#btnSettings').click(); 1"); await sleep(2000);
await ev(`document.querySelector('.ttab[data-tab=audio]').click(); 1`); await sleep(700);
await snap('title_settings_audio');
for (const t of ['graphics', 'controls']) { await ev(`document.querySelector('.ttab[data-tab=${t}]').click(); 1`); await sleep(500); await snap('title_settings_' + t); }
await ev("document.querySelector('#btnSetBack').click(); 1"); await sleep(1500);
await ev("document.querySelector('#btnStart').click(); 1"); await sleep(1500);
await snap('title_keeper');
await metrics('title_keeper', ['#tKeeper h2', '#tKeeper p', '#tKeeper .tbtn']);
await ev("document.querySelector('#btnKeeperF').click(); 1"); await sleep(3000);
key('Escape'); await sleep(4000);
console.log('mode', await ev('__CK.mode'));
await sleep(2500);
await snap('tutorial');
await metrics('tutorial', ['#tutCard', '#tutCard .tc-head', '#tutCard .tc-head span', '#tutCard .tc-dots i', '#tutCard .tc-goal', '#tutCard .tc-hint', '#tutCard .tc-skip', '#tutCard kbd', '#tutArrow']);
const HEARTH = "__CK.camera.fov = 68; __CK.camera.updateProjectionMatrix(); __CK.camera.position.set(.4, 1.6, .6); __CK.camera.lookAt(.4, 1, -2.5); __CK.camera.updateMatrixWorld(); 1";
await ev("__CK.G.tutDone = true; __CK.N.time = 30; __CK.SKY.hold = 22; __CK.SKY.cloud = .3; window.__camOverride = true; __CK.vmRoot.visible = false; if (__CK.hand) __CK.hand.visible = false; document.head.insertAdjacentHTML('beforeend', '<style>#tutCard,#tutArrow,#lockHint{display:none!important}</style>'); 1");
await ev(HEARTH);
await sleep(1500); await ev(HEARTH);
await ev("__CK.G.coins = 120; 1");
await sleep(500);
await snap('hud_normal');
await metrics('hud_normal', ['.hud .clock', '.hud .clock .t', '.hud .clock .t em', '.hud .clock .s', '#coinsT', '.hud .chores', '.hud .chores li', '.hud .meters', '.hud .meter', '.hud .meter .lbl', '.hud .meter .val', '.hud .meter .tile', '.hud .meter .bar', '.hud .meter .fillbar', '#cross', '.hud .item', '.hud .item .n', '#uiHint', '#uiHint kbd', '#uiHint span', '#prompt', '#tip', '.hotbar', '.hud *[class*=hot]']);
await ev("__CK.N.fire = 12; __CK.N.cabin = 20; __CK.N.body = 15; 1"); await sleep(1200);
await snap('hud_low');
await metrics('hud_low', ['.hud .chores', '.hud .chores li']);
await ev("__CK.N.fire = 70; __CK.N.cabin = 70; __CK.N.body = 80; 1");
await ev("document.dispatchEvent(new Event('pointerlockchange')); 1"); await sleep(900); console.log('pause mode', await ev('__CK.mode'));
await snap('pause');
await metrics('pause', ['#pauseScreen', '#pauseScreen .gcol', '#pauseKick', '#pauseScreen .gtitle', '#pauseScreen .tbtn', '#pauseScreen .tbtn.primary']);
await ev("document.querySelector('#btnPSettings').click(); 1"); await sleep(900);
await ev(`document.querySelector('.ttab[data-tab=audio]').click(); 1`); await sleep(700);
await snap('pause_settings_audio');
await metrics('pause_settings', ['#tSettings', '#tSettings .tsetk', '#tSettings .ttab', '#tSettings .trow', '#tSettings .trow span', '#tSettings .trow output', '#tSettings .tkeylist kbd', '#tSettings .tkeylist span', '#btnSetBack']);
for (const t of ['graphics', 'controls']) { await ev(`document.querySelector('.ttab[data-tab=${t}]').click(); 1`); await sleep(400); await snap('pause_settings_' + t); }
await metrics('pause_settings_controls', ['#tSettings .tkeylist kbd', '#tSettings .tkeylist span', '#btnReplayTut', '#btnReplayTut small']);
await ev("document.querySelector('#btnSetBack').click(); 1"); await sleep(600);
await ev("document.querySelector('#btnGuide').click(); 1"); await sleep(900);
await snap('guide');
await metrics('guide', ['#pauseScreen .gcard', '#pauseScreen .gcard h3', '#pauseScreen .gcard .role', '#pauseScreen .gcard p', '#journalView *']);
key('Escape'); await sleep(600);
await ev("document.querySelector('#btnGuide').click(); 1").catch(()=>0);
await ev("document.querySelector('#pauseScreen .tback')?.click(); 1"); await sleep(500);
await ev("__CK.resume(); 1"); await sleep(500);
const run = async (n, js, wait = 700) => { try { await ev(js); await sleep(wait); } catch (e) { console.log('fail', n, e.message); } };
// the E prompt and crosshair: the real view at the hearth
await run('prompt', "window.__camOverride = false; __CK.look(.4, 1.2, 0, -.15); 1", 900);
await ev("document.querySelector('#prompt').hidden = false; document.querySelector('#prompt').innerHTML = '<b>E</b> Add firewood'; 1");
await snap('prompt');
await metrics('prompt', ['#prompt', '#prompt *', '#cross']);
await run('override', "window.__camOverride = true; 1"); await ev(HEARTH);
// toast: the notebook note
await run('toast', "__CK.nbNote('Fire is low: add firewood'); 1", 800); await ev(HEARTH);
await snap('toast');
await metrics('toast', ['.toast', '#toast', '#nbNote', '.nbnote']);
// dialog line
await run('say', "__CK.say({ name:'Old Halvard', role:'Retired fisherman', data:{} }, ['Cold enough for you? I came up the long way round, the road is bad tonight.'], () => {}); 1", 1500);
await snap('dialog');
await metrics('dialog', ['#dialog', '#dlgWho', '#dlgWho span', '#dlgLine', '#dialog .more span', '#dialog .paper']);
await run('closeSay', "__CK.skipDialog(); 1", 600);
// conversation
await run('convo', "__CK.convoStart({ data:{ name:'Sven', role:'Lumberjack', col:'#C9693A' }, p:{ userData:{} }, state:'sit' }, ['(warm) Evening. The road is bad tonight.', { you:'Come in and warm up.' }, { ask:[['Stay as long as you like.', []], ['Mind the cat.', []]] }], () => {}); 1", 2500);
await snap('convo');
await metrics('convo', ['#convo', '#cvWho', '#cvWho span', '#cvLine', '#cvOpts', '.cvopt', '.cvopt b', '.cvfoot', '#cvMore', '#cvHint']);
await run('cvadv', "__CK.convoAdvance(); 1", 2200);
await snap('convo_ask');
await metrics('convo_ask', ['#cvLine', '.cvopt', '.cvopt.sel', '.cvfoot']);
await run('cvend', "for (let i=0;i<12;i++) __CK.convoAdvance(); 1", 600);
await ev(HEARTH);
// morning ledger
await run('morning', "__CK.showMorning(); 1", 1200);
await snap('morning');
await metrics('morning', ['#morningPanel .gkick', '#morningPanel .gtitle', '#morningPanel p', '#morningPanel .tbtn', '#morningPanel h4', '#morningPanel li', '#morningPanel *']);
await run('morn-close', "document.querySelector('#morningScreen').hidden = true; __CK.startNight(); window.__camOverride = true; 1", 2500); await ev(HEARTH);
// shop
await run('shop', "__CK.openShop(); 1", 1200);
await snap('shop');
await metrics('shop', ['#shopScreen *', '.gm .favour', '.gm .buy', '.gcard']);
await run('shopc', "__CK.closeShop(); 1", 500);
// admin
await run('admin', "__CK.openAdmin(); 1", 1000);
await snap('admin');
await metrics('admin', ['#adminCol .gkick', '#adminCol .gtitle', '#adminCol p', '.admin .tbtn', '.admin-row label', '.admin-row select', '.admin-row input']);
await run('adminc', "__CK.closeAdmin(); 1", 500);
// decorate
await run('decor', "__CK.openDecor(); 1", 1500);
await snap('decor');
await metrics('decor', ['#decorPanel *']);
await run('decorc', "__CK.closeDecor(); 1", 500);
await run('shopc2', "__CK.closeShop(); 1", 500);   // the decorate panel's back button reopens the shop
// notebook
await run('nb', "__CK.openNotebook(); 1", 2500);
await snap('notebook');
console.log('mode', await ev('__CK.mode'));
c.close(); process.exit(0);
