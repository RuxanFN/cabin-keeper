# Bakes the car sounds generated with ElevenLabs Sound Effects v3 (Kevin, 2026-12-16) from godot/assets/sfx/source/elevenlabs/
# to mono 16-bit 44.1 kHz WAVs. Four takes were generated per sound and the best picked by envelope and spectrogram (a clean
# attack that is not cut off, one event where one is wanted, no whine, an even level for the loops); the picked take is the mp3 kept
# in source/elevenlabs/. Each is levelled to the loudness of the sound it replaces (loudest 100 ms), so the game's mix stays put.
#   ignition.mp3   -> car/ignition.wav: key, starter, the catch at .45 s and a settle; faded out as EngineSynth fades in (drive_car, +1 s)
#   door_open.mp3  -> car/door_open.wav (handle, then the latch), door_close.mp3 -> car/door_close.wav (one solid thunk)
#   hood_open.mp3  -> car/hood_open.wav (lever pop, safety catch), hood_close.mp3 -> car/hood_close.wav (the slam)
#   brake.mp3      -> car/brake.wav: tyres crunching to a stop on snow, swelling; the halt at the end is cut (it never lines up)
#   roll_snow.mp3, roll_road.mp3, wind.mp3 -> car/<same>.wav: crossfaded seamless loops
#   honk.mp3       -> baked/honk_0.wav (one warm toot), crank.mp3 -> baked/crank_0.wav (five chugs, no start),
#   catch.mp3      -> baked/catch_0.wav (a second ignition take from the catch on), rattle_a/b/c -> baked/rattle_0..2.wav,
#   wiper.mp3      -> baked/wiper_0.wav. The baked/ ones replace bake_sfx.mjs's synth versions (removed there) and are written
#                     into baked/index.json, so run this again after a full `node bake_sfx.mjs`.
# The engine itself stays EngineSynth's baked six (Kevin's pick): ElevenLabs engine loops had no steady pitch to follow the revs.
# Run: python godot/tools/bake_eleven_sfx.py   (needs numpy, node and Edge or Chrome for tools/decode_mp3.mjs).
import json, os, subprocess, tempfile, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source', 'elevenlabs')
SFX = os.path.join(HERE, '..', 'assets', 'sfx')
TMP = tempfile.mkdtemp(prefix='el-sfx-')


def load(name):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, name + '.mp3'), wav, str(SR)], check=True, stdout=subprocess.DEVNULL)
    with wave.open(wav) as w:
        assert w.getframerate() == SR
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def cut(x, a, b, fade_in=.005, fade_out=.05):
    y = x[int(a * SR):int(b * SR)].copy()
    fi, fo = max(1, int(fade_in * SR)), max(1, int(fade_out * SR))
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    return y


def loop(x, a, b, xf=.5):
    """x[a..b) as a seamless loop: its first xf seconds blend in what follows b (equal power), so the end runs into the start."""
    s, L, X = int(a * SR), int((b - a) * SR), int(xf * SR)
    assert s + L + X <= len(x)
    y = x[s:s + L].copy()
    k = np.linspace(0, np.pi / 2, X)
    y[:X] = x[s + L:s + L + X] * np.cos(k) + x[s:s + X] * np.sin(k)
    return y


def top_db(x):
    n = int(SR * .1)
    k = len(x) // n
    return 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)).max() + 1e-12)


def save(rel, x, db, loud='top'):
    """Write x at `db`: the loudest 100 ms (one-shots) or the whole-file RMS (loops) of the sound it replaces."""
    x = x - x.mean()
    now = top_db(x) if loud == 'top' else 20 * np.log10(np.sqrt((x ** 2).mean()))
    x = x * 10 ** ((db - now) / 20)
    pk = np.abs(x).max()
    if pk > .95:   # a soft knee on the few peaks over, never a hard clip
        x = np.where(np.abs(x) > .8, np.sign(x) * (.8 + .15 * np.tanh((np.abs(x) - .8) / .15)), x)
    path = os.path.join(SFX, rel)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    print('%-22s %5.2f s  peak %.2f' % (rel, len(x) / SR, min(pk, .95)))


save('car/ignition.wav', cut(load('ignition'), .08, 2.2, .005, .9), -9.9)
save('car/door_open.wav', cut(load('door_open'), .08, 1.2, .005, .25), -18.3)
save('car/door_close.wav', cut(load('door_close'), .03, 1.0, .003, .3), -9.9)
save('car/hood_open.wav', cut(load('hood_open'), 0.0, 1.45, .002, .3), -15.4)
save('car/hood_close.wav', cut(load('hood_close'), 0.0, 1.0, .002, .35), -15.6)
save('car/brake.wav', cut(load('brake'), .05, 3.0, .06, .5), -14.3)
save('car/roll_snow.wav', loop(load('roll_snow'), .3, 5.2), -23.3, 'rms')
save('car/roll_road.wav', loop(load('roll_road'), .3, 5.2), -21.0, 'rms')
save('car/wind.wav', loop(load('wind'), .3, 5.2), -18.4, 'rms')

save('baked/honk_0.wav', cut(load('honk'), .37, 1.0, .003, .2), -36.0)
save('baked/crank_0.wav', cut(load('crank'), 0.0, 1.1, .003, .3), -40.0)
save('baked/catch_0.wav', cut(load('catch'), .55, 2.15, .005, .6), -36.0)
for i, (n, a) in enumerate((('rattle_a', 0.0), ('rattle_b', .05), ('rattle_c', .12))):
    save('baked/rattle_%d.wav' % i, cut(load(n), a, .6, .003, .15), -54.0)
save('baked/wiper_0.wav', cut(load('wiper'), .1, .8, .01, .15), -50.0)

idx_path = os.path.join(SFX, 'baked', 'index.json')
idx = json.load(open(idx_path, encoding='utf-8'))
idx.update({'honk': 1, 'crank': 1, 'catch': 1, 'rattle': 3, 'wiper': 1})
with open(idx_path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
for stale in ('wiper_1.wav', 'wiper_1.wav.import'):   # wiper went from 2 synth variants to 1 take
    p = os.path.join(SFX, 'baked', stale)
    if os.path.exists(p):
        os.remove(p)
print('baked into', os.path.abspath(SFX))
