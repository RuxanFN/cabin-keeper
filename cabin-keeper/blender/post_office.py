# ---------------------------------------------------------------- Maplewood Falls: the post office (walk-in)
# Run by build_town.py (after the shops and the lettering helpers). Christian's reference (2026-12-08): a little white
# clapboard village post office. A roof of grey shingles runs forward over a porch on two square columns with panelled
# bases; the side walls rise into red-brown parapets that follow the roof and curl at the front. A front gable on the
# roof carries a navy sign (POST OFFICE / MAPLEWOOD FALLS in modelled cream letters), with navy trim at the corners,
# door and windows and red sashes. Snow on the roof (shingles show along the eaves), icicles, a garland on the porch
# beam, wall lanterns, a blue drop box, a planter, a bench, a sled of parcels and the town flag.
# Inside: plank floor, dark beadboard wainscot under sage plaster, a counter with a brass teller grille and two windows
# (STAMPS, PARCELS), brass PO boxes down the left wall, a sorting case and parcel shelves behind the counter, a wood stove,
# a writing desk, a notice board, a postcard spinner, a braided rug, a clock and three pendant lamps.
# Origin at the middle of the front wall on the ground, front facing Blender -Y (Godot +Z), like the shops. "ShopDoor" is
# the door's hinge (shop.gd swings it), "ShopLight" the middle lamp, "Shopkeeper" the clerk's spot behind the counter.
X0 = 200
po = item('Town_post', X0)
W, D, T = 7.0, 6.0, .18        # width, depth, wall thickness
EY, EZ = -2.2, 2.95            # the porch roof's eave: y, top of the roof there
RY, RZ = 2.6, 5.4              # ridge: y, top
SL = (RZ - EZ) / (RY - EY); A = math.atan(SL)
def rz_(y): return RZ - abs(y - RY) * SL          # top of the roof's surface at y
def zp(y): return rz_(y) + .42                     # top of the side parapets
FTOP = rz_(T) - .14                                # the front wall up to the roof's underside
DX, DWd, DHd = -1.75, 1.05, 2.3                    # door: centre, width, height
WXc, WW, WZ0, WZ1 = 1.3, 2.7, .95, 2.45            # front window
FL = .05                                           # floor top
IX = W / 2 - T                                     # inside half width
def P(x, y, z): return (X0 + x, y, z)

import random as _rnd
GN_ = [mat('GarlandNeedle%d' % i, c, .9) for i, c in enumerate((0x2F5D3A, 0x3B6E47, 0x24492E))]
GBOW, GBOWD, GBER, GCONE, GGOLD = (mat('GarlandBow', 0xB0262A, .55), mat('GarlandBowDark', 0x861C20, .6), mat('GarlandBerry', 0xC8312B, .35),
                                   mat('GarlandCone', 0x6B4528, .85), mat('GarlandGold', 0xD9B04A, .3))
def pine_swag(name, anchors, sag, y, z, k=1.0, seed=11):
    """The cabin's mantel garland (build_decor.py Decor_garland) along x: needle sprigs in three greens on a rope, swagged
    between `anchors` (x) with a red velvet bow at each, cranberry clusters, gold beads and a pinecone pair at each low
    point. It hangs from height z on a face at y, out toward -y; k scales it."""
    gr = _rnd.Random(seed); a0, a1 = anchors[0], anchors[-1]
    def rope(t):
        xx = a0 + t * (a1 - a0); i = min(len(anchors) - 2, max(0, int(np.searchsorted(anchors, xx, 'right')) - 1))
        f = (xx - anchors[i]) / (anchors[i + 1] - anchors[i]); return Vector((xx, -sag * math.sin(math.pi * f), 0))
    W_ = lambda v: Vector(P(v.x, y - v.z, z + v.y))
    vs, fs, fm = [], [], []
    N = int((a1 - a0) / (.0104 * k))
    for i in range(N + 1):
        c = rope(i / N)
        for j in range(7):
            a = gr.uniform(-math.pi * .9, math.pi * .9); u = Vector((0, math.cos(a), math.sin(a)))
            d = (u + Vector((gr.uniform(-.6, .6), gr.uniform(-.2, .2), 0))).normalized()
            L = gr.uniform(.045, .075) * k; w = .006 * k
            base = c + u * .012 * k; tip = base + d * L
            sd_ = d.cross(Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0))).normalized(); up_ = d.cross(sd_).normalized()
            b0 = len(vs)
            for (s1, s2) in ((1, 0), (0, 1), (-1, 0), (0, -1)): vs.append(W_(base + sd_ * w * s1 + up_ * w * s2))
            vs.append(W_(tip))
            for q in range(4): fs.append((b0 + q, b0 + (q + 1) % 4, b0 + 4)); fm.append(gr.randrange(3))
    me = bpy.data.meshes.new(name + 'Needles'); me.from_pydata(vs, [], fs); me.update()
    nd = bpy.data.objects.new(name + 'Needles', me); coll().objects.link(nd)
    for m_ in GN_: nd.data.materials.append(m_)
    for pi_, p_ in enumerate(nd.data.polygons): p_.material_index = fm[pi_]
    parts = [nd]
    rp = [W_(rope(i / 120)) for i in range(121)]; rv, rf = [], []
    for i, p_ in enumerate(rp):   # the rope
        t = (rp[min(120, i + 1)] - rp[max(0, i - 1)]).normalized(); a = t.cross(Vector((0, 0, 1))).normalized(); b = t.cross(a)
        for q in range(8): an = q / 8 * math.tau; rv.append(p_ + (a * math.cos(an) + b * math.sin(an)) * .022 * k)
    for i in range(120):
        for q in range(8): rf.append((i * 8 + q, i * 8 + (q + 1) % 8, (i + 1) * 8 + (q + 1) % 8, (i + 1) * 8 + q))
    me = bpy.data.meshes.new(name + 'Rope'); me.from_pydata(rv, [], rf); me.update()
    ro = bpy.data.objects.new(name + 'Rope', me); coll().objects.link(ro); ro.data.materials.append(GN_[2]); parts.append(ro)
    span = a1 - a0
    for i in range(int(28 * span / 2.7)):   # cranberry clusters
        c = rope(gr.uniform(.02, .98)); a = gr.uniform(-1.2, 1.2)
        for b in range(3):
            o = Vector((gr.uniform(-.015, .015), math.cos(a) * .04 + gr.uniform(-.01, .01), math.sin(a) * .03 + .035)) * k
            parts.append(ico(name + 'Berry', .011 * k, tuple(W_(c + o)), GBER, sub=1))
    for i in range(int(14 * span / 2.7)):   # gold beads
        c = rope(gr.uniform(.03, .97)); parts.append(ico(name + 'Bead', .008 * k, tuple(W_(c + Vector((0, .02, .045)) * 1)), GGOLD, sub=1))
    for i in range(len(anchors) - 1):   # a pinecone pair at each low point
        c = rope((anchors[i] + anchors[i + 1]) / 2 / span - a0 / span)
        for sd in (-1, 1):
            cp = c + Vector((sd * .03, -.045, .03)) * k
            for r_ in range(5):
                rr = (.018 * math.sin(math.pi * (r_ + .6) / 5.6) + .004) * k
                parts.append(cone(name + 'Cone', rr, rr * .7, .012 * k, tuple(W_(cp + Vector((0, -r_ * .011 * k, 0)))), GCONE, verts=7))
    for xx in anchors:   # velvet bows: two loops, two tails and a knot
        c = Vector((xx, .01 * k, .03 * k))
        for sd in (-1, 1):
            lp = torus(name + 'BowLoop', .03 * k, .011 * k, tuple(W_(c + Vector((sd * .034 * k, .004 * k, 0)))), GBOW, rot=(math.pi / 2, sd * .45, 0), seg=12, ring=6)
            lp.scale = (1.0, 1.0, .65); parts.append(lp)
            parts.append(box(name + 'BowTail', (.022 * k, .006 * k, .085 * k), tuple(W_(c + Vector((sd * .022 * k, -.055 * k, -.004 * k)))), GBOWD, rot=(math.radians(-8), 0, sd * .3), bevel=.002))
        parts.append(ico(name + 'BowKnot', .016 * k, tuple(W_(c + Vector((0, 0, .006 * k)))), GBOW, scale=(1.1, 1.0, .9), sub=2))
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name
    return put(j, po)
def B_(M, c, s, rot=None): M.box(P(*c), s, rot)

CLAP, CLAPE = mat('PoClapboard', 0xEEEBE3, .8), mat('PoClapEdge', 0xC9C5BC, .85)
NAVY, RED, CREAM = mat('PoNavy', 0x2B3F66, .7), mat('PoRed', 0x8E2F2A, .65), mat('PoCream', 0xF1E6CC, .7)
PARA, CONC = mat('PoParapet', 0x7A3E2C, .8), mat('PoConcrete', 0xB9B5AE, .9)
SHA, SHB = mat('PoShingle', 0x7E848C, .9), mat('PoShingleDark', 0x646A72, .9)
GLASS = mat('ClearGlass', 0xCFE3EA, .05)   # shop.gd makes it see-through
BRASS = mat('Brass', 0xC9A15A, .3)
WOODD, PANEL, OAK = mat('PoWoodDark', 0x5A3A26, .75), mat('PoPanel', 0x7A5236, .75), mat('PoOak', 0xA87A4E, .7)
FLA, FLB = mat('PoFloor', 0x8A6040, .8), mat('PoFloorB', 0x7A5236, .8)
WAIN, GROOVE = mat('PoWainscot', 0x6B4A32, .8), mat('PoGroove', 0x4A3222, .85)
PLASTER, CEIL = mat('PoPlaster', 0x9DB39A, .9), mat('PoCeiling', 0xE8DCC0, .9)
IRONP, EMBER = mat('PoIron', 0x2A2826, .5), glow('PoEmber', 0xFF8A3A, 3.0)
KRAFT, TWINE = mat('PoKraft', 0xB08A5A, .85), mat('PoTwine', 0xE6D6B0, .8)

