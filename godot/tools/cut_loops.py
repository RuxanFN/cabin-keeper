# Cuts the car's, the boat's, the little plane's and the carnival organ's loops, and the car's horn, from Astra's recordings (Codex's Sound generator; Kevin, 2026-12-28) in assets/sfx/source/astra/.
# Only cut, looped, cleared of rumble too deep to hear and levelled: it makes no sound of its own. Writes assets/sfx/<loop>.wav.
# Run: python godot/tools/cut_loops.py   (needs numpy). It ends with a check of every seam.
# wagon_idle is a four-cylinder engine turning 750 times a minute, wagon_cruise and wagon_high about 1650 (EngineSynth.WAGON_RPM).
import wave
from pathlib import Path

import numpy as np

SFX = Path(__file__).resolve().parents[1] / 'assets' / 'sfx'
FADE = .4
# recording: (loop, from s, to s, high-pass Hz, level dBFS RMS[, low-pass Hz])
LOOPS = {
    'car_four_idle': ('car/wagon_idle', 1.5, 6.5, 32, -14.0),
    'car_four_mid': ('car/wagon_cruise', 6.5, 11.9, 32, -14.0),
    'car_four_high': ('car/wagon_high', 2.5, 7.9, 32, -14.0),
    'car_roll_snow': ('car/roll_snow', 2.0, 12.0, 45, -23.3),
    'car_roll_road': ('car/roll_road', 2.0, 13.0, 45, -23.0),
    'wind_forest': ('pads/loop_wind', 1.0, 15.0, 45, -22.0, 1800),   # the night's wind bed; above that it ticked
    'sled_hush': ('pads/loop_icing', 0.0, 10.0, 200, -23.0, 1000),   # the icing bag, played at about half speed (cocoa_pads.gd)
    'plane': ('guitar/plane', 2.0, 10.0, 45, -14.0),
    'fair_organ': ('fair/organ', 7.42, 39.36, 45, -17.0),   # 28 bars of its waltz: the tune comes round where it began
    'boat_idle': ('car/boat_idle', 2.0, 11.0, 60, -17.0),
    'boat_run': ('car/boat_run', 4.0, 11.5, 60, -16.0),
    'car_wind': ('car/wind', 1.0, 13.0, 45, -20.0),
}

for src, (name, a, b, hp, db, *lp) in LOOPS.items():
    with wave.open(str(SFX / 'source' / 'astra' / f'{src}.wav')) as w:
        r = w.getframerate()
        assert w.getsampwidth() == 2, src
        x = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels()).mean(axis=1) / 32768
    f = np.fft.rfftfreq(len(x), 1 / r)
    x = np.fft.irfft(np.fft.rfft(x) * (1 - 1 / (1 + (f / hp) ** 4)) / (1 + (f / lp[0]) ** 4 if lp else 1), len(x))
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
    with wave.open(str(SFX / f'{name}.wav'), 'wb') as w:
        w.setparams((1, 2, r, 0, 'NONE', 'not compressed'))
        w.writeframes(np.rint(y * 32767).astype('<i2').tobytes())
    e = [20 * np.log10(np.sqrt(np.mean(c ** 2))) for c in np.array_split(y, len(y) // (r // 4))]
    print(f'{name:13} {len(y) / r:.2f} s  peak {abs(y).max():.2f}  seam match {like:.2f}  even within {max(e) - min(e):.1f} dB')

# The horn: its attack, then what repeats from 1 s to the end of the file while H is held (car_trip.gd HORN_LOOP), and its letting go.
with wave.open(str(SFX / 'source' / 'astra' / 'car_horn.wav')) as w:
    r = w.getframerate()
    x = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels()).mean(axis=1) / 32768
x = x[int(.52 * r):] * 10 ** (-12 / 20) / np.sqrt(np.mean(x[r:4 * r] ** 2))
m = int(.25 * r)
head = x[r - m:r]
at = max(range(int(2.9 * r), int(3.1 * r)), key=lambda k: np.dot(head, x[k:k + m]))
t = np.linspace(0, 1, m)
for name, y in (('horn', np.r_[x[:at], x[at:at + m] * (1 - t) + head * t]), ('horn_end', x[int(4.745 * r):int(5.6 * r)].copy())):
    f = r // 200
    y[:f] *= np.linspace(0, 1, f)
    if name == 'horn_end':
        y[-r // 5:] *= np.linspace(1, 0, r // 5)
    assert abs(y).max() < .95, f'{name} clips'
    with wave.open(str(SFX / 'car' / f'{name}.wav'), 'wb') as w:
        w.setparams((1, 2, r, 0, 'NONE', 'not compressed'))
        w.writeframes(np.rint(y * 32767).astype('<i2').tobytes())
print(f'horn          {(at + m) / r:.2f} s, seam match {np.dot(head, x[at:at + m]) / np.linalg.norm(head) / np.linalg.norm(x[at:at + m]):.2f}')
