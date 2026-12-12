# Synthesises the keeper's wagon engine offline (numpy only), as an alternative to recorded beds. Physical-ish model:
#   firing pulses timed from the crank angle (each cylinder a little different, each cycle a little different, more at idle),
#   each an exhaust blowdown (a fast rise and decay over ~120 degrees of crank) with turbulent noise riding on it;
#   the pulses run through the exhaust (a pipe simulated as a waveguide with lossy reflections, then a muffler chamber),
#   then through the car body (its panels' low modes) as heard from the driver's seat. The resonances stay put while the
#   firing rate changes, so revving sounds like a real engine and not a tape sped up.
# Throttle (load) makes the pulses sharper and louder; lifting off leaves soft, dull pulses.
#   python godot/tools/bake_engine.py loops            -> godot/assets/sfx/car/eng_<rpm>_<on|off>.wav and wind.wav (the game's)
#   python godot/tools/bake_engine.py demo <out_dir> [voice ...]   -> engine_demo_<voice>.wav, one test drive per voice
import os, sys, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(7)

VOICES = {
    # a tired old four-cylinder wagon: rough idle, a hollow muffler note, the body booming a little
    'wagon': dict(cyl=4, pipe=2.4, refl=-0.62, muffler=(96, 0.07), body=[(48, .09, 1.0), (74, .07, .7), (118, .05, .45), (170, .04, .3)],
                  jitter=.09, rough=[1.0, .82, .94, .76], bright=2200, noise=.35, split=0.0),
    # a smooth six: overlapping pulses, a deeper hum, little roughness
    'six': dict(cyl=6, pipe=3.0, refl=-0.55, muffler=(82, 0.08), body=[(44, .1, .9), (66, .08, .6), (104, .05, .35)],
                jitter=.04, rough=[1.0, .95, .98, .93, .97, .94], bright=1800, noise=.22, split=0.0),
    # the six, softened (Kevin, 2026-12-12: the six was right but WAY too harsh): rounder pulses, less rasp, top rolled off
    'six_soft': dict(cyl=6, pipe=3.0, refl=-0.55, muffler=(82, 0.08), body=[(44, .1, .9), (66, .08, .6), (104, .05, .35)],
                     jitter=.04, rough=[1.0, .95, .98, .93, .97, .94], bright=1100, noise=.12, split=0.0, front=2.5, top=2400),
    'six_softer': dict(cyl=6, pipe=3.0, refl=-0.55, muffler=(82, 0.08), body=[(44, .1, 1.1), (66, .08, .8), (104, .05, .4)],
                       jitter=.04, rough=[1.0, .95, .98, .93, .97, .94], bright=750, noise=.07, split=0.0, front=1.6, top=1600, top2=2400),
    'six_mellow': dict(cyl=6, pipe=3.0, refl=-0.55, muffler=(82, 0.08), body=[(44, .1, 1.3), (66, .08, 1.0), (104, .05, .5)],
                       jitter=.04, rough=[1.0, .95, .98, .93, .97, .94], bright=500, noise=.04, split=0.0, front=1.0, top=1100, top2=1600,
                       tau_max=0.003),
    # a flat-four with unequal exhaust runs: the cozy uneven burble
    'boxer': dict(cyl=4, pipe=1.9, refl=-0.66, muffler=(110, 0.06), body=[(52, .08, .9), (88, .06, .6), (140, .04, .35)],
                  jitter=.07, rough=[1.0, .9, .97, .86], bright=2000, noise=.3, split=0.0035),
}


def damped(f, decay, n):
    t = np.arange(n) / SR
    return np.exp(-t / decay) * np.sin(2 * np.pi * f * t)


def onepole(x, hz):
    # one-pole low-pass, done in the frequency domain (|H| of the one-pole) so it stays fast in numpy
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / np.sqrt(1 + (f / hz) ** 2), len(x))