# ---------------------------------------------------------------- walls
M = Mesher()   # front wall round the door and the window
for (x0, x1, z0, z1) in ((-W / 2, DX - DWd / 2, 0, FTOP), (DX + DWd / 2, WXc - WW / 2, 0, FTOP), (WXc + WW / 2, W / 2, 0, FTOP),
                         (DX - DWd / 2, DX + DWd / 2, DHd, FTOP), (WXc - WW / 2, WXc + WW / 2, 0, WZ0), (WXc - WW / 2, WXc + WW / 2, WZ1, FTOP)):
    B_(M, ((x0 + x1) / 2, T / 2, (z0 + z1) / 2), (x1 - x0, T, z1 - z0))
B_(M, (0, D - T / 2, rz_(D) / 2), (W, T, rz_(D)))   # back wall
M.out('PoWalls', CLAP, po)
# the side walls: up to the roof, on into parapets, and forward over the porch as a deep rake, all one outline
side = [(0, 0), (D, 0), (D, zp(D)), (RY, zp(RY)), (EY, zp(EY)), (EY, 2.8), (0, 2.8)]
SW_ = {1: (1.2, 1.0, 2.3), -1: (4.9, 1.0, 2.3)}   # side windows: y centre, width, top (the bottom is at 1.0)
def cut_side_window(o, sx):
    """Cut the side window's opening through its wall (Christian: an actual window, not glass on the plaster)."""
    yc, ww, zt = SW_[sx]
    cu = box('PoCutter', (T + .3, ww, zt - 1.0), P(sx * (W / 2 - T / 2), yc, (1.0 + zt) / 2), CLAP)
    mod = o.modifiers.new('cut', 'BOOLEAN'); mod.operation = 'DIFFERENCE'; mod.object = cu
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear(); o.data = me; bpy.data.objects.remove(cu)
    return o
for sx in (-1, 1):
    xo, xi = sx * (W / 2 + .02), sx * (W / 2 - T)
    vs = [P(xo, y, z) for y, z in side] + [P(xi, y, z) for y, z in side]; n = len(side)
    fs = [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    put(cut_side_window(poly('PoSideWall', vs, fs, CLAP), sx), po)
# lap siding edges round the doors and windows, a concrete skirt, navy corner boards
L = Mesher()
lap(L, X0 - W / 2, X0 + W / 2, -.012, .32, 2.95, holes=[(X0 + DX - DWd / 2 - .25, X0 + DX + DWd / 2 + .25, 0, 3.0),
                                                         (X0 + WXc - WW / 2 - .2, X0 + WXc + WW / 2 + .2, .8, 2.7)], step=.2)
lap(L, X0 - W / 2, X0 + W / 2, D + .012, .32, rz_(D) - .1, step=.2)
for sx in (-1, 1):
    yc, ww, zt = SW_[sx]
    lap(L, 0, D, X0 + sx * (W / 2 + .032), .32, 3.75, holes=[(yc - ww / 2 - .2, yc + ww / 2 + .2, .85, zt + .3)], axis='y', step=.2)
L.out('PoLap', CLAPE, po)
S = Mesher()
B_(S, (0, D + .03, .15), (W + .1, .06, .3))
for sx in (-1, 1): B_(S, (sx * (W / 2 + .05), D / 2, .15), (.06, D + .06, .3))
S.out('PoSkirt', CONC, po)
N_ = Mesher()
for sx in (-1, 1):
    B_(N_, (sx * (W / 2 - .04), -.05, zp(0) / 2 - .1), (.18, .14, zp(0) - .2))
    B_(N_, (sx * (W / 2 + .04), D + .03, zp(D) / 2 - .1), (.14, .18, zp(D) - .2))
N_.out('PoCorners', NAVY, po)
# parapet caps: red-brown over a cream band, along the whole top, a curl at the front and a block at the back
C, Cb = Mesher(), Mesher()
for sx in (-1, 1):
    for (y0, y1) in ((EY, RY), (RY, D)):
        z0_, z1_ = zp(y0), zp(y1); ln = math.hypot(y1 - y0, z1_ - z0_); a_ = math.atan2(z1_ - z0_, y1 - y0)
        B_(C, (sx * W / 2, (y0 + y1) / 2, (z0_ + z1_) / 2 + .05), (.34, ln + .06, .1), (a_, 0, 0))
        B_(Cb, (sx * W / 2, (y0 + y1) / 2, (z0_ + z1_) / 2 - .06), (.3, ln, .12), (a_, 0, 0))
    B_(C, (sx * W / 2, D + .02, zp(D) - .3), (.3, .08, .6))
    B_(Cb, (sx * W / 2, EY - .02, 2.95), (.28, .06, .3))
C.out('PoParapetCap', PARA, po); Cb.out('PoParapetBand', CREAM, po)
for sx in (-1, 1):
    put(torus('PoCurl', .15, .055, P(sx * W / 2, EY + .02, 2.72), PARA, rot=(0, math.pi / 2, 0), seg=14, ring=5), po)
    put(ico('PoCurlEye', .06, P(sx * W / 2, EY + .02, 2.72), CREAM, sub=1), po)

# ---------------------------------------------------------------- the roof: shingles along the eaves, snow above
WR = W - .12
def slope_box(name, M_, ss, length, hgt, off, back=False, w=WR, x=0.0, ret=False):
    """A box on the front (or back) slope: `ss` metres up the slope from the eave, `off` out from the roof's top."""
    if back: y0, z0, dy, dz, ny, nz, rot = D + .35, rz_(D + .35), -math.cos(A), math.sin(A), math.sin(A), math.cos(A), -A
    else: y0, z0, dy, dz, ny, nz, rot = EY, EZ, math.cos(A), math.sin(A), -math.sin(A), math.cos(A), A
    c = (x, y0 + dy * (ss + length / 2) + ny * off, z0 + dz * (ss + length / 2) + nz * off)
    if M_ is None: return put(box(name, (w, length, hgt), P(*c), SHA if not ret else SNOW, rot=(rot, 0, 0)), po)
    B_(M_, c, (w, length, hgt), (rot, 0, 0))
FRONT_LEN = (RY - EY) / math.cos(A); BACK_LEN = (D + .35 - RY) / math.cos(A)
R = Mesher()
slope_box(None, R, 0, FRONT_LEN, .12, -.06); slope_box(None, R, 0, BACK_LEN, .12, -.06, back=True)
R.out('PoRoof', SHB, po)
rr = _r.Random(31); Sa, Sb = Mesher(), Mesher()
for back, rows in ((False, 9), (True, 6)):
    for k in range(rows):
        off = (k % 2) * .16; xx = -WR / 2 - off
        while xx < WR / 2 - .05:
            tw = min(.32, WR / 2 - xx)
            if xx + tw > -WR / 2 + .02:
                a_, b_ = max(xx, -WR / 2), xx + tw
                slope_box(None, Sa if rr.random() < .7 else Sb, .02 + k * .19, .24, .022, .012 + (k % 2) * .004, back=back, w=b_ - a_ - .014, x=(a_ + b_) / 2)
            xx += .32
Sa.out('PoShingles', SHA, po); Sb.out('PoShinglesDark', SHB, po)
SNOW_F, SNOW_B = 1.62, 1.08
slope_box('PoRoofSnow', None, SNOW_F, FRONT_LEN - SNOW_F, .12, .07, ret=True)
slope_box('PoRoofSnow', None, SNOW_B, BACK_LEN - SNOW_B, .12, .07, back=True, ret=True)
for back, ss in ((False, SNOW_F), (True, SNOW_B)):
    y0, z0 = (D + .35, rz_(D + .35)) if back else (EY, EZ); sg = -1 if back else 1
    yy, zz = y0 + sg * math.cos(A) * ss, z0 + math.sin(A) * ss
    put(blob('PoSnowEdge', [{'co': P(-WR / 2 + .15 + k * .3, yy - sg * .02, zz + .08 + .02 * math.sin(k * 1.9)), 'r': .09 + .02 * (k % 3), 'size': (2.0, 1.4, .8)}
                            for k in range(int(WR / .3))], SNOW, res=.035, ratio=.5), po)
put(box('PoRidge', (WR, .22, .08), P(0, RY, RZ + .03), SHB), po)
put(blob('PoRidgeSnow', [{'co': P(-WR / 2 + .2 + k * .45, RY, RZ + .1), 'r': .11, 'size': (2.2, 1.6, .6)} for k in range(15)], SNOW, res=.035, ratio=.5), po)
F_ = Mesher()   # fascia boards along both eaves
B_(F_, (0, EY - .03, EZ - .12), (W + .06, .06, .2)); B_(F_, (0, D + .38, rz_(D + .35) - .12), (W + .06, .06, .2))
F_.out('PoFascia', CLAP, po)
def eave_icicles(x0, x1, y, z, seed=0):
    """The cabin's icicles (build_props.py Prop_icicles): a thin lip of ice along the eave and five-sided spikes about
    15 cm apart, their lengths in the same uneven rhythm, in the same ice."""
    ice = mat('IcicleIce', 0xCFE8F5, .12); n = int((x1 - x0) / .147)
    put(box('PoIcicleLip', (x1 - x0, .06, .035), P((x0 + x1) / 2, y, z + .018), ice, bevel=.008), po)
    for i in range(n):
        k = i + seed; t = (i + .5) / n
        h = .1 + .24 * abs(math.sin(k * 2.7 + 1.3)) * (.5 + .5 * math.sin(k * .9)) ** 2 + .05 * ((k * 7) % 3)
        put(cone('PoIcicle', .004, .018 + .01 * ((k * 5) % 3), h, P(x0 + t * (x1 - x0) + .02 * math.sin(k * 3), y, z - h / 2), ice, verts=5), po)
eave_icicles(-W / 2 + .1, W / 2 - .1, EY - .03, EZ - .22)
eave_icicles(-W / 2 + .1, W / 2 - .1, D + .38, rz_(D + .35) - .22, seed=11)
chimney(po, X0 + 2.85, 2.65, rz_(2.65) - .3, RZ + .55, w=.5, seed=17)

# ---------------------------------------------------------------- the front gable and its sign
YD, DH2, ZE, ZP = -.9, 1.7, 4.55, 5.35
zb = rz_(YD) - .06
face = [(-DH2, zb), (DH2, zb), (DH2, ZE), (0, ZP), (-DH2, ZE)]
vs = [P(x, YD, z) for x, z in face] + [P(x, YD + .16, z) for x, z in face]
put(poly('PoGable', vs, [tuple(range(5))[::-1], tuple(range(5, 10))] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)], CLAP), po)
yE = RY - (RZ - ZE) / SL
for sx in (-1, 1):   # its cheeks, down to the main roof
    tri = [(YD, zb), (YD, ZE), (yE, ZE)]
    vs = [P(sx * DH2, y, z) for y, z in tri] + [P(sx * (DH2 - .12), y, z) for y, z in tri]
    put(poly('PoGableCheek', vs, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], CLAP), po)
