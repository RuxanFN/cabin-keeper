# Everybody's babble when they talk (scripts/talk_type.gd): cuts Codex's recordings, one per person (cast.py), into 26 short syllables,
# a to z. It makes no sound of its own: it cuts, evens the pitch where a voice drifted, fades the ends and levels.
# Run: python godot/tools/pad_sounds/voices.py <dir with <slug>.wav>   (needs numpy)
# Writes assets/sfx/voices/<slug>.wav, the syllables end to end (Sfx.SYLLABLE seconds each), and index.json: name -> [file, speed, m or f].
import json
import sys
import wave
from pathlib import Path

import numpy as np

from cast import CAST, G, M, NUDGE, SAME, rows, slug
from cut import HERE, PEAK, RATE, db, envelope, read

LONG = .12      # s, the longest syllable: they are played 1.2 to 1.5 times as fast
LEVEL = -24     # dBFS RMS, every syllable the same
IMPORT = '[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]\n\ncompress/mode=0\n'   # uncompressed: Sfx.say cuts it


def syllables(x):
    """Every syllable of the nonsense: from the dip before each swell of the voice."""
    x = x[int(rows()[1]['start'] * RATE) - RATE // 5:]
    e = np.convolve(envelope(x), np.ones(5) / 5, 'same')
    tops = [k for k in range(8, len(e) - 20) if e[k] == e[k - 8:k + 9].max() and e[k] > e.max() - 16]
    out = []
    for k in tops:
        lo = k - 16 + int(np.argmin(e[max(0, k - 16):k + 1])) if k >= 16 else 0
        at = lo * RATE // 200
        out.append(x[at:at + int(LONG * 1.5 * RATE)].copy())
    return [t for t in out if len(t) == int(LONG * 1.5 * RATE)]


TRY = 70 * 2 ** (np.arange(0, 32) / 12)   # Hz, 70 to 420 in semitones


def pitch(t):
    """Its pitch in Hz, 0 if it has none: the note whose overtones are there and the gaps between them are not."""
    t = t[RATE // 50:int(.2 * RATE)]
    if len(t) < RATE // 25:
        return 0
    f = np.sqrt(np.abs(np.fft.rfft(t * np.hanning(len(t)), 1 << 16)))
    h = np.arange(1, 9)[:, None]
    near = lambda k: np.max([f[np.rint(k * TRY * m * 65536 / RATE).astype(int)] for m in (.98, .99, 1, 1.01, 1.02)], 0)
    score = (near(h) - near(h - .5)).mean(0) / f[:6000].max()
    return float(TRY[score.argmax()]) if score.max() > .12 else 0


def bright(t):
    """Where the vowel sits: low for oo and oh, high for ee."""
    f = np.abs(np.fft.rfft(t[RATE // 40:])) ** 2
    hz = np.fft.rfftfreq(len(t) - RATE // 40, 1 / RATE)
    k = (hz > 250) & (hz < 3200)
    return float((f[k] * hz[k]).sum() / f[k].sum())


def bank(x):
    """(their 26 syllables, how many there were to pick from, their pitch in Hz): the ones nearest their usual pitch."""
    said = [(t, pitch(t)) for t in syllables(x)]
    said = [(t, p) for t, p in said if p]
    if len(said) < 26:
        return None, len(said), 0
    mid = float(np.median([p for _, p in said]))
    keep = sorted(range(len(said)), key=lambda i: abs(np.log2(said[i][1] / mid)))[:26]
    by = sorted(keep, key=lambda i: bright(said[i][0]))
    letters = dict(zip('uowaeyi', (by[1], by[4], by[0], by[13], by[20], by[22], by[25])))
    rest = iter(sorted(set(keep) - set(letters.values())))
    out = np.zeros((26, int(LONG * RATE)))
    for i in range(26):
        t, p = said[letters.get(chr(97 + i)) if chr(97 + i) in letters else next(rest)]
        by = float(np.clip(mid / p, .85, 1.18))
        t = np.interp(np.arange(0, len(t) - 1, by), np.arange(len(t)), t)[:out.shape[1]].copy()
        t[:96] *= np.linspace(0, 1, 96)
        t[-RATE // 80:] *= np.linspace(1, 0, RATE // 80)
        t *= 10 ** ((LEVEL - db(np.sqrt(np.mean(t * t)))) / 20)
        out[i, :len(t)] = PEAK * np.tanh(t / PEAK)
    return out.ravel(), len(said), mid


def main(raw):
    out = HERE.parents[1] / 'assets' / 'sfx' / 'voices'
    out.mkdir(exist_ok=True)
    bad = []
    index = json.loads((out / 'index.json').read_text('utf8')) if (out / 'index.json').exists() else {}   # those not recorded this time stay
    for name, (_, speed, _) in CAST.items():
        p = raw / f'{slug(name)}.wav'
        if not p.exists():
            if name not in index:
                bad.append(f'{name}: no recording')
            continue
        x, n, hz = bank(read(p))
        if x is None:
            bad.append(f'{name}: only {n} syllables with a pitch')
            continue
        print(f'{name}: {n} syllables, {hz:.0f} Hz')
        index[name] = [slug(name), round(speed * NUDGE.get(name, 1), 3), 'm' if speed in (M, G) else 'f']
        with wave.open(str(out / f'{slug(name)}.wav'), 'wb') as w:
            w.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
            w.writeframes(np.rint(x * 32767).astype('<i2').tobytes())
        i = out / f'{slug(name)}.wav.import'
        if not i.exists():
            i.write_text(IMPORT, 'utf8', newline='\n')
    index.update({k: index[v] for k, v in SAME.items() if v in index})
    (out / 'index.json').write_text(json.dumps(index, indent=1, ensure_ascii=False) + '\n', 'utf8', newline='\n')
    print('\n'.join(bad) or 'OK: every voice')
    return not bad


if __name__ == '__main__':
    sys.exit(0 if main(Path(sys.argv[1])) else 1)
