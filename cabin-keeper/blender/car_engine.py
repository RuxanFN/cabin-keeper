# The keeper's car's engine bay: a little cast-iron inline four, built part by part so lifting the hood shows a real
# engine (rocker cover, intake runners and carb, exhaust manifold, belt and pulleys, fan, radiator, plug leads,
# battery, brake booster, reservoirs, hoses). exec'd by build_car.py inside its globals (BAY, HOOD, mats, mesh, box,
# cone, torus, turned, bevel). Front is +Y. Everything stays inside the bay and under the shut hood (checked at the end).
E_BLOCK = mat('CarEngine', 0x56615A, .55)        # cast iron in dusty green-grey engine paint
E_RED = mat('CarEngineRed', 0xA8362A, .3)        # enamelled rocker cover and air cleaner
E_ALU = mat('CarAlu', 0xA7A9A3, .45)
E_RUST = mat('CarExhaust', 0x6B4A3A, .9)
E_HOSE = mat('CarHose', 0x262422, .7)
E_BOOT = mat('CarPlugBoot', 0xC0582E, .6)
E_BATT = mat('CarBattery', 0x2D3238, .5)
E_LID = mat('CarBatteryLid', 0x474E57, .55)
E_TANK = mat('CarTank', 0xE6DEC4, .4)            # milky plastic reservoirs
E_WASH = mat('CarWasher', 0x7FB4D0, .3)
E_BRASS = mat('CarBrass', 0xB8893A, .35)
E_CORE = mat('CarRadCore', 0x2B2A28, .8)
E_CABLE = mat('CarCableRed', 0xA8302A, .6)
E_CAP = mat('CarDistCap', 0x4A2A20, .4)
for m_, v_ in ((E_ALU, .55), (E_BRASS, .7)):
    m_.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = v_

F = BAY[3]                     # bay floor
LID = HOOD[3] - .012           # nothing above this, so the shut hood never cuts into the engine
YC = [.935 + i * .115 for i in range(4)]   # cylinder centres along the block
eng = []
def add(o): eng.append(o); return o

def prism_y(name, pts, y0, y1, m):
    """An XZ polygon (front view) extruded along Y from y0 to y1."""
    n = len(pts)
    vs = [(x, y0, z) for (x, z) in pts] + [(x, y1, z) for (x, z) in pts]
    fs = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return mesh(name, vs, fs, m)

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

def axle(name, a, b, prof, m, seg=16):
    return add(turned(name, a, b, prof, m, seg=seg))

# ---------------------------------------------------------------- the block, head and rocker cover
pan = add(prism_y('OilPan', rounded([(-.12, F + .02), (.12, F + .02), (.15, .635), (-.15, .635)], .02), .90, 1.33, E_BLOCK))
add(box('PanFlange', (.32, .45, .01), (0, 1.115, .64), E_BLOCK))
blk = add(prism_y('Block', rounded([(-.15, .645), (.15, .645), (.175, .69), (.175, .755), (-.175, .755), (-.175, .69)], .012), .88, 1.34, E_BLOCK))
bevel(blk, .006, seg=1, angle=30)
for s in (-1, 1):
    for y in (.99, 1.107, 1.222):                     # casting ribs between the cylinders
        add(box('BlockRib', (.014, .022, .09), (s * .181, y, .71), E_BLOCK, bevel=.004))
    for y in YC:                                      # core plugs, one per cylinder
        axle('CorePlug', (s * .174, y, .705), (s * .183, y, .705), [(0, .021), (.6, .021), (1, .017)], E_BRASS, seg=12)
add(box('HeadGasket', (.348, .458, .006), (0, 1.11, .758), E_HOSE))
hd = add(prism_y('Head', rounded([(-.165, .761), (.165, .761), (.162, .792), (-.162, .792)], .006), .885, 1.335, E_BLOCK))
add(box('RockerFlange', (.29, .44, .008), (0, 1.11, .796), E_RED, bevel=.003))
rc = add(prism_y('RockerCover', rounded([(-.135, .799), (.135, .799), (.13, .816), (.1, .828), (-.1, .828), (-.13, .816)], .012, 4), .90, 1.32, E_RED))
bevel(rc, .01, seg=2, angle=40)
for x in (-.05, .05):                                 # two pressed ridges along the crown
    add(box('CoverRib', (.014, .34, .006), (x, 1.11, .8295), E_RED, bevel=.002))
