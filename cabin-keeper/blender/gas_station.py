# ---------------------------------------------------------------- Maplewood Falls: Hollis Oil & Gas (the gas station)
# Run by build_town.py after the post office (it needs letters(), weather() and the shop helpers); writes Town_gas.
# Kevin's references (2026-12-12), the fourth the main one: an old two-storey white clapboard house with the station on
# its ground floor (HOME OWNED-OPERATED painted on a board across the upper floor) and a porch roof on white posts reaching
# out over red pumps. From the others: a kiosk storefront with a red sign band and a glass door (the Esso kiosk), a red
# canopy fascia and a SELF SERVE ISLAND sign on the pump island (the Texaco forecourt), a service bay with a red band, a
# garage door and oil cans and tyres on show (the Shell station), and the tall pole sign by the road (the CAFE sign, with a
# round lit emblem like the Texaco one). Our own brand: a maple leaf in a red ring, HOLLIS.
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
# ---------------------------------------------------------------- the shop inside (walk-in; Christian's 90s gas station references, 2026-12-12)
# A little convenience store in the house's ground floor, not the service bay: checker floor, wood-panel wainscot under
# cream walls, a drop ceiling with fluorescent tubes, three lit glass-door coolers along the back wall, two snack aisles
# with end caps and clip strips, a wall of sundries and a map spinner on the west side, and on the east the counter
# (register, a tiered candy rack in front, a price board and a back shelf behind the clerk), the coffee station with
# its pots and cups, and a two-tank slush machine. Neon COFFEE and SNACKS signs. Markers: GasCounterSpot (where a
# customer stands to buy), Shopkeeper (behind the counter), GasShopLight_* (gas_station.gd hangs a light at each).
def gas_shop(root, B, C, say, r_, W2, RD, FL, TILEA, TILEB, IWALL, RED, CREAMP, CHROME, DARK, GLASS):
    X0, X1, CZ = -W2 + .25, W2 - .25, 2.95                 # the room's inner walls (east, west) and the ceiling
    PANEL, PANELD = mat('GasPanelWood', 0x6E4A2C, .6), mat('GasPanelGroove', 0x4A3020, .7)
    SHELF, GOND = mat('GasShelfMetal', 0xDCD8CE, .5), mat('GasGondola', 0x8C2A22, .5)
    LIT = glow('GasShopTubeLit', 0xF4F8FF, 2.6, .2)       # always on (gas_station.gd only dims the forecourt's GasTube)
    NEON_O, NEON_B, NEON_R = glow('GasNeonOrange', 0xFF8A3A, 4.0, .3), glow('GasNeonBlue', 0x5AB4FF, 4.0, .3), glow('GasNeonRed', 0xFF3A30, 4.0, .3)
    SLUSH_R, SLUSH_B = glow('GasSlushRed', 0xE0303A, 1.2, .1), glow('GasSlushBlue', 0x2A8AE8, 1.2, .1)
    COOL = glow('GasCoolerLit', 0xCFE2F2, .45, .1)
    GCOL = [0xC8442E, 0x3E6E9E, 0xE0B23A, 0x4E8A4E, 0xEFE3C8, 0xD8742A, 0x8A3A8E]
    GOODS = [Mesher() for _ in GCOL]
    LBL, MET, CAP = Mesher(), Mesher(), Mesher()   # label bands, can tops and bag crimps, bottle caps and jar lids
    def product(kind, cx, cy, z, w, d_, h, col, along):
        """One item standing on a shelf at z: a box of crackers with a label band, a chip bag crimped top and bottom, a can,
        a bottle or a jar."""
        G = GOODS[col]
        def bx(M, dx, dz, sw, sd, sh):
            M.box((cx + (dx if along == 'x' else 0), cy + (dx if along != 'x' else 0), z + dz), (sw, sd, sh) if along == 'x' else (sd, sw, sh))
        if kind == 'box':
            bx(G, 0, h / 2, w, d_, h); bx(LBL, 0, h * .45, w + .004, d_ + .004, h * .28)
        elif kind == 'bag':
            bx(G, 0, h / 2, w, d_ * .45, h * .86); bx(G, 0, h / 2, w * .92, d_ * .6, h * .6)   # the puffed middle
            bx(MET, 0, h - .012, w * .98, .012, .024); bx(MET, 0, .012, w * .98, .012, .024)
        elif kind == 'can':
            G.cyl((cx, cy, z + h / 2), w / 2, h, 10); MET.cyl((cx, cy, z + h + .004), w / 2 * .92, .008, 10)
            LBL.cyl((cx, cy, z + h * .5), w / 2 + .002, h * .3, 10)
        elif kind == 'bottle':
            G.cyl((cx, cy, z + h * .36), w / 2, h * .72, 10); G.cyl((cx, cy, z + h * .8), w / 2 * .45, h * .2, 8)
            LBL.cyl((cx, cy, z + h * .38), w / 2 + .002, h * .26, 10); CAP.cyl((cx, cy, z + h * .95), w / 2 * .5, h * .08, 8)
        else:   # a jar
            G.cyl((cx, cy, z + h / 2), w / 2, h, 12); CAP.cyl((cx, cy, z + h + .012), w / 2 + .004, .024, 12)
            LBL.cyl((cx, cy, z + h * .5), w / 2 + .002, h * .45, 12)
    SIZES = {'box': ((.07, .12), (.14, .26)), 'bag': ((.12, .18), (.16, .26)), 'can': ((.064, .066), (.11, .12)),
             'bottle': ((.06, .075), (.2, .26)), 'jar': ((.08, .1), (.1, .14))}
    def goods_row(x0, x1, y, z, deep, along='x', hmax=.28, kinds=('box', 'bag', 'can', 'bottle', 'jar')):
        """A shelf's worth of products: each one in a run of 3 to 6 facings, like a real store, never taller than hmax."""
        t = x0 + .03
        while t < x1 - .07:
            kind = r_.choice(kinds); (w0, w1), (h0, h1) = SIZES[kind]
            w = r_.uniform(w0, w1); h = min(hmax, r_.uniform(h0, h1)); col = r_.randrange(len(GCOL))
            d_ = min(deep * .9, w * (.4 if kind in ('box', 'bag') else 1.0) + (.05 if kind == 'box' else 0))
            for k in range(r_.randint(3, 6)):
                if t + w > x1 - .03: break
                product(kind, t + w / 2 if along == 'x' else y, y if along == 'x' else t + w / 2, z, w, d_, h, col, along)
                t += w + .008
            t += .02

    # ---- floor, ceiling, walls
    TL = (Mesher(), Mesher())
    for i, lx in enumerate(np.arange(X0, X1 - .01, .3)):
        for j, ly in enumerate(np.arange(.14, RD - .01, .3)):
            TL[(i + j) % 2].box((lx + .15, ly + .15, FL - .01), (.3, .3, .02))
    TL[0].out('GasShopTile', TILEA, root); TL[1].out('GasShopTile', TILEB, root)
    B('GasShopFloor', (X1 - X0, RD, .2), (0, RD / 2, FL - .12), mat('GasFound2', 0x8A8478, .9))
    B('GasShopCeiling', (X1 - X0, RD + .1, .06), (0, RD / 2, CZ + .03), IWALL)
    B('GasShopBackWall', (X1 - X0, .04, CZ - FL), (0, RD - .02, (CZ + FL) / 2), IWALL)
    for sx in (-1, 1): B('GasShopInnerSide', (.04, RD, CZ - FL), (sx * (X1 - .02), RD / 2, (CZ + FL) / 2), IWALL)   # on the clapboard's inner face (at + .02 it was buried in it and the siding showed inside)
    G_ = Mesher(); WS = Mesher()
    for xx in np.arange(X0 + .6, X1, .6): G_.box((xx, RD / 2, CZ - .005), (.02, RD, .01))     # the drop ceiling's grid
    for yy in np.arange(.6, RD, .6): G_.box((0, yy, CZ - .005), (X1 - X0, .02, .01))
    G_.out('GasCeilingGrid', mat('GasGrid', 0xBDB6A6, .6), root)
    for sx in (-1, 1):   # wood-panel wainscot on both side walls, grooved, with a chair rail
        wx = sx * (X1 - .05)
        B('GasWainscot', (.02, RD - .1, 1.1), (wx, RD / 2, FL + .55), PANEL)
        for yy in np.arange(.2, RD - .1, .2): WS.box((wx - sx * .012, yy, FL + .55), (.006, .02, 1.1))
        WS.box((wx - sx * .02, RD / 2, FL + 1.12), (.04, RD - .1, .05))
    B('GasWainscotBack', (X1 - X0, .02, 1.1), (0, RD - .045, FL + .55), PANEL)
    WS.out('GasWainscotGroove', PANELD, root)
    for k, (fx, fy) in enumerate(((-1.7, 1.5), (1.4, 1.5), (-1.7, 3.6), (1.4, 3.6))):   # fluorescent fixtures in the grid
        B('GasShopFixture', (1.25, .32, .05), (fx, fy, CZ - .03), mat('GasFixture', 0xECE8DE, .5))
        B('GasShopTube', (1.15, .26, .02), (fx, fy, CZ - .065), LIT)
        empty('GasShopLight_%d' % k, (fx, fy, CZ - .3), root)
    B('GasDoorMat', (1.5, .9, .012), (0, .62, FL + .006), mat('GasMat', 0x2E3236, .95))
    # ---- the coolers along the back wall: three lit glass doors, bottles and cans on wire shelves inside
    CX0, CX1, CD = -.9, 2.7, .72
    CW_ = mat('GasCoolerWhite', 0xEDE8DC, .5)   # an open case: back, sides, top and base, the drinks inside behind the glass
    B('GasCoolerBase', (CX1 - CX0, CD, .12), ((CX0 + CX1) / 2, RD - CD / 2, FL + .06), CW_)
    B('GasCoolerTop', (CX1 - CX0, CD, .2), ((CX0 + CX1) / 2, RD - CD / 2, FL + 2.2), CW_)
    for xx in (CX0 + .03, CX1 - .03): B('GasCoolerSide', (.06, CD, 2.3), (xx, RD - CD / 2, FL + 1.15), CW_)
    B('GasCoolerInside', (CX1 - CX0 - .12, .02, 2.0), ((CX0 + CX1) / 2, RD - .08, FL + 1.12), COOL)   # the lit back, behind the drinks
    CF = Mesher(); BT = [Mesher(), Mesher(), Mesher(), Mesher()]
    ND = 3; dw = (CX1 - CX0) / ND
    for k in range(ND):
        x0, x1 = CX0 + k * dw, CX0 + (k + 1) * dw
        for xx in (x0 + .03, x1 - .03): CF.box((xx, RD - CD - .02, FL + 1.12), (.05, .04, 2.0))
        for zz in (FL + .12, FL + 2.12): CF.box(((x0 + x1) / 2, RD - CD - .02, zz), (dw, .04, .06))
        CF.box((x1 - .14, RD - CD - .06, FL + 1.15), (.03, .05, .6))   # the handle
        for row in range(5):
            zz = FL + .2 + row * .38
            CF.box(((x0 + x1) / 2, RD - CD / 2 - .05, zz), (dw - .08, CD - .2, .01))
            t = x0 + .08
            while t < x1 - .1:   # runs of one drink: cans on some shelves, bottles on others
                kind = 'can' if row % 2 else 'bottle'; w = .066; h = .12 if kind == 'can' else .3; col = r_.randrange(len(GCOL))
                for k2 in range(r_.randint(4, 7)):
                    if t + w > x1 - .08: break
                    for yb in (RD - CD + .16, RD - CD + .3):
                        product(kind, t + w / 2, yb, zz + .006, w, w, h, col, 'x')
                    t += w + .01
                t += .03
    CF.out('GasCoolerFrame', CHROME, root)
    for k, M_ in enumerate(BT): M_.out('GasCoolerDrinks', mat('GasDrink%d' % k, (0xC8442E, 0x3E8A4E, 0xE0B23A, 0x2E5EA8)[k], .3), root)
    B('GasCoolerGlass', (CX1 - CX0 - .06, .02, 1.94), ((CX0 + CX1) / 2, RD - CD - .015, FL + 1.12), GLASS)
    B('GasCoolerHead', (CX1 - CX0, .05, .26), ((CX0 + CX1) / 2, RD - CD - .03, FL + 2.45), RED)
    say('GasCoolerText', 'COLD DRINKS', ((CX0 + CX1) / 2, RD - CD - .06, FL + 2.45), CREAMP, w=2.0, h=.15)
    # an ice chest beside them, frosted lid
    B('GasIceChest', (.95, .7, .85), (3.25, RD - .4, FL + .425), mat('GasChestWhite', 0xF0EEE6, .4))
    B('GasIceLid', (.97, .72, .06), (3.25, RD - .4, FL + .88), mat('GasChestBlue', 0x2D5A8E, .4))
    say('GasIceText', 'ICE', (3.25, RD - .765, FL + .55), mat('GasIceBlueT', 0x2D5A8E, .4), w=.4, h=.2)
    # ---- two snack aisles (double-sided gondolas, red ends) with end caps and a clip strip of bags on the front end
    SH_ = Mesher(); GE = Mesher(); CLIP = Mesher()
    for gx in (-.85, 1.15):
        y0, y1, hh = 1.6, 3.4, 1.45
        GE.box((gx, (y0 + y1) / 2, FL + .07), (.78, y1 - y0, .14))                 # the kick base
        SH_.box((gx, (y0 + y1) / 2, FL + hh / 2), (.04, y1 - y0, hh))               # the spine
        for yy in (y0, y1): GE.box((gx, yy, FL + hh / 2), (.8, .04, hh))            # the end panels, red
        for sd in (-1, 1):
            for zz in (.18, .52, .86, 1.2):
                SH_.box((gx + sd * .2, (y0 + y1) / 2, FL + zz), (.36, y1 - y0 - .06, .02))
                goods_row(y0 + .03, y1 - .03, gx + sd * .2, FL + zz + .012, .3, along='y', hmax=.3 if zz < 1.0 else .22)
            SH_.box((gx + sd * .39, (y0 + y1) / 2, FL + .18 + .06), (.015, y1 - y0 - .06, .1))   # price rails
        for ey, sd in ((y0, -1), (y1, 1)):   # end caps: a short shelf unit off each end
            for zz in (.18, .55, .92):
                SH_.box((gx, ey + sd * .2, FL + zz), (.76, .36, .02))
                goods_row(gx - .36, gx + .36, ey + sd * .2, FL + zz + .012, .3, hmax=.32)
        CLIP.box((gx + .3, y0 - .42, FL + 1.1), (.02, .01, .9))                     # a clip strip of chip bags on the front end cap
        for k in range(6):
            product('bag', gx + .3, y0 - .44, FL + 1.43 - k * .14, .16, .07, .13, r_.randrange(len(GCOL)), 'x')
        GOODS[r_.randrange(len(GCOL))].box((gx, y0 - .2, FL + 1.25), (.72, .3, .02))   # the end cap's header card
    GE.out('GasGondolaEnds', GOND, root); SH_.out('GasShelves', SHELF, root); CLIP.out('GasClipStrip', CHROME, root)
    # ---- the west wall: sundries on wall shelves (oil, maps, hand warmers, batteries), a map spinner by the window
    WS2 = Mesher()
    wx = X1 - .2
    for zz in (.15, .55, .95, 1.35, 1.75):
        WS2.box((wx, 2.25, FL + zz), (.36, 2.3, .025))
        goods_row(1.12, 3.38, wx, FL + zz + .012, .3, along='y', hmax=.28)
    for yy in (1.1, 3.4): WS2.box((wx, yy, FL + 1.0), (.38, .03, 2.0))
    WS2.out('GasWallShelves', mat('ShelfWood', 0x9A6A40, .7), root)
    C('GasSpinnerPole', .015, .015, 1.6, (3.0, .95, FL + .8), CHROME, verts=8)
    C('GasSpinnerBase', .22, .25, .05, (3.0, .95, FL + .025), DARK, verts=14)
    for k in range(8):
        a = k / 8 * math.tau
        for zz in (.7, 1.05, 1.4):
            GOODS[(k + int(zz * 10)) % len(GCOL)].box((3.0 + math.cos(a) * .1, .95 + math.sin(a) * .1, FL + zz), (.1, .012, .2), rot=(0, 0, a + math.pi / 2))   # folded maps in the pockets
    say('GasMapsText', 'MAPS', (3.0, .78, FL + 1.75), RED, w=.3, h=.1)
    B('GasMapsCard', (.36, .01, .14), (3.0, .79, FL + 1.75), mat('GasPoster2', 0xF4EEDC, .8))
    # ---- the counter on the east side, facing the aisles: the register, a candy rack in front, a price board behind
    KX_, KY0, KY1 = -2.75, .95, 3.2
    B('GasCounter', (.62, KY1 - KY0, 1.0), (KX_, (KY0 + KY1) / 2, FL + .5), mat('CafeOak', 0x4A2E1C, .6))
    B('GasCounterTop', (.74, KY1 - KY0 + .08, .05), (KX_, (KY0 + KY1) / 2, FL + 1.02), mat('GasLino', 0x6E5A44, .5))
    B('GasCounterFace', (.02, KY1 - KY0 - .1, .8), (KX_ + .32, (KY0 + KY1) / 2, FL + .5), mat('GasCounterRed', 0xA8302A, .5))
    n0_ = set(root.children)
    cash_register(root, KX_ - .05, 2.55, FL + 1.045, s=.9)
    for o_ in set(root.children) - n0_:
        if o_.name.startswith('Register'): o_.rotation_euler.z = -math.pi / 2   # keys to the clerk (east)
    CR = Mesher()   # the candy rack on the counter's front: three stepped tiers of bars
    for k in range(3):
        zz = FL + .3 + k * .22; xx = KX_ + .5 - k * .07
        CR.box((xx, 1.9, zz), (.2, 1.3, .02))
        t = 1.27
        while t < 2.52:
            w = r_.uniform(.06, .1)
            GOODS[r_.randrange(len(GCOL))].box((xx, t + w / 2, zz + .04), (.16, w - .01, .06))
            t += w
    CR.out('GasCandyRack', CHROME, root)
    B('GasCandyRackSide', (.3, .02, .75), (KX_ + .43, 1.24, FL + .4), CHROME)
    B('GasCandyRackSide', (.3, .02, .75), (KX_ + .43, 2.56, FL + .4), CHROME)
    C('GasGumJar', .07, .08, .2, (KX_ + .05, 1.25, FL + 1.15), GLASS, verts=12)
    C('GasGumBalls', .06, .065, .12, (KX_ + .05, 1.25, FL + 1.11), mat('GasGum', 0xE05A7A, .3), verts=10)
    B('GasLotteryStand', (.25, .18, .3), (KX_ + .05, 1.75, FL + 1.2), mat('GasStandBlue', 0x2D5A8E, .4))
    # behind the clerk: a back shelf of sundries, and the price board above it
    BS = Mesher()
    for zz in (.9, 1.3, 1.7):
        BS.box((X0 + .17, (KY0 + KY1) / 2, FL + zz), (.3, KY1 - KY0, .02))
        goods_row(KY0 + .05, KY1 - .05, X0 + .17, FL + zz + .012, .24, along='y', hmax=.2)
    BS.out('GasBackShelf', mat('ShelfWood', 0x9A6A40, .7), root)
    B('GasPriceBoard', (.04, 2.0, .55), (X0 + .03, (KY0 + KY1) / 2, FL + 2.3), mat('GasBoardDark', 0x23262A, .6))
    for k, (txt, col) in enumerate((('HOT COFFEE  50c', 0xF4EEDC), ('HAND WARMERS  1', 0xE0B23A), ('BAIT  ·  MAPS  ·  ICE', 0xF4EEDC))):
        say('GasPriceText%d' % k, txt, (X0 + .06, (KY0 + KY1) / 2, FL + 2.48 - k * .16), mat('GasPriceT%d' % k, col, .5), w=1.7, h=.1, turn=math.pi / 2)
    empty('Shopkeeper', (KX_ - .75, 2.1, FL), root)
    empty('GasCounterSpot', (KX_ + .95, 2.1, FL), root)
    # ---- the coffee station and the slush machine on a counter along the back wall, east of the coolers
    SX0, SX1 = X0, -1.15
    B('GasCoffeeCounter', (SX1 - SX0, .6, .92), ((SX0 + SX1) / 2, RD - .32, FL + .46), mat('CafeOak', 0x4A2E1C, .6))
    B('GasCoffeeTop', (SX1 - SX0 + .04, .64, .05), ((SX0 + SX1) / 2, RD - .32, FL + .945), mat('GasLino', 0x6E5A44, .5))
    B('GasBrewer', (.75, .38, .5), (X0 + .5, RD - .26, FL + 1.22), mat('GasBrewerBlack', 0x2A2A2C, .4))
    for k in range(3):   # pots on the warmers
        px = X0 + .25 + k * .25
        C('GasWarmer', .08, .08, .02, (px, RD - .42, FL + .98), DARK, verts=12)
        C('GasCoffeePot', .075, .065, .17, (px, RD - .42, FL + 1.075), mat('GasGlassBrown', 0x3A2416, .1), verts=12)
        C('GasPotHandle', .02, .02, .07, (px + .09, RD - .42, FL + 1.09), DARK, verts=6)
    for k in range(3):   # cup stacks and lids
        C('GasCups', .045, .04, .34, (X0 + 1.05 + k * .12, RD - .45, FL + 1.14), mat('GasCupWhite', 0xF4F1EA, .6), verts=12)
    B('GasCreamer', (.3, .14, .09), (X0 + 1.35, RD - .5, FL + 1.015), mat('GasCreamerT', 0xC9A15A, .5))
    # the slush machine: two tall lit tanks on a base, a header with the name
    MX = -1.8
    B('GasSlushBase', (.62, .45, .32), (MX, RD - .34, FL + 1.13), mat('GasSlushSteel', 0xB8BCC0, .3))
    for k, (dx, m_) in enumerate(((-.15, SLUSH_B), (.15, SLUSH_R))):
        C('GasSlushTank', .12, .13, .5, (MX + dx, RD - .36, FL + 1.54), m_, verts=14)
        B('GasSlushTap', (.06, .08, .1), (MX + dx, RD - .6, FL + 1.18), CHROME)
    B('GasSlushHead', (.66, .4, .2), (MX, RD - .34, FL + 1.89), mat('GasSlushYellow', 0xF2C23A, .4))
    say('GasSlushText', 'SLUSH', (MX, RD - .545, FL + 1.89), RED, w=.48, h=.12)
    # neon on the back wall: COFFEE over the station, SNACKS over the west shelves
    say('GasNeonCoffee', 'COFFEE', (X0 + .7, RD - .06, FL + 2.25), NEON_O, w=.95, h=.2)
    say('GasNeonSnacks', 'SNACKS', (X1 - .06, 2.25, FL + 2.3), NEON_B, w=1.0, h=.2, turn=-math.pi / 2)
    say('GasNeonOpen', 'OPEN', (2.3, .12, FL + 2.0), NEON_R, w=.5, h=.16)   # in the window, read from the forecourt
    B('GasNeonBack', (.62, .02, .26), (2.3, .14, FL + 2.0), mat('GasNeonBacker', 0x1A1A1C, .6))
    # a trash can by the door
    C('GasTrash', .2, .17, .6, (-1.15, .45, FL + .3), mat('GasTrashBrown', 0x5A3A22, .6), verts=14)
    for k, M_ in enumerate(GOODS): M_.out('GasGoods', mat('GasGoods%d' % k, GCOL[k], .45), root)
    LBL.out('GasGoodsLabel', mat('GasLabelCream', 0xF4EEDC, .5), root); MET.out('GasGoodsMetal', CHROME, root)
    CAP.out('GasGoodsCap', mat('GasLidGold', 0xC9A15A, .3), root)


