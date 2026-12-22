# The church at the end of Church Lane (Maplewood Falls Community Church), exec'd by town_map.py: its helpers (mat, Mesher, rects,
# put, empty, FND...) are already defined. All you see of it is clay: build_church.py (clay_church.glb: the walls, the doors, the
# bell church.gd swings) and build_church_inside.py (clay_church_in.glb). This is what you bump into, the ceilings that tell
# the game you are indoors, and the light's marker.
CH_X = 600   # its model's spot in the blend (Town_church, shop_church.tscn)
CH_TD = 3.4  # the tower's depth: the door is at y 0, the nave's front wall at y CH_TD


def church_bld(key, front, f, w, d, seed=1):
    """The church's colliders and ceilings, walk-in, 11 x 24 m: a tower in front (its room the vestibule), a nave, an apse."""
    g = empty('ChurchBody', (0, 0, 0)); PLAST = mat('ChurchPlaster', 0xF1EBDD, .85)
    X2, T, FL, TD, TW, AW = w / 2, .22, FND + .45, CH_TD, 1.8, 2.2   # half width, walls, floor, the tower's depth and half width, the apse's
    Y1 = d - 2.6; EZ = FL + 5.4; RIDGE = EZ + X2; TZ = RIDGE + .2; AZ = FL + 6.2; IX, VZ, MY = X2 - T, FL + 5.0, (TD + Y1) / 2
    W = Mesher()
    for hw, y0, y1 in ((TW, 0, TD), (X2, TD, Y1), (AW + T, Y1, d)): W.box((0, (y0 + y1) / 2, (FL - .5) / 2), (2 * hw + .14, y1 - y0 + .14, FL + .5))   # the base and the floors
    for sx in (-1, 1):
        for x, y0, y1, z1 in ((X2, TD, Y1, EZ), (TW, 0, TD, TZ), (AW + T, Y1, d, AZ)): W.box((sx * (x - T / 2), (y0 + y1) / 2, (FL + z1) / 2), (T, y1 - y0, z1 - FL))
        W.box((sx * (X2 + .5) / 2, MY, RIDGE + .1 - (X2 + .5) / 2), ((X2 + .5) * math.sqrt(2), Y1 - TD + .7, .1), (0, sx * math.pi / 4, 0))   # the roof
        for y, z in ((-1.48, .9), (-.05, FL + .9)): W.box((sx * 1.5, y, z / 2), (.08, .08, z))                                              # the steps' rails
        W.box((sx * 1.5, -.765, (FL + 1.8) / 2), (.08, math.hypot(1.43, FL) + .1, .06), (math.atan2(FL, 1.43), 0, 0))
    for y, hw, z1, hole in ((T / 2, TW, TZ, (-.9, .9, FL, FL + 2.55)), (TD + T / 2, X2, EZ, (-1.0, 1.0, FL, FL + 2.9)), (Y1 - T / 2, X2, EZ, (-AW, AW, FL, FL + 5.6)), (d - T / 2, AW + T, AZ, (0, 0, 0, 0))):
        for a_, b_, c_, e_ in rects(-hw, hw, FL, z1, [hole]): W.box(((a_ + b_) / 2, y, (c_ + e_) / 2), (b_ - a_, T, e_ - c_))
    W.box((0, (Y1 + d) / 2, AZ), (2 * AW + 2 * T, 2.6, .2)); W.box((-4.6, -2.6, 1.0), (1.7, .2, 2.0))               # the apse's roof, the notice board
    for k in range(3): W.box((0, (-.4, -1.34, -.98)[k], FL * (3, 1, 2)[k] / 6), (2.9, (.8, .36, .36)[k], FL * (3, 1, 2)[k] / 3))   # the landing and two steps
    W.out('ChurchOutside-colonly', STONE, g)
    put(box('ChurchCeilingVestibule', (2 * TW - 2 * T, TD - T, .04), (0, (TD + T) / 2, FL + 3.06), PLAST), g)
    put(box('ChurchCeilingApse', (2 * AW, d - Y1, .08), (0, (Y1 + d) / 2 - .1, FL + 5.72), PLAST), g)
    for sx in (-1, 1): put(box('ChurchCeilingAisle', (1.6, Y1 - TD - 2 * T, .06), (sx * 4.48, MY, VZ + .05), PLAST), g)
    a, h = 3.85, 4.14; c = (h * h - a * a) / (2 * a); half = [(math.cos(t) * (a + c) - c, VZ + math.sin(t) * (a + c)) for t in np.linspace(0, math.atan2(h, c), 9)]   # just outside the clay vault, the same pointed arch
    prof = half + [(-x_, z_) for x_, z_ in half[-2::-1]]; n = len(prof)
    put(poly('ChurchCeilingVault', [(x_, y_, z_) for y_ in (TD + T, Y1 - T) for x_, z_ in prof], [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)], PLAST), g)
    root = item('Town_church', CH_X); g.location = (CH_X, 0, 0); parent_keep(g, root)
    empty('ShopLight', (CH_X, MY - .1, FL + 4.0), root)
    return g
