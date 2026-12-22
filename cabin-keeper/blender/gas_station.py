# ---------------------------------------------------------------- Maplewood Falls: Hollis Oil & Gas (the gas station)
# Run by build_town.py after the post office (it needs letters(), weather() and the shop helpers); writes Town_gas.
# Kevin's references (2026-12-12), the fourth the main one: an old two-storey white clapboard house with the station on
# its ground floor (HOME OWNED-OPERATED painted on a board across the upper floor) and a porch roof on white posts reaching
# out over red pumps. From the others: a kiosk storefront with a red sign band and a glass door (the Esso kiosk), a red
# canopy fascia and a SELF SERVE ISLAND sign on the pump island (the Texaco forecourt), a service bay with a red band, a
# garage door and oil cans and tyres on show (the Shell station), and the tall pole sign by the road (the CAFE sign, with a
# round lit emblem like the Texaco one). Our own brand: a maple leaf in a red ring, HOLLIS.
# All you see of the building, the pumps and the bay is clay (2026-12): build_gas.py (clay_gas.glb), build_gas_inside.py and
# build_garage_inside.py, on these measurements. This file keeps the forecourt (snow trails read it), the hoses and nozzles the game
# moves, the glass, the ceilings, the colliders and the markers.
# Two pumps on a concrete island under the porch roof: REGULAR (red, the fourth picture) and EXTRA (cream with a blue band,
# the first), each with a lit glass globe, a dial window on both faces, a chrome nozzle in its holster and a black hose.
# Around them: a fire extinguisher, a windshield bucket and towels, an ice chest and firewood for sale on the west wall,
# an oil can rack, a bench, an enamel thermometer, an air post, plowed snow at the lot's edges. Behind the storefront glass
# a little shop (checker floor, shelves, a counter with the register, a lit drinks cooler); upstairs the owners' home.
#
# Origin: the middle of the house's front wall on the ground, front toward Blender -Y (Godot +Z) like the shops; town.gd
# turns it to face the street. Local +X is the street's west (yaw pi). The forecourt is part of the model: a concrete slab
# from the road's edge (build_town.py GAS_GAP; build_road.py leaves the berm out there) up to the house.
# Markers for gas_station.gd: GasPumpA/B (the island under each pump), GasOutA/B (where the hose leaves the pump),
# GasDialA_F/_B (each dial window, front and back), GasLight_* (lamps). Meshes named NoCol* get no collider (the hoses and
# nozzles, which gas_station.gd moves while filling).