def exhaust_ir(v, pipe):
    # waveguide: the pulse runs down the pipe and back, each trip reflected (inverted at the open end) and dulled
    n = int(SR * 0.35)
    ir = np.zeros(n)
    d = int(round(2 * pipe / 343.0 * SR))
    x = np.zeros(n); x[0] = 1.0
    a = 0.45
    k = 0
    amp = 1.0
    while k * d < n and k < 40:
        seg = np.zeros(n); seg[k * d] = amp
        ir += seg
        amp *= v['refl']
        k += 1
    # each reflection loses its top: smear the train with a short decaying kernel
    ker = (1 - a) * a ** np.arange(64)
    ir = np.convolve(ir, ker)[:n]
    f, q = v['muffler']
    ir += 3.0 / (SR * q) * damped(f, q, n)   # the muffler chamber's hollow note: about 1.5x at its pitch (any more drowns the engine in a hum)
    return ir


def body_ir(v):
    n = int(SR * 0.5)
    ir = np.zeros(n); ir[0] = 0.5                       # the direct sound through the firewall
    for f, decay, g in v['body']:
        ir += g * 3.0 / (SR * decay) * damped(f, decay, n)   # each panel mode lifts its note by about 1.5x g
    return ir


def drive(plan):
    """rpm, throttle and speed per sample from [(secs, rpm0, rpm1, thr), ...]"""
    rpm, thr = [], []
    for s, r0, r1, t in plan:
        n = int(s * SR)
        rpm.append(np.linspace(r0, r1, n)); thr.append(np.full(n, t))
    rpm = np.concatenate(rpm); thr = np.concatenate(thr)
    # smooth the steps (a ~80 ms glide), as the game's controls are
    k = int(SR * 0.08)
    ker = np.ones(k) / k
    rpm = np.convolve(np.pad(rpm, (k, k), 'edge'), ker, 'same')[k:-k]
    thr = np.convolve(np.pad(thr, (k, k), 'edge'), ker, 'same')[k:-k]
    return rpm, thr


def excite(v, rpm, thr):
    n = len(rpm)
    crank = np.cumsum(rpm / 60.0 / SR) * 360.0          # crank angle, degrees
    per = 720.0 / v['cyl']                             # degrees between firings
    events = np.flatnonzero(np.diff(np.floor(crank / per)) > 0) + 1
    a = np.zeros(n); b = np.zeros(n)                   # two exhaust runs (only the boxer splits them)
    for j, i in enumerate(events):
        c = j % v['cyl']
        r = rpm[i]; t = thr[i]
        idle = np.clip((1500 - r) / 700, 0, 1)
        jit = v['jitter'] * (0.4 + 0.6 * idle)
        tau = (25.0 / 360.0) * 60.0 / r * (0.8 if t > 0.5 else 1.2)   # ~30 degrees of crank: sharper on load
        tau = min(tau, v.get('tau_max', 0.0022))                         # the gas leaves the valve no slower at idle: keeps the idle audible
        L = int(tau * SR * 7)
        tt = np.arange(L) / (tau * SR)
        shape = np.minimum(tt * v.get('front', 6), 1) * np.exp(-tt)    # the blowdown: the valve cracks open (a steep front), then it decays
        load = 0.3 + 0.7 * t
        amp = v['rough'][c] * load * (1 + rng.normal(0, jit))
        p = amp * (shape + v['noise'] * load * shape * rng.uniform(-1, 1, L))
        if rng.random() < 0.004 * (1 - t) * (r > 2000):
            p += 0.8 * shape * rng.uniform(-1, 1, L)   # lifting off at revs: a rare soft burble
        tgt = b if (v['split'] and c % 2) else a
        e = min(n, i + L)
        tgt[i:e] += p[:e - i]
    return a, b


