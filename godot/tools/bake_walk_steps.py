# Cuts every footstep from Christian's recordings (2026-12-21; water 2026-12-24), kept in assets/sfx/source/: walk_snow.mp3
# (dragon-studio-footsteps-in-the-snow-499652), walk_wood.mp3 (soundreality-footsteps-walking-boots-parquet-1-420135) and
# walk_road.mp3 (freeeverythingxx-walking-on-concrete-268453), walk_water.mp3 (alex_jauk-walking-in-water-148426). Writes mono 16-bit 32 kHz like the other baked sounds:
#   step_out, step_deep          snow; deep is slower, lower and duller
#   step_in, step_boards, step_dock   wood; the porch and the dock a little lower and hollower than the floorboards
#   step_road, step_walk         concrete; the road a little duller than the sidewalk
#   step_water                   wading: his recording as it is, only cut to single splashes
#   land_<kind>                  coming down from a jump, one for every step_<kind>: two of its steps together
# Sync: the game starts the sound as the boot lands, so each clip starts on its impact (snow: just before its first
# full crunch). Soft: the sharp clicks are squeezed and the top rolled off; every clip of a kind is as loud as the next.
#   blender -b --factory-startup --python godot/tools/bake_walk_steps.py      (Blender decodes the mp3)
# Adds them to baked/index.json (a full `node bake_sfx.mjs` rewrites it: run this again after).
import json, os, wave
import aud
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'assets', 'sfx', 'source')
OUT = os.path.join(HERE, '..', 'assets', 'sfx', 'baked')
SR = 32000
# where the steps are, in seconds (near each one's loudest moment)
SNOW = [3.98, 4.45, 6.28, 6.97, 7.62, 8.48, 9.33, 10.18, 10.90]
WOOD = [0.33, 1.08, 2.63, 3.34, 4.09, 4.81, 5.52, 6.27, 6.96, 7.67, 8.40, 9.12, 9.88, 10.61, 11.36, 12.06]
ROAD = [1.60, 2.07, 2.51, 3.00, 3.54, 4.20, 4.84, 5.56]

WATER = [1.10, 3.58, 4.12, 5.24, 6.10, 7.06, 8.46, 9.66, 10.88]


def load(k):
    s = aud.Sound.file(os.path.join(SRC, 'walk_%s.mp3' % k)).resample(SR, True).rechannel(1)
    return np.asarray(s.data(), dtype=np.float64).reshape(-1)


def env(x, ms):
    n = int(SR * ms / 1000)
    return np.sqrt(np.convolve(x * x, np.ones(n) / n, 'same'))


def filt(x, lo, hi):   # gentle 12 dB/octave rolls either side, no phase shift, so the impact stays where it is
    f = np.fft.rfftfreq(len(x) * 2, 1 / SR)
    g = 1 / np.sqrt(1 + (f / hi) ** 4) * (f / lo) ** 2 / np.sqrt(1 + (f / lo) ** 4)
    return np.fft.irfft(np.fft.rfft(x, len(x) * 2) * g)[:len(x)]


def squeeze(x, over):   # clicks far above the body come down to a little above it
    e = env(x, 4); body = env(x, 90).max()
    return x * np.where(e > body * over, (body * over / np.maximum(e, 1e-9)) ** .75, 1)


def hard(x, t, secs):   # wood and concrete: from the heel's first rise
    a = int((t - .14) * SR); w = x[a:int((t + .06) * SR)]
    e = env(w, 2); on = int(np.flatnonzero(e > e.max() * .16)[0])
    return x[a + on - 64:a + on - 64 + int(secs * SR)].copy()


def soft(x, t, secs, r, lo, hi, over):   # snow, cleaned up (r slows it): 15 ms before the first real crunch of the fullest 80 ms round t
    a = int((t - .15) * SR); e = env(x[a:int((t + .15) * SR)], 80)
    c = a + int(e.argmax()) - int(.05 * SR)
    y = squeeze(filt(slow(x[c:c + int((secs + .25) * SR)], r), lo, hi), over)
    e = env(y[:int((secs - .1) * SR)], 5); on = int(np.flatnonzero(e > e.max() * .5)[0])
    on = max(0, on - int(.015 * SR))
    return y[on:on + int(secs * SR)].copy()


