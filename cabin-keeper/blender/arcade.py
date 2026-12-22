# The arcade (Pixel Pines Arcade, on the road in), exec'd by town_map.py: its helpers (mat, Mesher, rects, put, empty, FND...)
# are already defined. All you see of it is clay: build_arcade.py (clay_arcade.glb) outside, build_arcade_inside.py
# (clay_arcade_in.glb) inside. This is what arcade.gd plays with (the cabinets' ArcScreen_<id> empties, the claw in ClawRig), the
# colliders, the glass, the ceiling and the paved court. The lists below are shared with build_arcade_inside.py, which imports them.
import math, random as _r
ARC_X = 560   # its model's spot in the blend (Town_arcade, shop_arcade.tscn)
ARC_GAMES = {'cocoa': 'COCOA CATCH', 'sled': 'SLED HOP', 'pancake': 'PANCAKE TOWER', 'star': 'STAR SWEEP'}   # arcade_games.gd
ARC_OTHER = ['MOOSE MAZE', 'AURORA RALLY', 'YETI BOWL', 'OWL PATROL', 'GLACIER GOLF', 'PINE PILOT', 'FROST FORT', 'LOON LAGOON',
             'TIMBER TUMBLE', 'MAPLE RUN', 'COMET CAFE', 'NIGHT TRAIN', 'BEAVER BUILD', 'CABIN QUEST', 'SNOWBALL STORM', 'LANTERN LANE',
             'ICE PALACE', 'BEAR BRIGADE']


def _arc_cabs():   # every cabinet: (x, y, the way it faces in degrees, its game's name, its screen's id)
    at = [(-7.36, 3.3 + .95 * i, 90, None) for i in range(6)]                                       # along the left wall
    play = {(-1, 1, 4.0): 'cocoa', (-1, 1, 5.9): 'sled', (1, -1, 4.0): 'pancake', (1, -1, 5.9): 'star'}
    at += [(s * 3.0 + f * .41, y, f * 90, play.get((s, f, y))) for s in (-1, 1) for f in (-1, 1) for y in (4.0, 4.95, 5.9)]   # two islands, back to back
    at += [(7.36, y, -90, None) for y in (5.4, 6.35, 7.3, 8.25)]                                    # along the right wall
    others = iter(ARC_OTHER); return [(x, y, a, ARC_GAMES[k] if k else next(others), k or 'x%d' % i) for i, (x, y, a, k) in enumerate(at)]


def _arc_plush():   # where the claw machine's plushies sit, in its own frame (x, y, bottom z over the floor)
    r = _r.Random(7); out = []
    for i in range(5):
        for j in range(4):
            if i < 2 and j < 2: continue   # the chute's corner
            x, y = -.36 + i * .18 + r.uniform(-.03, .03), -.3 + j * .2 + r.uniform(-.03, .03); out.append((x, y, .96 + r.uniform(0, .05)))
    return out


ARC_CABS, ARC_PLUSH, ARC_CLAW = _arc_cabs(), _arc_plush(), (7.28, 3.2, -90)   # the claw machine: x, y, facing


def arcade_bld(key, front, f, w, d, seed=1):
    """Pixel Pines Arcade's colliders, glass, ceiling, court, screens and claw, walk-in, 16 x 12 m."""
    g = empty('ArcBody', (0, 0, 0)); X2, T, FL = w / 2, .22, FND; RZ, CH = FL + 4.1, FL + 3.5
    DR, WIN = (-.7, .7, FL, FL + 2.5), [(-6.9, -1.3, FL + .55, FL + 2.75), (1.3, 6.9, FL + .55, FL + 2.75)]
    W, GL, ED = Mesher(), Mesher(), Mesher()
    for a_, b_, c_, e_ in rects(-X2, X2, -.4, RZ + .55, WIN + [DR]): W.box(((a_ + b_) / 2, T / 2, (c_ + e_) / 2), (b_ - a_, T, e_ - c_))
    W.box((0, d - T / 2, (RZ + .15) / 2), (w, T, RZ + .95)); W.box((0, d / 2, RZ - .1), (w - 2 * T, d - 2 * T, .2)); W.box((0, d / 2, (FL - .43) / 2), (w - 2 * T, d - 2 * T, FL + .37))
    for sx in (-1, 1):
        W.box((sx * (X2 - T / 2), d / 2, (RZ + .15) / 2), (T, d - 2 * T, RZ + .95))
        W.box((sx * 2.68, -1.55, FL + 2.1), (.62, .56, 4.9)); W.box((sx * (X2 - .1), -.2, 2.35), (.62, .5, 4.7))   # the marquee's pylons, the corners'
        ED.box((sx * (X2 + .15), -ARC_COURT / 2, .06), (.12, ARC_COURT, .14))
    for x0, x1, z0, z1 in WIN: GL.box(((x0 + x1) / 2, .11, (z0 + z1) / 2), (x1 - x0, .02, z1 - z0))
    W.out('ArcadeOutside-colonly', STONE, g); GL.out('ArcGlass', mat('ClearGlass', 0xCFE3EA, .05), g)              # shop.gd makes it see-through
    put(box('ArcCeiling', (w - 2 * T, d - 2 * T, .06), (0, d / 2, CH + .05), mat('ArcCeiling', 0x34343E, .9)), g)   # `Ceiling` tells the game you are indoors
    put(box('ArcCourt', (w + .4, ARC_COURT, .2), (0, -ARC_COURT / 2, -.07), mat('ArcPavers', 0xA9A59D, .9), bevel=.02), g); ED.out('ArcCourtEdge', mat('ArcPlinth', 0x6E6C6A, .9), g)
    print('ARCADE_TEXTURED', weather(g, 0.0, 'Arc'), 'materials')
    root = item('Town_arcade', ARC_X); g.location = (ARC_X, 0, 0); parent_keep(g, root)
    for x, y, a, _, sid in ARC_CABS:   # where arcade.gd puts each cabinet's screen: the empty's -Y (Godot +Z) faces out
        t = math.radians(a); e = empty('ArcScreen_' + sid, (ARC_X + x + .299 * math.sin(t), y - .299 * math.cos(t), FL + 1.28), None); e.rotation_euler = (-.23, 0, t); parent_keep(e, root)
    parent_keep(arc_claw(FL), root)
    empty('ShopLight', (ARC_X, 5.0, CH - .4), root)
    return g


