# The nine special visitors' costumes, built onto the shared person rig by build_models.py (exec'd inside build_person,
# so blob, box, ico, cone, torus, tube_strap, hem, surf, mat, empty, parent_keep and the rig objects are in scope).
#
# Every costume is a set of groups named Costume_<key> (on the torso), Costume_<key>_head (on the head),
# Costume_<key>_arm{L,R} / _fore{L,R} (upper arm / forearm) and Costume_<key>_thigh{L,R} / _shin{L,R} (legs), so each
# piece rides on the bone it belongs to and the walk, sit and sleep poses carry it. The game shows one costume's groups
# and hides whichever base parts that costume replaces (see COSTUMES in cabin-keeper.html). Costume materials are not
# role materials, so they keep their own colours whoever wears them.
#
# Front is -Y. Head centre (0, 0, 1.52), neck 1.36, shoulders z 1.19, arm pivots (+-.27, 0, 1.2), elbows z .94,
# mittens z .68, hips (+-.1, 0, .64), knees z .34, boots z 0..0.15.
import math, random
from mathutils import Vector

rig = bpy.data.objects
TORSO, HEAD = rig['Torso'], rig['Head']
ARM = {'L': rig['ArmL'], 'R': rig['ArmR']}; ELB = {'L': rig['ElbowL'], 'R': rig['ElbowR']}
LEG = {'L': rig['LegL'], 'R': rig['LegR']}; KNEE = {'L': rig['KneeL'], 'R': rig['KneeR']}
SIDES = ((1, 'L'), (-1, 'R'))
skull = rig['Face']
def face_pt(x, z): return surf(skull, (x, -1, z), (0, 1, 0))

def groups(key):
    g = {'t': empty('Costume_' + key, (0, 0, 1.0), TORSO), 'h': empty('Costume_' + key + '_head', (0, 0, 1.52), HEAD)}
    for s, sd in SIDES:
        g['a' + sd] = empty('Costume_%s_arm%s' % (key, sd), (s * .27, 0, 1.2), ARM[sd])
        g['f' + sd] = empty('Costume_%s_fore%s' % (key, sd), (s * .275, 0, .94), ELB[sd])
        g['l' + sd] = empty('Costume_%s_thigh%s' % (key, sd), (s * .1, 0, .64), LEG[sd])
        g['s' + sd] = empty('Costume_%s_shin%s' % (key, sd), (s * .1, 0, .34), KNEE[sd])
    return g
def add(o, grp): parent_keep(o, grp); return o
def front_of(o, x, z): return surf(o, (x, -1, z), (0, 1, 0))

COAL = mat('CoalLump', 0x1E1A1A, .8); GOLDC = mat('CostumeGold', 0xD9A441, .3); INKC = mat('CostumeInk', 0x1E1512, .4)
WHITEC = mat('CostumeWhite', 0xF4EEE2, .8); BLACKC = mat('CostumeBlack', 0x1C1616, .55)

# ======================================================================== the Snowman
# Three packed snowballs (a few lumps where they were rolled), coal eyes and a coal smile, a carrot nose, three coal
# buttons, twig arms with twig fingers, and a battered top hat with a red band and a sprig of holly.
SNOW = mat('SnowBody', 0xF2F6FB, .95); SNOWD = mat('SnowShadow', 0xD8E2EE, .95); CARROT = mat('Carrot', 0xE8792E, .7)
TWIG = mat('Twig', 0x5A3E2A, .9); TOPHAT = mat('TopHat', 0x1C1A1E, .6); HOLLY = mat('Holly', 0x2E6B3A, .6); BERRY = mat('Berry', 0xC0282A, .4)
G = groups('snowman')
rnd = random.Random(3)
# the bottom ball sits on the ground (a touch sunk into the snow) and the middle one sits down into it: no legs, so no gap
bottom = add(blob('SnowBottom', [{'co': (0, 0, .385), 'r': .38, 'size': (1, .93, .97)}] +
                  [{'co': (math.cos(a) * .32, math.sin(a) * .29, .4 + rnd.random() * .1), 'r': .04 + rnd.random() * .02} for a in [k * 1.3 for k in range(5)]], SNOW, res=.026, ratio=.5), G['t'])
paint(bottom, [(SNOWD, lambda c, n: c.z < .2)])
# the middle ball runs from inside the bottom one up to just inside the head, so the three read as one stacked snowman
# from every side (the head's lowest point is at 1.263; this ball's top is at 1.27)
mid = add(blob('SnowMiddle', [{'co': (0, 0, 1.0), 'r': .27, 'size': (1, .92, 1.0)}, {'co': (.13, -.06, 1.07), 'r': .05}, {'co': (-.11, .08, .92), 'r': .05}], SNOW, res=.022, ratio=.5), G['t'])
for k in range(3):
    b = front_of(mid, 0, 1.1 - k * .1)
    add(ico('SnowButton', .022 - k * .002, (0, b.y + .004, 1.1 - k * .1), COAL, sub=1, scale=(1, .7, 1)), G['t'])
HZ = -.08   # the snowman's head sits lower than a person's, down in the scarf, so the three balls stack
head = add(blob('SnowHead', [{'co': (0, 0, 1.5 + HZ), 'r': .16, 'size': (1, .95, .98)}, {'co': (.06, .05, 1.58 + HZ), 'r': .04}], SNOW, res=.018, ratio=.5), G['h'])
hf = lambda x, z: front_of(head, x, z)
for s in (1, -1):
    e = hf(s * .055, 1.55 + HZ); add(ico('SnowEye', .019, (e.x, e.y + .004, e.z), COAL, sub=1, scale=(1, .6, 1.1)), G['h'])
# the carrot: its thick end pushed into the face and its tip pointing out front, a little down and to one side
# (cone() bakes its rotation into the mesh, so it is given once, here, and never set again on the object)
n0 = hf(0, 1.5 + HZ); NT, NY = .12, .1; nd = Vector((math.sin(NY) * math.cos(NT), -math.cos(NY) * math.cos(NT), -math.sin(NT)))
nose = cone('SnowCarrot', .026, .003, .15, tuple(Vector(n0) + Vector((0, .012, 0)) + nd * .075), CARROT, verts=8, rot=(math.pi / 2 + NT, 0, NY)); add(nose, G['h'])
for k in range(3):   # rings round the carrot, square to it and sized to it so they sit on its skin
    t = .035 + k * .035
    add(torus('CarrotRidge', .026 - .023 * t / .15, .0025, tuple(Vector(n0) + Vector((0, .012, 0)) + nd * t), CARROT, rot=(math.pi / 2 + NT, 0, NY), seg=8, ring=3), G['h'])
for k in range(5):
    a = math.radians(-50 + k * 25); sx, sz = math.sin(a) * .07, 1.465 + HZ - math.cos(a) * .025 + .01   # just under the carrot, clear of the scarf
    p = hf(sx, sz); add(ico('SnowSmile', .011, (p.x, p.y + .003, p.z), COAL, sub=1), G['h'])
hat = empty('SnowTopHat', (0, 0, 1.64 + HZ), G['h']); hat.rotation_euler = (0, -.12, .1)
add(cone('TopHatCrown', .105, .115, .2, (0, 0, 1.74 + HZ), TOPHAT, verts=18), hat)
add(cone('TopHatBrim', .18, .18, .014, (0, 0, 1.645 + HZ), TOPHAT, verts=22), hat)
add(cone('TopHatBand', .117, .113, .04, (0, 0, 1.672 + HZ), BERRY, verts=18), hat)
for k, (a, r) in enumerate(((.5, .9), (-.4, .7))):
    add(ico('HollyLeaf', .035, (.08 + k * .02, -.08, 1.69 + HZ + k * .01), HOLLY, sub=1, scale=(1.6, .35, .7), rot=(0, a, 0)), hat)
for k in range(3): add(ico('HollyBerry', .012, (.105 + (k - 1) * .016, -.1, 1.69 + HZ + (k % 2) * .014), BERRY, sub=1), hat)
for s, sd in SIDES:   # twig arms, a crook at the elbow, three twig fingers
    # pushed into the (wider) middle ball at the shoulder, elbow out in the air
    add(tube_strap('TwigUpper' + sd, [(s * .2, 0, 1.1), (s * .265, -.01, 1.03), (s * .31, 0, .95)], .013, TWIG, seg=5), G['a' + sd])
    add(tube_strap('TwigSnag' + sd, [(s * .255, 0, 1.04), (s * .285, .01, 1.1)], .006, TWIG, seg=4), G['a' + sd])
    add(tube_strap('TwigFore' + sd, [(s * .31, 0, .95), (s * .32, -.01, .84), (s * .315, -.015, .74)], .011, TWIG, seg=5), G['f' + sd])
    for d in (-1, 0, 1):
        add(tube_strap('TwigFinger' + sd, [(s * .315, -.015, .745), (s * (.315 + d * .022), -.02, .69)], .005, TWIG, seg=4), G['f' + sd])

# ======================================================================== the Nutcracker
# A painted wooden soldier: a tall black shako with a gold plate and a red and white plume, a big square white beard
# round a hinged jaw, round rosy painted cheeks, gold frogging across a red tunic, white crossbelts, a black belt, gold
# epaulettes with fringe, and tall black boots with gold tops.
WOODSKIN = mat('NutWood', 0xF2D2B8, .5); NUTRED = mat('NutRed', 0xB8282A, .5); ROSY = mat('NutRosy', 0xE06A6A, .5)
G = groups('nutcracker')
add(cone('ShakoBody', .15, .165, .27, (0, .005, 1.75), BLACKC, verts=20), G['h'])
add(cone('ShakoTop', .168, .168, .02, (0, .005, 1.885), BLACKC, verts=20), G['h'])
add(cone('ShakoBand', .167, .166, .03, (0, .005, 1.86), GOLDC, verts=20), G['h'])
add(cone('ShakoBandLow', .153, .152, .025, (0, .005, 1.63), GOLDC, verts=20), G['h'])
add(box('ShakoVisor', (.2, .09, .012), (0, -.15, 1.63), BLACKC, rot=(-.25, 0, 0), bevel=.005), G['h'])
add(ico('ShakoPlate', .05, (0, -.16, 1.76), GOLDC, sub=1, scale=(1, .3, 1.2)), G['h'])
add(ico('ShakoStar', .02, (0, -.172, 1.76), NUTRED, sub=1, scale=(1, .4, 1)), G['h'])
add(blob('ShakoPlume', [{'co': (0, -.07 + k * .01, 1.91 + k * .035), 'r': .04 - k * .005} for k in range(5)], WHITEC, res=.012, ratio=.5), G['h'])
add(ico('ShakoPompom', .035, (0, -.07, 1.9), NUTRED, sub=2), G['h'])
add(tube_strap('ShakoChin', [(.15, -.03, 1.62), (.13, -.1, 1.42), (0, -.15, 1.36), (-.13, -.1, 1.42), (-.15, -.03, 1.62)], .006, GOLDC, seg=5), G['h'])
add(blob('NutBeard', [{'co': (0, -.07, 1.38), 'r': .12, 'size': (1.25, .75, .9)}, {'co': (0, -.08, 1.3), 'r': .09, 'size': (1.3, .7, .9)},
                      {'co': (.1, -.07, 1.45), 'r': .05}, {'co': (-.1, -.07, 1.45), 'r': .05}], WHITEC, res=.014, ratio=.5), G['h'])
