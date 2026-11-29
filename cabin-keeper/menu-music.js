/* Cabin Keeper: the title-screen music.
   A small lofi loop composed in code, so it ships without a file and sits in the same key as the game's records.
   76 bpm with swung sixteenths: Dm9 - G13 - Cmaj9 - Am9 on a soft electric piano, a round bass, a muffled kick,
   a brushed rim on 2 and 4, quiet hats, a little tape wobble, and a music-box tune that comes and goes. No hiss or crackle:
   on the title the music is the only sound.
   new MenuMusic(ctx, out) builds it; start() fades it in, stop() fades it out, tick() keeps it scheduled (call every frame). */

const NOTE = n => 440 * Math.pow(2, (n - 69) / 12);
const BPM = 76, SIX = 60 / BPM / 4, SWING = .2, LOOK = .3;
const CHORDS = [
  { bass:38, keys:[53, 57, 60, 64] },   // Dm9: F A C E over D
  { bass:43, keys:[53, 57, 59, 64] },   // G13: F A B E over G
  { bass:36, keys:[52, 55, 59, 62] },   // Cmaj9: E G B D over C
  { bass:45, keys:[55, 59, 60, 64] },   // Am9: G B C E over A
];
// the tune: [bar, sixteenth, note, length in sixteenths]. A question and an answer over eight bars, then eight bars of just the band.
const TUNE = [
  [0, 4, 72, 2], [0, 6, 74, 2], [0, 10, 76, 6],
  [1, 8, 74, 3], [1, 12, 71, 4],
  [2, 2, 72, 2], [2, 6, 67, 4], [2, 12, 69, 2], [2, 14, 72, 2],
  [3, 4, 69, 4], [3, 10, 67, 2], [3, 12, 64, 6],
  [4, 4, 77, 2], [4, 6, 76, 2], [4, 8, 74, 2], [4, 12, 72, 4],
  [5, 2, 74, 3], [5, 10, 71, 6],
  [6, 0, 72, 2], [6, 6, 76, 2], [6, 8, 79, 4], [6, 14, 76, 2],
  [7, 2, 74, 4], [7, 8, 72, 8],
];

