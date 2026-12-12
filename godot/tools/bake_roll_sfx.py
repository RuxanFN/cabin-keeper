# Synthesises the wagon's tyre roll (no recording yet), mono 16-bit 32 kHz loops, 4 s each, seamless:
#   roll_snow: packed snow crunching under the tread, a dense patter of small squeaky grains over a soft low rumble
#   roll_road: tyres on salted, wet asphalt, a band of hiss with a slow swell, a low road rumble and now and then salt grit
# drive_car.gd fades between them by what the tyres are on (SnowTrails.is_snow) and raises them with speed.
# Run: python godot/tools/bake_roll_sfx.py (needs numpy). Writes godot/assets/sfx/car/roll_snow.wav and roll_road.wav.
import os, wave
import numpy as np

SR = 32000
LOOP = 4.0
XF = 0.4      # seconds crossfaded from the tail into the head, so the loop has no seam
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx', 'car')
rng = np.random.default_rng(19)


def lp(x, hz):
    a = np.exp(-2 * np.pi * hz / SR); y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y


def band(x, lo, hi):
    return lp(x, hi) - lp(x, lo)


def grains(n, rate, lo, hi, dur, amp):
    """Short noise bursts at random times (a Poisson patter): the crunch of grains of snow or grit."""
    out = np.zeros(n)
    t = 0.0
    while True:
        t += rng.exponential(1.0 / rate)
        i = int(t * SR)
        if i >= n:
            break
        ln = int(SR * dur * rng.uniform(.6, 1.6))
        e = np.exp(-np.arange(ln) / (ln * .25))
        burst = rng.standard_normal(ln) * e * amp * rng.uniform(.3, 1.0)
        out[i:i + ln] += burst[:max(0, min(ln, n - i))]
    return band(out, lo, hi)


def seamless(x):
    n = int(SR * LOOP); f = int(SR * XF)
    head, tail = x[:f], x[n:n + f]
    w = np.linspace(0, 1, f)
    y = x[:n].copy()
    y[:f] = head * w + tail * (1 - w)
    return y


def write(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    print('wrote', name, len(x) / SR, 's')


n = int(SR * (LOOP + XF)) + 1
t = np.arange(n) / SR
# snow: the squeaky crunch of cold packed snow (a dense patter of short grains, bright), a softer layer of bigger grains
# under it, and a low rumble of the tyre rolling; a slow wobble so it does not sound like a machine
crunch = grains(n, 900, 1800, 6500, .0025, 1.0) + grains(n, 260, 600, 2200, .006, 1.3)
rumble = band(rng.standard_normal(n), 50, 220) * 2.2
wob = 1.0 + .25 * np.sin(2 * np.pi * .5 * t) + .15 * np.sin(2 * np.pi * 1.25 * t + 1.1)
write('roll_snow', seamless((crunch + rumble) * wob), .5)
# road: wet asphalt hiss, a road rumble, salt grit now and then
hiss = band(rng.standard_normal(n), 380, 3200) * (1.0 + .3 * np.sin(2 * np.pi * .35 * t))
low = band(rng.standard_normal(n), 35, 140) * 3.0
grit = grains(n, 45, 1500, 5000, .003, 2.0)
write('roll_road', seamless(hiss + low + grit), .45)