add(box('NutJaw', (.12, .05, .07), (0, -.15, 1.405), WOODSKIN, bevel=.012), G['h'])
add(box('NutJawLine', (.13, .008, .006), (0, -.176, 1.44), INKC), G['h'])
for s in (1, -1):
    add(tube_strap('NutJawHinge', [(s * .066, -.17, 1.44), (s * .066, -.17, 1.38)], .004, INKC, seg=4), G['h'])
    c = face_pt(s * .085, 1.475); add(ico('NutCheek', .03, (c.x, c.y - .001, c.z), ROSY, sub=2, scale=(1, .3, 1)), G['h'])
    b = face_pt(s * .057, 1.59); add(box('NutBrow', (.06, .016, .02), (b.x, b.y - .004, b.z), BLACKC, rot=(0, -s * .2, 0), bevel=.004), G['h'])
add(blob('NutMustache', [{'co': (s * .04, -.16, 1.465), 'r': .03, 'size': (1.6, .6, .6)} for s in (1, -1)], WHITEC, res=.01, ratio=.5), G['h'])
coat = rig['CoatBody']
for k in range(5):   # gold frogging: a bar across the chest with a loop at each end
    z = 1.17 - k * .06; f = front_of(coat, 0, z)
    add(box('NutFrog', (.15 - k * .008, .012, .012), (0, f.y - .002, z), GOLDC, bevel=.004), G['t'])
    for s in (1, -1): add(torus('NutFrogLoop', .014, .004, (s * (.08 - k * .004), f.y - .004, z), GOLDC, rot=(math.pi / 2, 0, 0), seg=8, ring=3), G['t'])
for s in (1, -1):
    add(tube_strap('NutCrossbelt', [(s * .16, -.1, 1.26), (s * .06, -.17, 1.13), (-s * .06, -.18, .99), (-s * .16, -.13, .9)], .016, WHITEC, seg=5), G['t'])
add(hem('NutBelt', coat, .022, BLACKC, z=.92), G['t'])
bf = front_of(coat, 0, .92); add(box('NutBuckle', (.06, .014, .045), (0, bf.y - .016, .92), GOLDC, bevel=.005), G['t'])
add(hem('NutHem', coat, .018, GOLDC), G['t'])
add(torus('NutCollar', .1, .03, (0, 0, 1.33), NUTRED, seg=16, ring=5), G['t'])
for s, sd in SIDES:
    add(blob('Epaulette' + sd, [{'co': (s * .26, 0, 1.24), 'r': .07, 'size': (1.3, 1.2, .45)}], GOLDC, res=.012, ratio=.5), G['a' + sd])
    for k in range(9):
        a = k / 9 * math.pi * 2
        add(tube_strap('EpauletteFringe' + sd, [(s * .26 + math.cos(a) * .085, math.sin(a) * .075, 1.225), (s * .265 + math.cos(a) * .088, math.sin(a) * .077, 1.18)], .005, GOLDC, seg=4), G['a' + sd])
    add(torus('NutCuff' + sd, .05, .016, (s * .275, 0, .76), GOLDC, seg=10, ring=4), G['f' + sd])
    add(cone('NutBootTop' + sd, .072, .068, .2, (s * .1, 0, .23), BLACKC, verts=14), G['s' + sd])
    add(torus('NutBootRim' + sd, .072, .01, (s * .1, 0, .33), GOLDC, seg=14, ring=4), G['s' + sd])
    add(tube_strap('NutStripe' + sd, [(s * .1 + s * .07, 0, .64), (s * .1 + s * .066, 0, .34)], .008, NUTRED, seg=4), G['l' + sd])

# ======================================================================== the Elf
# A workshop elf: a long green stocking cap with a fur band that flops over to one side and ends in a brass bell,
# pointed ears, a tunic hem cut into points in green and red, a wide belt, a fur collar, striped tights, and curly-toed
# felt shoes with a bell on each tip.
ELFGREEN = mat('ElfGreen', 0x2E7D4F, .8); ELFRED = mat('ElfRed', 0xC0392B, .8); ELFEAR = mat('ElfEar', 0xEEBB98, .6); BELLB = mat('ElfBell', 0xE0B040, .25)
G = groups('elf')
cap_pts = [(0, .01, 1.62), (0, .03, 1.74), (.03, .06, 1.84), (.1, .09, 1.9), (.18, .1, 1.88), (.23, .1, 1.8)]
for i in range(len(cap_pts) - 1):
    a, b = Vector(cap_pts[i]), Vector(cap_pts[i + 1]); r0 = .16 * (1 - i / 5.6); r1 = max(.16 * (1 - (i + 1) / 5.6), .012)
    d = b - a; c = cone('ElfCap%d' % i, r0, r1, d.length + .012, tuple((a + b) / 2), ELFGREEN, verts=14); c.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); add(c, G['h'])
add(torus('ElfCapBand', .158, .032, (0, .01, 1.6), WHITEC, seg=18, ring=6), G['h'])
add(ico('ElfCapBell', .03, (.235, .1, 1.77), BELLB, sub=2), G['h'])
add(torus('ElfCapBellSlot', .012, .003, (.235, .1, 1.752), INKC, seg=8, ring=3), G['h'])
for s in (1, -1):
    side = surf(skull, (s, 0, 1.5), (-s, 0, 0))
    ear = cone('ElfEarTip', .04, .004, .13, (side.x + s * .04, .0, 1.56), ELFEAR, verts=8); ear.rotation_euler = (0, s * 1.05, 0); ear.scale = (1, .45, 1); add(ear, G['h'])
coat = rig['CoatBody']
for k in range(14):   # the tunic's pointed hem
    a = k / 14 * 2 * math.pi; r = .2
    add(cone('ElfHemPoint', .05, .004, .1, (math.sin(a) * r * 1.02, -math.cos(a) * r * .78, .64), ELFRED if k % 2 else ELFGREEN, verts=4, rot=(math.pi, 0, -a)), G['t'])
add(hem('ElfBelt', coat, .03, BLACKC, z=.86), G['t'])
bf = front_of(coat, 0, .86); add(box('ElfBuckle', (.075, .016, .06), (0, bf.y - .02, .86), BELLB, bevel=.006), G['t'])
add(box('ElfBuckleHole', (.04, .02, .03), (0, bf.y - .024, .86), BLACKC), G['t'])
add(torus('ElfCollar', .13, .042, (0, 0, 1.3), WHITEC, seg=16, ring=6), G['t'])
for k in range(3):
    f = front_of(coat, 0, 1.15 - k * .08); add(ico('ElfButton', .018, (0, f.y - .004, 1.15 - k * .08), BELLB, sub=1), G['t'])
for s, sd in SIDES:
    for k in range(3): add(torus('ElfStripe' + sd, .066 - k * .002, .012, (s * .1, 0, .58 - k * .1), WHITEC, seg=12, ring=4), G['l' + sd])
    for k in range(2): add(torus('ElfStripeLow' + sd, .06, .012, (s * .1, 0, .3 - k * .1), WHITEC, seg=12, ring=4), G['s' + sd])
    add(blob('ElfShoe' + sd, [{'co': (s * .1, -.04, .055), 'r': .07, 'size': (1, 1.7, .75)}], ELFGREEN, res=.012, ratio=.5), G['s' + sd])
    add(tube_strap('ElfShoeCurl' + sd, [(s * .1, -.13, .06), (s * .1, -.18, .08), (s * .1, -.2, .12), (s * .1, -.18, .15), (s * .1, -.155, .14)], .02, ELFGREEN, seg=6), G['s' + sd])
    add(ico('ElfShoeBell' + sd, .018, (s * .1, -.15, .15), BELLB, sub=2), G['s' + sd])
    add(torus('ElfShoeCuff' + sd, .066, .014, (s * .1, 0, .13), ELFRED, seg=12, ring=4), G['s' + sd])
    add(torus('ElfCuff' + sd, .05, .018, (s * .275, 0, .76), WHITEC, seg=10, ring=4), G['f' + sd])

# ======================================================================== Jack Frost
# A winter spirit: hair of ice shards sweeping up and back, frosted brows, a high collar of icicles, frost-crystal
# patterns spreading over a pale tunic, icicle points hanging from the shoulders and cuffs, and boots tipped with ice.
ICE = mat('FrostIce', 0xBFE6FA, .1); ICED = mat('FrostIceDeep', 0x7CC4EA, .15); FROSTW = mat('FrostWhite', 0xF2FAFF, .4)
G = groups('jackfrost')
rnd = random.Random(11)
add(blob('FrostCap', [{'co': (0, .03, 1.6), 'r': .15, 'size': (1.02, 1.05, .7)}], ICED, res=.016, ratio=.5), G['h'])
for k in range(22):   # shards: up and back, longest at the crown
    a = rnd.uniform(-2.4, 2.4); up = rnd.uniform(.3, 1.0)
    base = Vector((math.sin(a) * .13, .03 + math.cos(a) * .12 * .5 + .05, 1.6 + up * .05))
    dirv = Vector((math.sin(a) * .5, .55 + rnd.random() * .3, up)).normalized(); L = .08 + up * .1 + rnd.random() * .04
    c = cone('FrostShard', .028, .002, L, tuple(base + dirv * L / 2), ICE if k % 3 else ICED, verts=5); c.rotation_euler = dirv.to_track_quat('Z', 'Y').to_euler(); add(c, G['h'])
