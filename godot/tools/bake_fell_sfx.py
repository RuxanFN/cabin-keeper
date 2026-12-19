# Bakes the tree-felling sounds (Kevin, 2026-12-19) from ElevenLabs Sound Effects v3 mp3s in godot/assets/sfx/source/elevenlabs/ to
# mono 16-bit 44.1 kHz WAVs in godot/assets/sfx/baked/fell_<name>_<n>.wav, and lists them in baked/index.json.
# Two takes (a, b) were generated per sound with the same prompt (all "No music, no voices, no birds."; duration setting in brackets).
# Both takes of each sound are kept and used; the take was never picked by ear (nobody has listened): the levels, onsets and the
# low-end of each were checked by numbers. Variants beyond two takes are the same take played 7-10% faster or slower.
#   fell_hit_a/b.mp3    [0.5 s] close-mic single axe strike biting into a thick standing pine trunk: tight solid heavy thwock, deep woody body, short fibrous crunch, dry
#   fell_deep_a/b.mp3   [0.8 s] axe strike into a deep notch of a nearly cut pine trunk: lower, hollower thock, trunk resonating, fibres cracking, dry
#   fell_pull_a/b.mp3   [0.5 s] axe blade wrenched free of wood: short squeak and scrape of wood fibres, quiet, dry
#   fell_crack_a/b.mp3  [1.2 s] last wood giving way in a huge pine trunk: one loud splitting crack at the start, then smaller snaps, dry, close
#   fell_groan_a/b.mp3  [3 s]   big pine starting to lean and fall: deep wood groaning and creaking, building, fibres popping, then air rushing
#                               through the branches, louder and louder, ends before it lands. Only take b is used (earlier build-up), its
#                               first 1.15 s are time-stretched 2.1x (WSOLA, so the pitch stays) to the 2.4 s the game's fall needs.
#   fell_crash_a/b.mp3  [3.5 s] whole pine landing in deep snow: deep heavy thump at the start, branches snapping and whooshing, snow pattering and settling, muffled
#   fell_snow_a/b.mp3   [1.2 s] clumps of snow sliding off pine branches into soft snow: a few soft muffled flumps, light and quiet
#   fell_limbs_a/b.mp3  [1.3 s] axe chop stripping the boughs off a felled pine: sharp hit at the start, branches breaking and rustling into soft snow, dry
# Levels (loudest 100 ms) are relative to baked/axe_0.wav and baked/tree_fall_0.wav; nothing goes over -1 dBFS (where a sharp crack or
# crash would, it is turned down to -1 dBFS instead, so it ends up quieter than asked; the run prints wanted vs got).
# Run: python godot/tools/bake_fell_sfx.py   (needs numpy, node and Edge or Chrome for tools/decode_mp3.mjs). It ends with a self-check.
import json, os, subprocess, tempfile, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source', 'elevenlabs')
BAKED = os.path.join(HERE, '..', 'assets', 'sfx', 'baked')
TMP = tempfile.mkdtemp(prefix='fell-sfx-')
CEIL = 10 ** (-1 / 20)   # -1 dBFS


def read_wav(path):
    with wave.open(path) as w:
        assert w.getframerate() == SR
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def load(name):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, 'fell_' + name + '.mp3'), wav, str(SR)], check=True, stdout=subprocess.DEVNULL)
    return read_wav(wav)


def top_db(x):
    n = int(SR * .1)
    k = len(x) // n
    return 20 * np.log10(np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1)).max() + 1e-12)


def onset(x, frac=.1):
    return int(np.argmax(np.abs(x) >= np.abs(x).max() * frac))


def speed(x, f):
    """Play x f times faster (pitch and length change together)."""
    return np.interp(np.arange(0, len(x) - 1, f), np.arange(len(x)), x)


def lowpass(x, fc):
    X = np.fft.rfft(x)
    X *= 1 / (1 + (np.fft.rfftfreq(len(x), 1 / SR) / fc) ** 4)   # gentle 4th-order roll-off, no ringing
    return np.fft.irfft(X, len(x))


def stretch(x, ratio, win=2048):
    """WSOLA time stretch: x ratio times longer, pitch unchanged. Noisy wood and air only, so a plain overlap-add is enough."""
    hs, ha = win // 2, win // 2 / ratio
    w = np.hanning(win)
    out = np.zeros(int(len(x) * ratio) + win)
    norm = np.zeros_like(out)
    prev = 0
    for i in range(int((len(out) - win) / hs)):
        c = int(i * ha)
        best = c
        if i:   # pick the offset (+-512) whose start best continues the previous grain's natural continuation
            ref = x[prev + hs:prev + hs + win] if prev + hs + win <= len(x) else None
            if ref is not None:
                cand = range(max(0, c - 512), min(len(x) - win, c + 512))
                best = max(cand, key=lambda s: float(np.dot(x[s:s + win], ref)))
        if best + win > len(x):
            break
        out[i * hs:i * hs + win] += x[best:best + win] * w
        norm[i * hs:i * hs + win] += w
        prev = best
    return out / np.maximum(norm, 1e-3)


