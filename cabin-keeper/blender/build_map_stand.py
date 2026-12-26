"""
The stand on Maplewood Falls Station's platform where the keeper takes their map of the town (godot/scripts/station.gd): a small roofed rack, two
shelves of folded maps with the real map's own cover (assets/ui/map/tourist_map_back.png, bake_tourist_map.py). Its back is at y 0, it faces -Y, its feet at z 0.
    blender -b --factory-startup --python blender/build_map_stand.py -- [--out dir] [--preview prefix --only a,b --views front]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_east import *

SHOP = Shop('MapStand'); piece = SHOP.piece
GR, GR2, TR = 0x2F5B49, 0x1F4033, 0xEADFC6; gr, tr = wood(GR, GR2, 6, .4), wood(TR, mixhex(TR, .82), 6, .4)
W, H, CW, CH = .92, 1.62, .150, .234          # the rack's width, its posts, a map's cover
COVER = os.path.join(HERE, '..', '..', 'godot', 'assets', 'ui', 'map', 'tourist_map_back.png')

def cover():   # the cover is the right-hand fifth of the map's back: linear colours, rows from the bottom
    im = bpy.data.images.load(COVER); w, h = im.size; a = np.array(im.pixels[:], np.float32).reshape(h, w, 4)[:, w * 4 // 5:, :3]
    return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)
ART = []
def art(x, y, z):   # a map's colours, its lower left corner at the origin
    if not ART: ART.append(cover())
    a = ART[0]; h, w, _ = a.shape; i = np.clip((x / CW * w).astype(int), 0, w - 1); j = np.clip((z / CH * h).astype(int), 0, h - 1)
    return np.where((y < -.001)[:, None], a[j, i], rgb(0xF2E6CB))

@piece('rack', 2.0, 5200, (0, 0, 0, 0), vox=.0022, block=True)
def _(c):
    for g in (-1, 1):
        c.box((g * (W / 2 - .03), -.10, 0), (.06, .06, H), gr, .014); c.box((g * (W / 2 - .03), -.16, 0), (.085, .36, .07), gr, .018)
        c.box((g * (W / 2 - .03), -.17, .74), (.035, .14, .52), gr, .012)
    for k in range(5): c.box((-.324 + k * .162, -.075, .62), (.155, .026, .82), tr, .008)   # the boards behind
    for z in (.72, 1.04):   # two shelves, a lip on each
        c.box((0, -.17, z), (W - .05, .17, .028), gr, .009); c.box((0, -.248, z), (W - .05, .022, .085), gr, .009)
    for g in (-1, 1):   # a pitched roof, front to back
        with c.at((0, -.13 + g * .115, H + .045), ax=-g * 32): c.box((0, 0, -.014), (W + .20, .30, .030), gr, .010)
@piece('snow', 1.4, 900, (0, 0, 0, 0), vox=.0026)
def _(c):   # on both slopes, thicker at the ridge
    for g in (-1, 1):
        with c.at((0, -.13 + g * .105, H + .062), ax=-g * 32): c.box((0, 0, -.008), (W + .14, .27, .058), snowy, .026)
@piece('sign', 1.1, 2200, (0, -.150, 1.48, 0), vox=.0024)
def _(c): label(c, .74, .15, gr, [('TOWN MAPS', 0, .018, .072, 0xF6EBCF), ('TAKE ONE', 0, -.046, .030, 0xE7C265)], tr, .035, .02)
@piece('maps', .32, 900, *[(x, -.150, z, 0) for z in (.750, 1.070) for x in (-.30, -.10, .10, .30)], vox=.0036)
def _(c):   # a fold of them leaning back in the shelf, the front one's cover showing
    with c.at((0, 0, .004), ax=-9):
        for k in range(3): c.box((.004 * (k % 2), .030 - k * .001 - .012 * (1 - k), .0), (CW - .004, .009, CH - .004), 0xF2E6CB, .003)
        c.P(lambda x, y, z: np.maximum(np.maximum(np.abs(x) - CW / 2, np.abs(z - CH / 2) - CH / 2), np.abs(y + .004) - .006),
            lambda x, y, z: art(x + CW / 2, y, z), (-CW / 2, CW / 2, -.012, .004, 0, CH), .002)
VIEWS = {'front': ((.5, -2.6, 1.55), (0, 0, .92)), 'close': ((.25, -1.0, 1.35), (0, 0, 1.05)), 'side': ((2.2, -1.2, 1.4), (0, 0, .9))}
if __name__ == '__main__': SHOP.build('clay_mapstand', views=VIEWS, size=2048)
