# Cuts Codex's clips (sounds.py says what is in them) into single takes and loops, and levels them. It makes no sound of its own.
# Run: python godot/tools/pad_sounds/cut.py <dir of clips: <name>/*.wav> [out dir]   (needs numpy)
# Only the sounds with a folder there are cut; the rest stay as they are.
# Writes <name>_<i>.wav and loop_<name>.wav, 48 kHz mono, to assets/sfx/pads/. levels.json holds each sound's loudness (dBFS, the
# RMS of its loudest 100 ms), balanced by Codex against the game's other sounds; every take of a sound gets the same one.
import json
import sys
import wave
from pathlib import Path

import numpy as np

from sounds import ALL, AMBIENT, DROP, HITS, NOTES, SKIP, WHOLE

HERE = Path(__file__).resolve().parent
RATE = 48000
PEAK = .89


def db(x):
    return 20 * np.log10(x + 1e-9)


def loudness(x):
    n = min(RATE // 10, len(x))
    e = np.cumsum(np.r_[0., x * x])
    return db(np.sqrt((e[n:] - e[:-n]).max() / n))


def envelope(x, ms=5):
    n = RATE * ms // 1000
    return db(np.sqrt(np.mean(x[:len(x) // n * n].reshape(-1, n) ** 2, axis=1)))


def read(p):
    with wave.open(str(p)) as w:
        assert (w.getframerate(), w.getsampwidth()) == (RATE, 2), p
        return np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels()).mean(axis=1) / 32768


def faded(x, out=.2, into=.05):
    x, f, n = x.copy(), int(out * RATE), int(into * RATE)
    x[:n] *= np.linspace(0, 1, n)
    x[-f:] *= np.linspace(1, 0, f) ** 2
    return x


def takes(name, x):
    """The separate sounds in a clip, wherever they fell (the generator's timing drifts): split where it is quiet, faint strays dropped."""
    if name == 'fell_fall':   # one clip each, and it must run right up to the landing (felling.gd plays the crash there)
        e = envelope(x)
        end = (np.flatnonzero(e > e.max() - 12)[-1] + 1) * RATE // 200
        t = x[end - int(2.43 * RATE):end].copy()
        t[:RATE // 4] *= np.linspace(0, 1, RATE // 4)
        t[-RATE // 50:] *= np.linspace(1, 0, RATE // 50)
        return [t]
    if name in WHOLE:
        e = envelope(x, 50)
        if e.max() < -62:   # now and then a clip comes back silent
            return []
        if name in HITS:   # from the very hit, as the picture shows it, to where its echo is gone
            f = envelope(x)
            hit = max(0, np.flatnonzero(f > f.max() - 12)[0] * RATE // 200 - RATE // 200)
            on = np.flatnonzero(e > e.max() - 42)
            t = x[hit:(on[-1] + 2) * RATE // 20]
            return [faded(t, min(.6, len(t) / RATE / 3), .002)]
        on = np.flatnonzero(e > e.max() - 26)
        return [faded(x[max(0, on[0] - 2) * RATE // 20:(on[-1] + 6) * RATE // 20], 3 if name in ('geese', 'plow_far') else .2)]   # those go off into the distance
    e = envelope(x)
    on = np.flatnonzero(e > max(e.max() - 34, min(-64, e.max() - 14)) if name not in AMBIENT else e > np.sort(e)[-9] - 20)
    quiet = 1.0 if name in ('pour_drips', 'crust_crackle') or name == 'crystal_chime' else .1 if name == 'honk' else .55   # seconds; the first have rests inside one take, the toots come in pairs
    runs = np.split(on, np.flatnonzero(np.diff(on) * .005 > quiet) + 1)
    top = np.array([e[r].max() for r in runs])
    runs = [r for r, l in zip(runs, top) if l > np.median(top) - 14 and (len(r) > 3)]
    out = []
    for k, r in enumerate(runs):
        start = max(0, r[0] * RATE // 200 - RATE // 250)
        stop = (runs[k + 1][0] - 10) * RATE // 200 if k + 1 < len(runs) else len(x)
        tail = np.flatnonzero(e[r[0]:stop * 200 // RATE] > max(e[r].max() - 48, min(-72, e.max() - 20)))
        end = min(stop, (r[0] + tail[-1] + 4) * RATE // 200, start + int((ALL[name][1] + .4) * RATE))
        t = x[start:end].copy()
        fade = min(len(t) // 3, RATE // 20)
        t[:96] *= np.linspace(0, 1, 96)
        t[-fade:] *= np.linspace(1, 0, fade) ** 2
        out.append(t)
    return out


def looped(x):
    """The steady middle, its end faded over its start."""
    x, f = x[int(.8 * RATE):-int(.6 * RATE)], RATE // 2
    t = np.linspace(0, np.pi / 2, f)
    return np.r_[x[-f:] * np.cos(t) + x[:f] * np.sin(t), x[f:-f]]


def pitch(x):
    """The strongest partial between 400 and 2400 Hz."""
    n = 1 << 17
    s = abs(np.fft.rfft(x[RATE // 50:] * np.hanning(len(x) - RATE // 50), n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    s[(f < 400) | (f > 2400)] = 0
    return f[s.argmax()]


def scale(parts):
    """The music box's eleven notes: for each, the recorded note nearest to it, brought in tune (at most three semitones)."""
    have, out = [(pitch(p), p) for p in parts], []
    for want in NOTES:
        got, p = min(have, key=lambda h: abs(np.log2(h[0] / want)))
        if abs(np.log2(got / want)) * 12 <= 3:
            out.append(np.interp(np.arange(0, len(p) - 1, want / got), np.arange(len(p)), p))
    return out


def main(raw, out):
    levels = json.loads((HERE / 'levels.json').read_text('utf8')) if (HERE / 'levels.json').exists() else {}
    out.mkdir(parents=True, exist_ok=True)
    bad = []
    index = json.loads((out / 'index.json').read_text('utf8')) if (out / 'index.json').exists() else {}
    for name in [n for n in ALL if (raw / n).is_dir()]:
        clips = [read(p) for p in sorted((raw / name).glob('*.wav'))]
        loop = name.startswith('loop_')
        if not clips or loop and len(clips) > 1:
            bad.append(f'{name}: {len(clips)} clips')
            continue
        parts = [looped(clips[0])] if loop else [t for c in clips for t in takes(name, c)]
        if name.startswith('combo'):
            parts = scale(parts)
        parts = [p for i, p in enumerate(parts) if i not in DROP.get(name, ())]
        if name in SKIP:
            parts = [faded(p[int(SKIP[name] * RATE):], .2, .02) for p in parts]
        need = 1 if loop else ALL[name][0] if name.startswith('combo') else (ALL[name][0] + 1) // 2
        if len(parts) < need or min(loudness(p) for p in parts) < -78:
            bad.append(f'{name}: {len(parts)} good takes, want {ALL[name][0]}')
            continue
        if not name.startswith('combo'):
            parts = parts[:ALL[name][0] + 2]
        if min(len(p) for p in parts) < .03 * RATE:
            bad.append(f'{name}: a take under 0.03 s')
        if loop:
            e = envelope(parts[0], 500)
            if e.max() - e.min() > 14:
                bad.append(f'{name}: uneven, {e.max() - e.min():.0f} dB')
        for i, p in enumerate(parts):
            p = p * 10 ** ((levels.get(name, -26) - loudness(p)) / 20)
            if abs(p).max() > PEAK:
                p = PEAK * np.tanh(p / PEAK)
            file = f'{name}.wav' if loop else f'{name}{i}_0.wav' if name.startswith('combo') else f'{name}_{i}.wav'   # Sfx.combo asks for one note
            if not loop:
                index[file.rsplit('_', 1)[0]] = i + 1 if not name.startswith('combo') else 1
            with wave.open(str(out / file), 'wb') as w:
                w.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
                w.writeframes(np.rint(p * 32767).astype('<i2').tobytes())
    (out / 'index.json').write_text(json.dumps(index, indent=1) + '\n', 'utf8', newline='\n')
    print('\n'.join(bad) or 'OK: every sound')
    return not bad


if __name__ == '__main__':
    sys.exit(0 if main(Path(sys.argv[1]), Path(sys.argv[2]) if len(sys.argv) > 2 else HERE.parents[1] / 'assets' / 'sfx' / 'pads') else 1)