add(box('CoverBadge', (.05, .1, .003), (0, 1.19, .829), E_ALU))
for x in (-.126, .126):
    for y in (.925, 1.11, 1.295):
        add(cone('CoverBolt', .008, .008, .01, (x, y, .805), CHROME, verts=6))
axle('OilFiller', (0, .99, .826), (0, .99, .851), [(0, .02), (.3, .02), (.35, .027), (.85, .027), (1, .021)], E_HOSE, seg=14)
for k in range(10):                                   # knurled grip on the filler cap
    a = k / 10 * 2 * math.pi
    add(box('Knurl', (.004, .004, .016), (math.cos(a) * .0275, .99 + math.sin(a) * .0275, .841), E_HOSE, rot=(0, 0, a)))

# ---------------------------------------------------------------- intake side (-X): runners, log, carb, air cleaner
axle('IntakeLog', (-.235, .915, .72), (-.235, 1.305, .72), [(0, .022), (.04, .03), (.96, .03), (1, .022)], E_ALU)
add(box('IntakeFlange', (.012, .42, .036), (-.168, 1.11, .776), E_ALU, bevel=.003))
for y in YC:
    add(pipe('Runner', [(-.165, y, .776), (-.2, y, .773), (-.226, y, .745), (-.235, y, .725)], .017, E_ALU, seg=10))
add(box('CarbBase', (.07, .07, .012), (-.262, 1.11, .748), E_ALU))
add(box('Carb', (.065, .062, .038), (-.27, 1.11, .773), E_ALU, bevel=.008))
axle('FloatBowl', (-.27, 1.152, .758), (-.27, 1.175, .758), [(0, .018), (.8, .018), (1, .012)], E_ALU, seg=12)
add(box('ThrottleArm', (.04, .006, .008), (-.29, 1.07, .768), CHROME))
axle('AirCleaner', (-.30, 1.11, .793), (-.30, 1.11, .846), [(0, .055), (.08, .113), (.16, .118), (.84, .118), (.92, .112), (.97, .09), (1, .06), (1, .02), (1, .001)], E_RED, seg=28)
axle('CleanerLip', (-.30, 1.11, .806), (-.30, 1.11, .812), [(0, .121), (1, .121)], CHROME, seg=28)
axle('WingNut', (-.30, 1.11, .846), (-.30, 1.11, .855), [(0, .012), (1, .009)], CHROME, seg=8)
for s in (-1, 1):
    add(box('WingEar', (.016, .006, .008), (-.30 + s * .019, 1.11, .851), CHROME))
axle('Snorkel', (-.30, 1.21, .82), (-.30, 1.30, .82), [(0, .028), (.75, .028), (1, .034)], E_RED, seg=14)
add(pipe('Breather', [(-.12, .93, .822), (-.165, .955, .84), (-.215, 1.015, .835)], .009, E_HOSE))
add(pipe('ThrottleCable', [(-.2, .70, .79), (-.25, .85, .80), (-.28, 1.05, .78)], .004, E_HOSE, seg=6))
add(pipe('DipTube', [(-.178, .99, .66), (-.198, .99, .74), (-.204, .99, .80)], .005, E_HOSE, seg=6))
add(torus('Dipstick', .014, .004, (-.204, .99, .818), AMBER, rot=(math.pi / 2, 0, 0), seg=12, ring=5))

# ---------------------------------------------------------------- exhaust side (+X): cast manifold into one downpipe
add(box('ExhaustFlange', (.012, .42, .038), (.168, 1.11, .773), E_RUST, bevel=.003))
for y in YC:
    add(pipe('Header', [(.165, y, .773), (.205, y, .768), (.238, y * .55 + 1.11 * .45, .705), (.25, 1.11, .645)], .019, E_RUST, seg=10))
