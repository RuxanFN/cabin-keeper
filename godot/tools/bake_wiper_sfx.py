# Bakes the car's wiper sounds from real recordings (Kevin, 2026-12-21) to mono 16-bit 44.1 kHz WAVs in
# godot/assets/sfx/baked/, and lists them in baked/index.json. Only cut, faded, cleared of rumble and levelled: nothing is
# stretched or sped up (the recorded blades take .75 s a way, as car_parts.gd's STROKE does).
# Sources: freesound.org, both CC0 (the high-quality mp3 previews), in godot/assets/sfx/source/freesound/<name>_<sound id>.mp3:
#   wipers_frozen_573586 (Breviceps)   wipers on a frozen windscreen                -> wiper_0..3, one half stroke each
#   wipers_inside_874304 (gyzhor)      wipers from inside a car, no engine, no rain -> wiper_clunk_0..1, the linkage turning
# The cut points are the quiet moments between strokes (30 ms RMS). Run: python godot/tools/bake_wiper_sfx.py   (needs numpy,
# node and Edge or Chrome for tools/decode_mp3.mjs). It ends with a self-check.
import json, os, subprocess, tempfile, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source', 'freesound')
BAKED = os.path.join(HERE, '..', 'assets', 'sfx', 'baked')
TMP = tempfile.mkdtemp(prefix='wiper-sfx-')


def load(name, hp):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, name + '.mp3'), wav, str(SR)], check=True, stdout=subprocess.DEVNULL)
    with wave.open(wav) as w:
        assert w.getframerate() == SR
        x = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * (1 - 1 / (1 + (f / hp) ** 4)), len(x))   # handling and motor rumble out


def cut(x, a, b, fade_in, fade_out):
    y = x[int(a * SR):int(b * SR)].copy()
    fi, fo = int(fade_in * SR), int(fade_out * SR)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    return y


def save(name, x, db):
    """The loudest 100 ms at `db`."""
    n = int(SR * .1)
    k = len(x) // n
    x = x * 10 ** ((db - 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)).max())) / 20)
    assert np.abs(x).max() < 1, name + ' clips'
    assert abs(x[0]) < .001 and abs(x[-1]) < .001, name + ' would click'
    with wave.open(os.path.join(BAKED, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    print('%-14s %.2f s  peak %.2f' % (name, len(x) / SR, np.abs(x).max()))


ice = load('wipers_frozen_573586', 90)
for i, (a, b) in enumerate(((.845, 1.595), (2.415, 3.195), (4.005, 4.765), (5.605, 6.355))):
    assert .7 < b - a < .8
    save('wiper_%d' % i, cut(ice, a, b, .05, .08), -15.0)
car = load('wipers_inside_874304', 60)
for i, a in enumerate((20.40, 21.87)):
    save('wiper_clunk_%d' % i, cut(car, a, a + .24, .02, .1), -17.0)

path = os.path.join(BAKED, 'index.json')
idx = json.load(open(path, encoding='utf-8'))
idx.update({'wiper': 4, 'wiper_clunk': 2})
with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