GL_ = Mesher(); lap(GL_, X0 - DH2, X0 + DH2, YD - .012, zb + .02, ZP - .2, step=.2, width=lambda z: DH2 if z < ZE else DH2 * (ZP - z) / (ZP - ZE))
GL_.out('PoGableLap', CLAPE, po)
A2 = math.atan((ZP - ZE) / DH2); yR = RY - (RZ - ZP) / SL; DL = yR - (YD - .3)
for sx in (-1, 1):
    span = (DH2 + .3) / math.cos(A2); cx = sx * (DH2 + .3) / 2; cz = ZP - (DH2 + .3) / 2 * math.tan(A2)
    nx, nz = sx * math.sin(A2), math.cos(A2)
    put(box('PoGableRoof', (span, DL, .12), P(cx + nx * .02, (YD - .3 + yR) / 2, cz + nz * .02), SHB, rot=(0, sx * A2, 0)), po)
    put(box('PoGableSnow', (span - .08, DL - .05, .1), P(cx + nx * .12, (YD - .3 + yR) / 2, cz + nz * .12), SNOW, rot=(0, sx * A2, 0)), po)
    put(blob('PoGableSnowEdge', [{'co': P(cx + sx * span * .45 * math.cos(A2) + nx * .1, YD - .2 + k * .4, cz - span * .45 * math.sin(A2) + nz * .12), 'r': .08, 'size': (1.4, 2.0, .9)}
                                 for k in range(int(DL / .4))], SNOW, res=.03, ratio=.5), po)
TG = Mesher()   # rake boards, a cream band at the eaves' height, a little king-post truss in the peak, knee brackets
for sx in (-1, 1):
    B_(TG, (sx * (DH2 + .15) / 2, YD - .33, ZP - (DH2 + .15) / 2 * math.tan(A2) - .05), ((DH2 + .3) / math.cos(A2), .07, .2), (0, sx * A2, 0))
    B_(TG, (sx * (DH2 - .25), YD - .04, ZE - .25), (.07, .06, .4), (0, sx * -.7, 0))
B_(TG, (0, YD - .03, ZE), (DH2 * 2, .06, .08)); B_(TG, (0, YD - .04, ZP - .32), (.08, .06, .5)); B_(TG, (0, YD - .04, ZP - .55), (.9, .06, .07))
TG.out('PoGableTrim', CLAP, po)
SZ = (zb + ZE) / 2 + .02
put(box('PoSignBorder', (3.06, .05, .94), P(0, YD - .04, SZ), CREAM, bevel=.012), po)
put(box('PoSign', (2.94, .06, .82), P(0, YD - .06, SZ), NAVY, bevel=.01), po)
letters('PoSignTop', 'POST OFFICE', 'Ultra-Regular.ttf', 1.0, .025, P(0, YD - .1, SZ + .14), CREAM, po, width=2.5, height=.3)
letters('PoSignTown', 'MAPLEWOOD FALLS', 'Bungee-Regular.ttf', 1.0, .02, P(0, YD - .1, SZ - .23), CREAM, po, width=2.1, height=.13)
put(box('PoSignRule', (1.9, .02, .018), P(0, YD - .095, SZ - .07), CREAM), po)

# ---------------------------------------------------------------- the porch
put(box('PoPorch', (W + .06, -EY - .1, .06), P(0, (EY + .1) / 2, .03), CONC), po)
CB, CL, CS = Mesher(), Mesher(), Mesher()
for sx in (-1, 1):
    cx = sx * (W / 2 - .3); cy = -1.75
    B_(CB, (cx, cy, .58), (.52, .52, 1.04)); B_(CS, (cx, cy, 1.9), (.38, .38, 1.48))
    for zz in np.arange(.2, 1.06, .16):
        for (dx_, dy_, sx_, sy_) in ((0, -.265, .52, .02), (0, .265, .52, .02), (-.265, 0, .02, .52), (.265, 0, .02, .52)):
            B_(CL, (cx + dx_, cy + dy_, zz), (sx_, sy_, .025))
    B_(CS, (cx, cy, 1.13), (.6, .6, .06)); B_(CS, (cx, cy, 2.67), (.5, .5, .08)); B_(CS, (cx, cy, 2.74), (.58, .58, .06))
    B_(CS, (cx, cy - .2, 2.22), (.06, .02, .34)); B_(CS, (cx, cy - .2, 2.27), (.22, .02, .06))   # the cross on its face
    B_(CS, (cx, cy / 2 - .05, 2.9), (.22, -cy + .1, .22))   # beam back to the wall
B_(CS, (0, -1.75, 2.9), (W - .1, .3, .26))
B_(CS, (0, (EY + .1) / 2, 3.02), (W - .4, -EY - .1, .03))   # the porch ceiling
CB.out('PoColumnBase', CLAP, po); CL.out('PoColumnLap', CLAPE, po); CS.out('PoColumns', CLAP, po)
G_ = Mesher()
for x_ in np.arange(-W / 2 + .3, W / 2 - .2, .12): B_(G_, (x_, (EY + .1) / 2, 3.0), (.012, -EY - .2, .01))
G_.out('PoPorchCeilingGrooves', CLAPE, po)
# the cabin's mantel garland, swagged along the porch beam between the columns, a bow where it is hung
pine_swag('PoGarland', [-3.2 + k * 6.4 / 3 for k in range(4)], .28, -1.92, 2.92, k=1.7)

# ---------------------------------------------------------------- the door and the front window
DT = Mesher()   # navy casing, a cream cap, red jambs in the opening, a transom with red bars
for sx in (-1, 1): B_(DT, (DX + sx * (DWd / 2 + .07), -.03, (DHd + .62) / 2), (.14, .06, DHd + .62))
B_(DT, (DX, -.03, DHd + .62), (DWd + .28, .06, .14))
DT.out('PoDoorCasing', NAVY, po)
put(box('PoDoorCap', (DWd + .44, .16, .06), P(DX, -.07, DHd + .72), CREAM), po)
DR = Mesher()
for sx in (-1, 1): B_(DR, (DX + sx * (DWd / 2 - .02), T / 2, DHd / 2), (.04, T, DHd))
B_(DR, (DX, T / 2, DHd + .02), (DWd, T, .04))
B_(DR, (DX, -.01, DHd + .07), (DWd, .03, .05)); B_(DR, (DX, -.01, DHd + .55), (DWd, .03, .05))
for xx in (-DWd / 6, DWd / 6): B_(DR, (DX + xx, -.012, DHd + .31), (.04, .03, .45))
DR.out('PoDoorJamb', RED, po)
put(box('PoTransom', (DWd, .02, .46), P(DX, -.002, DHd + .31), GLASS), po)
dp = empty('ShopDoor', P(DX - DWd / 2, T / 2, 0), po)
DF = Mesher(); dx0 = DX - DWd / 2 + .03; dw = DWd - .06
for (a_, b_, z0, z1) in ((0, .11, 0, DHd - .02), (dw - .11, dw, 0, DHd - .02), (0, dw, DHd - .17, DHd - .02), (0, dw, 0, .34), (0, dw, .98, 1.08)):
    B_(DF, (dx0 + (a_ + b_) / 2, T / 2, (z0 + z1) / 2 + .01), (b_ - a_, .05, z1 - z0))
