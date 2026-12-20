# Bakes the tree-felling sounds from real recordings (Kevin, 2026-12-19: the generated ones all sounded fake) to mono 16-bit 44.1 kHz WAVs
# in godot/assets/sfx/baked/fell_<name>_<n>.wav, and lists them in baked/index.json. Every variant is its own moment of a recording: nothing
# is time-stretched, sped up or dulled, only cut, faded, cleared of rumble and levelled.
# Sources: freesound.org, all CC0 (the high-quality mp3 previews), in godot/assets/sfx/source/freesound/<name>_<sound id>.mp3:
#   fell_tree_axe_401730 (tomattka)                  an axe felling a tree, in the forest      -> hit
#   axe_chopping_753925 (xkeril)                     an axe into a big piece of wood, close    -> hit_deep, the blow in limbs
#   pine_fall_798282 (Walking.With.Microphones)      a ten-metre pine coming down              -> fall, crash
#   big_tree_fall_494071 (Kinoton)                   a big tree coming down                    -> crack, fall, crash
#   pine_branch_snap_538890 (AGFX)                   pine branches snapped                     -> limbs
#   trees_rubbing_683956 (itinerantmonk108)          trunks rubbing in the wind                -> creak
# Not used: two_axes_675974 (craigsmith; nothing in it above 8 kHz, so it sounds dull beside the others).
# The cut points come from each file's loudness (10 ms RMS). Run: python godot/tools/bake_fell_sfx.py   (needs numpy, node and Edge or
# Chrome for tools/decode_mp3.mjs). It ends with a self-check.
import json, os, subprocess, tempfile, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source', 'freesound')
BAKED = os.path.join(HERE, '..', 'assets', 'sfx', 'baked')
TMP = tempfile.mkdtemp(prefix='fell-sfx-')
CEIL = 10 ** (-1 / 20)   # -1 dBFS
FALL_S = 2.4             # s of falling before the landing: felling.gd's FALL_SOUND


def read_wav(path):
    with wave.open(path) as w:
        assert w.getframerate() == SR
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def load(name, hp=35):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, name + '.mp3'), wav, str(SR)], check=True, stdout=subprocess.DEVNULL)
    x = read_wav(wav)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * (1 - 1 / (1 + (f / hp) ** 4)), len(x))   # wind and handling rumble out


def top_db(x):
    n = int(SR * .1)
    k = max(1, len(x) // n)
    return 20 * np.log10(np.sqrt((x[:k * n].reshape(k, -1) ** 2).mean(1)).max() + 1e-12)


def onset(x, frac=.1):
    return int(np.argmax(np.abs(x) >= np.abs(x).max() * frac))


def cut(x, a, b, fade_in=.002, fade_out=.08):
    y = x[int(a * SR):int(b * SR)].copy()
    fi, fo = max(1, int(fade_in * SR)), max(1, int(fade_out * SR))
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    return y


def hit(x, t, length, fade_out=.08):
    """A blow that lands near t s, from 4 ms before it."""
    i = int((t - .03) * SR)
    a = (i + onset(x[i:i + int(.12 * SR)])) / SR - .004
    return cut(x, a, a + length, .002, fade_out)


def mix(*parts):
    """Sum of (samples, seconds in, gain)."""
    out = np.zeros(max(int(t * SR) + len(x) for x, t, _ in parts))
    for x, t, g in parts:
        out[int(t * SR):int(t * SR) + len(x)] += x * g
    return out


AXE, FALL = top_db(read_wav(os.path.join(BAKED, 'axe_0.wav'))), top_db(read_wav(os.path.join(BAKED, 'tree_fall_0.wav')))
COUNT = {}


def put(name, variants, db):
    COUNT[name] = len(variants)
    for i, x in enumerate(variants):
        want = db - top_db(x)
        gain = min(want, 20 * np.log10(CEIL / np.abs(x).max()))   # the peak wins, no squashing
        with wave.open(os.path.join(BAKED, 'fell_%s_%d.wav' % (name, i)), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 10 ** (gain / 20) * 32767).astype('<i2').tobytes())
        assert gain < 15, (name, i, gain)   # more than that and the recording's own hiss comes up
        print('fell_%-8s_%d %5.2f s  gain %+5.1f dB (wanted %+5.1f)' % (name, i, len(x) / SR, gain, want))


felling, chop, pine, big, snap = (load(n) for n in ('fell_tree_axe_401730', 'axe_chopping_753925', 'pine_fall_798282', 'big_tree_fall_494071', 'pine_branch_snap_538890'))
rub = load('trees_rubbing_683956', 200)
put('hit', [hit(felling, t, .44) for t in (2.94, 3.63, 4.28, 12.78, 13.73, 14.21, 14.68, 15.16)], AXE)
put('hit_deep', [hit(chop, t, .34) for t in (1.83, 3.42, 4.43, 7.97, 9.61, 10.82)], AXE)
put('creak', [cut(rub, a, b, .05, .15) for a, b in ((.68, 1.15), (1.18, 1.7), (3.25, 3.85), (4.25, 4.9))], AXE - 12)
put('crack', [cut(big, .62, 1.16, .003, .2), cut(big, 1.66, 2.14, .003, .2)], FALL)
P, B = 3.2 + onset(pine[int(3.2 * SR):int(3.45 * SR)], .5) / SR, 4.5 + onset(big[int(4.5 * SR):int(4.8 * SR)], .5) / SR   # the landings
print('landings: pine %.2f s, big tree %.2f s' % (P, B))
put('fall', [cut(pine, P - FALL_S, P + .03, .25, .03), cut(big, B - FALL_S, B + .03, .25, .03)], FALL - 4)
down = cut(big, B - .01, 6.8, .003, .6)
put('crash', [down, mix((down, 0, .8), (cut(pine, P - .01, P + 1.2, .003, .4), 0, .8))], FALL + 2)
put('limbs', [mix((hit(chop, c, .34), 0, 1), (hit(snap, s, .9, .3), .015, .7)) for c, s in ((.27, 1.24), (5.87, 9.83), (7.02, 17.61), (11.75, 23.38))], AXE)

idx_path = os.path.join(BAKED, 'index.json')
idx = {k: v for k, v in json.load(open(idx_path, encoding='utf-8')).items() if not k.startswith('fell_')}
idx.update({'fell_' + k: v for k, v in COUNT.items()})
with open(idx_path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')

# self-check: blows and the landing start at once, and the fall is as long as the game's
for name, n in COUNT.items():
    for i in range(n):
        x = read_wav(os.path.join(BAKED, 'fell_%s_%d.wav' % (name, i)))
        assert np.abs(x).max() <= CEIL + 1e-3 and abs(x[-1]) < 1e-2, (name, i)
        if name in ('hit', 'hit_deep', 'limbs', 'crash'):
            assert onset(x) / SR <= .02, (name, i, onset(x) / SR)
        if name == 'fall':
            assert abs(len(x) / SR - FALL_S - .03) < .002, (name, i, len(x) / SR)
print('self-check passed: %d files' % sum(COUNT.values()))
