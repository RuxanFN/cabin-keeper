// Bakes the 1.0 live-synthesised sound effects (cabin-keeper.html "Audio" section: env, noiseHit, tone, grain,
// woodTap and the SFX table) to mono 16-bit WAVs in godot/assets/sfx/baked/ plus index.json ({name: variants}).
// Run: node godot/tools/bake_sfx.mjs   (needs Microsoft Edge or Chrome; it runs headless and quits when done).
// The 1.0 code is cut out of the HTML and run unchanged against an OfflineAudioContext, so every sound is the
// real 1.0 one. Gains: master .9 and the -4 dB high shelf are baked in; the bus sliders are applied by Godot.
// shortcut: WAV, not ogg (no encoder on the dev machines); the 1.0 compressor is not baked, the sounds are small.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url));
const html = fs.readFileSync(path.join(here, '..', '..', 'cabin-keeper', 'cabin-keeper.html'), 'utf8');
const out = path.join(here, '..', 'assets', 'sfx', 'baked');
fs.mkdirSync(out, { recursive: true });
const a = html.indexOf('function env(g, t, peak, a, d)'), b = html.indexOf('/* Music: soft electric-piano');
const c = html.indexOf('function owlHoot(k)'), d = html.indexOf('function updateOutside(');
if (a < 0 || b < 0 || c < 0 || d < 0) throw new Error('1.0 audio section not found');
const CODE = html.slice(a, b) + '\n' + html.slice(c, d);

