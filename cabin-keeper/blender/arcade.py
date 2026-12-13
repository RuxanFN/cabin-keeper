# The arcade (Pixel Pines Arcade, behind Main Street), exec'd by town_map.py: its helpers (mat, glow, Mesher, letters,
# weather, join_children, rects, lathe_, FND...) are already defined. Christian, 2026-12-13, from his photos of an arcade:
# a blue corrugated-metal box with an arched purple neon marquee on two pink pylons, teal-striped corner pylons, a glass
# storefront and benches out front; inside, rows of upright cabinets on blacklight space carpet, a claw machine full of
# plushies, cafeteria tables by the window, a DON'T GIVE UP LEVEL UP neon, purple light strings and a prize counter.
# Model only: arcade.gd plays the cabinets (ArcScreen_<id> empties: where each screen goes) and the claw (ClawRig).
ARC_X = 560   # its model's spot in the blend (Town_arcade, shop_arcade.tscn)
ARC_GAMES = {'cocoa': 'COCOA CATCH', 'sled': 'SLED HOP', 'pancake': 'PANCAKE TOWER', 'star': 'STAR SWEEP'}   # arcade_games.gd
ARC_OTHER = ['MOOSE MAZE', 'AURORA RALLY', 'YETI BOWL', 'OWL PATROL', 'GLACIER GOLF', 'PINE PILOT', 'FROST FORT', 'LOON LAGOON',
             'TIMBER TUMBLE', 'MAPLE RUN', 'COMET CAFE', 'NIGHT TRAIN', 'BEAVER BUILD', 'CABIN QUEST', 'SNOWBALL STORM', 'LANTERN LANE',
             'ICE PALACE', 'BEAR BRIGADE']


def _arc_img(name, rgb, data=False):
    h_, w_ = rgb.shape[:2]
    im = bpy.data.images.new(name, w_, h_, alpha=False, is_data=data)
    if data: im.colorspace_settings.name = 'Non-Color'
    px = np.ones((h_, w_, 4), np.float32); px[..., :3] = np.clip(rgb, 0, 1)
    im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im


def arc_carpet_tex(n=512, seed=21):
    """Blacklight space carpet (53.jpg, 55.jpg): a deep navy nap with neon stars, ringed planets, comets and swirls, tiling.
    Returns (albedo, glow): the glow map is the neon alone, so only the prints light up."""
    rng = np.random.default_rng(seed); yy, xx = np.mgrid[0:n, 0:n].astype(float)
    em = np.zeros((n, n, 3))
    def rel(cx, cy): return (xx - cx + n / 2) % n - n / 2, (yy - cy + n / 2) % n - n / 2
    def lay(mask, col):
        m_ = np.clip(mask, 0, 1)[..., None]; em[:] = em * (1 - m_) + np.asarray(col) * m_
    NEON = [(1, .86, .2), (.35, 1, .35), (1, .3, .72), (.3, .88, 1), (1, .55, .15), (.75, .4, 1)]
    for _ in range(14):   # swirls: arcs of a ring
        cx, cy, R, a0 = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(16, 30), rng.uniform(0, TAU_)
        dx, dy = rel(cx, cy); r = np.hypot(dx, dy); th = (np.arctan2(dy, dx) - a0) % TAU_
        lay((1.6 - np.abs(r - R)) * (th < 3.6), NEON[rng.integers(6)])
    for _ in range(8):    # planets, some ringed, shaded on one side
        cx, cy, R = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(9, 17)
        col = np.asarray([(1, .45, .15), (.95, .3, .2), (1, .7, .25), (.4, .7, 1)][rng.integers(4)])
        dx, dy = rel(cx, cy); r = np.hypot(dx, dy)
        lay((R - r) / 1.2 + .5, col)
        lay(((R - r) / 1.2 + .5) * np.clip((dx + dy) / (1.6 * R), 0, 1) * .55, col * .35)   # the shadowed limb
        if rng.random() < .5:
            q = np.hypot(dx / (R * 1.9), dy / (R * .5))
            lay((1 - np.abs(q - 1) / .09) * ((r > R) | (dy > 0)), NEON[rng.integers(6)])
    for _ in range(22):   # five-point stars
        cx, cy, R, a0 = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(8, 20), rng.uniform(0, TAU_)
        dx, dy = rel(cx, cy); r = np.hypot(dx, dy); th = np.arctan2(dy, dx)
        lay((R * (.38 + .62 * ((1 + np.cos(5 * (th - a0))) / 2) ** 3) - r) / 1.1 + .5, NEON[rng.integers(6)])
    for _ in range(5):    # comets: a head and a fading tail
        cx, cy, a0 = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(0, TAU_)
        dx, dy = rel(cx, cy); u = dx * math.cos(a0) + dy * math.sin(a0); v = -dx * math.sin(a0) + dy * math.cos(a0)
        lay((2.2 - np.abs(v) + u * .04) * (u < 0) * (u > -46) * (1 + u / 46), (.7, .95, 1))
        lay((4.5 - np.hypot(u, v)) / 1.2 + .5, (.85, 1, 1))
    for _ in range(160):  # specks of stardust
        cx, cy = rng.uniform(0, n), rng.uniform(0, n); dx, dy = rel(cx, cy)
        lay((rng.uniform(.8, 1.8) - np.hypot(dx, dy)) / .9 + .5, NEON[rng.integers(6)] if rng.random() < .6 else (1, 1, 1))
    nap = 1 + .3 * rng.standard_normal((n, n, 1))
    base = np.array([.05, .04, .15]) * np.clip(nap, .4, 1.6)
    return np.clip(base + em * .85, 0, 1), em


def arc_carpet_mat():
    a, e = arc_carpet_tex()
    m = bpy.data.materials.new('ArcCarpet'); m.use_nodes = True; nt = m.node_tree
    b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = _arc_img('ArcCarpetAlbedo', a)
    te = nt.nodes.new('ShaderNodeTexImage'); te.image = _arc_img('ArcCarpetGlow', e)
    nt.links.new(ta.outputs['Color'], b.inputs['Base Color']); nt.links.new(te.outputs['Color'], b.inputs['Emission Color'])
    b.inputs['Emission Strength'].default_value = 1.6; b.inputs['Roughness'].default_value = .95
    return m


def arc_uv(o, tile, axes=(0, 1)):
    """Planar UVs in the mesh's own coordinates, `tile` metres a repeat (the carpet)."""
    me = o.data; uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    for li, lp in enumerate(me.loops):
        co = me.vertices[lp.vertex_index].co; uv.data[li].uv = (co[axes[0]] / tile, co[axes[1]] / tile)


def arc_tube(M_v, M_f, pts, r, n=8, closed=False):
    """A round tube along a polyline (neon), appended to a vertex and face list."""
    P = [Vector(p) for p in pts]; k0 = len(M_v)
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        a = t.cross(Vector((0, 0, 1))) if abs(t.z) < .9 else t.cross(Vector((1, 0, 0)))
        a.normalize(); b = t.cross(a)
        for k in range(n):
            q = p + (a * math.cos(k * TAU_ / n) + b * math.sin(k * TAU_ / n)) * r; M_v.append((q.x, q.y, q.z))
    for i in range(len(P) - 1):
        for k in range(n):
            a_, b_ = k0 + i * n + k, k0 + i * n + (k + 1) % n
            M_f.append((a_, b_, b_ + n, a_ + n))
    if not closed:
        M_f.append(tuple(k0 + k for k in range(n))[::-1]); e = k0 + (len(P) - 1) * n; M_f.append(tuple(e + k for k in range(n)))


