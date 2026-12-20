# The church at the end of Church Lane (Maplewood Falls Community Church), exec'd by town_map.py: its helpers (mat, glow,
# metal, Mesher, lap, letters, lathe_, rects, weather, join_children, chimney, lantern, wreath, shrub, FND...) are already
# defined. Christian, 2026-12-13, from his photos of white country churches (a clapboard nave under a steep metal roof,
# a square front tower with a belfry and a spire, pointed windows, red steps) and of a church inside (pic 5: a white ribbed
# vault on slender columns, dark oak pews either side of the aisle, a panelled apse with a white and gilt altar under
# pinnacles, side altars, hanging lanterns). Walk-in like the shops (shop_church.tscn, church.gd rings the bell each hour).
CH_X = 600   # its model's spot in the blend (Town_church, shop_church.tscn)
CH_TD = 3.4  # the tower's depth: the door is at y 0, the nave's front wall at y CH_TD
CH_RIG = []  # the bell on its headstock (one empty, BellPivot), kept out of the join: church.gd swings it


def ch_stain_tex(w=192, h=384, seed=5):
    """Stained glass for a pointed window: jewel-coloured panes in dark leading, a border of small squares and a round
    medallion of petals near the top. UV (0..1, 0..1) covers the window from sill to point."""
    rng = np.random.default_rng(seed); yy, xx = np.mgrid[0:h, 0:w].astype(float)
    u, v = xx / w, 1 - yy / h
    PAL = np.array([(.13, .25, .62), (.62, .12, .14), (.86, .62, .16), (.16, .45, .24), (.42, .2, .55), (.2, .5, .7), (.8, .42, .18)])
    sx_, sy_ = np.meshgrid(np.linspace(.08, .92, 5), np.linspace(.04, .96, 11))
    seeds = np.stack([sx_.ravel() + rng.uniform(-.07, .07, sx_.size), sy_.ravel() + rng.uniform(-.03, .03, sy_.size)], 1)
    d = (u[..., None] - seeds[:, 0]) ** 2 * 4 + (v[..., None] - seeds[:, 1]) ** 2   # panes taller than wide
    o = np.argsort(d, axis=2); d1 = np.take_along_axis(d, o[..., :1], 2)[..., 0]; d2 = np.take_along_axis(d, o[..., 1:2], 2)[..., 0]
    cols = PAL[rng.integers(0, len(PAL), len(seeds))] * rng.uniform(.75, 1.15, (len(seeds), 1))
    img = cols[o[..., 0]]
    lead = (np.sqrt(d2) - np.sqrt(d1)) < .012
    # the medallion: a gold ring, red and blue petals, a white heart
    cx, cy = .5, .66; r = np.hypot((u - cx) * 1.0, (v - cy) * .5); th = np.arctan2(v - cy, u - cx)
    med = r < .3
    petal = (np.cos(8 * th) * .5 + .5) > .45
    img = np.where((med & (r > .1))[..., None], np.where(petal[..., None], (.7, .12, .14), (.14, .26, .66)), img)
    img = np.where((med & (r > .26))[..., None], (.88, .66, .2), img)
    img = np.where((r < .1)[..., None], (.95, .9, .75), img)
    lead |= np.abs(r - .3) < .012; lead |= np.abs(r - .26) < .008; lead |= np.abs(r - .1) < .008
    lead |= med & (r > .1) & (r < .26) & (np.abs(np.sin(4 * th)) < .06)
    # the border: small squares in blue and gold, leaded
    bd = (u < .08) | (u > .92) | (v < .04)
    sq = ((np.floor(v * 26) + np.floor(u * 12)) % 2) > 0
    img = np.where(bd[..., None], np.where(sq[..., None], (.86, .62, .16), (.13, .25, .62)), img)
    lead |= np.abs(u - .08) < .01; lead |= np.abs(u - .92) < .01; lead |= np.abs(v - .04) < .005
    lead |= bd & ((np.abs((v * 26) % 1 - .5) > .45) | (np.abs((u * 12) % 1 - .5) > .46))
    img = img * (.85 + .15 * rng.random((h, w, 1)))   # the glass's own streaks
    img = np.where(lead[..., None], (.05, .045, .04), img)
    return np.clip(img, 0, 1)


def ch_stain_mats():
    t = ch_stain_tex()
    out = []
    for nm, k, em in (('ChurchStainIn', 1.0, 1.25), ('ChurchStainOut', .5, .4)):   # inside: daylight through it; outside: duller glass
        m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree
        b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
        ti = nt.nodes.new('ShaderNodeTexImage'); ti.image = _arc_img(nm + 'Glass', t * k)
        nt.links.new(ti.outputs['Color'], b.inputs['Base Color']); nt.links.new(ti.outputs['Color'], b.inputs['Emission Color'])
        b.inputs['Emission Strength'].default_value = em; b.inputs['Roughness'].default_value = .15
        out.append(m)
    return out


def ch_arch(x0, x1, zs, rise, n=8):
    """A pointed arch's curve from (x1, zs) up to the point and down to (x0, zs): two arcs meeting at the top."""
    a = (x1 - x0) / 2; xm = (x0 + x1) / 2
    R = (a * a + rise * rise) / (2 * a); cr = xm + a - R; cl = xm - a + R
    t1 = math.acos(max(-1.0, min(1.0, (xm - cr) / R)))
    right = [(cr + R * math.cos(t1 * k / n), zs + R * math.sin(t1 * k / n)) for k in range(n + 1)]
    left = [(cl - R * math.cos(t1 * k / n), zs + R * math.sin(t1 * k / n)) for k in range(n, -1, -1)]
    return right + left[1:]


def ch_window(x0, x1, zb, zs, rise, n=8):   # a pointed window's outline: the sill, up the right jamb, the arch, down the left
    return [(x0, zb), (x1, zb)] + ch_arch(x0, x1, zs, rise, n)


def ch_face(M, pts, plane, at, out, uv=None):
    """A flat outline (u, v) on a plane ('x': at is x, u is y; 'y': at is y, u is x), v up, its face toward `out` (+1/-1
    along the plane's axis), added to M (a Mesher). uv: (u0, u1, v0, v1) maps it 0..1 (the stained glass)."""
    k = len(M.v)
    for (pu, pv) in pts: M.v.append((at, pu, pv) if plane == 'x' else (pu, at, pv))
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    # anticlockwise in (u, v) faces +x on an 'x' plane and -y on a 'y' plane
    fwd = (area > 0) == ((out > 0) if plane == 'x' else (out < 0))
    M.f.append(tuple(range(k, k + len(pts)))[::(1 if fwd else -1)])
    if uv is not None: M.uvs = getattr(M, 'uvs', {}); M.uvs[len(M.f) - 1] = (pts, uv, fwd)