for s in (1, -1):
    b = face_pt(s * .057, 1.585); add(box('FrostBrow', (.055, .014, .014), (b.x, b.y - .005, b.z), FROSTW, rot=(0, -s * .3, 0), bevel=.004), G['h'])
coat = rig['CoatBody']
for k in range(12):   # the icicle collar, standing up round the neck
    a = k / 12 * 2 * math.pi
    c = cone('FrostCollarSpike', .028, .002, .12 + (k % 2) * .04, (math.sin(a) * .12, -math.cos(a) * .1, 1.36), ICE, verts=5); c.rotation_euler = (math.cos(a) * -.35, math.sin(a) * -.35, 0); add(c, G['t'])
def snowflake(name, at, r, grp, m):
    for k in range(6):
        a = k / 6 * math.pi
        add(box(name, (r * 2, .006, .008), at, m, rot=(0, a, 0)), grp)
        for s in (1, -1):
            tip = Vector(at) + Vector((math.cos(a) * r * .6 * s, 0, math.sin(a) * r * .6 * s))
            add(box(name + 'Twig', (r * .5, .006, .006), tuple(tip), m, rot=(0, a + .7, 0)), grp)
for (x, z, r) in ((0, 1.08, .06), (.11, .9, .04), (-.1, .98, .035), (.06, .76, .035), (-.08, .72, .03)):
    f = front_of(coat, x, z); snowflake('FrostFlake', (x, f.y - .004, z), r, G['t'], FROSTW)
add(hem('FrostHem', coat, .02, ICE), G['t'])
for k in range(16):
    a = k / 16 * 2 * math.pi
    add(cone('FrostHemIcicle', .016, .002, .06 + (k % 3) * .025, (math.sin(a) * .2 * 1.02, -math.cos(a) * .2 * .8, .6), ICE, verts=5, rot=(math.pi, 0, 0)), G['t'])
for s, sd in SIDES:
    for k in range(5):
        a = math.radians(-60 + k * 30)
        add(cone('FrostShoulder' + sd, .014, .002, .07, (s * .27 + math.cos(a) * .05 * s, math.sin(a) * .05, 1.15), ICE, verts=5, rot=(math.pi, 0, 0)), G['a' + sd])
    for k in range(7):
        a = k / 7 * 2 * math.pi
        add(cone('FrostCuff' + sd, .012, .002, .05 + (k % 2) * .03, (s * .275 + math.cos(a) * .05, math.sin(a) * .05, .74), ICE, verts=5, rot=(math.pi, 0, 0)), G['f' + sd])
    add(cone('FrostToe' + sd, .03, .002, .1, (s * .1, -.13, .06), ICE, verts=6, rot=(math.pi / 2 + .25, 0, 0)), G['s' + sd])
    add(torus('FrostBootRim' + sd, .068, .012, (s * .1, 0, .15), ICE, seg=12, ring=4), G['s' + sd])

# ======================================================================== the Toy Maker
# An old toy maker: a leather apron (bib and skirt) with stitched pockets full of tools: a small hammer, a screwdriver,
# a pencil, a folding rule, and a little wooden soldier peeking out. A brass jeweller's loupe on a headband, pushed up.
# Sleeves rolled to the elbow, leather wrist guards.
APRON = mat('ApronLeather', 0x7A4E31, .7); APROND = mat('ApronLeatherD', 0x5A3720, .7); WOODT = mat('ToolWood', 0xC08A55, .7)
STEELT = mat('ToolSteel', 0x9AA2AA, .35); BRASS = mat('ToolBrass', 0xC9A04A, .3); LENSG = mat('LoupeGlass', 0x9FD0E8, .05); PENCIL = mat('PencilYellow', 0xE8B83A, .6)
G = groups('toymaker')
coat = rig['CoatBody']
def on_front(x, z, push=.006): f = front_of(coat, x, z); return Vector((x, f.y - push, z))
bib_pts = [on_front(0, z, .01) for z in (1.2, 1.1, 1.0)]
add(box('ApronBib', (.2, .02, .24), (0, bib_pts[1].y, 1.08), APRON, bevel=.01), G['t'])
sk = on_front(0, .82, .012); add(box('ApronSkirt', (.3, .018, .34), (0, sk.y, .78), APRON, rot=(-.06, 0, 0), bevel=.012), G['t'])
add(hem('ApronTie', coat, .014, APROND, z=.95), G['t'])
for s in (1, -1):
    add(tube_strap('ApronNeck', [(s * .09, -.15, 1.2), (s * .1, -.08, 1.3), (s * .07, .02, 1.34), (0, .07, 1.33)], .01, APROND, seg=5), G['t'])
p = on_front(0, 1.07, .022); add(box('ApronBibPocket', (.14, .012, .08), (0, p.y, 1.04), APROND, bevel=.005), G['t'])
add(tube_strap('ApronPencil', [(-.03, p.y - .002, 1.06), (-.035, p.y - .002, 1.14)], .006, PENCIL, seg=6), G['t'])
add(cone('ApronPencilTip', .006, .001, .015, (-.035, p.y - .002, 1.147), WOODT, verts=6), G['t'])
add(tube_strap('ApronRule', [(.025, p.y - .002, 1.05), (.03, p.y - .002, 1.13)], .008, PENCIL, seg=4), G['t'])
for s in (1, -1):   # the two skirt pockets
    add(box('ApronPocket', (.12, .014, .1), (s * .085, sk.y - .012, .8), APROND, rot=(0, 0, s * .05), bevel=.006), G['t'])
Y = sk.y - .022
add(tube_strap('ApronHammerHandle', [(.08, Y, .82), (.09, Y, .95)], .009, WOODT, seg=6), G['t'])
add(box('ApronHammerHead', (.06, .022, .022), (.09, Y, .96), STEELT, bevel=.004), G['t'])
add(tube_strap('ApronDriver', [(.115, Y, .83), (.12, Y, .91)], .008, ELFRED, seg=6), G['t'])
add(tube_strap('ApronDriverShaft', [(.12, Y, .91), (.122, Y, .95)], .003, STEELT, seg=4), G['t'])
add(cone('SoldierBody', .016, .016, .05, (-.085, Y, .86), NUTRED, verts=8), G['t'])
add(ico('SoldierHead', .015, (-.085, Y, .9), WOODSKIN, sub=1), G['t'])
add(cone('SoldierHat', .014, .012, .03, (-.085, Y, .925), BLACKC, verts=8), G['t'])
add(torus('LoupeBand', .158, .009, (0, .01, 1.6), APROND, seg=16, ring=4), G['h'])
add(torus('LoupeRim', .024, .008, (.055, -.16, 1.635), BRASS, rot=(math.pi / 2 - .5, 0, 0), seg=12, ring=4), G['h'])
add(cone('LoupeTube', .024, .018, .03, (.055, -.175, 1.625), BRASS, verts=12, rot=(math.pi / 2 - .5, 0, 0)), G['h'])
add(cone('LoupeLens', .02, .02, .004, (.055, -.19, 1.615), LENSG, verts=12, rot=(math.pi / 2 - .5, 0, 0)), G['h'])
for s, sd in SIDES:
    add(torus('RolledSleeve' + sd, .052, .022, (s * .275, 0, .93), bpy.data.materials['Coat'], seg=12, ring=5), G['f' + sd])
    add(cone('WristGuard' + sd, .052, .047, .07, (s * .275, 0, .77), APROND, verts=12), G['f' + sd])
    add(torus('WristStrap' + sd, .052, .006, (s * .275, 0, .775), BRASS, seg=12, ring=3), G['f' + sd])

# ======================================================================== the Hiker
# A thru-hiker under a tall framed pack: a rolled sleeping mat strapped on top, a tent bag below, side pockets with a
# water bottle, an enamel mug and a carabiner hanging off a strap, an ice axe tucked behind, a padded hip belt and chest
# strap; and red gaiters strapped over the boots.
PACKO = mat('HikePack', 0x3F6B8C, .8); PACKD = mat('HikePackD', 0x2C4A63, .8); MATR = mat('HikeMat', 0xE8B83A, .8); GAIT = mat('HikeGaiter', 0xB8322A, .8)
ENAMEL = mat('Enamel', 0xEDE6D6, .4); BOTTLE = mat('HikeBottle', 0x6E8B5B, .5)
G = groups('hiker')
add(box('HikePackBody', (.34, .2, .56), (0, .25, 1.1), PACKO, bevel=.05), G['t'])
add(box('HikePackLid', (.33, .21, .1), (0, .26, 1.4), PACKD, rot=(.08, 0, 0), bevel=.04), G['t'])
add(box('HikePackPocket', (.24, .06, .2), (0, .37, 1.02), PACKD, bevel=.03), G['t'])
add(tube_strap('HikeMatRoll', [(-.24, .27, 1.5), (.24, .27, 1.5)], .065, MATR, seg=10), G['t'])
for s in (1, -1):
    add(torus('HikeMatStrap', .07, .007, (s * .12, .27, 1.5), BLACKC, rot=(0, math.pi / 2, 0), seg=10, ring=3), G['t'])
    add(tube_strap('HikeFrame', [(s * .15, .16, .82), (s * .16, .16, 1.42), (s * .14, .2, 1.48)], .008, STEELT, seg=5), G['t'])
    add(tube_strap('HikeShoulder', [(s * .12, .14, 1.27), (s * .13, .0, 1.32), (s * .15, -.15, 1.2), (s * .14, -.16, 1.02), (s * .15, .1, .92)], .016, PACKD, seg=6), G['t'])