DF.out('DoorFrame', CLAP, dp)
put(box('DoorGlass', (dw - .22, .02, DHd - .17 - 1.08), P(dx0 + dw / 2, T / 2, (1.08 + DHd - .17) / 2 + .01), GLASS), dp)
put(box('DoorGlassLow', (dw - .22, .02, .98 - .34), P(dx0 + dw / 2, T / 2, (.34 + .98) / 2 + .01), GLASS), dp)
DB = Mesher(); B_(DB, (dx0 + dw / 2, T / 2 - .05, 1.03), (dw - .3, .035, .04)); B_(DB, (dx0 + dw / 2, T / 2 + .05, 1.03), (dw - .3, .035, .04))
for xx in (.25, dw - .25): B_(DB, (dx0 + xx, T / 2 - .035, 1.03), (.03, .04, .04)); B_(DB, (dx0 + xx, T / 2 + .035, 1.03), (.03, .04, .04))
B_(DB, (dx0 + dw / 2, T / 2 - .028, .19), (dw - .06, .006, .3))
DB.out('DoorBrass', BRASS, dp)
put(box('DoorSign', (.36, .012, .14), P(dx0 + dw / 2, T / 2 - .03, 1.82), CREAM), dp)
letters('DoorSignText', 'OPEN', 'Bungee-Regular.ttf', 1.0, .004, P(dx0 + dw / 2, T / 2 - .038, 1.82), RED, dp, width=.28, height=.08)
put(box('DoorHours', (.2, .01, .26), P(dx0 + .3, T / 2 - .03, 1.45), CREAM), dp)
WT = Mesher(); W0, W1 = WXc - WW / 2, WXc + WW / 2
for sx in (-1, 1): B_(WT, (WXc + sx * (WW / 2 + .07), -.03, (WZ0 + WZ1) / 2), (.14, .06, WZ1 - WZ0 + .28))
B_(WT, (WXc, -.03, WZ1 + .07), (WW + .28, .06, .14)); B_(WT, (WXc, -.03, WZ0 - .07), (WW + .28, .06, .14))
WT.out('PoWindowCasing', NAVY, po)
put(box('PoWindowGlass', (WW, .03, WZ1 - WZ0), P(WXc, T / 2, (WZ0 + WZ1) / 2), GLASS), po)
WS = Mesher()
yw, dw = T / 2, T + .04   # one set of sash bars through the wall's depth (Christian: two sets read as a double window)
for xx in (W0 + .045, W1 - .045, WXc - WW / 6, WXc + WW / 6): B_(WS, (xx, yw, (WZ0 + WZ1) / 2), (.09, dw, WZ1 - WZ0))
for zz in (WZ0 + .045, WZ1 - .045, WZ1 - .38): B_(WS, (WXc, yw, zz), (WW, dw, .09 if zz != WZ1 - .38 else .06))
for xx in np.linspace(W0, W1, 7)[1:-1]:
    if all(abs(xx - q) > .1 for q in (WXc - WW / 6, WXc + WW / 6)): B_(WS, (xx, yw, WZ1 - .2), (.035, dw, .33))
for sx in (-1, 1): B_(WS, (WXc + sx * (WW / 2 - .02), T / 2, (WZ0 + WZ1) / 2), (.04, T, WZ1 - WZ0))
WS.out('PoWindowSash', RED, po)
put(box('PoWindowSill', (WW + .4, .2, .06), P(WXc, -.07, WZ0 - .15), CREAM), po)
put(box('PoWindowHead', (WW + .44, .16, .07), P(WXc, -.07, WZ1 + .17), CREAM), po)
for sx in (-1, 1):   # the side windows: one pane and one sash cross in the middle of the wall, navy casing outside, cream in
    yc, ww, zt = SW_[sx]; zb_ = 1.0; xm = sx * (W / 2 - T / 2)
    put(box('PoSideGlass', (.02, ww, zt - zb_), P(xm, yc, (zb_ + zt) / 2), GLASS), po)
    Sm = Mesher(); B_(Sm, (xm, yc, (zb_ + zt) / 2), (T + .04, .06, zt - zb_)); B_(Sm, (xm, yc, zt - .4), (T + .04, ww, .05))
    Sm.out('PoSideSash', RED, po)
    for fx, cm in ((sx * (W / 2 + .025), NAVY), (sx * (W / 2 - T - .012), CREAM)):
        Fm = Mesher(); o = sx * .02 if cm is NAVY else -sx * .02
        for yy in (yc - ww / 2 - .06, yc + ww / 2 + .06): B_(Fm, (fx + o, yy, (zb_ + zt) / 2), (.05, .12, zt - zb_ + .24))
        for zz in (zb_ - .06, zt + .06): B_(Fm, (fx + o, yc, zz), (.05, ww + .24, .12))
        Fm.out('PoSideCasing', cm, po)
    put(box('PoSideSill', (.18, ww + .3, .05), P(sx * (W / 2 + .08), yc, zb_ - .14), CREAM), po)
    Jm = Mesher(); xj, dj = sx * (W / 2 - T / 2), T + .06   # the reveal: cream boards lining the opening
    for yy in (yc - ww / 2 + .01, yc + ww / 2 - .01): B_(Jm, (xj, yy, (zb_ + zt) / 2), (dj, .02, zt - zb_))
    for zz in (zb_ + .01, zt - .01): B_(Jm, (xj, yc, zz), (dj, ww, .02))
    Jm.out('PoSideReveal', CREAM, po)

# ---------------------------------------------------------------- outside: lanterns, the drop box, a planter, bench, sled, flag
for lx in (DX - .82, DX + .82): lantern(po, X0 + lx, -.02, 2.0)
MB = mat('MailBlue', 0x2E4A7A, .6); mx = -.63
put(box('PoDropBox', (.4, .38, .62), P(mx, -.36, .64), MB, bevel=.02), po)
put(cone('PoDropBoxTop', .2, .2, .38, P(mx, -.36, .95), MB, verts=14, rot=(math.pi / 2, 0, 0)), po)
put(box('PoDropBoxFlap', (.26, .03, .09), P(mx, -.565, .84), MB, bevel=.008), po)
put(box('PoDropBoxHandle', (.12, .03, .025), P(mx, -.585, .82), BRASS), po)
letters('PoDropBoxMail', 'MAIL', 'Bungee-Regular.ttf', 1.0, .01, P(mx, -.56, .58), CREAM, po, width=.26, height=.08)
Lg = Mesher()
for sx in (-1, 1):
    for sy in (-1, 1): B_(Lg, (mx + sx * .16, -.36 + sy * .15, .17), (.05, .05, .34))
Lg.out('PoDropBoxLegs', IRONP, po)
put(blob('PoDropBoxSnow', [{'co': P(mx, -.36, 1.15), 'r': .13, 'size': (1.4, 1.5, .5)}], SNOW, res=.02, ratio=.5), po)
px_ = -2.85
# a half whiskey barrel planter: sixteen oak staves bellied a little, two iron hoops, dark soil, and a dwarf spruce in
# four tiers dusted with snow, a red velvet bow on the front and holly sprigs at its foot
pyc, z0, BH = -.42, .06, .44
BW_ = mat('BenchWood', 0x6E4A2E, .8); HOOP = mat('LanternIron', 0x2A2826, .5)
St_ = Mesher()
for k in range(16):
    a_ = k / 16 * math.tau
    for j, (zz, rr) in enumerate(((z0 + BH * .25, .245), (z0 + BH * .75, .245))):   # two segments per stave: the belly
        rr = .235 + .018 * math.sin(math.pi * (j * .5 + .25))
        B_(St_, (px_ + rr * math.cos(a_), pyc + rr * math.sin(a_), zz), (.026, 2 * math.pi * rr / 16 * 1.03, BH / 2 + .004), (0, 0, a_))
St_.out('PoBarrelStaves', BW_, po)
for zz in (z0 + .08, z0 + BH - .08):
    put(torus('PoBarrelHoop', .262, .013, P(px_, pyc, zz), HOOP, seg=24, ring=4), po)
put(cone('PoBarrelSoil', .22, .22, .02, P(px_, pyc, z0 + BH - .05), mat('PoSoil', 0x3A2A1E, .95), verts=16), po)
put(cone('PoBarrelInside', .222, .222, .1, P(px_, pyc, z0 + BH - .1), mat('PoWoodDark', 0x5A3A26, .75), verts=16), po)
zt = z0 + BH - .04
put(cone('PoSpruceTrunk', .03, .022, .14, P(px_, pyc, zt + .06), mat('PoBark', 0x4A3426, .9), verts=6), po)
for k in range(4):   # tiers, widest at the bottom; each a ragged cone with snow on its upper face
    r_, h_, zc = .21 - k * .045, .24 - k * .025, zt + .13 + k * .13
    o_ = cone('PoSpruceTier', r_, .01, h_, P(px_, pyc, zc + h_ / 2), GN_[k % 3], verts=9)
    o_.rotation_euler.z = k * .35; put(o_, po)
    put(cone('PoSpruceSnow', r_ * .7, .005, h_ * .66 + .012, P(px_, pyc, zc + h_ * .34 + (h_ * .66 + .012) / 2), SNOW, verts=9), po)   # a skin just over the tier's top
put(cone('PoSpruceTip', .02, .0, .08, P(px_, pyc, zt + .66), GN_[1], verts=6), po)
fy = pyc - .262   # the bow on the barrel's front
for sd in (-1, 1):
    lp = torus('PoPlanterBowLoop', .045, .015, P(px_ + sd * .05, fy - .01, z0 + BH * .62), GBOW, rot=(math.pi / 2, sd * .45, 0), seg=12, ring=6)
    lp.scale = (1.0, 1.0, .65); put(lp, po)
    put(box('PoPlanterBowTail', (.03, .008, .13), P(px_ + sd * .03, fy - .012, z0 + BH * .62 - .09), GBOWD, rot=(0, sd * .3, 0), bevel=.002), po)
put(ico('PoPlanterBowKnot', .022, P(px_, fy - .016, z0 + BH * .62), GBOW, scale=(1.1, .9, 1.0), sub=2), po)
Bp = Mesher(); Hl = Mesher()   # holly at the spruce's foot: dark leaves and red berries
for k in range(7):
    a_ = k * 2.4 + .3; hx, hy = px_ + .15 * math.cos(a_), pyc + .15 * math.sin(a_)
    for d in (-1, 1): B_(Hl, (hx + d * .025 * math.cos(a_ + 1.6), hy + d * .025 * math.sin(a_ + 1.6), zt + .02), (.05, .022, .006), (.3 * d, 0, a_ + 1.6))
    for q in range(3): B_(Bp, (hx + .012 * math.cos(q * 2.1), hy + .012 * math.sin(q * 2.1), zt + .035), (.016, .016, .016))
