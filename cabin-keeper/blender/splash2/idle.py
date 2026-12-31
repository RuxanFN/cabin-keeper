"""python idle.py [sheet.png]: godot/assets/splash/idle.bin, the 4 s that go round while the menu loads, after the tap and before the dive
(boot.gd HOLD). Made from globe.bin's own frames, so run it after pack.py. The film goes from its frame HOLD - 1 into idle 0, and from
the end of any PERIOD back into its frame HOLD. The snow and the steam always move forward: before a clip runs out it melts into its
start. Biscuit is a layer of her own that sways to and fro and blinks once."""
import io, os, struct, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
D = os.path.dirname(os.path.abspath(__file__)) + '/../../../godot/assets/splash/'
N, HOLD, LAST = 120, 76, 86       # LAST: the camera starts to move after it
PERIOD, STEAM = 24, 60            # frames a clip advances: the globe's, the steam's
f = open(D + 'globe.bin', 'rb'); assert f.read(4) == b'KCSP'
n, = struct.unpack('<I', f.read(4)); size = struct.unpack('<%dI' % n, f.read(4 * n)); at = f.tell()
def src(i): return np.asarray(Image.open(io.BytesIO(raw[i])), np.float32)
raw = {}
for i, s in enumerate(size): raw[i] = f.read(s)
SRC = {i: src(i) for i in range(HOLD - STEAM, LAST + 1)}
def clip(k, period):
    p = k % period; m = LAST - HOLD + 1
    if p >= m: return SRC[HOLD - period + p]
    w = (p + 1) / (m + 1); w = w * w * (3 - 2 * w)
    return SRC[HOLD + p] * (1 - w) + SRC[HOLD - period + p] * w
# her: output frame, film frame. Back through her blink (67 to 71), forward again; at 52 she steps over the blink
A = ((0, 76), (12, 86), (40, 57), (52, 65)); B = ((44, 72), (72, 86), (100, 72), (120, 76))
def pose(keys, k):
    k = min(max(k, keys[0][0]), keys[-1][0])
    for (a, u), (b, v) in zip(keys, keys[1:]):
        if k <= b: t = (k - a) / (b - a); return u + (v - u) * t * t * (3 - 2 * t)
def between(x): i = int(x); r = x - i; return SRC[i] if r < .02 else SRC[i] * (1 - r) + SRC[i + 1] * r
def her(k):
    w = min(max((k - 44) / 8, 0), 1)
    return between(pose(A, k)) if w == 0 else between(pose(B, k)) if w == 1 else between(pose(A, k)) * (1 - w) + between(pose(B, k)) * w
W = SRC[HOLD].shape[1]; x = np.arange(W) / W; step = lambda a, b: np.clip((x - a) / (b - a), 0, 1)[None, :, None].astype(np.float32)
CAT, MUG = 1 - step(.368, .382), step(.872, .885)
def make(k):
    a = clip(k, PERIOD); a = a * (1 - CAT) + her(k) * CAT; a = a * (1 - MUG) + clip(k, STEAM) * MUG
    im = Image.fromarray(np.clip(a + .5, 0, 255).astype(np.uint8)); b = io.BytesIO(); im.save(b, 'JPEG', quality=92, subsampling=0, optimize=True); return b.getvalue()
if __name__ == '__main__':
    with ThreadPoolExecutor(6) as ex: J = list(ex.map(make, range(N)))
    open(D + 'idle.bin', 'wb').write(b'KCSP' + struct.pack('<I', N) + struct.pack('<%dI' % N, *map(len, J)) + b''.join(J)); print(N, 'frames', round(os.path.getsize(D + 'idle.bin') / 1e6, 1), 'MB')
    g = [np.asarray(Image.open(io.BytesIO(j)).resize((640, 360)), float) for j in [raw[HOLD - 2], raw[HOLD - 1]] + J + J[:2]]
    d = [np.abs(a - b).mean() for a, b in zip(g, g[1:])]; print('change a frame: film %.2f, into it %.2f, round %.2f, worst inside %.2f at %d' % (d[0], d[1], d[N + 1], max(d[2:N + 1]), int(np.argmax(d[2:N + 1]))))
    if len(sys.argv) > 1:
        S = Image.new('RGB', (6 * 480, 5 * 270))
        for q in range(30): S.paste(Image.open(io.BytesIO(J[q * 4])).resize((480, 270)), (q % 6 * 480, q // 6 * 270))
        S.save(sys.argv[1])
