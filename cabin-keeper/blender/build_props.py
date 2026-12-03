"""
Newer props for Cabin Keeper, kept in their own file so they can be added without rebuilding the bigger ones.

  blender.exe -b --factory-startup --python build_props.py -- <out_dir> [--preview <preview_dir>]

Writes props.glb (then run glb_to_json.js). Every prop is a top-level node built around its own origin in metres,
Blender Z up; glTF export turns +Z into the game's up and -Y into the game's +Z (toward the viewer).

  Prop_innsign  a signpost for the front gate: a post, an arm, and a carved INN board on chains. Children
                "LanternL" / "LanternR" mark where the game hangs its glowing lanterns.
  Prop_mailbox  the rural mailbox by the gate; "Flag" pivots up when there's mail, "Envelope" shows in its mouth.
  Prop_loft     the sleeping loft, in the cabin's own coordinates: deck, railing, ladder, mattress and quilt
                ("LoftQuilt*", hidden while a guest sleeps under their own drape), and "LoftFlame" for the candle.
  Prop_stepstone_a / _b  a flat stepping stone for the path, half sunk in the ground: a chunky faceted slab with a
                low dome, and "StoneSnow", a soft collar of snow banked round its edge (the game paints the collar
                with its snow material). Built at unit radius with real heights in metres: the game scales x and z
                by the stone's radius. Ground level is z = -0.03 (the yard ground's height in the game).
"""
import bpy, math, os, sys
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'build_models.py'), encoding='utf8').read()
helpers = src.split('# ---------------------------------------------------------------- Biscuit')[0]
ns = {'__file__': os.path.join(HERE, 'build_models.py')}
exec(compile(helpers.replace("ARGS = sys.argv", "ARGS = []  # overridden below\n_ignored = sys.argv"), ns['__file__'], 'exec'), ns)
globals().update({k: v for k, v in ns.items() if not k.startswith('__')})

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else os.path.join(HERE, '..', 'assets')
PREVIEW = ARGS[ARGS.index('--preview') + 1] if '--preview' in ARGS else None
bpy.ops.wm.read_factory_settings(use_empty=True)

roots = []
def item(name, x):
    r = empty(name, (x, 0, 0)); roots.append(r); return r