add(tube_strap('HikeTentBag', [(-.2, .24, .79), (.2, .24, .79)], .06, mat('HikeTent', 0x6E8B5B, .8), seg=10), G['t'])
add(hem('HikeHipBelt', rig['CoatBody'], .03, PACKD, z=.88), G['t'])
add(box('HikeHipBuckle', (.05, .016, .03), (0, -.21, .88), BLACKC, bevel=.004), G['t'])
add(box('HikeChestStrap', (.24, .01, .018), (0, -.175, 1.13), BLACKC), G['t'])
add(cone('HikeBottle', .035, .035, .16, (.2, .3, 1.0), BOTTLE, verts=10), G['t'])
add(cone('HikeBottleCap', .022, .022, .03, (.2, .3, 1.095), BLACKC, verts=10), G['t'])
add(torus('HikeCarabiner', .02, .004, (-.17, .14, .97), STEELT, rot=(0, math.pi / 2, 0), seg=10, ring=3), G['t'])
add(cone('HikeMug', .03, .028, .045, (-.18, .14, .925), ENAMEL, verts=12), G['t'])
add(torus('HikeMugRim', .03, .004, (-.18, .14, .948), PACKD, seg=12, ring=3), G['t'])
add(torus('HikeMugHandle', .014, .004, (-.18, .17, .925), ENAMEL, rot=(0, math.pi / 2, 0), seg=8, ring=3), G['t'])
add(tube_strap('HikeAxeShaft', [(-.1, .38, .85), (-.12, .38, 1.38)], .01, BLACKC, seg=6), G['t'])
add(box('HikeAxeHead', (.16, .015, .025), (-.12, .38, 1.4), STEELT, rot=(0, .15, 0), bevel=.004), G['t'])
add(cone('HikeAxePick', .014, .002, .07, (-.19, .38, 1.38), STEELT, verts=5, rot=(0, -1.9, 0)), G['t'])
for s, sd in SIDES:
    add(cone('HikeGaiter' + sd, .072, .066, .2, (s * .1, -.005, .22), GAIT, verts=14), G['s' + sd])
    add(torus('HikeGaiterTop' + sd, .066, .01, (s * .1, -.005, .32), BLACKC, seg=14, ring=4), G['s' + sd])
    add(box('HikeGaiterStrap' + sd, (.16, .015, .012), (s * .1, -.02, .03), BLACKC, rot=(.3, 0, 0)), G['s' + sd])

# ======================================================================== the Mailman
# A mail carrier in a peaked postal cap with a brass post-horn badge, a big crossbody mail satchel on the hip (a brass
# buckle, a horn badge stamped on the flap, letters and a parcel peeking out), a strap across the chest, brass buttons,
# red piping down the front, and an embroidered horn patch on the shoulder.
POSTBLUE = mat('PostBlue', 0x22355E, .7); POSTRED = mat('PostRed', 0xB8322A, .7); SATCH = mat('MailSatchel', 0x7A4E31, .7); LETTER = mat('Letter', 0xF4EEE2, .9)
G = groups('mailman')
add(cone('PostCapCrown', .175, .16, .08, (0, .01, 1.69), POSTBLUE, verts=18), G['h'])
add(cone('PostCapTop', .178, .178, .015, (0, .01, 1.735), POSTBLUE, verts=18), G['h'])
add(cone('PostCapBand', .162, .16, .035, (0, .01, 1.635), BLACKC, verts=18), G['h'])
add(torus('PostCapPiping', .177, .005, (0, .01, 1.728), POSTRED, seg=18, ring=3), G['h'])
add(box('PostCapPeak', (.2, .11, .012), (0, -.16, 1.625), BLACKC, rot=(-.2, 0, 0), bevel=.005), G['h'])
add(torus('PostHorn', .022, .006, (0, -.17, 1.68), GOLDC, rot=(math.pi / 2, 0, 0), seg=10, ring=3), G['h'])
add(cone('PostHornBell', .012, .004, .03, (.025, -.172, 1.69), GOLDC, verts=8, rot=(0, -1.2, 0)), G['h'])
add(tube_strap('PostStrap', [(.16, -.12, 1.28), (.05, -.18, 1.12), (-.1, -.18, .96), (-.2, -.08, .86), (-.2, .05, .86), (-.1, .17, 1.05), (.1, .15, 1.27)], .016, SATCH, seg=5), G['t'])
add(box('MailBag', (.28, .1, .22), (-.22, -.07, .78), SATCH, rot=(0, 0, .12), bevel=.03), G['t'])
add(box('MailBagFlap', (.285, .03, .12), (-.22, -.125, .83), mat('MailSatchelD', 0x5A3720, .7), rot=(0, 0, .12), bevel=.02), G['t'])
add(box('MailBagBuckle', (.035, .01, .03), (-.22, -.143, .79), GOLDC, rot=(0, 0, .12), bevel=.004), G['t'])
add(torus('MailBagHorn', .02, .005, (-.17, -.143, .845), GOLDC, rot=(math.pi / 2, 0, 0), seg=10, ring=3), G['t'])
for k in range(4):
    add(box('MailLetter', (.12, .006, .08), (-.27 + k * .03, -.06 + k * .008, .92 + (k % 2) * .015), LETTER if k != 2 else POSTRED, rot=(0, .1 * (k - 1.5), .12)), G['t'])
add(box('MailParcel', (.08, .05, .06), (-.13, -.04, .92), mat('ParcelPaper', 0xC9A06A, .9), rot=(0, 0, .2), bevel=.006), G['t'])
add(box('MailParcelString', (.082, .052, .006), (-.13, -.04, .925), LETTER, rot=(0, 0, .2)), G['t'])
coat = rig['CoatBody']
add(tube_strap('PostPiping', [tuple(front_of(coat, .03, z) + Vector((0, -.004, 0))) for z in (1.24, 1.1, .96, .82, .7)], .005, POSTRED, seg=4), G['t'])
for k in range(4):
    f = front_of(coat, .055, 1.18 - k * .1); add(ico('PostButton', .015, (.055, f.y - .006, 1.18 - k * .1), GOLDC, sub=1), G['t'])
add(ico('PostPatch', .03, (.3, -.04, 1.13), POSTRED, sub=2, scale=(.5, 1, 1)), G['aL'])
add(torus('PostPatchHorn', .014, .004, (.317, -.04, 1.13), GOLDC, rot=(0, math.pi / 2, 0), seg=8, ring=3), G['aL'])

# ======================================================================== the Yeti
# A real yeti: shaggy white fur over everything, in tufts that hang and overlap; a blue-grey leathery face with a
# heavy brow, small dark eyes, a flat nose, a wide mouth with two little fangs, short curled horns; long fur arms ending
# in big grey hands with black claws; thick legs on wide grey feet with clawed toes.
FUR = mat('YetiFur', 0xEEF2F6, 1.0); FURD = mat('YetiFurShade', 0xC8D2DE, 1.0); YSKIN = mat('YetiSkin', 0x7C8A9E, .7)
HORN = mat('YetiHorn', 0xD8CBB0, .6); CLAW = mat('YetiClaw', 0x1E1A1A, .4); FANG = mat('YetiFang', 0xF6F0E4, .4)
G = groups('yeti')
rnd = random.Random(21)
def shaggy(name, core, grp, n, spread, zr, m=FUR, tuft=.05):
    """A body part: the core blob, plus tufts of fur hanging off it all round, so the outline is ragged."""
    els = list(core)
    c0 = Vector(core[0]['co'])
    for k in range(n):
        a = rnd.uniform(0, 2 * math.pi); z = rnd.uniform(zr[0], zr[1])
        els.append({'co': (c0.x + math.cos(a) * spread[0], c0.y + math.sin(a) * spread[1], z), 'r': tuft * rnd.uniform(.55, .85), 'size': (.8, .8, 2.4)})
    o = blob(name, els, m, res=.022, ratio=.5)
    paint(o, [(FURD, lambda c, n_: n_.z < -.5)])
    return add(o, grp)
shaggy('YetiBody', [{'co': (0, 0, 1.0), 'r': .25, 'size': (1, .85, 1.25)}, {'co': (0, 0, .72), 'r': .23, 'size': (1, .9, .7)}, {'co': (.19, 0, 1.18), 'r': .1}, {'co': (-.19, 0, 1.18), 'r': .1}], G['t'], 46, (.235, .19), (.6, 1.22), tuft=.04)
shaggy('YetiMane', [{'co': (0, .05, 1.29), 'r': .17, 'size': (1.35, 1.1, .62)}], G['t'], 26, (.2, .17), (1.16, 1.36), tuft=.042)
add(blob('YetiChest', [{'co': (0, -.16, 1.02), 'r': .13, 'size': (1, .4, 1.3)}], FURD, res=.018, ratio=.5), G['t'])
# the head sits low between the shoulders, sunk into a thick ruff of fur, so there is no neck to see
yh = shaggy('YetiHead', [{'co': (0, .02, 1.43), 'r': .17, 'size': (1, .95, 1.05)}], G['h'], 16, (.15, .13), (1.38, 1.58), tuft=.045)
add(blob('YetiFace', [{'co': (0, -.1, 1.4), 'r': .11, 'size': (1.05, .55, 1)}, {'co': (0, -.14, 1.36), 'r': .06, 'size': (1.3, .7, .7)}], YSKIN, res=.012, ratio=.5), G['h'])
add(blob('YetiBrow', [{'co': (s * .045, -.15, 1.46), 'r': .035, 'size': (1.5, .8, .6)} for s in (1, -1)], FUR, res=.01, ratio=.5), G['h'])
for s in (1, -1):
    add(ico('YetiEye', .014, (s * .042, -.16, 1.435), CLAW, sub=1), G['h'])
    add(ico('YetiEyeGlint', .004, (s * .038, -.172, 1.44), FANG, sub=1), G['h'])
    add(ico('YetiFangTip', .008, (s * .03, -.185, 1.325), FANG, sub=1, scale=(.8, .8, 1.6)), G['h'])
    add(tube_strap('YetiHorn' + ('L' if s > 0 else 'R'), [(s * .12, .02, 1.54), (s * .17, .0, 1.6), (s * .2, -.03, 1.59), (s * .21, -.05, 1.55)], .022, HORN, seg=7), G['h'])