axle('Collector', (.25, 1.11, .655), (.25, 1.11, .615), [(0, .035), (1, .032)], E_RUST, seg=12)
add(pipe('Downpipe', [(.25, 1.11, .62), (.258, 1.05, .59), (.262, .95, .572), (.262, .88, .57)], .028, E_RUST, seg=12))
axle('Starter', (.17, .89, .625), (.17, 1.0, .625), [(0, .036), (.1, .042), (.9, .042), (1, .03)], E_HOSE, seg=14)

# ---------------------------------------------------------------- ignition: distributor at the back, coil, plug leads
axle('Distributor', (.08, .83, .70), (.08, .83, .79), [(0, .022), (.7, .026), (1, .03)], E_ALU, seg=14)
axle('DistCap', (.08, .83, .79), (.08, .83, .82), [(0, .04), (.5, .042), (.85, .036), (1, .02)], E_CAP, seg=16)
axle('Coil', (.2, .74, .70), (.2, .74, .80), [(0, .028), (.1, .03), (.9, .03), (1, .024)], E_HOSE, seg=14)
add(box('CoilBracket', (.07, .012, .03), (.2, .718, .75), CHROME))
add(pipe('CoilLead', [(.2, .74, .805), (.15, .77, .83), (.08, .83, .823)], .005, E_HOSE, seg=6))
for i, y in enumerate(YC):
    a = math.pi * (.15 + .25 * i)
    post = Vector((.08 + math.cos(a) * .026, .83 + math.sin(a) * .026, .818))
    axle('PlugBoot', (.15, y, .79), (.176, y, .826), [(0, .009), (.3, .011), (1, .011)], E_BOOT, seg=10)
    add(pipe('PlugLead', [tuple(post), (.12 + .006 * i, .87, .836), (.162 + .004 * i, max(y - .04, .9), .838), (.177, y, .829)], .005, E_HOSE, seg=6))
add(box('LeadClip', (.05, .012, .012), (.15, .94, .836), E_HOSE))

# ---------------------------------------------------------------- the front: timing cover, pulleys, belt, fan
add(prism_y('TimingCover', rounded([(-.12, .6), (.12, .6), (.12, .765), (-.12, .765)], .04), 1.34, 1.37, E_BLOCK))
axle('CrankPulley', (0, 1.37, .63), (0, 1.405, .63), [(0, .052), (.2, .06), (.4, .05), (.6, .05), (.8, .06), (1, .054)], E_ALU, seg=20)
axle('CrankBolt', (0, 1.405, .63), (0, 1.415, .63), [(0, .012), (1, .012)], CHROME, seg=6)
axle('PumpHousing', (0, 1.37, .73), (0, 1.395, .73), [(0, .045), (1, .038)], E_BLOCK, seg=16)
axle('PumpPulley', (0, 1.395, .73), (0, 1.425, .73), [(0, .042), (.25, .048), (.5, .04), (.75, .048), (1, .044)], E_ALU, seg=20)
axle('FanHub', (0, 1.425, .73), (0, 1.462, .73), [(0, .026), (1, .022)], E_ALU, seg=12)
ALT = (.18, .67)
axle('Alternator', (ALT[0], 1.31, ALT[1]), (ALT[0], 1.395, ALT[1]), [(0, .045), (.1, .057), (.5, .06), (.9, .057), (1, .05)], E_ALU, seg=18)
for y in (1.33, 1.35, 1.37):
    add(torus('AltFin', .059, .004, (ALT[0], y, ALT[1]), E_ALU, rot=(math.pi / 2, 0, 0), seg=18, ring=4))
