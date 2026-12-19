# Bakes the keeper's horn and the trunk sounds (Kevin, 2026-12-18).
#   car/horn.wav       the horn held down: the discs biting (.25 s), then a seamless loop from LOOP_AT to the end (car_trip.gd HORN_LOOP)
#   car/horn_end.wav   letting go: the discs ring off and the echo comes back off the hills
#   baked/honk_0.wav   a short toot, for the other cars (guest_car.gd, road_traffic.gd)
#   car/trunk_open.wav, car/trunk_close.wav   layered from the ElevenLabs door and hood takes (bake_eleven_sfx.py), pitched
#                      down for a heavier door: latch, then the hinge; and the slam with the spare rattling on the back
# The horn is a synth because a held note needs a loop with no seam: an old wagon's pair of disc horns, F4 and A4, each a buzzing
# diaphragm (a pulse rich in harmonics) through the trumpet's resonances and the car's nose. Every partial is a whole number of Hz and
# the loop is whole seconds, so it repeats exactly.
# Run: python godot/tools/bake_horn.py   (needs numpy), after bake_eleven_sfx.py.
import os, wave
import numpy as np

SR = 44100
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx')
LOOP_AT, LOOP = 1.0, 2.0     # s: the loop's start and length
rng = np.random.default_rng(7)


def read(rel):
    with wave.open(os.path.join(SFX, rel)) as w:
        assert w.getframerate() == SR and w.getnchannels() == 1
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def top_db(x):
    n = int(SR * .1)
    k = len(x) // n
    return 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)).max() + 1e-12)


def save(rel, x, db):
    """Loudest 100 ms at `db`."""
    x = x * 10 ** ((db - top_db(x)) / 20)
    pk = np.abs(x).max()
    if pk > .8:   # a soft knee over .8, never a hard clip
        x = np.where(np.abs(x) > .8, np.sign(x) * (.8 + .15 * np.tanh((np.abs(x) - .8) / .15)), x)
    with wave.open(os.path.join(SFX, rel), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    print('%-22s %5.2f s  peak %.2f' % (rel, len(x) / SR, min(pk, .95)))


def peak(f, f0, bw, g):
    return g / (1 + ((f - f0) / bw) ** 2)


def note(f0, t, bright):
    """One disc horn: harmonics with a slightly spread phase (a buzz, not a click), shaped by the trumpet. `bright` (0..1 over t) is how
    hard the disc is being driven: the high partials come in after the low ones."""
    y = np.zeros_like(t)
    for h in range(1, int(7000 / f0) + 1):
        f = f0 * h
        a = h ** -.75 * (.35 + peak(f, 900, 450, 1.0) + peak(f, 2300, 700, .9)) / (1 + (f / 3600) ** 4)
        late = np.clip(bright * (1 + h * .12) - h * .12, 0, 1)
        y += a * late * np.sin(2 * np.pi * f * t + .045 * h * h)
    return y


def horn(hold, tail):
    """The horn sounded for `hold` s, then `tail` s of what is left."""
    t = np.arange(int((hold + tail) * SR)) / SR
    on = np.clip(t / .035, 0, 1) * np.where(t < hold, 1.0, np.exp(-(t - hold) / .018))
    bright = 1 - np.exp(-t / .03)
    # a slow flutter in each disc, whole cycles per loop so it repeats with it
    dry = note(349, t, bright) * (1 + .035 * np.sin(2 * np.pi * 5.5 * t) + .02 * np.sin(2 * np.pi * 13 * t + 1))
    dry += .85 * note(440, t, bright) * (1 + .035 * np.sin(2 * np.pi * 7 * t + 2) + .02 * np.sin(2 * np.pi * 11.5 * t))
    dry *= on
    # the nose of the car and the open air: a few close reflections, then a faint, dark wash
    n = int(.7 * SR)
    ir = np.zeros(n)
    ir[0] = 1
    for d, g in ((.0031, .35), (.0074, -.22), (.0127, .18), (.0211, .12)):
        ir[int(d * SR)] += g
    k = np.arange(n) / SR
    wash = rng.standard_normal(n) * np.exp(-k / .13) * np.clip((k - .02) / .06, 0, 1)
    wash = np.convolve(wash, np.hanning(25) / np.hanning(25).sum(), 'same')
    ir += wash * .016
    m = len(dry) + n
    return np.fft.irfft(np.fft.rfft(dry, m) * np.fft.rfft(ir, m), m)[:len(dry)]


held = horn(LOOP_AT + LOOP * 2, .9)
a, b, c = (int(s * SR) for s in (LOOP_AT, LOOP_AT + LOOP, LOOP_AT + LOOP * 2))
assert np.abs(held[a:b] - held[b:c]).max() < 1e-3 * np.abs(held).max(), 'the horn loop has a seam'
gain = 10 ** ((-13 - top_db(held[a:b])) / 20)
save('car/horn.wav', held[:b], top_db(held[:b] * gain))
end = held[c:].copy() * gain
end[-int(.3 * SR):] *= np.linspace(1, 0, int(.3 * SR))
save('car/horn_end.wav', end, top_db(end))
toot = horn(.26, .7)
toot[-int(.3 * SR):] *= np.linspace(1, 0, int(.3 * SR))
save('baked/honk_0.wav', toot, -20.0)   # was -36: a toot across the road could not be heard at all


def slow(x, k):
    """x played at k times its speed (lower and longer below 1)."""
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def mix(length, *layers):
    y = np.zeros(int(length * SR))
    for x, at, db in layers:
        i = int(at * SR)
        s = x[:len(y) - i]
        y[i:i + len(s)] += s * 10 ** (db / 20)
    y[-int(.2 * SR):] *= np.linspace(1, 0, int(.2 * SR))
    return y


door_o, door_c = read('car/door_open.wav'), read('car/door_close.wav')
hood_o, hood_c = read('car/hood_open.wav'), read('car/hood_close.wav')
rattle = read('baked/rattle_1.wav')
rattle = rattle / np.abs(rattle).max() * .25
# the handle and the latch giving (door_open from its first click), then the door coming free on its hinges
save('car/trunk_open.wav', mix(1.2, (slow(door_o[int(.42 * SR):], .82), 0, 0), (slow(hood_o[int(.6 * SR):], .8), .12, -6), (slow(rattle, .9), .18, -16)), -16.5)
# the slam: the door's thunk and the hood's sheet metal landing together, and the spare shaking on its bracket
save('car/trunk_close.wav', mix(1.1, (slow(door_c[int(.05 * SR):], .84), 0, 0), (slow(hood_c, .88), .012, -5), (rattle, .05, -8)), -10.0)