const ONLY = process.argv.slice(2);   // `node bake_sfx.mjs shovel_bite pinch`: bake just these and merge them into index.json
const PAGE = `<!doctype html><pre id="log">baking...</pre><script>
const CODE = ${JSON.stringify(CODE)};
const ONLY = ${JSON.stringify(ONLY)};
const SR = 32000;
// [name, variants, seconds, call(S, i), setup]. S = {SFX, tone, noiseHit, owlHoot, wolfHowl}
const PX = { x: 0, z: 0 };
const state = { snow: 0 };
const LIST = [
  ['knock', 1, 1.2, S => S.SFX.knock()], ['creak', 1, 1.2, S => S.SFX.creak()], ['thud', 3, .8, S => S.SFX.thud()],
  ['wood', 3, .5, S => S.SFX.wood()], ['tick', 2, .3, S => S.SFX.tick()], ['pickup', 2, .4, S => S.SFX.pickup()],
  ['chop', 3, 1.2, S => S.SFX.chop()], ['split', 2, 1.4, S => S.SFX.split()], ['whoosh', 2, 1.4, S => S.SFX.whoosh()],
  ['plop', 3, .6, S => S.SFX.plop()], ['bubble', 5, .5, S => S.SFX.bubble()], ['ladle', 2, .8, S => S.SFX.ladle()],
  ['sip', 1, 1.3, S => S.SFX.sip()], ['gift', 1, 2.6, S => S.SFX.gift()], ['nail', 2, 1.4, S => S.SFX.nail()],
  ['step_in', 4, .7, S => S.SFX.step(false, false)],
  // step_out and step_deep are real recordings now: tools/bake_snow_steps.py
  ['step_boards', 3, .7, S => S.SFX.step(true, false), () => { PX.x = 0; PX.z = 4; state.snow = 0; }],
  ['step_dock', 3, .8, S => S.SFX.step(true, false), () => { PX.x = 20; PX.z = 0; state.snow = 0; }],
  ['serve', 1, 2, S => S.SFX.serve()], ['coins', 2, 3.5, S => S.SFX.coins()], ['jump', 2, .6, S => S.SFX.jump()],
  ['land_in', 2, .5, S => S.SFX.land(false)], ['land_out', 2, .6, S => S.SFX.land(true), () => { PX.x = 8; PX.z = 12; }],
  ['gust_in', 2, 6.5, S => S.SFX.gust(1, true)], ['gust_out', 2, 6.5, S => S.SFX.gust(1, false)],
  ['beam', 3, 3.5, S => S.SFX.beam()], ['owl_near', 2, 3.5, S => S.SFX.owl(true)], ['owl_far', 2, 3.5, S => S.SFX.owl(false)],
  ['creak_small', 3, 1.2, S => S.SFX.creakSmall()], ['crackle', 10, .3, S => S.SFX.crackle(1)],
  ['whistle', 1, 3.5, S => S.SFX.whistle()], ['chime', 1, 2.5, S => S.SFX.chime()], ['purr', 1, 5, S => S.SFX.purr()],
  ['mrrp', 2, 1.5, S => S.SFX.meow('mrrp')], ['meow', 2, 1.8, S => S.SFX.meow('meow')], ['meow_long', 2, 2.4, S => S.SFX.meow('long')],
  ['blip', 3, .4, S => S.SFX.voice(440)], ['ding', 1, 2.5, S => S.SFX.ding()], ['munch', 3, 1, S => S.SFX.munch()],
  ['scribble', 2, .8, S => S.SFX.scribble()], ['squeak', 3, .5, S => S.noiseHit({ dur: .22, type: 'bandpass', freq: 2400 + Math.random() * 900, q: 1.6, vol: .045, buf: 'white', verb: .03 })],
['flip', 2, .8, S => S.SFX.flip()],
  ['page_up', 2, 1, S => S.SFX.page(false)], ['page_down', 2, 1, S => S.SFX.page(true)], ['faint', 1, 6, S => S.SFX.faint()],
  ['owl_hoot', 2, 3.5, S => S.owlHoot(1)], ['wolf', 2, 8.5, S => S.wolfHowl(1)],
  ['strike', 1, 5, S => S.tone({ freq: 392, dur: 2.2, type: 'sine', vol: .045, verb: .55 }) || S.tone({ freq: 784, dur: 1.2, type: 'sine', vol: .045 * .3, verb: .55 })],
  ['lap', 3, 1.3, S => S.noiseHit({ dur: .25 + Math.random() * .2, type: 'lowpass', freq: 500 + Math.random() * 300, vol: .035, buf: 'brown', verb: .12 })],
];
for (const [i, f] of [1568, 1760, 2093, 2349, 2637].entries())
  LIST.push(['windchime' + i, 1, 3.5, S => S.tone({ freq: f, dur: 1.5, vol: .03, verb: .45, a: .002 })]);

// The game-feel notes shared by every minigame: comboNote(n, perfect), jackpotSound, the shovel's toss and the clear-section
// quarters. 2.0 rings them as a soft music box: 1.0 climbed in whole tones on a triangle with a fifth over it, which
// Christian heard as creepy. Each combo climbs the C major pentatonic from C5 (capped two octaves up) as a sine bell with
// a faint octave; a perfect adds a sparkle an octave up; the quarters ring C E G.
const PENT = [0, 2, 4, 7, 9];
for (let n = 0; n <= 14; n++) for (const perfect of [false, true])
  LIST.push([(perfect ? 'combop' : 'combo') + n, 1, 1, S => { const k = Math.min(n, 10), f0 = 523.25 * Math.pow(2, (PENT[k % 5] + 12 * Math.floor(k / 5)) / 12);
    S.tone({ freq: f0, dur: .42, type: 'sine', vol: .085, verb: .12, a: .003 }); S.tone({ freq: f0 * 2, dur: .2, type: 'sine', vol: .022, verb: .1, a: .002 });
    if (perfect) S.tone({ t: .07, freq: f0 * 2, dur: .38, type: 'sine', vol: .04, verb: .2, a: .003 }); }]);
LIST.push(['jackpot', 1, 1.2, S => [784, 988, 1175, 1568, 1976].forEach((fq, i) => S.tone({ t: i * .06, freq: fq, dur: .5, type: 'sine', vol: .07, verb: .3, a: .003 }))]);
for (let q = 1; q <= 3; q++)
  LIST.push(['quarter' + q, 1, 1, S => [523.25, 659.25, 784].slice(0, q).forEach((fq, i) => S.tone({ t: i * .07, freq: fq, dur: .4, type: 'sine', vol: .06, verb: .2, a: .003 }))]);
LIST.push(['thock', 1, .4, S => S.tone({ freq: 150, to: 90, dur: .14, type: 'triangle', vol: .09 })]);
LIST.push(['shovel_toss', 1, .5, S => S.noiseHit({ dur: .22, type: 'bandpass', freq: 1200, q: .8, vol: .08, buf: 'white' })]);
// 1.0 startScoop: the blade biting in (heavier in deep snow) and the steel edge scraping; deep = the snow level under the blade
for (const [nm, deep] of [['shovel_bite', .3], ['shovel_bite_deep', .9]])
  LIST.push([nm, 3, .5, S => { S.noiseHit({ t: .04, dur: .12 + deep * .08, type: 'lowpass', freq: 560 + Math.random() * 260, vol: .1 + deep * .06, buf: 'brown' });
    S.noiseHit({ t: .06, dur: .09, type: 'bandpass', freq: 2400 + Math.random() * 900, q: 1.2, vol: .035, buf: 'white' }); }]);
// 2.0 porch_snow.gd: the steel edge dragging over bare boards once a bite gets down to them (a bright rasp, a hollow board
// knock under it), and a shovelful landing on the bank (a soft, low flump)
LIST.push(['shovel_scrape', 3, .6, S => { S.noiseHit({ t: .02, dur: .26, type: 'bandpass', freq: 3200 + Math.random() * 900, q: 3, vol: .05, buf: 'white' });
  S.noiseHit({ t: .02, dur: .2, type: 'bandpass', freq: 1500 + Math.random() * 300, q: 1.5, vol: .03, buf: 'white' });
  S.tone({ t: .02, freq: 190 + Math.random() * 30, to: 120, dur: .09, type: 'triangle', vol: .05 }); }]);
LIST.push(['snow_thump', 3, .5, S => { S.noiseHit({ dur: .16, type: 'lowpass', freq: 380 + Math.random() * 160, vol: .14, buf: 'brown' });
  S.noiseHit({ t: .01, dur: .1, type: 'bandpass', freq: 1500 + Math.random() * 500, q: .9, vol: .025, buf: 'white' }); }]);
// 2.0 the keeper's car (car_trip.gd): a soft two-note horn, a loose rattle, radio static, the wiper's swish, the starter
// cranking, a wrench on a lug nut and the engine catching
LIST.push(['honk', 1, .9, S => { for (const [f, t] of [[392, 0], [494, .2]]) { S.tone({ t, freq: f, dur: .16, type: 'square', vol: .035, verb: .1 });
  S.tone({ t, freq: f * 1.5, dur: .16, type: 'triangle', vol: .03, verb: .1 }); } }]);
LIST.push(['rattle', 3, .6, S => { for (let k = 0; k < 4; k++) S.noiseHit({ t: k * .045 + Math.random() * .02, dur: .03, type: 'bandpass', freq: 900 + Math.random() * 700, q: 2.5, vol: .05, buf: 'white', verb: .02 }); }]);
LIST.push(['static', 1, .7, S => S.noiseHit({ dur: .5, type: 'bandpass', freq: 2600, q: .5, vol: .06, buf: 'white', verb: 0 })]);
LIST.push(['wiper', 2, .8, S => S.noiseHit({ dur: .45, type: 'bandpass', freq: 1500 + Math.random() * 300, q: 1.4, vol: .025, buf: 'white', verb: .03 })]);
LIST.push(['crank', 1, 1.4, S => { for (let k = 0; k < 6; k++) S.noiseHit({ t: k * .16, dur: .12, type: 'lowpass', freq: 420, q: 1.5, vol: .12, buf: 'brown', verb: .05 }); }]);
LIST.push(['wrench', 2, .5, S => { S.noiseHit({ dur: .06, type: 'bandpass', freq: 3800, q: 3, vol: .06, buf: 'white' }); S.tone({ freq: 2100, dur: .12, type: 'triangle', vol: .02 }); }]);
LIST.push(['catch', 1, 1.6, S => { for (let k = 0; k < 8; k++) S.noiseHit({ t: k * .11, dur: .1, type: 'lowpass', freq: 300 + k * 30, q: 1, vol: .1 + k * .01, buf: 'brown', verb: .05 }); S.tone({ t: .2, freq: 55, to: 70, dur: 1.2, type: 'sawtooth', vol: .03 }); }]);
// 1.0 pinchSeason: the pinch hitting the broth, after the tick
LIST.push(['pinch', 2, .5, S => S.noiseHit({ t: .15, dur: .12, type: 'bandpass', freq: 3200, q: 1, vol: .04, buf: 'white' })]);

function makeCtx(sec) {
  const ctx = new OfflineAudioContext(1, Math.ceil(SR * sec), SR), A = { ctx };
  const shelf = ctx.createBiquadFilter(); shelf.type = 'highshelf'; shelf.frequency.value = 5000; shelf.gain.value = -4; shelf.connect(ctx.destination);
  A.master = ctx.createGain(); A.master.gain.value = .9; A.master.connect(shelf);
  A.music = ctx.createGain(); A.amb = ctx.createGain(); A.sfx = ctx.createGain();
  [A.music, A.amb, A.sfx].forEach(g => g.connect(A.master));
  const len = SR * 3, ir = ctx.createBuffer(2, len, SR);
  for (let ch = 0; ch < 2; ch++) { const dd = ir.getChannelData(ch); for (let i = 0; i < len; i++) dd[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / len, 2.6); }
  A.verb = ctx.createConvolver(); A.verb.buffer = ir;
  A.verbOut = ctx.createGain(); A.verbOut.gain.value = .5; A.verb.connect(A.verbOut).connect(A.master);
  A.vsend = {}; for (const k of ['music', 'amb', 'sfx']) { A.vsend[k] = ctx.createGain(); A.vsend[k].connect(A.verb); }
  const mk = fn => { const bf = ctx.createBuffer(1, SR * 4, SR); fn(bf.getChannelData(0)); return bf; };
  A.white = mk(dd => { for (let i = 0; i < dd.length; i++) dd[i] = Math.random() * 2 - 1; });
  A.brown = mk(dd => { let l = 0; for (let i = 0; i < dd.length; i++) { l = (l + .02 * (Math.random() * 2 - 1)) / 1.02; dd[i] = l * 3.5; } });
  return A;
}
function wav(samples) {
  let n = samples.length; while (n > 1 && Math.abs(samples[n - 1]) < .0004) n--;   // trim the silent tail
  n = Math.min(samples.length, n + 400);
  const buf = new ArrayBuffer(44 + n * 2), v = new DataView(buf), w = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
  w(0, 'RIFF'); v.setUint32(4, 36 + n * 2, true); w(8, 'WAVEfmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true);
  v.setUint32(24, SR, true); v.setUint32(28, SR * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true); w(36, 'data'); v.setUint32(40, n * 2, true);
  for (let i = 0; i < n; i++) v.setInt16(44 + i * 2, Math.max(-1, Math.min(1, samples[i])) * 32767, true);
  return new Blob([buf]);
}
const send = (name, blob) => fetch('/save?name=' + name, { method: 'POST', body: blob });
const index = {};
(async () => {
  for (const [name, n, sec, call, setup] of LIST) {
    if (ONLY.length && !ONLY.includes(name)) continue;
    index[name] = n;
    for (let i = 0; i < n; i++) {
      const A = makeCtx(sec); PX.x = 0; PX.z = 0; state.snow = 0; if (setup) setup();
      const POND = { dockX: 20, dock0: 3, dock1: -3 };
      const S = new Function('A', 'player', 'keys', 'N', 'POND', 'snowLvlAt', CODE + '; return { SFX, tone, noiseHit, owlHoot, wolfHowl };')(
        A, { pos: PX }, {}, null, POND, () => state.snow);
      call(S);
      const r = await A.ctx.startRendering();
      await send(name + '_' + i + '.wav', wav(r.getChannelData(0)));
    }
  }
  // the wind bed: 1.0 loops brown noise through a 500 Hz band and a 700 Hz low pass; 10 s with the end crossfaded into the start
  if (!ONLY.length) { const ctx = new OfflineAudioContext(1, SR * 10, SR), A = makeCtx(1), bf = ctx.createBuffer(1, SR * 10, SR), dd = bf.getChannelData(0);
    let l = 0; for (let i = 0; i < dd.length; i++) { l = (l + .02 * (Math.random() * 2 - 1)) / 1.02; dd[i] = l * 3.5; }
    const s = ctx.createBufferSource(); s.buffer = bf; const bp = ctx.createBiquadFilter(); bp.type = 'bandpass'; bp.Q.value = .7; bp.frequency.value = 500;
    const lp = ctx.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 700; s.connect(bp).connect(lp).connect(ctx.destination); s.start();
    const r = (await ctx.startRendering()).getChannelData(0), fade = SR * 2, L = r.length - fade, o = new Float32Array(L);
    for (let i = 0; i < L; i++) o[i] = r[i];
    for (let i = 0; i < fade; i++) { const k = i / fade; o[i] = r[i] * k + r[L + i] * (1 - k); }
    await send('wind_loop.wav', wav(o)); index.wind_loop = 1; }
  // the cloth rubbing the glass while you wipe (2.0; 1.0 only had its squeak): white noise through 1.0's squeak band (bandpass
  // ~2.6 kHz) plus a soft low hush, swelling with each back-and-forth stroke; 1.2 s, four strokes, loops seamlessly
  if (!ONLY.length || ONLY.includes('wipe_loop')) { const L = 1.2, ctx = new OfflineAudioContext(1, Math.ceil(SR * L * 2), SR), dd = ctx.createBuffer(1, ctx.length, SR);
    const w = dd.getChannelData(0); for (let i = 0; i < w.length; i++) w[i] = Math.random() * 2 - 1;
    const env = new Float32Array(SR * L * 2 / 64 | 0);
    for (let i = 0; i < env.length; i++) { const p = (i / env.length) * 8; env[i] = .25 + .75 * Math.pow(Math.sin(Math.PI * (p % 1)), 2); }   // eight strokes over 2L: periodic in L
    const mkb = (type, f, q, vol) => { const s = ctx.createBufferSource(); s.buffer = dd; const bp = ctx.createBiquadFilter(); bp.type = type; bp.frequency.value = f; bp.Q.value = q;
      const g = ctx.createGain(); g.gain.setValueCurveAtTime(env.map(e => e * vol), 0, L * 2); s.connect(bp).connect(g).connect(ctx.destination); s.start(0, Math.random()); };
    mkb('bandpass', 2600, 1.2, .07); mkb('lowpass', 700, .7, .05);
    const r = (await ctx.startRendering()).getChannelData(0), n = Math.round(SR * L), fade = SR * .15 | 0, o = new Float32Array(n);
    for (let i = 0; i < n; i++) o[i] = r[n + i];
    for (let i = 0; i < fade; i++) { const k = i / fade; o[n - fade + i] = r[2 * n - fade + i] * (1 - k) + r[n - fade + i] * k; }   // the end fades into what came just before the start
    await send('wipe_loop.wav', wav(o)); index.wipe_loop = 1; }
  await send('index.json', new Blob([JSON.stringify(index, null, 1)]));
  document.title = 'DONE'; document.getElementById('log').textContent = 'DONE';
})().catch(e => { document.getElementById('log').textContent = 'ERR ' + e + e.stack; document.title = 'ERR'; fetch('/err?m=' + encodeURIComponent(String(e) + e.stack)); });
</script>`;