axle('AltPulley', (ALT[0], 1.395, ALT[1]), (ALT[0], 1.425, ALT[1]), [(0, .026), (.25, .031), (.5, .025), (.75, .031), (1, .027)], E_ALU, seg=14)
add(box('AltBracket', (.1, .014, .025), (.11, 1.355, .7), E_BLOCK, rot=(0, .5, 0)))
# the fan belt hugs the three pulleys: a convex hull round their rims
rims = []
for (cx, cz, r) in ((0, .63, .056), (0, .73, .046), (ALT[0], ALT[1], .03)):
    for k in range(24):
        a = k / 24 * 2 * math.pi; rims.append((cx + math.cos(a) * (r + .006), cz + math.sin(a) * (r + .006)))
rims.sort()
def half(ps):
    h = []
    for p in ps:
        while len(h) > 1 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 0: h.pop()
        h.append(p)
    return h
hull = half(rims)[:-1] + half(rims[::-1])[:-1]
add(pipe('FanBelt', [(x, 1.41, z) for (x, z) in hull], .007, E_HOSE, seg=5, closed=True))
for k in range(4):                                    # four pitched blades
    a = k / 4 * 2 * math.pi + math.pi / 4
    d, p, Y = Vector((math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, -math.sin(a))), Vector((0, 1, 0))
    hub = Vector((0, 1.47, .73))
    vs = []
    for (r, w) in ((.022, .04), (.112, .055)):
        e = p * math.cos(.45) + Y * math.sin(.45)
        nn = d.cross(e).normalized()
        for s in (-1, 1):
            for t in (-1, 1):
                vs.append(tuple(hub + d * r + e * (s * w / 2) + nn * (t * .002)))
    # vs: r0 (s-,t-) (s-,t+) (s+,t-) (s+,t+), then r1 the same
    fs = [(0, 2, 6, 4), (1, 5, 7, 3), (0, 4, 5, 1), (2, 3, 7, 6), (0, 1, 3, 2), (4, 6, 7, 5)]
    add(bevel(mesh('FanBlade', vs, fs, E_ALU), .006, seg=2, angle=30))
axle('FanSpider', (0, 1.462, .73), (0, 1.478, .73), [(0, .03), (1, .03)], E_ALU, seg=12)

# ---------------------------------------------------------------- radiator: brass tanks, finned core, cap, hoses
RY = 1.60
add(box('RadCore', (.76, .036, .19), (0, RY, .70), E_CORE))
for i in range(11):
    add(box('RadFin', (.76, .04, .004), (0, RY, .612 + i * .0175), E_ALU))
add(box('RadTopTank', (.80, .06, .04), (0, RY, .815), E_BRASS, bevel=.008))
add(box('RadBotTank', (.80, .06, .04), (0, RY, F + .025), E_BRASS, bevel=.008))
for s in (-1, 1):
    add(box('RadPost', (.025, .05, .27), (s * .405, RY, .705), E_HOSE))
axle('RadNeck', (.22, RY, .835), (.22, RY, .845), [(0, .02), (1, .02)], E_BRASS, seg=12)
axle('RadCap', (.22, RY, .845), (.22, RY, .855), [(0, .03), (.6, .03), (1, .024)], CHROME, seg=16)
axle('Thermostat', (0, 1.33, .776), (0, 1.36, .792), [(0, .022), (1, .019)], E_ALU, seg=12)
add(pipe('UpperHose', [(0, 1.355, .792), (.12, 1.39, .812), (.2, 1.46, .818), (.22, 1.57, .815)], .019, E_HOSE, seg=10))
add(pipe('LowerHose', [(-.045, 1.385, .72), (-.13, 1.40, .70), (-.24, 1.48, .62), (-.27, 1.572, .597)], .019, E_HOSE, seg=10))
for (x, y, z) in ((.2, 1.535, .817), (-.25, 1.53, .603)):
    add(torus('HoseClamp', .021, .003, (x, y, z), CHROME, rot=(math.pi / 2, 0, 0), seg=12, ring=4))
add(pipe('HeaterHoseA', [(-.08, .885, .775), (-.09, .80, .79), (-.14, .725, .745), (-.15, .706, .725)], .012, E_HOSE))
add(pipe('HeaterHoseB', [(-.03, .885, .77), (-.03, .80, .78), (-.06, .725, .735), (-.06, .706, .715)], .012, E_HOSE))

