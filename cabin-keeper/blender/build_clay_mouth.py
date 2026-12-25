"""What is inside a guest's mouth: `Teeth` (the upper row) and `Tongue`, as unit shapes that TripoSkin._mouth_cut (godot)
bends into each face's own opening. Across x is -1..1 (the corners); the teeth hang from z 0 to -1, the tongue lies from
z 0 up to 1; the front is y 0, the back y 1. Colours come from the game's mouth texture, so there is none here.
Run: blender -b --factory-startup --python blender/build_clay_mouth.py -- ../godot/assets/models"""
import bpy, math, os, sys

OUT = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)


def grid(name, nu, nv, at):   # a smooth sheet over (u, v) in 0..1, its normals facing the front
    verts = [at(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
    faces = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.shade_smooth(); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)


def teeth(u, v):   # six soft teeth in one piece, shorter toward the corners, rolled back at the biting edge
    x = u * 2 - 1
    gap = abs(math.sin(math.pi * 6 * u))   # 0 between two teeth, 1 on one
    long = (1 - .45 * x * x) * (.80 + .20 * gap ** .5)
    a = v * math.pi * .62   # down the front, then round under
    down = math.sin(min(a, math.pi / 2)) if a < math.pi / 2 else 1 - .25 * (a - math.pi / 2)
    back = .30 * (1 - gap ** .5) + (0 if a < math.pi / 2 else 1.6 * (a - math.pi / 2)) + .25 * v ** 4
    return (x * .80, min(back, 1), -down * long)


def tongue(u, v):   # a plump mound with a soft groove down the middle, its tip to the front
    x = u * 2 - 1
    w = .62 * (1 - .30 * (1 - v) ** 2)
    round_ = max(0, 1 - abs(x) ** 2.6) ** .5
    tip = math.sin(min(1, v / .45) * math.pi / 2)
    return (x * w, v, round_ * tip * (1 - .16 * math.exp(-(x / .16) ** 2)))


grid('Teeth', 48, 8, teeth)
grid('Tongue', 16, 12, tongue)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'clay_mouth.glb'), export_format='GLB', use_selection=True, export_yup=True, export_animations=False)
print('MOUTH OK', [(o.name, len(o.data.polygons) * 2) for o in bpy.data.objects])
