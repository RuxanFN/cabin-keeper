# Bakes every footstep from Christian's recordings (godot/assets/sfx/source/steps_*.mp3), one surface each, to mono 16-bit
# 32 kHz one-shots in baked/ (Sfx.step picks one at random and jitters its pitch and level):
#   steps_wood.mp3     -> step_in (the inn's and shops' boards), step_boards (porch decks, a touch lower), step_dock (lower, duller)
#   steps_snow.mp3     -> step_out (snow), step_deep (the same boots wading: slower, lower, muffled)
#   steps_sidewalk.mp3 -> step_walk (sidewalks, kerbs, squares)      steps_road.mp3 -> step_road (the crunchy road)
#   steps_carpet.mp3   -> step_carpet (rugs, carpet)                 steps_tile.mp3 -> step_tile (tile and lino floors)
# Each recording is cleaned (Christian: "remove the background noise/static, less harsh"): the rumble below 70 Hz goes, a
# spectral gate takes out the hiss floor between the steps, a gentle two-pole low-pass rounds the harsh top, a soft knee
# squeezes the stabbing peaks, then it is cut at each footfall and every cut levelled to the surface's peak.
# Run: python godot/tools/bake_surface_steps.py   (needs numpy, node and Edge or Chrome for tools/decode_mp3.mjs).
# Adds the names to baked/index.json (a full `node bake_sfx.mjs` rewrites it: run this again after).
import glob, json, os, subprocess, tempfile, wave
import numpy as np

SR = 32000
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source')
OUT = os.path.join(HERE, '..', 'assets', 'sfx', 'baked')
TMP = tempfile.mkdtemp(prefix='steps-')
N = 6   # variants a surface (fewer if the recording has fewer clean steps)


def load(name):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, name + '.mp3'), wav, str(SR)], check=True, stdout=subprocess.DEVNULL)
    with wave.open(wav) as w:
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def onepole(x, hz):
    a = np.exp(-2 * np.pi * hz / SR); y = np.empty_like(x); s = x[0]
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y


def lp(x, hz):
    return onepole(onepole(x, hz), hz)


def denoise(x, over=2.0, floor=0.06):
    """Spectral gate: each bin's noise is its 15th-percentile level over the recording (the quiet between steps); bins
    near that are pulled down to `floor`, the steps themselves stay. The gain is smoothed so the gate does not warble."""
    n, hop = 1024, 256
    win = np.hanning(n)
    pad = np.concatenate([np.zeros(n), x, np.zeros(n)])
    frames = np.array([pad[i:i + n] * win for i in range(0, len(pad) - n, hop)])
    S = np.fft.rfft(frames, axis=1)
    mag = np.abs(S)
    noise = np.percentile(mag, 15, axis=0)
    g = np.clip(1 - (over * noise / (mag + 1e-9)) ** 2, 0, 1) ** 0.5
    g = np.maximum(g, floor)
    for i in range(1, len(g)):   # fast attack, slow release
        g[i] = np.maximum(g[i], g[i - 1] * 0.7)
    y = np.fft.irfft(S * g, n, axis=1) * win
    out = np.zeros(len(pad))
    for k, i in enumerate(range(0, len(pad) - n, hop)):
        out[i:i + n] += y[k]
    return out[n:n + len(x)] / (np.sum(win ** 2) / hop)


def knee(x, at=0.5):
    """Peaks above `at` of the loudest are squeezed (tanh), so the heel strike is full but never stabs."""
    pk = np.abs(x).max() + 1e-9
    t = at * pk
    m = np.abs(x) > t
    y = x.copy()
    y[m] = np.sign(x[m]) * (t + (pk - t) * np.tanh((np.abs(x[m]) - t) / (pk - t)))
    return y


def clean(x, top):
    x = x - lp(x, 70)            # rumble and handling thump
    x = denoise(x)
    return knee(lp(x, top))