def ch_prism(M, pts, plane, a0, a1):
    """An outline (u, v) as a slab from a0 to a1 along the plane's axis ('x' or 'y', as ch_face), into M."""
    k = len(M.v); n = len(pts)
    for at in (a0, a1):
        for (pu, pv) in pts: M.v.append((at, pu, pv) if plane == 'x' else (pu, at, pv))
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    ccw = area > 0
    cap0, cap1 = tuple(range(k, k + n)), tuple(range(k + n, k + 2 * n))
    if plane == 'x': M.f += [cap0[::-1] if ccw else cap0, cap1 if ccw else cap1[::-1]]
    else: M.f += [cap0 if ccw else cap0[::-1], cap1[::-1] if ccw else cap1]
    for i in range(n):
        j = (i + 1) % n; q = (k + i, k + j, k + n + j, k + n + i)
        M.f.append(q if (ccw == (plane == 'y')) else q[::-1])


def ch_out_uv(M, name, m, parent):
    """Mesher.out for the stained panes: each face mapped 0..1 over its window (ch_face uv)."""
    if not M.v: return
    o = poly(name, M.v, M.f, m); me = o.data; uvl = me.uv_layers.new(name='UVMap')
    for fi, p_ in enumerate(me.polygons):
        if fi not in M.uvs: continue
        pts, (u0, u1, v0, v1), fwd = M.uvs[fi]
        seq = pts if fwd else pts[::-1]
        for li, (pu, pv) in zip(p_.loop_indices, seq): uvl.data[li].uv = ((pu - u0) / (u1 - u0), (pv - v0) / (v1 - v0))
    put(o, parent)


