"""The cobwebs of the first night (godot/scripts/cobwebs.gd): two webs for the corner of two walls, `Web0` and `Web1`.
blender.exe -b --factory-startup --python cabin-keeper/blender/build_cobweb.py -- godot/assets/models
The corner is the origin and the walls run along +X and Blender's -Y (+Z in Godot). Threads are thin tubes. Vertex colour: red is how free a spot is to
sway (0 on the walls), green a number of the thread's own, blue how far out it is.
"""
import math
import random
import sys

import bpy

OUT = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new('Cobweb')


def web(name, seed, size, spokes, rungs):
    r = random.Random(seed)
    V, F, C = [], [], []

    def thread(pts, free, thick):
        """A three-sided tube through `pts`; `free` is each point's sway."""
        own, at = r.random(), len(V)
        for i, p in enumerate(pts):
            a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
            d = [b[k] - a[k] for k in range(3)]
            n = math.sqrt(sum(x * x for x in d)) or 1
            d = [x / n for x in d]
            u = (-d[1], d[0], 0) if abs(d[2]) < .9 else (1, 0, 0)
            m = math.sqrt(sum(x * x for x in u)) or 1
            u = [x / m for x in u]
            w = (d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
            for k in range(3):
                t = k * math.tau / 3
                V.append(tuple(p[j] + thick * (math.cos(t) * u[j] + math.sin(t) * w[j]) for j in range(3)))
                C.append((free[i], own, min(1, math.dist(p, (0, 0, 0)) / size), 1))
        for i in range(len(pts) - 1):
            for k in range(3):
                l = (k + 1) % 3
                F.append((at + i * 3 + k, at + i * 3 + l, at + i * 3 + 3 + l, at + i * 3 + 3 + k))

    # a round web across the corner, its top edge out in the room and its foot down in the corner, so it faces whoever looks up at it
    A, B, D = (size, 0, 0), (0, -size, 0), (0, 0, -1.08 * size)
    mix = lambda p, q, t: tuple(p[k] + (q[k] - p[k]) * t for k in range(3))
    hub = tuple((A[k] * .36 + B[k] * .32 + D[k] * .32) for k in range(3))
    ends = []   # where the spokes are tied, round the three sides: (point, sway)
    for p, q, n, loose in ((A, B, spokes[0], 1), (B, D, spokes[1], 0), (D, A, spokes[1], 0)):
        for i in range(n):
            t = min(1, max(0, i / n + (r.uniform(-.05, .05) if i else 0)))
            e = mix(p, q, t)
            ends.append(((e[0], e[1], e[2] - loose * .1 * size * math.sin(t * math.pi)), loose * .6 * math.sin(t * math.pi)))
    n = len(ends)

    def spot(i, f):
        return mix(hub, ends[i % n][0], f)

    def free(i, f):
        return .9 * (1 - f) + ends[i % n][1] * f

    top = [(A, 0)] + ends[1:spokes[0]] + [(B, 0)]
    for (p, a), (q, b) in zip(top, top[1:]):   # the thread it all hangs from
        thread([mix(p, q, k / 3) for k in range(4)], [a + (b - a) * k / 3 for k in range(4)], .0032)
    for i in range(n):
        thread([spot(i, k / 5) for k in range(6)], [free(i, k / 5) for k in range(6)], .0027)
    for j in range(rungs):
        f = .1 + .8 * (j / (rungs - 1)) ** .9
        for i in range(n):
            if j > 1 and r.random() < .09:   # a hole here and there
                continue
            a, b = spot(i, f + r.uniform(-.015, .015)), spot(i + 1, f + r.uniform(-.015, .015))
            P, Q = [], []
            for k in range(5):
                u = k / 4
                p = mix(mix(a, b, u), hub, .13 * math.sin(u * math.pi))   # each rung is drawn in towards the middle
                P.append((p[0], p[1], p[2] - .008 * math.sin(u * math.pi)))
                Q.append(free(i, f) * (1 - u) + free(i + 1, f) * u)
            thread(P, Q, .002)
    for _ in range(4):   # torn ends that hang
        i, f, long = r.randrange(n), r.uniform(.3, .9), r.uniform(.07, .2)
        a, b, c = spot(i, f), r.uniform(-.03, .03), r.uniform(-.03, .03)
        thread([(a[0] + b * k / 5, a[1] + c * k / 5, a[2] - long * k / 5) for k in range(6)], [min(1, free(i, f) + k * .08) for k in range(6)], .0018)

    me = bpy.data.meshes.new(name)
    me.from_pydata(V, [], F)
    col = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
    for i, c in enumerate(C):
        col.data[i].color = c
    me.materials.append(mat)
    me.shade_smooth()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
    print(name, len(V), 'verts,', sum(len(f) - 2 for f in F), 'triangles')


web('Web0', 4, .66, (5, 4), 8)
web('Web1', 11, .52, (4, 3), 6)
bpy.ops.export_scene.gltf(filepath=OUT + '/cobweb.glb', export_format='GLB', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=True)