def put(o, parent): parent_keep(o, parent); return o
def tube(name, pts, r, m, seg=8):
    vs, fs = [], []; n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p); t = (Vector(pts[min(n - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
        a = t.cross(Vector((0, 0, 1))); a = a.normalized() if a.length > 1e-4 else Vector((1, 0, 0)); b = t.cross(a).normalized()
        for k in range(seg):
            ang = k / seg * 2 * math.pi; vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        for k in range(seg): fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m); return o

# ---- the inn sign: a squared post with a snow cap, an arm with a brace, a carved board on two chains
x = 0
sg = item('Prop_innsign', x)
POST, POSTD, BOARD, INK, IRON, SNOW = mat('SignPost', 0x6A4128, .8), mat('SignPostDark', 0x4A2E1B, .85), mat('InnBoard', 0x8A5A36, .75), mat('InnLetters', 0xF1DDAE, .6), mat('SignIron', 0x2E2A28, .45), mat('SignSnow', 0xEEF2F8, .9)
put(box('Post', (.12, .12, 2.3), (x, 0, 1.15), POST, bevel=.012), sg)
put(box('PostCap', (.16, .16, .05), (x, 0, 2.32), POSTD, bevel=.01), sg)
put(blob('PostSnow', [{'co': (x, 0, 2.38), 'r': .09, 'size': (1.1, 1.1, .45)}], SNOW, res=.012, ratio=.5), sg)
put(box('Arm', (1.24, .09, .09), (x + .58, 0, 2.08), POST, bevel=.01), sg)   # long enough to hang a lantern past the board's end
put(blob('ArmSnow', [{'co': (x + .2 + k * .17, 0, 2.14), 'r': .055, 'size': (1.6, 1.1, .5)} for k in range(7)], SNOW, res=.012, ratio=.5), sg)
brace = box('Brace', (.42, .07, .07), (x + .2, 0, 1.93), POSTD, rot=(0, math.radians(-36), 0), bevel=.008); put(brace, sg)   # from the post up under the arm, clear of the board
# the board: a thick plank with a carved border, raised letters on both faces
BX, BZ = x + .55, 1.62
put(box('Board', (.66, .06, .34), (BX, 0, BZ), BOARD, bevel=.02), sg)
for sy in (-1, 1):
    for (w, h, dx, dz) in ((.6, .018, 0, .14), (.6, .018, 0, -.14), (.018, .28, .3, 0), (.018, .28, -.3, 0)):
        put(box('BoardRim', (w, .012, h), (BX + dx, sy * .033, BZ + dz), POSTD), sg)
    bpy.ops.object.text_add(location=(0, 0, 0)); t = bpy.context.active_object
    t.data.body = 'INN'; t.data.size = .2; t.data.extrude = .006; t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'
    bpy.ops.object.convert(target='MESH'); t.name = 'InnText'
    t.rotation_euler = (math.pi / 2, 0, 0 if sy < 0 else math.pi); t.location = (BX, sy * .036, BZ)
    t.data.materials.clear(); t.data.materials.append(INK); select_only(t); bpy.ops.object.transform_apply(location=False, rotation=True, scale=True); put(t, sg)
for dx in (-.24, .24):   # two short chains of links up to the arm
    for k in range(9):   # board top to the underside of the arm
        put(torus('ChainLink', .016, .004, (BX + dx, 0, BZ + .185 + k * .028), IRON, rot=(math.pi / 2 if k % 2 else 0, 0, math.pi / 2 if k % 2 else 0), seg=10, ring=4), sg)
# two lanterns framing the board: one hangs from the tip of the arm, past the board's end; the other from a curled
# iron bracket on the far side of the post, at the same height, so post, board and lights read as one sign
LZ = 1.94   # where each lantern's bail hangs
put(tube('LanternRHook', [(x + 1.12, 0, 2.035), (x + 1.12, 0, LZ + .04), (x + 1.135, 0, LZ + .015), (x + 1.12, 0, LZ)], .007, IRON, seg=6), sg)
put(tube('LanternLBracket', [(x - .06, 0, LZ + .02), (x - .2, 0, LZ + .03), (x - .3, 0, LZ + .06), (x - .34, 0, LZ + .12), (x - .3, 0, LZ + .16), (x - .26, 0, LZ + .12)], .009, IRON, seg=6), sg)
put(tube('LanternLStay', [(x - .06, 0, LZ - .14), (x - .2, 0, LZ - .02), (x - .24, 0, LZ + .025)], .007, IRON, seg=6), sg)   # a diagonal stay under it
put(box('LanternLPlate', (.02, .07, .2), (x - .065, 0, LZ - .05), IRON, bevel=.004), sg)
put(tube('LanternLHook', [(x - .3, 0, LZ + .03), (x - .3, 0, LZ + .015), (x - .315, 0, LZ + .005), (x - .3, 0, LZ)], .006, IRON, seg=6), sg)
for nm, at in (('LanternL', (x - .3, 0, LZ)), ('LanternR', (x + 1.12, 0, LZ))):
    h = empty(nm, at); put(h, sg)

# ---- the mailbox by the road: a rural box with a rounded lid on a post, a red flag on a pivot ("Flag", raised by the
#      game when there's mail) and a door at the front. A child "Envelope" sits inside the mouth; the game shows it.
x = 2.0
mb = item('Prop_mailbox', x)
RED, REDD, FLAG, PAPER, STAMP = mat('BoxRed', 0x9C3B2E, .55), mat('BoxRedDark', 0x7A2C22, .6), mat('FlagRed', 0xC0392B, .5), mat('Envelope', 0xF1E8D8, .85), mat('Stamp', 0x557A8C, .6)
put(box('MailPost', (.1, .1, 1.12), (x, 0, .56), POST, bevel=.01), mb)
put(box('MailShelf', (.22, .5, .03), (x, 0, 1.115), POSTD, bevel=.006), mb)
# the box: a half-cylinder lid over straight sides, running along Y (front of the box at -Y)
vs, fs, SEG, L, W, H = [], [], 12, .46, .26, .14
for j, yy in enumerate((-L / 2, L / 2)):
    for k in range(SEG + 1):
        a = math.pi * k / SEG; vs.append((x + math.cos(a) * W / 2, yy, 1.13 + H + math.sin(a) * W / 2))
for k in range(SEG): fs.append((k, k + 1, SEG + 1 + k + 1, SEG + 1 + k))
me = bpy.data.meshes.new('MailLid'); me.from_pydata(vs, [], fs); me.update(); lid = bpy.data.objects.new('MailLid', me); coll().objects.link(lid); lid.data.materials.append(RED)
sm = lid.modifiers.new('solid', 'SOLIDIFY'); sm.thickness = .012; select_only(lid); bpy.ops.object.modifier_apply(modifier=sm.name); put(lid, mb)
for sx in (-1, 1): put(box('MailSide', (.012, L, H), (x + sx * W / 2, 0, 1.13 + H / 2), RED), mb)
put(box('MailBottom', (W, L, .012), (x, 0, 1.136), RED), mb)
put(box('MailBack', (W, .012, H), (x, L / 2, 1.13 + H / 2), REDD), mb)
put(blob('MailBackRound', [{'co': (x, L / 2, 1.13 + H), 'r': W / 2, 'size': (1, .05, 1)}], REDD, res=.012, ratio=.5), mb)
put(box('MailDoor', (W + .01, .014, H + .02), (x, -L / 2 - .004, 1.13 + H / 2), REDD, bevel=.004), mb)
dv = [(x, -L / 2 - .004, 1.13 + H)] + [(x + math.cos(math.pi * k / SEG) * (W / 2 + .005), -L / 2 - .004, 1.13 + H + math.sin(math.pi * k / SEG) * (W / 2 + .005)) for k in range(SEG + 1)]
dme = bpy.data.meshes.new('MailDoorTop'); dme.from_pydata(dv, [], [(0, k + 1, k + 2) for k in range(SEG)]); dme.update()
dtop = bpy.data.objects.new('MailDoorTop', dme); coll().objects.link(dtop); dtop.data.materials.append(REDD)
sm2 = dtop.modifiers.new('solid', 'SOLIDIFY'); sm2.thickness = .014; select_only(dtop); bpy.ops.object.modifier_apply(modifier=sm2.name); put(dtop, mb)   # the door's rounded top closes the arch
put(ico('MailLatch', .012, (x, -L / 2 - .016, 1.13 + H * .8), mat('Brass', 0xC9A04F, .3), sub=1), mb)
put(blob('MailSnow', [{'co': (x, -.1 + k * .1, 1.13 + H + W / 2 + .01), 'r': .07, 'size': (1.3, 1, .45)} for k in range(3)], SNOW, res=.012, ratio=.5), mb)
# the flag on a pivot at the side: arm and a square flag; down = along the box, up = pointing at the sky
fl = empty('Flag', (x + W / 2 + .012, .12, 1.22)); put(fl, mb)   # raised, it stands well clear of the lid
put(box('FlagArm', (.012, .34, .02), (x + W / 2 + .018, -.05, 1.22), FLAG), fl)
put(box('FlagPlate', (.01, .11, .09), (x + W / 2 + .018, -.17, 1.265), FLAG, bevel=.004), fl)
# an envelope poking out of the mouth, its stamp showing
env = empty('Envelope', (x, -L / 2 + .02, 1.17)); put(env, mb)
put(box('EnvelopeBody', (.16, .1, .006), (x, -L / 2 + .02, 1.17), PAPER, rot=(math.radians(-14), 0, math.radians(4))), env)
put(box('EnvelopeStamp', (.025, .03, .002), (x + .055, -L / 2 - .01, 1.178), STAMP, rot=(math.radians(-14), 0, math.radians(4))), env)

# ---- the sleeping loft: a plank deck laid across the tie beams over the keeper's bed (right-hand end of the cabin), a
#      railing along its open edges, a ladder up from beside the bed's head, and a mattress made up with a patchwork
#      quilt under the roof. Built in the cabin's own coordinates (the game puts it at the origin). Parts named
#      "LoftQuilt*" are hidden by the game while someone sleeps under their own drape.
x0 = 8.0   # the root sits off to the side while building, then goes back to the origin
lf = item('Prop_loft', x0)
def G(gx, gy, gz): return (x0 + gx, -gz, gy)                 # game coords (x right, y up, z toward the door) -> Blender
def GS(sx, sy, sz): return (sx, sz, sy)                        # a game-sized box -> Blender size
PL = [mat('LoftPlank%d' % i, c, .8) for i, c in enumerate((0x7A4E31, 0x84553A, 0x6E4529, 0x7F5134))]
BEAM, RUNG, TICK, PILLOW, CRATE = mat('LoftBeam', 0x5E3A22, .85), mat('LadderWood', 0x9A6A42, .75), mat('LoftMattress', 0xEDE3CC, .95), mat('LoftPillow', 0xF7F1E6, .95), mat('LoftCrate', 0x8A5A36, .8)
DX0, DX1, DZ0, DZ1, DY = 2.5, 4.0, -2.6, 1.5, 2.29         # deck extents; DY = the underside. The deck sits 30 cm below the tie
# beam (x 2.51-2.69, 2.63-2.86), so the beam runs along the open edge as a low wall and there's headroom to sit up in bed
k = 0; z = DZ0
while z < DZ1 - .01:                                           # deck boards, running out from the wall to the open edge
    w = min(.2, DZ1 - z); put(box('LoftBoard', GS(DX1 - DX0, .05, w - .012), G((DX0 + DX1) / 2, DY + .025, z + w / 2), PL[k % 4], bevel=.006), lf); z += w; k += 1
put(box('LoftFascia', GS(.04, .15, DZ1 - DZ0), G(DX0 - .015, DY - .05, (DZ0 + DZ1) / 2), BEAM), lf)
put(box('LoftLedger', GS(.06, .1, DZ1 - DZ0), G(DX1 - .04, DY - .05, (DZ0 + DZ1) / 2), BEAM), lf)
for jz in (-2.3, -1.5, -.75, .3, 1.1):
    put(box('LoftJoist', GS(DX1 - DX0, .1, .07), G((DX0 + DX1) / 2, DY - .05, jz), BEAM), lf)
put(box('LoftEndBoard', GS(DX1 - DX0, .15, .04), G((DX0 + DX1) / 2, DY - .05, DZ1 + .015), BEAM), lf)
# railing: posts and two rails along the open edge (with a gap for the ladder) and across the end; none toward the back,
# where the roof comes down low over the deck
RY0, RH = DY + .05, .8
def post(px, pz): put(box('LoftPost', GS(.06, RH, .06), G(px, RY0 + RH / 2, pz), BEAM, bevel=.006), lf)
def rail(ax, az, bx, bz, y):
    put(box('LoftRail', GS(abs(bx - ax) + .05, .045, abs(bz - az) + .05), G((ax + bx) / 2, y, (az + bz) / 2), RUNG, bevel=.008), lf)
BX0, BTOP = 2.6, 2.86          # the tie beam's centre line and top
RTOP = DY + .05 + .8           # top rail height
def bpost(pz): put(box('LoftPost', GS(.06, RTOP - BTOP, .06), G(BX0, (BTOP + RTOP) / 2, pz), BEAM, bevel=.006), lf)
for a, b in ((-2.5, -.55), (.15, DZ1 - .04)):   # a gap over the ladder
    for pz in (a, (a + b) / 2, b): bpost(pz)
    rail(BX0, a, BX0, b, RTOP - .02)
for a, b in ((DZ0, -.55), (.15, DZ1)):   # boards close the slot between the deck and the beam above it, so it reads as a low wall
    put(box('LoftKnee', GS(.12, BTOP - .23 - (DY + .05), b - a), G(BX0, (DY + .05 + BTOP - .23) / 2, (a + b) / 2), PL[1], bevel=.005), lf)
for px in (2.72, 3.3, DX1 - .06): post(px, DZ1 - .04)
rail(2.72, DZ1 - .04, DX1 - .06, DZ1 - .04, RTOP - .02); rail(2.72, DZ1 - .04, DX1 - .06, DZ1 - .04, DY + .05 + .4)
# the ladder: two rails leaning from the floor beside the bed's head up past the deck edge (handholds), round rungs
LZ, LW, LX0, LX1, LTOP = -.2, .44, 2.02, 2.47, 3.15   # its top leans on the tie beam, rails standing proud as handholds
ang = math.atan2(LX1 - LX0, LTOP)
for sz in (-1, 1):
    put(box('LadderRail', GS(.055, math.hypot(LX1 - LX0, LTOP), .045), G((LX0 + LX1) / 2, LTOP / 2, LZ + sz * LW / 2), RUNG, rot=(0, ang, 0), bevel=.008), lf)
for i in range(9):
    ry = .3 + i * .29; rx = LX0 + (LX1 - LX0) * ry / LTOP - .005
    put(cone('LadderRung', .018, .018, LW, G(rx, ry, LZ), RUNG, verts=8, rot=(math.pi / 2, 0, 0)), lf)
# the bed: a low wooden frame (posts, side rails, a headboard with a rail and slats, a lower footboard), a ticking
# mattress on it, a patchwork quilt and a plump pillow at the head end; a rag rug beside it where you step off the ladder
MX, MZ, MW, ML, MT = 3.52, -.4, .78, 1.9, .16   # pushed toward the end wall to leave a walkway beside the beam
FRAME = .2                                  # the mattress bottom, above the deck
BY = DY + .05 + FRAME                       # mattress underside
BED, BEDD = mat('LoftBedWood', 0x8A5A36, .75), mat('LoftBedDark', 0x6A4128, .8)
HZ, FZ = MZ - ML / 2 - .035, MZ + ML / 2 + .035   # head and foot board lines
for sx in (-1, 1):
    bx = MX + sx * (MW / 2 + .035)
    put(box('LoftBedSide', GS(.06, .14, ML + .07), G(bx, BY - .05, MZ), BED, bevel=.01), lf)
    put(box('LoftBedPostH', GS(.08, .58, .08), G(bx, DY + .05 + .29, HZ), BEDD, bevel=.012), lf)
    put(box('LoftBedPostF', GS(.08, .4, .08), G(bx, DY + .05 + .2, FZ), BEDD, bevel=.012), lf)
    put(cone('LoftBedKnob', .045, .03, .05, G(bx, DY + .05 + .6, HZ), BEDD, verts=8), lf)
put(box('LoftHeadRail', GS(MW + .07, .07, .06), G(MX, DY + .05 + .52, HZ), BED, bevel=.01), lf)
put(box('LoftHeadBoard', GS(MW + .07, .2, .04), G(MX, BY + .1, HZ), BED, bevel=.008), lf)
for k3 in range(4): put(box('LoftHeadSlat', GS(.05, .2, .035), G(MX - .27 + k3 * .18, BY + .3, HZ), BEDD), lf)
put(box('LoftFootBoard', GS(MW + .07, .2, .04), G(MX, BY + .05, FZ), BED, bevel=.008), lf)
for k3 in range(3): put(box('LoftSlat', GS(MW, .025, .08), G(MX, BY - .02, MZ - .6 + k3 * .6), BEDD), lf)
put(box('LoftMattress', GS(MW, MT, ML), G(MX, BY + MT / 2, MZ), TICK, bevel=.03), lf)
QC = [0xB9483B, 0xE2C28A, 0x557A8C, 0xE8DCC7, 0x8E5A7A, 0xD07A3E, 0x6E8B5B]
QM = [mat('LoftQuilt%d' % i, c, .95) for i, c in enumerate(QC)]
for i in range(3):
    for j in range(5):
        put(box('LoftQuiltPatch', GS(MW / 3 - .004, .05, .27 - .004), G(MX - MW / 3 + i * MW / 3, BY + MT + .02, MZ - .25 + j * .27 + .12), QM[(i * 3 + j * 5) % len(QM)]), lf)
put(box('LoftQuiltFold', GS(MW + .01, .055, .1), G(MX, BY + MT + .022, MZ - .3), mat('LoftQuiltFold', 0xF4E8D4, .95)), lf)
for sx in (-1, 1):   # the quilt hangs a little over the mattress sides
    put(box('LoftQuiltSide', GS(.03, .12, 1.36), G(MX + sx * (MW / 2 + .012), BY + MT - .03, MZ + .32), QM[2 if sx < 0 else 4]), lf)
put(blob('LoftPillowBody', [{'co': G(MX, BY + MT + .06, MZ - ML / 2 + .33), 'r': .17, 'size': (1.5, .75, .42)}], PILLOW, res=.012, ratio=.5), lf)
put(box('LoftRug', GS(.32, .012, .9), G(2.8, DY + .056, -.25), mat('LoftRug', 0xA9503F, .95), bevel=.004), lf)
for k2 in range(4): put(box('LoftRugStripe', GS(.33, .013, .05), G(2.8, DY + .057, -.6 + k2 * .23), mat('LoftRugStripe', 0xE2C28A, .95)), lf)
# a crate for a nightstand by the pillow, with a candle in a jar on it
CX, CZ = 3.45, -1.72
put(box('LoftCrate', GS(.34, .3, .3), G(CX, DY + .05 + .15, CZ), CRATE, bevel=.01), lf)
for sy in (-.08, .08): put(box('LoftCrateSlat', GS(.355, .03, .31), G(CX, DY + .05 + .15 + sy, CZ), mat('LoftCrateDark', 0x6A4128, .85)), lf)
put(cone('LoftJar', .045, .04, .09, G(CX, DY + .05 + .3 + .045, CZ), mat('LoftJar', 0xCFE3E8, .2), verts=10), lf)
put(cone('LoftCandle', .022, .022, .06, G(CX, DY + .05 + .3 + .035, CZ), mat('LoftCandleWax', 0xF6E7C8, .6), verts=8), lf)
put(empty('LoftFlame', G(CX, DY + .05 + .3 + .08, CZ)), lf)

# ---- stepping stones: a slab with a low dome, sunk to the ground, and a lumpy collar of snow banked round it
def stepstone(name, x, seed):
    import random
    rnd = random.Random(seed); rt = item(name, x)
    N = 9; ang = [2 * math.pi * k / N + rnd.uniform(-.18, .18) for k in range(N)]
    rad = [rnd.uniform(.86, 1.06) for _ in range(N)]                       # an irregular outline, never a cylinder
    def ring(f, z, jz=0.):
        return [(x + math.cos(a) * r * f, math.sin(a) * r * f, z + rnd.uniform(-jz, jz)) for a, r in zip(ang, rad)]
    G0 = -.03   # the ground
    vs = [(x, 0, .036)] + ring(.55, .03, .004) + ring(.97, .019, .005) + ring(1.02, -.006) + ring(.9, G0 - .045) + [(x, 0, G0 - .05)]
    C, R1, R2, R3, R4, B = 0, 1, 1 + N, 1 + 2 * N, 1 + 3 * N, 1 + 4 * N
    fs = []
    for k in range(N):
        k2 = (k + 1) % N
        fs.append((C, R1 + k, R1 + k2))                                   # the dome
        for a, b in ((R1, R2), (R2, R3), (R3, R4)): fs.append((a + k, b + k, b + k2, a + k2))
        fs.append((B, R4 + k2, R4 + k))                                   # the buried underside
    me = bpy.data.meshes.new(name + 'Stone'); me.from_pydata(vs, [], fs); me.update()
    st = bpy.data.objects.new(name + 'Stone', me); coll().objects.link(st); st.data.materials.append(mat('StepStone', 0x6E7381, .88))
    finish(st, 'StoneBody', None); put(st, rt)
    # the collar: rings out from just over the stone's rim down into the ground, lumpy all the way round
    M = 27; sv, sf = [], []
    def rim(a):   # the stone's radius at angle a, interpolated between its corners
        a %= 2 * math.pi
        for k in range(N):
            a0, a1 = ang[k], ang[(k + 1) % N] + (2 * math.pi if k == N - 1 else 0)
            aa = a if a >= a0 else a + 2 * math.pi
            if a0 <= aa <= a1: t = (aa - a0) / (a1 - a0); return rad[k] * (1 - t) + rad[(k + 1) % N] * t
        return 1.
    lump = [rnd.uniform(0, 1) for _ in range(M)]
    rings = [(.92, .026, .005), (1.06, .014, .008), (1.22, .0, .006), (1.4, G0 - .006, .003), (1.58, G0 - .02, 0.)]
    for f, z, jz in rings:
        for m in range(M):
            a = 2 * math.pi * m / M; l = (lump[m] + lump[(m + 1) % M] * .5) / 1.5
            r = rim(a) * f + (l - .5) * .06 * (f > 1)
            sv.append((x + math.cos(a) * r, math.sin(a) * r, z + (l - .4) * jz * 2))
    for q in range(len(rings) - 1):
        for m in range(M): m2 = (m + 1) % M; sf.append((q * M + m, (q + 1) * M + m, (q + 1) * M + m2, q * M + m2))
    me2 = bpy.data.meshes.new(name + 'Snow'); me2.from_pydata(sv, [], sf); me2.update()
    sn = bpy.data.objects.new('StoneSnow', me2); coll().objects.link(sn); sn.data.materials.append(mat('StoneSnow', 0xE4EBF5, .95))
    finish(sn, 'StoneSnow', None, smooth=True); put(sn, rt)
    return rt
stepstone('Prop_stepstone_a', 20.0, 5)
stepstone('Prop_stepstone_b', 22.0, 12)


if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 640
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        cam.location = rt.location + Vector((1.6, -2.6, 1.6)); cam.rotation_euler = (rt.location + Vector((.4, 0, 1.4)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)

for rt in roots: rt.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'props.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('PROPS_OK', len(roots))
