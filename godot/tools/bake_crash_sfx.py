# Bakes the car's crash sounds (written by Codex, 2026-12-24) from the game's own car recordings to assets/sfx/baked/crash_*.wav, and
# lists them in baked/index.json (a full `node bake_sfx.mjs` rewrites it: run this again after).
# Run: python godot/tools/bake_crash_sfx.py (needs numpy), then import. Light blends muffled body metal,
# snow, thud and trim. Medium stacks short slam cuts and quiet debris. Hard
# adds clustered folds and falling trim. Glass uses click-driven shard modes.
from pathlib import Path
import json
import wave
import numpy as np

ROOT = Path(__file__).resolve().parent.parent / 'assets' / 'sfx'
RATE = 44100
RULES = dict(light=(350, 700, -20), medium=(800, 1300, -15),
             hard=(1400, 2200, -12), glass=(800, 1400, -19))
METAL = ('hood', 'trunk', 'door')


def samples(ms):
    return round(ms * RATE / 1000)


def loudest(x, ms=100):
    n = min(samples(ms), len(x))
    energy = np.cumsum(np.r_[0., x*x])
    return np.sqrt((energy[n:] - energy[:-n]).max() / n)


def read(name):
    path = f'car/{name}_close.wav' if name in METAL else f'baked/{name}.wav'
    with wave.open(str(ROOT / path)) as w:
        assert w.getsampwidth() == 2
        rate = w.getframerate()
        raw = np.frombuffer(w.readframes(w.getnframes()), '<i2')
        x = raw.reshape(-1, w.getnchannels()).mean(axis=1) / 32768
    if rate != RATE:
        x = np.interp(np.arange(0, len(x), rate / RATE), np.arange(len(x)), x)
    onset = np.argmax(abs(x) > .05 * abs(x).max())
    return x[max(0, onset - samples(.7)):]


