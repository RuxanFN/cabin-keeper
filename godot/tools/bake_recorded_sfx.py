# Bakes the keeper's car sounds to mono 16-bit 32 kHz WAVs in godot/assets/sfx/car/, cut from Christian's recordings in
# godot/assets/sfx/source/:
#   car_drive.mp3     -> engine.wav: a steady cruising stretch, crossfaded into a seamless loop the game pitches with the revs
#   car_ignition.mp3  -> ignition.wav: the key, the starter and the catch, faded out as the engine loop fades in
#   car_door.mp3      -> door_open.wav (handle and latch) and door_close.wav (the shut)
#   car_brake.mp3     -> brake.wav: the soft stop, from where it swells in
# Run: python godot/tools/bake_car_sfx.py   (needs numpy, node and Edge or Chrome for tools/decode_mp3.mjs).
# The cut points come from each file's loudness (50 ms RMS); re-check them if a source recording is replaced.
import os, subprocess, tempfile, wave
import numpy as np

SR = 32000
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source')
OUT = os.path.join(HERE, '..', 'assets', 'sfx', 'car')
TMP = tempfile.mkdtemp(prefix='car-sfx-')


def load(name):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, name + '.mp3'), wav], check=True, stdout=subprocess.DEVNULL)
    with wave.open(wav) as w:
        assert w.getframerate() == SR
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def lowpass(x, hz):
    a = np.exp(-2 * np.pi * hz / SR); y = np.empty_like(x); s = x[0]
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y


def cut(x, a, b, fade_in=.01, fade_out=.05):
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


def save(name, x, peak):
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


save('engine.wav', lowpass(loop(load('car_drive'), 9.6, 12.6), 2400), .6)   # the steadiest cruise, the hiss softened
save('ignition.wav', cut(load('car_ignition'), 0.0, 2.2, .005, .5), .7)
door = load('car_door')
save('door_open.wav', cut(door, .25, 1.4, .005, .25), .6)
save('door_close.wav', cut(door, 4.7, 5.6, .005, .25), .75)
save('brake.wav', cut(load('car_brake'), 1.2, 5.0, .06, .6), .6)
print('baked into', os.path.abspath(OUT))
