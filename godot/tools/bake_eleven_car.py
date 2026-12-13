# Bakes Kevin's ElevenLabs picks (2026-12-13, Sound Effects v3, flow "Cabin Keeper car sounds") to mono 16-bit 44.1 kHz WAVs:
#   eleven_eng_idle/low/mid/high.mp3 -> car/eng_<rpm>.wav: seamless rev loops for EngineSynth (RPM there must match LOOP_RPM)
#   eleven_trunk_open.mp3 / eleven_trunk_close.mp3 -> car/trunk_open.wav / car/trunk_close.wav (car_trunk.gd)
# Run: python godot/tools/bake_eleven_car.py   (needs numpy, node and Edge or Chrome for tools/decode_mp3.mjs).
import os, subprocess, tempfile, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source')
CAR = os.path.join(HERE, '..', 'assets', 'sfx', 'car')
TMP = tempfile.mkdtemp(prefix='eleven-car-')
# shortcut: nominal revs, not measured (the takes have no clean firing pitch); retune if a tier sounds off-pitch in a drive
LOOP_RPM = {'idle': 800, 'low': 1800, 'mid': 3000, 'high': 4600}


def load(name):
    wav = os.path.join(TMP, name + '.wav')
    subprocess.run(['node', os.path.join(HERE, 'decode_mp3.mjs'), os.path.join(SRC, name + '.mp3'), wav, str(SR)], check=True, stdout=subprocess.DEVNULL)
    with wave.open(wav) as w:
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float) / 32768


def loop(x, xf=.3):
    """x as a seamless loop: its last xf seconds are blended into its start (the mp3's edges are dropped first)."""
    x = x[int(.05 * SR):-int(.05 * SR)]
    X = int(xf * SR)
    k = np.linspace(0, 1, X)
    y = x[:-X].copy()
    y[:X] = x[-X:] * (1 - k) + x[:X] * k
    return y


def cut(x, fade_out=.15):
    i = np.flatnonzero(np.abs(x) > .01)
    x = x[max(0, i[0] - int(.005 * SR)):].copy() if len(i) else x   # start on the sound, not the mp3's lead-in
    fo = int(fade_out * SR)
    x[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    return x


def save(name, x, peak=None):
    x = x - x.mean()
    if peak:
        x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(os.path.join(CAR, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


for tier, rpm in LOOP_RPM.items():
    y = loop(load('eleven_eng_' + tier))
    save('eng_%d.wav' % rpm, y / (np.sqrt((y ** 2).mean()) + 1e-9) * .08)   # same loudness each, so the crossfade stays level
save('trunk_open.wav', cut(load('eleven_trunk_open')), .7)
save('trunk_close.wav', cut(load('eleven_trunk_close')), .8)
print('baked into', os.path.abspath(CAR))