def arc_claw(FL):
    """The claw machine's moving parts under one empty (ClawRig, moved by arcade.gd), built in the machine's own frame."""
    GREY, CHROME, RZ0 = metal('ArcClawGrey', 0x8A8E96, .35), metal('ArcChrome', 0xD6DAE0, .15), 1.93
    rig = empty('ClawRig', (0, 0, 0))
    CT = Mesher(); CT.box((0, 0, 0), (.12, .12, .05)); CT.box((0, 0, .03), (.9, .04, .02))   # the cart and the bridge it runs on
    cart = poly('NoColClawCart', CT.v, CT.f, GREY); cart.location = (0, 0, RZ0); put(cart, rig)
    CBL = Mesher(); CBL.cyl((0, 0, -.5), .005, 1.0, n=5)   # 1 m down from its origin on the cart: arcade.gd scales it to the drop
    cab = poly('NoColClawCable', CBL.v, CBL.f, CHROME); cab.location = (0, 0, RZ0); put(cab, cart)
    head = ico('NoColClawHead', .035, (0, 0, RZ0 - .12), CHROME, sub=2); put(head, cart)
    for p in range(3):
        a = p * math.tau / 3; PM = Mesher(); PM.box((0, 0, -.045), (.012, .012, .09)); PM.box((-.012, 0, -.095), (.03, .012, .012))
        pr = poly('NoColClawProng%d' % p, PM.v, PM.f, CHROME); pr.location = (.03 * math.cos(a), .03 * math.sin(a), RZ0 - .13); pr.rotation_euler = (0, -.35, a); put(pr, head)
    hp = empty('ClawPlush', (0, 0, RZ0 - .36)); put(hp, head)   # shown only while the claw carries a prize
    fur, pale, black = mat('ArcPlush3', 0x7CC67A, .9), mat('ArcPlush1', 0xF2EEE6, .9), mat('ArcBlack', 0x141318, .5); s, z = 1.5, RZ0 - .36
    for x, y, h, r, m, sc in ((0, 0, .045, .05, fur, (1, .9, 1.05)), (0, -.01, .115, .042, fur, (1, 1, 1)), (-.03, 0, .15, .015, fur, (1, 1, 1)), (.03, 0, .15, .015, fur, (1, 1, 1)),
                              (0, -.045, .105, .016, pale, (1, 1, 1)), (-.016, -.045, .13, .006, black, (1, 1, 1)), (.016, -.045, .13, .006, black, (1, 1, 1))):
        put(ico('NoColClawPlush', r * s, (x * s, y * s, z + h * s), m, scale=sc, sub=2), hp)
    for i, (x, y, z) in enumerate(ARC_PLUSH): put(empty('ClawSpot_%d' % i, (x, y, z + .2)), rig)   # the plushies' tops
    put(empty('ClawChute', (-.3, -.28, 1.3)), rig)
    rig.location = (ARC_X + ARC_CLAW[0], ARC_CLAW[1], FL); rig.rotation_euler = (0, 0, math.radians(ARC_CLAW[2]))   # built at the origin: now into the machine
    return rig
