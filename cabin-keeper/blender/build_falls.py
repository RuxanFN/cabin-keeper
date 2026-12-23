"""
Maplewood Falls itself (Christian, 2026-12-22): the peak behind the town in clay, its great two-step waterfall, the pool it lands in, and the
two rivers that leave the pool (one to the town's falls, one to the cliff over the fishing village). Its courses and heights are falls_course.py's,
which build_road.py digs into the ground.
    blender -b --factory-startup --python blender/build_falls.py -- [--out dir] [--preview prefix [--views a,b]]
Writes maplewood_falls.glb in the road's own space (Godot metres): FallsMount, FallsWater*, FallsFoam, FallsMountCol. mountain_road.gd plants it.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay_rock import *
from falls_course import *
S = 60.0
# the mountain's own space: x along its face (Godot z - MZ), y into it (Godot x - MX), z the world's height; the falls come down its -y face
def height(x, y):   # a sharp main peak with ridges running off it, a shoulder each side
    def peak(px, py, h, k, sq, ph, n=5):
        dx, dy = x - px, y - py; a = np.arctan2(dy, dx); r = np.hypot(dx, dy * np.where(dy < 0, sq, 1.75)); return h - k * r * (1 + .17 * np.cos(n * a + ph) + .07 * np.cos(2 * n * a + 1.7 * ph)) + 5 * np.exp(-r / 9)
    return np.maximum(np.maximum(peak(4, 26, PEAK, 1.42, 1.30, .9), peak(-66, 22, 142, 1.62, 1.12, 2.2, 4)), np.maximum(np.maximum(peak(68, 28, 156, 1.70, 1.10, .2, 4), peak(-30, 46, 168, 1.6, 1, 1.1, 4)), np.maximum(peak(-108, 34, 98, 1.5, 1, .7, 3), peak(110, 40, 108, 1.5, 1, 2.0, 3)))) - gullies(x, y)   # and a lower one outside each: it steps down into the ranges
def fall(x, y, z, k, f):   # noise drawn out down the fall line, round the summit: the way ribs and gullies run on the ranges (build_mountains.py)
    r = np.maximum(np.hypot(x, y - 26), 1); return noise(x / r * k, (y - 26) / r * k, z * .3 + r * .02, f)
def gullies(x, y): r = np.hypot(x, y - 26); return (7 * np.abs(fall(x, y, x * 0, 22, .15)) + 3.5 * np.abs(fall(x, y, x * 0, 22, .37))) * ss(r, 3, 45)
def ribs(x, y, z): return ss(.9 * fall(x, y, z * .12, 22, .22) + .45 * noise(x, y, z * .5, .05) + .35 * noise(x, y, z, .12) + .36, .06, .34)   # where bare rock ribs stand out of the snowfields (0..1)
def rock(x, y, z):
    H = height(x, y) + 5 * noise(x, y, x * 0, .05) + 2.2 * noise(x, y, x * 0, .16) + .7 * noise(x, y, x * 0, .4); d = (z - H) * .5; m = ribs(x, y, z) * ss(PEAK - 2 - z, 0, 16) * ss(np.hypot(x + 66, y - 22), 5, 18)
    d = d + m * (carve(x, y, z, (14, 14, 20), 1.9, 1.5, 3) + .5 * carve(x, y, z, (5.5, 5.5, 6), 1.2, 1.3, 11) - 1.2)
    w = 1.6 * np.sin(z * .21) + 2.2 * np.sin(x * .09 + 1)
    hi = smax(smax(np.abs(x) - 26 - w - .42 * (LIP - z), (-40 - y) - .12 * (z - LEDGE) + 3.0 * np.cos(x * .16) + .004 * x * x, 5), (z - LIP - 6 + .62 * np.maximum(np.abs(x) - 11, 0) + .02 * x * x * (np.abs(x) < 7)), 4)
    lo = smax(smax(np.abs(x) - 42 - w - .55 * (LEDGE - z), (-73 - y) - .10 * (z - POOL_Y) + 3.4 * np.cos(x * .13) + .003 * x * x, 5), (z - LEDGE - 4 + .30 * np.maximum(np.abs(x) - 16, 0)), 4)
    blocks = carve(x, y, z, (8, 8, 15), 2.0, 1.5, 5) + .4 * carve(x, y, z, (3.6, 3.6, 3.2), 1.0, 1.0, 8)
    d = smin(d, smin(hi, lo, 3) * .8 + blocks, 5)
    d = smax(d, -cap(x, y, z, (0, 8, LIP + 14), (0, -52, LIP + 3.6), 9, 6.4), 3)                      # the stream's gully down to the lip
    d = smax(d, -cap(x, y, z, (0, -40, LEDGE + 6), (0, -86, LEDGE + 4.2), 9.5, 7.6), 2.5)          # the ledge it lands on, and over the second lip
    return smax(d, -ell(x, y, z, (0, -96, POOL_Y + 3), (25, 24, 9)), 3)                             # the pool's hollow
def snowline(x, y, z): near = smax(np.abs(x) - 50, y + 20, 8); return .30 * (1 - ribs(x, y, z)) * ss(near, -6, 10) + .22 * ss(z, 120, PEAK) - .05 + .1 * ss(near, -6, 10)
def mount(c):
    f = lambda x, y, z: rock(x, y, z)
    c.P(f, rocky(f, 2.2, .50, snowline, seed=5, size=(9, 9, 13)), (-158, 158, -118, 112, BASE, PEAK + 8), .5)
    boulders(c, [(-19, -88, POOL_Y, 5.2), (18, -90, POOL_Y - .5, 6.0), (-26, -99, POOL_Y, 3.8), (27, -101, POOL_Y, 3.4), (-9, -83, POOL_Y - 1, 3.0), (10.5, -83, POOL_Y - 1, 2.6), (12, -48, LEDGE + 1, 3.2), (-12.5, -52, LEDGE, 3.6), (-7.5, -41, LIP + 2, 3.0), (8, -42, LIP + 1.6, 2.7), (-15, -112, POOL_Y, 2.4), (17, -114, POOL_Y, 2.7)], 4)
def foam(c, spots):
    for i, (x, y, z, r) in enumerate(spots): c.P(lambda X, Y, Z, x=x, y=y, z=z, r=r: ell(X, Y, Z, (x, y, z), (r, r * .85, r * .62)) - .1 * r * noise(X, Y, Z, 4 / r), 0xF4F8FC, (x - r * 1.2, x + r * 1.2, y - r * 1.2, y + r * 1.2, z - r * .8, z + r * .8), .3 * r)

if __name__ == '__main__':
    t0 = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); prev = opt('--preview')
    c = Big('FallsMount', S, .019 if prev else .0098, 60000); mount(c); hi = sculpt(c); low = hi['low'] * S; print('sculpted', len(hi.data.polygons), '%.0fs' % (time.time() - t0), flush=True)
    cull(hi, lambda q, n: q[:, 2] * S + low < BASE + 3)
    a = np.linspace(0, 1, 5); wat = [curtain('FallsWaterHi', [(0, 2, LIP + 7), (0, -20, LIP + 3), (0, -41, LIP), (0, -47.5, LIP - 4), (0, -51, LIP - 22), (0, -52.5, LEDGE + .4)], 13, 18, 11, 40, 1),
         curtain('FallsWaterLo', [(0, -52, LEDGE + .3), (0, -66, LEDGE - .3), (0, -74.5, LEDGE - .8), (0, -80, LEDGE - 5), (0, -83, LEDGE - 24), (0, -84, POOL_Y - .2)], 18, 26, 15, 40, 4), disc('FallsPool', (0, -97, POOL_Y), (23, 21))]
    F = [(x, -84 - .06 * x * x * .2, POOL_Y + .3, 2.6 + .8 * math.sin(x * 2.1)) for x in range(-12, 13, 3)] + [(x, -88.5, POOL_Y, 1.7 + .5 * math.sin(x * 1.3)) for x in range(-11, 12, 4)] + [(x, -53.5, LEDGE + .4, 1.9 + .6 * math.sin(x * 1.9)) for x in range(-8, 9, 3)]
    g = Big('FallsFoam', 20, .012, 5000); foam(g, F); fo = sculpt(g); fl = fo['low'] * 20
    W = Matrix.Translation((MX, -MZ, 0)) @ Matrix.Rotation(-pi / 2, 4, 'Z')
    rivers = []
    for n, P, w in (('FallsRiverTown', TOWN_RUN, 5.0), ('FallsRiverVillage', VILLAGE_RUN, 5.6)): rivers.append(ribbon(n, [(p[0], -p[1], p[2]) for p in P], w))
    if prev:
        for o in wat: looks(o, 'w', 0xBFE0EE)
        for o in wat + [fo]:
            q = o.data.color_attributes.get('Col') or o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); q.data.foreach_set('color', [.62, .84, .93, 1] * len(o.data.vertices))
        hi.scale = (S,) * 3; hi.location.z = low; fo.scale = (20,) * 3; fo.location.z = fl
        for o in rivers: bpy.data.objects.remove(o)
        preview([hi, fo, *wat], [], prev, {'town': ((-40, -330, 12), (0, 0, 110)), 'near': ((26, -190, 38), (0, -40, 85)), 'side': ((230, -260, 90), (0, 0, 90)), 'top': ((0, -140, 260), (0, -30, 60))}); sys.exit()
    lo = bake([hi], [60000], 4096, 'FallsMount')['FallsMount']; lo.data = lo.data.copy(); lo.data.transform(W @ Matrix.Translation((0, 0, low)) @ Matrix.Scale(S, 4)); lo.location = (0, 0, 0); lo.name = lo.data.name = 'FallsMount'; crumbs(lo, above=40)
    cut(fo, 5000); fo.data.transform(W @ Matrix.Translation((0, 0, fl)) @ Matrix.Scale(20, 4)); fo.data.materials.clear(); fo.data.color_attributes.remove(fo.data.color_attributes['Col']); looks(fo, 'Foam', 0xF4F8FC); fo.name = fo.data.name = 'FallsFoam'
    for o in wat: o.data.transform(W); looks(o, 'FallsWater', 0x9FC8DA)
    for o in rivers: looks(o, 'FallsWater', 0x9FC8DA)
    col = lo.copy(); col.data = lo.data.copy(); bpy.context.collection.objects.link(col); cut(col, 5000); col.data.materials.clear(); col.name = col.data.name = 'FallsMountCol'
    only(lo, fo, col, *wat, *rivers)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'maplewood_falls.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False, export_image_format='WEBP')
    print('FALLS_OK %.0fs' % (time.time() - t0))