add(ico('YetiNose', .028, (0, -.18, 1.39), mat('YetiNose', 0x3A3F4A, .5), sub=1, scale=(1.3, .7, .8)), G['h'])
add(box('YetiMouth', (.09, .01, .012), (0, -.186, 1.34), CLAW, bevel=.004), G['h'])
for s, sd in SIDES:
    shaggy('YetiUpperArm' + sd, [{'co': (s * .3, 0, 1.08), 'r': .1, 'size': (1, 1, 1.6)}], G['a' + sd], 9, (.08, .08), (.95, 1.2))
    shaggy('YetiForearm' + sd, [{'co': (s * .3, 0, .82), 'r': .09, 'size': (1, 1, 1.5)}], G['f' + sd], 8, (.08, .08), (.72, .9))
    add(blob('YetiHand' + sd, [{'co': (s * .3, -.01, .66), 'r': .065, 'size': (1, 1.2, 1.1)}, {'co': (s * .27, -.05, .68), 'r': .025}], YSKIN, res=.012, ratio=.5), G['f' + sd])
    for k in range(4):
        add(cone('YetiClaw' + sd, .009, .001, .035, (s * (.28 + k * .013), -.06, .6), CLAW, verts=5, rot=(math.pi + .4, 0, 0)), G['f' + sd])
    shaggy('YetiThigh' + sd, [{'co': (s * .11, 0, .5), 'r': .12, 'size': (1, 1, 1.5)}], G['l' + sd], 8, (.1, .1), (.38, .6))
    shaggy('YetiShin' + sd, [{'co': (s * .11, 0, .22), 'r': .1, 'size': (1, 1, 1.4)}], G['s' + sd], 8, (.09, .09), (.1, .32))
    add(blob('YetiFoot' + sd, [{'co': (s * .11, -.05, .045), 'r': .09, 'size': (1.15, 1.7, .55)}], YSKIN, res=.014, ratio=.5), G['s' + sd])
    for k in range(4):
        add(cone('YetiToeClaw' + sd, .011, .001, .04, (s * (.07 + k * .027), -.2, .03), CLAW, verts=5, rot=(math.pi / 2 + .2, 0, 0)), G['s' + sd])

# ======================================================================== the Fisherman
# An old ice fisherman in yellow oilskins: a sou'wester with its long back brim and a chin tie, a cream roll-neck
# sweater showing at the collar, toggles down the coat, a wicker creel on a strap at the hip with a fish tail poking
# out, a pipe, and rubber waders turned down at the top.
OIL = mat('Oilskin', 0xE8B83A, .35); OILD = mat('OilskinD', 0xB88A22, .4); KNIT = mat('KnitCream', 0xEDE3CC, .95)
CREEL = mat('Creel', 0xB88A55, .9); CREELD = mat('CreelD', 0x8E6236, .9); FISHC = mat('CreelFish', 0x7C8A6E, .4); PIPE = mat('PipeWood', 0x5A3A22, .6)
G = groups('fisherman')
sw = blob('SouWester', [{'co': (0, .01, 1.62), 'r': .165, 'size': (1.04, 1.04, .65)}], OIL, res=.016, ratio=.5); add(sw, G['h'])
vs, fs, NA = [], [], 24   # the brim: narrow at the front, long down the back to shed the rain
for i in range(NA):
    a = i / NA * 2 * math.pi; w = .1 + .08 * (1 + math.cos(a)) / 2
    for r, dz in ((.16, 0), (.16 + w, -.03 - .06 * (1 + math.cos(a)) / 2)):
        vs.append((math.sin(a) * r, math.cos(a) * r, 1.6 + dz))
for i in range(NA):
    j = (i + 1) % NA; fs.append((i * 2, j * 2, j * 2 + 1, i * 2 + 1))
me = bpy.data.meshes.new('SouWesterBrim'); me.from_pydata(vs, [], fs); me.update()
brim = bpy.data.objects.new('SouWesterBrim', me); coll().objects.link(brim); brim.data.materials.append(OIL)
sm = brim.modifiers.new('solid', 'SOLIDIFY'); sm.thickness = .01; select_only(brim); bpy.ops.object.modifier_apply(modifier=sm.name); add(brim, G['h'])
add(torus('SouWesterSeam', .165, .006, (0, .01, 1.63), OILD, seg=18, ring=3), G['h'])
for s in (1, -1): add(tube_strap('SouWesterTie', [(s * .15, 0, 1.58), (s * .12, -.06, 1.42), (s * .04, -.12, 1.36)], .005, OILD, seg=4), G['h'])
add(tube_strap('PipeStem', [(.03, -.17, 1.445), (.07, -.22, 1.43)], .006, PIPE, seg=6), G['h'])
add(cone('PipeBowl', .018, .015, .04, (.08, -.225, 1.45), PIPE, verts=10), G['h'])
add(torus('KnitNeck', .095, .04, (0, 0, 1.32), KNIT, seg=16, ring=6), G['t'])
coat = rig['CoatBody']
for k in range(4):
    z = 1.17 - k * .11; f = front_of(coat, 0, z)
    add(cone('OilToggle', .008, .008, .045, (.02, f.y - .006, z), PIPE, verts=6, rot=(0, math.pi / 2, 0)), G['t'])
    add(box('OilToggleLoop', (.03, .006, .006), (-.01, f.y - .004, z), OILD), G['t'])
add(tube_strap('CreelStrap', [(-.16, -.12, 1.28), (-.03, -.18, 1.1), (.12, -.17, .94), (.22, -.05, .86)], .012, OILD, seg=5), G['t'])
add(box('CreelBody', (.18, .12, .15), (.25, 0, .8), CREEL, bevel=.025), G['t'])
for k in range(4): add(box('CreelWeave', (.182, .122, .008), (.25, 0, .74 + k * .035), CREELD), G['t'])
add(box('CreelLid', (.17, .11, .02), (.25, 0, .885), CREELD, rot=(0, -.12, 0), bevel=.008), G['t'])
add(cone('CreelFishTail', .03, .002, .05, (.31, -.02, .9), FISHC, verts=4, rot=(0, -.8, 0)), G['t'])
for s, sd in SIDES:
    add(torus('WaderTop' + sd, .08, .022, (s * .1, 0, .6), BLACKC, seg=14, ring=5), G['l' + sd])
    add(tube_strap('WaderSeam' + sd, [(s * .1 + s * .072, 0, .58), (s * .1 + s * .062, 0, .36)], .005, BLACKC, seg=4), G['l' + sd])

# ======================================================================== the Musician
# A travelling accordionist: a red piano accordion strapped to his chest (pearl and ebony keys on the treble end, a
# chrome grille and bass buttons on the other, black bellows with pale ribs between), a green felt hat with a band and
# a pheasant feather, curls showing under the brim, and a few sheets of music poking out of his coat pocket.
ACCR = mat('AccordionRed', 0xB8282A, .3); ACCB = mat('AccordionBellows', 0x1E1A1E, .6); PEARL = mat('AccordionPearl', 0xF4EEE2, .25)
CHROME = mat('Chrome', 0xC8CED4, .2); FELT = mat('FeltGreen', 0x3E5A3E, .95); FELTD = mat('FeltBand', 0x2A211C, .8); FEATH = mat('Feather', 0xB86A3C, .8)
FEATHD = mat('FeatherBar', 0x3A2416, .8); SHEET = mat('SheetMusic', 0xF4E8D4, .9)
G = groups('musician')
coat = rig['CoatBody']
f = front_of(coat, 0, 1.0); cy = f.y - .085
for s, sd in ((-1, 'Keys'), (1, 'Bass')):   # the two ends; the treble keys are on the player's right (-x)
    add(box('Accordion' + sd, (.075, .15, .31), (s * .15, cy, 1.0), ACCR, bevel=.012), G['t'])
    add(box('AccordionTrim' + sd, (.08, .155, .012), (s * .15, cy, 1.15), CHROME, bevel=.003), G['t'])
    add(box('AccordionTrimLow' + sd, (.08, .155, .012), (s * .15, cy, .85), CHROME, bevel=.003), G['t'])
add(box('AccordionKeybed', (.05, .012, .27), (-.15, cy - .078, 1.0), FELTD), G['t'])
for k in range(10):   # pearl keys, with ebony sharps between in twos and threes
    add(box('AccordionKey', (.044, .01, .023), (-.152, cy - .084, .885 + k * .026), PEARL, bevel=.002), G['t'])
    if k % 7 not in (2, 6) and k < 9: add(box('AccordionSharp', (.026, .012, .012), (-.162, cy - .09, .898 + k * .026), FELTD, bevel=.002), G['t'])
add(box('AccordionGrille', (.06, .01, .2), (.15, cy - .078, 1.0), CHROME, bevel=.004), G['t'])
for k in range(6): add(box('AccordionSlot', (.04, .012, .008), (.15, cy - .082, .925 + k * .03), FELTD), G['t'])
add(ico('AccordionJewel', .012, (.15, cy - .086, 1.12), mat('AccordionJewel', 0x3F7FBF, .1), sub=1, scale=(1, .5, 1)), G['t'])
for j in range(4):
    for k in range(3): add(ico('AccordionBassButton', .008, (.19, cy - .04 + k * .035, .9 + j * .06), PEARL, sub=1, scale=(.5, 1, 1)), G['t'])
for k in range(9):   # the bellows: dark folds with pale ribs between
    xx = -.105 + k * .0262
    add(box('AccordionFold', (.02, .14 - (k % 2) * .012, .29 - (k % 2) * .012), (xx, cy, 1.0), ACCB), G['t'])
    if k < 8: add(box('AccordionRib', (.004, .143, .293), (xx + .013, cy, 1.0), PEARL), G['t'])
for s in (1, -1):   # shoulder straps, over the shoulders and down the back
    add(tube_strap('AccordionStrap', [(s * .14, cy + .02, 1.15), (s * .13, -.12, 1.27), (s * .12, .0, 1.33), (s * .13, .14, 1.24), (s * .15, .17, 1.02)], .013, FELTD, seg=5), G['t'])
add(box('AccordionStrapBack', (.3, .01, .025), (0, .18, 1.05), FELTD), G['t'])
add(blob('FeltCrown', [{'co': (0, .01, 1.665), 'r': .155, 'size': (1, 1.06, .62)}, {'co': (0, .01, 1.72), 'r': .1, 'size': (1.1, 1.2, .5)}], FELT, res=.014, ratio=.5), G['h'])
add(box('FeltDent', (.012, .16, .02), (0, .01, 1.755), FELTD), G['h'])
brim = cone('FeltBrim', .23, .23, .012, (0, .01, 1.615), FELT, verts=24); brim.scale = (1, 1.08, 1); brim.rotation_euler = (-.08, 0, 0); add(brim, G['h'])
add(torus('FeltBand', .157, .014, (0, .01, 1.64), FELTD, seg=20, ring=4), G['h'])
add(tube_strap('FeatherQuill', [(.15, .04, 1.64), (.17, .08, 1.72), (.18, .13, 1.8)], .003, FEATHD, seg=4), G['h'])
add(blob('Feather', [{'co': (.155 + k * .009, .05 + k * .03, 1.67 + k * .05), 'r': .02 - k * .003, 'size': (.5, 1, 1.6)} for k in range(4)], FEATH, res=.008, ratio=.5), G['h'])
for k in range(3): add(box('FeatherBar', (.006, .025, .006), (.162 + k * .009, .065 + k * .03, 1.69 + k * .05), FEATHD), G['h'])
HAIRM = bpy.data.materials['Hair']   # the role material, so the curls take the musician's own hair colour
add(blob('MusicianCurls', [{'co': (math.sin(a) * .15, math.cos(a) * .13 + .02, 1.55 - abs(math.cos(a)) * .02), 'r': .045} for a in [k * .45 - 1.6 for k in range(8)] if math.cos(a) > -.2], HAIRM, res=.01, ratio=.5), G['h'])
p = front_of(coat, -.11, .82)
for k in range(3): add(box('SheetMusic', (.09, .004, .12), (-.11 + k * .012, p.y - .004 - k * .003, .9 + k * .01), SHEET, rot=(0, .1 - k * .1, 0)), G['t'])
for k in range(4): add(box('SheetStave', (.07, .005, .002), (-.1, p.y - .012, .93 + k * .012), FELTD), G['t'])

