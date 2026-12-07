# Bakes the keeper's car sounds to mono 16-bit 32 kHz WAVs in godot/assets/sfx/car/: a small, toy-like two-cylinder
# putter (engine.wav, a seamless 1 s loop the game pitches with the revs), the starter and catch (ignition.wav), a soft
# brake squeak (brake.wav), the door's latch and creak (door_open.wav) and its thunk (door_close.wav).
# Run: python godot/tools/bake_car_sfx.py   (needs numpy). Synthesised here: no recorded samples.
import os, wave
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sfx', 'car')
rng = np.random.default_rng(7)


def lowpass(x, hz):
    a = np.exp(-2 * np.pi * hz / SR); y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y


def highpass(x, hz):
    return x - lowpass(x, hz)


def putt(t, amp=1.0, seed=None):
    """One firing: a short pitched pop with a breath of noise, the cute part is the high-ish body (140 Hz)."""
    e = np.exp(-t / .011) * (t >= 0)
    nz = (rng if seed is None else np.random.default_rng(seed)).standard_normal(t.size)
    return amp * e * (np.sin(2 * np.pi * 140 * t) + .45 * np.sin(2 * np.pi * 280 * t + 1)) + amp * .35 * e * nz


def save(name, x, peak=.7):
    x = x / (np.abs(x).max() + 1e-9) * peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


def engine():
    # 36 firings a second, alternating strong and soft like a little twin, over a soft hum on the same harmonics, so the
    # whole second repeats exactly. Built three seconds long and the middle one kept, so tails and filters wrap cleanly.
    n = SR * 3; t = np.arange(n) / SR; x = np.zeros(n)
    rate = 36
    for k in range(rate * 3):
        t0 = k / rate
        i0 = int(t0 * SR); seg = t[i0:i0 + 900] - t0
        x[i0:i0 + seg.size] += putt(seg, 1.0 if k % 2 == 0 else .62, k % rate)   # same noise each second: a clean loop
    x += .18 * np.sin(2 * np.pi * 72 * t) + .08 * np.sin(2 * np.pi * 144 * t + .5)
    x = lowpass(x, 1400)
    return x[SR:2 * SR]


def ignition():
    d = 1.9; t = np.arange(int(SR * d)) / SR; x = np.zeros(t.size)
    crank = t < .85   # the starter: a whirring, chugging rr-rr-rr a little faster each turn
    ph = 2 * np.pi * (5.0 * t + 1.2 * t * t)
    chug = np.clip(np.sin(ph), 0, 1) ** 2
    whirr = .6 * np.sin(2 * np.pi * (210 * t + 40 * t * t)) + .5 * lowpass(rng.standard_normal(t.size), 900)
    x += crank * chug * whirr * .55
    k, tk = 0, .82   # it catches: putts speeding up from 14 to 36 a second, a happy little rev, then idle
    while tk < d:
        f = 14 + 22 * min(1, (tk - .82) / .45)
        amp = 1.25 if tk < 1.25 else max(.6, 1.0 - (tk - 1.25) * .8)
        i0 = int(tk * SR); seg = t[i0:i0 + 900] - tk
        x[i0:i0 + seg.size] += putt(seg, amp * (1 if k % 2 == 0 else .62))
        k += 1; tk += 1 / f
    x[t > 1.6] *= np.linspace(1, .4, (t > 1.6).sum())
    return lowpass(x, 1600)


def brake():
    d = .55; t = np.arange(int(SR * d)) / SR
    env = np.minimum(1, t / .03) * np.clip((d - t) / .2, 0, 1)
    f = 1850 - 120 * t / d + 35 * np.sin(2 * np.pi * 9 * t)   # a soft "eee" that sags a little, with a wobble
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = env * (np.sin(ph) + .18 * np.sin(2 * ph))
    x += env * .25 * lowpass(rng.standard_normal(t.size), 700)   # the tyres scrubbing the snow
    return x


def door_open():
    d = .4; t = np.arange(int(SR * d)) / SR; x = np.zeros(t.size)
    for t0, a in ((0, 1), (.035, .6)):   # the latch: two small clicks
        i0 = int(t0 * SR); seg = t[:300]
        x[i0:i0 + 300] += a * np.exp(-seg / .002) * highpass(rng.standard_normal(300), 2000)
    m = (t > .08) & (t < .32)   # a tiny hinge creak
    tc = t[m] - .08
    ph = 2 * np.pi * np.cumsum(520 + 90 * np.sin(2 * np.pi * 3 * tc) + 40 * rng.standard_normal(tc.size)) / SR
    x[m] += .22 * np.sin(np.pi * tc / .24) * np.sign(np.sin(ph)) * .5
    return lowpass(x, 5000)


def door_close():
    d = .45; t = np.arange(int(SR * d)) / SR
    e = np.exp(-t / .07)
    x = e * (np.sin(2 * np.pi * 88 * t) + .5 * np.sin(2 * np.pi * 165 * t))   # the soft thunk of a small door
    x += np.exp(-t / .006) * lowpass(rng.standard_normal(t.size), 2500) * .8
    i0 = int(.03 * SR)   # the latch catching
    x[i0:i0 + 300] += .45 * np.exp(-t[:300] / .002) * highpass(rng.standard_normal(300), 2500)
    return x


save('engine.wav', engine(), .6)
save('ignition.wav', ignition())
save('brake.wav', brake(), .45)
save('door_open.wav', door_open(), .5)
save('door_close.wav', door_close(), .7)
print('baked into', os.path.abspath(OUT))
