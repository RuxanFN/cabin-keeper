"""
Snow for the Godot 2.0 inn's three windows, and the bead for the icicle drips (godot/scripts/inn_dress.gd, icicle_drips.gd).

  blender.exe -b --factory-startup --python build_window_snow.py -- <out_dir>

Writes <out_dir>/window_snow.glb:
  Sill_w200, _w130, _w100  a soft snow cap on a window's outer sill board, piled against the glass and banked up the jambs in
                        the two frame corners, its front lip rolling over the board's edge. Origin: the middle of the sill
                        board's top at the wall plane; the window's width along X, outward +Z (glTF).
  Head_w200, _w130, _w100  a thin cap on the lintel board above the window (origin the middle of its top, same axes).
  Drip_bead             a drop of meltwater hanging from an icicle: a rounded teardrop, 1.8 cm tall. Origin: its top.
Snow uses the material name OutSnow (SnowLook.PROP_SNOW gives it the shared snow look in game). Blender outward is -Y.
"""
import bpy, bmesh, math, os, sys

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'models')
bpy.ops.wm.read_factory_settings(use_empty=True)


def lin(h):
    return [((c / 255 + .055) / 1.055) ** 2.4 if c / 255 > .04045 else c / 255 / 12.92 for c in ((h >> 16) & 255, (h >> 8) & 255, h & 255)]


def mat(name, hexcol, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*lin(hexcol), 1)
    b.inputs['Roughness'].default_value = rough
    m.diffuse_color = (*lin(hexcol), 1)
    return m


SNOW = mat('OutSnow', 0xEEF2F8, .9)
WATER = mat('DripWater', 0xCFE7FB, .25)
BASE = -.03   # the cap's flat underside: below the board's top, so no gap shows


def smooth(x):
    return x * x * (3 - 2 * x)


def lumpy(x, o, seed):
    return (math.sin(x * 9.1 + seed) * .5 + math.sin(x * 23.7 + o * 11 + seed * 2.3) * .3 + math.sin(o * 17 + x * 5 - seed) * .2)


def cap(name, hw, depth, amp, seed, corners, nx=44, nz=14):
    """A closed lump of snow on a board: x in +-hw, outward 0..depth. Top: a rounded mound, thickest against the wall, its
    lip rolling down past the front; `corners` banks it up the jambs at both ends."""
    bm = bmesh.new()
    top, bot = [], []
    for i in range(nx + 1):
        x = -hw + 2 * hw * i / nx
        tr, br = [], []
        for j in range(nz + 1):
            o = depth * j / nz
            t = o / depth
            prof = math.sqrt(max(0.0, 1 - t ** 3))
            h = amp * prof * (1 + .22 * lumpy(x, o, seed)) * (1 + .7 * math.exp(-o / .035))   # heaped against the glass
            h += BASE * t ** 5 * 0 - .035 * t ** 5
            if corners:
                for sx in (-1, 1):
                    d = (x - sx * hw) / .09
                    h += corners * math.exp(-d * d - (o / .1) ** 2) * (1 + .15 * lumpy(x, o, seed + 3))
            h = max(h, BASE + .004)
            tr.append(bm.verts.new((x, -o, h)))
            br.append(bm.verts.new((x, -o, BASE)))
        top.append(tr); bot.append(br)
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]))
            bm.faces.new((bot[i][j], bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j]))
    for i in range(nx):   # the front edge, closed down to the underside
        bm.faces.new((top[i][nz], top[i + 1][nz], bot[i + 1][nz], bot[i][nz]))
        bm.faces.new((top[i][0], bot[i][0], bot[i + 1][0], top[i + 1][0]))
    for j in range(nz):   # and the two ends (inside the jambs)
        bm.faces.new((top[0][j], bot[0][j], bot[0][j + 1], top[0][j + 1]))
        bm.faces.new((top[nx][j], top[nx][j + 1], bot[nx][j + 1], bot[nx][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(SNOW)
    for p in me.polygons:
        p.use_smooth = True
    return ob


def drop(name):
    """A teardrop of water: round belly, a neck up to the icicle's tip (origin at the top)."""
    prof = [(0, 0), (.0022, -.001), (.0035, -.004), (.0055, -.009), (.0068, -.0135), (.0064, -.0165), (.0045, -.0185), (.002, -.0198), (0, -.02)]
    bm = bmesh.new()
    seg = 10
    rings = []
    for r, y in prof:
        rings.append([bm.verts.new((math.cos(a) * r, math.sin(a) * r, y)) for a in [k / seg * 2 * math.pi for k in range(seg)]] if r > 0 else [bm.verts.new((0, 0, y))])
    for a, b in zip(rings, rings[1:]):
        if len(a) == 1:
            for k in range(seg): bm.faces.new((a[0], b[(k + 1) % seg], b[k]))
        elif len(b) == 1:
            for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[0]))
        else:
            for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    ob.data.materials.append(WATER)
    for p in me.polygons: p.use_smooth = True
    return ob


objs = []
for w, tag in ((2.0, 'w200'), (1.3, 'w130'), (1.0, 'w100')):
    objs.append(cap('Sill_' + tag, w / 2 + .02, .18, .06, w * 3, .1))
    objs.append(cap('Head_' + tag, w / 2 + .1, .18, .035, w * 5, 0.0))
objs.append(drop('Drip_bead'))
bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'window_snow.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('WINDOW_SNOW_OK')