# ---------------------------------------------------------------- battery (right rear) and the firewall
add(box('BattTray', (.24, .19, .012), (.45, .88, F + .006), E_HOSE))
add(box('Battery', (.22, .17, .16), (.45, .88, F + .092), E_BATT, bevel=.008))
add(box('BattLid', (.226, .176, .014), (.45, .88, F + .177), E_LID, bevel=.004))
for i in range(6):
    axle('CellCap', (.375 + i * .03, .905, F + .184), (.375 + i * .03, .905, F + .192), [(0, .01), (1, .009)], E_TANK, seg=8)
for (x, m_) in ((.37, E_CABLE), (.53, E_HOSE)):
    axle('Terminal', (x, .835, F + .184), (x, .835, F + .205), [(0, .013), (1, .01)], E_ALU, seg=8)
add(box('HoldDown', (.25, .02, .01), (.45, .955, F + .19), E_HOSE))
for x in (.322, .578):
    axle('JBolt', (x, .955, F + .01), (x, .955, F + .195), [(0, .004), (1, .004)], CHROME, seg=6)
add(pipe('CablePos', [(.37, .835, F + .205), (.33, .85, .79), (.28, .9, .74), (.2, .93, .64)], .009, E_CABLE))
add(pipe('CableNeg', [(.53, .835, F + .205), (.57, .80, .79), (.61, .77, .745)], .009, E_HOSE))
add(box('FuseBox', (.12, .03, .08), (.42, .716, .78), E_HOSE, bevel=.006))
axle('Booster', (-.38, .70, .72), (-.38, .79, .72), [(0, .1), (.15, .108), (.5, .11), (.85, .108), (1, .1)], E_HOSE, seg=24)
axle('MasterCyl', (-.38, .79, .72), (-.38, .93, .72), [(0, .036), (.12, .03), (1, .027)], E_ALU, seg=14)
add(box('BrakeRes', (.06, .09, .05), (-.38, .87, .775), E_TANK, bevel=.012))
axle('BrakeCap', (-.38, .87, .8), (-.38, .87, .815), [(0, .018), (1, .016)], E_HOSE, seg=10)
add(pipe('BrakeLine', [(-.35, .92, .71), (-.3, .9, .66), (-.5, .82, .62), (-.6, .8, .6)], .004, E_ALU, seg=6))

# ---------------------------------------------------------------- reservoirs and the loom along the left wing
add(box('WasherBottle', (.12, .16, .15), (-.50, 1.44, F + .08), E_WASH, bevel=.03))
axle('WasherCap', (-.47, 1.48, F + .155), (-.47, 1.48, F + .175), [(0, .02), (1, .018)], E_LID, seg=10)
add(pipe('WasherTube', [(-.47, 1.47, F + .175), (-.55, 1.25, .78), (-.55, .75, .80)], .004, E_HOSE, seg=6))
add(box('Overflow', (.10, .12, .12), (.49, 1.44, F + .065), E_TANK, bevel=.025))
axle('OverflowCap', (.49, 1.44, F + .125), (.49, 1.44, F + .142), [(0, .018), (1, .016)], E_HOSE, seg=10)
add(pipe('OverflowHose', [(.47, 1.46, F + .13), (.40, 1.55, .80), (.26, 1.60, .838)], .005, E_HOSE, seg=6))
add(pipe('Loom', [(-.60, .72, .80), (-.60, 1.2, .79), (-.58, 1.5, .76)], .008, E_HOSE))

# every part inside the bay and under the hood
for e in eng:
    ws = [e.matrix_world @ v.co for v in e.data.vertices]
    if max(v.z for v in ws) > LID or max(abs(v.x) for v in ws) > BAY[0] or min(v.y for v in ws) < BAY[1] - .005 or max(v.y for v in ws) > BAY[2]:
        print('ENGINE PART OUT OF THE BAY', e.name, round(max(v.z for v in ws), 3))
