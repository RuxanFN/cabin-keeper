# Synthesises the mini-game pads' held-action loops, mono 16-bit 32 kHz, seamless (Sfx.hold in audio.gd plays them and
# bends their pitch and level with your hand), and the one-shot splash of a fish leaving the water.
#   hold_pour: a thin stream with round glugs (the pitch climbs as the mug fills)
#   hold_roll: a wooden pin rumbling on dough   hold_ice: icing squeezed softly from the bag
#   hold_reel: the reel's ratchet, 12 clicks a second at pitch 1
#   hold_sizzle: batter in hot butter, a soft hiss full of tiny spits   hold_grind: beans going through a hand mill
# Run: python godot/tools/bake_pad_sfx.py (needs numpy), then import. Writes assets/sfx/baked/hold_*.wav, splash_*.wav and index.json.
import json, os, wave
import numpy as np

SR = 32000
XF = 0.3      # seconds crossfaded from the tail into the head, so the loop has no seam
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'baked')
rng = np.random.default_rng(25)
TAU = 2 * np.pi


def lp(x, hz):
    a = np.exp(-TAU * hz / SR); y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y


def band(x, lo, hi):
    y = lp(lp(x, hi), hi)
    return y - lp(y, lo)


def noise(n):
    return rng.standard_normal(n)


def unit(x):
    return x / (np.std(x) + 1e-9)


def seamless(x, secs):
    n, f = int(SR * secs), int(SR * XF)
    w = np.linspace(0, np.pi / 2, f)
    y = x[:n].copy()
    y[:f] = x[:f] * np.sin(w) + x[n:n + f] * np.cos(w)   # equal power: the level does not dip at the seam
    return y


def save(name, x, peak):
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    print(name, round(len(x) / SR, 2), 's, rms', round(float(np.sqrt(np.mean(x ** 2))), 3))


def blobs(n, rate, f0, f1, dur, rise):
    """Round bubbles at random times: short sines that slide up as they close, the sound of liquid."""
    out = np.zeros(n + SR)
    t = 0.0
    while True:
        t += rng.exponential(1.0 / rate)
        i = int(t * SR)
        if i >= n:
            return out[:n]
        d = dur * rng.uniform(.6, 1.5)
        k = np.arange(int(d * SR)) / SR
        f = rng.uniform(f0, f1)
        out[i:i + len(k)] += np.sin(TAU * (f * k + f * rise * k * k / (2 * d))) * np.sin(np.pi * k / d) ** 2 * rng.uniform(.3, 1)


def bed(secs):
    n = int(SR * (secs + XF)) + 1
    return n, np.arange(n) / SR


n, t = bed(3.0)   # the pour: a quiet stream under glugs five a second
glug = np.zeros(n + SR)
for i in range(int((3.0 + XF) * 5) + 1):
    d = .15
    k = np.arange(int(d * SR)) / SR
    v = [1.0, .7, .9, .6, .8][i % 5]
    f = [300, 345, 285, 330, 315][i % 5]
    a = int(i / 5 * SR)
    glug[a:a + len(k)] += np.sin(TAU * (f * k + 520 * k * k)) * np.sin(np.pi * k / d) ** 1.5 * v
save('hold_pour', seamless(2.4 * glug[:n] + .45 * unit(band(noise(n), 700, 2600)) + 1.0 * blobs(n, 22, 600, 1300, .03, .6), 3.0), .32)

n, t = bed(3.0)   # the pin: a low wooden rumble turning over, the odd small creak of its handles
turn = .7 + .3 * np.sin(TAU * t * 2)
creak = np.zeros(n)
for at in [.55, 1.35, 2.3]:
    e = np.exp(-((t - at) / .045) ** 2)
    creak += e * np.sign(np.sin(TAU * (95 * t + 6 * np.sin(TAU * 1.5 * t)))) * .6
save('hold_roll', seamless(unit(band(noise(n), 60, 260)) * turn + .3 * unit(band(noise(n), 400, 1300)) * turn ** 3
     + band(creak, 350, 1100) * 2.2, 3.0), .34)

n, t = bed(2.0)   # the icing: a soft, creamy squeeze with tiny bubbles in it
save('hold_ice', seamless(unit(band(noise(n), 350, 1100)) * (.75 + .25 * np.sin(TAU * t * 3.5)) + 1.5 * blobs(n, 26, 420, 800, .035, .8), 2.0), .2)

n = SR * 2        # the ratchet: exact spacing, so it loops without a crossfade; every click a shade different
reel = np.zeros(n + SR)
for i in range(24):
    k = np.arange(int(.05 * SR)) / SR
    f = 1500 * rng.uniform(.97, 1.03)
    c = np.sin(TAU * f * k) * np.exp(-k / .005) + .6 * np.sin(TAU * f * .43 * k) * np.exp(-k / .011)
    c += .5 * band(noise(len(k)), 1200, 4500) * np.exp(-k / .003)
    c *= np.minimum(1, k / .0006) * (1.0 if i % 2 == 0 else .72)
    a = int(i / 12 * SR)
    reel[a:a + len(k)] += c
save('hold_reel', lp(reel[:n], 3800), .3)

for v in range(2):   # the catch: the water opens with a low whump, then the drops patter back down
    n = int(SR * 1.1)
    t = np.arange(n) / SR
    x = unit(band(noise(n), 250, 2600)) * np.minimum(1, t / .012) * np.exp(-t / .16)
    x += 2.2 * np.sin(TAU * (150 * t - 70 * t * t)) * np.minimum(1, t / .01) * np.exp(-t / .07)
    drops = blobs(n, 38, 500, 1500, .03, .7) * np.interp(t, [0, .2, .45, 1.1], [0, .2, 1, 0])
    save('splash_%d' % v, (x + 1.5 * drops) * np.minimum(1, (1.1 - t) / .1), .5)


def spits(n, rate, lo, hi, dur):
    """Short bright ticks at random times: fat spitting, a bean giving way."""
    out = np.zeros(n + SR); t = 0.0
    while True:
        t += rng.exponential(1.0 / rate)
        i = int(t * SR)
        if i >= n:
            return out[:n]
        k = np.arange(int(dur * SR * rng.uniform(.5, 1.8)))
        out[i:i + len(k)] += band(noise(len(k)), lo, hi) * np.exp(-k / (len(k) * .22)) * rng.uniform(.2, 1) ** 2


n, t = bed(3.0)   # the pan: the hiss swells a little and never sits still, spits on top
swell = .8 + .2 * np.sin(TAU * t * 1.0) * np.sin(TAU * t / 3.0 * 2)
save('hold_sizzle', seamless(.55 * unit(band(noise(n), 1800, 6500)) * swell + .3 * unit(band(noise(n), 500, 1500)) + 5.0 * spits(n, 45, 1500, 6000, .012), 3.0), .24)

n, t = bed(2.0)   # the mill: a woody rumble, the burrs' slow turn in it, beans cracking
turn = .65 + .35 * np.sin(TAU * t * 2) ** 2
save('hold_grind', seamless(unit(band(noise(n), 120, 520)) * turn + .45 * unit(band(noise(n), 900, 2600)) * turn ** 2 + 7.0 * spits(n, 38, 600, 3000, .02), 2.0), .3)

p = os.path.join(OUT, 'index.json')
idx = json.load(open(p, encoding='utf-8')); idx['splash'] = 2
with open(p, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