let done = false;
const server = http.createServer((req, res) => {
  const u = new URL(req.url, 'http://x');
  if (req.method === 'POST' && u.pathname === '/save') {
    const name = path.basename(u.searchParams.get('name'));
    const chunks = []; req.on('data', x => chunks.push(x)).on('end', () => {
      let body = Buffer.concat(chunks);
      if (name === 'index.json' && ONLY.length && fs.existsSync(path.join(out, name)))   // a partial bake keeps every other sound
        body = Buffer.from(JSON.stringify(Object.assign(JSON.parse(fs.readFileSync(path.join(out, name), 'utf8')), JSON.parse(body)), null, 1));
      fs.writeFileSync(path.join(out, name), body); res.end('ok');
      if (name === 'index.json') { done = true; console.log('baked into ' + out); setTimeout(() => { browser.kill(); server.close(); process.exit(0); }, 300); }
    });
  } else if (u.pathname === '/err') { console.error('page error: ' + u.searchParams.get('m')); res.end('ok'); process.exit(1); }
  else { res.setHeader('content-type', 'text/html'); res.end(PAGE); }
});
let browser;
server.listen(0, () => {
  const url = 'http://127.0.0.1:' + server.address().port + '/';
  const exe = ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].find(p => fs.existsSync(p));
  if (!exe) { console.log('No Chrome or Edge found. Open ' + url + ' in any browser instead.'); return; }
  const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'bakesfx-'));
  browser = spawn(exe, ['--headless=new', '--disable-gpu', '--user-data-dir=' + prof, '--autoplay-policy=no-user-gesture-required', url], { stdio: 'ignore' });
  setTimeout(() => { if (!done) { console.error('timed out'); browser.kill(); process.exit(1); } }, 240000);
});