Hl.out('PoPlanterHolly', mat('Holly', 0x1F4A2C, .5), po); Bp.out('PoPlanterBerries', GBER, po)
bench(po, X0 + WXc, -.62, w=1.5)
HP = Mesher(); B_(HP, (-2.6, -.015, 1.45), (.34, .03, .44)); HP.out('PoHoursBoard', NAVY, po)
HL = Mesher()
for k in range(5): B_(HL, (-2.6, -.035, 1.58 - k * .07), (.24 - (k == 0) * .06, .01, .022))
HL.out('PoHoursText', CREAM, po)
SLW = mat('SledWood', 0xA0703E, .8); sxl, syl = 2.75, -1.25
Sl = Mesher()
for k in range(4): B_(Sl, (sxl - .18 + k * .12, syl, .2), (.09, .9, .025))
for sx in (-1, 1): B_(Sl, (sxl + sx * .2, syl, .12), (.04, .8, .03)); B_(Sl, (sxl + sx * .2, syl - .44, .17), (.04, .1, .03), (-.6, 0, 0))
Sl.out('PoSled', SLW, po)
Rn = Mesher()
for sx in (-1, 1):
    B_(Rn, (sxl + sx * .2, syl + .05, .07), (.025, .85, .02))
    for yy in (-.3, .05, .35): B_(Rn, (sxl + sx * .2, syl + yy, .14), (.02, .02, .12))
Rn.out('PoSledRunners', IRONP, po)
for (ox, oy, w_, d_, h_) in ((0, -.18, .34, .3, .24), (0, .2, .3, .34, .2), (.02, .05, .26, .22, .16)):
    zc_ = .21 + h_ / 2 + (.22 if (ox, oy) == (.02, .05) else 0)
    put(box('PoParcel', (w_, d_, h_), P(sxl + ox, syl + oy, zc_), KRAFT, bevel=.008), po)
    Tw = Mesher(); B_(Tw, (sxl + ox, syl + oy, zc_), (w_ + .006, .015, h_ + .006)); B_(Tw, (sxl + ox, syl + oy, zc_), (.015, d_ + .006, h_ + .006))
    Tw.out('PoParcelTwine', TWINE, po)
    Lb = Mesher(); B_(Lb, (sxl + ox - w_ * .18, syl + oy + d_ * .15, zc_ + h_ / 2 + .003), (w_ * .36, d_ * .3, .004))   # an address label
    Lb.out('PoParcelLabel', CREAM, po)
fx_, fy_ = W / 2 + .95, -1.3
put(cone('PoFlagPole', .045, .03, 6.2, P(fx_, fy_, 3.1), mat('Pole', 0xC9CDD2, .3), verts=8), po)
put(ico('PoFlagBall', .07, P(fx_, fy_, 6.25), BRASS, sub=1), po)
FG = Mesher()
for k in range(5): B_(FG, (fx_ + .14 + k * .26, fy_ + .04 * math.sin(k * 1.3), 5.7), (.27, .02, .8), (0, 0, .25 * math.cos(k * 1.3)))
FG.out('PoFlag', mat('FlagGreen', 0x2F5E3E, .7), po)
put(box('PoFlagLeaf', (.32, .03, .32), P(fx_ + .66, fy_ + .02, 5.7), mat('FlagMaple', 0xC0392B, .6), rot=(0, math.pi / 4, 0)), po)
put(cone('PoFlagBase', .3, .22, .25, P(fx_, fy_, .12), STONE, verts=10), po)
put(blob('PoFlagBaseSnow', [{'co': P(fx_, fy_, .27), 'r': .2, 'size': (1.5, 1.5, .4)}], SNOW, res=.03, ratio=.5), po)
def drift(name, cx, cy, rx, ry, h, seed, wall=None):
    """A wind drift as a heightfield: a ragged outline (the radius wanders with the angle), a soft rounded crest that
    banks up toward `wall` ((dx, dy): the side the building is on) and slides off the other way, faint wind ripples,
    and an edge sunk just below the ground so it meets the snow with no seam."""
    rg = _r.Random(seed); ph = [rg.uniform(0, math.tau) for _ in range(4)]
    def rad(a): return 1 + .16 * math.sin(2 * a + ph[0]) + .1 * math.sin(3 * a + ph[1]) + .06 * math.sin(5 * a + ph[2])
    n = 28; vs, fs = [], []
    for j in range(n + 1):
        for i in range(n + 1):
            u, v = i / n * 2 - 1, j / n * 2 - 1; x, y = cx + u * rx * 1.25, cy + v * ry * 1.25
            a = math.atan2(v, u); r = math.hypot(u, v) / rad(a)
            lean = 1.0
            if wall: lean = 1 + .45 * (u * wall[0] + v * wall[1])   # higher toward the wall
            z = h * lean * max(0.0, 1 - r * r) ** 1.4 if r < 1 else -.03
            if r < 1: z += .012 * math.sin(x * 7 + y * 3 + ph[3]) * (1 - r)   # wind ripples
            vs.append(P(x, y, max(z, -.03)))
    for j in range(n):
        for i in range(n):
            k = j * (n + 1) + i; fs.append((k, k + 1, k + n + 2, k + n + 1))
    o = poly(name, vs, fs, SNOW)
    for p_ in o.data.polygons: p_.use_smooth = True
    return put(o, po)
for sx in (-1, 1):   # banked against both side walls, two each, uneven
    drift('PoDriftSide', sx * (W / 2 + .55), D * .28, .5, 1.1, .32, 40 + sx, wall=(-sx, 0))
    drift('PoDriftSide', sx * (W / 2 + .45), D * .78, .42, .8, .22, 50 + sx, wall=(-sx, 0))
for k, (t, rx, h) in enumerate(((-.3, 1.3, .3), (.08, .9, .2), (.33, 1.0, .26))):   # along the back wall
    drift('PoDriftBack', W * t, D + .55, rx, .5, h, 60 + k, wall=(0, -1))
for sx in (-1, 1):   # small heaps blown in round the porch columns' feet
    drift('PoDriftPorch', sx * (W / 2 + .05), EY - .25, .45, .32, .14, 70 + sx, wall=(-sx * .5, .5))

# ---------------------------------------------------------------- inside: floor, walls, ceiling
FA, FB = Mesher(), Mesher(); rf = _r.Random(12)
for k, xx in enumerate(np.arange(-IX, IX - .05, .14)):
    y_ = T; cuts = sorted(rf.uniform(T + .6, D - T - .6) for _ in range(2))
    for y1 in cuts + [D - T]:
        B_(FA if (k + int(y_ * 3)) % 2 else FB, (xx + .07, (y_ + y1) / 2, FL / 2), (.134, y1 - y_ - .006, FL)); y_ = y1
FA.out('PoFloorPlanks', FLA, po); FB.out('PoFloorPlanksB', FLB, po)
WN, GR, PL, CR = Mesher(), Mesher(), Mesher(), Mesher()
ZW, ZC = .92, 3.25
def wall_in(axis, a0, a1, at, inward, z0, z1, M_, d=.02):
    c = ((a0 + a1) / 2, at + inward * d / 2, (z0 + z1) / 2) if axis == 'x' else (at + inward * d / 2, (a0 + a1) / 2, (z0 + z1) / 2)
    B_(M_, c, (a1 - a0, d, z1 - z0) if axis == 'x' else (d, a1 - a0, z1 - z0))
walls = [('x', -IX, IX, D - T, -1, None), ('y', T, D - T, -IX, 1, None), ('y', T, D - T, IX, -1, None)]
for axis, a0, a1, at, inw, _ in walls:
    wall_in(axis, a0, a1, at, inw, FL, ZW, WN)
    if axis == 'y':   # the plaster stops round the side window's opening
        yc, ww, zt = SW_[-inw]; y0, y1 = yc - ww / 2, yc + ww / 2
        for b0, b1, z0, z1 in ((a0, y0, ZW + .05, ZC), (y1, a1, ZW + .05, ZC), (y0, y1, ZW + .05, 1.0), (y0, y1, zt, ZC)):
            wall_in(axis, b0, b1, at, inw, z0, z1, PL)
    else: wall_in(axis, a0, a1, at, inw, ZW + .05, ZC, PL)
    for g in np.arange(a0 + .1, a1, .1): wall_in(axis, g - .006, g + .006, at + inw * .02, inw, FL + .1, ZW - .02, GR, d=.006)
    wall_in(axis, a0, a1, at + inw * .02, inw, ZW, ZW + .06, CR, d=.035); wall_in(axis, a0, a1, at + inw * .02, inw, ZC - .1, ZC, CR, d=.05)
    wall_in(axis, a0, a1, at + inw * .02, inw, FL, FL + .12, CR, d=.02)
for (a0, a1) in ((-IX, DX - DWd / 2), (DX + DWd / 2, W0), (W1, IX)):   # the front wall's inside, round the door and window
    wall_in('x', a0, a1, T, 1, FL, ZW, WN); wall_in('x', a0, a1, T, 1, ZW + .05, ZC, PL)
    for g in np.arange(a0 + .1, a1, .1): wall_in('x', g - .006, g + .006, T + .02, 1, FL + .1, ZW - .02, GR, d=.006)
    wall_in('x', a0, a1, T + .02, 1, ZW, ZW + .06, CR, d=.035); wall_in('x', a0, a1, T + .02, 1, FL, FL + .12, CR, d=.02)
