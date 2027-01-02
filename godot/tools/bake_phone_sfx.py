# The cabin phone's ring (story_phone.gd): a hammer running between two brass bells, made here from nothing but sine waves.
# Writes godot/assets/sfx/baked/phone_ring_0.wav and lists it in baked/index.json.
# Run: python godot/tools/bake_phone_sfx.py (needs numpy), then import.
from pathlib import Path
import json
import wave
import numpy as np

OUT = Path(__file__).resolve().parent.parent / 'assets' / 'sfx' / 'baked'
RATE = 44100
RING, TAIL, HITS = 1.7, 1.1, 21   # s of hammering, s it rings on, strikes a second
PARTIALS = ((1.0, 1.0, .55), (2.41, .42, .30), (2.76, .25, .22), (4.1, .16, .12), (5.4, .07, .07))   # of a small bell: height, loudness, s it lasts
rng = np.random.default_rng(5)
out = np.zeros(int((RING + TAIL) * RATE))
for i in range(int(RING * HITS)):
    base = (1180., 1405.)[i % 2]
    at = int((i / HITS + rng.uniform(-.002, .002) + .003) * RATE)
    t = np.arange(len(out) - at) / RATE
    hit = sum(a * np.exp(-t / d) * np.sin(2 * np.pi * base * f * t + rng.uniform(0, 6.28)) for f, a, d in PARTIALS)
    out[at:] += hit * (1 - np.exp(-t / .0008)) * rng.uniform(.85, 1.0)
spec = np.fft.rfft(out)
f = np.fft.rfftfreq(len(out), 1 / RATE)
out = np.fft.irfft(spec / np.sqrt(1 + (f / 5200) ** 4), len(out))   # in a wooden box, across a room
out[-4410:] *= np.linspace(1, 0, 4410)
out *= .5 / abs(out).max()
with wave.open(str(OUT / 'phone_ring_0.wav'), 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes((out * 32767).astype('<i2').tobytes())
idx = OUT / 'index.json'
text = idx.read_text('utf8')
d = json.loads(text)
d['phone_ring'] = 1
idx.write_text(json.dumps(d, indent=1) + ('\n' if text.endswith('\n') else ''), 'utf8', newline='\n')
