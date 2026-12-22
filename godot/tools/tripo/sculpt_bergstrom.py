# Mr. Bergström, "Definitely not a yeti" (data/story_data.gd): a very big man in a snow-white parka, white hair and beard
# that will not stay inside it, a small pale blue scarf, very large fluffy boots.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xDFC8AC, 0xD8806A
SNOW, SHADE, FURD, ICE, IDARK, HORN = 0xF1EFE9, 0xCFCFD2, 0xBFC3CB, 0xA9C6DC, 0x7396B4, 0x8A6A48
def shag(x, y, z, a=.0080): return clumps(np.arctan2(x, -y), z, a)
fur = lambda x, y, z: mix(mix(paint(len(x), SNOW), FURD, .50 * ss(-clumps(np.arctan2(x, -y), z, 1), -.25, .25)), 0xFFFFFF, .3 * ss(noise(x, y, z, 60), 0, 1))
H = Head(SKIN, WARM, 0xE9E7E2, jaw=(.1050, .0930, .0810), nose=(.0235, .0230, .0180), mouth=(.7800, .0200, 6), bw=.0130, brows=((.0150, .8765), (.0370, .8835), (.0640, .8740)))
G = Hair(0xEDEBE6, 0xBDBDC2, 0xFFFFFF, seed=77); combed(H, G, line=(.922, .912, .892, .878, .772), thick=.0210)
beard(H, G, chin=(.0800, .0560, .0560), cz=.7330, full=.0085, tache=1.5, n=12, gap=.80)
on = H.on
for i, a in enumerate((-62, -40, -20, 2, 24, 46, 66)): G.lock([on(a * .5, 88, .004), on(a * .95, 64, .021), on(a * 1.12, 43 - 4 * (i % 2), .024), on(a * 1.24, 33 - 4 * (i % 3), .014)], [.0180, .0260, .0215, .0060], .62, groove=.16, n=3)   # it sticks up and out
for s in (1, -1):
    for z0, r in ((22, .0210), (-4, .0240), (-26, .0200)): G.lock([on(s * 74, z0 + 8, .002), on(s * 84, z0 - 2, .018), on(s * 88, z0 - 14, .024)], [r * .8, r, .0045], .65, groove=.15, n=3)

BODY = [(.300, .1720, .1450, .002), (.380, .1690, .1420, 0), (.430, .1660, .1400, -.003), (.500, .1610, .1350, -.004), (.580, .1510, .1230, -.003), (.635, .1370, .1060, 0), (.685, .1020, .0790, .004), (.720, .0620, .0580, .006), (.750, .0420, .0440, .008)]
cloth = lumpy(SNOW, SHADE, .50, 45)
C = coat(BODY, cloth, rs=(.0720, .0690, .0660, .0640, .0670, .0650), hem=.3150, folds=.0025, flap=.0200)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0120 - shag(x, y, z, .0110), np.abs(z - .3220 - .0050 * np.sin(np.arctan2(x, -y) * 9)) - .0190, .012), fur, (-.22, .22, -.19, .19, .28, .36), .003)
P(lambda x, y, z: smax(smax(np.abs(x - .0200) - .0170 - clumps(z * 22, x * 3, .0050), np.abs(loft(x, y, z, BODY) - .0060) - .0080, .006), np.abs(z - .5000) - .1750, .008), fur, (-.01, .055, -.19, -.05, .31, .69), .003)   # the fur down its front edge
for s in (1, -1): pouch(C, s * .0900, .4100, .0360, .0320, cloth)
for z in (.5750, .4950, .4150): y0 = front(C, -.030, z) - .0050; rod((-.0560, y0 + .002, z), (-.0160, y0 - .001, z + .002), .0068, HORN, k=.001); rod((-.0560, y0 + .002, z), (.0060, y0 - .002, z), .0024, IDARK, k=.001)
ring(.3360, .0590, .0200, fur, long=1.5, rib=0); furcollar(fur, r=.0700, w=.0300, z0=.7120); hood(cloth, fur, w=.0230)
yarn = lumpy(ICE, IDARK, .35, 60); scarf_tail(C, -.0560, lambda x, y, z: mix(yarn(x, y, z), SNOW, 1.0 * (np.abs(z - .5650) < .0060)), z1=.5400, w=.0230, sway=-.006)
hands(fur, bumps=lambda u, y, z: clumps(np.arctan2(y, z - .66), u, .0060))
trousers(lumpy(0xE6E4DE, 0xB9BAC0, .45, 42), rs=(.0620, .0600, .0590, .0620, .0640), w=1.08)
# boots like haystacks: the family's big feet, in fur down to the sole
P(lambda x, y, z: smax(smax(foot(x, y, z) - .0125 - clumps(np.arctan2(np.abs(x) - FX, -y - .02), z, .0120), .020 - z, .004), z - .172, .012), lambda x, y, z: mix(paint(len(x), SNOW), FURD, .55 * ss(-clumps(np.arctan2(np.abs(x) - FX, -y - .02), z, 1), -.25, .25)), (-.21, .21, -.18, .12, .01, .19), .003)
P(lambda x, y, z: smax(foot(x, y, z) - .0120, np.abs(z - .0130) - .0110, .004), lumpy(0x8A7A66, 0x5E5142, .4, 60), (-.21, .21, -.18, .12, -.01, .03), .001)
build()
