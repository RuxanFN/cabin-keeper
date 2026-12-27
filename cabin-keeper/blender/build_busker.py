"""
What the old man who plays guitar in the square's bandstand sits on and sets down (town_busker.gd):
  busker_stool.glb   a three-legged stool with a patchwork cushion, its top .36 m up; always there
  busker_case.glb    his guitar case, open, a few coins on the lining; there while he is

  blender.exe -b --factory-startup --python build_busker.py [-- --out <dir>] [--preview <prefix> --only stool,case]
Metres; each stands on z 0 with its middle on the origin, the front facing -Y.
"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_shop import *
from clay_music import ACOUSTIC
V = lambda n: {n: ((.7, -1.2, .95), (0, 0, .2))}

T = Shop('BuskerStool')
@T.piece('stool', 1, 3600, (0, 0, 0, 0), vox=.0026)   # its own box below: a block's hull is never under .45 m, and he sat in the air
def _(c):
    oak = grain(0x9A6638, 0x6A4224, 0, 60, .5)
    for k in range(3):
        a = k * tau / 3 + pi / 2; c.rod((.10 * math.cos(a), .10 * math.sin(a), .285), (.185 * math.cos(a), .185 * math.sin(a), .022), .024, 0x7A4A2A, .019)
        b = a + tau / 3; c.rod((.150 * math.cos(a), .150 * math.sin(a), .13), (.150 * math.cos(b), .150 * math.sin(b), .13), .012, 0x8A5A34)
    c.cyl((0, 0, .270), .185, .040, oak, .012)
    PATCH = (0xB4442E, 0xE0B050, 0x4F7A78, 0xE8DCC0)
    def cloth(x, y, z): i = (np.floor((x + 5) / .092) + 2 * np.floor((y + 5) / .092)).astype(int) % 4; e = np.minimum(np.abs((x / .092) % 1 - .5), np.abs((y / .092) % 1 - .5)); return mix(np.stack([rgb(h) for h in PATCH])[i], 0x4A2C22, .45 * ss(np.maximum(np.abs((x / .092) % 1 - .5), np.abs((y / .092) % 1 - .5)), .46, .5))
    c.P(lambda x, y, z: ell(x, y, z, (0, 0, .327), (.182, .182, .034)) - .0012 * noise(x, y, z, 60), cloth, (-.19, .19, -.19, .19, .285, .365), .004)
    c.ball((0, 0, .359), (.014, .014, .006), 0xB4442E)
if __name__ == '__main__': T.build('busker_stool', solids=lambda: boxes('BuskerStool-colonly', [(0, 0, 0, .34, .34, .325)]), views=V('stool'), size=512)

K = Shop('BuskerCase')
@K.piece('case', 1, 5200, (0, 0, 0, 0), vox=.0028, block=True)
def _(c):   # the bottom half lies open along X, its lid leaning back behind it
    f = lambda x, y: ACOUSTIC(y, x + .50) - .034   # its plan: the guitar's outline, the foot at -X
    n = lambda x, y: np.maximum(np.maximum(np.abs(y) - .070, np.abs(x - .30) - .30), -9.)   # and a long neck and head
    plan = lambda x, y: smin(f(x, y), n(x, y) - .012, .05)
    def side(x, y, s): return np.minimum(plan(x, y), np.maximum(np.abs(x - .13) - .47, np.abs(y - s * .11) - .107))   # straight along the hinge, so the lid meets it from end to end
    leather = lumpy(0x4A2E22, 0x2E1A14, .5, 60); plush = lumpy(0x8E2F38, 0x5E1C26, .6, 90)
    def tray(x, y, z, h, s): return smax(smax(side(x, y, s), np.abs(z - h / 2) - h / 2, .010), -smax(side(x, y, s) + .014, .012 - z, .006), .003)
    c.P(lambda x, y, z: tray(x, y, z, .095, 1), lambda x, y, z: np.where((side(x, y, 1) < -.011)[:, None], plush(x, y, z), leather(x, y, z)), (-.60, .66, -.27, .27, 0, .10), .001)
    for x in (-.30, .10, .42): c.box((x, .216, .080), (.045, .022, .030), 0xD2A84E, .004)
    with c.at((0, .206, .092), ax=76):   # the lid
        with c.at((0, .222, 0)): c.P(lambda x, y, z: tray(x, y, z, .050, -1), lambda x, y, z: np.where((side(x, y, -1) < -.011)[:, None], plush(x, y, z), leather(x, y, z)), (-.60, .66, -.27, .27, 0, .055), .001)
    for x in (-.32, .02): c.box((x, -.24 if x < 0 else -.19, .050), (.045, .012, .030), 0xD2A84E, .004)
    rs = np.random.default_rng(8)
    for i in range(11): x, y = rs.uniform(-.40, -.06), rs.uniform(-.13, .10); c.cyl((x, y, .013), .0165, .0055, (0xE0B04A, 0xC98F4E, 0xD9DCDD)[i % 3], .002)
    c.box((-.02, .03, .014), (.14, .10, .004), 0xF2EAD4, .002); c.text('THANK YOU', (-.02, .03, .0190), .013, 0x4A2C22, .0012, up=True)
if __name__ == '__main__': K.build('busker_case', views=V('case'), size=512)
