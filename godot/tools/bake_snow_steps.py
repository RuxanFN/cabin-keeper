# NOT USED since 2026-12-21: bake_walk_steps.py makes every footstep now. Running this puts the old ones back.
# Bakes the keeper's snow footsteps from real recordings: Kenney "Impact Sounds" (CC0, kenney.nl), footstep_snow_000..004,
# kept in godot/assets/sfx/source/ as kenney_footstep_snow_00N.ogg. Writes mono 16-bit 32 kHz like the other baked steps:
#   step_out_0..4: each recording as it is, trimmed and levelled to the other outdoor steps (peak ~.07)
#   step_deep_0..4: the same boots wading: slowed (lower and longer), the top rolled off, a touch louder
# Replaces the synthesised 1.0 crunch (bake_sfx.mjs no longer bakes step_out/step_deep). Blender decodes the ogg:
#   blender -b --factory-startup --python godot/tools/bake_snow_steps.py
# Adds both to baked/index.json (a full `node bake_sfx.mjs` rewrites it: run this again after).
import json, os, wave
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source')
OUT = os.path.join(HERE, '..', 'assets', 'sfx', 'baked')
SR = 32000


def load(i):
    s = aud.Sound.file(os.path.join(SRC, 'kenney_footstep_snow_%03d.ogg' % i)).resample(SR, True).rechannel(1)
    x = np.asarray(s.data(), dtype=np.float64).reshape(-1)
    on = np.flatnonzero(np.abs(x) > np.abs(x).max() * 0.02)   # trim the silence round the step
    x = x[max(0, on[0] - 64):on[-1] + 320]
    fade = min(len(x), int(SR * 0.02))
    x[-fade:] *= np.linspace(1, 0, fade)
    return x


def level(x, peak):
    return x * (peak / max(np.abs(x).max(), 1e-6))


def deep(x):
    y = np.interp(np.arange(0, len(x) - 1, 0.84), np.arange(len(x)), x)   # slower: lower and longer
    a = np.exp(-2 * np.pi * 2600 / SR)   # one-pole low-pass: the snow muffles the crunch
    for i in range(1, len(y)):
        y[i] = (1 - a) * y[i] + a * y[i - 1]
    return y


def save(name, x):
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


N = 5
for i in range(N):
    x = load(i)
    save('step_out_%d' % i, level(x, 0.07))
    save('step_deep_%d' % i, level(deep(x), 0.09))
p = os.path.join(OUT, 'index.json')
idx = json.load(open(p, encoding='utf-8')); idx.update({'step_out': N, 'step_deep': N})
with open(p, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
print('baked snow steps into', os.path.abspath(OUT))