def arcade_bld(key, front, f, w, d, seed=1):
    """Pixel Pines Arcade. Outside: blue corrugated metal with a raised peak over the door, a dark storefront of big glass
    panes, the entrance marquee (two pink pylons, a navy board with ARCADE in white neon and PIXEL PINES in pink over teal
    stripes, a purple neon arch over it all), teal-striped corner pylons, purple benches, a bin, a paved court and a path
    out to the Street. Inside: glowing space carpet, dark walls with teal and pink neon bands, a drop ceiling with blue
    panels, purple light strings and a mirror ball; six cabinets along the left wall, two islands of six back to back, four
    on the right wall (four of them playable, arcade.gd), a claw machine, two cafeteria tables, a token machine, and at the
    back the prize counter: a glass case of small prizes, a wall of plushies, PRIZES and TICKET REDEMPTION in neon."""
    g = empty('ArcBody', (0, 0, 0)); r_ = _r.Random(seed)
    BLUE, TRIM, PLINTH = mat('ArcBlue', 0x2F72B8, .5), mat('ArcTrim', 0xD8DCE2, .4), mat('ArcPlinth', 0x6E6C6A, .9)
    FRAME, PINK, PURP = mat('ArcFrame', 0x26282E, .4), mat('ArcPink', 0xE0509A, .45), mat('ArcPurple', 0x6A34B0, .45)
    NAVY, ROOF, PAVE = mat('ArcNavy', 0x1C2350, .5), mat('ArcRoof', 0x2A2826, .9), mat('ArcPavers', 0xA9A59D, .9)
    WALLIN, CEIL, TBAR = mat('ArcWallIn', 0x1E1A36, .8), mat('ArcCeiling', 0x34343E, .9), mat('ArcTBar', 0xBFC3CA, .4)
    BLACK, CHROME = mat('ArcBlack', 0x141318, .5), metal('ArcChrome', 0xD6DAE0, .15)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
    N_PURP, N_PINK, N_TEAL = glow('ArcNeonPurple', 0xB04CFF, 3.0, .3), glow('ArcNeonPink', 0xFF4FB0, 3.0, .3), glow('ArcNeonTeal', 0x3FF0E0, 3.0, .3)
    N_BLUE, N_WHITE, N_RED = glow('ArcNeonBlue', 0x8FD8FF, 3.0, .3), glow('ArcSignWhite', 0xEAF4FF, .75, .3), glow('ArcNeonRed', 0xFF4030, 3.0, .3)
    N_YEL, PANEL, BULB = glow('ArcNeonYellow', 0xFFD040, 3.0, .3), glow('ArcCeilPanel', 0xBFD4FF, 1.3, .3), glow('ArcBulb', 0xC060FF, 3.0, .3)
    INK = mat('ArcInk', 0x1A1426, .5)
    X2, T, FL = w / 2, .22, FND
    RZ, CH = FL + 4.1, FL + 3.5           # the walls' top (the parapet), the drop ceiling
    IX, IY0, IY1 = X2 - T, T, d - T
    DR = (-.7, .7, FL, FL + 2.5)          # the door's opening
    WIN = [(-6.9, -1.3, FL + .55, FL + 2.75), (1.3, 6.9, FL + .55, FL + 2.75)]
    PK = lambda x_: RZ + .55 + max(0.0, 1 - abs(x_) / 4.6) * 1.1   # the raised peak over the door (its top edge)
    W, RB, BB, SF = Mesher(), Mesher(), Mesher(), Mesher()
    # ---- the shell: corrugated blue walls, hollow with the storefront's openings, on a concrete plinth
    for a_, b_, c_, e_ in rects(-X2, X2, -.4, RZ + .55, WIN + [DR]): W.box(((a_ + b_) / 2, T / 2, (c_ + e_) / 2), (b_ - a_, T, e_ - c_))
    W.box((0, d - T / 2, (RZ + .55 - .4) / 2), (w, T, RZ + .95))
    for sx in (-1, 1): W.box((sx * (X2 - T / 2), d / 2, (RZ + .55 - .4) / 2), (T, d - 2 * T, RZ + .95))
    pv = [(-4.6, 0, RZ + .55), (4.6, 0, RZ + .55), (4.6, 0, PK(4.6)), (0, 0, PK(0)), (-4.6, 0, PK(-4.6))]   # the peak, a pentagon slab
    pk = poly('ArcPeak', [(x_, y_, z_) for x_, y_, z_ in pv] + [(x_, T, z_) for x_, y_, z_ in pv],
              [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(i, i + 5, (i + 1) % 5 + 5, (i + 1) % 5) for i in range(5)], BLUE)
    for p_ in pk.data.polygons: p_.use_smooth = False
    put(pk, g)
    def ribs(u0, u1, wall, axis, top, holes=()):   # the corrugation: a rib every 18 cm, stopped round the openings
        for u in np.arange(u0 + .09, u1 - .05, .18):
            zs = [(.25, top(u))]
            for h in holes:
                if h[0] - .03 < u < h[1] + .03: zs = [(a_, min(b_, h[2] - .12)) for a_, b_ in zs] + [(h[3] + .25, top(u))]
            for a_, b_ in zs:
                if b_ - a_ > .05:
                    if axis == 'x': RB.box((u, wall, (a_ + b_) / 2), (.07, .05, b_ - a_))
                    else: RB.box((wall, u, (a_ + b_) / 2), (.05, .07, b_ - a_))
    ribs(-X2, X2, -.025, 'x', lambda u: PK(u) - .06 if abs(u) < 4.6 else RZ + .49, [(h[0], h[1], h[2], h[3]) for h in WIN + [DR]])
    ribs(-X2, X2, d + .025, 'x', lambda u: RZ + .49)
    for sx in (-1, 1): ribs(0, d, sx * (X2 + .025), 'y', lambda u: RZ + .49)
    for yy in (-.03, d + .03): BB.box((0, yy, -.05), (w + .1, .07, .7))
    for sx in (-1, 1): BB.box((sx * (X2 + .03), d / 2, -.05), (.07, d + .1, .7))
    put(box('ArcFoundation', (w - 2 * T, d - 2 * T, FL + .37), (0, d / 2, (FL - .43) / 2), STONE), g)
    TC = Mesher()   # the flashing cap round the parapet and up the peak
    TC.box((0, d, RZ + .6), (w + .14, .3, .1))
    for sx in (-1, 1): TC.box((sx * X2, d / 2, RZ + .6), (.3, d + .14, .1))
    for sx in (-1, 1):
        TC.box((sx * (X2 + 4.6) / 2, 0, RZ + .6), (X2 - 4.6 + .14, .3, .1))
        L_ = math.hypot(4.6, 1.1); TC.box((sx * 2.3, .1, (PK(0) + PK(4.6)) / 2 + .05), (L_ + .1, .34, .1), rot=(0, sx * math.atan2(1.1, 4.6), 0))
    TC.out('ArcCap', TRIM, g)
    put(box('ArcRoof', (w - 2 * T, d - 2 * T, .2), (0, d / 2, RZ - .1), ROOF), g)
    put(box('ArcRoofSnow', (w - 2 * T - .1, d - 2 * T - .1, .16), (0, d / 2, RZ + .08), SNOW), g)
    iv_, if_ = [], []
    icicles(iv_, if_, [(x_, -.18, RZ + .5) for x_ in np.arange(-X2 + .2, -4.7, .3)] + [(x_, -.18, RZ + .5) for x_ in np.arange(4.8, X2 - .1, .3)], r_)
    put(poly('Icicles', iv_, if_, ICE), g)
    # ---- the storefront: dark frames and mullions, glass, kick panels, neon OPEN and PRIZES signs inside the panes
    for (x0, x1, z0, z1) in WIN:
        put(box('ArcKick', (x1 - x0, .1, z0 - FL + .35), ((x0 + x1) / 2, .02, (z0 + FL - .35) / 2), NAVY), g)
        SF.box(((x0 + x1) / 2, .06, z0), (x1 - x0 + .1, .18, .08)); SF.box(((x0 + x1) / 2, .06, z1), (x1 - x0 + .1, .18, .08))
        SF.box(((x0 + x1) / 2, .06, z1 - .55), (x1 - x0, .14, .06))   # a transom bar
        for xx in np.linspace(x0, x1, 5): SF.box((xx, .06, (z0 + z1) / 2), (.08, .16, z1 - z0))
        put(box('ArcPane', (x1 - x0, .02, z1 - z0), ((x0 + x1) / 2, .11, (z0 + z1) / 2), GLASS), g)
    for xx in DR[:2]: SF.box((xx, .06, (DR[2] + DR[3]) / 2), (.1, .18, DR[3] - DR[2]))
    SF.box((0, .06, DR[3]), (DR[1] - DR[0] + .1, .18, .1))
    SF.out('ArcFrames', FRAME, g)
    put(box('ArcOpenBack', (1.2, .03, .5), (-4.0, .42, FL + 1.9), BLACK), g)
    letters('ArcOpen', 'OPEN', 'Bungee-Regular.ttf', 1.0, .03, (-4.0, .39, FL + 1.9), N_RED, g, width=1.0, height=.34)
    put(box('ArcPrizeBack', (1.6, .03, .5), (4.0, .42, FL + 1.9), BLACK), g)
    letters('ArcPrizeSignOut', 'PRIZES', 'Bungee-Regular.ttf', 1.0, .03, (4.0, .39, FL + 1.9), N_YEL, g, width=1.4, height=.3)
    # ---- the entrance marquee: pink pylons, the navy board, ARCADE, PIXEL PINES, teal stripes, the purple arch
    MY, PX_, PT = -1.55, 2.6, FL + 4.3   # the marquee's line, its pylons' x, their tops
    for sx in (-1, 1):   # pylons, a little wider at the top and leaning out
        pv = []
        for zz, hw, hd in ((0, .2, .22), (PT, .34, .3)):
            cx_ = sx * (PX_ + (zz / PT) * .25)
            pv += [(cx_ - hw, MY - hd, zz), (cx_ + hw, MY - hd, zz), (cx_ + hw, MY + hd, zz), (cx_ - hw, MY + hd, zz)]
        put(poly('ArcPylon', pv, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], PINK), g)
        put(box('ArcPylonFoot', (.6, .6, .12), (sx * PX_, MY, .06), FRAME), g)
    MZ0, MZ1, MH = FL + 2.75, FL + 4.15, 2.75   # the board: its bottom, top, and half length to the round ends' centres
    put(box('ArcMarquee', (2 * MH, .4, MZ1 - MZ0), (0, MY, (MZ0 + MZ1) / 2), NAVY), g)
    for sx in (-1, 1): put(cone('ArcMarqueeEnd', (MZ1 - MZ0) / 2, (MZ1 - MZ0) / 2, .4, (sx * MH, MY, (MZ0 + MZ1) / 2), NAVY, verts=20, rot=(math.pi / 2, 0, 0)), g)
    NV, NF = [], []   # the board's neon: an outline round the stadium, teal stripes across its lower half
    rr = (MZ1 - MZ0) / 2 - .07; zc_ = (MZ0 + MZ1) / 2
    ring = [(MH + rr * math.cos(a), MY - .22, zc_ + rr * math.sin(a)) for a in np.linspace(-math.pi / 2, math.pi / 2, 10)]
    ring += [(-MH + rr * math.cos(a), MY - .22, zc_ + rr * math.sin(a)) for a in np.linspace(math.pi / 2, 3 * math.pi / 2, 10)]
    arc_tube(NV, NF, ring + [ring[0]], .03, n=6)
    put(poly('ArcMarqueeRim', NV, NF, N_PURP), g)
    TV, TF = [], []
    for k, zz in enumerate((MZ0 + .1, MZ0 + .63)):   # above and below PIXEL PINES, never through the words
        hx = MH + math.sqrt(max(rr * rr - (zz - zc_) ** 2, 0)) - .15
        arc_tube(TV, TF, [(-hx, MY - .21, zz), (hx, MY - .21, zz)], .022, n=6)
    put(poly('ArcStripes', TV, TF, N_TEAL), g)
    S_BLUE, S_PINK = glow('ArcSignBlue', 0x8FD8FF, 1.0, .3), glow('ArcSignPink', 0xFF4FB0, 1.0, .3)   # dimmer than the neon tubes, so the words read
    letters('ArcName', 'ARCADE', 'Bungee-Regular.ttf', 1.0, .06, (0, MY - .24, zc_ + .3), N_WHITE, g, width=4.0, height=.55)
    letters('ArcNameOutline', 'ARCADE', 'Bungee-Regular.ttf', 1.0, .04, (0, MY - .215, zc_ + .3), S_BLUE, g, width=4.0, height=.55, grow=.04)
    letters('ArcScript', 'PIXEL PINES', 'Bungee-Regular.ttf', 1.0, .05, (0, MY - .26, MZ0 + .38), S_PINK, g, width=3.2, height=.34, tilt=.06)
    AV, AF = [], []   # the purple arch from pylon top to pylon top, an elliptical band with its neon edge
    ap = [((PX_ + .25) * math.cos(a), MY, PT + 1.75 * math.sin(a)) for a in np.linspace(0, math.pi, 28)]
    band = []
    for (x_, y_, z_), a in zip(ap, np.linspace(0, math.pi, 28)):
        nx, nz = math.cos(a) / (PX_ + .25), math.sin(a) / 1.75; nn = math.hypot(nx, nz); nx, nz = nx / nn, nz / nn
        band.append(((x_ - nx * .18, z_ - nz * .18), (x_ + nx * .18, z_ + nz * .18)))
    bv = [(p[0], MY + s_, p[1]) for (i_, o_) in band for s_ in (-.16, .16) for p in (i_, o_)]
    bf = []
    for i in range(27):
        a0, a1 = i * 4, (i + 1) * 4
        bf += [(a0, a1, a1 + 1, a0 + 1), (a0 + 2, a0 + 3, a1 + 3, a1 + 2), (a0, a0 + 2, a1 + 2, a1), (a0 + 1, a1 + 1, a1 + 3, a0 + 3)]
    put(poly('ArcArch', bv, bf, PURP), g)
    arc_tube(AV, AF, [(x_, MY - .2, z_) for x_, y_, z_ in ap], .05, n=8)
    arc_tube(AV, AF, [(x_ * (PX_ + .07) / (PX_ + .25), MY - .2, PT + (z_ - PT) * 1.57 / 1.75) for x_, y_, z_ in ap], .03, n=6)
    put(poly('ArcArchNeon', AV, AF, N_PURP), g)
    put(blob('ArcMarqueeSnow', [{'co': (a, MY, MZ1 + .02), 'r': .1, 'size': (6.0, 1.2, .4)} for a in (-1.6, 0, 1.6)], SNOW, res=.03, ratio=.5), g)
    # ---- teal-striped neon pylons at the front corners
    CV, CF = [], []
    for sx in (-1, 1):
        cx_ = sx * (X2 - .1)
        put(box('ArcCornerPylon', (.62, .5, 4.7), (cx_, -.2, 2.35), NAVY, bevel=.03), g)
        for zz in np.arange(.55, 4.5, .3):
            arc_tube(CV, CF, [(cx_ - .26, -.46, zz), (cx_ + .26, -.46, zz)], .025, n=6)
            arc_tube(CV, CF, [(cx_ + sx * .32, -.4, zz), (cx_ + sx * .32, .0, zz)], .025, n=6)
        put(box('ArcCornerCap', (.7, .58, .08), (cx_, -.2, 4.74), TRIM), g)
    put(poly('ArcCornerNeon', CV, CF, N_TEAL), g)
    # ---- out front: purple benches, a bin, the paved court, the path out to the Street
    PB = Mesher(); PL = Mesher()
    for bx in (-4.8, 4.8):
        for k in range(3): PB.box((bx, -1.0 + (k - 1) * .14, .46), (1.6, .11, .04))
        for k in range(2): PB.box((bx, -.78, .66 + k * .16), (1.6, .04, .11), rot=(-.12, 0, 0))
        for sx in (-1, 1):
            PL.box((bx + sx * .7, -1.0, .23), (.05, .36, .46)); PL.box((bx + sx * .7, -.77, .62), (.05, .04, .46), rot=(-.12, 0, 0))
        put(blob('ArcBenchSnow', [{'co': (bx + a, -1.0, .5), 'r': .08, 'size': (4.0, 2.0, .35)} for a in (-.4, .4)], SNOW, res=.03, ratio=.5), g)
    PB.out('ArcBenchSeat', PURP, g); PL.out('ArcBenchLegs', FRAME, g)
    put(cone('ArcBin', .26, .24, .8, (6.7, -1.0, .4), FRAME, verts=16), g)
    put(cone('ArcBinLid', .28, .2, .12, (6.7, -1.0, .86), PINK, verts=16), g)
    put(blob('ArcBinSnow', [{'co': (6.7, -1.0, .94), 'r': .12, 'size': (1.6, 1.6, .4)}], SNOW, res=.02, ratio=.5), g)
    CRT = -7.5   # the court's front edge (out to the houses' back yards) and the path's lane out to the street sidewalk
    put(box('ArcCourt', (w + .4, -CRT, .2), (0, CRT / 2, -.07), PAVE, bevel=.02), g)
    put(box('ArcPath', (2.4, 4.45, .2), (7.5, CRT - 2.225, -.07), PAVE, bevel=.02), g)   # to the Street's sidewalk (town x 15, z 11)
    CV2 = Mesher()   # a low granite edge round the court, open where the path and the door are
    CV2.box(((-X2 - .2 + 6.2) / 2, CRT - .05, .06), (6.2 + X2 + .2, .12, .14))
    for sx in (-1, 1): CV2.box((sx * (X2 + .15), CRT / 2, .06), (.12, -CRT, .14))
    CV2.out('ArcCourtEdge', PLINTH, g)
    put(blob('ArcCourtSnow', [{'co': (sx * (X2 - .2), CRT * t, 0), 'r': .2, 'size': (1.4, 2.6, .35)} for sx in (-1, 1) for t in (.35, .8)], SNOW, res=.06, ratio=.4), g)
    for M_, m_, n_ in ((W, BLUE, 'ArcWalls'), (RB, BLUE, 'ArcRibs'), (BB, PLINTH, 'ArcPlinthBand')):
        M_.out(n_, m_, g)
    arcade_inside(g, w, d, X2, T, FL, RZ, CH, IX, IY0, IY1, DR, WIN, r_)
    print('ARCADE_TEXTURED', weather(g, 0.0, 'Arc'), 'materials')
    rig = ARC_RIG[0]
    join_children(g, 'ArcMesh')
    root = item('Town_arcade', ARC_X); g.location = (ARC_X, 0, 0); parent_keep(g, root)
    for (nm, loc, rot) in ARC_SCREENS:   # where arcade.gd puts each cabinet's screen: the empty's -Y (Godot +Z) faces out
        e = empty(nm, (ARC_X + loc[0], loc[1], loc[2]), None); e.rotation_euler = rot; parent_keep(e, root)
    rig.location.x += ARC_X; parent_keep(rig, root)
    L0, LW_, DH = ARC_X + DR[0] + .01, DR[1] - DR[0] - .02, DR[3] - FL - .02
    dp = empty('ShopDoor', (L0, T / 2, FL), root)
    DL = Mesher()
    for (zc, hz) in ((FL + .07, .14), (FL + DH - .06, .12)): DL.box((L0 + LW_ / 2, T / 2, zc), (LW_, .06, hz))
    for xx in (L0 + .05, L0 + LW_ - .05): DL.box((xx, T / 2, FL + DH / 2), (.1, .06, DH))
    DL.out('ArcDoorFrame', FRAME, dp)
    put(box('ArcDoorGlass', (LW_ - .16, .02, DH - .24), (L0 + LW_ / 2, T / 2, FL + DH / 2), GLASS), dp)
    put(box('ArcDoorBar', (LW_ - .3, .05, .05), (L0 + LW_ / 2, T / 2 - .07, FL + 1.05), CHROME), dp)
    letters('ArcDoorPush', 'PUSH', 'Bungee-Regular.ttf', 1.0, .004, (L0 + LW_ / 2, T / 2 - .03, FL + 1.5), N_PINK, dp, width=.4, height=.1)
    empty('ShopLight', (ARC_X, 5.0, CH - .4), root)
    return g


