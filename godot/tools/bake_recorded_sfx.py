# Bakes the sounds cut from Christian's recordings (godot/assets/sfx/source/) to mono 16-bit 44.1 kHz WAVs, full
# bandwidth so they stay clear (only the axe and the tree fall are softened, see soften):
#   car_driving.mp3   -> car/engine.wav: a steady cruising stretch (4.8-8.4 s), crossfaded into a seamless loop the game pitches with the revs
#   car_idle.mp3      -> car/idle.wav: 12 s of steady idle, looped, under the engine at a standstill (drive_car crossfades the two by rpm)
#   hood_open.mp3     -> car/hood_open.wav (latch and lift), hood_close.mp3 -> car/hood_close.wav (the slam)
#   car_ignition.mp3  -> car/ignition.wav: the key, the starter and the catch, faded out as the engine loop fades in
#   car_door.mp3      -> car/door_open.wav (handle and latch) and car/door_close.wav (the shut)
#   car_brake.mp3     -> car/brake.wav: the soft stop, from where it swells in
#   axe_chop.mp3      -> baked/axe_0.wav: one axe blow (log chopping and felling a pine), softened and quiet
#   shovel.mp3        -> baked/shovel_rec_0..2.wav: its three scoops, one per dig
#   tree_fall.mp3     -> baked/tree_fall_0.wav (softened, quiet): from 1.65 s before the crash, so the crash lands as the pine hits the snow
#                        (chopping.gd: .5 s creak + 1.15 s fall after the last blow)
#   waterfall.mp3     -> baked/waterfall_loop.wav: Maplewood Falls (falls_spray.gd): 24 s of the steady roar, looped, its hiss rolled off so it sits
#                        under the music and the wind (freesound community, pixabay.com: freesound_community-waterfall-26589)
# The baked/ ones are added to baked/index.json (a full `node bake_sfx.mjs` rewrites it: run this again after).
# Run: python godot/tools/bake_recorded_sfx.py   (needs numpy, node and Edge or Chrome for tools/decode_mp3.mjs).
# The cut points come from each file's loudness (20-50 ms RMS); re-check them if a source recording is replaced.
import json, os, subprocess, tempfile, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source')
SFX = os.path.join(HERE, '..', 'assets', 'sfx')
TMP = tempfile.mkdtemp(prefix='rec-sfx-')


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


def loop(x, a, b, xf=.4):
    """x[a..b) as a seamless loop: its first xf seconds blend in what follows b, so the end runs straight into the start."""
    s, L, X = int(a * SR), int((b - a) * SR), int(xf * SR)
    y = x[s:s + L].copy()
    k = np.linspace(0, 1, X)
    y[:X] = x[s + L:s + L + X] * (1 - k) + x[s:s + X] * k
    return y


def soften(x, hz):
    """Christian: the wood sounds were loud and harsh. A gentle two-pole low-pass rounds the crack off, and a soft knee
    squeezes the loudest peaks so the hit is fuller but no longer stabs."""
    a = np.exp(-2 * np.pi * hz / SR)
    for _ in range(2):
        y = np.empty_like(x); s = x[0]
        for i, v in enumerate(x):
            s = (1 - a) * v + a * s; y[i] = s
        x = y
    pk = np.abs(x).max() + 1e-9
    return np.tanh(1.6 * x / pk) / np.tanh(1.6)


def save(rel, x, peak):
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * peak
    path = os.path.join(SFX, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


save('car/engine.wav', loop(load('car_driving'), 4.8, 8.4), .6)
save('car/idle.wav', loop(load('car_idle'), 1.0, 13.0, .5), .5)
save('car/hood_open.wav', cut(load('hood_open'), 0.0, 1.4, .002, .4), .7)
save('car/hood_close.wav', cut(load('hood_close'), 0.0, 1.0, .002, .35), .8)
save('car/ignition.wav', cut(load('car_ignition'), 0.0, 2.2, .005, .5), .75)
door = load('car_door')
save('car/door_open.wav', cut(door, .25, 1.4, .005, .25), .7)
save('car/door_close.wav', cut(door, 4.7, 5.6, .005, .25), .85)
save('car/brake.wav', cut(load('car_brake'), 1.2, 5.0, .06, .6), .7)

save('baked/axe_0.wav', soften(cut(load('axe_chop'), .04, 1.6, .006, .4), 4500), .42)   # quieter, the crack's edge taken off
sh = load('shovel')
for i, (a, b) in enumerate(((.40, 1.05), (1.56, 2.30), (2.92, 3.70))):
    save('baked/shovel_rec_%d.wav' % i, cut(sh, a, b, .005, .15), .7)
save('baked/tree_fall_0.wav', soften(cut(load('tree_fall'), 2.9, 7.6, .05, .8), 3800), .45)   # quieter and rounder

wf = load('waterfall')
F = np.fft.rfft(wf); hz = np.fft.rfftfreq(len(wf), 1 / SR)
wf = np.fft.irfft(F * (hz / np.hypot(hz, 45)) / (1 + (hz / 2600) ** 2) ** .5, len(wf))   # no rumble below 45 Hz, 6 dB an octave off above 2.6 kHz
s0, L, X = int(2 * SR), 24 * SR, 3 * SR; k = np.linspace(0, np.pi / 2, X); roar = wf[s0:s0 + L].copy()   # equal power: two stretches of noise, blended straight, dip in the middle
roar[:X] = wf[s0 + L:s0 + L + X] * np.cos(k) + wf[s0:s0 + X] * np.sin(k)
save('baked/waterfall_loop.wav', roar, .6)

idx_path = os.path.join(SFX, 'baked', 'index.json')
idx = json.load(open(idx_path, encoding='utf-8'))
idx.update({'axe': 1, 'shovel_rec': 3, 'tree_fall': 1})
with open(idx_path, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
print('baked into', os.path.abspath(SFX))
