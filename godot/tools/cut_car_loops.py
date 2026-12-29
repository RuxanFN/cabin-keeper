# Cuts the car's driving loops from Astra's recordings (Codex's Sound generator; Kevin, 2026-12-28) in assets/sfx/source/astra/.
# Only cut, looped, cleared of rumble too deep to hear and levelled: it makes no sound of its own. Writes assets/sfx/car/.
# Run: python godot/tools/cut_car_loops.py   (needs numpy). It ends with a check of every seam.
# wagon_idle is a four-cylinder engine turning 750 times a minute, wagon_cruise and wagon_high about 1650 (EngineSynth.WAGON_RPM).
import wave
from pathlib import Path

import numpy as np

SFX = Path(__file__).resolve().parents[1] / 'assets' / 'sfx'
FADE = .4
# recording: (loop, from s, to s, high-pass Hz, level dBFS RMS)
LOOPS = {
    'four_idle': ('wagon_idle', 1.5, 6.5, 32, -14.0),
    'four_mid': ('wagon_cruise', 6.5, 11.9, 32, -14.0),
    'four_high': ('wagon_high', 2.5, 7.9, 32, -14.0),
    'roll_snow': ('roll_snow', 2.0, 12.0, 45, -23.3),
    'roll_road': ('roll_road', 2.0, 13.0, 45, -23.0),
    'wind': ('wind', 1.0, 13.0, 45, -20.0),
}

for src, (name, a, b, hp, db) in LOOPS.items():
    with wave.open(str(SFX / 'source' / 'astra' / f'car_{src}.wav')) as w:
        r = w.getframerate()
        assert w.getsampwidth() == 2, src
        x = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels()).mean(axis=1) / 32768
    f = np.fft.rfftfreq(len(x), 1 / r)
    x = np.fft.irfft(np.fft.rfft(x) * (1 - 1 / (1 + (f / hp) ** 4)), len(x))
    i, n, m = int(a * r), int((b - a) * r), int(FADE * r)
    head = x[i:i + m]
    # The end is faded over the start where the two waves line up best (within 80 ms), so the hum does not dip at the seam.
    at = max(range(i + n - m - int(.08 * r), i + n - m), key=lambda k: np.dot(head, x[k:k + m]) / np.linalg.norm(x[k:k + m]))
    tail, t = x[at:at + m], np.linspace(0, 1, m)
    like = np.dot(head, tail) / np.linalg.norm(head) / np.linalg.norm(tail)
    y = np.r_[(tail * (1 - t) + head * t) / np.sqrt((1 - t) ** 2 + t ** 2 + 2 * like * t * (1 - t)), x[i + m:at]]
    y *= 10 ** (db / 20) / np.sqrt(np.mean(y ** 2))
    assert abs(y).max() < .95, f'{name} clips'
    assert abs(y[0] - y[-1]) < 4 * abs(np.diff(y)).max(), f'{name} clicks at the seam'
    with wave.open(str(SFX / 'car' / f'{name}.wav'), 'wb') as w:
        w.setparams((1, 2, r, 0, 'NONE', 'not compressed'))
        w.writeframes(np.rint(y * 32767).astype('<i2').tobytes())
    e = [20 * np.log10(np.sqrt(np.mean(c ** 2))) for c in np.array_split(y, len(y) // (r // 4))]
    print(f'{name:13} {len(y) / r:.2f} s  peak {abs(y).max():.2f}  seam match {like:.2f}  even within {max(e) - min(e):.1f} dB')