def body(kind, i, rng):
    hard = kind == 'hard'
    duration = dict(light=(480, 565, 615), medium=(960, 1080, 1140),
                    hard=(1650, 1820, 1980))[kind][i]
    mix = np.zeros(samples(duration))

    # Times in ms. Match the strongest 25 ms after EQ so quiet trim is usable.
    def add(name, at, gain, speed, length, low=38, high=7500, cut=0):
        src = bank[name][samples(cut):]
        start = samples(at)
        n = min(samples(length), len(mix)-start, int(len(src)/speed))
        x = np.interp(np.arange(n)*speed, np.arange(len(src)), src)
        size = n + samples(80)
        f = np.fft.rfftfreq(size, 1/RATE)
        eq = (f*f / (f*f + low*low)) / np.sqrt(1 + (f/high)**6)
        x = np.fft.irfft(np.fft.rfft(x, size)*eq, size)[:n]
        fade = min(n//3, samples(65))
        x[:44] *= np.linspace(0, 1, 44)
        x[-fade:] *= np.linspace(1, 0, fade)**2
        mix[start:start+n] += x * (gain / loudest(x, 25))

    main, other, last = METAL[i:] + METAL[:i]
    if kind == 'light':
        add(f'snow_thump_{i}', 0, (.58, .34, .46)[i], .91+.08*i, 160, 65, 2400)
        add(f'thud_{i}', (4, 1, 7)[i], .82, (1.03, .91, 1.14)[i], 220)
        add(main, (8, 3, 14)[i], .65, (.88, 1.08, .96)[i], 310, 55, 690)
        add(f'rattle_{i}', (54, 111, 83)[i], .14, 1.1-.11*i, 530, 220, 3700)
        return mix

    add(f'thud_{i}', 0, 1.05 if hard else .68, .81 if hard else .97, 380, 26)
    add(main, (1, 5, 2)[i], 1, (.82 if hard else .93)+.035*i, 560, 32, 4900)
    add(other, (21, 11, 29)[i], .71, .86+.06*i, 440, 48, 3900)
    folds = ([(17, 39, 51, 92, 105, 124, 188, 209, 268, 281, 324),
              (9, 26, 68, 84, 99, 154, 167, 182, 248, 303, 316, 349),
              (22, 34, 49, 63, 118, 143, 201, 213, 231, 293, 309)]
             if hard else [(24, 42, 81, 93), (15, 53, 65, 104, 121), (31, 45, 59, 116)])
    for j, at in enumerate(folds[i]):
        name = (last, main, other)[j % 3]
        gain = rng.uniform(.36, .69) * np.exp(-at/(410 if hard else 155))
        add(name, at, gain, rng.uniform(.81, 1.22), rng.uniform(54, 112),
            rng.uniform(100, 350), 5800, rng.uniform(0, 47))
    add(f'fell_crash_{i%2}', 32, .064, 1.15, 310 if hard else 120, 450, 4700)
    add(f'fell_crack_{(i+1)%2}', folds[i][-2], .043, .92, 68, 650, 5900)
    settle = (365, 407, 344)[i] if hard else (136, 183, 154)[i]
    add(f'rattle_{i}', settle, .24, .89+.09*i, 680, 160, 4500)
    if hard:
        add(last, 54+i*8, .81, .81, 510, 29, 1100)
        add(f'snow_thump_{i}', settle+47, .17, .85, 180)
    drops = ([(544, 723, 818, 1160), (602, 699, 986, 1340), (505, 781, 1142, 1510)]
             if hard else [(468,), (573,), (370, 644)])
    for j, at in enumerate(drops[i]):
        level = (.13 if hard else .056) * .61**j
        add(f'fell_limbs_{(i+j)%4}', at, .23*level, 1.08, 70, 600, 6300)
        add(f'rattle_{(i+j+1)%3}', at+6, level, rng.uniform(.86, 1.23), 480, 310, 5400)
        if hard:
            add((other, last)[j%2], at, level*.68, 1.19, 88, 380, 4600, 33)
    return mix


def glass(i, rng):
    duration = (960, 1120, 1320)[i]
    mix = np.zeros(samples(duration))
    # The same short exciter drives all modes on each contact.
    def strike(at, level, freq, decay):
        start = samples(at)
        n = min(len(mix)-start, samples(4*max(decay)))
        if n < 100:
            return
        click = np.diff(np.convolve(rng.normal(size=35), [1, 2, 1])) * np.hanning(36)
        t = np.arange(n) / RATE
        modes = np.sin(2*np.pi*freq[:, None]*t) * np.exp(-1000*t/decay[:, None])
        grain = np.convolve(modes.sum(axis=0), click)[:n]
        grain[:36] += click*2
        grain[-80:] *= np.linspace(1, 0, 80)
        mix[start:start+n] += level * grain / loudest(grain, 4)

    # Splintering edge followed by a scatter and intermittent secondary showers.
    for at in (0, .8, 2.2, 4.1):
        strike(at, 2.05, rng.uniform(2700, 12000, 7), np.full(7, 5.))
    showers = [(82, 234, 438), (53, 163, 375, 640), (118, 310, 566, 810)][i]
    times = list(rng.exponential((99, 143, 179)[i], (142, 177, 210)[i]))
    for j, center in enumerate(showers):
        times.extend(center + rng.exponential(31, 26//(j+1)))
    times.append(duration-152)
    for at in times:
        if at > duration-130:
            continue
        size = rng.random()
        count = rng.integers(4, 9)
        freq = rng.uniform(3700-1200*size, 13000-5400*size, count)
        decay = rng.uniform(5, (17+40*size) * (1-.43*freq/13000))
        level = rng.uniform(.16, .84) * np.exp(-3*at/duration)
        gap = rng.uniform(38, 125)
        for _ in range(rng.integers(2, 5) if rng.random()<.28 else 1):
            strike(at, level, freq, decay)
            at += gap
            gap *= rng.uniform(.47, .76)
            level *= rng.uniform(.34, .63)
    return mix


def save(kind, i, x):
    short, long, target = RULES[kind]
    tail = samples(25)
    x[-tail:] = 0
    x[-tail-samples(55):-tail] *= np.linspace(1, 0, samples(55))**2
    weight = np.minimum(1, abs(x)/loudest(x))
    x /= loudest(x)
    gain = 10**(target/20)
    for _ in range(8):
        y = .88*np.tanh(x*gain/.88)
        y -= weight * (y.sum()/weight.sum())
        gain *= 10**(target/20) / loudest(y)
    pcm = np.rint(y*32768).astype('<i2')
    # Cancel rounding error with single-bit corrections on active samples.
    error = int(pcm.sum())
    pcm[np.flatnonzero(abs(pcm)>64)[:abs(error)]] -= int(np.sign(error))
    y = pcm.astype(float)/32768
    peak = abs(y).max()
    rms = 20*np.log10(loudest(y))
    assert samples(short) <= len(y) <= samples(long)
    assert abs(y[:samples(10)]).max() > .05*peak
    assert peak <= .89 and not y[-tail:].any() and pcm.sum() == 0
    assert abs(rms-target) < .1
    name = f'crash_{kind}_{i}.wav'
    with wave.open(str(ROOT/'baked'/name), 'wb') as w:
        w.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        w.writeframes(pcm.tobytes())
    spectrum = abs(np.fft.rfft(y))
    centroid = np.average(np.fft.rfftfreq(len(y), 1/RATE), weights=spectrum)
    print(f'{name:20} {len(y)/RATE:.3f}s  {peak:.4f}  {rms:6.2f} dBFS  {centroid:4.0f} Hz')


if __name__ == '__main__':
    bank = {name: read(name) for name in METAL}
    for group, count in [('rattle', 3), ('thud', 3), ('snow_thump', 3),
                         ('fell_crash', 2), ('fell_crack', 2), ('fell_limbs', 4)]:
        for index in range(count):
            key = f'{group}_{index}'
            bank[key] = read(key)
    for k, kind in enumerate(RULES):
        for i in range(3):
            rng = np.random.default_rng(8170 + 10*k + i)
            save(kind, i, glass(i, rng) if kind == 'glass' else body(kind, i, rng))
    listed = ROOT / 'baked' / 'index.json'
    index = json.loads(listed.read_text('utf8'))
    index.update({f'crash_{kind}': 3 for kind in RULES})
    listed.write_bytes((json.dumps(index, indent=1) + '\n').encode())
