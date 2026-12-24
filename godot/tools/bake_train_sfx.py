# Bakes the valley train's sounds from real recordings (Kevin, 2026-12-24) to mono 16-bit 44.1 kHz WAVs in
# godot/assets/sfx/baked/, for valley_train.gd. Only cut, faded, filtered and levelled: nothing is stretched or sped up.
# Sources: freesound.org, both CC0 (the high-quality mp3 previews), in godot/assets/sfx/source/freesound/<name>_<sound id>.mp3:
#   steam_whistle_distant_9923 (Heigh-hoo)    a steam locomotive's whistle a long way off -> train_whistle_0
#   steam_train_passing_578759 (Stek59)       the Molli steam train going by              -> train_roll_0, a seamless loop
# Run: python godot/tools/bake_train_sfx.py   (needs numpy, node and Edge or Chrome for tools/decode_mp3.mjs).
import os, subprocess, tempfile, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source', 'freesound')
BAKED = os.path.join(HERE, '..', 'assets', 'sfx', 'baked')
TMP = tempfile.mkdtemp(prefix='train-sfx-')


def load(name, hp, lp):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, name + '.mp3'), wav, str(SR)], check=True, stdout=subprocess.DEVNULL)
    with wave.open(wav) as w:
        assert w.getframerate() == SR
        x = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * (1 - 1 / (1 + (f / hp) ** 4)) / (1 + (f / lp) ** 4), len(x))   # wind rumble and hiss out


def save(name, x, db):
    """The loudest 100 ms at `db`."""
    n = int(SR * .1)
    k = len(x) // n
    x = x * 10 ** ((db - 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)).max())) / 20)
    assert np.abs(x).max() < 1, name + ' clips'
    with wave.open(os.path.join(BAKED, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    print('%-16s %.2f s  peak %.2f' % (name, len(x) / SR, np.abs(x).max()))
    return x


x = load('steam_whistle_distant_9923', 150, 6000)
y = x[int(16.2 * SR):int(24.0 * SR)].copy()
fi, fo = int(.5 * SR), int(1.2 * SR)
y[:fi] *= np.linspace(0, 1, fi)
y[-fo:] *= np.linspace(1, 0, fo) ** 1.5
y = save('train_whistle_0', y, -11.0)
assert abs(y[0]) < .001 and abs(y[-1]) < .001, 'the whistle would click'

x = load('steam_train_passing_578759', 70, 4000)
a, f = int(14.6 * SR), int(.8 * SR)
body = x[a:a + int(11.0 * SR)]
# where the end sounds most like the lead-in: the wheels keep their beat over the seam
lead = np.abs(x[a - f:a]).reshape(-1, 90).mean(1)
ends = range(len(body) - int(2.5 * SR), len(body) - f, 90)
best = max(ends, key=lambda e: np.corrcoef(np.abs(body[e:e + f]).reshape(-1, 90).mean(1), lead)[0, 1])
loop = body[:best + f].copy()
t = np.linspace(0, np.pi / 2, f)
loop[-f:] = loop[-f:] * np.cos(t) + x[a - f:a] * np.sin(t)   # the last samples run into the first
loop = save('train_roll_0', loop, -14.0)
assert abs(loop[-1] - loop[0]) < .05, 'the loop would click'
r = [np.sqrt((c ** 2).mean()) for c in np.array_split(loop, 20)]
print('loop level spread %.1f dB' % (20 * np.log10(max(r) / min(r))))