# ======================================================================== the Doctor
# The valley doctor in a long white coat: wide lapels, a stethoscope round her neck (black tubing, chrome earpieces,
# the chest piece hanging), a round head mirror on a band pushed up on her forehead, a breast pocket with two pens and
# a little torch, and a name badge with a red cross.
DOCSH = mat('DocCoatShade', 0xD8D8D0, .8); TUBE = mat('StethTube', 0x1E1A1E, .5); PENB = mat('PenBlue', 0x2F4A8C, .4); PENR = mat('PenRed', 0xB8282A, .4)
CROSS = mat('RedCross', 0xC0282A, .5); BADGE = mat('Badge', 0xF4F4F0, .5); MIRROR = mat('HeadMirror', 0xE6ECF2, .08)
G = groups('doctor')
coat = rig['CoatBody']
for s in (1, -1):   # lapels, folded back from the collar to the top button
    a = on_front(s * .07, 1.2, .012); b = on_front(s * .035, 1.02, .012)
    add(tube_strap('DocLapel', [(s * .1, a.y + .01, 1.28), (s * .08, a.y, 1.18), (s * .045, b.y, 1.06), (s * .025, b.y, 1.0)], .022, DOCSH, seg=4), G['t'])
for k in range(3):
    p = on_front(0, 1.0 - k * .1, .008); add(ico('DocButton', .012, (0, p.y, 1.0 - k * .1), DOCSH, sub=1, scale=(1, .5, 1)), G['t'])
for s in (1, -1): p = on_front(s * .1, .8, .01); add(box('DocPocket', (.1, .01, .09), (s * .1, p.y, .78), DOCSH, bevel=.004), G['t'])
bp = on_front(.09, 1.08, .012); add(box('DocBreastPocket', (.08, .01, .07), (.09, bp.y, 1.06), DOCSH, bevel=.004), G['t'])
for k, (dx, m) in enumerate(((-.02, PENB), (.0, PENR), (.022, CHROME))):
    add(tube_strap('DocPen', [(.09 + dx, bp.y - .004, 1.06), (.09 + dx, bp.y - .004, 1.125 - k * .006)], .006, m, seg=6), G['t'])
    add(box('DocPenClip', (.003, .004, .03), (.09 + dx, bp.y - .011, 1.1), CHROME), G['t'])
bd = on_front(-.1, 1.08, .012); add(box('DocBadge', (.06, .006, .04), (-.1, bd.y, 1.08), BADGE, bevel=.003), G['t'])
add(box('DocCrossV', (.008, .004, .026), (-.118, bd.y - .004, 1.08), CROSS), G['t']); add(box('DocCrossH', (.026, .004, .008), (-.118, bd.y - .004, 1.08), CROSS), G['t'])
for k in range(2): add(box('DocBadgeLine', (.026, .004, .003), (-.09, bd.y - .004, 1.087 - k * .012), TUBE), G['t'])
# the stethoscope: draped round the neck, both ends hanging down the front
add(tube_strap('StethNeck', [(.1, -.12, 1.2), (.12, -.04, 1.32), (.07, .07, 1.36), (-.07, .07, 1.36), (-.12, -.04, 1.32), (-.1, -.12, 1.2)], .008, TUBE, seg=6), G['t'])
c1 = on_front(.075, 1.02, .02); c2 = on_front(-.07, 1.0, .022)
add(tube_strap('StethLeft', [(.1, -.12, 1.2), (.085, c1.y + .01, 1.1), (.075, c1.y, 1.04)], .008, TUBE, seg=6), G['t'])
add(tube_strap('StethRight', [(-.1, -.12, 1.2), (-.08, c2.y + .01, 1.08), (-.07, c2.y, 1.02)], .008, TUBE, seg=6), G['t'])
for s in (1, -1): add(tube_strap('StethEarTube', [(.075, c1.y, 1.04), (.075 + s * .025, c1.y - .005, .99), (.075 + s * .03, c1.y - .01, .96)], .004, CHROME, seg=5), G['t'])
for s in (1, -1): add(ico('StethEarTip', .008, (.075 + s * .03, c1.y - .012, .955), TUBE, sub=1), G['t'])
add(cone('StethChest', .025, .025, .012, (-.07, c2.y - .006, .99), CHROME, verts=16, rot=(math.pi / 2, 0, 0)), G['t'])
add(cone('StethDiaphragm', .021, .021, .004, (-.07, c2.y - .013, .99), mat('StethDisc', 0xE8E8E0, .3), verts=16, rot=(math.pi / 2, 0, 0)), G['t'])
add(cone('StethStem', .006, .006, .02, (-.07, c2.y - .004, 1.008), CHROME, verts=8), G['t'])
# the head mirror: a band round the forehead, the mirror tipped up on a little ball joint
add(torus('MirrorBand', .156, .008, (0, .0, 1.6), TUBE, rot=(-.12, 0, 0), seg=18, ring=4), G['h'])
add(ico('MirrorJoint', .01, (0, -.165, 1.62), CHROME, sub=1), G['h'])
add(cone('MirrorDisc', .045, .045, .006, (0, -.18, 1.66), MIRROR, verts=20, rot=(math.pi / 2 - .6, 0, 0)), G['h'])
add(torus('MirrorRim', .045, .004, (0, -.18, 1.66), CHROME, rot=(math.pi / 2 - .6, 0, 0), seg=20, ring=3), G['h'])
add(cone('MirrorHole', .008, .008, .008, (0, -.181, 1.661), TUBE, verts=10, rot=(math.pi / 2 - .6, 0, 0)), G['h'])

# ======================================================================== the Chef
# A proper chef: a tall pleated toque, a double-breasted white jacket with two rows of cloth knot buttons and a mandarin
# collar, a red neckerchief knotted at the throat, a long striped apron tied at the waist with a folded towel tucked
# in at the hip, and a wooden spoon and a whisk in the apron pocket.
TOQ = mat('ChefWhite', 0xF8F6F0, .85); TOQD = mat('ChefWhiteShade', 0xDCD8CE, .85); KERCH = mat('ChefKerchief', 0xC0282A, .8)
APW = mat('ChefApron', 0xF0EEE6, .9); APS = mat('ChefApronStripe', 0x2F4A6B, .9); SPOON = mat('SpoonWood', 0xC08A55, .7)
G = groups('chef')
coat = rig['CoatBody']
add(cone('ToqueBand', .158, .16, .06, (0, .0, 1.63), TOQ, verts=24), G['h'])
add(cone('ToqueBody', .16, .175, .2, (0, .0, 1.76), TOQ, verts=24), G['h'])
for k in range(16):   # pleats down the tall part
    a = k / 16 * 2 * math.pi
    add(tube_strap('ToquePleat', [(math.cos(a) * .162, math.sin(a) * .162, 1.665), (math.cos(a) * .176, math.sin(a) * .176, 1.85)], .006, TOQD, seg=4), G['h'])
add(blob('ToquePuff', [{'co': (0, 0, 1.87), 'r': .19, 'size': (1, 1, .42)}, {'co': (.05, .03, 1.9), 'r': .1, 'size': (1, 1, .5)}, {'co': (-.06, -.02, 1.89), 'r': .1, 'size': (1, 1, .5)}], TOQ, res=.014, ratio=.5), G['h'])
add(torus('ChefCollar', .088, .03, (0, .0, 1.29), TOQ, seg=18, ring=5), G['t'])
add(torus('ChefKerchief', .078, .034, (0, .0, 1.335), KERCH, seg=18, ring=5), G['t'])
k0 = on_front(0, 1.26, .03)
add(ico('ChefKerchiefKnot', .025, (0, k0.y, 1.3), KERCH, sub=1, scale=(1.2, .7, 1)), G['t'])
for s in (1, -1): add(cone('ChefKerchiefTail', .03, .006, .07, (s * .018, k0.y - .004, 1.25), KERCH, verts=4, rot=(.1, s * .3, 0)), G['t'])
for s in (1, -1):   # two rows of knotted cloth buttons
    for k in range(4):
        z = 1.17 - k * .075; p = on_front(s * .06, z, .006); add(ico('ChefButton', .011, (s * .06, p.y, z), TOQD, sub=1, scale=(1, .6, 1)), G['t'])
edge = [on_front(.1, z, .004) for z in (1.24, 1.1, .96)]
add(tube_strap('ChefJacketEdge', [(.1, e.y, e.z) for e in edge], .004, TOQD, seg=4), G['t'])
add(hem('ChefApronString', coat, .012, APS, z=.93), G['t'])
sk = on_front(0, .8, .014)
add(box('ChefApron', (.32, .016, .3), (0, sk.y, .77), APW, rot=(-.05, 0, 0), bevel=.01), G['t'])
for k in range(5): add(box('ChefApronStripe', (.004, .018, .29), (-.12 + k * .06, sk.y - .002, .77), APS, rot=(-.05, 0, 0)), G['t'])
add(box('ChefApronPocket', (.13, .014, .08), (.06, sk.y - .012, .82), APW, rot=(-.05, 0, 0), bevel=.004), G['t'])
Y = sk.y - .022
add(tube_strap('ChefSpoon', [(.03, Y, .8), (.04, Y, .96)], .006, SPOON, seg=6), G['t'])
add(blob('ChefSpoonBowl', [{'co': (.041, Y, .975), 'r': .018, 'size': (1, .5, 1.4)}], SPOON, res=.006, ratio=.5), G['t'])
add(tube_strap('ChefWhiskHandle', [(.09, Y, .8), (.092, Y, .9)], .007, CHROME, seg=6), G['t'])
for k in range(4):
    a = k / 4 * math.pi
    add(tube_strap('ChefWhiskWire', [(.092, Y, .9), (.092 + math.cos(a) * .018, Y + math.sin(a) * .006, .94), (.092, Y, .975)], .0025, CHROME, seg=4), G['t'])
