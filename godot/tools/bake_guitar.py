# Bakes the playable guitar's sounds (Christian, 2026-12-25; guitar.gd): a steel-string acoustic, one string at a time, so a strum is six real plucks.
#   guitar/s<string>_<fret>.wav   string 0 (low E) to 5, at frets 0, 3 and 6; guitar.gd reaches the frets between by a semitone of pitch
#   guitar/m<string>_<fret>.wav   the same with the palm on the strings
#   guitar/dead.wav               a string the chord leaves out: a damped knock
#   guitar/squeak.wav             fingertips sliding on a wound string
#   guitar/plane.wav              the little planes' propeller (planes.gd), a loop
# Each pluck is a sum of partials where a real string has them: stretched a little by stiffness, weakened where the pick strikes,
# coloured by the body's own resonances, the high ones dying first, and each split in two that beat slowly against one another.
# LEAD of silence comes first, so a strum can start its strings a few ms apart within one frame (play(from_position)).
# Run: python godot/tools/bake_guitar.py   (needs numpy). It checks every note's pitch.
import os, wave
import numpy as np

SR, LEAD = 32000, .060
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'guitar')
OPEN = [40, 45, 50, 55, 59, 64]     # MIDI: E2 A2 D3 G3 B3 E4, as in guitar.gd
FRETS = [0, 3, 6]
STIFF = [9e-5, 7e-5, 5e-5, 4e-5, 2.5e-5, 1.6e-5]
RING = [5.2, 4.8, 4.3, 3.7, 3.0, 2.6]   # s to -60 dB, the lowest partials
rng = np.random.default_rng(94)
hz = lambda m: 440 * 2 ** ((m - 69) / 12)


def body(f):   # how loudly the box answers at f: air, top, back, then a slow fall
    g = .32
    for c, q, a in ((104, 7, 1.0), (196, 9, 1.15), (232, 11, .6), (390, 8, .75), (560, 8, .5), (820, 6, .45), (1250, 5, .5), (2300, 2.5, .55), (3600, 2.5, .35)):
        g = g + a / np.sqrt(1 + (q * (f / c - c / f)) ** 2)
    return g * f ** .12 / (1 + (f / 5200) ** 2)


def pluck(s, fret, mute=False):
    f0 = hz(OPEN[s] + fret)
    dur = .75 if mute else min(3.6, RING[s] * .85)
    t = np.arange(int(SR * dur)) / SR
    x = np.zeros_like(t)
    B = STIFF[s] * 2 ** (fret / 6)
    at = .145 if not mute else .10       # where along the string the pick strikes
    k = 1
    while True:
        f = f0 * k * np.sqrt((1 + B * k * k) / (1 + B))
        if f > 11000:
            break
        a = np.sin(np.pi * k * at) / k ** .92 * body(f)
        t60 = RING[s] / (1 + (f / 900) ** 1.15 * .62) * (.90 ** fret)
        if mute:
            a, t60 = a / (1 + (f / 900) ** 1.4), .34 / (1 + f / 1100)
        d = 6.91 / t60
        ph = rng.uniform(-.25, .25)
        beat = rng.uniform(.12, .55)
        x += a * (.72 * np.exp(-d * t) * np.sin(2 * np.pi * f * t + ph) + .28 * np.exp(-d * .55 * t) * np.sin(2 * np.pi * (f + beat * .5) * t + ph))
        k += 1
    # the pick leaving the string, and the box knocked by it
    n = rng.standard_normal(len(t))
    n = np.diff(np.concatenate([[0], n])) * .6 + n * .4
    x += (.10 if not mute else .16) * n * np.exp(-t / .0032) * (1 + s * .12)
    for f, a, q in ((104, .20, .055), (196, .16, .040), (390, .06, .020)):
        x += a * (1.6 if mute else 1) * np.exp(-t / q) * np.sin(2 * np.pi * f * t)
    x *= np.minimum(1, t / .0012)
    x[-1600:] *= np.linspace(1, 0, 1600) ** 2
    return x


def save(name, x, peak, lead=LEAD):
    x = np.concatenate([np.zeros(int(SR * lead)), x / np.abs(x).max() * peak])
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    return x


def cents_off(x, f0):   # the fundamental's true place, by the phase it gains between two windows
    n = 16384; a = int(SR * (LEAD + .25)); hop = 1024; w = np.hanning(n); t = np.arange(n) / SR
    p = [np.angle(np.sum(x[a + o:a + o + n] * w * np.exp(-2j * np.pi * f0 * (t + o / SR)))) for o in (0, hop)]
    return 1200 * np.log2(1 + (np.angle(np.exp(1j * (p[1] - p[0]))) / (2 * np.pi * hop / SR)) / f0)


def noise_band(n, lo, hi):
    f = np.fft.rfftfreq(n, 1 / SR); return np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * ((f > lo) & (f < hi)), n)


os.makedirs(OUT, exist_ok=True)
worst = 0
for s in range(6):
    for fr in FRETS:
        x = save('s%d_%d' % (s, fr), pluck(s, fr), .62 - .02 * s)
        worst = max(worst, abs(cents_off(x, hz(OPEN[s] + fr))))
        save('m%d_%d' % (s, fr), pluck(s, fr, True), .55)
assert worst < 4, 'a note is %.1f cents out' % worst

t = np.arange(int(SR * .16)) / SR
save('dead', noise_band(len(t), 120, 1500) * np.exp(-t / .012) + .6 * np.exp(-t / .025) * np.sin(2 * np.pi * 180 * t), .35)
n = int(SR * .17); t = np.arange(n) / SR
sweep = np.cumsum(1500 + 900 * np.sin(np.pi * t / .17)) / SR
save('squeak', (np.sin(2 * np.pi * sweep) * .5 + noise_band(n, 1400, 5200) * .5) * np.sin(np.pi * t / .17) ** 1.5, .22)

# a flat four turning a two-bladed propeller at 2,280 rpm: 76 Hz of blades, 38 Hz of a slightly uneven engine; every partial a whole number of
# cycles in the 2 s loop, so it has no seam
n = SR * 2; t = np.arange(n) / SR; x = np.zeros(n)
for k in range(1, 60):
    f = 38 * k; a = (1 if k % 2 == 0 else .42) / k ** .85 / (1 + (f / 900) ** 2)
    x += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 2 * np.pi)) * (1 + .12 * np.sin(2 * np.pi * rng.integers(1, 6) * t + k))
air = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) / (1 + (np.fft.rfftfreq(n, 1 / SR) / 500) ** 1.6), n)
save('plane', x / np.abs(x).max() + .35 * air / np.abs(air).max() * (1 + .5 * np.sin(2 * np.pi * 76 * t)), .6, 0)
print('GUITAR SFX OK: worst note %.2f cents out, %.1f MB' % (worst, sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith('.wav')) / 1e6))
