# The metals, and the swept pipe, that what is under the keeper's pickup is made of (car_chassis.py), and the engine bay itself: the clay
# straight six of build_clay_engine.py, put in whole. exec'd by build_car.py inside its globals (mat, mesh, coll, root, parent_keep).
E_BLOCK = mat('CarEngine', 0x56615A, .55)
E_ALU = mat('CarAlu', 0xA7A9A3, .45)
E_RUST = mat('CarExhaust', 0x6B4A3A, .9)
E_HOSE = mat('CarHose', 0x262422, .7)
E_BRASS = mat('CarBrass', 0xB8893A, .35)
for m_, v_ in ((E_ALU, .55), (E_BRASS, .7)):
    m_.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = v_

def pipe(name, pts, r, m, seg=8, steps=6, closed=False):
    """A round tube swept along a Catmull-Rom curve through pts (or round a closed polyline), ends capped."""
    P = [Vector(p) for p in pts]
    if closed:
        path = P
    else:
        ext = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
        path = []
        for i in range(1, len(ext) - 2):
            p0, p1, p2, p3 = ext[i - 1:i + 3]
            for k in range(steps):
                t = k / steps
                path.append(.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
        path.append(P[-1])
    n = len(path)
    vs, fs, u = [], [], None
    for i in range(n):
        a = path[(i - 1) % n] if (closed or i > 0) else path[i]
        b = path[(i + 1) % n] if (closed or i < n - 1) else path[i]
        t = (b - a).normalized()
        u = t.orthogonal().normalized() if u is None else (u - t * u.dot(t)).normalized()   # parallel transport: no twist
        w = t.cross(u)
        for k in range(seg):
            ang = k / seg * 2 * math.pi
            vs.append(tuple(path[i] + (u * math.cos(ang) + w * math.sin(ang)) * r))
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for k in range(seg):
            fs.append((i * seg + k, i * seg + (k + 1) % seg, j * seg + (k + 1) % seg, j * seg + k))
    if not closed:
        fs.append(tuple(range(seg))); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    o = mesh(name, vs, fs, m)
    for p in o.data.polygons: p.use_smooth = len(p.vertices) == 4
    return o

ENGINE_MOVES = ('AirLid', 'Fan', 'LeadOn', 'LeadBoot', 'BattClamp', 'Wrench', 'Ice')   # car_fix.gd and car_parts.gd move these: a knock shoves them whole
def put_engine():
    """Every piece of the clay engine, each on its own pivot, in the truck's place."""
    path = os.path.join(HERE, 'data', 'clay_engine.blend')
    if not os.path.exists(path): sys.exit('No data/clay_engine.blend: run build_clay_engine.py first (4 minutes)')
    with bpy.data.libraries.load(path, link=False) as (src, dst): dst.objects = list(src.objects)
    for o in dst.objects: coll().objects.link(o)
    bpy.context.view_layer.update()
    for o in dst.objects: o.use_fake_user = False; parent_keep(o, root)