wall_in('x', W0, W1, T, 1, FL, WZ0, WN)
for g in np.arange(W0 + .1, W1, .1): wall_in('x', g - .006, g + .006, T + .02, 1, FL + .1, WZ0 - .04, GR, d=.006)
wall_in('x', DX - DWd / 2, DX + DWd / 2, T, 1, DHd + .62, ZC, PL); wall_in('x', W0, W1, T, 1, WZ1 + .1, ZC, PL)
wall_in('x', -IX, IX, T + .02, 1, ZC - .1, ZC, CR, d=.05)
for sx in (-1, 1): wall_in('x', DX + sx * (DWd / 2 + .06) - .06, DX + sx * (DWd / 2 + .06) + .06, T + .02, 1, FL, DHd + .1, CR, d=.03)
TI = Mesher(); wall_in('x', DX - DWd / 2, DX + DWd / 2, T + .02, 1, DHd + .08, DHd + .56, TI, d=.01); TI.out('PoTransomIn', GLASS, po)
wall_in('x', DX - DWd / 2 - .12, DX + DWd / 2 + .12, T + .03, 1, DHd + .62, DHd + .74, CR, d=.04)
for sx in (-1, 1): wall_in('x', WXc + sx * (WW / 2 + .06) - .06, WXc + sx * (WW / 2 + .06) + .06, T + .02, 1, WZ0 - .1, WZ1 + .12, CR, d=.03)
wall_in('x', W0 - .12, W1 + .12, T + .02, 1, WZ1, WZ1 + .12, CR, d=.03); wall_in('x', W0 - .15, W1 + .15, T, 1, WZ0 - .04, WZ0 + .02, CR, d=.16)
WN.out('PoWainscot', WAIN, po); GR.out('PoWainscotGrooves', GROOVE, po); PL.out('PoPlaster', PLASTER, po); CR.out('PoMoulding', CREAM, po)
put(box('PoCeiling', (W - 2 * T, D - 2 * T, .05), P(0, D / 2, ZC + .025), CEIL), po)
CG = Mesher()
for xx in np.arange(-IX + .12, IX, .12): B_(CG, (xx, D / 2, ZC - .004), (.012, D - 2 * T - .1, .008))
CG.out('PoCeilingGrooves', CLAPE, po)
SHADE = mat('PoLampShade', 0x2F5E4A, .45); BULB = glow('PoBulb', 0xFFE0A8, 4.0)
for k, (lx, ly) in enumerate(((-1.0, 1.9), (1.4, 1.9), (-1.0, 4.95))):
    put(box('PoLampCord', (.015, .015, .55), P(lx, ly, ZC - .275), IRONP), po)
    put(cone('PoLampShade', .24, .05, .2, P(lx, ly, ZC - .62), SHADE, verts=14), po)
    put(ico('PoLampBulb', .055, P(lx, ly, ZC - .7), BULB, sub=1), po)
    if k == 0: empty('ShopLight', P(lx, ly, ZC - .75), po)

# ---------------------------------------------------------------- the counter and its brass grille
CY0, CY1, CX1, CH = 3.55, 4.15, 2.45, 1.05
put(box('PoCounter', (CX1 + IX, CY1 - CY0, CH - .1), P((CX1 - IX) / 2, (CY0 + CY1) / 2, (CH - .1) / 2 + .05), WOODD), po)
put(box('PoCounterKick', (CX1 + IX, .04, .12), P((CX1 - IX) / 2, CY0 - .01, .11), IRONP), po)
Pn = Mesher()
for xx in np.arange(-IX + .45, CX1 - .3, .78): B_(Pn, (xx, CY0 - .012, .62), (.6, .025, .58))
Pn.out('PoCounterPanels', PANEL, po)
put(box('PoCounterTop', (CX1 + IX + .04, CY1 - CY0 + .14, .06), P((CX1 - IX) / 2, (CY0 + CY1) / 2 - .03, CH), OAK, bevel=.01), po)
put(box('PoCounterGate', (IX - CX1 - .05, .06, .92), P((CX1 + IX) / 2, (CY0 + CY1) / 2, .52), PANEL, bevel=.01), po)
put(box('PoGateTop', (IX - CX1 - .05, .1, .04), P((CX1 + IX) / 2, (CY0 + CY1) / 2, .99), OAK), po)
GY, GZ0, GZ1 = 3.85, CH + .03, 2.28
WINS = ((-1.2, .56), (.4, .56))   # the two service windows: x centre, width
Gf, Gb = Mesher(), Mesher()
B_(Gf, ((CX1 - IX) / 2, GY, GZ1 + .06), (CX1 + IX, .12, .14))
posts = (-IX + .05, -2.0, -.4, 1.2, CX1 - .05)
for px in posts: B_(Gf, (px, GY, (GZ0 + GZ1) / 2), (.1, .1, GZ1 - GZ0))
for (wx, ww) in WINS:
    B_(Gb, (wx, GY, 1.62), (ww + .02, .05, .04)); B_(Gf, (wx, GY - .1, GZ0 + .015), (ww + .1, .2, .03))
for a_, b_ in zip(posts[:-1], posts[1:]):
    for bx in np.arange(a_ + .1, b_ - .05, .085):
        inwin = any(abs(bx - wx) < ww / 2 for wx, ww in WINS)
        z0 = 1.62 if inwin else GZ0
        B_(Gb, (bx, GY, (z0 + GZ1) / 2), (.018, .018, GZ1 - z0))
    B_(Gb, (a_ / 2 + b_ / 2, GY, GZ0 + .4), (b_ - a_ - .1, .025, .025))
Gf.out('PoGrilleFrame', WOODD, po); Gb.out('PoGrille', BRASS, po)
for (wx, ww), word in zip(WINS, ('STAMPS', 'PARCELS')):
    put(box('PoWinPlaque', (.7, .04, .16), P(wx, GY - .07, GZ1 + .24), NAVY, bevel=.008), po)
    letters('PoWinWord', word, 'Bungee-Regular.ttf', 1.0, .008, P(wx, GY - .095, GZ1 + .24), CREAM, po, width=.56, height=.08)