add(box('ChefTowel', (.07, .02, .16), (-.17, sk.y + .03, .82), mat('ChefTowel', 0xF4E8D4, .95), rot=(0, .15, -.4), bevel=.008), G['t'])
for k in range(2): add(box('ChefTowelStripe', (.072, .022, .01), (-.17, sk.y + .03, .78 + k * .05), APS, rot=(0, .15, -.4)), G['t'])
for s, sd in SIDES:
    add(torus('ChefCuff' + sd, .052, .018, (s * .275, 0, .8), TOQ, seg=12, ring=4), G['f' + sd])

# ======================================================================== three regular residents (not special visitors)
# They wear the base coat in their own role colour (the game recolours Coat/CoatDark/Pants/Mitt per character) and these
# costume groups on top, brought up to the knight's level of detail.
COATM, COATDM, PANTM, TRIMM = (bpy.data.materials[n] for n in ('Coat', 'CoatDark', 'Pants', 'Trim'))
coat = rig['CoatBody']
def on_front(x, z, push=.006): f = front_of(coat, x, z); return Vector((x, f.y - push, z))
def back_of(x, z): return surf(coat, (x, 1, z), (0, -1, 0))

# ---------------------------------------------------------------- the Detective (Inspector Moss)
# A belted, double-breasted trench coat: the skirt hangs to the knee in two panels that ride on the thighs (so it swings
# with each step and folds when he sits), wide storm lapels and a turned-up collar, epaulettes, a gun flap on the right
# shoulder, cuff straps with buckles, two rows of horn buttons. A brown fedora with a pinched crown and a band, a briar
# pipe in the corner of the mouth, and a brass magnifying glass on a cord, tucked in the breast pocket.
FEDORA = mat('Fedora', 0x4A3A2E, .8); FEDBAND = mat('FedoraBand', 0x1E1A18, .6); HORN = mat('HornButton', 0x3A2A1E, .4)
BRIAR = mat('Briar', 0x5A3420, .5); LENSM = mat('MagnifierGlass', 0xBFE0F0, .05)
G = groups('detective')
add(cone('FedoraCrown', .152, .132, .15, (0, .01, 1.7), FEDORA, verts=18), G['h'])
add(blob('FedoraTop', [{'co': (-.045, .01, 1.775), 'r': .07, 'size': (1, 1.6, .4)}, {'co': (.045, .01, 1.775), 'r': .07, 'size': (1, 1.6, .4)}], FEDORA, res=.01, ratio=.5), G['h'])
fb = cone('FedoraBrim', .27, .27, .012, (0, .02, 1.63), FEDORA, verts=24); fb.scale = (1, 1.1, 1); fb.rotation_euler = (-.16, 0, 0); add(fb, G['h'])   # snapped down at the front
add(torus('FedoraBand', .15, .018, (0, .01, 1.655), FEDBAND, seg=20, ring=4), G['h'])
add(box('FedoraBow', (.03, .01, .025), (.13, -.06, 1.645), FEDBAND, rot=(0, 0, .6)), G['h'])
# the pipe: stem from the mouth corner, bowl hanging down and out
mp = face_pt(-.035, 1.43)
add(tube_strap('PipeStem', [(mp.x, mp.y - .005, 1.43), (-.06, mp.y - .05, 1.415), (-.075, mp.y - .08, 1.405)], .008, FEDBAND, seg=6), G['h'])
add(cone('PipeBowl', .024, .018, .05, (-.08, mp.y - .09, 1.425), BRIAR, verts=10), G['h'])
add(torus('PipeRim', .021, .004, (-.08, mp.y - .09, 1.45), FEDBAND, seg=10, ring=3), G['h'])
# collar and lapels
add(torus('TrenchCollar', .1, .034, (0, .015, 1.31), COATM, seg=18, ring=5), G['t'])
for s in (1, -1):
    a = on_front(s * .08, 1.22, .012)
    add(box('TrenchLapel', (.075, .018, .17), (s * .085, a.y, 1.16), COATDM, rot=(-.1, s * .12, s * .38), bevel=.006), G['t'])
    add(box('TrenchEpaulette', (.1, .05, .012), (s * .2, .0, 1.27), COATDM, rot=(0, s * -.2, 0), bevel=.005), G['t'])
    add(ico('TrenchEpBtn', .009, (s * .16, -.01, 1.28), HORN, sub=1), G['t'])
gf = on_front(-.11, 1.15, .012); add(box('TrenchGunFlap', (.13, .016, .12), (-.12, gf.y, 1.14), COATDM, rot=(-.1, 0, -.06), bevel=.006), G['t'])
for s in (1, -1):
    for k in range(3):
        z = 1.1 - k * .09; p = on_front(s * .065, z, .006); add(ico('TrenchButton', .013, (s * .065, p.y, z), HORN, sub=1, scale=(1, .55, 1)), G['t'])
add(hem('TrenchBelt', coat, .022, COATDM, z=.9), G['t'])
bf = on_front(0, .9, .02); add(box('TrenchBuckle', (.055, .012, .045), (0, bf.y, .9), HORN, bevel=.005), G['t'])
add(box('TrenchBeltTail', (.05, .012, .1), (.04, bf.y + .002, .85), COATDM, rot=(0, 0, .15), bevel=.004), G['t'])
bk = back_of(0, 1.12); add(box('TrenchStormFlap', (.32, .014, .14), (0, bk.y + .006, 1.12), COATDM, rot=(.08, 0, 0), bevel=.006), G['t'])
for s in (1, -1):   # slash pockets
    p = on_front(s * .12, .78, .01); add(box('TrenchPocket', (.1, .014, .03), (s * .12, p.y, .78), COATDM, rot=(0, 0, s * -.35), bevel=.004), G['t'])
# the magnifying glass in the breast pocket: handle down, lens peeking up over the edge, a cord to a buttonhole
bp = on_front(.11, 1.05, .012)
add(box('TrenchBreastPocket', (.09, .012, .08), (.11, bp.y, 1.04), COATDM, bevel=.004), G['t'])
add(torus('MagnifierRim', .03, .006, (.11, bp.y - .008, 1.12), GOLDC, rot=(math.pi / 2, 0, .2), seg=14, ring=3), G['t'])
add(cone('MagnifierLens', .027, .027, .004, (.11, bp.y - .008, 1.12), LENSM, verts=14, rot=(math.pi / 2, 0, 0)), G['t'])
add(tube_strap('MagnifierCord', [(.11, bp.y - .01, 1.09), (.09, bp.y - .015, 1.06), (.065, bp.y - .01, 1.1)], .003, GOLDC, seg=4), G['t'])
# the skirt: a panel round each thigh, flaring a little toward the knee, with a hem band
for s, sd in SIDES:
    # wide enough at the top to tuck up under the coat and meet in the middle, so it reads as one long skirt with a slit
    add(cone('TrenchSkirt' + sd, .15, .138, .36, (s * .085, .012, .48), COATM, verts=16), G['l' + sd])
    add(torus('TrenchSkirtHem' + sd, .15, .011, (s * .085, .012, .305), COATDM, seg=16, ring=4), G['l' + sd])
    add(box('TrenchSkirtSeam' + sd, (.012, .012, .3), (s * .2, .0, .48), COATDM, rot=(0, s * .04, 0)), G['l' + sd])
    add(torus('TrenchCuff' + sd, .054, .012, (s * .275, 0, .76), COATDM, seg=12, ring=4), G['f' + sd])
    add(box('TrenchCuffBuckle' + sd, (.02, .012, .018), (s * .275, -.055, .76), HORN), G['f' + sd])

# ---------------------------------------------------------------- the Hockey Player (Dutch Lindqvist)
# A team jersey (the coat, in the team colour) with white and red stripes round the sleeves and the hem, a laced V-neck,
# a big white 9 on the back and a little crest on the chest; padded hockey gloves with cuffs; padded breezers over the
# hips; striped socks over shin guards; a helmet with a chin strap; and his stick strapped across his back.
JWHITE = mat('JerseyWhite', 0xF4EEE2, .8); JRED = mat('JerseyRed', 0xC0392B, .8); HELM = mat('HockeyHelmet', 0x1F2E4A, .35)
BREEZ = mat('Breezers', 0x1E2230, .7); GLOVE = mat('HockeyGlove', 0xB8322A, .6); GLOVED = mat('HockeyGloveD', 0x7A1F1A, .6)
STICKW = mat('StickWood', 0xC9A06A, .6); TAPE = mat('StickTape', 0x1C1A1E, .7); SKATE = mat('SkateBoot', 0x1C1A1E, .5); BLADE = mat('SkateBlade', 0xC8CED4, .25)
G = groups('hockey')
add(blob('HelmetShell', [{'co': (0, .015, 1.585), 'r': .168, 'size': (1, 1.12, .78)}, {'co': (0, .06, 1.53), 'r': .13, 'size': (1.1, 1, .8)}], HELM, res=.013, ratio=.5), G['h'])
for k in range(3): add(box('HelmetVent', (.02, .1, .008), (-.05 + k * .05, .03, 1.705), BLACKC), G['h'])
for s in (1, -1):
    add(box('HelmetEarGuard', (.025, .07, .08), (s * .158, .0, 1.5), HELM, bevel=.012), G['h'])
    add(tube_strap('HelmetChinStrap', [(s * .155, -.03, 1.46), (s * .1, -.09, 1.38), (0, -.1, 1.355)], .006, BLACKC, seg=4), G['h'])
