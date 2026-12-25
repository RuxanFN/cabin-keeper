"""
The soup bowl, the soup and the spoon in clay (Christian, 2026-12-24): a stoneware bowl with cream glaze run down over its rim, a carved wooden
spoon, and soup with carrot, potato, peas and herbs in it. They take the place of 1.0's Item_bowl (items.gltf), on its measurements.

  blender.exe -b --factory-startup --python build_clay_soup.py [-- --out <dir>] [--preview <png>]

Writes clay_soup.glb (default godot/assets/models):
  Item_bowl   BowlBody, SoupTop (its origin in the middle of the surface; SoupBits, what floats in it, is its child) and Spoon, resting in it.
  Item_spoon  the spoon alone, for a guest's mitten: the handle's end at the origin, its bowl's middle at (0, 0, TIP) in Godot, hollow side up (+Y).
              Its child Spoonful is the soup on it.
The soup's material is named "Soup" and its map is nearly white, so the game tints it per dish (albedo_color).
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Matrix, Vector
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from clay_kit import *
A = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = A[A.index('--out') + 1] if '--out' in A else os.path.join(HERE, '..', '..', 'godot', 'assets', 'models')
CLAY, CLAY_D, GLAZE, GLAZE_D, TEAL = 0xA8573A, 0x7C3B28, 0xF0E2C6, 0xD9BF94, 0x2F6E70
MAPLE, MAPLE_D, RED = 0xC98F55, 0x8A5730, 0x982F2C
CARROT, CARROT_L, POTATO, PEA, HERB, ONION = 0xE07B28, 0xF2A24A, 0xF0DC9C, 0x7FA03C, 0x4F7A34, 0xF3E6D2
TIP = .2            # the spoon's length, grip to the middle of its bowl
SOUP_Z, SOUP_R = .058, .0885


def bowl(c):
    def col(x, y, z):   # the glaze stops in slow runs down the outside; bare clay, warm and speckled, under it
        t = np.arctan2(y, x); q = np.hypot(x, y)
        run = .046 + .0060 * np.sin(3 * t + .7) + .0045 * np.sin(5 * t + 2.1) + .0030 * np.sin(11 * t)
        inside = q < np.interp(z, [.013, .022, .035, .052, .068, .078], [.050, .062, .079, .092, .099, .103])
        k = np.where(inside, 1.0, ss(z - run, -.0008, .0008))
        bare = mix(paint(len(x), CLAY), CLAY_D, .5 * ss(noise(x, y, z, 90), 0, 1))
        glz = mix(paint(len(x), GLAZE), GLAZE_D, .45 * ss(noise(x, y, z, 55), .1, 1) + .55 * bump(z - run, .0012, .0022) * ~inside)
        glz = mix(glz, CLAY, .55 * bump(z, .0815, .0022))   # the clay shows through where the glaze is thin, on the rim
        glz = mix(glz, TEAL, .9 * ss(.0019 - np.abs(z - .0700 - .0006 * np.sin(4 * t)), -.0005, .0005) * ~inside)   # a hand-painted ring under it
        return bare * (1 - k[:, None]) + glz * k[:, None]
    # turned by hand: a foot, a round belly, a fat rolled rim and throwing rings that are felt more than seen
    c.lathe([(.034, .003), (.045, .003), (.047, .008), (.055, .014), (.070, .023), (.085, .037), (.097, .053), (.103, .066), (.1055, .076),
             (.1035, .0795), (.0995, .0785), (.0955, .066), (.0885, .052), (.075, .036), (.058, .0235), (.036, .0175), (0, .0165), (0, .009), (.031, .009)], col, r=.0026)
def soup(c):   # white, for the game's tint: slow swirls, a lip against the glaze, and rings of butter on it
    fat = [(.050, .022, .0085), (-.048, .040, .0065), (.012, -.060, .0075), (-.063, -.012, .0055), (.028, .056, .0050), (-.020, -.030, .0045), (.066, -.022, .0050)]
    def d(x, y, z):
        q = np.hypot(x, y); t = np.arctan2(y, x)
        top = .0009 * np.sin(3 * t + q * 95) * ss(q, .01, .05) + .0022 * ss(q, .078, .0885)
        for a, b, r in fat: top = top + .0011 * ss(r - np.hypot(x - a, y - b), 0, .003)
        return smax(q - SOUP_R, np.abs(z + .004 - top / 2) - .004 - top / 2, .001)
    def col(x, y, z):
        q = np.hypot(x, y); t = np.arctan2(y, x)
        k = mix(paint(len(x), 0xFFF6E8), 0xC9A88A, .55 * ss(np.sin(3 * t + q * 95 + .8 * noise(x, y, z, 40)), -.2, 1) + .35 * ss(q, .070, .088))
        for a, b, r in fat: k = mix(k, 0xFFFFFF, .9 * ss(r - np.hypot(x - a, y - b), 0, .002))
        return k
    c.P(d, col, (-SOUP_R, SOUP_R, -SOUP_R, SOUP_R, -.008, .004), .001)
def bits(c):   # what floats: half sunk, so it lies in the soup and not on it
    for i, (x, y, a) in enumerate([(.034, .030, 14), (-.040, .020, -18), (.006, -.044, 9), (-.014, -.004, 20)]):
        with c.at((x, y, -.0005), ax=a, ay=-a * .6):
            def coin(u, v, w):
                q = np.hypot(u, v); n = np.arctan2(v, u) * 7 + i
                return mix(mix(paint(len(u), CARROT), CARROT_L, ss(.0095 - q, 0, .002)), CARROT, .6 * ss(.0045 - q, 0, .001) + .3 * ss(np.sin(n), .5, 1) * ss(q, .004, .006))
            c.lathe([(0, .0004), (.0125, .0004), (.0125, .0050), (0, .0054)], coin, r=.0014)
    for x, y, a in ((-.010, .040, 20), (.046, -.012, 50), (-.044, -.032, 5), (.020, .004, 35)):
        with c.at((x, y, -.0055), ax=8, ay=-10, az=a): c.box((0, 0, 0), (.0165, .0150, .0125), lumpy(POTATO, 0xD8B468, .4, 260), .0040)
    for x, y in ((.022, -.028), (.029, -.034), (-.030, .046), (-.058, .004), (.056, .016), (.002, .020)): c.ball((x, y, .0008), .0050, lumpy(PEA, HERB, .4, 300))
    for x, y, a in ((-.026, -.050, 30), (.040, .052, 200)): c.line([(x + .012 * math.cos(math.radians(a + b)), y + .012 * math.sin(math.radians(a + b)), .0010) for b in (0, 45, 90, 130)], .0021, ONION)
    for i in range(11):
        a, q = i * 2.4, .014 + .0062 * i
        with c.at((q * math.cos(a), q * math.sin(a), .0016), az=i * 50): c.ball((0, 0, 0), (.0046, .0021, .0010), HERB, k=.0008)
def spoon(c):   # carved from one piece of maple, along -Y, its bowl's hollow up; a red band dipped on the handle's end
    def d(x, y, z):
        v = -y; o = ell(x, y, z, (0, -TIP, 0), (.0205, .0290, .0118)); o = smax(o, z - .0036, .002)   # the bowl, cut flat across its lips
        o = smax(o, -ell(x, y, z, (0, -TIP + .0005, .0046), (.0172, .0252, .0112)), .0016)
        zc = .0020 + .0062 * np.sin(np.clip(v / (TIP - .024), 0, 1) * pi)   # the handle bows up a little
        w = np.interp(v, [0, .02, .06, .12, .165, .18], [.0074, .0082, .0066, .0050, .0052, .0066]); h = np.interp(v, [0, .05, .165, .18], [.0052, .0050, .0046, .0036])
        q = np.sqrt((x / w) ** 2 + ((z - zc) / h) ** 2); s = (q - 1) * np.minimum(w, h)
        s = smax(s, np.abs(v - (TIP - .024) / 2) - (TIP - .024) / 2 - .001, .004)
        return smin(o, s, .006)
    def col(x, y, z):
        v = -y; k = woody(paint(len(x), MAPLE), v, x, z)
        k = mix(k, MAPLE_D, .45 * ss(v, TIP - .020, TIP + .004) * (z < .003) + .25 * ss(np.sin(x * 900 + 2 * np.sin(v * 40)), .3, 1))   # darker where years of soup have soaked in
        k = mix(k, RED, ss(.030 - v, -.0006, .0006)); return mix(k, GLAZE, ss(.0014 - np.abs(v - .0325), -.0004, .0004))
    c.P(d, col, (-.022, .022, -TIP - .030, .003, -.013, .014), .001)
def spoonful(c):
    c.P(lambda x, y, z: smax(ell(x, y, z, (0, 0, 0), (.0160, .0238, .0052)), -.0060 - z, .001), lambda x, y, z: mix(paint(len(x), 0xFFF6E8), 0xC9A88A, .5 * ss(np.sin(x * 260 + np.sin(y * 200)), 0, 1)), (-.016, .016, -.024, .024, -.006, .0056), .001)


def made(todo, res, name):
    his = []
    for nm, f, vox, n in todo: c = Clay(nm, vox, n); f(c); his.append(sculpt(c)); print('sculpted', nm, len(his[-1].data.polygons), flush=True)
    low = {o.name: o['low'] for o in his}; los = bake(his, [t[3] for t in todo], res, name, .0025)
    for nm, o in los.items():
        for v in o.data.vertices: v.co.z += low[nm]   # sculpt() stands a prop on the ground: back to its own origin
        o.name = o.data.name = nm; b = next(n for n in o.data.materials[0].node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        b.inputs['Roughness'].default_value = .38 if name == 'Soup' else .6   # wet, and glazed
    return los
def hang(o, parent, at=(0, 0, 0)): o.parent = parent; o.location = at; return o
def empty(name, at=(0, 0, 0)): e = bpy.data.objects.new(name, None); bpy.context.collection.objects.link(e); e.location = at; return e


bpy.ops.wm.read_factory_settings(use_empty=True)
ware = made([('BowlBody', bowl, .0010, 5000), ('SoupBits', bits, .0008, 3500), ('Spoon', spoon, .0008, 2500)], 1024, 'SoupWare')
wet = made([('SoupTop', soup, .0010, 1800), ('Spoonful', spoonful, .0008, 300)], 512, 'Soup')
wet['SoupTop'].data.materials[0].name = 'Soup'
b, s = empty('Item_bowl'), empty('Item_spoon')
hang(ware['BowlBody'], b); hang(wet['SoupTop'], b, (0, 0, SOUP_Z)); hang(ware['SoupBits'], wet['SoupTop'], (0, 0, .001))
hang(ware['Spoon'], s).name = 'SpoonClay'; hang(wet['Spoonful'], s, (0, -TIP, .0022))
rest = ware['Spoon'].copy(); bpy.context.collection.objects.link(rest); rest.parent = b; rest.name = 'Spoon'   # (the same mesh) its bowl under the soup, its handle over the rim
tip, over = Vector((-.014, -.014, .050)), Vector((.0985, .038, .0905)); y = (over - tip).normalized(); x = y.cross(Vector((0, 0, 1))).normalized()
rest.matrix_local = Matrix.Translation(tip) @ Matrix((x, y, x.cross(y))).transposed().to_4x4() @ Matrix.Scale(.88, 4) @ Matrix.Translation((0, TIP, 0))
for o in bpy.data.objects:
    if o.type == 'MESH': print(o.name, len(o.data.polygons), 'triangles', [round(v, 3) for v in o.dimensions])
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_soup.glb'), export_format='GLB', use_selection=True, export_yup=True, export_cameras=False, export_lights=False, export_image_format='WEBP', export_animations=False)
print('SOUP OK')
if '--preview' in A:
    s.location = (.24, .1, .03); t = wet['SoupTop'].data.materials[0].node_tree; p = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'); tex = p.inputs['Base Color'].links[0].from_socket
    m = t.nodes.new('ShaderNodeMix'); m.data_type = 'RGBA'; m.blend_type = 'MULTIPLY'; m.inputs[0].default_value = 1; m.inputs[7].default_value = (*rgb(0xC9792E), 1); t.links.new(tex, m.inputs[6]); t.links.new(m.outputs[2], p.inputs['Base Color'])
    w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.55, .6, .68, 1)
    l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'AREA')); l.data.energy = 6; l.data.size = .4; l.location = (-.4, -.5, .7); bpy.context.collection.objects.link(l); l.rotation_euler = (Vector((0, 0, 0)) - l.location).to_track_quat('-Z', 'Y').to_euler()
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); cam.data.lens = 60; cam.data.clip_start = .01; bpy.context.collection.objects.link(cam); cam.location = (.12, -.52, .40); cam.rotation_euler = (Vector((.09, .0, .035)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc = bpy.context.scene; sc.camera = cam; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 1200, 850; sc.render.filepath = os.path.abspath(A[A.index('--preview') + 1]); bpy.ops.render.render(write_still=True)