pine_swag('PoGrilleGarland', list(np.arange(-IX + .1, CX1 + .01, 1.6)), .1, GY - .08, GZ1 + .06, k=1.0, seed=5)
empty('Shopkeeper', P(.4, 4.55, FL), po)
# on the counter: a brass parcel scale, a bell, a stamp tray, letters waiting, a little potted pine
sx_ = .4 + .05
put(box('PoScaleBase', (.28, .2, .05), P(sx_ + .55, 3.7, CH + .055), BRASS, bevel=.01), po)
put(cone('PoScaleCol', .02, .02, .18, P(sx_ + .55, 3.7, CH + .17), BRASS, verts=8), po)
put(cone('PoScaleDish', .16, .12, .03, P(sx_ + .55, 3.7, CH + .27), BRASS, verts=14), po)
put(cone('PoScaleDial', .07, .07, .02, P(sx_ + .55, 3.6, CH + .14), CREAM, verts=12, rot=(math.pi / 2, 0, 0)), po)
put(ico('PoBell', .05, P(-1.2 - .45, 3.68, CH + .07), BRASS, scale=(1, 1, .8), sub=2), po)
put(cone('PoBellBase', .05, .05, .015, P(-1.2 - .45, 3.68, CH + .035), WOODD, verts=10), po)
put(box('PoStampTray', (.3, .2, .03), P(-1.2 + .5, 3.72, CH + .045), WOODD), po)
St = {}
for k in range(6):
    col = (0xB8322E, 0x2E4A7A, 0x3E6B4A, 0xD9A24A)[k % 4]
    St.setdefault(col, Mesher()); B_(St[col], (-1.2 + .4 + (k % 3) * .09, 3.67 + (k // 3) * .08, CH + .065), (.06, .07, .006))
for col, m_ in St.items(): m_.out('PoStamps', mat('Stamp%06X' % col, col, .7), po)
Lt = Mesher()
for k in range(5): B_(Lt, (-2.7 + k * .01, 3.75, CH + .04 + k * .012), (.24, .14, .01), (0, 0, .2 * math.sin(k * 2)))
Lt.out('PoLetters', CREAM, po)
put(cone('PoTreePot', .09, .07, .14, P(2.15, 3.75, CH + .1), mat('Terracotta', 0x9A5A3E, .8), verts=10), po)
for k, (r_, h_) in enumerate(((.17, .26), (.13, .22), (.08, .18))):
    put(cone('PoTree', r_, .01, h_, P(2.15, 3.75, CH + .27 + k * .13), EVER, verts=9), po)
put(ico('PoTreeStar', .03, P(2.15, 3.75, CH + .67), BRASS, sub=1), po)

# ---------------------------------------------------------------- behind the counter: sorting case, parcel shelves, sacks
SB, SC = Mesher(), Mesher(); sy0 = D - T - .34
B_(SB, (-1.4, sy0 + .17, .5), (3.2, .34, .9))
for xx in np.arange(-2.8, 0.2, .4): B_(SC, (xx + .2, sy0 - .008, .7), (.34, .02, .14)); B_(SC, (xx + .2, sy0 - .008, .4), (.34, .02, .32))
B_(SB, (-1.4, sy0 + .15, .97), (3.24, .4, .04))
for zz in np.arange(1.05, 2.41, .2): B_(SB, (-1.4, sy0 + .17, zz), (3.2, .3, .025))
for xx in np.arange(-3.0, .21, .267): B_(SB, (xx, sy0 + .17, 1.73), (.025, .3, 1.36))
B_(SB, (-1.4, sy0 + .3, 1.73), (3.2, .02, 1.36)); B_(SB, (-1.4, sy0 + .15, 2.45), (3.3, .38, .06))
SB.out('PoSortingCase', WOODD, po); SC.out('PoDrawers', PANEL, po)
Pu = Mesher()
for xx in np.arange(-2.8, 0.2, .4): B_(Pu, (xx + .2, sy0 - .025, .7), (.08, .015, .02)); B_(Pu, (xx + .2, sy0 - .025, .45), (.08, .015, .02))
Pu.out('PoPulls', BRASS, po)
rs = _r.Random(3); En = {}
for row in range(6):
    for col in range(12):
        if rs.random() < .55:
            c_ = rs.choice((0xF1E6CC, 0xF1E6CC, 0xF1E6CC, 0xD6E2EE, 0xEED6D6))
            cx_, cz_ = -3.0 + .133 + col * .267, 1.05 + .1 + row * .2
            for j in range(rs.randint(1, 3)):
                En.setdefault(c_, Mesher()); B_(En[c_], (cx_ + rs.uniform(-.04, .04), sy0 + .1 + j * .02, cz_ - .01 + rs.uniform(0, .02)), (.2, .006, .12), (rs.uniform(-.25, .25), 0, 0))
for c_, m_ in En.items(): m_.out('PoSortedMail', mat('Env%06X' % c_, c_, .85), po)
PS = Mesher(); PK = {}
for xx in (.6, 1.9, 3.2): B_(PS, (min(xx, IX - .03), D - T - .23, 1.2), (.05, .45, 2.4))
for zz in (.25, .95, 1.65, 2.35): B_(PS, (1.95, D - T - .23, zz), (2.7, .45, .035))
PS.out('PoParcelShelves', WOODD, po)
rp = _r.Random(6); TW = Mesher(); PL, PST = Mesher(), Mesher()
for zz in (.27, .97, 1.67):
    xx = .7
    while xx < 3.1:
        w_, d_, h_ = rp.uniform(.22, .42), rp.uniform(.22, .36), rp.uniform(.14, .34)
        if xx + w_ > 3.25: break
        c_ = rp.choice((0xB08A5A, 0xB08A5A, 0xC49E6A, 0x9A7448))
        PK.setdefault(c_, Mesher()); B_(PK[c_], (xx + w_ / 2, D - T - .25, zz + h_ / 2 + .02), (w_, d_, h_))
        B_(TW, (xx + w_ / 2, D - T - .25, zz + h_ / 2 + .02), (w_ + .006, .012, h_ + .006)); B_(TW, (xx + w_ / 2, D - T - .25, zz + h_ / 2 + .02), (.012, d_ + .006, h_ + .006))
        fy_ = D - T - .25 - d_ / 2 - .003   # the front face: an address label with a stamp
        B_(PL, (xx + w_ * .3, fy_, zz + .02 + h_ * .4), (w_ * .3, .004, h_ * .3)); B_(PST, (xx + w_ * .4, fy_ - .001, zz + .02 + h_ * .48), (.03, .004, .035))
        xx += w_ + rp.uniform(.03, .1)
for c_, m_ in PK.items(): m_.out('PoShelfParcels', mat('Kraft%06X' % c_, c_, .85), po)
TW.out('PoShelfTwine', TWINE, po); PL.out('PoShelfLabels', CREAM, po); PST.out('PoShelfStamps', RED, po)
SACK = mat('PoSack', 0xC9B48A, .9)
for (sx2, sy2, sz2) in ((1.25, 4.95, 1.0), (1.85, 5.05, .85)):
    put(blob('PoMailSack', [{'co': P(sx2, sy2, .28 * sz2), 'r': .26 * sz2, 'size': (1.0, .85, 1.1)}, {'co': P(sx2, sy2, .55 * sz2), 'r': .14 * sz2}], SACK, res=.03, ratio=.5), po)
    put(torus('PoSackTie', .07 * sz2, .02, P(sx2, sy2, .64 * sz2), TWINE, seg=10, ring=4), po)
    put(cone('PoSackNeck', .05 * sz2, .1 * sz2, .14 * sz2, P(sx2, sy2, .74 * sz2), SACK, verts=8), po)
put(cone('PoStoolSeat', .18, .18, .05, P(-1.2, 4.55, .72), OAK, verts=12), po)
Sv = Mesher()
for k in range(4): a_ = k * math.pi / 2 + .4; B_(Sv, (-1.2 + .12 * math.cos(a_), 4.55 + .12 * math.sin(a_), .35), (.035, .035, .72), (.12 * math.sin(a_), -.12 * math.cos(a_), 0))
B_(Sv, (-1.2, 4.55, .25), (.26, .02, .02)); B_(Sv, (-1.2, 4.55, .25), (.02, .26, .02))
Sv.out('PoStoolLegs', WOODD, po)

# ---------------------------------------------------------------- the customers' side
PB_Y0, PB_Y1, PB_Z0, PB_Z1 = .55, 3.25, .15, 2.3   # PO boxes down the left wall
bx_ = -IX
put(box('PoBoxCase', (.32, PB_Y1 - PB_Y0 + .14, PB_Z1 - PB_Z0 + .1), P(bx_ + .16, (PB_Y0 + PB_Y1) / 2, (PB_Z0 + PB_Z1) / 2), WOODD), po)
put(box('PoBoxCornice', (.4, PB_Y1 - PB_Y0 + .26, .1), P(bx_ + .2, (PB_Y0 + PB_Y1) / 2, PB_Z1 + .1), WOODD, bevel=.01), po)
put(box('PoBoxPlinth', (.36, PB_Y1 - PB_Y0 + .2, .12), P(bx_ + .18, (PB_Y0 + PB_Y1) / 2, .11), WOODD), po)
Bd, Bg, Bk = Mesher(), Mesher(), Mesher(); ncol, nrow = 12, 9
cw, chh = (PB_Y1 - PB_Y0) / ncol, (PB_Z1 - PB_Z0) / nrow
for c in range(ncol):
    for r in range(nrow):
        yy, zz = PB_Y0 + (c + .5) * cw, PB_Z0 + (r + .5) * chh
        B_(Bd, (bx_ + .33, yy, zz), (.02, cw - .025, chh - .025))
        B_(Bg, (bx_ + .343, yy, zz + chh * .15), (.008, cw * .5, chh * .3))
        B_(Bk, (bx_ + .348, yy, zz - chh * .22), (.012, .03, .03))
Bd.out('PoBoxDoors', BRASS, po); Bg.out('PoBoxWindows', mat('PoBoxGlass', 0x2A2420, .2), po); Bk.out('PoBoxDials', IRONP, po)
put(cone('PoClockFace', .22, .22, .03, P(-IX + .03, (PB_Y0 + PB_Y1) / 2, 2.82), CREAM, verts=20, rot=(0, math.pi / 2, 0)), po)
put(torus('PoClockRim', .22, .03, P(-IX + .04, (PB_Y0 + PB_Y1) / 2, 2.82), WOODD, rot=(0, math.pi / 2, 0), seg=20, ring=4), po)
Ch = Mesher(); cy_ = (PB_Y0 + PB_Y1) / 2
B_(Ch, (-IX + .055, cy_ + .04, 2.86), (.008, .1, .018), (.8, 0, 0)); B_(Ch, (-IX + .055, cy_ - .02, 2.9), (.008, .016, .16), (-.25, 0, 0))
for k in range(12): a_ = k * math.tau / 12; B_(Ch, (-IX + .05, cy_ + .18 * math.cos(a_), 2.82 + .18 * math.sin(a_)), (.006, .02, .02))
Ch.out('PoClockHands', IRONP, po)
# a writing desk on the front wall between the door and the window, with an inkwell, a pen and forms
dxc = (DX + DWd / 2 + W0) / 2
Dk = Mesher()
B_(Dk, (dxc, .48, 1.02), (.85, .5, .04), (-.18, 0, 0)); B_(Dk, (dxc, .26, 1.12), (.85, .1, .04))
for sx in (-1, 1):
    B_(Dk, (dxc + sx * .38, .32, .5), (.05, .05, 1.0)); B_(Dk, (dxc + sx * .38, .66, .47), (.05, .05, .94))
B_(Dk, (dxc, .5, .2), (.76, .04, .04))
Dk.out('PoDesk', OAK, po)
put(cone('PoInkwell', .04, .03, .06, P(dxc - .3, .26, 1.17), IRONP, verts=8), po)
put(box('PoPen', (.15, .012, .012), P(dxc - .15, .27, 1.15), WOODD, rot=(0, 0, .4)), po)
Fm_ = Mesher()
for k in range(4): B_(Fm_, (dxc + .1 + k * .015, .5 - k * .01, 1.06 + k * .006), (.22, .3, .006), (-.18, 0, .1 * k))
Fm_.out('PoForms', CREAM, po)
# a cork notice board left of the door, with notes, a poster and red pins
nbx = (-IX + DX - DWd / 2 - .12) / 2
put(box('PoNoticeFrame', (.82, .04, .66), P(nbx, T + .04, 1.62), WOODD), po)
put(box('PoNoticeCork', (.74, .03, .58), P(nbx, T + .055, 1.62), mat('PoCork', 0xB8875A, .9)), po)
rn = _r.Random(21); Nt = {}; Pin = Mesher()
for k in range(7):
    c_ = rn.choice((0xF1E6CC, 0xEFD9A0, 0xD6E2EE, 0xEED6D6, 0xF4F0E6))
    w_, h_ = rn.uniform(.1, .2), rn.uniform(.12, .2); x_, z_ = nbx + rn.uniform(-.25, .25), 1.62 + rn.uniform(-.18, .18)
    Nt.setdefault(c_, Mesher()); B_(Nt[c_], (x_, T + .075, z_), (w_, .006, h_), (0, rn.uniform(-.12, .12), 0))
    B_(Pin, (x_, T + .085, z_ + h_ / 2 - .02), (.018, .015, .018))
for c_, m_ in Nt.items(): m_.out('PoNotes', mat('Note%06X' % c_, c_, .85), po)
Pin.out('PoPins', BERRY, po)
# the right wall: a bench under the window, a wood stove on a stone hearth, a log basket, a framed print
Bn = Mesher(); yb0, yb1 = .6, 1.8
B_(Bn, (IX - .2, (yb0 + yb1) / 2, .46), (.4, yb1 - yb0, .05))
for yy in (yb0 + .06, yb1 - .06):
    for xx in (IX - .36, IX - .05): B_(Bn, (xx, yy, .23), (.05, .05, .44))
B_(Bn, (IX - .03, (yb0 + yb1) / 2, .75), (.04, yb1 - yb0, .1)); B_(Bn, (IX - .03, (yb0 + yb1) / 2, .62), (.04, yb1 - yb0, .08))
Bn.out('PoBench', OAK, po)
for k in range(2):   # two plump seat cushions (a blob of spheres read as a lumpy worm)
    put(box('PoCushion', (.36, .56, .07), P(IX - .2, yb0 + .31 + k * .58, .52), mat('PoCushion', 0x8E3B35, .9), bevel=.03), po)
    put(box('PoCushionPipe', (.37, .57, .012), P(IX - .2, yb0 + .31 + k * .58, .52), mat('PoCushionPipe', 0x6E2A26, .9), bevel=.005), po)
stx, sty = IX - .42, 2.7
put(box('PoHearth', (.9, .9, .04), P(IX - .45, sty, FL + .02), STONE2), po)
put(box('PoStove', (.5, .55, .5), P(stx, sty, .52), IRONP, bevel=.02), po)
put(box('PoStoveTop', (.56, .6, .04), P(stx, sty, .79), IRONP), po)
put(box('PoStoveWindow', (.02, .3, .2), P(stx - .255, sty, .52), EMBER), po)
Sf = Mesher()
for sx in (-1, 1):
    for sy in (-1, 1): B_(Sf, (stx + sx * .2, sty + sy * .22, .16), (.05, .05, .26))
B_(Sf, (stx - .27, sty, .66), (.03, .36, .03)); B_(Sf, (stx - .27, sty, .38), (.03, .36, .03))
for yy in (-.17, .17): B_(Sf, (stx - .27, sty + yy, .52), (.03, .03, .3))
Sf.out('PoStoveIron', IRONP, po)
put(cone('PoStovePipe', .075, .075, ZC - .81, P(stx + .05, sty, (ZC + .81) / 2), IRONP, verts=10), po)
put(cone('PoKettle', .11, .07, .14, P(stx - .05, sty - .08, .88), mat('KettleRed', 0xB33A30, .4), verts=12), po)
put(box('PoKettleSpout', (.12, .025, .025), P(stx - .15, sty - .08, .9), mat('KettleRed', 0xB33A30, .4), rot=(0, -.6, 0)), po)
put(torus('PoKettleBail', .07, .01, P(stx - .05, sty - .08, .97), IRONP, rot=(math.pi / 2, 0, 0), seg=10, ring=3), po)
put(cone('PoLogBasket', .2, .17, .26, P(IX - .25, 2.0, .18), mat('Basket', 0xC79A5C, .8), verts=12), po)
Lg2 = Mesher()
for k, (ox, oz) in enumerate(((-.06, .3), (.06, .3), (0, .38))): B_(Lg2, (IX - .25 + ox, 2.0, oz), (.08, .4, .08), (0, 0, .15 * (k - 1)))
Lg2.out('PoLogs', mat('LogBark', 0x6B4A32, .9), po)
for (fx2, fy2, ax_) in ((IX - .02, 3.25, 'y'), (dxc, T + .03, 'x')):
    sz_ = (.03, .42, .5) if ax_ == 'y' else (.42, .03, .5); inner = (.031, .32, .4) if ax_ == 'y' else (.32, .031, .4)
    put(box('PoFrame', sz_, P(fx2, fy2, 1.85), WOODD), po)
    off = (-.006, 0) if ax_ == 'y' else (0, .006)
    put(box('PoPrint', inner, P(fx2 + off[0], fy2 + off[1], 1.85), mat('PoPrintSky', 0x9FC0D6, .8)), po)
    tri = [(-.14, -.15), (.0, .08), (.14, -.15)]
    if ax_ == 'y': vs = [P(fx2 - .025, fy2 + a_, 1.85 + b_) for a_, b_ in tri]
    else: vs = [P(fx2 + a_, fy2 + .025, 1.85 + b_) for a_, b_ in tri]
    put(poly('PoPrintPeak', vs, [(0, 1, 2)], mat('PoPrintPeak', 0x3E5A6E, .8)), po)
# a postcard spinner by the window and a braided rug inside the door
spx, spy = 2.25, .95
put(cone('PoSpinBase', .2, .2, .03, P(spx, spy, FL + .015), IRONP, verts=12), po)
put(cone('PoSpinPole', .015, .015, 1.6, P(spx, spy, .85), IRONP, verts=6), po)
cards = {}
for t in range(3):
    for k in range(8):
        a_ = k * math.tau / 8 + t * .2; c_ = (0x9FC0D6, 0xE0A23A, 0x7FA35A, 0xD9534F, 0xF1E6CC, 0x6B4C6F)[(k + t) % 6]
        cards.setdefault(c_, Mesher()); B_(cards[c_], (spx + .13 * math.cos(a_), spy + .13 * math.sin(a_), .7 + t * .32), (.12, .006, .17), (0, 0, a_ + math.pi / 2))
for c_, m_ in cards.items(): m_.out('PoPostcards', mat('Card%06X' % c_, c_, .8), po)
for k, (r_, c_) in enumerate(((.62, 0x8E3B35), (.52, 0xE9DFC8), (.42, 0x3E6B4A), (.32, 0x8E3B35), (.22, 0xE9DFC8), (.12, 0x3E6B4A))):
    o_ = cone('PoRug', r_, r_, .012, P(DX, 1.25, FL + .006 + k * .002), mat('Rug%06X' % c_, c_, .95), verts=24)
    o_.scale = (1.0, 1.35, 1.0); put(o_, po)

# ---------------------------------------------------------------- weathered textures on the outside (po_textures.py)
# Each flat material on the post office's meshes with a recipe in po_textures.SPECS is swapped for a textured copy
# (albedo, roughness, normal; WEBP like the asphalt), and those meshes get box-mapped UVs in metres / the recipe's tile:
# faces looking along y take (x, z), along x take (y, z), up or down take (x, y). Other buildings keep their materials.
sys.path.insert(0, HERE); import po_textures as _pt
_tex_cache = {}
def _pbr(name, prefix):
    """A textured copy of material `name` (po_textures recipe): albedo, roughness and normal maps, metalness kept."""
    a, r, nrm, tile = _pt.make(name); n = a.shape[0]
    def img(nm, rgb, data):
        im = bpy.data.images.new(nm, n, n, alpha=False, is_data=data)
        if data: im.colorspace_settings.name = 'Non-Color'
        px = np.ones((n, n, 4), np.float32); px[..., :3] = rgb
        im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im
    src = bpy.data.materials[name]; nm_ = (name if name.startswith(prefix) else prefix + name) + 'Tex'
    m = bpy.data.materials.new(nm_)
    m.use_nodes = True; nt = m.node_tree; bsdf = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    sb = src.node_tree.nodes.get('Principled BSDF')
    if sb: bsdf.inputs['Metallic'].default_value = sb.inputs['Metallic'].default_value
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = img(nm_ + 'Albedo', a, False)
    tr = nt.nodes.new('ShaderNodeTexImage'); tr.image = img(nm_ + 'Rough', r[..., None].repeat(3, -1), True)
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img(nm_ + 'Normal', nrm, True)
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nmap = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(ta.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tr.outputs['Color'], sep.inputs['Color']); nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness'])
    nt.links.new(tn.outputs['Color'], nmap.inputs['Color']); nt.links.new(nmap.outputs['Normal'], bsdf.inputs['Normal'])
    return m, tile
def _box_uv(o, tile, x0):
    me = o.data; mw = o.matrix_world; r3 = mw.to_3x3()
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    for p_ in me.polygons:
        n_ = r3 @ p_.normal; ax = max(range(3), key=lambda i: abs(n_[i]))
        for li in p_.loop_indices:
            w = mw @ me.vertices[me.loops[li].vertex_index].co; x, y, z = w.x - x0, w.y, w.z
            u, v = (x, z) if ax == 1 else (y, z) if ax == 0 else (x, y)
            uv.data[li].uv = (u / tile, v / tile)
def weather(root, x0=0.0, prefix='Po'):
    """Swap every material under `root` that has a recipe in po_textures.SPECS for its textured copy (one per prefix and
    material) and give those meshes box-mapped UVs. Other buildings keep their flat materials."""
    bpy.context.view_layer.update(); n = 0
    for o in [c for c in root.children_recursive if c.type == 'MESH']:
        hit = None
        for slot in o.material_slots:
            nm = slot.material.name if slot.material else ''
            if nm in _pt.SPECS:
                key = (prefix, nm)
                if key not in _tex_cache: _tex_cache[key] = _pbr(nm, prefix); n += 1
                slot.material, hit = _tex_cache[key]
        if hit: _box_uv(o, hit, x0)
    return n
print('PO_TEXTURED', weather(po, X0, 'Po'), 'materials')