def church_bld(key, front, f, w, d, seed=1):
    """Maplewood Falls Community Church. Outside: white lap siding on a stone base, a steep standing-seam metal roof, a
    square front tower (double red doors under a stained transom, a round window, a cornice, an open belfry with the bell
    on its headstock, an eight-sided spire with a gilt cross), tall pointed stained-glass windows down both sides, a
    panelled apse at the back, a brick chimney, red steps with white rails, lanterns, a wreath, a notice board and snow.
    Inside (pic 5): a white pointed vault with ribs over the nave on slender white columns and pointed arcades, flat
    aisles, cream plaster over oak wainscot, an oak floor with a red runner, oak pews either side, hanging brass lanterns,
    a raised chancel behind a rail with the pulpit and lectern, the high altar under a white and gilt reredos in a
    wood-panelled apse, two side altars, a hymn board, and a rack of votive candles (church.gd: the counter)."""
    g = empty('ChurchBody', (0, 0, 0)); r_ = _r.Random(seed)
    SID, TRIM, PLAST = mat('ChurchSiding', 0xEFECE4, .8), mat('ChurchTrim', 0xF7F5EF, .7), mat('ChurchPlaster', 0xF1EBDD, .85)
    OAK, OAKD, FLOOR = mat('ChurchOak', 0x6A4226, .6), mat('ChurchOakDark', 0x3E2616, .6), mat('ChurchFloor', 0x8A6038, .7)
    STON, ROOF, RED = mat('ChurchStone', 0x9A958C, .9), mat('ChurchRoof', 0x5C636C, .45), mat('ChurchStepRed', 0x9A2E26, .7)
    DOORM, CARP, ALT = mat('ChurchDoor', 0x8E2A26, .55), mat('ChurchCarpet', 0x7A1E24, .95), mat('ChurchAltar', 0xF4F0E6, .5)
    APSE, NICHE, BOOK = mat('ChurchApse', 0x7A5232, .6), mat('ChurchNiche', 0x2C3E6A, .6), mat('ChurchHymnal', 0x23406E, .7)
    GOLD, BRASS, IRON = metal('ChurchGold', 0xC9A04A, .3), metal('ChurchBrass', 0xB08A48, .35), mat('LanternIron', 0x2A2826, .5)
    BRONZE = metal('ChurchBronze', 0x8C6A3A, .35)
    LAMP, FLAME, ROSE = glow('ChurchLanternGlass', 0xFFD596, 2.4, .2), glow('ChurchFlame', 0xFFC860, 4.0, .3), glow('ChurchRose', 0xF0C070, 1.2, .2)
    STAIN_IN, STAIN_OUT = ch_stain_mats()
    X2, T, FL, TD = w / 2, .22, FND + .45, CH_TD
    TW = 1.8                                   # the tower's half width
    NL = d - TD - 2.6                          # the nave's length, then the apse (2.6 deep)
    Y1 = TD + NL                               # the nave's back wall
    EZ = FL + 5.4                              # the walls' top, the eaves
    RIDGE = EZ + X2                            # a 45 degree roof
    IX, IY0, IY1 = X2 - T, TD + T, Y1 - T      # inside the nave
    CX, CZ = 3.55, FL + 3.7                    # the columns' line and their capitals' top
    VZ = CZ + 1.3                              # the aisles' flat ceilings, and where the nave's vault springs
    VR = 4.0                                   # the vault's rise
    COLY = [TD + 1.4 + 2.4 * k for k in range(7)]
    WINY = [(COLY[k] + COLY[k + 1]) / 2 for k in range(5)]   # a window in each bay
    WW, WB, WS, WRZ = 1.0, FL + 1.5, FL + 3.5, .62           # window: width, sill, spring, rise of its point
    DW, DH = 1.8, 2.55                         # the tower's double door
    AW = 2.2                                   # the apse's inner half width
    BZ0 = RIDGE + .2                           # the belfry's floor (just over the nave's ridge)
    W_, LN, TR, ST, GL_O, GL_I, OK_, OKD, PL, RF, SN, RD, GD, BR = (Mesher() for _ in range(14))
    # ---- the stone base, the floors
    ST.box((0, (TD + Y1) / 2, (FL - .5) / 2), (w + .14, Y1 - TD + .14, FL + .5))
    ST.box((0, TD / 2, (FL - .5) / 2), (2 * TW + .14, TD + .14, FL + .5))
    ST.box((0, Y1 + 1.3, (FL - .5) / 2), (2 * AW + 2 * T + .14, 2.74, FL + .5))
    put(box('ChurchFloorBoards', (2 * IX, Y1 - TD - 2 * T + .02, .04), (0, (TD + Y1) / 2, FL - .02), FLOOR), g)
    put(box('ChurchFloorBoards', (2 * TW - 2 * T, TD - T, .04), (0, (TD - T) / 2 + T / 2, FL - .02), FLOOR), g)
    # ---- the nave's walls: boxes of siding, lined inside with plaster; the front (in the tower) and back (the apse) open
    NFH = [(-1.0, 1.0, FL, FL + 2.9)]                                     # the nave's front wall: into the vestibule
    AH = [(-AW, AW, FL, FL + 5.6)]                                       # the back wall: the apse's arch
    for sx in (-1, 1): W_.box((sx * (X2 - T / 2), (TD + Y1) / 2, (FL - .1 + EZ) / 2), (T, Y1 - TD, EZ - FL + .1))
    gable = lambda x_: EZ + X2 - abs(x_)
    for yy, holes in ((TD + T / 2, NFH), (Y1 - T / 2, AH)):
        for a_, b_, c_, e_ in rects(-X2, X2, FL - .1, EZ, holes): W_.box(((a_ + b_) / 2, yy, (c_ + e_) / 2), (b_ - a_, T, e_ - c_))
        ch_prism(W_, [(-X2, EZ), (X2, EZ), (0, RIDGE)], 'y', yy - T / 2, yy + T / 2)
    for sx in (-1, 1): PL.box((sx * (IX - .008), (TD + Y1) / 2, (FL + VZ) / 2), (.016, Y1 - TD - 2 * T, VZ - FL))
    for yy, sg, holes in ((IY0 + .008, 1, NFH), (IY1 - .008, -1, AH)):
        for a_, b_, c_, e_ in rects(-IX, IX, FL, EZ, holes): PL.box(((a_ + b_) / 2, yy, (c_ + e_) / 2), (b_ - a_, .016, e_ - c_))
        ch_prism(PL, [(-IX, EZ), (IX, EZ), (0, EZ + IX)], 'y', yy - .008, yy + .008)
    # outside: lap siding, corner boards, a water table, frieze boards and rakes
    side_holes = [(wy - WW / 2 - .1, wy + WW / 2 + .1, WB - .1, WS + WRZ + .15) for wy in WINY]
    for sx in (-1, 1): lap(LN, TD, Y1, sx * (X2 + .012), FL - .1, EZ, holes=side_holes, axis='y')
    fwin = [(sx * 3.7 - .5, sx * 3.7 + .5, WB - .1, WS + WRZ + .15) for sx in (-1, 1)]
    lap(LN, -X2, X2, TD - .012, FL - .1, RIDGE - .1, holes=fwin + [(-TW - .05, TW + .05, 0, 99)], width=lambda z_: X2 if z_ < EZ else X2 - (z_ - EZ))
    lap(LN, -X2, X2, Y1 + .012, FL - .1, RIDGE - .1, holes=[(-AW - T - .05, AW + T + .05, 0, FL + 6.4)] + fwin, width=lambda z_: X2 if z_ < EZ else X2 - (z_ - EZ))
    for sx in (-1, 1):
        for yy in (TD, Y1): TR.box((sx * (X2 + .02), yy + (.02 if yy == TD else -.02) * -1, (FL + EZ) / 2), (.16, .16, EZ - FL + .1))
        TR.box((sx * (X2 + .03), (TD + Y1) / 2, EZ - .18), (.05, Y1 - TD + .1, .3))   # the frieze board
        TR.box((sx * (X2 + .04), (TD + Y1) / 2, FL - .05), (.06, Y1 - TD + .1, .12))  # the water table
    for yy, sg in ((TD - .03, -1), (Y1 + .03, 1)):
        for sx in (-1, 1):
            L_ = (X2 + .45) * math.sqrt(2); mx = sx * (X2 + .45) / 2
            TR.box((mx, yy, gable(mx) - .12), (L_, .06, .22), (0, sx * math.pi / 4, 0))
    # ---- the roof: two standing-seam planes with their snow, icicles along the eaves
    RL = (X2 + .5) * math.sqrt(2)
    for sx in (-1, 1):
        cx_, cz_ = sx * (X2 + .5) / 2, RIDGE + .1 - (X2 + .5) / 2
        RF.box((cx_, (TD + Y1) / 2, cz_), (RL, Y1 - TD + .7, .1), (0, sx * math.pi / 4, 0))
        for yy in np.arange(TD - .3, Y1 + .35, .5):
            RF.box((cx_ + sx * .035, yy, cz_ + .035), (RL - .05, .03, .05), (0, sx * math.pi / 4, 0))
        SN.box((cx_ - sx * .177 + sx * .07, (TD + Y1) / 2, cz_ + .177 + .07), (RL * .86, Y1 - TD + .5, .08), (0, sx * math.pi / 4, 0))
    RF.box((0, (TD + Y1) / 2, RIDGE + .17), (.22, Y1 - TD + .7, .1))   # the ridge cap
    iv_, if_ = [], []
    for sx in (-1, 1): icicles(iv_, if_, [(sx * (X2 + .42), yy, EZ - .42) for yy in np.arange(TD + .2, Y1 - .1, .28)], r_)
    put(poly('ChurchIcicles', iv_, if_, mat('Icicle', 0xDCEBF5, .1)), g)
    # ---- the apse: a panelled bay behind the altar under its own hipped roof
    AY1 = Y1 + 2.6; AZ = FL + 6.2
    for sx in (-1, 1): W_.box((sx * (AW + T / 2), (Y1 + AY1) / 2, (FL - .1 + AZ) / 2), (T, AY1 - Y1, AZ - FL + .1))
    W_.box((0, AY1 - T / 2, (FL - .1 + AZ) / 2), (2 * AW + 2 * T, T, AZ - FL + .1))
    for sx in (-1, 1): lap(LN, Y1, AY1, sx * (AW + T + .012), FL - .1, AZ, axis='y')
    lap(LN, -AW - T, AW + T, AY1 + .012, FL - .1, AZ, holes=[(-.45, .45, FL + 3.0, FL + 4.6)])
    for sx in (-1, 1): TR.box((sx * (AW + T + .02), AY1 + .02, (FL + AZ) / 2), (.14, .14, AZ - FL))
    put(box('ChurchApseRoof', (2 * AW + 2 * T + .7, AY1 - Y1 + .4, .1), (0, (Y1 + AY1) / 2 + .2, AZ + .45), ROOF, rot=(-.42, 0, 0)), g)
    put(box('ChurchApseRoofSnow', (2 * AW + 2 * T + .5, AY1 - Y1 + .1, .08), (0, (Y1 + AY1) / 2 + .2, AZ + .55), SNOW, rot=(-.42, 0, 0)), g)
    # the apse inside: oak panelling, a coffered wooden ceiling, a pointed wooden arch round its opening
    for sx in (-1, 1): OK_.box((sx * (AW - .01), (Y1 + AY1) / 2, (FL + AZ) / 2), (.02, AY1 - Y1, AZ - FL))
    OK_.box((0, AY1 - T - .01, (FL + AZ) / 2), (2 * AW, .02, AZ - FL))
    for u in np.arange(-AW + .18, AW, .18): OKD.box((u, AY1 - T - .025, (FL + AZ) / 2), (.02, .01, AZ - FL))
    for sx in (-1, 1):
        for u in np.arange(Y1 + .1, AY1 - T, .18): OKD.box((sx * (AW - .025), u, (FL + AZ) / 2), (.01, .02, AZ - FL))
    put(box('ChurchCeilingApse', (2 * AW, AY1 - Y1, .08), (0, (Y1 + AY1) / 2 - .1, FL + 5.66), APSE), g)
    ap = ch_arch(-AW, AW, FL + 4.2, 1.4, 10)
    ch_prism(OK_, [(AW, FL + 5.65)] + ap + [(-AW, FL + 5.65)], 'y', Y1 - T - .06, Y1 + .1)   # the wood over the opening's point
    for sx in (-1, 1): ch_prism(W_, [(Y1, AZ), (AY1, AZ), (Y1, AZ + 1.05)], 'x', sx * (AW + T / 2) - T / 2, sx * (AW + T / 2) + T / 2)   # the lean-to's gable ends
    for sx in (-1, 1): OKD.box((sx * (AW + .06), Y1 - T - .05, (FL + FL + 4.2) / 2), (.16, .12, 4.2))   # the arch's jambs
    arch_band = [(x_ * 1.0, z_) for x_, z_ in ch_arch(-AW - .1, AW + .1, FL + 4.2, 1.45, 10)]
    inner = ch_arch(-AW + .06, AW - .06, FL + 4.2, 1.33, 10)
    ch_prism(OKD, arch_band + inner[::-1], 'y', Y1 - T - .1, Y1 - T - .02)
    # ---- the tower: a hollow vestibule at the bottom, solid above, its walls clad like the nave's
    TZ = RIDGE + .2
    THF = [(-DW / 2, DW / 2, FL, FL + DH)]
    for a_, b_, c_, e_ in rects(-TW, TW, FL - .1, TZ, THF): W_.box(((a_ + b_) / 2, T / 2, (c_ + e_) / 2), (b_ - a_, T, e_ - c_))
    for sx in (-1, 1): W_.box((sx * (TW - T / 2), TD / 2, (FL - .1 + TZ) / 2), (T, TD, TZ - FL + .1))
    W_.box((0, TD / 2, FL + 3.1), (2 * TW, TD, .12))   # the vestibule's ceiling's floor above
    W_.box((0, TD - T / 2, (EZ + TZ) / 2), (2 * TW, T, TZ - EZ))   # its back, over the nave's roof
    put(box('ChurchCeilingVestibule', (2 * TW - 2 * T, TD - T, .04), (0, (TD + T) / 2, FL + 3.02), PLAST), g)
    for sx in (-1, 1): PL.box((sx * (TW - T - .008), (TD + T) / 2, (FL + FL + 3.05) / 2), (.016, TD - T, 3.05))
    for a_, b_, c_, e_ in rects(-TW + T, TW - T, FL, FL + 3.05, THF): PL.box(((a_ + b_) / 2, T + .008, (c_ + e_) / 2), (b_ - a_, .016, e_ - c_))
    tw_holes = THF + [(-.75, .75, FL + 2.65, FL + 3.7), (-.62, .62, FL + 5.05, FL + 6.35)]
    lap(LN, -TW, TW, -.012, FL - .1, TZ - .1, holes=tw_holes)
    for sx in (-1, 1): lap(LN, 0, TD, sx * (TW + .012), FL - .1, TZ - .1, axis='y')
    for sx in (-1, 1):
        for yy in (0, TD): TR.box((sx * (TW + .02), yy - (.02 if yy == 0 else -.02) * (1 if yy == 0 else 0), (FL + TZ) / 2), (.16, .16, TZ - FL))
    for zz in (FL - .05, FL + 4.4, TZ - .1):   # a water table, a belt course, the cornice under the belfry
        TR.box((0, -.04, zz), (2 * TW + .2, .08, .14 if zz != TZ - .1 else .26))
        for sx in (-1, 1): TR.box((sx * (TW + .04), TD / 2, zz), (.08, TD + .08, .14 if zz != TZ - .1 else .26))
    # the doors' surround: pilasters, a head with a pointed stained transom, a round window above
    for sx in (-1, 1): TR.box((sx * (DW / 2 + .1), -.05, FL + DH / 2), (.18, .1, DH + .1))
    TR.box((0, -.06, FL + DH + .1), (DW + .44, .12, .16))
    tp = ch_window(-.7, .7, FL + 2.72, FL + 3.0, .65)
    ch_face(TR, [(x_ * 1.12, FL + 2.68 + (z_ - FL - 2.72) * 1.08) for x_, z_ in tp], 'y', -.03, -1)
    ch_face(GL_O, tp, 'y', -.04, -1, uv=(-.7, .7, FL + 2.72, FL + 3.65))
    for k in range(24):
        a = k * TAU_ / 24
        TR.box((.62 * math.cos(a), -.03, FL + 5.7 + .62 * math.sin(a)), (.17, .06, .08), (0, -a, 0))
    put(cone('ChurchRoundWindow', .56, .56, .02, (0, -.035, FL + 5.7), ROSE, verts=24, rot=(math.pi / 2, 0, 0)), g)
    for a in (0, math.pi / 4, math.pi / 2, 3 * math.pi / 4):
        TR.box((0, -.05, FL + 5.7), (1.08, .02, .035), (0, a, 0))
    # ---- the belfry: four corner posts round pointed openings, a railing, the bell on its headstock, a cornice
    BZ1 = BZ0 + 2.6
    TR.box((0, TD / 2, BZ0 + .05), (2 * TW + .1, TD + .1, .1))
    for sx in (-1, 1):
        for sy in (-1, 1): TR.box((sx * (TW - .22), TD / 2 + sy * (TD / 2 - .22), (BZ0 + BZ1) / 2), (.44, .44, BZ1 - BZ0))
    for plane, half, at_s in (('y', TW - .44, (-.02, TD + .02)), ('x', TD / 2 - .44, (-TW - .02, TW + .02))):
        for at in at_s:
            c0 = TD / 2 if plane == 'x' else 0.0
            sp = [(c0 + half, BZ1)] + [(c0 + u_, z_) for u_, z_ in ch_arch(-half, half, BZ0 + 1.55, .75, 8)] + [(c0 - half, BZ1)]
            a0, a1 = (at - .1, at + .1) if plane == 'y' else (at - .1, at + .1)
            ch_prism(TR, sp, plane, a0, a1)
            for k in range(7):   # the railing's balusters, and its rail
                u_ = -half + (k + .5) * 2 * half / 7
                TR.box((at, c0 + u_, BZ0 + .45) if plane == 'x' else (u_, at, BZ0 + .45), (.06, .06, .7))
            TR.box((at, c0, BZ0 + .82) if plane == 'x' else (0, at, BZ0 + .82), (.1, 2 * half, .07) if plane == 'x' else (2 * half, .1, .07))
    TR.box((0, TD / 2, BZ1 + .12), (2 * TW + .3, TD + .3, .24))
    TR.box((0, TD / 2, BZ1 + .3), (2 * TW + .1, TD + .1, .14))
    for sx in (-1, 1): OKD.box((sx * (TW - .5), TD / 2, BZ0 + 1.55), (.18, .5, 1.1))   # the headstock's frame
    # the spire: eight-sided, standing-seam metal, a snow collar, a gilt ball and cross
    SZ0 = BZ1 + .38
    put(cone('ChurchSpire', TW * 1.02, .05, 6.0, (0, TD / 2, SZ0 + 3.0), ROOF, verts=8, rot=(0, 0, math.pi / 8)), g)
    put(blob('ChurchSpireSnow', [{'co': (TW * .7 * math.cos(a), TD / 2 + TW * .7 * math.sin(a), SZ0 + .35), 'r': .3, 'size': (1.4, 1.4, .45)}
                                 for a in np.linspace(0, TAU_, 8, endpoint=False)], SNOW, res=.07, ratio=.4), g)
    put(ico('ChurchSpireBall', .12, (0, TD / 2, SZ0 + 6.02), GOLD, sub=2), g)
    GD.box((0, TD / 2, SZ0 + 6.6), (.07, .07, 1.0)); GD.box((0, TD / 2, SZ0 + 6.8), (.5, .07, .07))
    # the bell: bronze on a headstock that swings (church.gd), with its clapper
    bz = BZ0 + 1.55
    rig = empty('BellPivot', (0, TD / 2, bz)); CH_RIG.append(rig)
    put(box('NoColBellStock', (2 * TW - 1.3, .3, .22), (0, TD / 2, bz + .1), OAKD), rig)
    bell = lathe_('NoColBell', [(.42, 0), (.40, .05), (.33, .16), (.27, .36), (.25, .55), (.22, .66), (.12, .72), (0, .73)], BRONZE, seg=20, at=(0, TD / 2, bz - .78))
    put(bell, rig)
    put(torus('NoColBellLip', .4, .03, (0, TD / 2, bz - .74), BRONZE, seg=20, ring=5), rig)
    put(cone('NoColBellClapper', .02, .02, .5, (0, TD / 2, bz - .45), IRON, verts=6), rig)
    put(ico('NoColBellClapperBall', .07, (0, TD / 2, bz - .72), IRON, sub=1), rig)
    # ---- the steps: three red-painted ones up to the doors' landing, white rails either side
    for k in range(2):   # two steps and the landing, each a third of the way up
        hk = FL * (k + 1) / 3; y0 = -.8 - .36 * (2 - k)
        RD.box((0, y0 + .18, hk / 2), (2.9, .36, hk))
        SN.box((r_.uniform(-.9, .9), y0 + .1, hk + .02), (r_.uniform(.3, .6), .16, .04))
    RD.box((0, -.4, FL / 2), (2.9, .8, FL))   # the landing
    for sx in (-1, 1):
        for yy, zz in ((-1.48, .9), (-.05, FL + .9)): TR.box((sx * 1.5, yy, zz / 2), (.08, .08, zz))
        TR.box((sx * 1.5, -.765, (FL + 1.8) / 2), (.08, math.hypot(1.43, FL) + .1, .06), (math.atan2(FL, 1.43), 0, 0))
    # ---- the windows: pointed, stained glass in white surrounds; real inside and out (no holes: the glass glows)
    def window(plane, at, out, u0, zb=WB, zs=WS, ww=WW, rz=WRZ, inside=False):
        p = ch_window(u0 - ww / 2, u0 + ww / 2, zb, zs, rz)
        fr = ch_window(u0 - ww / 2 - .12, u0 + ww / 2 + .12, zb - .08, zs, rz + .14)
        ch_face(OK_ if inside else TR, fr, plane, at + out * .006, out)
        ch_face(GL_I if inside else GL_O, p, plane, at + out * .012, out, uv=(u0 - ww / 2, u0 + ww / 2, zb, zs + rz))
        (OKD if inside else TR).box((at + out * .018, u0, (zb + zs + rz) / 2) if plane == 'x' else (u0, at + out * .018, (zb + zs + rz) / 2),
                                    (.012, .03, zs + rz - zb - .05) if plane == 'x' else (.03, .012, zs + rz - zb - .05))   # the mullion
        sill = (at + out * .06, u0, zb - .1) if plane == 'x' else (u0, at + out * .06, zb - .1)
        (OK_ if inside else TR).box(sill, (.12, ww + .36, .06) if plane == 'x' else (ww + .36, .12, .06))
    for wy in WINY:
        for sx in (-1, 1):
            window('x', sx * (X2 + .03), sx, wy)
            window('x', sx * (IX - .016), -sx, wy, inside=True)
    for sx in (-1, 1):
        window('y', TD - .03, -1, sx * 3.7)
        window('y', IY0 + .016, 1, sx * 3.7, inside=True)
        window('y', Y1 + .03, 1, sx * 3.7)
    window('y', AY1 + .03, 1, 0, zb=FL + 3.0, zs=FL + 4.1, ww=.8, rz=.5)
    # ---- inside: the columns, the arcades between them, the aisles' ceilings and the nave's ribbed vault
    for sx in (-1, 1):
        for cy in COLY:
            put(lathe_('ChurchColumn', [(.24, 0), (.24, .14), (.18, .22), (.15, .34), (.14, CZ - FL - .55), (.16, CZ - FL - .42),
                                        (.24, CZ - FL - .16), (.27, CZ - FL - .1), (.27, CZ - FL)], ALT, seg=14, at=(sx * CX, cy, FL)), g)
            put(torus('ChurchColumnRing', .155, .02, (sx * CX, cy, CZ - .5), GOLD, seg=14, ring=4), g)
        ys = [IY0] + COLY + [IY1]
        for k in range(len(ys) - 1):
            y0, y1 = ys[k] + (.0 if k == 0 else .26), ys[k + 1] - (.0 if k == len(ys) - 2 else .26)
            if y1 - y0 < .4: continue
            arc = ch_arch(y0, y1, CZ, min(1.05, (y1 - y0) * .55), 8)   # a pointed arch between two columns, the wall over it
            ch_prism(PL, [(y1, VZ), (y0, VZ)] + arc[::-1], 'x', sx * CX - .16, sx * CX + .16)
    for sx in (-1, 1):
        put(box('ChurchCeilingAisle', (IX - CX - .14, IY1 - IY0, .06), (sx * (CX + IX + .14) / 2, (IY0 + IY1) / 2, VZ - .02), PLAST), g)
        for cy in COLY: TR.box((sx * (CX + IX) / 2, cy, VZ - .07), (IX - CX, .14, .08))
    prof = ch_arch(-CX - .16, CX + .16, VZ, VR, 16)   # right spring, over the top, to the left
    vv, vf = [], []
    for yy in (IY0, IY1):
        for x_, z_ in prof: vv.append((x_, yy, z_))
    n = len(prof)
    for i in range(n - 1): vf.append((i, i + 1, n + i + 1, n + i))
    vault = poly('ChurchCeilingVault', vv, vf, PLAST)
    for p_ in vault.data.polygons: p_.use_smooth = True
    put(vault, g)
    if vault.data.polygons[n // 2].normal.z > 0: vault.data.flip_normals()
    for cy in COLY + [IY0 + .08, IY1 - .08]:   # transverse ribs, and the ridge rib
        outer = ch_arch(-CX - .16, CX + .16, VZ, VR, 16); inn = ch_arch(-CX + .02, CX - .02, VZ, VR - .16, 16)
        ch_prism(TR, outer + inn[::-1], 'y', cy - .08, cy + .08)
    TR.box((0, (IY0 + IY1) / 2, VZ + VR - .06), (.16, IY1 - IY0, .1))
    # the plaster down to an oak wainscot of upright boards, with a cap rail
    for sx in (-1, 1):
        OK_.box((sx * (IX - .02), (IY0 + IY1) / 2, FL + .55), (.03, IY1 - IY0, 1.1))
        for u in np.arange(IY0 + .1, IY1, .16): OKD.box((sx * (IX - .036), u, FL + .55), (.006, .02, 1.05))
        OK_.box((sx * (IX - .045), (IY0 + IY1) / 2, FL + 1.12), (.06, IY1 - IY0, .06))
    for yy, sg in ((IY0 + .02, 1), (IY1 - .02, -1)):
        hole = NFH if sg > 0 else AH
        for a_, b_, c_, e_ in rects(-IX, IX, FL, FL + 1.1, hole):
            OK_.box(((a_ + b_) / 2, yy, (c_ + e_) / 2), (b_ - a_, .03, e_ - c_)); OK_.box(((a_ + b_) / 2, yy + sg * .025, FL + 1.12), (b_ - a_, .06, .06))
    for sx in (-1, 1): OK_.box((sx * 1.06, IY0 + .03, FL + 1.45), (.12, .08, 2.9))   # the doorway's casing into the vestibule
    OK_.box((0, IY0 + .03, FL + 2.95), (2.24, .08, .14))
    # ---- the floor: a red runner up the aisle and across the front, the chancel's platform (red too) and its steps
    PY = Y1 - 3.4                              # the chancel's front edge
    CARP_M = Mesher()
    CARP_M.box((0, (IY0 + PY) / 2, FL + .006), (1.6, PY - IY0, .012))
    CARP_M.box((0, PY - .7, FL + .007), (2 * CX + .4, 1.2, .012))
    CARP_M.box((0, -.6 + TD / 2 + .6, FL + .006), (1.4, TD - T - .2, .012))
    OK_.box((0, (PY + IY1) / 2, FL + .17), (2 * IX, IY1 - PY, .34))
    OK_.box((0, PY - .15, FL + .085), (2 * IX, .3, .17))
    CARP_M.box((0, (PY + IY1) / 2, FL + .346), (2 * IX - .1, IY1 - PY - .05, .012))
    OK_.box((0, (Y1 + AY1) / 2 - .1, FL + .17), (2 * AW, AY1 - Y1 - T + .1, .34))
    OK_.box((0, AY1 - T - .7, FL + .43), (2 * AW, 1.2, .18))
    CARP_M.out('ChurchRunner', CARP, g)
    # the communion rail across the chancel's front, open in the middle: oak rail on white balusters
    for sx in (-1, 1):
        x0, x1 = sx * .8, sx * (CX - .3)
        a, b = min(x0, x1), max(x0, x1)
        OK_.box(((a + b) / 2, PY + .2, FL + .34 + .78), (b - a, .12, .06))
        OK_.box(((a + b) / 2, PY + .2, FL + .34 + .06), (b - a, .16, .08))
        for u in np.arange(a + .06, b, .16): TR.box((u, PY + .2, FL + .34 + .42), (.045, .045, .66))
    # ---- the pews: oak, a seat, a sloped back, a shelf of hymnals on its back, scrolled ends; ten rows each side
    PEND = [(-.30, 0), (.26, 0), (.26, .46), (.2, .5), (-.18, .52), (-.24, .9), (-.3, .98), (-.38, .94), (-.36, .54)]
    for k, py in enumerate(np.arange(IY0 + 1.6, PY - 1.6, .98)):
        for sx in (-1, 1):
            a, b = sorted((sx * .9, sx * (CX - .26)))
            OK_.box(((a + b) / 2, py, FL + .46), (b - a, .44, .05))
            OK_.box(((a + b) / 2, py - .3, FL + .74), (b - a, .04, .46), (.16, 0, 0))
            OK_.box(((a + b) / 2, py - .33, FL + .98), (b - a + .02, .07, .05))
            OK_.box(((a + b) / 2, py - .42, FL + .7), (b - a, .13, .025))
            OKD.box(((a + b) / 2, py + .46, FL + .12), (b - a, .2, .06))   # the kneeler for the row behind
            for x_ in (a, b - .05): ch_prism(OKD, [(py + y_, FL + z_) for y_, z_ in PEND], 'x', x_, x_ + .05)
            for j in range(int((b - a) / .4)):
                if r_.random() < .7:
                    bx = a + .2 + j * .4 + r_.uniform(-.05, .05)
                    BR.box((bx, py - .42, FL + .79), (.13, .17, .16), (r_.uniform(-.1, .1), 0, r_.uniform(-.15, .15)))
    BR.out('ChurchHymnals', BOOK, g)
    # ---- the chancel: the pulpit (left), the lectern (right), and the high altar with its reredos in the apse
    put(lathe_('ChurchPulpit', [(.2, 0), (.2, .3), (.48, .42), (.52, .5), (.52, 1.18), (.58, 1.24), (.58, 1.32), (0, 1.32)], OAK, seg=8, at=(-2.6, PY + 1.3, FL + .34)), g)
    for k in range(8):
        a = k * TAU_ / 8 + TAU_ / 16
        GD.box((-2.6 + .53 * math.cos(a), PY + 1.3 + .53 * math.sin(a), FL + .34 + .85), (.02, .02, .5), (0, 0, a))
    OK_.box((2.6, PY + 1.3, FL + .34 + .55), (.12, .12, 1.1))
    OK_.box((2.6, PY + 1.3, FL + .34 + .05), (.5, .5, .1))
    OK_.box((2.6, PY + 1.2, FL + .34 + 1.15), (.62, .46, .05), (-.38, 0, 0))
    BR.v, BR.f = [], []
    put(box('ChurchLecternBook', (.44, .32, .04), (2.6, PY + 1.2, FL + .34 + 1.2), mat('ChurchBookRed', 0x7A1E24, .7), rot=(-.38, 0, 0)), g)
    AZ0 = FL + .52                                    # the altar's foot
    AYc = AY1 - T - .7
    ALM = Mesher()
    ALM.box((0, AYc, AZ0 + .5), (1.9, .8, 1.0))       # the altar
    ALM.box((0, AYc, AZ0 + 1.02), (2.05, .9, .06))
    for u in (-.62, 0, .62): ch_face(GD, [(u + x_, z_) for x_, z_ in ch_window(-.22, .22, AZ0 + .18, AZ0 + .62, .2)], 'y', AYc - .41, -1)
    RY = AY1 - T - .2                                 # the reredos behind it
    ALM.box((0, RY, AZ0 + 1.25), (2.4, .3, .5))
    NM = Mesher()
    for sx, hw, top in ((0, .42, 3.6), (-.88, .3, 2.6), (.88, .3, 2.6)):
        ALM.box((sx, RY, AZ0 + 1.5 + (top - 1.5) / 2), (2 * hw, .26, top - 1.5))
        ch_face(NM, [(sx + x_, z_) for x_, z_ in ch_window(-hw + .08, hw - .08, AZ0 + 1.6, AZ0 + top - .55, hw * .9)], 'y', RY - .135, -1)
        put(cone('ChurchPinnacle', hw * .7, .02, 1.0 if sx == 0 else .7, (sx, RY, AZ0 + top + (.5 if sx == 0 else .35)), ALT, verts=4, rot=(0, 0, math.pi / 4)), g)
        for dx in (-hw, hw):
            put(cone('ChurchPinnacle', .07, .01, .5, (sx + dx, RY - .1, AZ0 + top + .2), ALT, verts=4, rot=(0, 0, math.pi / 4)), g)
            put(ico('ChurchPinnacleBall', .035, (sx + dx, RY - .1, AZ0 + top + .46), GOLD, sub=1), g)
        put(ico('ChurchPinnacleBall', .05, (sx, RY, AZ0 + top + (1.02 if sx == 0 else .72)), GOLD, sub=1), g)
        GD.box((sx, RY - .14, AZ0 + top - .02), (2 * hw + .04, .04, .05))
        GD.box((sx, RY - .14, AZ0 + 1.52), (2 * hw + .04, .04, .04))
    NM.out('ChurchNicheBack', NICHE, g)
    GD.box((0, RY - .16, AZ0 + 2.5), (.07, .03, .9)); GD.box((0, RY - .16, AZ0 + 2.72), (.42, .03, .07))   # a gilt cross in the middle niche
    for k, sx in enumerate((-.75, -.4, .4, .75)):   # candles on the altar
        put(cone('ChurchCandle', .035, .035, .34 - abs(sx) * .1, (sx, AYc + .15, AZ0 + 1.05 + (.34 - abs(sx) * .1) / 2), ALT, verts=8), g)
        put(cone('ChurchCandleStick', .06, .03, .06, (sx, AYc + .15, AZ0 + 1.08), BRASS, verts=8), g)
        put(ico('ChurchCandleFlame', .022, (sx, AYc + .15, AZ0 + 1.08 + .34 - abs(sx) * .1), FLAME, scale=(1, 1, 1.8), sub=1), g)
    GD.box((0, AYc - .41, AZ0 + .98), (1.9, .02, .05))
    ALM.out('ChurchAltarWork', ALT, g)
    # the two side altars against the back wall, behind the last columns
    for sx in (-1, 1):
        sxa = sx * 4.25; yb = IY1 - .35; FL = FND + .45 + .34   # on the chancel's platform
        SAM = Mesher(); SAM.box((sxa, yb, FL + .5), (1.3, .6, 1.0)); SAM.box((sxa, yb + .15, FL + 1.0 + .9), (1.0, .26, 1.8))
        SAM.out('ChurchSideAltar', ALT, g)
        nm = Mesher(); ch_face(nm, [(sxa + x_, z_) for x_, z_ in ch_window(-.32, .32, FL + 1.3, FL + 2.2, .32)], 'y', yb + .015, -1); nm.out('ChurchNicheBack', NICHE, g)
        put(cone('ChurchPinnacle', .32, .02, .8, (sxa, yb + .15, FL + 3.2), ALT, verts=4, rot=(0, 0, math.pi / 4)), g)
        put(ico('ChurchPinnacleBall', .04, (sxa, yb + .15, FL + 3.62), GOLD, sub=1), g)
        GD.box((sxa, yb - .31, FL + .98), (1.3, .02, .05)); GD.box((sxa, yb + .0, FL + 1.7), (.05, .02, .4)); GD.box((sxa, yb + .0, FL + 1.8), (.22, .02, .05))
        for dx in (-.4, .4):
            put(cone('ChurchCandle', .03, .03, .26, (sxa + dx, yb - .1, FL + 1.13), ALT, verts=8), g)
            put(ico('ChurchCandleFlame', .02, (sxa + dx, yb - .1, FL + 1.28), FLAME, scale=(1, 1, 1.8), sub=1), g)
    FL = FND + .45
    # ---- the hanging lanterns: brass hexagons on chains down the nave, smaller ones in the aisles
    def hang(x_, y_, ztop, zb, s):
        put(cone('ChurchChain', .012, .012, ztop - zb - .9 * s, (x_, y_, (ztop + zb + .9 * s) / 2), IRON, verts=4), g)
        put(cone('ChurchLanternCap', .2 * s, .05 * s, .16 * s, (x_, y_, zb + .82 * s), BRASS, verts=6), g)
        put(cone('ChurchLanternGlass', .16 * s, .16 * s, .48 * s, (x_, y_, zb + .48 * s), LAMP, verts=6), g)
        for k in range(6):
            a = k * TAU_ / 6
            BR.box((x_ + .165 * s * math.cos(a), y_ + .165 * s * math.sin(a), zb + .48 * s), (.025 * s, .025 * s, .5 * s))
        put(cone('ChurchLanternFoot', .18 * s, .03 * s, .16 * s, (x_, y_, zb + .16 * s), BRASS, verts=6), g)
    for wy in WINY:
        hang(0, wy, VZ + VR - .1, FL + 3.4, 1.0)
        for sx in (-1, 1): hang(sx * (CX + IX) / 2, wy, VZ - .05, FL + 3.0, .7)
    BR.out('ChurchLanternFrames', BRASS, g)
    # ---- the hymn board, and the rack of votive candles (church.gd's counter: light one)
    HX = IX - .03
    OK_.box((HX, PY - .9, FL + 2.3), (.05, .7, 1.0))
    for k, nmb in enumerate(('214', '87', '305')):
        letters('ChurchHymnNo', nmb, 'Ultra-Regular.ttf', .3, .006, (HX - .03, PY - .9, FL + 2.6 - k * .3), ALT, g, height=.18, turn=-math.pi / 2)
    VX, VY = (CX + IX) / 2 + .1, PY - .6
    IRM = Mesher()
    IRM.box((VX, VY, FL + .45), (.05, .05, .9))
    for k in range(3):
        IRM.box((VX, VY + k * .12 - .12, FL + .82 + k * .12), (.9, .14, .02))
        for j in range(7):
            cxv = VX - .38 + j * .126; cyv = VY + k * .12 - .12
            put(cone('ChurchVotive', .028, .028, .05, (cxv, cyv, FL + .86 + k * .12), mat('ChurchVotiveCup', 0xB0302A, .3), verts=8), g)
            if (j + k) % 3 != 1: put(ico('ChurchCandleFlame', .014, (cxv, cyv, FL + .905 + k * .12), FLAME, scale=(1, 1, 1.8), sub=1), g)
    IRM.box((VX, VY - .3, FL + .5), (.22, .14, .28))
    IRM.out('ChurchVotiveRack', IRON, g)
    # ---- outside dressing: a lantern each side of the doors, a wreath, a notice board, shrubs, the chimney, drifts
    for sx in (-1, 1): lantern(g, sx * (DW / 2 + .42), -.02, FL + 2.0)
    NB = Mesher()
    for sx in (-1, 1): NB.box((-4.6 + sx * .75, -2.6, .9), (.1, .1, 1.8))
    NB.box((-4.6, -2.6, 1.45), (1.7, .08, .95)); NB.box((-4.6, -2.6, 1.98), (1.85, .3, .08))
    NB.out('ChurchNoticeFrame', TRIM, g)
    put(box('ChurchNoticeFace', (1.5, .02, .78), (-4.6, -2.65, 1.45), mat('ChurchNoticeBlack', 0x1F2A24, .8)), g)
    letters('ChurchNoticeName', 'MAPLEWOOD FALLS', 'Ultra-Regular.ttf', .3, .004, (-4.6, -2.665, 1.7), ALT, g, width=1.3, height=.12)
    letters('ChurchNoticeName2', 'COMMUNITY CHURCH', 'Ultra-Regular.ttf', .3, .004, (-4.6, -2.665, 1.53), ALT, g, width=1.3, height=.1)
    letters('ChurchNoticeTimes', 'SUNDAY 10 AM - ALL WELCOME', 'Ultra-Regular.ttf', .3, .004, (-4.6, -2.665, 1.27), mat('ChurchNoticeGold', 0xE0B860, .5), g, width=1.3, height=.08)
    put(box('ChurchNoticeSnow', (1.8, .32, .06), (-4.6, -2.6, 2.05), SNOW), g)
    chimney(g, X2 - 1.1, Y1 - 3.0, EZ, EZ + 1.2 + 1.3, seed=seed + 7)
    for sx in (-1, 1):
        shrub(g, sx * 2.4, -.6, .25, r=.36); shrub(g, sx * (X2 - .5), TD - .6, .25, r=.34)
    put(blob('ChurchDrift', [{'co': (sx * (X2 + .35), yy, 0), 'r': .3, 'size': (1.2, 2.6, .5)} for sx in (-1, 1) for yy in (TD + 3, Y1 - 4, Y1 + 1.2)]
             + [{'co': (sx * (TW + 1.3), -.4, 0), 'r': .3, 'size': (1.5, 1.0, .45)} for sx in (-1, 1)], SNOW, res=.07, ratio=.4), g)
    for M_, m_, n_ in ((W_, SID, 'ChurchWalls'), (LN, SID, 'ChurchLap'), (TR, TRIM, 'ChurchTrimWork'), (ST, STON, 'ChurchBase'),
                       (PL, PLAST, 'ChurchPlasterWork'), (OK_, OAK, 'ChurchOakWork'), (OKD, OAKD, 'ChurchOakDarkWork'), (RF, ROOF, 'ChurchRoofWork'),
                       (SN, SNOW, 'ChurchRoofSnow'), (RD, RED, 'ChurchSteps'), (GD, GOLD, 'ChurchGilt')):
        M_.out(n_, m_, g)
    ch_out_uv(GL_O, 'ChurchStainedOut', STAIN_OUT, g); ch_out_uv(GL_I, 'ChurchStainedIn', STAIN_IN, g)
    print('CHURCH_TEXTURED', weather(g, 0.0, 'Church'), 'materials')
    join_children(g, 'ChurchMesh')
    root = item('Town_church', CH_X); g.location = (CH_X, 0, 0); parent_keep(g, root)
    rig.location.x += CH_X; parent_keep(rig, root)
    # the left door leaf, hinged at its left edge (DoorSwing swings it in); the right one stands propped open against the
    # vestibule's wall, so the doorway is its full 1.8 m (one 0.9 m leaf was too tight to walk through)
    LW_ = DW / 2 - .01; L0 = CH_X - DW / 2 + .005
    dp = empty('ShopDoor', (L0, T / 2, FL), root)
    dr = empty('ChurchDoorPropped', (CH_X + DW / 2 - .005, T / 2, FL), root)
    for x0_, par in ((L0, dp), (CH_X + .005, dr)):
        DL = Mesher()
        DL.box((x0_ + LW_ / 2, T / 2, FL + DH / 2), (LW_, .07, DH - .01))
        for zc_, hh in ((.55, .7), (1.7, 1.3)):
            for yy in (T / 2 - .045, T / 2 + .045): DL.box((x0_ + LW_ / 2, yy, FL + zc_), (LW_ - .26, .03, hh))
        DL.out('ChurchDoorLeaf', DOORM, par)
        put(ico('ChurchDoorKnob', .04, (x0_ + (LW_ - .1 if par is dp else .1), T / 2 - .06, FL + 1.05), BRASS), par)
        put(ico('ChurchDoorKnob', .04, (x0_ + (LW_ - .1 if par is dp else .1), T / 2 + .06, FL + 1.05), BRASS), par)
    wreath(dp, CH_X - DW / 4, T / 2 - .1, FL + 1.75, r=.2)   # on the leaf that swings, so it goes in with it
    print('CHURCH_DOOR_TEXTURED', weather(dp, CH_X, 'Church'), 'materials')
    weather(dr, CH_X, 'Church'); dr.rotation_euler.z = -1.5   # swung in on its right hinge, flat to the wall
    empty('ShopLight', (CH_X, TD + NL / 2, FL + 4.0), root)
    return g