ARC_SCREENS = []   # (empty name, location, rotation) in the building's space, made under the root after the join
ARC_RIG = []       # the claw machine's moving parts (one empty), kept out of the join


def arcade_inside(g, w, d, X2, T, FL, RZ, CH, IX, IY0, IY1, DR, WIN, r_):
    BLACK, NAVY, FRAME, CHROME = (bpy.data.materials[n] for n in ('ArcBlack', 'ArcNavy', 'ArcFrame', 'ArcChrome'))
    WALLIN, CEIL, TBAR, PANEL, BULB = (bpy.data.materials[n] for n in ('ArcWallIn', 'ArcCeiling', 'ArcTBar', 'ArcCeilPanel', 'ArcBulb'))
    N_PURP, N_PINK, N_TEAL, N_BLUE, N_RED, N_YEL = (bpy.data.materials[n] for n in ('ArcNeonPurple', 'ArcNeonPink', 'ArcNeonTeal', 'ArcNeonBlue', 'ArcNeonRed', 'ArcNeonYellow'))
    INK, PURP, PINK = bpy.data.materials['ArcInk'], bpy.data.materials['ArcPurple'], bpy.data.materials['ArcPink']
    GLASS = bpy.data.materials['ClearGlass']
    # ---- the carpet, the inner walls with their neon bands, the drop ceiling, light strings and a mirror ball
    cp = poly('ArcCarpet', [(-IX, IY0, FL), (IX, IY0, FL), (IX, IY1, FL), (-IX, IY1, FL)], [(0, 1, 2, 3)], arc_carpet_mat())
    arc_uv(cp, 2.4); put(cp, g)
    IW = Mesher()
    IW.box((0, IY1 - .02, (FL + CH) / 2), (2 * IX, .04, CH - FL))
    for sx in (-1, 1): IW.box((sx * (IX - .02), d / 2, (FL + CH) / 2), (.04, IY1 - IY0, CH - FL))
    for a_, b_, c_, e_ in rects(-IX, IX, FL, CH, WIN + [DR]): IW.box(((a_ + b_) / 2, IY0 + .02, (c_ + e_) / 2), (b_ - a_, .04, e_ - c_))
    IW.out('ArcInnerWalls', WALLIN, g)
    BS = Mesher()   # a black skirting board round the room
    for sx in (-1, 1): BS.box((sx * (IX - .05), d / 2, FL + .06), (.03, IY1 - IY0, .12))
    BS.box((0, IY1 - .05, FL + .06), (2 * IX, .03, .12))
    BS.out('ArcSkirting', BLACK, g)
    NV, NF, PV_, PF_ = [], [], [], []
    for zz, VV, FF in ((FL + 2.3, NV, NF), (FL + 3.32, PV_, PF_)):   # teal over the cabinets and the claw, pink under the ceiling; the side walls
        for sx in (-1, 1): arc_tube(VV, FF, [(sx * (IX - .06), IY0 + .3, zz), (sx * (IX - .06), IY1 - .3, zz)], .02, n=6)
    put(poly('ArcBandTeal', NV, NF, N_TEAL), g); put(poly('ArcBandPink', PV_, PF_, N_PINK), g)
    put(box('ArcCeiling', (2 * IX, IY1 - IY0, .06), (0, d / 2, CH + .03), CEIL), g)
    TB_ = Mesher()
    for xx in np.arange(-IX + 1.2, IX, 1.2): TB_.box((xx, d / 2, CH - .01), (.03, IY1 - IY0, .025))
    for yy in np.arange(IY0 + .6, IY1, .6): TB_.box((0, yy, CH - .01), (2 * IX, .03, .025))
    TB_.out('ArcTBars', TBAR, g)
    for px_ in (-4.78, .02, 4.82):   # lit panels in the grid's cells
        for py_ in (2.32, 5.32, 8.32): put(box('ArcPanel', (1.15, .55, .02), (px_, py_, CH - .02), PANEL), g)
    SV, SF_ = [], []
    for (sx_, sy_) in ((-5.6, 2.3), (5.6, 4.4), (-5.6, 9.3), (5.6, 9.4), (0, 7.0), (-1.6, 2.4), (1.6, 2.4)):   # purple light strings: a wire spiralling down
        pts = [(sx_ + .1 * math.cos(t * 1.6), sy_ + .1 * math.sin(t * 1.6), CH - .02 - t * .1) for t in np.linspace(0, 10, 40)]
        arc_tube(SV, SF_, pts, .006, n=4)
        for k in range(0, 40, 3): put(ico('ArcBulb', .025, pts[k], BULB, sub=1), g)
    put(poly('ArcStringWire', SV, SF_, BLACK), g)
    put(cone('ArcBallWire', .005, .005, .4, (0, 5.2, CH - .2), BLACK, verts=4), g)
    put(ico('ArcMirrorBall', .2, (0, 5.2, CH - .6), CHROME, sub=2), g)
    for (cx_, cy_) in ((-3.0, 8.8), (3.4, 1.6)): put(ico('ArcCamDome', .09, (cx_, cy_, CH - .01), BLACK, scale=(1, 1, .7), sub=2), g)
    # the neon slogan on the left wall over the cabinets, a GAME ON on the right wall
    letters('ArcSlogan', "DON'T GIVE UP, LEVEL UP", 'Bungee-Regular.ttf', 1.0, .03, (-IX + .07, 5.7, FL + 2.7), N_BLUE, g, width=5.4, height=.3, turn=math.pi / 2)
    letters('ArcGameOn', 'GAME ON', 'Bungee-Regular.ttf', 1.0, .03, (IX - .07, 6.9, FL + 2.68), N_PINK, g, width=2.4, height=.38, turn=-math.pi / 2)
    # ---- the cabinets
    M = {}
    def MM(m): return M.setdefault(m.name, (Mesher(), m))[0]
    SIDES = [mat('ArcCab%d' % k, c, .45) for k, c in enumerate((0x1E1E24, 0xC8382E, 0x2E5FB8, 0xE6B83A, 0x3E9A4E, 0x7A3FB0, 0x8A5A34))]
    MQS = [glow('ArcMarq%d' % k, c, 1.6, .3) for k, c in enumerate((0xFFD36A, 0x7FD8FF, 0xFF7AB8, 0x9CFF8A, 0xFFA34A, 0xC79BFF))]
    BTN = [mat('ArcBtn%d' % k, c, .3) for k, c in enumerate((0xE8342C, 0x2E7BE8, 0xF2C230, 0x3EC060))]
    ARTS = [mat('ArcArt%d' % k, c, .5) for k, c in enumerate((0xF2C230, 0xE8342C, 0x2EB8E8, 0xF07AB0, 0x9CE86A, 0xF2F0EA))]
    COIN = metal('ArcCoinDoor', 0x6E7178, .35)
    PROF = [(-.30, 0), (.40, 0), (.40, 1.86), (-.37, 1.86), (-.37, 1.58), (-.24, 1.54), (-.35, 1.02), (-.52, .98), (-.52, .88), (-.30, .82)]
    def side(Mx, pts, x0, x1, X):
        k0 = len(Mx.v); n = len(pts)
        for xx in (x0, x1):
            for (yy, zz) in pts: Mx.v.append(X((xx, yy, zz)))
        Mx.f.append(tuple(k0 + i for i in range(n))[::-1]); Mx.f.append(tuple(k0 + n + i for i in range(n)))
        for i in range(n): j = (i + 1) % n; Mx.f.append((k0 + i, k0 + j, k0 + n + j, k0 + n + i))
    def cabinet(ox, oy, yaw, k, name, sid):
        c_, s_ = math.cos(yaw), math.sin(yaw)
        def X(p): return (ox + p[0] * c_ - p[1] * s_, oy + p[0] * s_ + p[1] * c_, FL + p[2])
        def B(m, c, size, rx=0.0): MM(m).box(X(c), size, rot=(rx, 0, yaw))
        S, MQ = SIDES[k % len(SIDES)], MQS[(k * 5 + 1) % len(MQS)]
        for (x0, x1) in ((-.37, -.34), (.34, .37)): side(MM(S), PROF, x0, x1, X)
        B(BLACK, (0, .15, .93), (.68, .50, 1.82))                # the body behind the screen
        B(S, (0, -.20, .41), (.68, .20, .80))                    # the kick panel
        B(BLACK, (0, -.23, 1.72), (.68, .26, .28))               # the marquee's housing
        B(MQ, (0, -.364, 1.715), (.66, .012, .23))               # the lit marquee
        letters('ArcMarqText', name, 'Bungee-Regular.ttf', 1.0, .006, X((0, -.373, 1.715)), INK, g, width=.58, height=.12, turn=yaw)
        B(BLACK, (0, -.28, 1.28), (.66, .03, .55), rx=-.23)     # the screen's bezel, leaning back
        B(FRAME, (0, -.41, .925), (.69, .25, .08), rx=.22)       # the control panel
        B(INK, (0, -.535, .9), (.69, .02, .08), rx=.22)          # its front edge
        MM(CHROME).cyl(X((-.16, -.43, 1.0)), .011, .08, n=6)
        put(ico('ArcStick', .03, X((-.16, -.43, 1.05)), BTN[k % 4], sub=1), g)
        for j, bx in enumerate((.02, .1, .18)): MM(BTN[(k + j + 1) % 4]).cyl(X((bx, -.42, .975)), .022, .03, n=12)
        B(COIN, (0, -.305, .52), (.24, .012, .30))               # the coin door, two lit slots
        for bx in (-.05, .05): B(N_RED, (bx, -.312, .58), (.025, .006, .045))
        B(BLACK, (0, -.302, .05), (.68, .006, .1))
        for sx in (-1, 1):   # side art: a big disc and a stripe on each side panel
            put(cone('ArcSideArt', .19, .19, .006, X((sx * .373, .06, 1.2)), ARTS[(k + (sx > 0)) % len(ARTS)], verts=24, rot=(0, math.pi / 2, yaw)), g)
            B(ARTS[(k + 2) % len(ARTS)], (sx * .372, .05, .6), (.006, .62, .08))
        ARC_SCREENS.append(('ArcScreen_' + sid, X((0, -.299, 1.28)), (-.23, 0, yaw)))
    LX = -IX + .42
    k = 0; others = iter(ARC_OTHER)
    for yy in (3.3, 4.25, 5.2, 6.15, 7.1, 8.05):   # along the left wall, facing the room
        cabinet(LX, yy, math.pi / 2, k, next(others), 'x%d' % k); k += 1
    PLAY = {(-1, 1, 4.0): 'cocoa', (-1, 1, 5.9): 'sled', (1, -1, 4.0): 'pancake', (1, -1, 5.9): 'star'}
    for side_ in (-1, 1):   # the two islands, back to back, a spine between them
        xc = side_ * 3.0
        for face in (-1, 1):
            for yy in (4.0, 4.95, 5.9):
                key_ = PLAY.get((side_, face, yy))
                cabinet(xc + face * .41, yy, face * math.pi / 2, k, ARC_GAMES[key_] if key_ else next(others), key_ or 'x%d' % k); k += 1
        put(box('ArcSpine', (.03, 3.0, 2.0), (xc, 4.95, FL + 1.0), BLACK), g)
        NV2, NF2 = [], []
        arc_tube(NV2, NF2, [(xc, 3.45, FL + 2.02), (xc, 6.45, FL + 2.02)], .025, n=6)
        put(poly('ArcSpineNeon', NV2, NF2, N_PURP if side_ < 0 else N_TEAL), g)
    for yy in (5.4, 6.35, 7.3, 8.25):   # along the right wall
        cabinet(IX - .42, yy, -math.pi / 2, k, next(others), 'x%d' % k); k += 1
    for nm, (Mx, m_) in M.items(): Mx.out('ArcCab_' + nm, m_, g)
    # ---- the claw machine (54.jpg): a yellow cabinet, a glass case of plushies, the claw on its gantry (ClawRig, moved by
    # arcade.gd), a lit top; faces the room from the right wall by the front window
    CX_, CY_, CYAW = IX - .5, 3.2, -math.pi / 2
    cc, cs = math.cos(CYAW), math.sin(CYAW)
    def CXf(p): return (CX_ + p[0] * cc - p[1] * cs, CY_ + p[0] * cs + p[1] * cc, FL + p[2])
    YEL, CBLUE, CGREY = mat('ArcClawYellow', 0xF2C21E, .4), mat('ArcClawBlue', 0x5E9ED8, .4), metal('ArcClawGrey', 0x8A8E96, .35)
    CM = {}
    def CB(m, c, size, rx=0.0): CM.setdefault(m.name, (Mesher(), m))[0].box(CXf(c), size, rot=(rx, 0, CYAW))
    CB(YEL, (0, 0, .475), (1.0, .9, .95))
    CB(CBLUE, (0, -.5, .9), (.96, .2, .08), rx=.2)                       # the control panel
    CB(CGREY, (.1, -.452, .55), (.5, .01, .35))                          # the coin plate
    for bx in (-.02, .14): CB(N_RED, (bx, -.46, .62), (.03, .008, .05))
    CB(BLACK, (-.3, -.455, .3), (.3, .01, .28))                          # the prize door's dark opening
    CB(CGREY, (-.3, -.46, .46), (.34, .02, .04))
    for (px_, py_) in ((-.48, -.43), (.48, -.43), (-.48, .43), (.48, .43)): CB(YEL, (px_, py_, 1.5), (.05, .05, 1.1))   # the case's corner posts
    CB(YEL, (0, 0, 2.1), (1.02, .92, .2))                                # the top box
    CB(BLACK, (0, 0, 1.985), (.96, .86, .03))                            # its underside, over the gantry
    for (c, size) in (((0, -.45, 1.5), (.92, .015, 1.06)), ((0, .45, 1.5), (.92, .015, 1.06)), ((-.5, 0, 1.5), (.015, .86, 1.06)), ((.5, 0, 1.5), (.015, .86, 1.06))):
        CB(GLASS, c, size)
    CB(mat('ArcClawFloor', 0x3A2E5A, .8), (0, 0, .955), (.94, .84, .01))
    CB(GLASS, (-.3, -.28, 1.08), (.28, .015, .24)); CB(GLASS, (-.16, -.36, 1.08), (.015, .17, .24))   # the chute's clear box
    for py_ in (-.38, .38): CB(CGREY, (0, py_, 1.95), (.9, .03, .03))   # the gantry rails
    for nm, (Mx, m_) in CM.items(): Mx.out('ArcClaw_' + nm, m_, g)
    put(box('ArcClawMarq', (.92, .01, .16), CXf((0, -.462, 2.1)), glow('ArcClawLit', 0xFFF0A0, 1.8, .3), rot=(0, 0, CYAW)), g)
    letters('ArcClawText', 'PLUSH GRAB', 'Bungee-Regular.ttf', 1.0, .006, CXf((0, -.47, 2.1)), mat('ArcClawRed', 0xD8322A, .5), g, width=.8, height=.11, turn=CYAW)
    put(ico('ArcClawStick', .035, CXf((.25, -.5, 1.0)), BTN[0], sub=1), g)
    put(cone('ArcClawStickShaft', .012, .012, .09, CXf((.25, -.5, .96)), CHROME, verts=6), g)
    put(cone('ArcClawButton', .035, .035, .03, CXf((-.2, -.5, .96)), BTN[0], verts=14), g)
    PLC = [mat('ArcPlush%d' % k, c, .9) for k, c in enumerate((0x8A5A34, 0xF2EEE6, 0xF08AB0, 0x7CC67A, 0xF2C24A, 0x6E9EE0, 0xB07AD8))]
    PLUSH_SPOTS = []
    def plush(at, s, k, parent, name='ArcPlush'):   # a sitting plush: body, head, ears, a snout, two eyes
        x_, y_, z_ = at; m_ = PLC[k % len(PLC)]; out = []
        out.append(ico(name, .05 * s, (x_, y_, z_ + .045 * s), m_, scale=(1, .9, 1.05), sub=2))
        out.append(ico(name, .042 * s, (x_, y_ - .01 * s, z_ + .115 * s), m_, sub=2))
        for sx in (-1, 1): out.append(ico(name, .015 * s, (x_ + sx * .03 * s, y_, z_ + .15 * s), m_, sub=1))
        out.append(ico(name, .016 * s, (x_, y_ - .045 * s, z_ + .105 * s), PLC[1] if k % len(PLC) != 1 else PLC[0], sub=1))
        for sx in (-1, 1): out.append(ico(name, .006 * s, (x_ + sx * .016 * s, y_ - .045 * s, z_ + .13 * s), BLACK, sub=1))
        for o in out: put(o, parent)
        return out
    rr = _r.Random(7)
    for i in range(5):
        for j in range(4):
            if i < 2 and j < 2: continue   # the chute's corner
            lx, ly = -.36 + i * .18 + rr.uniform(-.03, .03), -.3 + j * .2 + rr.uniform(-.03, .03)
            lz = .96 + rr.uniform(0, .05)
            for o in plush((0, 0, 0), 1.5, i * 4 + j, g):   # built at the origin, then turned and moved into the case
                o.location = Vector(CXf((lx + o.location.x, ly + o.location.y, lz + o.location.z)))
            PLUSH_SPOTS.append((lx, ly, lz + .2))
    # the moving parts, in the machine's own frame under one empty (ClawRig) at the gantry's middle
    rig = empty('ClawRig', (0, 0, 0)); RZ0 = 1.93
    CT = Mesher(); CT.box((0, 0, 0), (.12, .12, .05)); CT.box((0, 0, .03), (.9, .04, .02))   # the cart and the bridge it runs on
    cart = poly('NoColClawCart', CT.v, CT.f, CGREY); cart.location = (0, 0, RZ0); put(cart, rig)
    CBL = Mesher(); CBL.cyl((0, 0, -.5), .005, 1.0, n=5)   # 1 m down from its origin on the cart: arcade.gd scales it to the drop
    cab = poly('NoColClawCable', CBL.v, CBL.f, CHROME); cab.location = (0, 0, RZ0); put(cab, cart)
    head = ico('NoColClawHead', .035, (0, 0, RZ0 - .12), CHROME, sub=2); put(head, cart)
    for p in range(3):
        a = p * TAU_ / 3; PM = Mesher()
        PM.box((.0, 0, -.045), (.012, .012, .09)); PM.box((-.012, 0, -.095), (.03, .012, .012))
        pr = poly('NoColClawProng%d' % p, PM.v, PM.f, CHROME)
        pr.location = (.03 * math.cos(a), .03 * math.sin(a), RZ0 - .13); pr.rotation_euler = (0, -.35, a)
        put(pr, head)
    hp = empty('ClawPlush', (0, 0, RZ0 - .36)); put(hp, head)   # shown only while the claw carries a prize
    plush((0, 0, RZ0 - .36), 1.5, 3, hp, 'NoColClawPlush')
    for i, (lx, ly, lz) in enumerate(PLUSH_SPOTS): put(empty('ClawSpot_%d' % i, (lx, ly, lz)), rig)   # the plushies' tops
    put(empty('ClawChute', (-.3, -.28, 1.3)), rig)
    rig.location = Vector(CXf((0, 0, 0))); rig.rotation_euler = (0, 0, CYAW)   # built at the origin: now into the machine
    ARC_RIG.append(rig)
    # ---- cafeteria tables by the front windows (54.jpg): a blue top on a black frame, four round seats on arms
    TBL, SEAT = mat('ArcTableBlue', 0x6E8EC8, .35), mat('ArcSeatBlue', 0x2E4E9A, .3)
    for tx in (-4.4, 4.4):
        ty = 1.45
        put(box('ArcTableTop', (1.5, .72, .04), (tx, ty, FL + .73), TBL, bevel=.012), g)
        TF_ = Mesher()
        TF_.box((tx, ty, FL + .7), (1.2, .06, .03)); TF_.box((tx, ty, FL + .38), (.06, .06, .66))
        for sx in (-1, 1):
            TF_.box((tx + sx * .45, ty, FL + .24), (.05, 1.3, .04))   # the arms out to the seats
            for sy in (-1, 1): TF_.box((tx + sx * .45, ty + sy * .62, FL + .2), (.05, .05, .4)); TF_.box((tx + sx * .45, ty + sy * .62, FL + .02), (.14, .14, .03))
        TF_.out('ArcTableFrame', BLACK, g)
        for sx in (-1, 1):
            for sy in (-1, 1):
                put(cone('ArcSeat', .2, .19, .05, (tx + sx * .45, ty + sy * .66, FL + .44), SEAT, verts=20), g)
                put(box('ArcSeatBack', (.36, .03, .3), (tx + sx * .45, ty + sy * .86, FL + .66), SEAT, rot=(sy * .12, 0, 0), bevel=.012), g)
    put(cone('ArcCan', .033, .033, .12, (4.0, 1.5, FL + .81), mat('ArcCanRed', 0xC8302A, .3), verts=12), g)
    # ---- the token machine in the front left corner
    TX_, TY_ = -IX + .3, 1.1
    put(box('ArcTokenBox', (.5, .62, 1.65), (TX_, TY_, FL + .825), NAVY, bevel=.02), g)
    put(box('ArcTokenLit', (.01, .5, .3), (TX_ + .255, TY_, FL + 1.42), N_YEL), g)
    letters('ArcTokenText', 'TOKENS', 'Bungee-Regular.ttf', 1.0, .005, (TX_ + .262, TY_, FL + 1.42), INK, g, width=.42, height=.12, turn=math.pi / 2)
    put(box('ArcTokenBill', (.02, .2, .06), (TX_ + .26, TY_ - .1, FL + 1.1), BLACK), g)
    put(box('ArcTokenTray', (.12, .24, .1), (TX_ + .29, TY_, FL + .7), CHROME), g)
    # ---- the prize counter: a glass case of small prizes, a wall of plushies, PRIZES and TICKET REDEMPTION in neon
    CY0, CY1, CXH = 9.55, 10.15, 3.4
    PC = Mesher(); PCT = Mesher()
    PC.box((0, (CY0 + CY1) / 2, FL + .18), (2 * CXH, CY1 - CY0, .36))
    for sx in (-1, 1):
        for py_ in (CY0, CY1): PCT.box((sx * CXH, py_, FL + .68), (.03, .03, .66))
    for py_ in (CY0, CY1): PCT.box((0, py_, FL + 1.01), (2 * CXH, .03, .03))
    for sx in (-1, 1): PCT.box((sx * CXH, (CY0 + CY1) / 2, FL + 1.01), (.03, CY1 - CY0, .03))
    PC.out('ArcCaseBase', NAVY, g); PCT.out('ArcCaseFrame', CHROME, g)
    for (c, size) in (((0, CY0, FL + .68), (2 * CXH, .012, .64)), ((0, (CY0 + CY1) / 2, FL + 1.01), (2 * CXH, CY1 - CY0, .012)),
                      ((-CXH, (CY0 + CY1) / 2, FL + .68), (.012, CY1 - CY0, .64)), ((CXH, (CY0 + CY1) / 2, FL + .68), (.012, CY1 - CY0, .64)),
                      ((0, (CY0 + CY1) / 2, FL + .66), (2 * CXH - .05, CY1 - CY0 - .05, .012))):
        put(box('ArcCaseGlass', size, c, GLASS), g)
    TOYS = [mat('ArcToy%d' % k, c, .4) for k, c in enumerate((0xE8342C, 0x2E7BE8, 0xF2C230, 0x3EC060, 0xF07AB0, 0xB07AD8, 0xF2F0EA))]
    for i, xx in enumerate(np.arange(-CXH + .25, CXH - .1, .3)):   # small prizes on the case's two levels
        for lvl, zz in enumerate((FL + .37, FL + .67)):
            t_ = (i * 3 + lvl) % 5; m_ = TOYS[(i + lvl * 3) % len(TOYS)]; py_ = (CY0 + CY1) / 2 + r_.uniform(-.1, .1)
            if t_ == 0: put(ico('ArcBall', .045, (xx, py_, zz + .045), m_, sub=2), g)                                   # a bouncy ball
            elif t_ == 1: put(box('ArcCandy', (.14, .05, .09), (xx, py_, zz + .045), m_, bevel=.008), g)              # a box of candy
            elif t_ == 2: put(torus('ArcRing', .035, .008, (xx, py_, zz + .01), m_, seg=12, ring=4), g)               # a ring
            elif t_ == 3:                                                                                             # a toy car
                put(box('ArcToyCar', (.14, .07, .04), (xx, py_, zz + .035), m_, bevel=.01), g)
                put(box('ArcToyCarTop', (.07, .06, .03), (xx - .01, py_, zz + .065), m_, bevel=.008), g)
            else: put(cone('ArcYoyo', .04, .04, .03, (xx, py_, zz + .045), m_, verts=14, rot=(math.pi / 2, 0, 0)), g)  # a yo-yo
    put(box('ArcTicketEater', (.36, .32, .32), (-2.4, (CY0 + CY1) / 2, FL + 1.18), NAVY, bevel=.02), g)
    put(box('ArcTicketSlot', (.2, .01, .02), (-2.4, CY0 + .14, FL + 1.25), BLACK), g)
    put(box('ArcTicketLed', (.18, .01, .06), (-2.4, CY0 + .14, FL + 1.3), N_RED), g)
    put(box('ArcRegister', (.4, .34, .2), (2.2, (CY0 + CY1) / 2, FL + 1.12), BLACK, bevel=.02), g)
    put(box('ArcRegisterScreen', (.24, .03, .12), (2.2, CY0 + .2, FL + 1.3), N_TEAL, rot=(-.4, 0, 0)), g)
    TK = mat('ArcTicketOrange', 0xF08A3A, .6)
    for k in range(4): put(box('ArcTicketRoll', (.16, .16, .06), (1.2 + k * .02, (CY0 + CY1) / 2, FL + 1.05 + k * .06), TK, rot=(0, 0, k * .3)), g)
    PW = Mesher(); PS = Mesher()   # the prize wall: purple pegboard, white shelves
    PW.box((0, IY1 - .04, FL + 1.95), (11.0, .03, 2.3))
    for zz in (FL + 1.15, FL + 1.85, FL + 2.55): PS.box((0, IY1 - .2, zz), (10.8, .34, .03))
    PW.out('ArcPrizeWall', PURP, g); PS.out('ArcPrizeShelves', mat('ArcShelfWhite', 0xEDEBE4, .5), g)
    for row, zz in enumerate((FL + 1.165, FL + 1.865, FL + 2.565)):
        for i, xx in enumerate(np.arange(-5.0, 5.05, .62 if row < 2 else .78)):
            plush((xx, IY1 - .22, zz), 2.6 if row == 2 else 2.0, i * 3 + row, g)
    for xx in (-5.2, 5.2): put(box('ArcBigBearBox', (.5, .4, .7), (xx, IY1 - .3, FL + .35), mat('ArcGiftBox', 0xE8342C, .6), bevel=.02), g)
    letters('ArcPrizes', 'PRIZES', 'Bungee-Regular.ttf', 1.0, .03, (0, IY1 - .08, FL + 3.12), N_PINK, g, width=2.6, height=.32)
    put(box('ArcRedeemBoard', (3.4, .05, .4), (0, CY0 - .55, CH - .38), NAVY), g)
    for sx in (-1, 1): put(cone('ArcRedeemWire', .004, .004, .18, (sx * 1.5, CY0 - .55, CH - .09), BLACK, verts=4), g)
    letters('ArcRedeem', 'TICKET REDEMPTION', 'Bungee-Regular.ttf', 1.0, .02, (0, CY0 - .58, CH - .38), N_YEL, g, width=3.1, height=.18)
    # two gumball machines in the back right corner
    for k, gx in enumerate((5.9, 6.5)):
        put(lathe_('ArcGumStand', [(.12, 0), (.12, .04), (.04, .06), (.04, .8), (.13, .84), (.13, .98)], mat('ArcGumRed', 0xC8302A, .35), seg=16, at=(gx, 10.9, FL)), g)
        put(ico('ArcGumGlobe', .17, (gx, 10.9, FL + 1.13), GLASS, sub=2), g)
        for j in range(9):
            a = j * 2.4; put(ico('ArcGum', .028, (gx + .08 * math.cos(a), 10.9 + .08 * math.sin(a), FL + 1.02 + (j % 3) * .06), TOYS[(j + k) % len(TOYS)], sub=1), g)
        put(ico('ArcGumCap', .06, (gx, 10.9, FL + 1.31), mat('ArcGumRed', 0xC8302A, .35), sub=1), g)