def _gas():
    import random as _rg
    root = item('Town_gas', 0)
    r_ = _rg.Random(42)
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

    # ---- materials (the textured ones are swapped in by weather())
    CLAP, CLAPE = mat('GasClapboard', 0xECE7DA, .8), mat('GasClapEdge', 0xCFC9BC, .85)
    TRIM, RED, RED2 = mat('GasTrim', 0xF2EEE4, .7), mat('GasRed', 0xB52F27, .55), mat('GasPumpRed', 0xC2322A, .45)
    CREAM, BLUE, GREEN = mat('GasPumpCream', 0xEFE6D0, .5), mat('GasBlue', 0x2D5A8E, .5), mat('GasSignGreen', 0x2F5E3E, .6)
    BOARD, CONC, BLOCK = mat('GasBoard', 0xEFE3C4, .7), mat('GasConcrete', 0xA9A59D, .9), mat('GasBlock', 0xE4DDCB, .85)
    SHING, FOUND = mat('GasShingle', 0x5E605C, .9), mat('GasFoundation', 0x8E8A84, .9)
    YELLOW, DARK = mat('GasYellow', 0xE0B23A, .6), mat('GasPumpBase', 0x2A2A2C, .6)
    CHROME = mat('Chrome', 0xD8DCE0, .15); b_ = CHROME.node_tree.nodes.get('Principled BSDF'); b_.inputs['Metallic'].default_value = .95
    RUBBER, JOINT = mat('GasHose', 0x1C1C1E, .55), mat('GasJoint', 0x55524C, .95)
    CREAMP, NAVY, BROWN = mat('GasLetters', 0xF3EAD6, .6), mat('GasNavy', 0x22324E, .6), mat('GasBrown', 0x5A3A26, .7)
    GLASS = mat('ClearGlass', 0xCFE3EA, .05)                         # gas_station.gd makes it see-through
    DIAL, POSTER = mat('GasDial', 0x15181A, .15), mat('GasPoster', 0xF4EEDC, .8)
    WLIT_ = SHOP_COMMON['WGLASS']                                    # lit upstairs windows, warm at night
    GLOBE, TUBE = glow('GasGlobe', 0xFFF4DE, 1.6, .2), glow('GasTube', 0xF2F6FF, 3.0, .2)
    SIGNLIT, COOLER = glow('GasSignFace', 0xF6EEDC, 1.1, .4), glow('GasCooler', 0xDDEEFF, 1.6, .1)
    BAYLIT, LAMPLIT = glow('GasBayGlass', 0xE8C890, 1.2, .1), glow('GasLampLit', 0xFFE2B0, 2.6, .3)
    TILEA, TILEB, IWALL = mat('GasTileRed', 0xA8382E, .5), mat('GasTileCream', 0xEDE4CE, .5), mat('GasInterior', 0xE9DDBD, .8)
    CURT, LEAFM, IRON = mat('GasCurtain', 0xB5473A, .9), mat('MapleRed', 0xC4572E, .6), mat('LanternIron', 0x2A2826, .5)
    WOODB = mat('BenchWood', 0x6E4A2E, .8)

    def B(name, size, at, m, rot=(0, 0, 0), bevel=0.0): return put(box(name, size, at, m, rot=rot, bevel=bevel), root)
    def C(name, r1, r2, h, at, m, verts=12, rot=(0, 0, 0)): return put(cone(name, r1, r2, h, at, m, verts=verts, rot=rot), root)
    def S(name, elems, res=.03): return put(blob(name, elems, SNOW, res=res, ratio=.5), root)
    def shell(name, v, f, m):                          # a closed mesh: faces turned outward whatever the winding came out as
        o = poly(name, v, f, m); bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); return put(o, root)
    def say(name, txt, at, m, w=None, h=None, fnt='Bungee-Regular.ttf', turn=0.0, depth=.012):
        return letters('GasTxt' + name[3:], txt, fnt, 1.0, depth, at, m, root, width=w, height=h, turn=turn)   # lettering: no collider
    def icicles_x(x0, x1, y, ztop, seed):              # a row of icicles hanging from an edge along x
        ir = _rg.Random(seed); v, f = [], []; t = x0
        while t < x1:
            if ir.random() < .7:
                L_ = ir.uniform(.07, .34) * (1.5 if ir.random() < .12 else 1); w = ir.uniform(.02, .04); n = len(v)
                v += [(t - w, y - w, ztop), (t + w, y - w, ztop), (t + w, y + w, ztop), (t - w, y + w, ztop), (t, y, ztop - L_)]
                f += [(n, n + 1, n + 2, n + 3), (n, n + 4, n + 1), (n + 1, n + 4, n + 2), (n + 2, n + 4, n + 3), (n + 3, n + 4, n)]
            t += ir.uniform(.12, .3)
        put(poly('GasIcicles', v, f, ICE), root)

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

    # ================================================================ the house (main building)
    W2, DD, FL = 4.2, 7.0, .22                         # half width, depth, the shop floor's top
    Z1, Z2 = 3.5, 6.4                                  # top of the ground floor, the eave
    RD = 5.2                                           # the shop's depth behind the glass (walk-in; the storeroom behind it is solid)
    # the ground floor's back part and the whole upper floor are solid; the shop is a room behind the storefront
    B('GasCore', (2 * W2 - .02, DD - RD, Z1 + .3), (0, RD + (DD - RD) / 2, (Z1 - .3) / 2), CLAP)
    B('GasCoreUp', (2 * W2 - .02, DD - .02, Z2 - Z1 + .3), (0, DD / 2, (Z1 + Z2 + .1) / 2), CLAP)   # to 6.5: under the roof's underside at the walls
    for sx in (-1, 1):   # the shop's side walls (outside: clapboard; their ends are the corner piers)
        B('GasShopSide', (.25, RD, Z1 + .3), (sx * (W2 - .125), RD / 2, (Z1 - .3) / 2), CLAP)
    # foundation band round the sides and back
    for sx in (-1, 1): B('GasFound', (.06, DD, .5), (sx * (W2 + .02), DD / 2, -.1), FOUND)
    B('GasFound', (2 * W2 + .1, .06, .5), (0, DD + .02, -.1), FOUND)
    # lap siding: front upper floor, both sides, the back
    LP = Mesher()
    WUP = [(-2.95, 4.25, 5.75), (2.95, 4.25, 5.75)]    # upstairs front windows: x, sill, head (width 1.0)
    BRD = (-2.15, 2.15, 4.15, 5.85)                    # the painted board between them
    lap(LP, -W2, W2, -.02, Z1 + .05, Z2, holes=[(x_ - .58, x_ + .58, z0 - .1, z1 + .1) for x_, z0, z1 in WUP] + [BRD])
    SIDEW = {1: [(4.2, 1.0, 2.4), (3.5, 4.25, 5.75)], -1: [(3.5, 5.25, 6.0)]}   # side windows: y, sill, head (width 1.0)
    for sx in (-1, 1):
        z0_ = -.15 if sx > 0 else 5.0   # the east wall shows above the bay's parapet
        lap(LP, 0, DD, sx * (W2 + .02), z0_, Z2, holes=[(y_ - .58, y_ + .58, a - .1, b + .1) for y_, a, b in SIDEW[sx]], axis='y')
    BACKW = [(-1.6, 1.0, 2.3), (-2.0, 4.25, 5.6), (2.0, 4.25, 5.6)]
    lap(LP, -W2, W2, DD + .02, -.15, Z2, holes=[(x_ - .55, x_ + .55, a - .1, b + .1) for x_, a, b in BACKW] + [(1.9, 3.1, -.2, 2.45)])
    LP.out('GasLap', CLAPE, root)
    # corner boards and the frieze under the eave
    T_ = Mesher()
    for sx in (-1, 1):
        for yy in (-.01, DD + .01): T_.box((sx * (W2 + .01), yy, (Z2 - .3) / 2), (.18, .18, Z2 + .3))   # (the front two are the storefront's piers)
    T_.box((0, -.04, Z2 - .1), (2 * W2 + .2, .08, .2)); T_.box((0, DD + .04, Z2 - .1), (2 * W2 + .2, .08, .2))
    for sx in (-1, 1): T_.box((sx * (W2 + .04), DD / 2, Z2 - .1), (.08, DD + .2, .2))
    T_.box((0, -.05, Z1 + .02), (2 * W2 + .2, .1, .1))  # the belt between the floors (the porch roof meets it)
    T_.out('GasCornerTrim', TRIM, root)

    def window(name, axis, c, wall, out, z0, z1, w=1.0, lit=True, curtains=True):
        """A double-hung window in a wall: glass (lit), sash bars, casing, a sill, curtains inside (axis 'x': the wall
        faces along y at `wall`, out the side it faces)."""
        def bx(nm, a, o_, z, sa, so, sz, m):
            B(nm, (sa, so, sz) if axis == 'x' else (so, sa, sz), (a, wall + out * o_, z) if axis == 'x' else (wall + out * o_, a, z), m)
        h = z1 - z0; zc = (z0 + z1) / 2
        bx(name + 'Glass', c, .01, zc, w, .03, h, WLIT_ if lit else DIAL)
        M = Mesher()
        def mb(a, o_, z, sa, so, sz):
            M.box((a, wall + out * o_, z) if axis == 'x' else (wall + out * o_, a, z), (sa, so, sz) if axis == 'x' else (so, sa, sz))
        for zz in (z0, z1): mb(c, .05, zz, w + .2, .08, .1)
        for aa in (c - w / 2, c + w / 2): mb(aa, .05, zc, .1, .08, h + .1)
        mb(c, .045, z0 + h * .52, w, .06, .06)                         # the meeting rail
        mb(c, .04, zc, .04, .05, h)                                    # a muntin
        mb(c, .1, z0 - .07, w + .34, .2, .06)                          # the sill
        mb(c, .07, z1 + .1, w + .34, .12, .08)                         # the head's drip cap
        M.out(name + 'Trim', TRIM, root)
        if curtains:
            for sg in (-1, 1):
                bx(name + 'Curtain', c + sg * (w / 2 - .14), .025, zc + .05, .22, .02, h - .14, CURT)
    for i, (x_, z0, z1) in enumerate(WUP): window('GasWinUp%d' % i, 'x', x_, -.0, -1, z0, z1)
    for sx in (-1, 1):
        for k, (y_, z0, z1) in enumerate(SIDEW[sx]): window('GasWinSide%d' % k, 'y', y_, sx * W2, sx, z0, z1, curtains=z0 > 3)
    for k, (x_, z0, z1) in enumerate(BACKW): window('GasWinBack%d' % k, 'x', x_, DD, 1, z0, z1, w=.9)
    # the back door and its stoop
    B('GasBackDoor', (.9, .06, 2.15), (2.5, DD + .02, FL + 1.07), mat('GasDoorGreen', 0x34503D, .7))
    B('GasBackDoorTrim', (1.12, .08, .1), (2.5, DD + .05, FL + 2.2), TRIM)
    for sx in (-1, 1): B('GasBackDoorTrim', (.1, .08, 2.25), (2.5 + sx * .51, DD + .05, FL + 1.1), TRIM)
    B('GasBackStoop', (1.4, .9, .26), (2.5, DD + .45, .0), CONC)
    S('GasBackStoopSnow', [{'co': (2.5 + a, DD + .62, .14), 'r': .14, 'size': (2.0, 1.4, .45)} for a in (-.45, .5)])
    for k in range(2):   # two bins by the back door
        C('GasBin', .24, .24, .72, (3.55 - k * .55, DD + .4, .36), mat('BinGreen', 0x2E4A3E, .6), verts=14)
        C('GasBinLid', .26, .26, .05, (3.55 - k * .55, DD + .4, .745), mat('BinGreen', 0x2E4A3E, .6), verts=14)
        S('GasBinSnow', [{'co': (3.55 - k * .55, DD + .4, .8), 'r': .16, 'size': (1.4, 1.4, .4)}])

    # ---- the storefront (Esso kiosk): kickplates, big panes, a glazed door, a red sign band
    SF = Mesher(); KX = .62                            # the door's jambs at +-KX
    for sx in (-1, 1):
        a, b = sorted((sx * KX, sx * (W2 - .2)))
        B('GasKick', (b - a, .12, .58), ((a + b) / 2, .02, FL + .29), RED)
        SF.box(((a + b) / 2, -.05, FL + .6), (b - a, .1, .06))        # the kickplate's cap rail
        SF.box(((a + b) / 2, -.05, 2.74), (b - a, .1, .08))           # the head rail
        SF.box((sx * 2.3, -.04, (FL + .6 + 2.74) / 2), (.08, .08, 2.14 - FL))   # the middle mullion
        B('GasPane', (b - a, .02, 2.1), ((a + b) / 2, .06, 1.75), GLASS)
    for sx in (-1, 1): SF.box((sx * KX, -.04, (FL + 2.78) / 2), (.1, .1, 2.78 - FL))   # door jambs
    SF.box((0, -.04, 2.4), (2 * KX, .1, .08))                         # the door's head (transom bar)
    B('GasTransom', (2 * KX - .1, .02, .3), (0, .06, 2.58), GLASS)
    SF.out('GasStorefront', TRIM, root)
    # the door: a glazed aluminium-and-wood leaf, push bar, kick plate, an OPEN card and a wreath
    DW_ = 2 * KX - .1
    door_ = empty('ShopDoor', (-DW_ / 2, .03, 0), root)   # the hinge on the door's east jamb: gas_station.gd swings it like shop.gd
    D_ = Mesher()
    for (cx_, cz_, sx_, sz_) in ((-DW_ / 2 + .05, 1.29, .1, 2.14), (DW_ / 2 - .05, 1.29, .1, 2.14), (0, FL + .1, DW_, .2), (0, 2.31, DW_, .1), (0, .72, DW_, .08)):
        D_.box((cx_, .03, cz_), (sx_, .06, sz_))
    D_.out('GasDoorFrame', RED, door_)
    def DB_(name, size, at, m): return put(box(name, size, at, m), door_)
    DB_('GasDoorGlass', (DW_ - .2, .02, 1.5), (0, .05, 1.52), GLASS)
    DB_('GasDoorKick', (DW_ - .2, .02, .32), (0, .0, .47), CHROME)
    DB_('GasPushBar', (DW_ - .3, .05, .05), (0, -.04, 1.12), CHROME)
    DB_('GasPushBarIn', (DW_ - .3, .05, .05), (0, .1, 1.12), CHROME)
    for sx in (-1, 1): DB_('GasPushBarFoot', (.04, .2, .04), (sx * (DW_ / 2 - .2), .03, 1.12), CHROME)
    DB_('GasOpenCard', (.34, .012, .16), (0, .03, 1.62), POSTER)
    put(letters('GasTxtOpenText', 'OPEN', 'Bungee-Regular.ttf', 1.0, .012, (0, .023, 1.62), RED, root, width=.26, height=.09), door_)
    n0_ = set(root.children)
    wreath(root, 0, -.06, 2.07, r=.17)
    for o_ in set(root.children) - n0_: parent_keep(o_, door_)
    # the sign band over the storefront
    B('GasBand', (2 * W2 - .2, .12, .6), (0, -.03, 3.12), RED)
    BT = Mesher()
    for zz in (2.86, 3.38): BT.box((0, -.1, zz), (2 * W2 - .25, .03, .025))
    BT.out('GasBandStripe', CREAMP, root)
    say('GasBandText', 'GROCERIES  ·  ICE  ·  MAPS', (0, -.095, 3.12), CREAMP, w=5.6, h=.26)
    # posters in the windows (paper on the inside of the glass)
    for (px_, txt, col, w_, h_) in ((3.05, 'COLD POP', RED, .9, .5), (-2.05, 'BAIT & TACKLE', BLUE, 1.0, .42)):
        B('GasPosterPaper', (w_, .01, h_), (px_, .075, 2.0), POSTER)
        say('GasPosterText', txt, (px_, .068, 2.0), col, w=w_ - .14, h=h_ * .42)
    # the enamel thermometer on the west wall by the corner
    B('GasThermo', (.03, .16, .72), (W2 + .05, .55, 1.55), mat('GasEnamelBlue', 0x2D5A8E, .3), bevel=.01)
    B('GasThermoTube', (.015, .025, .5), (W2 + .07, .55, 1.55), CREAMP)
    B('GasThermoBulb', (.02, .05, .05), (W2 + .075, .55, 1.27), RED)
    B('GasThermoMercury', (.016, .012, .16), (W2 + .08, .55, 1.38), RED)

    gas_shop(root, B, C, say, r_, W2, RD, FL, TILEA, TILEB, IWALL, RED, CREAMP, CHROME, DARK, GLASS)

    # ---- the painted board upstairs (the fourth picture's sign)
    bx0, bx1, bz0, bz1 = BRD
    B('GasBoard', (bx1 - bx0, .06, bz1 - bz0), ((bx0 + bx1) / 2, -.06, (bz0 + bz1) / 2), BOARD)
    BF = Mesher()
    for zz in (bz0, bz1): BF.box((0, -.1, zz), (bx1 - bx0 + .12, .06, .08))
    for xx in (bx0, bx1): BF.box((xx, -.1, (bz0 + bz1) / 2), (.08, .06, bz1 - bz0 + .12))
    BF.out('GasBoardFrame', RED, root)
    BL_ = Mesher(); BL_.box((0, -.095, bz0 + .5), (bx1 - bx0 - .5, .02, .025)); BL_.out('GasBoardRule', NAVY, root)
    say('GasBoardName', 'HOLLIS', (0, -.098, 5.32), RED, w=3.0, h=.62, fnt='Ultra-Regular.ttf')
    say('GasBoardOil', 'OIL and GAS', (0, -.098, 4.84), NAVY, w=2.6, h=.26, fnt='Ultra-Regular.ttf')
    say('GasBoardHome', 'HOME OWNED - OPERATED', (0, -.098, 4.43), RED, w=3.1, h=.15)
    for sx in (-1, 1): leaf_at('GasBoardLeaf', sx * 1.75, -.1, 5.32, .2, LEAFM, spin=-sx * 15, axis='y', parent=root)
    # gooseneck lamps over the board
    for sx in (-1, 1):
        lx = sx * 1.15; M = Mesher()
        M.box((lx, -.06, 6.12), (.1, .04, .12))                       # wall plate
        for k in range(8):                                             # the arm: out and down in an arc
            a0 = k / 8 * math.pi / 2; a1 = (k + 1) / 8 * math.pi / 2
            p0 = (-.06 - .5 * math.sin(a0), 6.12 + .2 * math.cos(a0)); p1 = (-.06 - .5 * math.sin(a1), 6.12 + .2 * math.cos(a1))
            M.box((lx, (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2 - .2), (.025, abs(p1[0] - p0[0]) + .03, abs(p1[1] - p0[1]) + .03))
        M.out('GasGooseneck', IRON, root)
        C('GasGooseShade', .14, .04, .12, (lx, -.6, 5.92), RED, verts=14, rot=(-.5, 0, 0))
        C('GasGooseBulb', .06, .06, .02, (lx, -.63, 5.86), LAMPLIT, verts=10, rot=(-.5, 0, 0))

    # ---- the hip roof: shingles, fascia, snow, a brick chimney
    OVH, PITCH = .45, math.radians(26)
    ex0, ex1, ey0, ey1 = -W2 - OVH, W2 + OVH, -OVH, DD + OVH
    hh = (ey1 - ey0) / 2 * math.tan(PITCH); ym = (ey0 + ey1) / 2; rx = (ex1 - ex0) / 2 - (ey1 - ey0) / 2
    RZ = Z2 + .05
    def hip(name, inset, lift, thick, m):
        e0, e1, f0, f1 = ex0 + inset, ex1 - inset, ey0 + inset, ey1 - inset
        k = (f1 - f0) / 2; z0 = RZ + lift; zt = z0 + k * math.tan(PITCH)
        top = [(e0, f0, z0), (e1, f0, z0), (e1, f1, z0), (e0, f1, z0), (-rx, ym, zt), (rx, ym, zt)]
        bot = [(x_, y_, z_ - thick) for (x_, y_, z_) in top]
        vv = top + bot
        ff = [(0, 1, 5, 4), (1, 2, 5), (2, 3, 4, 5), (3, 0, 4), (6, 10, 11, 7), (7, 11, 8), (8, 11, 10, 9), (9, 10, 6),
              (0, 6, 7, 1), (1, 7, 8, 2), (2, 8, 9, 3), (3, 9, 6, 0)]
        return shell(name, vv, ff, m)
    hip('GasRoof', 0, .0, .14, SHING)
    hip('GasRoofSnow', .22, .21, .14, SNOW)   # 10 cm over the shingles (the inset climbs .107)
    FS = Mesher()
    FS.box((0, ey0 - .02, RZ - .14), (ex1 - ex0 + .06, .05, .2)); FS.box((0, ey1 + .02, RZ - .14), (ex1 - ex0 + .06, .05, .2))
    FS.box((ex0 - .02, ym, RZ - .14), (.05, ey1 - ey0 + .06, .2)); FS.box((ex1 + .02, ym, RZ - .14), (.05, ey1 - ey0 + .06, .2))
    FS.box((0, ym, RZ - .25), (ex1 - ex0, ey1 - ey0, .03))           # the soffit
    FS.out('GasFascia', TRIM, root)
    S('GasRoofSnowEdge', [{'co': (ex0 + .4 + k * .42, ey0 + .3, RZ + .13 + .015 * math.sin(k * 1.7)), 'r': .09 + .015 * (k % 3), 'size': (2.2, 1.5, .75)}
                          for k in range(int((ex1 - ex0 - .6) / .42))])
    S('GasRoofSnowRidge', [{'co': (-rx + k * (2 * rx) / 5, ym, RZ + hh + .1), 'r': .11, 'size': (2.2, 1.6, .6)} for k in range(6)])
    icicles_x(ex0 + .2, ex1 - .2, ey0 - .02, RZ - .24, 7)
    icicles_x(ex0 + .2, ex1 - .2, ey1 + .02, RZ - .24, 8)
    # brick chimney through the back slope
    chx, chy = -2.3, 5.1; ztop = RZ + hh + .7
    B('GasChimney', (.62, .62, ztop - 5.0), (chx, chy, (ztop + 5.0) / 2), mat('Brick', 0x8A3E2E, .9))
    BKC = Mesher()
    for zz in np.arange(5.9, ztop - .05, .2):                          # mortar courses, set in
        for sx in (-1, 1): BKC.box((chx + sx * .312, chy, zz), (.01, .6, .02)); BKC.box((chx, chy + sx * .312, zz), (.6, .01, .02))
    BKC.out('GasChimneyMortar', mat('Mortar', 0x6A625A, .9), root)
    B('GasChimneyCap', (.76, .76, .1), (chx, chy, ztop + .05), CONC, bevel=.02)
    C('GasChimneyPot', .11, .1, .22, (chx, chy, ztop + .2), mat('Terracotta', 0x9A5A3A, .9), verts=10)
    S('GasChimneySnow', [{'co': (chx + .15, chy - .1, ztop + .14), 'r': .14, 'size': (1.6, 1.6, .45)}])

    # ================================================================ the porch roof over the pumps (the fourth picture)
    IY, IZ = -3.2, slab_h(0, -3.2) + .18               # the island's middle line and top
    CX, CY = 3.95, -4.75                               # the porch roof's half width (over the island, clear of the bay's sign) and its front edge
    ZW, ZF = Z1 + .28, Z1 + .02                        # its top at the wall and at the front edge
    def czt(y): return ZW + (ZF - ZW) * (y / CY)        # the roof's top at y
    RT = .26                                           # rafters, deck and shingles
    BMZ = czt(IY) - RT                                  # the beam's top
    for sx in (-1, 1):   # posts on the island, with a plinth, a capital, knee braces
        px = sx * 2.85
        B('GasPost', (.2, .2, BMZ - .3 - IZ), (px, IY, (BMZ - .3 + IZ) / 2), TRIM)
        B('GasPostPlinth', (.28, .28, .32), (px, IY, IZ + .16), TRIM, bevel=.02)
        B('GasPostCap', (.28, .28, .08), (px, IY, BMZ - .34), TRIM, bevel=.015)
        for d in (-1, 1):
            B('GasBrace', (.09, .09, .7), (px + d * .26, IY, BMZ - .55), TRIM, rot=(0, d * math.pi / 4, 0))
    B('GasBeam', (2 * CX, .2, .3), (0, IY, BMZ - .15), TRIM)
    # the roof itself: rafters under a deck, shingles, snow; a red fascia with the slogan; beadboard soffit
    ang = math.atan2(ZW - ZF, -CY)                     # the slope, falling toward -Y
    def slope_box(name, sx_, y0, y1, zoff, th, m):
        L_ = (y1 - y0) / math.cos(ang); yc = (y0 + y1) / 2
        return B(name, (sx_, L_, th), (0, yc, czt(yc) + zoff), m, rot=(ang, 0, 0))
    slope_box('GasPorchShingle', 2 * CX + .1, CY - .05, 0, -.03, .06, SHING)
    slope_box('GasPorchDeck', 2 * CX, CY, 0, -.09, .05, BROWN)
    slope_box('GasPorchSnow', 2 * CX - .4, CY + .25, -.15, .045, .1, SNOW)
    S('GasPorchSnowEdge', [{'co': (-CX + .3 + k * .45, CY + .32, czt(CY + .32) + .09 + .01 * (k % 3)), 'r': .09, 'size': (2.2, 1.5, .7)} for k in range(int((2 * CX - .4) / .45))])
    RF_ = Mesher()
    for xx in np.arange(-CX + .1, CX, .6):
        L_ = -CY / math.cos(ang); yc = CY / 2
        RF_.box((xx, yc, czt(yc) - .2), (.07, L_, .16), rot=(ang, 0, 0))
    RF_.out('GasRafters', TRIM, root)
    BB = Mesher()   # beadboard soffit under the rafters
    for xx in np.arange(-CX + .05, CX, .1):
        L_ = -CY / math.cos(ang); yc = CY / 2
        BB.box((xx, yc, czt(yc) - .285), (.095, L_, .012), rot=(ang, 0, 0))
    BB.out('GasSoffit', TRIM, root)
    B('GasLedger', (2 * CX, .1, .34), (0, -.08, ZW - .17), TRIM)
    FZ0, FZ1 = czt(CY) - .36, czt(CY) + .06            # the fascia's bottom and top
    B('GasPorchFascia', (2 * CX + .1, .07, FZ1 - FZ0), (0, CY - .03, (FZ0 + FZ1) / 2), RED)
    for sx in (-1, 1):
        L_ = -CY; zc_ = (czt(CY / 2) + .06 + czt(CY / 2) - .36) / 2
        B('GasPorchFasciaSide', (.07, L_ / math.cos(ang), FZ1 - FZ0), (sx * (CX + .02), CY / 2, zc_), RED, rot=(ang, 0, 0))
    PS = Mesher()
    for zz in (FZ0 + .05, FZ1 - .05): PS.box((0, CY - .075, zz), (2 * CX, .02, .022))
    PS.out('GasFasciaStripe', CREAMP, root)
    say('GasFasciaText', 'SERVICE IS OUR BUSINESS', (0, CY - .08, (FZ0 + FZ1) / 2), CREAMP, w=5.2, h=.2)
    icicles_x(-CX + .1, CX - .1, CY - .05, FZ0 + .02, 9)
    # fluorescent fixtures under the porch roof, over the island and the lane
    for k, (fx, fy) in enumerate(((-1.6, -3.95), (1.6, -3.95), (0, -1.6))):
        zz = czt(fy) - RT - .06
        B('GasFixture', (1.3, .26, .07), (fx, fy, zz), TRIM)
        B('GasFixtureTube', (1.2, .2, .02), (fx, fy, zz - .045), TUBE)
        empty('GasLight_Canopy%d' % k, (fx, fy, zz - .2), root)
    # the porch walk in front of the shop: a raised concrete step with a painted nosing
    B('GasWalk', (2 * W2, 1.1, FL + .3), (0, -.55, (FL - .3) / 2), CONC)
    B('GasWalkNose', (2 * W2, .08, .03), (0, -1.08, FL + .005), YELLOW)

    # ================================================================ the pump island and the pumps
    IL, IW = 3.3, .6                                   # half length (to the round ends' tips), half width
    def stadium(x0_, x1_, cy, r, n=10):                # an outline from x0 to x1, rounded ends of radius r
        pts = []
        for k in range(n + 1):
            a = -math.pi / 2 + math.pi * k / n; pts.append((x1_ - r + r * math.cos(a), cy + r * math.sin(a)))
        for k in range(n + 1):
            a = math.pi / 2 + math.pi * k / n; pts.append((x0_ + r + r * math.cos(a), cy + r * math.sin(a)))
        return pts
    def prism(name, pts, z0, z1, m):
        n = len(pts); vv = [(x_, y_, z0) for x_, y_ in pts] + [(x_, y_, z1) for x_, y_ in pts]
        ff = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
        return shell(name, vv, ff, m)
    prism('GasIsland', stadium(-IL, IL, IY, IW), IZ - .4, IZ, CONC)
    for sx in (-1, 1):   # the round ends painted yellow, a steel angle round the top edge
        rn = IW + .006; cxn = sx * (IL - IW)
        pts = [(cxn + sx * rn * math.cos(a), IY + rn * math.sin(a)) for a in np.linspace(-math.pi / 2, math.pi / 2, 11)]
        pts = pts + [(sx * (IL - IW - .25), IY + rn), (sx * (IL - IW - .25), IY - rn)]
        prism('GasIslandNose', pts, IZ - .38, IZ + .005, YELLOW)
    RIM = Mesher(); outl = stadium(-IL, IL, IY, IW + .012)
    for k in range(len(outl)):
        a, b = outl[k], outl[(k + 1) % len(outl)]; mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2; L_ = math.hypot(b[0] - a[0], b[1] - a[1])
        RIM.box((mx, my, IZ - .01), (L_ + .01, .03, .03), rot=(0, 0, math.atan2(b[1] - a[1], b[0] - a[0])))
    RIM.out('GasIslandRim', IRON, root)

    PUMPS = (('A', 1.1, 1, RED2, 'REGULAR', RED), ('B', -1.1, -1, CREAM, 'EXTRA', BLUE))
    for (key, px, side, BODY, grade, PLATE) in PUMPS:
        z0 = IZ
        B('GasPumpPlinth', (.7, .5, .1), (px, IY, z0 + .05), DARK, bevel=.015)
        B('GasPumpBody', (.6, .4, 1.42), (px, IY, z0 + .1 + .71), BODY, bevel=.03)
        C('GasPumpCap', .3, .3, .4, (px, IY, z0 + 1.52), BODY, verts=18, rot=(math.pi / 2, 0, 0))
        if key == 'B':
            B('GasPumpBand', (.61, .41, .1), (px, IY, z0 + .62), BLUE)
            for zz in (.55, .69): B('GasPumpBandLine', (.612, .412, .015), (px, IY, z0 + zz), CREAMP)
        for fy in (-1, 1):   # both faces: cream panel, dial window in a chrome bezel, the grade plate, a vent grille
            yf = IY + fy * .2
            B('GasPumpFace', (.48, .02, .62), (px, yf + fy * .01, z0 + 1.16), CREAM if key == 'A' else mat('GasPumpPanel', 0xDCD6C4, .5))
            B('GasPumpDial', (.36, .01, .26), (px, yf + fy * .022, z0 + 1.26), DIAL)
            BZ_ = Mesher()
            for zz in (z0 + 1.12, z0 + 1.4): BZ_.box((px, yf + fy * .026, zz), (.4, .015, .025))
            for xx in (px - .19, px + .19): BZ_.box((xx, yf + fy * .026, z0 + 1.26), (.025, .015, .3))
            BZ_.out('GasPumpBezel', CHROME, root)
            empty('GasDial%s_%s' % (key, 'F' if fy < 0 else 'B'), (px, yf + fy * .03, z0 + 1.26), root)
            B('GasPumpGradeLabel', (.42, .015, .1), (px, yf + fy * .022, z0 + .97), PLATE)
            say('GasPumpGrade', grade, (px, yf + fy * .031, z0 + .97), CREAMP, w=.32, h=.06, turn=0 if fy < 0 else math.pi, depth=.004)
            G_ = Mesher()
            for k in range(6): G_.box((px, yf + fy * .012, z0 + .22 + k * .06), (.42, .012, .025))
            G_.out('GasPumpGrille', CHROME if key == 'A' else DARK, root)
        # the lit glass globe on top: a flattened milk-glass ball in a red ring, GAS on both faces
        C('GasGlobeNeck', .06, .07, .1, (px, IY, z0 + 1.87), CHROME, verts=12)
        gl = put(ico('GasGlobe', .2, (px, IY, z0 + 2.13), GLOBE, sub=3), root); gl.scale = (1, .55, 1)
        put(torus('GasGlobeRing', .2, .03, (px, IY, z0 + 2.13), RED if key == 'A' else BLUE, rot=(math.pi / 2, 0, 0), seg=24, ring=6), root)
        for fy in (-1, 1):
            say('GasGlobeText', 'GAS', (px, IY + fy * .116, z0 + 2.13), RED if key == 'A' else BLUE, w=.24, h=.1, turn=0 if fy < 0 else math.pi, depth=.006)
        # the reset lever on the inner side, the holster on the outer side
        B('GasPumpLever', (.03, .05, .22), (px - side * .32, IY, z0 + 1.05), CHROME, rot=(0, side * .4, 0))
        hx = px + side * .3
        B('GasHolster', (.06, .14, .16), (hx + side * .03, IY - .05, z0 + 1.0), DARK, bevel=.01)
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

    # the service post between the pumps: SELF SERVE ISLAND sign (the second picture), the windshield bucket and towels
    B('GasServicePost', (.07, .07, 2.05), (0, IY, IZ + 1.02), mat('Galvanised', 0xA8AEB2, .4))
    B('GasIslandSign', (.66, .05, .56), (0, IY, IZ + 2.08), GREEN, bevel=.01)
    B('GasIslandSignRim', (.7, .04, .6), (0, IY, IZ + 2.08), CREAMP)
    for fy, turn in ((-1, 0.0), (1, math.pi)):
        yy = IY + fy * .031
        say('GasIslandSelf', 'SELF SERVE', (0, yy, IZ + 2.25), CREAMP, w=.54, h=.1, turn=turn, depth=.004)
        say('GasIslandIsland', 'ISLAND', (0, yy, IZ + 2.1), CREAMP, w=.42, h=.09, turn=turn, depth=.004)
        B('GasIslandSignStrip', (.62, .01, .12), (0, yy - fy * .004, IZ + 1.92), RED)
        say('GasIslandWarn', 'NO SMOKING  STOP YOUR MOTOR', (0, yy + fy * .003, IZ + 1.92), CREAMP, w=.56, h=.035, turn=turn, depth=.003)
    C('GasBucket', .13, .11, .26, (0, IY - .12, IZ + .95), BLUE, verts=14)
    C('GasBucketWater', .115, .115, .01, (0, IY - .12, IZ + 1.06), mat('GasWater', 0x5E7A8A, .1), verts=14)
    B('GasSqueegee', (.03, .03, .5), (.05, IY - .14, IZ + 1.18), BROWN, rot=(.2, .3, 0))
    B('GasSqueegeeHead', (.22, .03, .05), (.12, IY - .2, IZ + 1.42), DARK, rot=(.2, .3, 0))
    B('GasTowels', (.28, .14, .3), (0, IY + .08, IZ + 1.35), BLUE, bevel=.01)
    B('GasTowelSlot', (.18, .01, .03), (0, IY + .155, IZ + 1.24), POSTER)
    C('GasTrash', .17, .16, .62, (.42, IY + .2, IZ + .31), mat('GasTrashGrey', 0x5A6066, .5), verts=14)
    C('GasTrashLid', .18, .14, .1, (.42, IY + .2, IZ + .66), mat('GasTrashGrey', 0x5A6066, .5), verts=14)
    # the fire extinguisher on the west post
    ex_ = 2.85
    C('GasExtinguisher', .075, .075, .42, (ex_, IY - .17, IZ + .78), RED, verts=12)
    C('GasExtTop', .04, .03, .06, (ex_, IY - .17, IZ + 1.02), DARK, verts=10)
    B('GasExtHandle', (.12, .03, .02), (ex_ + .03, IY - .17, IZ + 1.06), DARK)
    B('GasExtBracket', (.17, .08, .04), (ex_, IY - .12, IZ + .72), DARK)
    put(tube_along('GasExtHose', [(ex_ + .04, IY - .2, IZ + 1.0), (ex_ + .1, IY - .25, IZ + .9), (ex_ + .09, IY - .25, IZ + .7)], .01, DARK), root)

    # ================================================================ the service bay (the third picture)
    BX0, BX1, BZ = -9.8, -W2, 4.45                     # east wall, the house's wall, the roof (its band clears the porch roof)
    BC = (BX0 + BX1) / 2; BWd = BX1 - BX0
    GD0, GD1, GDZ = -9.35, -6.05, 3.15                 # the garage door's opening
    gb = slab_h((GD0 + GD1) / 2, -.1)
    # walls, a ceiling and a floor round a room the wagon drives into (garage.gd); the house closes the west side
    WT, BCZ = .2, 4.15; bh = BZ + .3; bz = (BZ - .3) / 2   # wall thickness, the ceiling
    B('GasBayWallE', (WT, DD, bh), (BX0 + WT / 2, DD / 2, bz), BLOCK)
    B('GasBayWallW', (.1, DD, bh), (BX1 - .05, DD / 2, bz), BLOCK)
    B('GasBayWallN', (BWd, WT, bh), (BC, DD - WT / 2, bz), BLOCK)
    B('GasBayPierE', (GD0 - BX0, WT, bh), ((BX0 + GD0) / 2, WT / 2, bz), BLOCK)
    B('GasBayPierW', (BX1 - GD1, WT, bh), ((BX1 + GD1) / 2, WT / 2, bz), BLOCK)
    B('GasBayLintel', (GD1 - GD0, WT, BZ - GDZ), ((GD0 + GD1) / 2, WT / 2, (BZ + GDZ) / 2), BLOCK)
    B('GasBayCeiling', (BWd, DD, BZ - BCZ), (BC, DD / 2, (BZ + BCZ) / 2), BLOCK)
    B('GasBayFloor', (BWd - .02, DD - .02, .3), (BC, DD / 2, gb + .01 - .15), CONC)
    _garage(B, C, say, dict(x0=BX0 + WT, x1=BX1 - .1, y0=WT, y1=DD - WT, z=gb + .01, top=BCZ, cx=(GD0 + GD1) / 2),
            dict(RED=RED, TRIM=TRIM, DARK=DARK, CHROME=CHROME, RUBBER=RUBBER, YELLOW=YELLOW, BLUE=BLUE, GREEN=GREEN, CREAMP=CREAMP, BOARD=BOARD, WOOD=WOODB, IRON=IRON, LIT=LAMPLIT, TUBE=TUBE), root)
    BB_ = Mesher()   # a red base band (the Shell station's), open at the door
    for (a_, b_) in ((BX0 - .02, GD0 - .14), (GD1 + .14, BX1)): BB_.box(((a_ + b_) / 2, -.02, .12), (b_ - a_, .04, .62))
    BB_.box((BX0 - .02, DD / 2, .12), (.04, DD + .04, .62)); BB_.box((BC, DD + .02, .12), (BWd + .04, .04, .62))
    BB_.out('GasBayBase', RED, root)
    PP = Mesher(); PC = Mesher()   # the parapet: a rim round the flat roof (the house closes its west side)
    for (cx_, cy_, sx_, sy_) in ((BC, .1, BWd, .2), (BC, DD - .1, BWd, .2), (BX0 + .1, DD / 2, .2, DD)):
        PP.box((cx_, cy_, BZ + .21), (sx_ + .02, sy_ + .02, .5)); PC.box((cx_, cy_, BZ + .5), (sx_ + .1, sy_ + .1, .08))
    PP.out('GasBayParapet', BLOCK, root); PC.out('GasBayParapetCap', TRIM, root)
    # the red band round the front and the east side, SERVICE on it
    BZB = 4.22                                         # the band's middle
    B('GasBayBand', (BWd + .06, .1, 1.05), (BC, -.04, BZB), RED)
    B('GasBayBandSide', (.1, DD + .06, 1.05), (BX0 - .04, DD / 2, BZB), RED)
    BS = Mesher()
    for zz in (BZB - .47, BZB + .47): BS.box((BC, -.095, zz), (BWd, .02, .025)); BS.box((BX0 - .095, DD / 2, zz), (.02, DD, .025))
    BS.out('GasBayStripe', CREAMP, root)
    GDC = (-9.35 - 6.05) / 2                           # over the garage door
    say('GasBayText', 'SERVICE', (GDC, -.1, BZB + .1), CREAMP, w=3.0, h=.46, fnt='Ultra-Regular.ttf')
    say('GasBaySub', 'TIRES  ·  BATTERIES  ·  LUBE', (GDC, -.1, BZB - .3), CREAMP, w=3.0, h=.12)
    say('GasBaySideText', 'SERVICE', (BX0 - .1, DD / 2, BZB + .05), CREAMP, w=3.6, h=.5, fnt='Ultra-Regular.ttf', turn=-math.pi / 2)
    B('GasBayRoofSnow', (BWd - .1, DD - .1, .12), (BC, DD / 2, BZ + .1), SNOW)
    S('GasBayRoofSnowEdge', [{'co': (BX0 + .3 + k * .45, .18, BZ + .58), 'r': .08, 'size': (2.2, 1.4, .6)} for k in range(int((BWd - .5) / .45))])
    icicles_x(BX0 + .1, BX1 - .1, -.1, BZB - .54, 10)
    # the garage door: sectional, white, a row of lit windows; jambs and a head. Each panel is its own node, origin at its
    # middle: garage.gd runs them up the tracks and back under the ceiling
    ph = (GDZ - gb) / 5; gx = (GD0 + GD1) / 2; gw = GD1 - GD0 + .03; gy = WT + .05   # behind the lintel, so it clears it going up
    for k in range(5):
        zc = gb + (k + .5) * ph
        ps = [B('GarPan', (gw, .05, ph - .012), (gx, gy, zc), TRIM)]
        for sd in (-1, 1): ps.append(B('GarRib', (gw - .04, .07, .03), (gx, gy, zc + sd * (ph / 2 - .05)), mat('GasGroove', 0xB8B2A4, .8)))   # pressed ribs, both faces
        if k == 3:
            for w in range(4): ps.append(B('GarWin', (.6, .064, ph * .5), (GD0 + .45 + w * (gw - .9) / 3.0, gy, zc), BAYLIT))
        if k == 0: ps.append(B('GarGrip', (.24, .12, .03), (gx, gy, zc + .02), CHROME))
        bpy.ops.object.select_all(action='DESELECT')
        for o in ps: o.select_set(True)
        bpy.context.view_layer.objects.active = ps[0]; bpy.ops.object.join(); ps[0].name = 'NoColGarPanel%d' % k
    JM = Mesher()
    for xx in (GD0 - .07, GD1 + .07): JM.box((xx, -.04, (gb + GDZ) / 2), (.14, .12, GDZ - gb + .1))
    JM.box(((GD0 + GD1) / 2, -.04, GDZ + .07), (GD1 - GD0 + .28, .12, .14))
    JM.out('GasGarageJamb', TRIM, root)
    # the office window, TIRES stacked under it, the air post by the door
    window('GasWinOffice', 'x', -5.15, .0, -1, 1.05, 2.45, w=1.1, curtains=False)
    for (tx, n_) in ((-5.5, 3), (-4.64, 2)):   # two stacks of snow tyres under the office window
        for k in range(n_):
            put(torus('GasTire', .3, .11, (tx, -.55, .11 + k * .21 + slab_h(tx, -.55)), DARK, seg=20, ring=8), root)
            put(torus('GasTireTread', .405, .012, (tx, -.55, .11 + k * .21 + slab_h(tx, -.55)), mat('GasTread', 0x3A3A3C, .8), seg=24, ring=4), root)
        S('GasTireSnow', [{'co': (tx, -.55, .11 + n_ * .21 + .02 + slab_h(tx, -.55)), 'r': .12, 'size': (1.6, 1.6, .35)}], res=.02)
    ax_, ay_ = -9.62, -.45; az_ = slab_h(ax_, ay_)
    B('GasAirPost', (.16, .16, 1.0), (ax_, ay_, az_ + .5), RED, bevel=.015)
    B('GasAirHead', (.22, .2, .24), (ax_, ay_, az_ + 1.1), RED, bevel=.02)
    B('GasAirPlate', (.16, .012, .08), (ax_, ay_ - .105, az_ + 1.12), CREAMP)
    say('GasAirText', 'AIR', (ax_, ay_ - .112, az_ + 1.12), RED, w=.12, h=.05, depth=.004)
    put(torus('GasAirHose', .14, .016, (ax_, ay_ - .12, az_ + .72), RUBBER, rot=(math.pi / 2, 0, 0), seg=16, ring=5), root)
    S('GasAirSnow', [{'co': (ax_, ay_, az_ + 1.24), 'r': .1, 'size': (1.5, 1.5, .4)}], res=.02)

    # ================================================================ along the west wall: the ice chest and firewood
    IXW = W2 + .02
    B('GasIceChest', (.72, 1.3, 1.11), (IXW + .36, 1.25, .555), mat('BinWhite', 0xEDE8DC, .55), bevel=.03)   # stands on the slab and the snow beyond it
    B('GasIceLid', (.78, 1.36, .07), (IXW + .37, 1.25, 1.16), mat('BinWhite', 0xEDE8DC, .55), bevel=.02)
    B('GasIceDoorLine', (.01, 1.1, .015), (IXW + .725, 1.25, .95), mat('GasGroove', 0xB8B2A4, .8))
    say('GasIceText', 'ICE', (IXW + .727, 1.25, .58), BLUE, w=.8, h=.36, turn=math.pi / 2, depth=.01)
    B('GasIceHandle', (.04, .3, .04), (IXW + .74, 1.25, .88), CHROME)
    S('GasIceSnow', [{'co': (IXW + .37, 1.25 + a, 1.24), 'r': .13, 'size': (1.6, 2.2, .35)} for a in (-.3, .3)], res=.02)
    # firewood bundles on a little rack, a FIREWOOD board over it
    FWR = Mesher()
    for yy in (2.3, 3.7):
        for xx in (IXW + .1, IXW + .6): FWR.box((xx, yy, .5), (.06, .06, 1.0))
    for zz in (.15, .62): FWR.box((IXW + .35, 3.0, zz), (.62, 1.48, .04))
    FWR.out('GasWoodRack', BROWN, root)
    LW, LE, TW = Mesher(), Mesher(), Mesher()
    for (by, bz) in ((2.65, .17), (3.35, .17), (2.65, .64), (3.35, .64)):
        cz_ = bz + .2
        for (dy, dz) in ((-.1, -.07), (0, -.07), (.1, -.07), (-.05, .02), (.05, .02), (0, .1)):
            rr = .055 + .01 * r_.random(); n0 = len(LW.v)
            for xx in (IXW + .1, IXW + .6):
                LW.v += [(xx, by + dy + rr * math.cos(a), cz_ + dz + rr * math.sin(a)) for a in np.linspace(0, math.tau, 7)[:-1]]
            LW.f += [(n0 + i, n0 + (i + 1) % 6, n0 + 6 + (i + 1) % 6, n0 + 6 + i) for i in range(6)]
            LE.v += [(IXW + .605, by + dy + rr * .9 * math.cos(a), cz_ + dz + rr * .9 * math.sin(a)) for a in np.linspace(0, math.tau, 7)[:-1]]
            LE.f.append(tuple(range(len(LE.v) - 6, len(LE.v))))
        for xx in (IXW + .22, IXW + .48): TW.box((xx, by, cz_ + .01), (.025, .34, .34))
    LW.out('GasFirewood', mat('LogBark', 0x5A4030, .9), root); LE.out('GasFirewoodEnds', mat('LogEnd', 0xC9A06A, .8), root)
    TW.out('GasFirewoodTwine', mat('Rope', 0xC9B07A, .9), root)
    B('GasFirewoodBoard', (.04, 1.1, .3), (IXW + .03, 3.0, 1.55), BOARD)
    say('GasFirewoodText', 'FIREWOOD', (IXW + .055, 3.0, 1.55), BROWN, w=.95, h=.15, turn=math.pi / 2, depth=.004)
    S('GasFirewoodSnow', [{'co': (IXW + .36, 3.0 + a, 1.08), 'r': .12, 'size': (1.5, 2.0, .35)} for a in (-.4, .35)], res=.02)

    # ================================================================ on the porch walk: a bench and the oil can rack
    BN = Mesher(); bx_ = 2.25
    for k in range(3): BN.box((bx_, -.75 + k * .12, FL + .45), (1.3, .1, .04))
    for k in range(2): BN.box((bx_, -.5, FL + .62 + k * .16), (1.3, .03, .1), rot=(-.15, 0, 0))
    for sx in (-1, 1):
        BN.box((bx_ + sx * .55, -.72, FL + .22), (.06, .06, .45)); BN.box((bx_ + sx * .55, -.5, FL + .4), (.06, .06, .8))
    BN.out('GasBench', WOODB, root)
    RK = Mesher(); CANS = [Mesher() for _ in range(4)]; rkx = -2.6
    for t in range(3):   # three stepped shelves, the cans on them
        zt = FL + .25 + t * .3; yt = -.35 - t * .0 - (2 - t) * .14
        RK.box((rkx, yt, zt), (.95, .16, .025))
        for k in range(6): CANS[(k + t) % 4].cyl((rkx - .38 + k * .152, yt, zt + .085), .052, .15, 10)
    for sx in (-1, 1):
        RK.box((rkx + sx * .47, -.5, FL + .55), (.03, .03, 1.1)); RK.box((rkx + sx * .47, -.2, FL + .5), (.03, .03, 1.0))
        RK.box((rkx + sx * .47, -.38, FL + .05), (.03, .6, .03))
    RK.out('GasCanRack', GREEN, root)
    for k, Mx in enumerate(CANS): Mx.out('GasOilCan', mat('GasCan%d' % k, (0xC8442E, 0x2D5A8E, 0xE0B23A, 0x3E7A4A)[k], .35), root)
    B('GasRackSign', (.6, .02, .18), (rkx, -.2, FL + 1.06), BOARD)
    say('GasRackText', 'MOTOR OIL', (rkx, -.212, FL + 1.06), RED, w=.5, h=.1, depth=.004)

    # ================================================================ the pole sign by the road (the fourth picture's pole, a lit emblem)
    PX, PY = LX1 + .45, -7.0                         # on the lot's west edge, clear of a car cutting in
    pz = slab_h(PX, PY)
    C('GasPolePier', .3, .3, .55, (PX, PY, pz + .27), YELLOW, verts=16)
    C('GasPole', .08, .07, 6.6, (PX, PY, pz + 3.85), mat('Pole', 0xC9CDD2, .4), verts=12)
    S('GasPolePierSnow', [{'co': (PX, PY, pz + .58), 'r': .17, 'size': (1.5, 1.5, .35)}], res=.02)
    DZ = pz + 6.6
    disc = put(cone('GasSignDisc', .82, .82, .14, (PX, PY, DZ), RED, verts=36, rot=(0, math.pi / 2, 0)), root)
    for sx in (-1, 1):
        put(cone('GasSignFace', .7, .7, .02, (PX + sx * .07, PY, DZ), SIGNLIT, verts=36, rot=(0, math.pi / 2, 0)), root)
        leaf_at('GasSignLeaf', PX + sx * .085, PY, DZ + .14, .34, LEAFM, axis='x', side=sx, parent=root)
        say('GasSignName', 'HOLLIS', (PX + sx * .086, PY, DZ - .36), RED, w=.82, h=.2, fnt='Ultra-Regular.ttf', turn=sx * math.pi / 2, depth=.008)
    put(torus('GasSignRim', .82, .03, (PX, PY, DZ), CHROME, rot=(0, math.pi / 2, 0), seg=36, ring=5), root)
    S('GasSignSnow', [{'co': (PX, PY, DZ + .86), 'r': .09, 'size': (1.4, 2.4, .5)}], res=.02)
    # under it, a hanging GAS board on an arm with two chains
    AZ = pz + 5.25
    B('GasSignArm', (.06, 1.3, .06), (PX, PY + .55, AZ), mat('Pole', 0xC9CDD2, .4))
    B('GasSignArmBrace', (.04, .7, .04), (PX, PY + .3, AZ - .25), mat('Pole', 0xC9CDD2, .4), rot=(.62, 0, 0))
    for cy_ in (PY + .3, PY + 1.05): B('GasSignChain', (.015, .015, .2), (PX, cy_, AZ - .13), IRON)
    B('GasHangBoard', (.07, 1.0, .5), (PX, PY + .68, AZ - .48), BOARD, bevel=.01)
    for sx in (-1, 1):
        HB = Mesher()
        for zz in (AZ - .25, AZ - .71): HB.box((PX + sx * .04, PY + .68, zz), (.02, 1.0, .04))
        for yy in (PY + .18, PY + 1.18): HB.box((PX + sx * .04, yy, AZ - .48), (.02, .04, .5))
        HB.out('GasHangFrame', RED, root)
        say('GasHangText', 'GAS', (PX + sx * .042, PY + .68, AZ - .48), RED, w=.75, h=.3, fnt='Ultra-Regular.ttf', turn=sx * math.pi / 2, depth=.006)
    S('GasHangSnow', [{'co': (PX, PY + .68, AZ - .2), 'r': .07, 'size': (1.2, 5.0, .5)}], res=.02)

    # ================================================================ plowed snow at the lot's edges (not where the car goes)
    S('GasHeapWest', [{'co': (LX1 + .95 + .15 * math.sin(k), y_, .0), 'r': .45 + .12 * ((k * 3) % 4) / 3, 'size': (1.3, 1.6, .75)}
                      for k, y_ in enumerate(np.arange(-5.6, -.2, .85))], res=.05)
    S('GasHeapEast', [{'co': (LX0 - 1.5 - .15 * math.sin(k), y_, .0), 'r': .42 + .1 * ((k * 5) % 4) / 3, 'size': (1.3, 1.6, .7)}
                      for k, y_ in enumerate(np.arange(-6.0, -.3, .85))], res=.05)
    S('GasHeapCorner', [{'co': (LX1 - .15, -.4 + a, .05), 'r': .35, 'size': (1.4, 1.4, .7)} for a in (0, .6)], res=.04)

    # ================================================================ lights for gas_station.gd
    empty('GasLight_Shop', (0, 1.0, 2.6), root)
    empty('GasLight_Board', (0, -.9, 5.3), root)
    empty('GasLight_Sign', (PX + .9, PY, DZ), root)

    # ---- textures, then two meshes: what you walk and drive into (collided), and the fine dressing (no collider: letters,
    # icicles, trims, the shop behind the glass, the little things on the island). The nozzles and hoses stay apart:
    # gas_station.gd moves them.
    print('GAS_TEXTURED', weather(root, 0.0, 'Gas'), 'materials')
    DETAIL = ('GasTxt', 'GasIcicles', 'GasGoods', 'Register',   # the walk-in shop's floor, walls, counter, shelves and coolers stay solid
              'GasShopTile', 'GasShopTube', 'GasShopFixture', 'GasCeilingGrid', 'GasWainscotGroove', 'GasCoolerFrame', 'GasCoolerDrinks',
              'GasCoolerInside', 'GasCandyRack', 'GasClipStrip', 'GasCoffeePot', 'GasPotHandle', 'GasWarmer', 'GasCups', 'GasCreamer', 'GasGum',
              'GasSlushTap', 'GasSpinnerPole', 'GasDoorMat', 'GasNeonBack', 'GasMapsCard', 'GasLotteryStand',
              'GasPumpBezel', 'GasPumpGrille', 'GasPumpDial', 'GasPumpGrade', 'GasPumpFace', 'GasPumpBand', 'GasPumpLever', 'GasHolster', 'GasGlobe',
              'GasJoints', 'GasPoster', 'GasOpenCard', 'Wreath', 'GasThermo', 'GasRafters', 'GasSoffit', 'GasFixture', 'GasGoose', 'GasLap',
              'GasBandStripe', 'GasFasciaStripe', 'GasBayStripe', 'GasBoardFrame', 'GasBoardRule', 'GasBoardLeaf', 'GasSignLeaf', 'GasSignSnow',
              'GasSignRim', 'GasRoofSnowEdge', 'GasRoofSnowRidge', 'GasPorchSnowEdge', 'GasBayRoofSnowEdge', 'GasChimneyMortar', 'GasChimneyPot',
              'GasChimneySnow', 'GasFirewoodTwine', 'GasFirewoodEnds', 'GasFirewoodSnow', 'GasOilCan', 'GasRackSign', 'GasHangFrame', 'GasHangSnow',
              'GasSignChain', 'GasWin', 'GasTowel', 'GasSqueegee', 'GasBucket', 'GasExt', 'GasTireTread', 'GasTireSnow',
              'GasAirPlate', 'GasAirHose', 'GasPushBar', 'GarD', 'GasIceSnow',
              'GasIceHandle', 'GasIceDoorLine', 'GasBinSnow', 'GasBackStoopSnow', 'GasTrashLid', 'GasPolePierSnow', 'GasAirSnow', 'GasGarageJamb',
              'GasCornerTrim', 'GasFascia', 'GasBrace', 'GasPostCap', 'GasWalkNose', 'GasIslandRim', 'GasIslandSignRim', 'GasIslandSignStrip', 'GasBand')
    keep = [o for o in root.children if o.type == 'MESH' and o.name.startswith('NoCol')]
    door_ = root.children_recursive and next(o for o in root.children if o.name.startswith('ShopDoor'))
    swing = set(door_.children_recursive)   # the door stays on its hinge (gas_station.gd swings it)
    ms = [o for o in root.children_recursive if o.type == 'MESH' and o not in keep and o not in swing]
    def joined(objs, name):
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join()
        o = bpy.context.active_object; o.name = name
        if o.parent != root: parent_keep(o, root)
        return sum(len(p_.vertices) - 2 for p_ in o.data.polygons)
    det = [o for o in ms if o.name.startswith(DETAIL)]
    solid = [o for o in ms if o not in det and o.name not in ('GasShopCeiling', 'GasBayCeiling')]   # the ceilings keep their names: NpcPrints.under_ceiling finds them, so no snow falls indoors
    print('GAS_TRIS body', joined(solid, 'GasBody'), 'detail', joined(det, 'NoColGasDetail'))
    root.location.x = GAS_X0                            # out of the town's way in the blend (export puts it back at 0)
    return root


def _garage(B, C, say, R, M, root):
    """The mechanic's bay behind the sectional door. R: the room's inner faces, floor top, ceiling and the parking spot's
    x. The wagon stands nose in at (cx, 3.35); the bench side is the west wall (x1). Names starting GarD are dressing
    without a collider."""
    x0, x1, y0, y1, z, top, cx = (R[k] for k in ('x0', 'x1', 'y0', 'y1', 'z', 'top', 'cx'))
    RED, TRIM, DARK, CHROME, RUBBER, YELLOW = (M[k] for k in ('RED', 'TRIM', 'DARK', 'CHROME', 'RUBBER', 'YELLOW'))
    WOOD, IRON, CREAMP, BOARD = (M[k] for k in ('WOOD', 'IRON', 'CREAMP', 'BOARD'))
    STEEL, OIL = mat('GarSteel', 0x8C9298, .35), mat('GarOil', 0x3B3833, .35)
    PEG, PIPE, TREAD = mat('GarPeg', 0xB98F5E, .8), mat('GarPipe', 0x9AA0A3, .5), mat('GasTread', 0x3A3A3C, .8)
    def T(name, mj, mn, at, m, rot=(0, 0, 0), seg=20, ring=8): return put(torus(name, mj, mn, at, m, rot=rot, seg=seg, ring=ring), root)
    # ---- painted dado, the stripe over it, the floor: runners of the in-floor lift, drain, safety lines, oil stains
    h = 1.25
    for nm, size, at in (('E', (.015, y1 - y0, h), (x0 + .007, (y0 + y1) / 2, z + h / 2)), ('W', (.015, y1 - y0, h), (x1 - .007, (y0 + y1) / 2, z + h / 2)),
                         ('N', (x1 - x0, .015, h), ((x0 + x1) / 2, y1 - .007, z + h / 2))):
        B('GarDDado' + nm, size, at, M['GREEN'])
        B('GarDStripe' + nm, tuple(v + .004 if v < .1 else v if v > 2 else .05 for v in size), (at[0], at[1], z + h + .025), CREAMP)
    for sx in (-1, 1):
        B('GarDRunner', (.34, 3.5, .014), (cx + sx * .72, 3.35, z + .007), STEEL)
        for k in range(9): B('GarDRunnerRib', (.3, .03, .006), (cx + sx * .72, 1.85 + k * .375, z + .016), DARK)
        B('GarDLine', (.07, 5.6, .006), (cx + sx * 1.3, 3.3, z + .003), YELLOW)
    B('GarDLineEnd', (2.67, .07, .006), (cx, 6.07, z + .003), YELLOW)
    C('GarDRam', .2, .2, .012, (cx, 3.35, z + .006), STEEL, verts=24)
    B('GarDDrain', (.3, .3, .006), (-5.5, 2.6, z + .003), DARK)
    for k in range(5): B('GarDDrainBar', (.26, .025, .004), (-5.5, 2.5 + k * .05, z + .008), STEEL)
    for (ox, oy, rr, sq) in ((cx + .1, 4.5, .3, .7), (cx - .25, 4.1, .12, 1.2), (cx + .4, 3.4, .17, .8)):   # all under the wagon: one by the mechanic read as their shadow, and they seemed to float
        C('GarDOil', rr, rr, .003, (ox, oy, z + .0025), OIL, verts=18).scale.y = sq
    # ---- the bench along the west wall: thick top, drawers, a vise, pegboard of tools over it
    by0, by1 = 3.9, 6.4; bx = x1 - .34; bt = z + .9
    B('GarBenchTop', (.68, by1 - by0, .07), (bx, (by0 + by1) / 2, bt), WOOD, bevel=.01)
    for yy in (by0 + .08, by1 - .08):
        for xx in (bx - .27, bx + .27): B('GarBenchLeg', (.09, .09, .87), (xx, yy, z + .435), WOOD)
    B('GarBenchShelf', (.6, by1 - by0 - .1, .04), (bx, (by0 + by1) / 2, z + .25), WOOD)
    for k in range(2):
        B('GarBenchDrawer', (.5, .55, .16), (bx - .04, by0 + .5 + k * .62, bt - .12), WOOD)
        B('GarDDrawerPull', (.025, .16, .025), (bx - .305, by0 + .5 + k * .62, bt - .12), IRON)
    for k, (yy, m_) in enumerate(((4.3, RED), (4.62, M['BLUE']), (4.95, M['YELLOW']), (5.5, DARK), (5.85, RED))):
        if k < 3: C('GarDCan', .1, .1, .24, (bx, yy, z + .39), m_, verts=14); C('GarDCanLid', .085, .085, .015, (bx, yy, z + .517), CHROME, verts=14)
        else: B('GarDCrate', (.34, .28, .2), (bx, yy, z + .37), m_, bevel=.01)
    vy = by0 + .3   # the vise
    B('GarDViseBase', (.16, .16, .06), (bx - .2, vy, bt + .065), IRON); B('GarDViseJaw', (.07, .17, .12), (bx - .2, vy, bt + .15), IRON, bevel=.01)
    B('GarDViseJaw2', (.05, .17, .12), (bx - .3, vy, bt + .15), IRON, bevel=.01)
    C('GarDViseScrew', .014, .014, .26, (bx - .36, vy, bt + .13), CHROME, rot=(0, math.pi / 2, 0)); C('GarDViseBar', .008, .008, .2, (bx - .47, vy, bt + .13), CHROME, rot=(math.pi / 2, 0, 0))
    B('GarPegboard', (.03, by1 - by0, 1.05), (x1 - .03, (by0 + by1) / 2, bt + .85), PEG)
    for zz in (bt + .33, bt + 1.37): B('GarDPegRail', (.045, by1 - by0 + .06, .05), (x1 - .035, (by0 + by1) / 2, zz), WOOD)
    px = x1 - .062
    for k in range(7):   # spanners, small to big, a ring at one end and a jaw at the other
        L_ = .2 + k * .035; yy = by0 + .22 + k * .13; zz = bt + 1.22
        B('GarDSpanner', (.012, .024 + k * .002, L_), (px, yy, zz - L_ / 2), STEEL)
        T('GarDSpannerRing', .024 + k * .002, .008, (px, yy, zz), STEEL, rot=(0, math.pi / 2, 0), seg=12, ring=5)
        for sd in (-1, 1): B('GarDSpannerJaw', (.012, .012, .045), (px, yy + sd * (.018 + k * .001), zz - L_ - .015), STEEL, rot=(sd * .25, 0, 0))
    for k in range(3):   # hammers
        yy = by0 + 1.3 + k * .2
        B('GarDHammer', (.025, .028, .34), (px, yy, bt + 1.05), WOOD); B('GarDHammerHead', (.04, .14 - k * .02, .045), (px, yy, bt + 1.24), IRON, bevel=.006)
    for k in range(6):   # screwdrivers, handle up
        yy = by0 + .25 + k * .1
        C('GarDDriver', .016, .014, .1, (px, yy, bt + .72), (RED, YELLOW, M['BLUE'])[k % 3], verts=8); C('GarDDriverRod', .005, .005, .14 + .02 * (k % 3), (px, yy, bt + .6), CHROME, verts=6)
    B('GarDSaw', (.01, .46, .03), (px, by0 + 1.45, bt + .62), STEEL); B('GarDSawBack', (.016, .48, .02), (px, by0 + 1.45, bt + .74), RED); B('GarDSawGrip', (.025, .04, .16), (px, by0 + 1.2, bt + .68), WOOD)
    for k in range(3):   # fan belts on a hook
        T('GarDBelt', .15 + k * .025, .008, (px, by0 + 2.15 + k * .03, bt + 1.0 - k * .025), RUBBER, rot=(0, math.pi / 2, 0), seg=24, ring=5)
    B('GarDRag', (.22, .3, .012), (bx - .05, 5.2, bt + .042), RED, rot=(0, 0, .3)); B('GarDRagFold', (.14, .2, .014), (bx - .03, 5.22, bt + .054), RED, rot=(0, 0, .1))
    C('GarDMug', .038, .034, .085, (bx - .1, 5.65, bt + .078), CREAMP, verts=14)
    B('GarDRadio', (.13, .3, .18), (bx + .12, 6.1, bt + .125), CREAMP, bevel=.02); B('GarDRadioFace', (.01, .24, .1), (bx + .052, 6.1, bt + .14), WOOD)
    for sd in (-1, 1): C('GarDRadioKnob', .014, .014, .02, (bx + .04, 6.1 + sd * .09, bt + .06), CHROME, rot=(0, math.pi / 2, 0))
    # ---- the red tool chest by the back wall, on casters
    tx, ty = x1 - 1.35, y1 - .3
    B('GarChest', (.82, .46, .78), (tx, ty, z + .52), RED, bevel=.015); B('GarChestTop', (.72, .4, .34), (tx, ty + .01, z + 1.09), RED, bevel=.015)
    for k, (zz, w) in enumerate(((.26, .74), (.46, .74), (.64, .74), (.8, .74), (1.02, .64), (1.16, .64))):
        yy = ty - (.232 if k < 4 else .192)
        B('GarDChestDrawer', (w, .012, .15 if k < 3 else .115), (tx, yy, z + zz), RED, bevel=.004); B('GarDChestPull', (w - .1, .02, .016), (tx, yy - .012, z + zz + .045), CHROME)
    for sx in (-1, 1):
        for sy in (-1, 1): C('GarDCaster', .055, .055, .035, (tx + sx * .33, ty + sy * .16, z + .057), RUBBER, rot=(0, math.pi / 2, 0), verts=14); B('GarDCasterFork', (.05, .05, .05), (tx + sx * .33, ty + sy * .16, z + .12), IRON)
    # ---- a two-tier tyre rack on the back wall, drums in the corner, and by the door
    rx0, rx1, ry = cx - 1.15, cx + .95, y1 - .36
    for zz in (.22, 1.14):
        for yy in (ry - .2, ry + .2): B('GarRackRail', (rx1 - rx0, .04, .04), ((rx0 + rx1) / 2, yy, z + zz), IRON)
        for k in range(9):
            xx = rx0 + .14 + k * .228
            T('GarRackTyre', .27, .095, (xx, ry, z + zz + .31), RUBBER, rot=(0, math.pi / 2, 0)); T('GarDRackTread', .362, .012, (xx, ry, z + zz + .31), TREAD, rot=(0, math.pi / 2, 0), seg=24, ring=4)
    for xx in (rx0, rx1):
        for yy in (ry - .2, ry + .2): B('GarRackPost', (.045, .045, 1.75), (xx, yy, z + .875), IRON)
    for (dx, dy, m_) in ((x0 + .33, y1 - .34, M['BLUE']), (x1 - .36, y0 + .42, RED), (x1 - .4, y0 + 1.06, M['GREEN'])):
        C('GarBarrel', .28, .28, .86, (dx, dy, z + .43), m_, verts=22)
        for zz in (.02, .3, .57, .85): T('GarDDrumHoop', .282, .012, (dx, dy, z + zz), m_, seg=24, ring=5)
        C('GarDDrumBung', .03, .03, .02, (dx + .15, dy, z + .868), CHROME, verts=10)
    C('GarDFunnel', .02, .11, .16, (x1 - .36, y0 + .42, z + .95), CHROME, verts=16)
    # ---- the east wall: a hose reel, a fire bucket, wheel trims, the pipes; posters; the board over the bench side
    wx = x0 + .03
    T('GarDReel', .2, .03, (wx + .07, 2.2, z + 1.9), RUBBER, rot=(0, math.pi / 2, 0), seg=26); T('GarDReel2', .15, .03, (wx + .07, 2.2, z + 1.9), RUBBER, rot=(0, math.pi / 2, 0), seg=26)
    C('GarDReelHub', .09, .09, .16, (wx + .05, 2.2, z + 1.9), RED, rot=(0, math.pi / 2, 0), verts=18)
    for k in range(4):
        yy = 3.4 + k * .52
        C('GarDTrim', .19, .17, .04, (wx, yy, z + 1.85), CHROME, rot=(0, math.pi / 2, 0), verts=26); C('GarDTrimCap', .07, .05, .035, (wx + .035, yy, z + 1.85), (RED, CREAMP, M['BLUE'], YELLOW)[k], rot=(0, math.pi / 2, 0), verts=18)
    for zz in (3.55, 3.68): C('GarDPipe', .025, .025, y1 - y0, (wx + .02, (y0 + y1) / 2, z + zz), PIPE, rot=(math.pi / 2, 0, 0), verts=10)
    C('GarDPipeDown', .025, .025, 1.5, (wx + .02, 2.2, z + 2.8), PIPE, verts=10)
    say('GasGarLube', 'REPAIRS  ·  PAINT  ·  TIRES', ((x0 + x1) / 2, y1 - .03, z + 3.1), RED, w=3.6, h=.3, fnt='Ultra-Regular.ttf')
    B('GarDBoard', (.03, .7, .95), (x1 - .03, 2.9, z + 1.95), BOARD)
    say('GasGarBoard', 'LABOR', (x1 - .052, 2.9, z + 2.3), RED, w=.5, h=.12, turn=-math.pi / 2, depth=.004)
    for k, t in enumerate(('DENTS', 'BUMPERS', 'GLASS', 'LAMPS')): say('GasGarRow%d' % k, t, (x1 - .052, 2.9, z + 2.08 - k * .15), DARK, w=.42, h=.07, turn=-math.pi / 2, depth=.003)
    C('GarDClock', .19, .19, .04, (x1 - .03, 2.0, z + 2.6), CREAMP, rot=(0, math.pi / 2, 0), verts=28); T('GarDClockRim', .19, .018, (x1 - .045, 2.0, z + 2.6), DARK, rot=(0, math.pi / 2, 0), seg=28)
    B('GarDClockHand', (.006, .012, .13), (x1 - .056, 2.0, z + 2.655), DARK); B('GarDClockHand2', (.006, .09, .014), (x1 - .056, 2.04, z + 2.6), DARK)
    # ---- a jack and a creeper, out of the car's way; the door's tracks; lamps clear of the raised door
    B('GarDCreeper', (.45, 1.0, .03), (-5.35, 1.75, z + .09), WOOD, bevel=.01); B('GarDCreeperPad', (.36, .22, .04), (-5.35, 2.12, z + .12), RED, bevel=.015)
    for sx in (-1, 1):
        for sy in (-1, 1): C('GarDCreeperWheel', .035, .035, .03, (-5.35 + sx * .18, 1.75 + sy * .42, z + .036), IRON, rot=(0, math.pi / 2, 0), verts=10)
    for sx in (-1, 1):
        tx_ = cx + sx * 1.69
        B('GarDTrack', (.05, .07, 3.1), (tx_, y0 + .04, z + 1.55), STEEL); B('GarDTrackTop', (.05, 3.2, .07), (tx_, y0 + 1.65, z + 3.28), STEEL)
        for yy in (1.2, 3.2): B('GarDTrackHang', (.03, .03, top - z - 3.3), (tx_, yy, (top + z + 3.3) / 2), STEEL)
    for k, (lx, ly, drop) in enumerate(((cx, 4.7, 1.0), (-5.2, 5.1, 1.15), (-5.2, 1.9, .9))):
        lz = top - drop
        C('GarDCord', .008, .008, drop, (lx, ly, top - drop / 2), DARK, verts=6)
        C('GarDShade', .26, .07, .17, (lx, ly, lz), M['GREEN'], verts=24); C('GarDShadeIn', .24, .06, .15, (lx, ly, lz - .015), CREAMP, verts=24)
        C('GarDBulb', .06, .06, .08, (lx, ly, lz - .07), M['LIT'], verts=12)
        empty('GarageLight_%d' % k, (lx, ly, lz - .3), root)
    empty('GarageSpot', (cx, 3.35, z), root)
    empty('GarageMechanic', (-5.75, 4.75, z), root)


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


# a maple leaf's right half (unit size, stem down), from the top tip round to the stem: three lobes, each with side points,
# two small lobes by the stem
LEAF_R = [(0, 1.0), (.13, .74), (.3, .82), (.23, .5), (.47, .58), (.5, .44), (.94, .34), (.76, .14), (.86, .01), (.44, .0),
          (.52, -.22), (.25, -.21), (.05, -.27), (.05, -.62)]
LEAF = LEAF_R + [(-u, w) for (u, w) in reversed(LEAF_R)]
def leaf_at(name, cx, cy, cz, R, m, spin=0.0, axis='y', side=-1, parent=None, th=.012):
    """A flat maple leaf on a face: axis 'y' faces -Y (a front), axis 'x' faces `side` along X. R: its height's half."""
    c_, s_ = math.cos(math.radians(spin)), math.sin(math.radians(spin))
    def at(u, w, d):
        u, w = u * c_ - w * s_, u * s_ + w * c_
        return (cx + u * R, cy + d, cz + w * R) if axis == 'y' else (cx + d * side, cy - u * R * side, cz + w * R)
    n_ = len(LEAF)
    vv = [at(u, w - .19, 0) for (u, w) in LEAF] + [at(u, w - .19, th if axis == 'y' else -th) for (u, w) in LEAF]
    lf = [tuple(range(n_)), tuple(range(n_, 2 * n_))[::-1]] + [(k, n_ + k, n_ + (k + 1) % n_, (k + 1) % n_) for k in range(n_)]
    o = poly(name, vv, lf, m)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return put(o, parent)


import bmesh
GAS_X0 = 320   # its spot in the blend while the rest is built
GAS_ROOT = _gas()