def steps(x):
    """Cuts at each footfall: 10 ms RMS rises past 20% of the way from the floor to the loudest; from 20 ms before it
    to the next one (at most .5 s), faded out. Returns the clips, loudest-but-not-outlier first."""
    h = int(.01 * SR)
    r = np.sqrt(np.convolve(x * x, np.ones(h) / h, 'same'))
    lo, hi = np.percentile(r, 10), r.max()
    up = r > lo + (hi - lo) * 0.2
    on = []
    for i in np.flatnonzero(up[1:] & ~up[:-1]):
        if not on or i - on[-1] > .25 * SR:
            on.append(i)
    clips = []
    for k, i in enumerate(on):
        a = max(0, i - int(.02 * SR))
        b = min(len(x), on[k + 1] - int(.03 * SR) if k + 1 < len(on) else len(x), i + int(.5 * SR))
        y = x[a:b].copy()
        tail = np.flatnonzero(np.abs(y) > np.abs(y).max() * 0.03)   # trim the quiet after the step
        y = y[:min(len(y), tail[-1] + int(.03 * SR))]
        fi, fo = int(.004 * SR), min(len(y) // 3, int(.06 * SR))
        y[:fi] *= np.linspace(0, 1, fi)
        y[-fo:] *= np.linspace(1, 0, fo) ** 1.5
        if len(y) > .08 * SR:
            clips.append(y)
    pk = np.array([np.abs(c).max() for c in clips])
    med = np.median(pk)
    order = sorted(range(len(clips)), key=lambda j: abs(np.log(pk[j] / med)))   # the most typical steps, no odd stomp or scuff
    return [clips[j] for j in order]


def stretch(x, rate):
    """Plays x at `rate` (below 1: slower, lower)."""
    return np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)


def level(x, peak):
    return x * (peak / max(np.abs(x).max(), 1e-6))


def save(name, xs):
    for i, x in enumerate(xs):
        with wave.open(os.path.join(OUT, '%s_%d.wav' % (name, i)), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    return {name: len(xs)}


# surface: (recording, low-pass Hz) - darker where the recording was harshest
cut = {}
for s, top in {'wood': 4200, 'snow': 5200, 'sidewalk': 3800, 'road': 4500, 'carpet': 3200, 'tile': 4000}.items():
    cut[s] = steps(clean(load('steps_' + s), top))[:N]
    print('%-8s %d steps' % (s, len(cut[s])))

for f in glob.glob(os.path.join(OUT, 'step_*.wav')):   # a surface with fewer variants than before leaves no stale ones
    if os.path.basename(f).rsplit('_', 1)[0] in ('step_in', 'step_boards', 'step_dock', 'step_out', 'step_deep', 'step_walk', 'step_road', 'step_carpet', 'step_tile'):
        os.remove(f)
idx = {}
# levels sit with the rest of the game's sfx (the old steps peaked ~.06-.07); carpet is the softest, the road the crunchiest
idx.update(save('step_in', [level(c, .07) for c in cut['wood']]))
idx.update(save('step_boards', [level(stretch(c, .94), .075) for c in cut['wood']]))
idx.update(save('step_dock', [level(lp(stretch(c, .86), 2600), .08) for c in cut['wood']]))
idx.update(save('step_out', [level(c, .07) for c in cut['snow']]))
idx.update(save('step_deep', [level(lp(stretch(c, .84), 2600), .09) for c in cut['snow']]))
idx.update(save('step_walk', [level(c, .065) for c in cut['sidewalk']]))
idx.update(save('step_road', [level(c, .07) for c in cut['road']]))
idx.update(save('step_carpet', [level(c, .055) for c in cut['carpet']]))
idx.update(save('step_tile', [level(c, .065) for c in cut['tile']]))
p = os.path.join(OUT, 'index.json')
full = json.load(open(p, encoding='utf-8')); full.update(idx)
with open(p, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(full, indent=1) + '\n')
print('baked', idx, 'into', os.path.abspath(OUT))
