# What the keeper's grandson and granddaughter share (sculpt_grandson.py, sculpt_granddaughter.py): the jeans and wheat work
# boots they have always worn, and a hip-length coat. Looking down in first person you see only the legs (KeeperBody), cut
# from the model at the coat's hem, so nothing of theirs may hang below HEM.
from clay import *
HEM = .3920
CREAM, SHADE, BRASS = 0xF3E8D0, 0xD2C09C, 0xD6A548
JEAN, JDARK, JLIGHT, THREAD = 0x4F6480, 0x33445C, 0x7E92AC, 0xD9A24C

def denim(x, y, z):   # worn pale down the front of the thighs and at the knees, darker behind
    u = np.abs(x) - LX; f = ss(-y, -.02, .05)
    c = mix(paint(len(x), JEAN), JDARK, .45 * ss(noise(x, y, z, 42), -.1, 1) + .25 * (1 - f))
    c = mix(c, JLIGHT, f * np.exp(-(u / .034) ** 2) * (.34 * bump(z, .335, .060) + .42 * bump(z, .238, .030)))
    side = (u > 0) & (z > .172); c = mix(c, JDARK, .55 * side * bump(y, .0120, .0022))
    return mix(c, THREAD, .85 * side * (np.abs(y - .0165) < .0012) * (np.sin(z * 620) > -.2))   # the outseam, stitched in gold
def jeans(w=.90):
    d = trousers(denim, rs=(.0555, .0545, .0530, .0555, .0580), w=w)
    turn = lambda x, y, z: np.hypot(np.hypot(np.abs(x) - LX, (y - .010) / 1.17) - .0560, (z - .1560) / 2.0) - .0088 - .0010 * np.sin(leg_a(x, y) * 3 + 1)
    P(turn, lambda x, y, z: mix(lumpy(JLIGHT, 0x5E7490, .4, 60)(x, y, z), THREAD, .9 * (np.abs(z - .1660) < .0016) * (np.sin(leg_a(x, y) * 46) > -.3)), (-.16, .16, -.10, .11, .12, .20), .002)   # turned up once, stitched in gold
    return d
def workboots(lace):   # wheat nubuck on a gum sole
    boots(lumpy(0xBE8A4E, 0x8F6232, .42, 40), lumpy(0xE6D3AC, 0xBFA678, .4, 60), 0x6E4722, lace=lace, eye=BRASS)
def pine_pin(d0, x, z):   # the inn's own brass pine, pinned on
    y = front(d0, x, z) - .0030
    for i, (w, dz) in enumerate(((.0150, 0), (.0118, .0095), (.0080, .0185))):
        P(lambda X, Y, Z, w=w, dz=dz: smax(smax(np.abs(X - x) - w * np.clip(1 - (Z - z - dz) / .0140, 0, 1), z + dz - Z, .001), np.abs(Y - y + .0004 * dz / .01) - .0028, .0015), 0x4E8A5C, (x - .02, x + .02, y - .02, y + .02, z - .01, z + .04), .0006)
    rod((x, y, z - .0050), (x, y, z + .001), .0024, BRASS, k=.0005); blob((x, y - .0002, z + .0335), (.0030, .0030, .0030), BRASS, .0005)
