# Layers the trunk's sounds (Kevin, 2026-12-18) from the ElevenLabs door and hood takes (bake_eleven_sfx.py), pitched down for a heavier door:
#   car/trunk_open.wav, car/trunk_close.wav   latch, then the hinge; and the slam with the spare rattling on the back
# Run: python godot/tools/bake_trunk.py   (needs numpy), after bake_eleven_sfx.py.
import os, wave
import numpy as np

SR = 44100
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx')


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