def shape(x, attack, hold):   # in fast, then away before the next boot lands (a walk is a step every .3 s or so)
    t = np.arange(len(x)) / SR
    x *= np.minimum(1, t / attack) * np.where(t < hold, 1, np.exp(-(t - hold) / .07))
    n = int(.03 * SR); x[-n:] *= np.linspace(1, 0, n)
    return x


def slow(x, r):
    return np.interp(np.arange(0, len(x) - 1, r), np.arange(len(x)), x)


def loud(x):   # how loud it sounds: the fullest 60 ms, the ear's 300 Hz to 6 kHz counting most
    return env(filt(x, 300, 6000), 60).max()


def save(name, clips, level):
    for i, x in enumerate(clips):
        x = x * level / loud(x)
        assert np.abs(x).max() < .5, name
        with wave.open(os.path.join(OUT, '%s_%d.wav' % (name, i)), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 32767).astype('<i2').tobytes())
    idx[name] = len(clips)


p = os.path.join(OUT, 'index.json')
idx = json.load(open(p, encoding='utf-8'))
snow, wood, road, water = load('snow'), load('wood'), load('road'), load('water')
wd = [hard(wood, t, .36) for t in WOOD]
rd = [hard(road, t, .34) for t in ROAD]
save('step_out', [shape(soft(snow, t, .36, 1, 110, 4200, 1.5), .008, .15) for t in SNOW], .015)
save('step_deep', [shape(soft(snow, t, .44, .82, 80, 2300, 1.4), .012, .2) for t in SNOW], .017)
save('step_in', [shape(squeeze(filt(x, 70, 2600), 1.5), .002, .14) for x in wd[:8]], .0085)
save('step_boards', [shape(squeeze(filt(slow(x, .9), 60, 2100), 1.5), .002, .15) for x in wd[8:12]], .011)
save('step_dock', [shape(squeeze(filt(slow(x, .82), 60, 1800), 1.5), .002, .16) for x in wd[12:]], .011)
save('step_road', [shape(squeeze(filt(x, 90, 3000), 1.5), .002, .14) for x in rd], .011)
save('step_walk', [shape(squeeze(filt(x, 90, 4200), 1.5), .002, .14) for x in rd], .010)
def both(a, b, gap):   # two boots down a moment apart: a landing
    n = int(gap * SR); y = np.zeros(max(len(a), len(b) + n)); y[:len(a)] += a; y[n:n + len(b)] += b
    return y


def land(kind, clips, level):   # both boots of the ground it lands on, slower and heavier
    save('land_' + kind, [both(clips[0], clips[1], .03), both(clips[2], clips[3], .038)], level)


heavy = lambda r, hi, k: [shape(squeeze(filt(slow(x, r), 60, hi), 1.5), .002, .15) for x in k[2:6]]
snowy = lambda r, hi: [shape(soft(snow, t, .42, r, 80, hi, 1.4), .008, .18) for t in SNOW[1:5]]
wet = [shape(soft(water, t, .52, 1, 40, 14000, 9), .006, .3) for t in WATER]   # shortcut: no filter to speak of, he asked for his sounds unchanged
save('step_water', wet, .015)
land('in', heavy(.88, 2200, wd), .014)
land('boards', heavy(.8, 1900, wd), .017)
land('dock', heavy(.74, 1700, wd), .017)
land('road', heavy(.88, 2700, rd), .017)
land('walk', heavy(.88, 3600, rd), .016)
land('out', snowy(.88, 3000), .021)
land('deep', snowy(.74, 2000), .023)
land('water', wet[4:8], .024)
with open(p, 'w', encoding='utf-8', newline='\n') as f:
    f.write(json.dumps(idx, indent=1) + '\n')
print('baked walking steps into', os.path.abspath(OUT))
