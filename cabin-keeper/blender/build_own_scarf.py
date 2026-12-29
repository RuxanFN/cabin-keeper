"""
The scarf you see round your own neck when you look down on skis (keeper_body.gd, `bare`): one long knit wound twice, the
second turn slumped over the first, closing on itself at the throat. In the keepers' own model space, so the game lays it
on their coat as it is; white, dyed by the game to each keeper's own scarf.
  blender.exe -b --factory-startup --python cabin-keeper/blender/build_own_scarf.py -- godot/assets/models
"""
import bpy, sys
from math import pi, tau, sin, cos, hypot, atan2
from mathutils import Vector

AROUND, SIDE, TURNS = 960, 26, 2.62   # points along it, points round it, turns
C = Vector((0, .068, 0))              # the neck stands a little behind the coat's middle


def smooth(a, b, t):
    t = max(0, min(1, (t - a) / (b - a))); return t * t * (3 - 2 * t)


def path(t):   # 0 at the outer end to 1 at the throat
    a = tau * TURNS * t - pi * .62
    k = t * TURNS
    r = 1 - .13 * k - .07 * smooth(1.5, 2.6, k) * k          # each turn lies inside the last
    x = .212 * r * cos(a); y = .170 * r * sin(a)
    z = 1.262 + .030 * sin(a) + .022 * cos(a) ** 2 + .026 * smooth(.5, 1.3, k) - .040 * smooth(1.4, 2.4, k)   # low on the chest, higher on the shoulders and the nape; the throat sinks
    z -= .13 * smooth(.90, 1, t)                              # its inner end tucks away
    z += .006 * sin(a * 3 + 1.1) + .004 * sin(a * 5 + k)      # it is cloth: it sags here and there
    return Vector((x, y, z)) + C


def build():
    vs, cols, faces = [], [], []
    for i in range(AROUND + 1):
        t = i / AROUND
        p, d = path(t), (path(min(1, t + .002)) - path(max(0, t - .002))).normalized()
        out = d.cross(Vector((0, 0, 1))).normalized(); up = out.cross(d).normalized()
        k = t * TURNS
        end = min(1, min(t, 1 - t) / .02) ** .5 if min(t, 1 - t) < .02 else 1
        w = (.047 + .004 * sin(k * 7.3) + .003 * sin(k * 17)) * end
        h = (.038 + .004 * sin(k * 5.1 + 2)) * end
        along = pi * i / 6.0                                  # ribs across it like its hanging end's, one every six points
        for j in range(SIDE):
            b = tau * j / SIDE
            st = abs(sin(along + .5 * sin(b * 2 + k))) ** .6  # plump, a tight gap between two
            fold = 1 + .09 * sin(b * 2 + k * 4)               # soft creases down its length
            s = fold * (1 + .085 * st)
            vs.append(p + out * (w * s * cos(b)) + up * (h * s * sin(b)))
            deep = 1 - .55 * smooth(1.7, 2.6, k)              # darker down at the throat, in the stitches' gaps and beneath
            c = deep * (.50 + .50 * st) * (.62 + .38 * smooth(-.9, .5, sin(b)))
            cols.append(c)
    for i in range(AROUND):
        for j in range(SIDE):
            q = (j + 1) % SIDE
            faces.append((i * SIDE + j, i * SIDE + q, (i + 1) * SIDE + q, (i + 1) * SIDE + j))
    faces += [tuple(range(SIDE)), tuple(AROUND * SIDE + j for j in reversed(range(SIDE)))]
    n = len(vs)                                               # the throat itself: a dark hollow of cloth under the last turn
    vs.append(C + Vector((0, 0, 1.225))); cols.append(.10)
    for j in range(40):
        a = tau * j / 40; vs.append(C + Vector((.17 * cos(a), .15 * sin(a), 1.245))); cols.append(.16)
    faces += [(n, n + 1 + j, n + 1 + (j + 1) % 40) for j in range(40)]
    old = bpy.data.objects.get('OwnScarf')
    if old: bpy.data.objects.remove(old)
    me = bpy.data.meshes.new('OwnScarf'); me.from_pydata(vs, [], faces); me.validate()
    at = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
    for v, c in enumerate(cols): at.data[v].color = (c, c, c, 1)
    ob = bpy.data.objects.new('OwnScarf', me); bpy.context.scene.collection.objects.link(ob)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    top = me.polygons[-1]
    if top.normal.z < 0:
        for f in me.polygons[-40:]: f.flip()
    for f in me.polygons: f.use_smooth = True
    m = bpy.data.materials.get('OwnScarf') or bpy.data.materials.new('OwnScarf'); m.use_nodes = True
    nt = m.node_tree; b = next(q for q in nt.nodes if q.type == 'BSDF_PRINCIPLED')
    a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'
    nt.links.new(a.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .95
    me.materials.append(m)
    return ob


if __name__ == '__main__' and '--' in sys.argv:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = build()
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=sys.argv[-1] + '/own_scarf.glb', export_format='GLB', use_selection=True, export_vertex_color='ACTIVE')
    print('own_scarf', len(ob.data.polygons))