add(box('HelmetVisorEdge', (.24, .03, .016), (0, -.15, 1.62), BLACKC, rot=(-.3, 0, 0), bevel=.005), G['h'])
# jersey stripes and neck
for z, m in ((.7, JWHITE), (.665, JRED)): add(hem('JerseyHem', coat, .016, m, z=z, sink=.5), G['t'])
# a padded neck guard up under the jaw and a ribbed jersey collar round its foot: without the scarf the bare neck
# read as a stalk, and the head looked stuck on rather than joined. Both ride the torso; the head turns over the guard
add(cone('NeckGuard', .088, .068, .11, (0, .004, 1.37), HELM, verts=16), G['t'])
add(torus('NeckGuardRim', .07, .009, (0, .004, 1.418), BLACKC, seg=16, ring=4), G['t'])
add(torus('JerseyCollar', .1, .026, (0, .004, 1.305), JWHITE, seg=16, ring=6), G['t'])
nk = on_front(0, 1.24, .006)
add(box('JerseyVNeck', (.09, .014, .1), (0, nk.y, 1.23), JWHITE, rot=(-.1, 0, 0), bevel=.004), G['t'])
for k in range(3): add(box('JerseyLace', (.06, .008, .004), (0, nk.y - .008, 1.25 - k * .03), BLACKC, rot=(0, 0, .5 if k % 2 else -.5)), G['t'])
cp = on_front(-.08, 1.05, .006); add(ico('JerseyCrest', .045, (-.08, cp.y, 1.05), JWHITE, sub=2, scale=(1, .25, 1.1)), G['t'])
add(box('JerseyCrestStar', (.03, .012, .03), (-.08, cp.y - .01, 1.05), JRED, rot=(0, .78, 0)), G['t'])
# the number 9 on the back, in raised felt
b9 = back_of(0, 1.0).y + .006
for (x, z, w, h) in ((0, 1.13, .1, .022), (.045, 1.09, .022, .08), (-.045, 1.06, .022, .16), (0, 1.05, .1, .022), (0, .98, .08, .022)):   # read from behind: +x is on the left
    add(box('JerseyNine', (w, .012, h), (x, b9, z), JWHITE), G['t'])
for s, sd in SIDES:
    for z, m in ((.9, JWHITE), (.865, JRED), (.83, JWHITE)): add(torus('JerseySleeve' + sd, .057, .011, (s * .275, 0, z), m, seg=12, ring=4), G['f' + sd])
    add(torus('JerseyShoulder' + sd, .07, .012, (s * .27, 0, 1.13), JWHITE, rot=(0, math.pi / 2, 0), seg=12, ring=4), G['a' + sd])
    # gloves: a padded back, a stiff cuff, finger rolls
    add(blob('GloveBack' + sd, [{'co': (s * .275, -.005, .68), 'r': .07, 'size': (.95, 1.15, 1.1)}], GLOVE, res=.012, ratio=.5), G['f' + sd])
    add(cone('GloveCuff' + sd, .068, .075, .08, (s * .275, 0, .755), GLOVED, verts=12), G['f' + sd])
    for k in range(3): add(torus('GloveRoll' + sd, .062, .009, (s * .275, -.005, .655 - k * .025), GLOVED, seg=10, ring=3), G['f' + sd])
    # breezers on the thighs, socks and shin guards below the knee
    add(cone('Breezer' + sd, .118, .108, .2, (s * .1, 0, .54), BREEZ, verts=14), G['l' + sd])
    add(torus('BreezerHem' + sd, .108, .01, (s * .1, 0, .44), JRED, seg=14, ring=4), G['l' + sd])
    add(cone('HockeySock' + sd, .08, .072, .22, (s * .1, -.003, .23), coat.data.materials[0], verts=14), G['s' + sd])
    for z, m in ((.27, JWHITE), (.24, JRED)): add(torus('SockStripe' + sd, .078, .008, (s * .1, -.003, z), m, seg=14, ring=3), G['s' + sd])
    add(blob('SockGuard' + sd, [{'co': (s * .1, -.04, .23), 'r': .07, 'size': (1, .8, 1.6)}], coat.data.materials[0], res=.012, ratio=.5), G['s' + sd])   # the shin guard's bulge under the sock
# the stick across his back: shaft from the right hip up past the left shoulder, a taped blade at the bottom
st0, st1 = Vector((-.24, .2, .72)), Vector((.24, .19, 1.55))
add(tube_strap('StickShaft', [tuple(st0), tuple(st1)], .014, STICKW, seg=6), G['t'])
add(tube_strap('StickGrip', [tuple(st1 - (st1 - st0) * .12), tuple(st1)], .016, TAPE, seg=6), G['t'])
add(box('StickBlade', (.2, .022, .06), (-.31, .2, .69), STICKW, rot=(0, -.35, 0), bevel=.008), G['t'])
add(box('StickBladeTape', (.12, .025, .062), (-.34, .2, .68), TAPE, rot=(0, -.35, 0)), G['t'])
add(hem('StickStrap', coat, .01, BLACKC, z=1.05, sink=.6), G['t'])

# ---------------------------------------------------------------- the Farmer (Hilde Brunner)
# A red plaid flannel shirt-jacket (the coat, with plaid lines in a darker red) under denim bib overalls (the trousers'
# colour): a bib with a pocket, straps with brass clasps, side buttons; rolled cuffs over green wellies with a muddy
# toe; a knitted wool cap with a turned-up brim; a red kerchief at the neck; and a stalk of straw tucked behind one ear.
WELLY = mat('Welly', 0x3F5E3A, .4); MUD = mat('Mud', 0x4A3A2A, .95); BRASSF = mat('OverallBrass', 0xC9A04A, .3)
STRAW = mat('Straw', 0xE8C870, .8); KNITF = mat('FarmerKnit', 0xE6DCC8, .95); KNITD = mat('FarmerKnitD', 0x6E8B5B, .95); KERCHF = mat('FarmerKerchief', 0xB8322A, .8)
G = groups('farmer')
# plaid: dark bands round the body and down it
for k, z in enumerate((1.17, 1.05, .93, .81)): add(hem('Plaid%d' % k, coat, .005, COATDM, z=z, sink=.85, seg=24, ring=3), G['t'])
for x in (-.13, -.045, .045, .13):
    add(tube_strap('PlaidV', [tuple(on_front(x, z, -.001)) for z in (1.22, 1.08, .94, .8)], .005, COATDM, seg=4), G['t'])
    add(tube_strap('PlaidVB', [tuple(back_of(x, z) + Vector((0, .001, 0))) for z in (1.22, 1.08, .94, .8)], .005, COATDM, seg=4), G['t'])
for s, sd in SIDES:
    for z in (1.08, .98, .88): add(torus('PlaidSleeve' + sd, .052, .004, (s * .272, 0, z), COATDM, seg=12, ring=3), G['a' + sd] if z > .94 else G['f' + sd])
# the overalls: bib, waistband, straps, clasps, pockets, side buttons
bib = on_front(0, 1.0, .014)
add(box('OverallBib', (.22, .018, .25), (0, bib.y, .99), PANTM, rot=(-.05, 0, 0), bevel=.01), G['t'])
add(box('OverallBibPocket', (.12, .012, .09), (0, bib.y - .012, 1.0), PANTM, rot=(-.05, 0, 0), bevel=.005), G['t'])
add(tube_strap('OverallStitch', [(-.06, bib.y - .019, .96), (.06, bib.y - .019, .96)], .002, mat('Stitch', 0xE8B83A, .8), seg=3), G['t'])
add(hem('OverallWaist', coat, .03, PANTM, z=.75, sink=.4), G['t'])
add(hem('OverallWaistLow', coat, .03, PANTM, z=.68, sink=.4), G['t'])
for s in (1, -1):
    add(tube_strap('OverallStrap', [(s * .09, bib.y, 1.1), (s * .1, -.1, 1.24), (s * .11, .0, 1.3), (s * .08, .14, 1.2), (s * .03, .17, .95)], .014, PANTM, seg=5), G['t'])
    add(box('OverallClasp', (.035, .012, .03), (s * .085, bib.y - .012, 1.1), BRASSF, bevel=.004), G['t'])
    p = on_front(s * .15, .74, .03); add(ico('OverallSideBtn', .012, (s * .16, p.y + .02, .76), BRASSF, sub=1), G['t'])
add(box('OverallBackX', (.03, .012, .12), (0, back_of(0, 1.0).y + .012, 1.0), PANTM, rot=(0, .6, 0)), G['t'])
# kerchief, knotted at the front
add(torus('FarmerKerchief', .1, .026, (0, 0, 1.32), KERCHF, seg=16, ring=4), G['t'])
kk = on_front(0, 1.26, .02); add(cone('FarmerKerchiefTip', .05, .004, .09, (0, kk.y, 1.24), KERCHF, verts=3, rot=(math.pi, 0, 0)), G['t'])
add(ico('FarmerKerchiefKnot', .02, (0, kk.y - .005, 1.29), KERCHF, sub=1), G['t'])
# the knitted cap: a ribbed brim turned up, a rounded crown, a little knitted stalk
add(blob('FarmerCapCrown', [{'co': (0, .01, 1.64), 'r': .16, 'size': (1, 1.04, .78)}], KNITF, res=.013, ratio=.5), G['h'])
add(torus('FarmerCapBrim', .158, .028, (0, .01, 1.6), KNITD, seg=20, ring=5), G['h'])
add(torus('FarmerCapBrimTop', .162, .014, (0, .01, 1.63), KNITF, seg=20, ring=4), G['h'])
add(cone('FarmerCapStalk', .014, .008, .03, (0, .01, 1.76), KNITD, verts=6), G['h'])
add(tube_strap('StrawStalk', [(.15, .02, 1.56), (.18, -.02, 1.62), (.2, -.06, 1.7)], .003, STRAW, seg=4), G['h'])
# rolled overall cuffs over wellies, mud splashed on the toes
for s, sd in SIDES:
    add(torus('OverallCuff' + sd, .075, .018, (s * .1, 0, .31), PANTM, seg=14, ring=4), G['s' + sd])
    add(cone('WellyShaft' + sd, .074, .08, .2, (s * .1, -.005, .19), WELLY, verts=14), G['s' + sd])
    add(torus('WellyTop' + sd, .073, .007, (s * .1, -.005, .29), WELLY, seg=14, ring=3), G['s' + sd])
    add(blob('WellyToe' + sd, [{'co': (s * .1, -.045, .06), 'r': .078, 'size': (1.02, 1.62, .8)}], WELLY, res=.013, ratio=.5), G['s' + sd])
    add(blob('WellyMud' + sd, [{'co': (s * .1 + .02, -.12, .04), 'r': .03, 'size': (1.4, 1, .6)}, {'co': (s * .1 - .03, -.1, .03), 'r': .025}], MUD, res=.008, ratio=.5), G['s' + sd])