export class MenuMusic {
  constructor(ctx, out){
    this.ctx = ctx; this.on = false; this.step = 0; this.next = 0;
    const c = ctx;
    // the master of the loop: fade, a little low-end warmth, and the treble rolled off like an old cassette
    this.bus = c.createGain(); this.bus.gain.value = 0;
    const warm = c.createBiquadFilter(); warm.type = 'lowshelf'; warm.frequency.value = 200; warm.gain.value = 1;
    const tape = c.createBiquadFilter(); tape.type = 'lowpass'; tape.frequency.value = 4300; tape.Q.value = .4;
    const trim = c.createGain(); trim.gain.value = 1.05;   // sits at the same loudness as the game's records
    this.bus.connect(warm).connect(tape).connect(trim).connect(out);
    // noise for the drums
    const n = c.sampleRate * 2; this.noise = c.createBuffer(1, n, c.sampleRate);
    { const d = this.noise.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1; }
    // a small warm room
    const len = (c.sampleRate * 2.2) | 0, ir = c.createBuffer(2, len, c.sampleRate);
    for (let ch = 0; ch < 2; ch++){ const d = ir.getChannelData(ch); for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / len, 3); }
    const room = c.createConvolver(); room.buffer = ir;
    const roomLP = c.createBiquadFilter(); roomLP.type = 'lowpass'; roomLP.frequency.value = 2200;
    this.roomIn = c.createGain(); this.roomIn.gain.value = .32; this.roomIn.connect(room).connect(roomLP).connect(this.bus);
    // keys and tune go through a slowly wobbling delay line: the gentle pitch drift of a worn tape
    const wob = c.createDelay(.05); wob.delayTime.value = .014;
    const lfo = c.createOscillator(), depth = c.createGain(); lfo.frequency.value = .5; depth.gain.value = .0011;
    lfo.connect(depth).connect(wob.delayTime); lfo.start();
    this.keysIn = c.createGain(); this.keysIn.connect(wob); wob.connect(this.bus); wob.connect(this.roomIn);
  }
  start(){
    if (this.on) return;
    const t = this.ctx.currentTime;
    this.on = true; this.step = 0; this.next = t + .12;
    this.bus.gain.cancelScheduledValues(t); this.bus.gain.setTargetAtTime(1, t, .7);
  }
  stop(){
    if (!this.on) return;
    const t = this.ctx.currentTime;
    this.on = false; this.bus.gain.cancelScheduledValues(t); this.bus.gain.setTargetAtTime(0, t, .3);
  }
  tick(until = this.ctx.currentTime + LOOK){
    if (!this.on) return;
    while (this.next < until){ this.play(this.step, this.next); this.next += SIX; this.step++; }
  }
  play(step, t0){
    const s = step % 16, bar = Math.floor(step / 16), b16 = bar % 16, ch = CHORDS[bar % 4];
    const t = t0 + (s % 2 ? SWING * SIX : 0);
    const drums = bar >= 2, drop = b16 === 15 && s >= 8;   // the beat comes in on bar 3, and breathes out at the end of every round
    // electric piano: the chord rolled on the one, a lighter echo of its top on the "and" of three
    if (s === 0) ch.keys.forEach((k, i) => this.keys(k, t + i * .016, .08, SIX * 17));
    if (s === 10) this.keys(ch.keys[2], t, .046, SIX * 6), this.keys(ch.keys[3], t + .012, .042, SIX * 6);
    if (s === 14 && bar % 2) this.keys(ch.keys[1] + 12, t, .02, SIX * 3);
    // bass
    if (s === 0) this.bass(ch.bass, t, SIX * 7, .2);
    if (s === 10) this.bass(ch.bass + 7, t, SIX * 3, .13);
    if (s === 14) this.bass(ch.bass + 12, t, SIX * 2, .08);
    // drums
    if (drums && !drop){
      if (s === 0 || s === 10) this.kick(t, s ? .32 : .42);
      if (s === 7 && bar % 2) this.kick(t, .17);
      if (s === 4 || s === 12) this.rim(t, .3);
      if (s === 15 && Math.random() < .35) this.rim(t, .07);
    }
    if (drums){
      if (s % 2 === 0) this.hat(t, s % 4 === 0 ? .07 : .045);
      else if ((s === 7 || s === 15) && Math.random() < .5) this.hat(t, .018);
    }
    // the tune, on the first half of every round
    if (b16 < 8) for (const [b, st, m, l] of TUNE) if (b === b16 && st === s) this.pluck(m, t, l * SIX);
  }
  env(g, t, peak, attack, dur){ g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(peak, t + attack); g.gain.exponentialRampToValueAtTime(.0001, t + dur); }
  keys(m, t, vel, dur){
    const c = this.ctx, f = NOTE(m), det = (Math.random() - .5) * 8, g = c.createGain(), lp = c.createBiquadFilter();
    lp.type = 'lowpass'; lp.frequency.value = 1800 + vel * 6000;
    const o1 = c.createOscillator(), o2 = c.createOscillator(), o3 = c.createOscillator(), g2 = c.createGain(), g3 = c.createGain();
    o1.type = 'sine'; o1.frequency.value = f; o1.detune.value = det;
    o2.type = 'triangle'; o2.frequency.value = f * 2; o2.detune.value = det + 3; g2.gain.value = .1;
    o3.type = 'sine'; o3.frequency.value = f * 7.02; g3.gain.setValueAtTime(.18, t); g3.gain.exponentialRampToValueAtTime(.0001, t + .12);   // the tine's little bell at the start
    o1.connect(lp); o2.connect(g2).connect(lp); o3.connect(g3).connect(lp); lp.connect(g).connect(this.keysIn);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vel, t + .01); g.gain.exponentialRampToValueAtTime(vel * .4, t + .6); g.gain.exponentialRampToValueAtTime(.0001, t + dur);
    for (const o of [o1, o2, o3]){ o.start(t); o.stop(t + dur + .05); }
  }
  bass(m, t, dur, vel){
    const c = this.ctx, f = NOTE(m), g = c.createGain(), lp = c.createBiquadFilter();
    lp.type = 'lowpass'; lp.frequency.value = 420;
    const o1 = c.createOscillator(), o2 = c.createOscillator(), g2 = c.createGain();
    o1.type = 'sine'; o1.frequency.value = f; o2.type = 'triangle'; o2.frequency.value = f; g2.gain.value = .35;
    o1.connect(lp); o2.connect(g2).connect(lp); lp.connect(g).connect(this.bus);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vel, t + .015); g.gain.setTargetAtTime(vel * .6, t + .05, .2); g.gain.setTargetAtTime(0, t + dur, .06);
    for (const o of [o1, o2]){ o.start(t); o.stop(t + dur + .4); }
  }
  kick(t, vel){
    const c = this.ctx, o = c.createOscillator(), g = c.createGain();
    o.type = 'sine'; o.frequency.setValueAtTime(115, t); o.frequency.exponentialRampToValueAtTime(44, t + .13);
    o.connect(g).connect(this.bus); this.env(g, t, vel, .004, .34); o.start(t); o.stop(t + .36);
    this.noiseHit(t, 'lowpass', 900, 1, vel * .12, .015, this.bus);
  }
  rim(t, vel){
    this.noiseHit(t, 'bandpass', 1900, 1.1, vel * .5, .11, this.bus, true);   // the brush
    const c = this.ctx, o = c.createOscillator(), g = c.createGain();
    o.type = 'triangle'; o.frequency.setValueAtTime(330, t); o.frequency.exponentialRampToValueAtTime(220, t + .04);
    o.connect(g).connect(this.bus); g.connect(this.roomIn); this.env(g, t, vel * .22, .002, .07); o.start(t); o.stop(t + .08);
  }
  hat(t, vel){ this.noiseHit(t, 'highpass', 7200, .7, vel, .035, this.bus); }
  pluck(m, t, len){
    const c = this.ctx, f = NOTE(m), g = c.createGain(), o = c.createOscillator(), o2 = c.createOscillator(), g2 = c.createGain();
    o.type = 'sine'; o.frequency.value = f; o2.type = 'sine'; o2.frequency.value = f * 4.02; g2.gain.value = .09;
    o.connect(g); o2.connect(g2).connect(g); g.connect(this.keysIn);
    const dur = Math.max(1.1, len * 1.6);
    this.env(g, t, .065, .006, dur); o.start(t); o2.start(t); o.stop(t + dur + .05); o2.stop(t + dur + .05);
  }
  noiseHit(t, type, freq, q, vel, dur, out, room){
    const c = this.ctx, s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain();
    s.buffer = this.noise; f.type = type; f.frequency.value = freq; f.Q.value = q;
    s.connect(f).connect(g).connect(out); if (room) g.connect(this.roomIn);
    this.env(g, t, vel, .002, dur); s.start(t, Math.random() * 1.5); s.stop(t + dur + .02);
  }
}