def shape(x, length, lead=.005, fade_in=.001, fade_out=.06, lp=9000):
    """Start `lead` s before the impact, cut to `length` s (None: to the end), low-pass, fades."""
    x = x[max(0, onset(x, .08) - int(lead * SR)):]
    if length:
        x = x[:int(length * SR)]
    x = lowpass(x - x.mean(), lp).copy()
    fi, fo = max(1, int(fade_in * SR)), max(1, int(fade_out * SR))
    x[:fi] *= np.linspace(0, 1, fi)
    x[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    return x


AXE, FALL = top_db(read_wav(os.path.join(BAKED, 'axe_0.wav'))), top_db(read_wav(os.path.join(BAKED, 'tree_fall_0.wav')))
OUT = {}   # file name -> (samples, level limits for the self-check)


def put(name, variants, db):
    for i, x in enumerate(variants):
        want = 10 ** ((db - top_db(x)) / 20)
        pk = np.abs(x).max() * want
        x = x * min(want, CEIL / np.abs(x).max())   # sharp cracks cannot reach their loudness target under -1 dBFS: the peak wins, no squashing
        path = os.path.join(BAKED, 'fell_%s_%d.wav' % (name, i))
        with wave.open(path, 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
        print('fell_%-10s_%d %5.2f s  peak %.2f  loud100ms %.1f dB (wanted %.1f)' % (name, i, len(x) / SR, np.abs(x).max(), top_db(x), db))


hit_a, hit_b, deep_a, deep_b = load('hit_a'), load('hit_b'), load('deep_a'), load('deep_b')
put('hit', [shape(hit_a, .5), shape(hit_b, .5), shape(speed(hit_a, 1.07), .5), shape(speed(hit_b, .93), .55)], AXE)
put('hit_deep', [shape(deep_a, .8, fade_out=.15), shape(deep_b, .8, fade_out=.15), shape(speed(deep_a, .92), .85, fade_out=.15)], AXE)
put('pull', [shape(load('pull_a'), .38, lead=.0, fade_out=.1), shape(load('pull_b'), .38, lead=.0, fade_out=.1)], AXE - 12)
put('crack', [shape(load('crack_a'), 1.1, fade_out=.3), shape(load('crack_b'), 1.1, fade_out=.3)], FALL + 2)
g = load('groan_b')[:int(1.15 * SR)]
g = lowpass(stretch(g, 2.4 / 1.15), 8000)[:int(2.4 * SR)]
g = g - g.mean()
g[-int(.06 * SR):] *= np.linspace(1, 0, int(.06 * SR))   # cut at the loudest point with a 60 ms fade
g[:int(.05 * SR)] *= np.linspace(0, 1, int(.05 * SR))
put('groan', [g], FALL - 3)
put('crash', [shape(load('crash_b'), None, lead=.003, fade_out=.5, lp=8000), shape(load('crash_a'), 3.3, lead=.003, fade_out=.5, lp=8000)], FALL + 2)
snow_a, snow_b = load('snow_a'), load('snow_b')
put('snow', [shape(snow_a, 1.15, fade_out=.2, lp=8000), shape(snow_b, 1.1, fade_out=.2, lp=8000), shape(speed(snow_a, .9), 1.15, fade_out=.2, lp=8000)], AXE - 14)
put('limbs', [shape(load('limbs_a'), 1.2, fade_out=.25), shape(load('limbs_b'), 1.2, fade_out=.25)], AXE)

COUNT = {'hit': 4, 'hit_deep': 3, 'pull': 2, 'crack': 2, 'groan': 1, 'crash': 2, 'snow': 3, 'limbs': 2}
idx_path = os.path.join(BAKED, 'index.json')
idx = json.load(open(idx_path, encoding='utf-8'))
idx.update({'fell_' + k: v for k, v in COUNT.items()})
with open(idx_path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')

# self-check: name -> (max length s, max onset s)
LIMITS = {'hit': (.6, .01), 'hit_deep': (.9, .01), 'pull': (.4, 1), 'crack': (1.2, .01), 'groan': (2.4, 3), 'crash': (3.5, .02), 'snow': (1.2, 1), 'limbs': (1.3, .01)}
for name, n in COUNT.items():
    for i in range(n):
        p = os.path.join(BAKED, 'fell_%s_%d.wav' % (name, i))
        assert os.path.exists(p), p
        with wave.open(p) as w:
            assert (w.getnchannels(), w.getsampwidth(), w.getframerate()) == (1, 2, SR), p
            x = np.frombuffer(w.readframes(w.getnframes()), '<i2') / 32768
        mx_len, mx_on = LIMITS[name]
        assert len(x) / SR <= mx_len + 1e-9, (p, len(x) / SR)
        assert np.abs(x).max() <= CEIL + 1e-3, (p, np.abs(x).max())
        assert onset(x) / SR <= mx_on, (p, onset(x) / SR)
        if name == 'groan':
            assert len(x) == int(2.4 * SR) and abs(x[-1]) < 1e-3
            assert np.argmax(np.abs(x[:len(x) // 10 * 10].reshape(-1, len(x) // 10)).max(1)) >= 8, 'groan must swell to the end'
assert all('fell_' + k in json.load(open(idx_path)) for k in COUNT)
print('self-check passed: %d files in %s' % (sum(COUNT.values()), os.path.abspath(BAKED)))