def render(v, rpm, thr, demo=True):
    a, b = excite(v, rpm, thr)
    ex = np.fft.irfft(np.fft.rfft(a, 2 * len(a)) * np.fft.rfft(exhaust_ir(v, v['pipe']), 2 * len(a)))[:len(a)]
    if v['split']:
        ex += np.fft.irfft(np.fft.rfft(b, 2 * len(b)) * np.fft.rfft(exhaust_ir(v, v['pipe'] + v['split'] * 343 / 2), 2 * len(b)))[:len(b)]
    ex -= np.convolve(ex, np.ones(SR // 20) / (SR // 20), 'same')   # no offset (the pulses only push one way)
    # load brightens: mix a dull and a bright copy by throttle
    dull = onepole(ex, v['bright'] * 0.6)
    bright = onepole(ex, v['bright'] * 2.0)
    x = dull + (bright - dull) * thr
    cab = np.fft.irfft(np.fft.rfft(x, 2 * len(x)) * np.fft.rfft(body_ir(v), 2 * len(x)))[:len(x)]
    cab = onepole(cab, v.get('top', 5000))
    if v.get('top2'):
        cab = onepole(cab, v['top2'])   # a second pole: a steeper roll-off, takes the rasp off the top
    # loudness follows the revs and the throttle, smoothly: the pipe's resonances colour the sound as the revs sweep
    # but must not make it swell and vanish (some revs cancel in the pipe and nearly silenced the six at cruise)
    w = int(SR * 0.15)
    ker = np.hanning(w); ker /= ker.sum()
    env = np.sqrt(np.convolve(cab ** 2, ker, 'same')) + 1e-6
    want = 0.35 + 0.4 * np.clip((rpm - 800) / 4000, 0, 1) + 0.25 * thr
    gain = np.convolve(np.minimum(want / env, 40 * np.median(want / env)), ker, 'same')
    cab = cab * gain
    if not demo:   # the game's loops keep their level relative to each other (want sets it): one fixed scale for all
        return np.tanh(cab * 0.3) * 0.6
    cab /= np.percentile(np.abs(cab), 99.9) + 1e-9
    return np.tanh(cab * 0.9) * 0.5


def save(path, x):
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


# the same drive the game's engine_clip renders: idle, first gear, shift, second, cruise, lift off, stop
PLAN = [(2.0, 800, 800, 0.0), (2.5, 900, 4800, 1.0), (0.4, 4800, 3100, 0.3), (3.0, 3100, 4800, 1.0),
        (2.5, 3600, 3600, 0.35), (2.5, 3600, 1900, 0.0), (1.5, 1900, 800, 0.0)]

# The game's engine (Kevin's pick, 2026-12-12: six_soft): steady loops at these revs, on the throttle and off it.
# EngineSynth plays the two nearest, pitched by real rpm / loop rpm (never past ~1.5x), and fades on/off by throttle.
LOOP_VOICE = 'six_soft'
LOOP_RPM = [800, 1300, 2000, 2900, 4000, 5200]
LOOP_SECS = 3.0
XF = 0.5


def seamless(x):
    # the last XF seconds fade into the first: the loop's end runs straight on into its start
    n = int(XF * SR)
    L = len(x) - n
    y = x[:L].copy()
    t = np.linspace(0, np.pi / 2, n)
    y[:n] = x[:n] * np.sin(t) + x[L:] * np.cos(t)
    return y


def bake_loops(out):
    os.makedirs(out, exist_ok=True)
    v = VOICES[LOOP_VOICE]
    pad = 0.8   # rendered longer and cut from the middle: the level control settles in at the ends
    n = int((LOOP_SECS + XF + 2 * pad) * SR)
    for r in LOOP_RPM:
        for load, t in (('on', 1.0), ('off', 0.0)):
            x = render(v, np.full(n, float(r)), np.full(n, t), demo=False)
            x = x[int(pad * SR):int(pad * SR) + int((LOOP_SECS + XF) * SR)]
            y = seamless(x)
            save(os.path.join(out, 'eng_%d_%s.wav' % (r, load)), y)
            print('eng_%d_%s rms %.3f peak %.3f' % (r, load, np.sqrt((y ** 2).mean()), np.abs(y).max()))
    # wind past the glass: a low rush, looped; EngineSynth raises it with speed
    m = int((4.0 + XF) * SR)
    w = onepole(onepole(rng.uniform(-1, 1, m), 260), 200)
    w = w / np.sqrt((w ** 2).mean()) * 0.12
    save(os.path.join(out, 'wind.wav'), seamless(w))


if __name__ == '__main__' and len(sys.argv) > 1 and sys.argv[1] == 'loops':
    bake_loops(sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'car'))

if __name__ == '__main__' and len(sys.argv) > 2 and sys.argv[1] == 'demo':
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    rpm, thr = drive(PLAN)
    only = sys.argv[3:]
    for name, v in VOICES.items():
        if only and name not in only:
            continue
        x = render(v, rpm, thr)
        save(os.path.join(out, 'engine_demo_%s.wav' % name), x)
        print(name, 'rms %.3f' % np.sqrt((x ** 2).mean()), 'peak %.3f' % np.abs(x).max())