def _gas():
    root = item('Town_gas', 0)
    GX_, GZ_ = GAS_AT
    def wx_(lx): return GX_ - lx                      # town x of local x (the model is turned round)
    def kerb_face(wx):                                 # build_road.py wR: the road's right edge (town z) at town x, its pull-in widening toward the street
        e = min(max((wx + 20.0 + 34.0) / 24.0, 0.0), 1.0); return 2.8 + 3.2 * e * e * (3 - 2 * e)
    def y_kb(lx): return kerb_face(wx_(lx)) + .15 - GZ_  # local y of the road's edge (the slab's front)
    LIFT = .12                                         # town.gd places the model .12 up
    def kerb_top(wx): return .02                      # the road's asphalt (town y ~0): the ramp starts flush with it
    def slab_h(lx, ly):                                # the forecourt's top, local z: up the ramp, then a gentle fall to the street
        d = ly - y_kb(lx); kt = kerb_top(wx_(lx))
        if d < 1.2: t = max(0.0, d) / 1.2; t = t * t * (3 - 2 * t); h = kt + (.15 - kt) * t
        else: h = .15 + (d - 1.2) * .0065
        return h - LIFT
    LX0, LX1 = GX_ - GAS_GAP[1], GX_ - GAS_GAP[0]      # the slab's east and west edges (local x)

    # ---- materials (the concrete is swapped for a textured one by weather())
    CONC, JOINT = mat('GasConcrete', 0xA9A59D, .9), mat('GasJoint', 0x55524C, .95)
    CHROME = mat('Chrome', 0xD8DCE0, .15); b_ = CHROME.node_tree.nodes.get('Principled BSDF'); b_.inputs['Metallic'].default_value = .95
    RUBBER, GLASS = mat('GasHose', 0x1C1C1E, .55), mat('ClearGlass', 0xCFE3EA, .05)   # gas_station.gd makes the glass see-through
    def B(name, size, at, m, rot=(0, 0, 0), bevel=0.0): return put(box(name, size, at, m, rot=rot, bevel=bevel), root)

    # ================================================================ the forecourt
    Y_BACK = 1.0                                       # tucked under the buildings
    def slab_patch(name, x0, x1, front, back=None, m=None, hf=None):
        """The slab over x0..x1 (local), from front(lx) back to back(lx) (Y_BACK): a top following hf (slab_h), skirts down
        into the ground. With m (the town's sidewalk) its UVs are the walk's 2.4 m slabs, laid from the road's edge."""
        hf = hf or slab_h; yb = back or (lambda lx: Y_BACK)
        xs = sorted(set([round(q, 3) for q in np.arange(x0, x1, .5 if m is None else .25)] + [x0, x1]))
        def ys_for(lx):
            y0, y9 = front(lx), yb(lx); ys = [y0 + d for d in (0, .15, .3, .45, .6, .8, 1.0, 1.2) if y0 + d < y9 - .3]
            t = (ys[-1] if ys else y0) + 1.0
            while t < y9 - .3: ys.append(t); t += 1.0
            return ys + [y9]
        ny = max(len(ys_for(q)) for q in xs)
        v, f = [], []
        for lx in xs:
            ys = ys_for(lx); ys = ys[:-1] + [ys[-2]] * (ny - len(ys)) + [ys[-1]] if len(ys) < ny else ys   # pad (degenerate rows) to a grid
            v += [(lx, ly, hf(lx, ly)) for ly in ys]
        for i in range(len(xs) - 1):
            for j in range(ny - 1):
                a_ = i * ny + j; f.append((a_, a_ + ny, a_ + ny + 1, a_ + 1))
        top = poly(name, v, f, m or CONC)
        if m is not None:   # the walk's slabs: u along the road, v out from its edge
            uvl = top.data.uv_layers.new(name='UVMap')
            for li, lp in enumerate(top.data.loops):
                co = top.data.vertices[lp.vertex_index].co; uvl.data[li].uv = (-co.x / 2.4, (co.y - front(co.x)) / 2.4)
        bm = bmesh.new(); bm.from_mesh(top.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5); bm.to_mesh(top.data); bm.free()
        for p_ in top.data.polygons:
            if p_.normal.z < 0: p_.flip()
        put(top, root)
        sv, sf = [], []
        def skirt(pts):
            n = len(sv)
            for (x_, y_, z_) in pts: sv.extend([(x_, y_, z_), (x_, y_, -.32)])
            for k in range(len(pts) - 1): sf.append((n + 2 * k, n + 2 * k + 1, n + 2 * k + 3, n + 2 * k + 2))
        nx = len(xs)
        skirt([v[i * ny] for i in range(nx)]); skirt([v[j] for j in range(ny)]); skirt([v[(nx - 1) * ny + j] for j in range(ny)])
        skirt([v[i * ny + ny - 1] for i in range(nx)])
        put(poly(name + 'Skirt', sv, sf, CONC), root)
    # the town's sidewalk carries on across the whole frontage from the street's end (Christian 2026-12-12), its kerb dropping
    # to a driveway ramp over GAS_GAP where cars pull in (the ramp is slab_h's first 1.2 m), flared back up either side
    WALK_OUT, FLARE = 2.5, .9
    LXS, LXW = GX_ + 20.0, LX1 + .8                                             # the street's walk ends at town x -20; the pole sign's corner
    def walk_h(lx, ly):
        flat = .15 - LIFT
        out_ = max(LX0 - lx, lx - LX1, 0.0)
        if out_ >= FLARE: return flat
        t = out_ / FLARE; t = t * t * (3 - 2 * t)
        return min(slab_h(lx, ly), flat + .008) * (1 - t) + flat * t
    # laid from the kerb's line with the town's own stones and pavers (streets.py): the road's edge, which the street's kerb meets at x -20
    def tz(wx): return np.array([kerb_face(q) for q in np.atleast_1d(wx)])                                   # the kerb's face, town z
    base = lambda px, pz: np.array([walk_h(GX_ - a, b - GZ_) + LIFT - WALK_TOP for a, b in zip(px, pz)])         # sinks into the driveway's flares
    local = lambda V, N: (np.stack([GX_ - V[:, 0], -V[:, 1] - GZ_, V[:, 2] - LIFT], 1), N * (-1, -1, 1))        # town -> this model, turned round
    wx = np.linspace(GX_ - LXW, -20.0, 101); Q = np.stack([wx, tz(wx)], 1); T = np.gradient(Q, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    run = (Q, np.stack([-T[:, 1], T[:, 0]], 1), np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))]))
    kg = np.random.default_rng(8); D = np.full(len(Q), WALK_W); at_x = lambda q: float(np.interp(q, wx, run[2])); end = run[2][-1]
    g0, g1 = at_x(GAS_GAP[0]), at_x(GAS_GAP[1]); K_, P_, B_ = Clay(), Clay(), Clay()
    kerb_stones(K_, run, [(0, g0), (g1, end)], kg); bed(B_, run, D, [(0, end)])
    pavers(P_, run, D, [(0, g0), (g1, end)], kg); pavers(P_, run, D, [(g0, g1)], kg, first=.0)                  # the ramp's pavers start at the road itself
    K_.out('CurbGas', CURB, root, base, local); P_.out('SidewalkGas', WALK, root, base, local); B_.out('SidewalkGasBed', MORTAR, root, base, local)
    slab_patch('GasForecourt', LX0, LX1, lambda q: y_kb(q) + WALK_OUT)         # GAS_GAP's width, behind the walk
    slab_patch('GasForecourtE', LX0 - 1.2, LX0, lambda q: y_kb(q) + WALK_OUT)   # behind the sidewalk, wider: the bay's apron
    slab_patch('GasForecourtW', LX1, LX1 + .8, lambda q: y_kb(q) + WALK_OUT)    # and the pole sign's corner
    # expansion joints: dark sealed lines across and along the slab
    J = Mesher()
    for jy in (-7.0, -4.6, -1.8):
        for lx in np.arange(LX0 + .25, LX1 - .2, .5): J.box((lx, jy, slab_h(lx, jy) + .002), (.5, .025, .006))
    for jx in (LX0 + 2.6, -4.2, 2.0, LX1 - 1.6):   # (along y, up the slope)
        for ly in np.arange(y_kb(jx) + WALK_OUT + .1, -.25, .5): J.box((jx, ly, slab_h(jx, ly) + .002), (.025, .5, .006), rot=(math.atan(.0065), 0, 0))
    J.out('GasJoints', JOINT, root)

    # ================================================================ colliders and glass: the house, the bay, the porch roof, the island
    W2, DD, FL, RD = 4.2, 7.0, .22, 5.2                # half width, depth, the shop floor's top, the shop's depth behind the glass
    KX = .62                                           # the door's jambs at +-KX
    BX0, BX1, BZ, WT, BCZ = -9.8, -W2, 4.45, .2, 4.15  # the bay: east wall, the house's wall, the roof, wall thickness, the ceiling
    BC, BWd = (BX0 + BX1) / 2, BX1 - BX0
    GD0, GD1, GDZ = -9.35, -6.05, 3.15                 # the garage door's opening
    gb = slab_h((GD0 + GD1) / 2, -.1) + .01            # the bay's floor
    IY, IZ = -3.2, slab_h(0, -3.2) + .18               # the island's middle line and top
    W = Mesher()
    W.box((0, (RD + DD) / 2, 1.5), (2 * W2, DD - RD, 4.0)); W.box((0, DD / 2, 4.95), (2 * W2, DD, 2.9)); W.box((0, DD / 2, 7.2), (2 * W2 - 2, DD - 2, 1.6))   # the storeroom, upstairs, the roof
    for sx in (-1, 1): W.box((sx * (W2 - .125), RD / 2, 1.6), (.25, RD, 3.8))
    holed(W, -.03, .09, -W2, W2, -.3, 3.5, [(-W2 + .25, -KX, .7, 2.4), (KX, W2 - .25, .7, 2.4), (-KX, KX, FL, 2.4)])
    W.box((0, RD / 2, FL / 2 - .15), (2 * W2 - .4, RD, FL + .3)); W.box((0, -.55, (FL - .3) / 2), (2 * W2, 1.1, FL + .3))   # the shop's floor, the walk
    holed(W, 0, WT, BX0, BX1, -.3, BZ + .45, [(GD0, GD1, gb, GDZ)]); W.box((BC, DD - WT / 2, 2.3), (BWd, WT, 5.2)); W.box((BX0 + WT / 2, DD / 2, 2.3), (WT, DD, 5.2))
    W.box((BX1 - .05, DD / 2, 1.9), (.1, DD, 4.4)); W.box((BC, DD / 2, gb - .15), (BWd - .02, DD - .02, .3)); W.box((BC, DD / 2, 4.4), (BWd, DD, .3))
    W.box((0, -2.37, 3.45), (7.9, 4.75, .4)); W.box((0, IY, IZ - .2), (6.0, 1.2, .4)); W.box((0, IY, IZ - .2), (6.6, .7, .4))   # the porch roof, the island
    for sx in (-1, 1): W.box((sx * 2.85, IY, 1.75), (.24, .24, 3.1)); W.box((sx * 1.1, IY, IZ + .9), (.66, .48, 1.8))   # its posts, the pumps
    W.box((0, IY, IZ + 1.1), (.34, .34, 2.2)); W.box((LX1 + .45, -7.0, 3.0), (.4, .4, 7.0))                               # the service post, the pole sign
    for k, y_ in enumerate((-5.4, -4.1, -2.8, -1.5, -.4)): W.box((LX1 + .95, y_, .1), (1.1, 1.1, .5))                     # plowed snow
    W.out('GasOutside-colonly', CONC, root)
    for sx in (-1, 1): B('GasPane', (W2 - .2 - KX, .02, 2.1), (sx * (KX + W2 - .2) / 2, .06, 1.75), GLASS)
    B('GasTransom', (2 * KX - .1, .02, .3), (0, .06, 2.58), GLASS)
    B('GasBackStoop', (1.4, .9, .26), (2.5, DD + .45, .0), CONC)
    B('GasShopCeiling', (2 * W2 - .5, RD, .05), (0, RD / 2, 2.98), CONC)   # these keep their names: NpcPrints.under_ceiling finds them
    B('GasBayCeiling', (BWd - .3, DD - 2 * WT, .05), (BC, DD / 2, BCZ + .025), CONC)
    for k, (fx, fy) in enumerate(((-1.6, -3.95), (1.6, -3.95), (0, -1.6))): empty('GasLight_Canopy%d' % k, (fx, fy, 3.05 if k < 2 else 3.17), root)

    for key, px, side in (('A', 1.1, 1), ('B', -1.1, -1)):
        z0 = IZ
        for fy in (-1, 1): empty('GasDial%s_%s' % (key, 'F' if fy < 0 else 'B'), (px, IY + fy * .23, z0 + 1.26), root)   # both faces' dial windows
        hx = px + side * .3
        empty('GasOut' + key, (hx + side * .02, IY + .1, z0 + 1.3), root)
        # the nozzle (its own object, NoCol: gas_station.gd lifts it to the car): built round its grip, spout down into the holster
        ns = []
        gx, gz = hx + side * .08, z0 + 1.06
        ns.append(box('n', (.05, .05, .2), (gx, IY - .05, gz + .03), RUBBER, rot=(0, -side * .25, 0)))     # the grip
        ns.append(box('n', (.07, .06, .1), (gx - side * .02, IY - .05, gz - .1), CHROME, bevel=.01))      # the valve body
        ns.append(cone('n', .011, .014, .2, (gx - side * .06, IY - .05, gz - .2), CHROME, verts=8, rot=(0, side * .35, 0)))   # spout, tip down
        ns.append(box('n', (.015, .04, .07), (gx + side * .025, IY - .05, gz - .04), CHROME))               # trigger guard
        bpy.ops.object.select_all(action='DESELECT')
        for o in ns: o.select_set(True)
        bpy.context.view_layer.objects.active = ns[0]; bpy.ops.object.join(); nz_ = bpy.context.active_object; nz_.name = 'NoColNozzle' + key
        th_ = side * .35; tip = Vector((gx - side * .06 - .1 * math.sin(th_), IY - .05, gz - .2 - .1 * math.cos(th_)))
        origin_to(nz_, tip)   # origin: the spout's tip
        empty('GasSpout' + key, tip + Vector((math.sin(th_), 0, math.cos(th_))) * .1, nz_)   # up the spout from the tip
        empty('GasGrip' + key, Vector((gx + side * .03, IY - .05, gz + .14)), nz_)            # where the hose meets the grip
        put(nz_, root)
        # the hose: out of the pump's side, a loop down to the island and back up to the nozzle's grip
        o0 = Vector((hx + side * .02, IY + .1, z0 + 1.3)); o3 = Vector((gx + side * .03, IY - .05, gz + .14))
        c1 = o0 + Vector((side * .3, -.04, -1.25)); c2 = o3 + Vector((side * .32, -.02, -1.2))   # sags to a hand above the island
        pts = [tuple((1 - t) ** 3 * o0 + 3 * (1 - t) ** 2 * t * c1 + 3 * (1 - t) * t * t * c2 + t ** 3 * o3) for t in np.linspace(0, 1, 30)]
        hz = tube_along('NoColHose' + key, pts, .022, RUBBER, seg=8); put(hz, root)
        empty('GasPump' + key, (px, IY, z0), root)

    empty('Shopkeeper', (-3.5, 2.1, FL), root); empty('GasCounterSpot', (-1.8, 2.1, FL), root)
    for k, (fx, fy) in enumerate(((-1.7, 1.5), (1.4, 1.5), (-1.7, 3.6), (1.4, 3.6))): empty('GasShopLight_%d' % k, (fx, fy, 2.65), root)
    for k, at in enumerate(((-7.7, 4.7, 2.85), (-5.2, 5.1, 2.7), (-5.2, 1.9, 2.95))): empty('GarageLight_%d' % k, at, root)
    empty('GarageSpot', (-7.7, 3.35, gb), root); empty('GarageMechanic', (-5.75, 4.75, gb), root)

    # ================================================================ lights for gas_station.gd
    empty('GasLight_Shop', (0, 1.0, 2.6), root)
    empty('GasLight_Board', (0, -.9, 5.3), root)
    empty('GasLight_Sign', (LX1 + 1.35, -7.0, slab_h(LX1 + .45, -7.0) + 6.6), root)

    print('GAS_TEXTURED', weather(root, 0.0, 'Gas'), 'materials')
    root.location.x = GAS_X0                            # out of the town's way in the blend (export puts it back at 0)
    return root


def tube_along(name, pts, r, m, seg=8):
    """A round tube through `pts` (the hoses), each ring square to the path (build_models.py tube_strap, which build_town.py
    does not load)."""
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 0, 1))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized()
        for k in range(seg):
            ang = k / seg * math.tau; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    for p_ in me.polygons: p_.use_smooth = True
    return o



import bmesh
GAS_X0 = 320   # its spot in the blend while the rest is built
GAS_ROOT = _gas()
