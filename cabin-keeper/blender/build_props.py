"""
Newer props for Cabin Keeper, kept in their own file so they can be added without rebuilding the bigger ones.

  blender.exe -b --factory-startup --python build_props.py -- <out_dir> [--preview <preview_dir>]

Writes props.glb (then run glb_to_json.js). Every prop is a top-level node built around its own origin in metres,
Blender Z up; glTF export turns +Z into the game's up and -Y into the game's +Z (toward the viewer).

  Prop_innsign  a signpost for the front gate: a post, an arm, and a carved INN board on chains. Children
                "LanternR" marks where the game hangs its glowing lantern.
  Prop_mailbox  the rural mailbox by the gate; "Flag" pivots up when there's mail, "Envelope" shows in its mouth.
  Prop_loft     the sleeping loft, in the cabin's own coordinates: deck, railing, ladder, mattress and quilt
                ("LoftQuilt*", hidden while a guest sleeps under their own drape), and "LoftFlame" for the candle.
  Outside props (see the "outside of the cabin" block): Prop_rocker, Prop_bootmat, Prop_feeder ("FeederSeed"),
  Prop_firepit ("PitFlame", "PitSeat0..2"), Prop_boulder1..3, Prop_shrub, Prop_signpost, Prop_icehut ("HutSmoke"),
  Prop_icicles (4.4 m strip), Prop_chimes ("Chime0..4"), Prop_sled, Prop_bird ("WingL/R", "Head", "Tail"), Prop_hare ("Head"),
  Prop_telescope ("ScopeEye" at the eyepiece), Prop_sauna ("SaunaDoor" hinge pivot, "SaunaSmoke", "SaunaSteam", "SaunaLamp"), Prop_doghouse, Prop_barrelsauna (2.0's sauna: the same named parts as Prop_sauna).
"""
import bpy, bmesh, math, os, sys, random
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
# one lantern, hung from the tip of the arm past the board's end (the second one, on a bracket off the post, was taken away)
LZ = 1.94   # where the lantern's bail hangs
put(tube('LanternRHook', [(x + 1.12, 0, 2.035), (x + 1.12, 0, LZ + .04), (x + 1.135, 0, LZ + .015), (x + 1.12, 0, LZ)], .007, IRON, seg=6), sg)
put(empty('LanternR', (x + 1.12, 0, LZ)), sg)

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

# ======================================================================================================================
#  The outside of the cabin: porch furniture, yard props, wildlife. All built facing -Y (the game's +Z, toward the
#  viewer), standing on Z = 0, each around its own origin.
# ======================================================================================================================
_blob_orig = blob
def blob(name, elems, m, res=0.02, ratio=0.5, threshold=0.6):   # coarser than the older props: these are scattered about the yard, so keep them light
    return _blob_orig(name, elems, m, res=max(res, .032), ratio=min(ratio, .3), threshold=threshold)
SNOWW = mat('OutSnow', 0xF2F6FB, .9)
WD, WDD, WDL = mat('OutWood', 0x7A4A2B, .8), mat('OutWoodDark', 0x4F3020, .85), mat('OutWoodLight', 0xA8794A, .8)
IRN = mat('OutIron', 0x2E2A28, .45)
CREAM = mat('OutCream', 0xF1DDAE, .6)

def text_on(body, size, loc, rot, m, parent, name='SignText'):
    bpy.ops.object.text_add(location=(0, 0, 0)); t = bpy.context.active_object
    t.data.body = body; t.data.size = size; t.data.extrude = .006; t.data.resolution_u = 2; t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'
    bpy.ops.object.convert(target='MESH'); t.name = name
    t.rotation_euler = rot; t.location = loc
    t.data.materials.clear(); t.data.materials.append(m); select_only(t)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True); put(t, parent); return t

def arc_tube(name, c, r, a0, a1, plane, m, rad=.015, n=14, seg=6):
    """a tube along an arc about c in the XZ ('xz') or YZ ('yz') plane"""
    pts = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        pts.append((c[0] + math.cos(a) * r, c[1], c[2] + math.sin(a) * r) if plane == 'xz' else (c[0], c[1] + math.cos(a) * r, c[2] + math.sin(a) * r))
    return tube(name, pts, rad, m, seg)

# ---- rocking chair for the porch: slatted back, curved arms, two bowed runners, a folded wool blanket on the seat
x = 6
rk = item('Prop_rocker', x)
WOOL, WOOLS = mat('RockerWool', 0xB04A3A, .95), mat('RockerWoolStripe', 0xE8D3A8, .95)
for sx in (-1, 1):   # runners: a shallow bow along Y
    put(tube('RockerRunner', [(x + sx * .27, t * .46, .035 + .08 * t * t) for t in [i / 8 - 1 + i / 8 for i in range(9)]], .02, WDD, seg=6), rk)
    for sy in (-1, 1):   # legs from the runner up to the seat
        t = sy * .62; zr = .035 + .08 * t * t * .8
        put(box('RockerLeg', (.045, .045, .42 - zr), (x + sx * .26, sy * .26, zr + (.42 - zr) / 2), WD, bevel=.006), rk)
put(box('RockerSeat', (.58, .52, .05), (x, 0, .44), WDL, bevel=.01), rk)
for sx in (-1, 1):
    put(box('RockerBackPost', (.045, .045, .6), (x + sx * .26, .24, .75), WD, bevel=.006, rot=(math.radians(-8), 0, 0)), rk)
    put(box('RockerArmPost', (.04, .04, .24), (x + sx * .29, -.2, .56), WD, bevel=.005), rk)
    put(box('RockerArm', (.06, .46, .04), (x + sx * .29, .0, .69), WDL, bevel=.008), rk)
for k in range(4):   # back slats, leaning back with the posts
    z = .56 + k * .12
    put(box('RockerSlat', (.5, .025, .075), (x, .24 + (z - .45) * .14, z), WDL, bevel=.006, rot=(math.radians(-8), 0, 0)), rk)
put(box('RockerTopRail', (.58, .04, .09), (x, .24 + .52 * .14 + .02, 1.08), WD, bevel=.01, rot=(math.radians(-8), 0, 0)), rk)
put(box('RockerCushion', (.5, .44, .06), (x, -.01, .495), WOOL, bevel=.025), rk)   # one plump wool seat cushion, a cream stripe across its front
put(box('RockerCushionStripe', (.46, .012, .014), (x, -.01 - .225, .5), WOOLS, bevel=.004), rk)
for sx in (-1, 1): put(box('RockerCushionTie', (.012, .05, .012), (x + sx * .22, .2, .52), WOOLS), rk)   # ties round the back posts

# ---- coir boot mat at the front door
x = 9
bm = item('Prop_bootmat', x)
COIR, COIRD, LEATH, SOLE, FUR = mat('MatCoir', 0x8A6A3F, .98), mat('MatCoirDark', 0x5E4528, .98), mat('BootLeather', 0x6B3F25, .7), mat('BootSole', 0x25201C, .9), mat('BootFur', 0xE9E2D2, .95)
put(box('BootMat', (.9, .52, .035), (x, 0, .0175), COIR, bevel=.008), bm)
put(box('BootMatEdgeF', (.9, .04, .038), (x, -.24, .019), COIRD), bm); put(box('BootMatEdgeB', (.9, .04, .038), (x, .24, .019), COIRD), bm)
for sx in (-1, 1):
    put(box('BootMatEdgeS', (.04, .52, .038), (x + sx * .43, 0, .019), COIRD), bm)
for k in range(5): put(box('BootMatStripe', (.78, .02, .037), (x, -.16 + k * .08, .0185), COIRD), bm)
# (the boots that stood on it were taken out: Kevin wanted the porch without them)

# ---- bird feeder on a post: a roofed tray with seed ("FeederSeed" shows while it's filled), snow on the roof, a perch
x = 12
fd = item('Prop_feeder', x)
put(box('FeederPost', (.07, .07, 1.5), (x, 0, .75), WD, bevel=.008), fd)
put(box('FeederTray', (.4, .34, .035), (x, 0, 1.42), WDL, bevel=.006), fd)
for sx in (-1, 1):
    put(box('FeederSide', (.025, .34, .05), (x + sx * .1925, 0, 1.45), WD), fd)
    put(box('FeederPost2', (.03, .03, .26), (x + sx * .17, -.14, 1.56), WD), fd); put(box('FeederPost2', (.03, .03, .26), (x + sx * .17, .14, 1.56), WD), fd)
put(box('FeederLip', (.4, .025, .05), (x, -.1925, 1.45), WD), fd); put(box('FeederLip', (.4, .025, .05), (x, .1925, 1.45), WD), fd)
for sx in (-1, 1):   # gable roof
    put(box('FeederRoof', (.28, .42, .025), (x + sx * .115, 0, 1.755), WDD, bevel=.005, rot=(0, math.radians(sx * 26), 0)), fd)
put(blob('FeederRoofSnow', [{'co': (x + sx * .1, 0, 1.79), 'r': .05, 'size': (2.0, 2.6, .35)} for sx in (-1, 1)], SNOWW, res=.01, ratio=.5), fd)
put(blob('FeederSeed', [{'co': (x - .09 + k * .09, (k % 2) * .05 - .025, 1.46), 'r': .06, 'size': (1.3, 1.2, .35)} for k in range(3)], mat('FeederSeedMat', 0xC9A050, .9), res=.01, ratio=.5), fd)
put(tube('FeederHook', [(x, 0, 1.9), (x, 0, 1.96), (x + .05, 0, 2.0)], .006, IRN, seg=5), fd)
put(box('FeederPerch', (.36, .02, .02), (x, -.2, 1.4), WD), fd)

# ---- fire pit in the yard: two courses of rounded stones (some snow-capped) round a bed of pale ash, charred logs and
#      coals, a teepee of round bark logs with birch-bark curls and kindling at its foot ("PitFlame" marks the fire), a
#      little stack of spare logs, and three log-round seats ("PitSeat0..2"): bark ridges, end grain with rings and a
#      crack, two with a cushion of snow, one with a folded wool blanket.
x = 15
fp = item('Prop_firepit', x)
STONE, STONED, STONEL = mat('PitStone', 0x7D8791, .95), mat('PitStoneDark', 0x5C6671, .95), mat('PitStoneLight', 0x99A2AB, .95)
ASH, ASHL, CHAR, CHARE, EMBER = mat('PitAsh', 0x2A2523, 1.0), mat('PitAshLight', 0x6F6863, 1.0), mat('PitChar', 0x1D1816, .95), mat('PitCharEnd', 0x3B2A21, .9), mat('PitEmber', 0x8A3218, .8)
LOGEND, LRING2, BARK, BARK2, BIRCH = mat('PitLogEnd', 0xC59C68, .8), mat('PitLogRing', 0xA57C4C, .85), mat('PitBark', 0x6A4A31, .9), mat('PitBark2', 0x7A5638, .9), mat('PitBirch', 0xE6DCCB, .8)
def rnd(i, k=1.0): return ((i * 7919 + k * 104729) % 1000) / 1000.0   # a steady scatter, the same every build
for course, (n, rad, z0, sc) in enumerate(((16, .6, .05, 1.0), (11, .55, .12, .78))):   # the bottom course, then a smaller one sitting in its gaps
    for i in range(n):
        a = (i + course * .5) / n * 2 * math.pi
        r_ = rad + (rnd(i, course) - .5) * .05
        m = (STONE, STONED, STONEL)[(i * 2 + course) % 3]
        put(ico('PitStone', .1 * sc * (.85 + rnd(i, 3 + course) * .35), (x + math.cos(a) * r_, math.sin(a) * r_, z0 + rnd(i, 5) * .015), m,
                scale=(1.15 + rnd(i, 7) * .2, .85 + rnd(i, 9) * .15, .62 + rnd(i, 11) * .12), sub=1, rot=(rnd(i, 13) * .4, rnd(i, 15) * .3, a + rnd(i, 17))), fp)
        if course == 0 and i % 2 == 0:   # snow lies on the outer, cooler side of every other stone
            put(blob('PitStoneSnow', [{'co': (x + math.cos(a) * (r_ + .03), math.sin(a) * (r_ + .03), z0 + .06), 'r': .045, 'size': (1.5, 1.1, .4)}], SNOWW, res=.016, ratio=.5), fp)
put(cone('PitAsh', .5, .52, .03, (x, 0, .025), ASH, verts=16), fp)
put(ico('PitAshMound', .3, (x + .02, -.01, .02), ASHL, scale=(1.15, 1.0, .13), sub=1, rot=(0, 0, .4)), fp)   # a low faceted heap of pale ash
for k, ang in enumerate((20, 80, 140)):   # charred logs across the bed, burnt dark at the ends
    rr = .05 - k * .004
    put(cone('PitLog', rr, rr * .9, .6, (x, 0, .07 + k * .03), CHAR, verts=8, rot=(0, math.radians(90), math.radians(ang))), fp)
    for sd in (1, -1):
        ex, ey = math.cos(math.radians(ang)) * .3 * sd, math.sin(math.radians(ang)) * .3 * sd
        put(cone('PitLogEnd', rr * .92, rr * .92, .01, (x + ex, ey, .07 + k * .03), CHARE, verts=8, rot=(0, math.radians(90), math.radians(ang))), fp)
for i in range(6):   # coals and a few dull embers in the ash
    a = i * 2.4; r_ = .12 + rnd(i, 21) * .26
    put(ico('PitCoal', .028 + rnd(i, 23) * .02, (x + math.cos(a) * r_, math.sin(a) * r_, .045), EMBER if i % 3 == 0 else CHAR, scale=(1.3, 1.0, .6), sub=1, rot=(0, 0, a)), fp)
L, TIP = .84, math.asin(.3 / .84)   # the bonfire: round logs stood up in a teepee, bases on a ring, tops leaning together
for k in range(6):
    a = k / 6 * 2 * math.pi + .2
    rr = .045 + rnd(k, 31) * .012
    mx, my = x + math.cos(a) * .16, math.sin(a) * .16
    put(cone('PitTeepee', rr, rr * .72, L, (mx, my, .05 + L * math.cos(TIP) / 2), BARK if k % 2 else BARK2, verts=7, rot=(TIP, 0, a - math.pi / 2)), fp)
for k in range(7):   # kindling and curls of birch bark tucked in at the foot
    a = k / 7 * 2 * math.pi + .7
    put(cone('PitKindling', .012, .007, .3, (x + math.cos(a) * .21, math.sin(a) * .21, .1), LOGEND if k % 2 else BARK2, verts=4, rot=(math.radians(60), 0, a - math.pi / 2)), fp)
for k in range(3):
    a = k / 3 * 2 * math.pi + 1.1
    put(torus('PitBirchCurl', .035, .009, (x + math.cos(a) * .12, math.sin(a) * .12, .07), BIRCH, rot=(math.radians(90), 0, a), seg=7, ring=3), fp)
put(empty('PitFlame', (x, 0, .3)), fp)
sa = math.radians(60)   # spare logs stacked against the ring, between two seats: bark, end grain and a ring at each end
for k, (u, h) in enumerate(((-.075, 0), (.075, 0), (0, .12))):
    rr = .065 + rnd(k, 41) * .01; L2 = .5
    cx, cy = x + math.cos(sa) * .92 + math.cos(sa + math.pi / 2) * 0, math.sin(sa) * .92
    ox, oy = math.cos(sa) * u, math.sin(sa) * u   # side by side, across the radius
    rot = (0, math.radians(90), sa + math.pi / 2)
    put(cone('PitSpareLog', rr, rr * .97, L2, (cx + ox, cy + oy, rr + h), BARK if k % 2 else BARK2, verts=9, rot=rot), fp)
    tx, ty = math.cos(sa + math.pi / 2), math.sin(sa + math.pi / 2)
    for sd in (1, -1):
        e = sd * (L2 / 2 + .001)
        put(cone('PitSpareEnd', rr * .9, rr * .9, .012, (cx + ox + tx * e, cy + oy + ty * e, rr + h), LOGEND, verts=9, rot=rot), fp)
        put(torus('PitSpareRing', rr * .5, .006, (cx + ox + tx * (e + sd * .007), cy + oy + ty * (e + sd * .007), rr + h), LRING2, rot=rot, seg=7, ring=3), fp)
put(blob('PitSpareSnow', [{'co': (x + math.cos(sa) * .92, math.sin(sa) * .92, .26), 'r': .07, 'size': (2.0, 1.2, .3)}], SNOWW, res=.018, ratio=.5), fp)
# the seats: little log rounds cut from the same old pine as the chopping stump (Item_stump in build_items.py), in its
# materials (ridged bark with dark furrows, a sawn top with growth rings and a darker heart, drying cracks), but sat on:
# shorter and slimmer, a straight round with only small root nubs, the sawn top worn into a shallow dish.
SB, SBD = mat('StumpBark', 0x5A3B27, .95), mat('StumpBarkDark', 0x3F2A1C, .95)
SR, SRD, SH = mat('StumpRing', 0xC99A62, .8), mat('StumpRingDark', 0xAE7E4C, .8), mat('StumpHeart', 0x8E5E36, .8)
SC = mat('StumpCrack', 0x2A1A10, 1.0)
def obj_from(name, verts, faces, mats, face_mat=None):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for m_ in mats: o.data.materials.append(m_)
    if face_mat:
        for i_, p_ in enumerate(o.data.polygons): p_.material_index = face_mat(i_)
    return o
def seat_round(seat, cx, cy, k):
    rs = random.Random(30 + k)
    TOP, SEG, NZ, R0 = .43, 22, 7, .205
    ridge = [rs.uniform(-.009, .009) for _ in range(SEG)]
    def rr(z, j):
        r = R0 + ridge[j] + .004 * math.sin(j * 2.3 + z * 9)
        if z < .07: r += .025 * (1 - z / .07) ** 2      # a little flare where it was cut near the ground
        if z > TOP - .025: r -= .007 * (z - (TOP - .025)) / .025   # the sawn edge is worn round
        return r
    bv, bf, bm = [], [], []
    for i_ in range(NZ + 1):
        z = TOP * i_ / NZ
        for j in range(SEG):
            a_ = j / SEG * 2 * math.pi; r = rr(z, j); bv.append((cx + math.cos(a_) * r, cy + math.sin(a_) * r, z))
    for i_ in range(NZ):
        for j in range(SEG):
            j1 = (j + 1) % SEG; bf.append((i_ * SEG + j, i_ * SEG + j1, (i_ + 1) * SEG + j1, (i_ + 1) * SEG + j)); bm.append(1 if ridge[j] < -.003 else 0)
    put(obj_from('PitSeatBark', bv, bf, [SB, SBD], face_mat=lambda i_: bm[i_]), seat)
    RINGS = 7; tv, tf, tm = [(cx + .008, cy - .005, TOP - .012)], [], []   # dished: the middle sits 12 mm low
    for ri in range(1, RINGS + 1):
        f = ri / RINGS
        for j in range(SEG):
            a_ = j / SEG * 2 * math.pi; r = rr(TOP, j) * f * (1 + .03 * math.sin(a_ * 3 + ri)) if ri < RINGS else rr(TOP, j)   # the outer ring IS the bark's top edge: a gap there showed into the hollow round
            tv.append((cx + math.cos(a_) * r + .008 * (1 - f), cy + math.sin(a_) * r - .005 * (1 - f), TOP - .012 * (1 - f * f) + (.0008 * (ri % 2) if ri < RINGS else 0)))
    for j in range(SEG): tf.append((0, 1 + j, 1 + (j + 1) % SEG)); tm.append(2)
    for ri in range(RINGS - 1):
        b0, b1 = 1 + ri * SEG, 1 + (ri + 1) * SEG
        for j in range(SEG): tf.append((b0 + j, b1 + j, b1 + (j + 1) % SEG, b0 + (j + 1) % SEG)); tm.append(2 if ri < 2 else (ri % 2))
    put(obj_from('PitSeatTop', tv, tf, [SR, SRD, SH], face_mat=lambda i_: tm[i_]), seat)
    for c_, (a_, L0, L1) in enumerate(((.4 + k, .04, .19), (2.9 + k, .06, .15))):   # drying cracks out from the heart
        cv = []
        for t, wd in ((0, .001), (.5, .005), (1, .0015)):
            r = L0 + (L1 - L0) * t; ca, sa = math.cos(a_ + t * .12), math.sin(a_ + t * .12)
            z = TOP - .012 * (1 - (r / R0) ** 2) + .0025
            cv += [(cx + ca * r - sa * wd, cy + sa * r + ca * wd, z), (cx + ca * r + sa * wd, cy + sa * r - ca * wd, z)]
        put(obj_from('PitSeatCrack', cv, [(0, 1, 3, 2), (2, 3, 5, 4)], [SC]), seat)
    for c_, a_ in enumerate((.5 + k, 2.6 + k, 4.4 + k)):   # small root nubs going into the snow
        ca, sa = math.cos(a_), math.sin(a_)
        els = [{'co': (cx + ca * r, cy + sa * r, z), 'r': r2, 'size': (1, 1, .75)} for r, z, r2 in ((.19, .05, .045), (.24, .02, .036), (.28, .0, .026))]
        put(blob('PitSeatRoot', els, SBD if c_ % 2 else SB, res=.012, ratio=.55), seat)
for k in range(3):
    a = math.radians(90 + k * 120 + 30)
    sx_, sy_ = x + math.cos(a) * 1.5, math.sin(a) * 1.5
    seat = empty('PitSeat%d' % k, (sx_, sy_, 0)); put(seat, fp)
    seat_round(seat, sx_, sy_, k)
    if True:   # a little snow on the far edge, the seat itself brushed clear (the folded blanket on seat 1 read as a stray box: removed)
        put(blob('PitSeatSnow', [{'co': (sx_ + math.cos(a) * .13, sy_ + math.sin(a) * .13, .43), 'r': .055, 'size': (1.6, 1.1, .3)}], SNOWW, res=.016, ratio=.5), seat)
    for c_, b_ in enumerate((a + 2.4, a + 3.1)):   # snow banked against the foot, like the stump's
        put(blob('PitSeatFootSnow', [{'co': (sx_ + math.cos(b_) * .24, sy_ + math.sin(b_) * .24, .0), 'r': .06 * (1 - c_ * .25), 'size': (1.5, 1.0, .55)}], SNOWW, res=.016, ratio=.6), seat)

# ---- boulders and a berry shrub, half-buried in snow: three boulder shapes and a shrub, each with a cap of snow
ROCK, ROCKD, BUSH, BUSHD, BERRY = mat('BoulderGrey', 0x6F7C8C, .95), mat('BoulderDark', 0x56626F, .95), mat('ShrubGreen', 0x335A3F, .95), mat('ShrubDark', 0x264630, .95), mat('ShrubBerry', 0xC0392B, .6)
def rocks(root, x, parts, m):   # faceted lumps (flattened icospheres, like the game's other rocks), each with a snow cap
    for i, (dx, dy, r, sx_, sy_, sz_, rz) in enumerate(parts):
        z = r * sz_ * .78
        put(ico('Boulder', r, (x + dx, dy, z), m if i % 2 == 0 else ROCKD, scale=(sx_, sy_, sz_), sub=1, rot=(.1 * i, .08 * i, rz)), root)
        put(ico('BoulderSnow', r * .72, (x + dx, dy, z + r * sz_ * .62), SNOWW, scale=(sx_ * .95, sy_ * .95, .36), sub=1, rot=(0, 0, rz)), root)
x = 18
b1 = item('Prop_boulder1', x); rocks(b1, x, ((0, 0, .46, 1.25, 1.0, .85, .3), (.42, .14, .3, 1.0, 1.0, .8, 1.1), (-.38, -.16, .26, 1.1, 1.0, .75, 2.0)), ROCK)
x = 20
b2 = item('Prop_boulder2', x); rocks(b2, x, ((0, 0, .28, 1.3, 1.0, .7, .5), (.3, .08, .17, 1.0, 1.0, .8, 1.4)), ROCKD)
x = 22
b3 = item('Prop_boulder3', x); rocks(b3, x, ((-.55, 0, .3, 1.1, 1.0, .85, .2), (.1, .1, .5, 1.2, 1.1, .9, 1.3), (.72, -.08, .24, 1.0, 1.0, .8, 2.5), (.05, -.42, .2, 1.0, 1.0, .7, .7)), ROCK)
def join_as(objs, name):
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name; return j
x = 25
sh = item('Prop_shrub', x)
# a plump, rounded juniper bush: overlapping leafy domes (icospheres pushed in and out with noise, so the outline is
# bumpy like foliage), three greens with lighter tips on the top lumps, clusters of red berries tucked in the front, soft
# snow pillows sitting in the hollows on top, a couple of bare twigs and a little snow skirt round the foot
from mathutils import noise as _sn
BUSHL = mat('ShrubLight', 0x4F7D4E, .95)
def leafy(name, r, c, m, scale, seed, amp=.13):
    o = ico(name, r, c, m, scale=scale, sub=3)
    for v in o.data.vertices:
        d = v.co.copy(); n = d.normalized()   # local to the lump's centre (ico keeps its location)
        v.co = d * (1 + amp * _sn.noise(n * 3.2 + Vector((seed, seed * .7, 0))) + amp * .5 * _sn.noise(n * 7 + Vector((0, seed, 0))))
    o.data.update(); return o
LUMPS = ((0, .02, .32, .38, BUSH), (.34, .06, .25, .29, BUSHD), (-.33, -.02, .26, .3, BUSHD), (.12, .22, .3, .27, BUSH),
         (-.14, -.2, .24, .25, BUSHL), (.03, -.04, .52, .26, BUSHL), (.26, -.2, .2, .22, BUSH), (-.2, .2, .28, .24, BUSH))
parts = []
for i, (dx, dy, dz, r, m) in enumerate(LUMPS):
    parts.append(leafy('ShrubClump', r, (x + dx, dy, dz), m, (1.0, 1.0, .88), i * 1.3))
    if dz > .25:   # a soft pillow of snow on the upper lumps, sunk into the foliage
        parts.append(leafy('ShrubSnow', r * .6, (x + dx * 1.02, dy, dz + r * .64), SNOWW, (1.0, 1.0, .42), i * 2.1 + 5, amp=.06))
for k, (dx, dy, dz) in enumerate(((.16, -.31, .4), (-.22, -.28, .3), (.42, -.14, .27), (-.44, -.1, .22), (.02, -.34, .2), (.32, -.3, .18), (-.05, -.29, .52))):
    for b in range(3):   # berries in threes
        a = b * 2.1 + k
        parts.append(ico('ShrubBerry', .024, (x + dx + math.cos(a) * .022, dy - .012, dz + math.sin(a) * .022), BERRY, sub=2))
for (dx, dy, a) in ((.45, .05, .5), (-.47, .1, 2.6)):   # bare twigs poking out low
    parts.append(tube('ShrubTwig', [(x + dx, dy, .12), (x + dx + math.cos(a) * .1, dy + math.sin(a) * .05, .2), (x + dx + math.cos(a) * .16, dy + math.sin(a) * .08, .3)], .008, WDD, seg=5))
parts.append(blob('ShrubSkirt', [{'co': (x + a_, b_, 0), 'r': r_, 'size': (2.2, 1.8, .4)} for (a_, b_, r_) in ((0, -.3, .2), (.4, -.15, .16), (-.4, -.1, .17), (.2, .3, .15))], SNOWW, res=.02, ratio=.4))
for o in parts:
    if o.name.startswith('ShrubSnow') or o.name.startswith('ShrubBerry'): select_only(o); bpy.ops.object.shade_smooth()
put(join_as(parts, 'ShrubAll'), sh)

# ---- signpost out in the yard: a post with two carved arrow boards, snow on top and on the boards
x = 28
sp = item('Prop_signpost', x)
put(box('SignPost', (.12, .12, 2.1), (x, 0, 1.05), WD, bevel=.012), sp)
put(box('SignPostCap', (.17, .17, .05), (x, 0, 2.125), WDD, bevel=.01), sp)
put(blob('SignPostSnow', [{'co': (x, 0, 2.18), 'r': .09, 'size': (1.1, 1.1, .45)}], SNOWW, res=.012, ratio=.5), sp)
for nm, z, d, word in (('A', 1.78, 1, 'POND'), ('B', 1.46, -1, 'WOODS')):
    bx = x + d * .38
    put(box('SignBoard' + nm, (.76, .045, .2), (bx, 0, z), WDL, bevel=.012), sp)
    put(box('SignTip' + nm, (.14, .045, .14), (x + d * .78, 0, z), WDL, bevel=.008, rot=(0, math.radians(45), 0)), sp)
    for sy in (-1, 1):
        text_on(word, .12, (bx - d * .02, sy * .028, z), (math.pi / 2, 0, 0 if sy < 0 else math.pi), CREAM, sp)
    put(blob('SignBoardSnow' + nm, [{'co': (bx + k * .1, 0, z + .105), 'r': .04, 'size': (1.6, 1.0, .4)} for k in range(-2, 3)], SNOWW, res=.01, ratio=.5), sp)

# ---- ice-fishing hut: a little board-and-batten shanty on two sled runners (it gets dragged out onto the ice), a
#      gable roof of corrugated tin under a cap of snow with icicles on the eaves, cream corner and rake trim, a plank
#      door with a Z brace, a warm window, an iron stovepipe ("HutSmoke" at its top), and out front a tip-up flag over a
#      hole, an upturned bucket for a seat and an ice auger leaning on the wall. Faces -Y (the game's +Z).
def xz_wall(name, outline, y, th, m):   # a flat wall from an (x, z) outline, th thick round y; the outline may be concave
    n = len(outline); vs = [(px, y + s, pz) for s in (-th / 2, th / 2) for (px, pz) in outline]
    fs = [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    if me.polygons[0].normal.y > 0:
        for p_ in me.polygons: p_.flip()
    me.update(); o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m); return o
def join_as(objs, name):
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name; return j
x = 31
ih = item('Prop_icehut', x)
HUTR, HUTB, HUTT, TIN, TIN2, PANE = mat('HutRed', 0xA8402F, .8), mat('HutBatten', 0x8A3326, .85), mat('HutTrim', 0xF1DDAE, .7), mat('HutTin', 0x9AA4AE, .45), mat('HutTinDark', 0x76808A, .5), mat('HutWindow', 0xFFC878, .4)
ICE = mat('HutIcicle', 0xD8ECF6, .15)
HW, HD, Z0, HH = 1.5, 1.3, .12, 1.3            # width (x), depth (y), floor height on the runners, wall height
ZT = Z0 + HH; PITCH = math.radians(30); HR = ZT + HW / 2 * math.tan(PITCH)
DX0, DX1, DZ = -.58, -.06, Z0 + 1.08           # the door, left of centre
WX, WZ, WW, WH = .36, Z0 + .82, .34, .3        # the front window, right of the door
walls, roof, yard = [], [], []
def gable_top(px): return ZT + (HW / 2 - abs(px)) * math.tan(PITCH)
front = [(-HW / 2, Z0), (DX0, Z0), (DX0, DZ), (DX1, DZ), (DX1, Z0), (HW / 2, Z0), (HW / 2, ZT), (0, HR), (-HW / 2, ZT)]
walls.append(xz_wall('HutFront', front, -HD / 2 + .03, .06, HUTR))
walls.append(xz_wall('HutBack', [(-HW / 2, Z0), (HW / 2, Z0), (HW / 2, ZT), (0, HR), (-HW / 2, ZT)], HD / 2 - .03, .06, HUTR))
for sx in (-1, 1): walls.append(box('HutSide', (.06, HD - .02, HH), (x + sx * (HW / 2 - .03), 0, Z0 + HH / 2), HUTR))
walls.append(box('HutFloor', (HW + .04, HD + .04, .05), (x, 0, Z0 - .02), WDD, bevel=.008))
walls.append(box('HutInside', (HW - .14, HD - .14, .02), (x, 0, Z0 + .02), mat('HutDark', 0x2A1A14, 1.0)))   # dark floor seen past the door
for o in walls[:2]: o.location.x += x
# battens: cream-free darker strips every ~19 cm, front and back up to the gable line, sides up to the eaves
for sy in (-1, 1):
    for k in range(9):
        px = -HW / 2 + .1 + k * (HW - .2) / 8
        if sy < 0 and DX0 - .03 < px < DX1 + .03: continue
        if sy < 0 and abs(px - WX) < WW / 2 + .04:   # under and over the window only
            for (a_, b_) in ((Z0, WZ - WH / 2 - .05), (WZ + WH / 2 + .05, gable_top(px) - .03)):
                walls.append(box('HutBatten', (.035, .02, b_ - a_), (x + px, sy * (HD / 2 + .01), (a_ + b_) / 2), HUTB))
            continue
        top = gable_top(px) - .03
        walls.append(box('HutBatten', (.035, .02, top - Z0), (x + px, sy * (HD / 2 + .01), (Z0 + top) / 2), HUTB))
    for k in range(7):
        py = -HD / 2 + .12 + k * (HD - .24) / 6
        walls.append(box('HutBatten', (.02, .035, HH - .02), (x + sy * (HW / 2 + .01), py, Z0 + HH / 2), HUTB))
# cream trim: corner boards, a band under the eaves, rake boards up the gables, the door frame
for sx in (-1, 1):
    for sy in (-1, 1): walls.append(box('HutCorner', (.07, .07, HH + .02), (x + sx * (HW / 2 - .005), sy * (HD / 2 - .005), Z0 + HH / 2), HUTT, bevel=.008))
    for sy in (-1, 1):
        L = HW / 2 / math.cos(PITCH) + .1
        walls.append(box('HutRake', (L, .04, .09), (x + sx * (HW / 4 + .02), sy * (HD / 2 + .025), (ZT + HR) / 2 + .03), HUTT, rot=(0, sx * PITCH, 0), bevel=.006))
for sx in (-1, 1): walls.append(box('HutSkirt', (.04, HD + .1, .08), (x + sx * (HW / 2 + .02), 0, Z0 + .04), HUTT, bevel=.006))
for xx in (DX0 - .03, DX1 + .03): walls.append(box('HutDoorFrame', (.06, .05, DZ - Z0 + .03), (x + xx, -HD / 2 - .005, (Z0 + DZ) / 2 + .015), HUTT, bevel=.006))
walls.append(box('HutDoorFrame', (DX1 - DX0 + .18, .05, .07), (x + (DX0 + DX1) / 2, -HD / 2 - .005, DZ + .035), HUTT, bevel=.006))
# the door: three planks set just inside the frame, two rails and a Z, an iron latch
DWD = DX1 - DX0
for j in range(3): walls.append(box('HutDoor', (DWD / 3 - .006, .04, DZ - Z0 - .02), (x + DX0 + DWD / 6 + j * DWD / 3, -HD / 2 + .035, (Z0 + DZ) / 2), WD, bevel=.005))
for zz in (Z0 + .2, DZ - .2): walls.append(box('HutDoorRail', (DWD - .04, .025, .08), (x + (DX0 + DX1) / 2, -HD / 2 + .005, zz), WDD, bevel=.005))
walls.append(box('HutDoorZ', (.06, .025, DZ - Z0 - .45), (x + (DX0 + DX1) / 2, -HD / 2 + .005, (Z0 + DZ) / 2), WDD, rot=(0, -math.atan2(DWD - .1, DZ - Z0 - .45), 0)))
walls.append(box('HutLatch', (.12, .02, .025), (x + DX1 - .08, -HD / 2 - .012, Z0 + .58), IRN))
walls.append(box('HutLatchKnob', (.03, .04, .03), (x + DX1 - .05, -HD / 2 - .03, Z0 + .58), IRN, bevel=.008))
# the window: a warm pane set back, a cream frame with a cross bar, a snowy sill
walls.append(box('HutWin', (WW, .02, WH), (x + WX, -HD / 2 + .01, WZ), PANE))
for (w, h, dx, dz) in ((WW + .08, .05, 0, WH / 2 + .02), (.05, WH + .06, WW / 2 + .02, 0), (.05, WH + .06, -WW / 2 - .02, 0), (.025, WH, 0, 0), (WW, .025, 0, 0)):
    walls.append(box('HutWinFrame', (w, .04, h), (x + WX + dx, -HD / 2 - .01, WZ + dz), HUTT))
walls.append(box('HutSill', (WW + .14, .08, .04), (x + WX, -HD / 2 - .03, WZ - WH / 2 - .04), HUTT, bevel=.006))
walls.append(blob('HutSillSnow', [{'co': (x + WX + k * .1, -HD / 2 - .035, WZ - WH / 2 - .015), 'r': .03, 'size': (2.0, 1.4, .5)} for k in range(-1, 2)], SNOWW, res=.008, ratio=.5))
# the runners: two rounded skids under the floor, curling up at the front, with cross-boards
for sx in (-1, 1):
    pts = [(x + sx * .55, HD / 2 + .1, .05)] + [(x + sx * .55, -HD / 2 + .05 - .22 * math.sin(t * math.pi / 2), .05 + .22 * (1 - math.cos(t * math.pi / 2))) for t in (0, .25, .5, .75, 1)]
    walls.append(tube('HutRunner', pts, .045, WDD, seg=7))
# roof: two slopes of corrugated tin (ribs down the slope), a ridge cap, snow over most of it, icicles on both eaves
RL = HW / 2 / math.cos(PITCH) + .16; RD = HD + .32
for sx in (-1, 1):
    cx, cz = x + sx * (RL / 2 - .06) * math.cos(PITCH), HR + .04 - (RL / 2 - .06) * math.sin(PITCH)
    roof.append(box('HutRoof', (RL, RD, .03), (cx, 0, cz), TIN, rot=(0, sx * PITCH, 0)))
    for j in range(15):
        roof.append(box('HutRoofRib', (RL, .025, .02), (cx - sx * .02 * math.sin(PITCH), -RD / 2 + .04 + j * (RD - .08) / 14, cz + .02 * math.cos(PITCH)), TIN2, rot=(0, sx * PITCH, 0)))
    roof.append(box('HutRoofSnow', (RL - .2, RD - .06, .08), (cx - sx * (.09 * math.cos(PITCH) + .05 * math.sin(PITCH)), 0, cz + .07 * math.cos(PITCH) + .05 * math.sin(PITCH)), SNOWW, rot=(0, sx * PITCH, 0), bevel=.03))
    ex = x + sx * (RL - .06) * math.cos(PITCH); ez = HR + .04 - (RL - .06) * math.sin(PITCH) - .02
    for j in range(9):   # icicles hanging off the eave, uneven lengths
        ln = .06 + ((j * 7 + (sx > 0) * 3) % 5) * .03
        roof.append(cone('HutIcicle', .018, .002, ln, (ex - sx * .02, -RD / 2 + .12 + j * (RD - .24) / 8, ez - ln / 2), ICE, verts=5))
roof.append(box('HutRidge', (.12, RD + .02, .04), (x, 0, HR + .065), TIN2))
roof.append(turned('HutRidgeSnow', (x, -RD / 2 + .02, HR + .1), (x, RD / 2 - .02, HR + .1), [(0, .04), (.06, .07), (.94, .07), (1, .04)], SNOWW, seg=8))
# the stovepipe through the right slope near the back, with a rain cap; HutSmoke just above it
PX, PY = x + .4, .3
pz0 = HR - .4 * math.tan(PITCH)
roof.append(cone('HutPipe', .055, .055, .75, (PX, PY, pz0 + .3), IRN, verts=10))
roof.append(cone('HutPipeCollar', .09, .07, .06, (PX, PY, pz0 + .05), TIN2, verts=10))
for zz in (.25, .5): roof.append(cone('HutPipeBand', .062, .062, .025, (PX, PY, pz0 + zz), IRN, verts=10))
roof.append(cone('HutPipeCap', .1, .02, .07, (PX, PY, pz0 + .78), IRN, verts=10))
for a_ in range(3): roof.append(box('HutPipeLeg', (.012, .012, .07), (PX + math.cos(a_ * 2.1) * .05, PY + math.sin(a_ * 2.1) * .05, pz0 + .71), IRN))
put(empty('HutSmoke', (PX, PY, pz0 + .86)), ih)
# out front: a tip-up over a hole (cross sticks, a spring with an orange flag up: a bite), an upturned bucket, the auger
HX, HY = x - 1.05, -.95
yard.append(cone('HutHole', .1, .1, .012, (HX, HY, .006), mat('HutHoleWater', 0x1E2E3A, .1), verts=12))
yard.append(torus('HutHoleRim', .11, .025, (HX, HY, .01), SNOWW, seg=12, ring=5))
for r_ in (0, math.pi / 2): yard.append(box('HutTipStick', (.5, .025, .02), (HX, HY, .03), WDL, rot=(0, 0, r_ + .3)))
yard.append(tube('HutTipSpring', [(HX, HY, .03), (HX + .02, HY - .01, .2), (HX + .03, HY - .02, .42)], .006, IRN, seg=4))
yard.append(box('HutTipFlag', (.13, .008, .09), (HX + .09, HY - .02, .38), mat('HutFlag', 0xF07A2A, .7)))
BX = x + .95
yard.append(turned('HutBucket', (BX, -.7, .0), (BX, -.7, .3), [(0, .14), (1, .115)], mat('HutBucket', 0x4E87B8, .6), seg=14))
for zz in (.06, .24): yard.append(turned('HutBucketHoop', (BX, -.7, zz - .01), (BX, -.7, zz + .01), [(0, .143 - zz * .085), (1, .143 - zz * .085)], TIN2, seg=14))
yard.append(blob('HutBucketSnow', [{'co': (BX, -.7, .31), 'r': .06, 'size': (1.8, 1.8, .4)}], SNOWW, res=.01, ratio=.5))
AX, AY = x + HW / 2 + .1, .15   # the auger leaning on the right wall: a T handle, the shaft, a spiral blade at the foot
lean = Vector((-.12, 0, 1)).normalized(); a0 = Vector((AX + .14, AY, 0))
yard.append(tube('HutAugerShaft', [tuple(a0 + lean * t) for t in (0, .5, 1.05)], .016, IRN, seg=6))
hc = a0 + lean * 1.05
yard.append(tube('HutAugerHandle', [(hc.x, hc.y - .2, hc.z), (hc.x, hc.y, hc.z), (hc.x, hc.y + .2, hc.z)], .018, WDD, seg=6))
yard.append(tube('HutAugerBlade', [tuple(a0 + lean * (.04 + t * .32) + Vector((math.cos(t * 18) * .055, math.sin(t * 18) * .055, 0))) for t in [i / 30 for i in range(31)]], .012, TIN2, seg=4))
# drifts banked against the walls and runners
yard.append(blob('HutDrift', [{'co': (x + a_, b_, 0), 'r': r_, 'size': (2.6, 1.5, .5)} for (a_, b_, r_) in ((-.5, HD / 2 + .12, .26), (.35, HD / 2 + .14, .28), (HW / 2 + .1, -.3, .22), (-HW / 2 - .1, .3, .24), (.55, -HD / 2 - .1, .16))], SNOWW, res=.02, ratio=.4))
put(join_as(walls, 'HutWalls'), ih); put(join_as(roof, 'HutRoofAll'), ih); put(join_as(yard, 'HutYard'), ih)

# ---- icicles: a 4.4 m eave strip of ice spikes (the game lays them along the roof edges)
x = 0
ic = item('Prop_icicles', x)
ICE = mat('IcicleIce', 0xCFE8F5, .12)
put(box('IcicleSnowLip', (4.4, .06, .035), (x, 0, .018), ICE, bevel=.008), ic)
for i in range(30):
    t = (i + .5) / 30; h = .1 + .24 * abs(math.sin(i * 2.7 + 1.3)) * (.5 + .5 * math.sin(i * .9)) ** 2 + .05 * ((i * 7) % 3)
    put(cone('Icicle', .004, .018 + .01 * ((i * 5) % 3), h, (x - 2.2 + t * 4.4 + .02 * math.sin(i * 3), 0, -h / 2), ICE, verts=5), ic)

# ---- wind chimes: a ring on a short hook, five tubes of different lengths, a clapper and a sail ("Chime0..4" pivots)
x = 3
wc = item('Prop_chimes', x)
BRASS = mat('ChimeBrass', 0xC9A24A, .3)
put(cone('ChimeEye', .022, .022, .012, (x, 0, -.006), IRN, verts=8), wc)   # a screw plate flush under the porch roof: origin = the roof's underside
put(torus('ChimeEyeRing', .014, .004, (x, 0, -.026), IRN, rot=(math.pi / 2, 0, 0), seg=8, ring=4), wc)
put(tube('ChimeHook', [(x, 0, -.038), (x, 0, -.1)], .004, IRN, seg=4), wc)
for k in range(3):   # three cords from the hook down to the rim of the top
    a = k / 3 * 2 * math.pi + .5
    put(tube('ChimeHang', [(x, 0, -.1), (x + math.cos(a) * .08, math.sin(a) * .08, -.115)], .002, IRN, seg=3), wc)
put(cone('ChimeTop', .12, .1, .03, (x, 0, -.13), WDD, verts=12), wc)
put(torus('ChimeTopRim', .1, .006, (x, 0, -.145), BRASS, seg=16, ring=4), wc)
for k in range(5):
    a = k / 5 * 2 * math.pi; cx, cy = x + math.cos(a) * .07, math.sin(a) * .07; L = .26 + .09 * ((k * 3) % 5) / 4
    pv = empty('Chime%d' % k, (cx, cy, -.145)); put(pv, wc)
    put(tube('ChimeCord', [(cx, cy, -.145), (cx, cy, -.17)], .0018, IRN, seg=4), pv)
    put(cone('ChimeTube', .012, .012, L, (cx, cy, -.17 - L / 2), BRASS, verts=8), pv)
    put(cone('ChimeTubeCap', .013, .013, .006, (cx, cy, -.17 - L), BRASS, verts=8), pv)
put(tube('ChimeClapper', [(x, 0, -.145), (x, 0, -.32)], .003, IRN, seg=4), wc)
put(cone('ChimeBob', .03, .03, .018, (x, 0, -.33), WDD, verts=12), wc)
put(tube('ChimeSailCord', [(x, 0, -.34), (x, 0, -.4)], .002, IRN, seg=4), wc)
put(box('ChimeSail', (.08, .008, .13), (x, 0, -.465), WDL, bevel=.003), wc)
put(box('ChimeSailStar', (.03, .01, .03), (x, 0, -.45), BRASS, rot=(0, math.radians(45), 0)), wc)   # a little brass diamond on the sail

# ---- sled propped against the cabin wall, lying flat around its own origin: two runners curled at the front,
#      slats, a rope loop
x = 34
sl = item('Prop_sled', x)
for sx in (-1, 1):
    put(tube('SledRunner', [(x + sx * .17, -.5 + i * .1, .03 + (.14 * ((i - 10) / 3) ** 2 if i > 10 else 0)) for i in range(14)] + [(x + sx * .17, .5, .0)][:0], .018, IRN, seg=6), sl)
for k in range(8):
    put(box('SledSlat', (.46, .09, .02), (x, -.42 + k * .12, .09), WDL if k % 2 else WD, bevel=.004), sl)
for sx in (-1, 1): put(box('SledBrace', (.03, .9, .03), (x + sx * .17, -.05, .07), WDD), sl)
put(tube('SledRope', [(x - .2, -.55, .12), (x - .1, -.7, .2), (x + .1, -.7, .2), (x + .2, -.55, .12)], .01, mat('SledRope', 0xC8B27E, .95), seg=5), sl)

# ---- a little chickadee: black cap, white cheek, grey back, buff belly. "WingL"/"WingR" pivot at the shoulders.
x = 37
bd = item('Prop_bird', x)
BG, BC, BW, BB, BK = mat('BirdGrey', 0x7C8791, .9), mat('BirdCap', 0x1D1D1F, .9), mat('BirdWhite', 0xEDEDEA, .9), mat('BirdBuff', 0xD7C2A0, .9), mat('BirdBeak', 0xE0A53A, .6)
put(ico('BirdBody', .05, (x, 0, .07), BG, scale=(.9, 1.4, 1.0), sub=2), bd)
put(ico('BirdBelly', .042, (x, -.012, .058), BB, scale=(.9, 1.3, .9), sub=1), bd)
hp = empty('Head', (x, -.035, .1)); put(hp, bd)   # neck pivot: the game turns and dips it (looking about, pecking)
put(ico('BirdHead', .036, (x, -.05, .115), BC, sub=2), hp)
put(ico('BirdCheek', .022, (x, -.062, .104), BW, scale=(1.1, .6, .9), sub=1), hp)
put(cone('BirdBeak', .009, .002, .026, (x, -.088, .112), BK, verts=4, rot=(math.radians(90), 0, 0)), hp)
for sx in (-1, 1):
    put(ico('BirdEye', .007, (x + sx * .026, -.074, .124), BC, sub=1), hp)
for sx in (-1, 1):
    pv = empty('Wing' + ('L' if sx < 0 else 'R'), (x + sx * .042, -.005, .09)); put(pv, bd)
    put(ico('BirdWing', .04, (x + sx * .046, .02, .082), BG, scale=(.3, 1.5, .85), sub=1, rot=(math.radians(-8), 0, math.radians(-sx * 6))), pv)
tp = empty('Tail', (x, .06, .065)); put(tp, bd)   # tail pivot: flicks when it lands and while it sits
put(box('BirdTail', (.03, .07, .012), (x, .095, .06), BG, bevel=.003, rot=(math.radians(-18), 0, 0)), tp)
for sx in (-1, 1): put(tube('BirdLeg', [(x + sx * .015, 0, .03), (x + sx * .015, 0, 0)], .003, IRN, seg=4), bd)

# ---- snowshoe hare, white winter coat: haunches, long ears with dark tips, a puff tail. "Head" pivots for nibbling.
x = 40
hr = item('Prop_hare', x)
HW, HWG, HEAR, HNOSE = mat('HareWhite', 0xF2F2EE, .95), mat('HareGrey', 0xD3D5D6, .95), mat('HareEarTip', 0x3A3532, .9), mat('HareNose', 0xE49A9A, .6)
put(blob('HareBody', [{'co': (x, .04, .16), 'r': .13, 'size': (1.0, 1.5, .95)}, {'co': (x, .13, .14), 'r': .12}], HW, res=.012, ratio=.5), hr)
for sx in (-1, 1):
    put(ico('HareHaunch', .08, (x + sx * .085, .1, .1), HWG, scale=(.7, 1.3, 1.0), sub=1), hr)
    put(ico('HareFoot', .035, (x + sx * .09, -.02, .02), HW, scale=(.8, 1.6, .5), sub=1), hr)
    put(ico('HareFrontLeg', .03, (x + sx * .05, -.1, .06), HW, scale=(.8, .8, 2.0), sub=1), hr)
put(ico('HareTail', .05, (x, .26, .15), HW, sub=1), hr)
hd = empty('Head', (x, -.11, .22)); put(hd, hr)
put(ico('HareHead', .075, (x, -.15, .26), HW, scale=(.9, 1.2, 1.0), sub=2), hd)
put(ico('HareNoseTip', .014, (x, -.23, .255), HNOSE, sub=1), hd)
for sx in (-1, 1):
    put(ico('HareEar', .035, (x + sx * .04, -.1, .38), HW, scale=(.5, .45, 2.4), sub=1, rot=(math.radians(10), math.radians(sx * 9), 0)), hd)
    put(ico('HareEarTip', .02, (x + sx * .048, -.095, .455), HEAR, scale=(.6, .45, 1.2), sub=1), hd)
    put(ico('HareEye', .012, (x + sx * .052, -.195, .285), BC, sub=1), hd)

# ---- natural detail for the yard: dry grass tufts poking up through the snow, and a fallen branch half buried.
#      Each blade is a thin three-sided spike leaning out from the clump's middle; a low snow mound hides the base.
GRASS, GRASSD, GRASSH = mat('GrassDry', 0xC2A564, .95), mat('GrassDryDark', 0x8C7442, .95), mat('GrassSeed', 0xD9C590, .9)
def blade(name, base, a, lean, h, r, m):
    """A dry grass blade: rises almost straight, then bows over outward (angle a) and thins to a point."""
    out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0)); vs, fs, p, seg = [], [], Vector(base), 5
    for i in range(seg):
        k = i / seg; t = lean * (.35 + 1.9 * k * k); w = r * (1 - .8 * k); d = out * math.sin(t) + Vector((0, 0, math.cos(t))); n = out * math.cos(t) - Vector((0, 0, math.sin(t)))
        vs += [tuple(p + side * w), tuple(p + n * w * .45), tuple(p - side * w)]; p = p + d * (h / seg)
        if i: b = 3 * i; fs += [(b - 3 + j, b - 3 + (j + 1) % 3, b + (j + 1) % 3, b + j) for j in range(3)]
    vs.append(tuple(p)); b = 3 * (seg - 1); fs += [(b + j, b + (j + 1) % 3, 3 * seg) for j in range(3)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update(); me.materials.append(m)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    return o, p
def grass_tuft(name, x, n, h0, seed):
    gt = item(name, x); rnd = random.Random(seed)
    put(blob(name + 'Mound', [{'co': (x, 0, .0), 'r': .14, 'size': (1.3, 1.1, .35)}], SNOWW, res=.02, ratio=.45), gt)
    for i in range(n):
        a = i / n * 2 * math.pi + rnd.uniform(-.3, .3); t = rnd.uniform(.15, .55); h = h0 * rnd.uniform(.6, 1.15)
        k = rnd.uniform(.01, .06); base = Vector((x + math.cos(a) * k, math.sin(a) * k, .02))
        b, tip = blade('GrassBlade', base, a, t, h * 1.12, .012, GRASS if i % 3 else GRASSD); put(b, gt)
        if i % 5 == 0: put(ico('GrassSeedHead', .010, tip, GRASSH, scale=(1, 1, 2.2), sub=1, rot=(0, t, a)), gt)
    return gt
grass_tuft('Prop_grassA', 43, 26, .32, 3)
grass_tuft('Prop_grassB', 45, 17, .22, 7)
x = 47
br = item('Prop_branch', x)   # a fallen pine branch half in the snow, two side twigs and a few needle tufts
BRK, NEED = mat('BranchBark', 0x4A3626, .95), mat('BranchNeedle', 0x2E4A34, .95)
put(tube('BranchLimb', [(x - .55, 0, .02), (x - .15, .03, .05), (x + .25, -.02, .04), (x + .6, .02, .02)], .028, BRK, seg=6), br)
for (bx, by, ex, ey) in ((-.2, .02, -.05, .28), (.2, -.01, .42, -.24)):
    put(tube('BranchTwig', [(x + bx, by, .04), (x + ex, ey, .06)], .012, BRK, seg=5), br)
    for k in range(3):   # a splayed spray of needle tufts at the twig's end
        a = math.atan2(ey - by, ex - bx) + (k - 1) * .6
        put(cone('BranchNeedles', .035, .005, .12, (x + ex + math.cos(a) * .05, ey + math.sin(a) * .05, .07), NEED, verts=5, rot=(0, math.radians(75), a)), br)
for k in range(3):
    a = (k - 1) * .6
    put(cone('BranchNeedles', .04, .005, .13, (x + .64 + math.cos(a) * .05, .03 + math.sin(a) * .05, .05), NEED, verts=5, rot=(0, math.radians(78), a)), br)
put(blob('BranchSnow', [{'co': (x - .1, .01, .07), 'r': .07, 'size': (3.6, .9, .4)}, {'co': (x + .35, 0, .06), 'r': .05, 'size': (2.5, .9, .4)}], SNOWW, res=.015, ratio=.5), br)

# ---- the flagstone path from the porch steps to the gate, built around the path's centre (game x 2.35, z 8.225):
#      irregular flat stones, singles and pairs, laid with joints between them, edges chipped and bevelled, tops a little
#      worn and uneven, and small pebbles in the joints. Every stone top stays at or under 3.5 cm, so the path snow
#      (and the prints in it) always covers them until it is shovelled.
import random as _rnd
_rnd.seed(23)
x = 50
ps = item('Prop_pathstones', x)
STONES = [mat('PathStone%d' % i, c, .92) for i, c in enumerate((0xA4A6B0, 0xB2AEA6, 0x9498A2, 0xBAB2A8, 0xA8ABB4, 0x929196, 0xC2C2C6, 0xAEA296))]
PEB = mat('PathPebble', 0x84858C, .9)
def slab(name, outline, th, m, bevel):
    n = len(outline); vs = [(px, py, z) for z in (-th / 2, th / 2) for (px, py) in outline]
    fs = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); coll().objects.link(o); o.data.materials.append(m)
    mod = o.modifiers.new('bev', 'BEVEL'); mod.width = bevel; mod.segments = 2; mod.limit_method = 'ANGLE'
    select_only(o); bpy.ops.object.modifier_apply(modifier=mod.name)
    return o
def flag(cx, cy, w, d, rot):
    n = _rnd.choice((6, 7, 7, 8)); vs = []; a0 = _rnd.uniform(0, 1)
    for k in range(n):   # an angular flag: few corners, uneven sides, pushed out toward a rectangle so neighbours fit
        a = (k + a0) / n * 2 * math.pi + _rnd.uniform(-.22, .22)
        cx_, cy_ = math.cos(a), math.sin(a); sq = 1 / max(abs(cx_), abs(cy_)) ** .55
        rr = _rnd.uniform(.97, 1.12) * sq
        vs.append((cx_ * w / 2 * rr, cy_ * d / 2 * rr))
    for k in range(n):   # a chipped corner here and there
        if _rnd.random() < .3:
            p0, p1 = Vector((*vs[k], 0)), Vector((*vs[(k + 1) % n], 0)); m_ = p0.lerp(p1, .5) * .93
            vs.insert(k + 1, (m_.x, m_.y)); break
    top = .028 + _rnd.uniform(-.004, .005); th = .07
    o = slab('PathStone', vs, th, _rnd.choice(STONES), .012)
    for v in o.data.vertices:   # worn, uneven top: a gentle dome, a slight tilt, a few dips
        if v.co.z > -.001:
            v.co.z += .006 * (1 - (v.co.x / (w / 2)) ** 2) * (1 - (v.co.y / (d / 2)) ** 2) + .004 * v.co.x / w + _rnd.uniform(-.002, .002)
    bpy.context.view_layer.update()
    zmax = max(v.co.z for v in o.data.vertices)
    o.location = (cx, cy, top - zmax); o.rotation_euler = (0, 0, rot)
    select_only(o); bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    put(o, ps); return o
zz = -2.72
last = None
while zz < 2.72:   # each row picks a pattern, never the same one twice running, and every stone gets its own size and shape
    kind = _rnd.choice([k_ for k_ in ('one', 'two', 'two', 'three', 'stagger') if k_ != last]); last = kind
    L = _rnd.uniform(.3, .52) if kind != 'three' else _rnd.uniform(.26, .36)
    yc = -(zz + L / 2)
    if kind == 'one':
        flag(x + _rnd.uniform(-.06, .06), yc, _rnd.uniform(.66, .9), L, _rnd.uniform(-.15, .15))
    elif kind == 'two':
        j = _rnd.uniform(-.14, .14)
        flag(x - .23 + j / 2 - .012, yc + _rnd.uniform(-.03, .03), .44 + j, L * _rnd.uniform(.82, 1.0), _rnd.uniform(-.18, .18))
        flag(x + .23 + j / 2 + .012, yc + _rnd.uniform(-.04, .04), .44 - j, L * _rnd.uniform(.78, 1.0), _rnd.uniform(-.18, .18))
    elif kind == 'three':
        ws = [_rnd.uniform(.24, .34) for _ in range(3)]; tot = sum(ws) + .06; cx_ = x - tot / 2
        for w_ in ws:
            flag(cx_ + w_ / 2, yc + _rnd.uniform(-.03, .03), w_, L * _rnd.uniform(.8, 1.05), _rnd.uniform(-.3, .3)); cx_ += w_ + .03
    else:   # a big stone on one side, a small one tucked beside it, pushed forward
        sd = _rnd.choice((-1, 1)); bw = _rnd.uniform(.52, .6)
        flag(x + sd * (.5 - bw / 2) * 1.0 - sd * .02, yc, bw, L * 1.05, _rnd.uniform(-.12, .12))
        flag(x - sd * (.5 - (.95 - bw) / 2) + sd * .02, yc - _rnd.uniform(.04, .08), .95 - bw - .05, L * .7, _rnd.uniform(-.4, .4))
    zz += L + _rnd.uniform(.04, .09)
for k in range(70):   # pebbles in the joints and along the edges
    px_ = x + _rnd.choice((-1, 1)) * _rnd.uniform(.0, .52); py_ = _rnd.uniform(-2.75, 2.75)
    r_ = _rnd.uniform(.012, .026)
    put(ico('PathPebble', r_, (px_, py_, r_ * .3), PEB, scale=(_rnd.uniform(1, 1.5), _rnd.uniform(.8, 1.2), .55), sub=1, rot=(0, 0, _rnd.uniform(0, 3))), ps)

# ---- a brass telescope on a wooden tripod, for the yard (upgrade 'telescope'): a navy enamel tube with brass bands, a
#      brass dew shield and eyepiece, a little finder scope on top. The objective points out over the yard (game +Z),
#      tipped up 35 degrees; you look in at the eyepiece end. "ScopeEye" marks the eyepiece.
x = 53
ts = item('Prop_telescope', x)
NAVY, BRASS, GLASS = mat('ScopeNavy', 0x2C3A56, .45), mat('ScopeBrass', 0xC9A052, .35), mat('ScopeGlass', 0x16222E, .1)
H = Vector((x, 0, 1.12)); el = math.radians(35); d = Vector((0, -math.cos(el), math.sin(el))); up = Vector((0, math.sin(el), math.cos(el)))
E, O = H - d * .36, H + d * .56
put(turned('ScopeTube', E, O - d * .1, [(0, .036), (.04, .044), (1, .048)], NAVY, seg=14), ts)
put(turned('ScopeShield', O - d * .12, O, [(0, .052), (.15, .056), (1, .056)], BRASS, seg=14), ts)
put(turned('ScopeLens', O - d * .03, O - d * .025, [(0, .05), (1, .05)], GLASS, seg=14), ts)
for t_ in (.18, .62):   # brass bands
    c = E + (O - E) * t_
    put(turned('ScopeBand', c - d * .012, c + d * .012, [(0, .051), (1, .051)], BRASS, seg=14), ts)
put(turned('ScopeEyepiece', E - d * .1, E + d * .01, [(0, .016), (.25, .02), (.3, .026), (1, .03)], BRASS, seg=10), ts)
put(empty('ScopeEye', tuple(E - d * .12)), ts)
F0, F1 = H - d * .05 + up * .075, H + d * .2 + up * .075   # finder scope on two little brass posts
put(turned('ScopeFinder', F0, F1, [(0, .012), (.8, .014), (1, .017)], BRASS, seg=8), ts)
for t_ in (.25, .8): put(turned('ScopeFinderPost', F0 + (F1 - F0) * t_ - up * .05, F0 + (F1 - F0) * t_, [(0, .005), (1, .005)], BRASS, seg=6), ts)
put(box('ScopeMount', (.07, .1, .07), (x, 0, 1.06), WDD, bevel=.008), ts)   # the fork that holds the tube, and its tilt knob
for sx in (-1, 1): put(box('ScopeFork', (.016, .08, .11), (x + sx * .058, 0, 1.11), WDD, bevel=.004), ts)
put(turned('ScopeKnob', (x + .066, 0, 1.12), (x + .1, 0, 1.12), [(0, .012), (.4, .02), (1, .02)], BRASS, seg=10), ts)
top = Vector((x, 0, 1.02))
feet = [Vector((x + math.cos(a_) * .42, math.sin(a_) * .42, 0)) for a_ in (math.radians(90), math.radians(210), math.radians(330))]
for f_ in feet:   # the tripod: three turned wooden legs with iron tips, a brass spreader chain between them
    put(turned('ScopeLeg', f_ + (top - f_) * .06, top, [(0, .014), (.5, .019), (1, .022)], WD, seg=8), ts)
    put(turned('ScopeFoot', f_, f_ + (top - f_) * .06, [(0, .006), (1, .014)], IRN, seg=8), ts)
mids = [f_ + (top - f_) * .45 for f_ in feet]
for i_ in range(3): put(tube('ScopeChain', [mids[i_], (mids[i_] + mids[(i_ + 1) % 3]) / 2 - Vector((0, 0, .03)), mids[(i_ + 1) % 3]], .004, BRASS, seg=5), ts)
put(blob('ScopeSnow', [{'co': (x, 0, 1.1), 'r': .03, 'size': (1.6, 2.2, .4)}], SNOWW, res=.008, ratio=.5), ts)   # a pinch of snow on the mount

# ---- a little log sauna for out back (upgrade 'sauna'): round logs notched at the corners, a plank door on a hinge
#      ("SaunaDoor", hinge at its right edge, away from the bench, so it swings wide open), a small warm window, a gable roof of boards under a cap of snow, an iron
#      stovepipe ("SaunaSmoke" at its top), a bench by the door with a bucket and ladle, split wood stacked along the
#      side, and a carved SAUNA board over the door. Faces -Y (the game's +Z). "SaunaSteam" marks the doorway (steam
#      puffs out when the door opens), "SaunaLamp" the lantern hook beside it.
x = 57
sa = item('Prop_sauna', x)
LOGW, LOGE, SPLK, PANE2, ROOFB = mat('SaunaLog', 0x8A5A36, .85), mat('SaunaLogEnd', 0xC59C68, .8), mat('SaunaPlank', 0x6A4128, .85), mat('SaunaWindow', 0xFFC878, .4), mat('SaunaRoof', 0x5A3A26, .9)
SW, SD, LR, NC = 2.3, 1.9, .085, 11            # wall length (x), depth (y), log radius, courses
DX0, DX1, DTOP = -.62, .02, 1.62               # the doorway in the front wall (left of centre)
WX0, WX1, WZ0, WZ1 = .38, .86, .98, 1.32       # the window, right of the door
def log(a, b, parts):
    a, b = Vector(a), Vector(b); d = (b - a).normalized()
    parts.append(turned('SaunaLog', a, b, [(0, LR * .9), (.03, LR), (.97, LR), (1, LR * .9)], LOGW, seg=8, smooth=False))
    for e_ in (a, b): parts.append(turned('SaunaLogEnd', e_ - d * .004, e_ + d * .004, [(0, LR * .86), (1, LR * .86)], LOGE, seg=8, smooth=False))
logs = []
for c in range(NC):
    z = LR + c * LR * 1.7; zs = z + LR * .85                    # side logs sit half a log higher: the notched corners
    for sy in (-1, 1):                                          # front and back walls run along x, ends poking past the corners
        y = sy * SD / 2; segs = [(-SW / 2 - .16, SW / 2 + .16)]
        if sy < 0 and z < DTOP: segs = [(-SW / 2 - .16, DX0), (DX1, SW / 2 + .16)]
        if sy < 0 and WZ0 < z < WZ1: segs = [(a_, b_) for (a_, b_) in segs for (a_, b_) in ([(a_, WX0), (WX1, b_)] if a_ < WX0 < b_ else [(a_, b_)])]
        for a_, b_ in segs: log((x + a_, y, z), (x + b_, y, z), logs)
    if zs < LR + (NC - 1) * LR * 1.7:
        for sx in (-1, 1): log((x + sx * SW / 2, -SD / 2 - .16, zs), (x + sx * SW / 2, SD / 2 + .16, zs), logs)
TOP = LR + (NC - 1) * LR * 1.7 + LR
# gables: shorter and shorter logs up to the ridge, front and back
PITCH = math.radians(32); RIDGE = TOP + SW / 2 * math.tan(PITCH)
k = 0
while True:
    z = TOP + LR + k * LR * 1.8; half = SW / 2 - (z - TOP + LR) / math.tan(PITCH)
    if half < .12: break
    for sy in (-1, 1): log((x - half, sy * SD / 2, z), (x + half, sy * SD / 2, z), logs)
    k += 1
logs.append(box('SaunaPurlin', (.1, SD + .6, .1), (x, 0, RIDGE - .08), SPLK))   # the ridge beam, under the roof boards
# the roof: two slabs of boards with a little overhang, a ridge board, and snow on both
roof = []
L_ = SW / 2 / math.cos(PITCH) + .32
for sx in (-1, 1):
    cx, cz = x + sx * (L_ / 2 - .2) * math.cos(PITCH), RIDGE + .07 - (L_ / 2 - .2) * math.sin(PITCH)
    roof.append(box('SaunaRoof', (L_, SD + .7, .06), (cx, 0, cz), ROOFB, rot=(0, sx * PITCH, 0), bevel=.01))
    for j in range(7): roof.append(box('SaunaRoofBatten', (L_ - .02, .035, .02), (cx - sx * .028 * math.sin(PITCH) * 0, -SD / 2 - .35 + j * (SD + .7) / 6, cz + .04 / math.cos(PITCH)), SPLK, rot=(0, sx * PITCH, 0)))
    roof.append(box('SaunaRoofSnow', (L_ - .06, SD + .62, .09), (cx - sx * .055 * math.sin(PITCH), 0, cz + .075 / math.cos(PITCH)), SNOWW, rot=(0, sx * PITCH, 0), bevel=.035))
roof.append(turned('SaunaRidgeSnow', (x, -SD / 2 - .34, RIDGE + .13), (x, SD / 2 + .34, RIDGE + .13), [(0, .05), (.05, .075), (.95, .075), (1, .05)], SNOWW, seg=8))
# the door: planks with two braces and a Z, a wooden pull; on a pivot at its hinge (left) edge
dr = put(empty('SaunaDoor', (x + DX1 - .02, -SD / 2 + .01, 0)), sa)
DW = DX1 - DX0 - .04
for j in range(4): put(box('SaunaDoorPlank', (DW / 4 - .006, .045, DTOP - .06), (x + DX0 + .02 + DW / 8 + j * DW / 4, -SD / 2 + .01, (DTOP - .06) / 2 + .02), SPLK, bevel=.006), dr)
for zz in (.35, 1.3): put(box('SaunaDoorBrace', (DW - .04, .03, .09), (x + DX0 + .02 + DW / 2, -SD / 2 - .03, zz), WDD, bevel=.006), dr)
put(box('SaunaDoorZ', (.07, .03, 1.1), (x + DX0 + .02 + DW / 2, -SD / 2 - .03, .82), WDD, rot=(0, math.atan2(DW - .12, .95), 0)), dr)
put(turned('SaunaDoorPull', (x + DX0 + .1, -SD / 2 - .05, .78), (x + DX0 + .1, -SD / 2 - .05, 1.02), [(0, .014), (.5, .02), (1, .014)], WDL, seg=6), dr)
put(empty('SaunaSteam', (x + (DX0 + DX1) / 2, -SD / 2 - .15, DTOP - .1)), sa)
# door frame posts and lintel
for xx in (DX0 - .01, DX1 + .01): logs.append(box('SaunaFrame', (.06, .2, DTOP + .02), (x + xx, -SD / 2, DTOP / 2), WDD))
logs.append(box('SaunaFrame', (DX1 - DX0 + .14, .2, .07), (x + (DX0 + DX1) / 2, -SD / 2, DTOP + .03), WDD))
# the window: a deep frame, a cross bar, warm glass set back in the wall
logs.append(box('SaunaWindowPane', (WX1 - WX0, .03, WZ1 - WZ0 + .1), (x + (WX0 + WX1) / 2, -SD / 2 + .02, (WZ0 + WZ1) / 2), PANE2))
for (w, h, dx, dz) in ((WX1 - WX0 + .08, .05, 0, (WZ1 - WZ0) / 2 + .07), (WX1 - WX0 + .08, .05, 0, -(WZ1 - WZ0) / 2 - .07), (.05, WZ1 - WZ0 + .19, (WX1 - WX0) / 2 + .02, 0), (.05, WZ1 - WZ0 + .19, -(WX1 - WX0) / 2 - .02, 0), (.025, WZ1 - WZ0 + .1, 0, 0), (WX1 - WX0, .025, 0, 0)):
    logs.append(box('SaunaWindowFrame', (w, .2 if w > .1 and h < .06 else .05, h), (x + (WX0 + WX1) / 2 + dx, -SD / 2 - (.0 if w > .1 and h < .06 else .07), (WZ0 + WZ1) / 2 + dz), CREAM))
# the SAUNA board over the door
logs.append(box('SaunaSign', (.62, .035, .16), (x + (DX0 + DX1) / 2, -SD / 2 - LR - .02, DTOP + .2), WDL, bevel=.01))
text_on('SAUNA', .11, (x + (DX0 + DX1) / 2, -SD / 2 - LR - .042, DTOP + .2), (math.pi / 2, 0, 0), WDD, sa, name='SaunaSignText')
put(empty('SaunaLamp', (x + DX1 + .2, -SD / 2 - LR - .14, DTOP - .05)), sa)
logs.append(box('SaunaLampHook', (.03, .2, .03), (x + DX1 + .2, -SD / 2 - LR - .06, DTOP + .02), IRN))
# the stovepipe up through the back of the roof on the right, with a cap and a snow collar
px_, py_ = x + .55, .45
pz0 = RIDGE + .07 - (.55 / math.cos(PITCH)) * math.sin(PITCH) * math.cos(PITCH) - .1
roof.append(cone('SaunaPipe', .065, .065, 1.0, (px_, py_, pz0 + .5), IRN, verts=10))
roof.append(cone('SaunaPipeCap', .12, .03, .08, (px_, py_, pz0 + 1.08), IRN, verts=10))
for zz in (.25, .7): roof.append(cone('SaunaPipeBand', .072, .072, .03, (px_, py_, pz0 + zz), IRN, verts=10))
put(empty('SaunaSmoke', (px_, py_, pz0 + 1.16)), sa)
# outside: a slab bench along the front wall left of the door, a wooden bucket with a ladle on it, split wood on the right side
yard = []
yard.append(box('SaunaBenchTop', (.8, .3, .05), (x - .85, -SD / 2 - .34, .42), WDL, bevel=.01))
for xx in (-1.15, -.55): yard.append(box('SaunaBenchLeg', (.07, .24, .4), (x + xx, -SD / 2 - .34, .2), WD, bevel=.008))
yard.append(blob('SaunaBenchSnow', [{'co': (x - .85 + k * .18, -SD / 2 - .36, .46), 'r': .05, 'size': (2.2, 1.6, .35)} for k in range(-1, 2)], SNOWW, res=.01, ratio=.5))
bk = Vector((x - .62, -SD / 2 - .34, .45))
yard.append(turned('SaunaBucket', bk, bk + Vector((0, 0, .2)), [(0, .1), (1, .125)], SPLK, seg=12))
for zz in (.04, .16): yard.append(turned('SaunaBucketHoop', bk + Vector((0, 0, zz - .012)), bk + Vector((0, 0, zz + .012)), [(0, .108 + zz * .12), (1, .11 + zz * .12)], IRN, seg=12))
yard.append(turned('SaunaWater', bk + Vector((0, 0, .17)), bk + Vector((0, 0, .175)), [(0, .115), (1, .115)], mat('SaunaWaterTop', 0x3E5F78, .2), seg=12))
yard.append(tube('SaunaLadle', [tuple(bk + Vector((-.02, 0, .16))), tuple(bk + Vector((.1, -.02, .32))), tuple(bk + Vector((.2, -.03, .42)))], .012, WDL, seg=5))
yard.append(turned('SaunaLadleCup', bk + Vector((-.04, 0, .1)), bk + Vector((-.04, 0, .17)), [(0, .02), (.5, .04), (1, .045)], WDL, seg=8))
# round logs stacked against the right wall, like the woodpile by the porch: build_items.py Item_log's bark cylinder,
# end grain and ring, in a pyramid of nestled rows (6, 5, 4), each log a touch different
LBARK, LEND, LRING = mat('Bark', 0x5E3F28), mat('WoodEnd', 0xD9B27C), mat('Ring', 0xB48A58)
LX = x + SW / 2 + LR + .24   # the logs' middle, out from the wall
k_ = 0
for r_, n_ in enumerate((6, 5, 4)):
    for c_ in range(n_):
        rr = .09 + ((k_ * 7) % 5 - 2) * .003; L = .45 + (k_ % 3 - 1) * .02; dx = ((k_ * 5) % 3 - 1) * .015
        yy = -SD / 2 + .24 + c_ * .19 + r_ * .095; zz = .09 + r_ * .165
        yard.append(cone('SaunaLog', rr * 1.04, rr, L, (LX + dx, yy, zz), LBARK, verts=9, rot=(0, math.pi / 2, 0)))
        for sd in (1, -1):
            yard.append(cone('SaunaLogEnd', rr * .91, rr * .91, .012, (LX + dx + sd * (L / 2 + .001), yy, zz), LEND, verts=9, rot=(0, math.pi / 2, 0)))
            yard.append(torus('SaunaLogRing', rr * .5, .007, (LX + dx + sd * (L / 2 + .008), yy, zz), LRING, rot=(0, math.pi / 2, 0), seg=9, ring=3))
        k_ += 1
yard.append(blob('SaunaWoodSnow', [{'co': (LX, -SD / 2 + .43 + k * .19, .52), 'r': .07, 'size': (2.2, 1.6, .35)} for k in range(4)], SNOWW, res=.012, ratio=.5))   # on the top row
# drifts banked against the walls
yard.append(blob('SaunaDrift', [{'co': (x + a_, b_, 0), 'r': r_, 'size': (2.4, 1.6, .55)} for (a_, b_, r_) in ((-.9, SD / 2 + .1, .25), (.2, SD / 2 + .12, .3), (-SW / 2 - .1, .1, .26), (-SW / 2 - .12, .6, .22), (.8, SD / 2 + .1, .2))], SNOWW, res=.02, ratio=.4))
def join(objs, name):
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); j = bpy.context.active_object; j.name = name; return j
put(join(logs, 'SaunaWalls'), sa); put(join(roof, 'SaunaRoofAll'), sa); put(join(yard, 'SaunaYard'), sa)

# ---- the yard fence, in parts the game lays round the yard (1.0 built it from plain cylinders): a hand-hewn post with a
#      sawn, chamfered top, a knot or two and a soft snow cap; a split rail one metre long (the game stretches it along x)
#      with a snow ridge along the top; and the gate leaf, hinged at its origin and reaching 1.5 m along +x: five boards
#      with rounded tops, two crossbars and a brace on the road side (-y in Blender, +z in the game), a little evergreen
#      wreath with a red bow, an iron latch ring, and snow on the bars and the board tops.
FW, FWD, FEND, FSNOW, FIRON = mat('FenceWood', 0x6B4A33, .95), mat('FenceWoodDark', 0x55392A, .95), mat('FenceEnd', 0x9A6A42, .85), mat('FenceSnow', 0xEEF2F8, .95), mat('FenceIron', 0x2A2522, .6)
WRG, WRG2, WRB = mat('WreathGreen', 0x2F5D3A, .9), mat('WreathGreenLight', 0x3F7046, .9), mat('WreathBow', 0xB8322A, .6)
x = 62
fpost = item('Prop_fencepost', x)
put(turned('FencePost', (x, 0, -.06), (x, 0, .97), [(0, .075), (.08, .072), (.3, .069), (.55, .07), (.8, .066), (1, .064)], FW, seg=9, smooth=False), fpost)
put(cone('FencePostTop', .064, .042, .035, (x, 0, .985), FEND, verts=9), fpost)                     # the chamfered, sawn top
for k, (a_, z_) in enumerate(((.6, .32), (3.4, .66))):                                                # knots in the grain
    put(ico('FenceKnot', .016, (x + math.cos(a_) * .066, math.sin(a_) * .066, z_), FWD, scale=(1, 1, 1.6), sub=1), fpost)
put(blob('FencePostSnow', [{'co': (x, 0, 1.0), 'r': .07, 'size': (1.25, 1.25, .5)}, {'co': (x + .03, -.02, .985), 'r': .035, 'size': (1.2, 1.0, .9)}], FSNOW, res=.012, ratio=.55), fpost)
x = 64
frail = item('Prop_fencerail', x)
put(turned('FenceRail', (x - .52, 0, 0), (x + .52, 0, 0), [(0, .04), (.02, .043), (.5, .045), (.98, .043), (1, .04)], FW, seg=8, smooth=False), frail)
for sd in (-1, 1):
    put(cone('FenceRailEnd', .041, .041, .004, (x + sd * .521, 0, 0), FEND, verts=8, rot=(0, math.pi / 2, 0)), frail)
put(blob('FenceRailSnow', [{'co': (x - .45 + k * .1, 0, .038), 'r': .03, 'size': (2.2, 1.15, .55)} for k in range(10)], FSNOW, res=.012, ratio=.5), frail)
x = 66
gl = item('Prop_gateleaf', x)
for b_ in range(5):   # the boards, rounded at the top
    bx = x + .17 + b_ * .29
    m_ = FW if b_ % 2 else FWD
    put(box('GateBoard', (.25, .04, .7), (bx, 0, .06 + .35), m_, bevel=.008), gl)
    put(cone('GateBoardTop', .125, .125, .04, (bx, 0, .76), m_, verts=12, rot=(math.pi / 2, 0, 0)), gl)
    put(blob('GateBoardSnow', [{'co': (bx, 0, .87), 'r': .04, 'size': (1.9, .7, .45)}], FSNOW, res=.012, ratio=.5), gl)
for z_ in (.25, .66):   # crossbars on the road side
    put(box('GateBar', (1.46, .05, .08), (x + .75, -.045, z_), FWD, bevel=.01), gl)
    put(blob('GateBarSnow', [{'co': (x + .08 + k * .14, -.045, z_ + .045), 'r': .028, 'size': (2.6, 1.1, .5)} for k in range(10)], FSNOW, res=.012, ratio=.5), gl)
put(box('GateBrace', (1.36, .045, .07), (x + .75, -.04, .455), FWD, bevel=.008, rot=(0, math.atan2(.41, 1.3), 0)), gl)
put(torus('GateHinge', .045, .008, (x + .02, -.03, .25), FIRON, rot=(0, math.pi / 2, 0), seg=10, ring=4), gl)
put(torus('GateHinge', .045, .008, (x + .02, -.03, .66), FIRON, rot=(0, math.pi / 2, 0), seg=10, ring=4), gl)
put(torus('GateLatch', .035, .007, (x + 1.42, -.08, .5), FIRON, rot=(math.pi / 2, 0, 0), seg=10, ring=4), gl)
wc = (x + .75, -.085, .46)   # the wreath, hung on the road side between the bars
put(torus('GateWreath', .11, .035, wc, WRG, rot=(math.pi / 2, 0, 0), seg=16, ring=6), gl)
for k in range(12):
    a_ = k / 12 * 2 * math.pi
    put(ico('GateWreathTuft', .03, (wc[0] + math.cos(a_) * .11, wc[1] - .015, wc[2] + math.sin(a_) * .11), WRG2 if k % 2 else WRG, scale=(1.3, .7, 1.0), sub=1), gl)
for k in range(3):   # berries
    a_ = 1.9 + k * 1.7
    put(ico('GateWreathBerry', .014, (wc[0] + math.cos(a_) * .12, wc[1] - .04, wc[2] + math.sin(a_) * .12), WRB, sub=1), gl)
for sd in (-1, 1):   # the bow at the bottom: two loops and two tails
    put(torus('GateBowLoop', .03, .011, (wc[0] + sd * .035, wc[1] - .045, wc[2] - .11), WRB, rot=(math.pi / 2, 0, sd * .5), seg=10, ring=4), gl)
    put(box('GateBowTail', (.022, .008, .07), (wc[0] + sd * .025, wc[1] - .045, wc[2] - .165), WRB, rot=(0, sd * .35, 0)), gl)
put(ico('GateBowKnot', .016, (wc[0], wc[1] - .05, wc[2] - .11), WRB, sub=1), gl)

# ---- a doghouse for the yard: a red clapboard kennel on two beams, an arched doorway with cream trim, a shingled gable
#      roof with snow along the ridge, a name board over the door, straw and a plaid blanket inside, a steel bowl and a
#      bone by the door. Faces -Y (the game's +Z).
x = 70
dh = item('Prop_doghouse', x)
DRED, DLINE, DTRIM = mat('DogRed', 0xB0473A, .8), mat('DogSiding', 0x8E3529, .85), mat('DogTrim', 0xF1DDAE, .7)
SHG = [mat('DogShingle%d' % i, c, .9) for i, c in enumerate((0x4A3B36, 0x56443D, 0x3F332F))]
DARK, STRAW = mat('DogInside', 0x24170F, 1.0), mat('DogStraw', 0xD9B460, .95)
KW, KD, K0, KH = .78, .98, .1, .58             # width, depth, floor height on its beams, wall height
KT = K0 + KH; KP = math.radians(38); KR = KT + KW / 2 * math.tan(KP)
AR, AZ = .17, K0 + .34                         # the doorway: straight sides to AZ, then a half circle of radius AR
arch = [(AR * math.cos(t * math.pi / 10), AZ + AR * math.sin(t * math.pi / 10)) for t in range(11)]
front = [(-KW / 2, K0), (-AR, K0)] + arch[::-1] + [(AR, K0), (KW / 2, K0), (KW / 2, KT), (0, KR), (-KW / 2, KT)]
body, rf, out = [], [], []
body.append(xz_wall('DogFront', front, -KD / 2 + .02, .04, DRED))
body.append(xz_wall('DogBack', [(-KW / 2, K0), (KW / 2, K0), (KW / 2, KT), (0, KR), (-KW / 2, KT)], KD / 2 - .02, .04, DRED))
for o in body: o.location.x += x
for sx in (-1, 1):
    body.append(box('DogSide', (.04, KD - .02, KH), (x + sx * (KW / 2 - .02), 0, K0 + KH / 2), DRED))
    body.append(box('DogSideIn', (.01, KD - .1, KH - .02), (x + sx * (KW / 2 - .045), 0, K0 + KH / 2), DARK))
body.append(box('DogBackIn', (KW - .1, .01, KH + .1), (x, KD / 2 - .045, K0 + KH / 2 + .05), DARK))
body.append(xz_wall('DogCeil', [(-KW / 2 + .05, KT - .02), (KW / 2 - .05, KT - .02), (0, KR - .06)], 0, KD - .1, DARK)); body[-1].location.x += x
body.append(box('DogFloor', (KW + .02, KD + .02, .04), (x, 0, K0 - .02), WDD, bevel=.006))
for sx in (-1, 1): body.append(box('DogBeam', (.08, KD + .12, .08), (x + sx * (KW / 2 - .1), 0, .04), WDD, bevel=.008))
# clapboard: a shadowed lap line every 8 cm on every wall, cut round the doorway and the gables
def half_at(z): return KW / 2 if z <= KT else KW / 2 * (KR - z) / (KR - KT)
def door_at(z): return AR if z <= AZ else (math.sqrt(max(0, AR * AR - (z - AZ) ** 2)) if z < AZ + AR else -1)
z = K0 + .08
while z < KR - .04:
    hw = half_at(z) - .02; dw = door_at(z)
    for sy in (-1, 1):
        segs = [(-hw, hw)] if (sy > 0 or dw < 0) else [(-hw, -dw - .02), (dw + .02, hw)]
        for (a_, b_) in segs:
            if b_ - a_ > .03: body.append(box('DogLap', (b_ - a_, .014, .014), (x + (a_ + b_) / 2, sy * (KD / 2 + .002), z), DLINE, rot=(sy * math.radians(-20), 0, 0)))
    if z < KT - .02:
        for sx in (-1, 1): body.append(box('DogLap', (.014, KD - .02, .014), (x + sx * (KW / 2 + .002), 0, z), DLINE, rot=(0, sx * math.radians(20), 0)))
    z += .08
for sx in (-1, 1):
    for sy in (-1, 1): body.append(box('DogCorner', (.05, .05, KH + .02), (x + sx * (KW / 2 - .003), sy * (KD / 2 - .003), K0 + KH / 2), DTRIM, bevel=.006))
# the arched trim round the doorway, and a sill
body.append(tube('DogArch', [(x - AR - .025, -KD / 2 - .002, K0)] + [(x + (AR + .025) * math.cos(t * math.pi / 12) * -1, -KD / 2 - .002, AZ + (AR + .025) * math.sin(t * math.pi / 12)) for t in range(13)] + [(x + AR + .025, -KD / 2 - .002, K0)], .02, DTRIM, seg=6))
body.append(box('DogSill', (2 * AR + .1, .1, .025), (x, -KD / 2 - .01, K0 + .012), DTRIM, bevel=.006))
# the name board over the door
body.append(box('DogName', (.3, .025, .09), (x, -KD / 2 - .015, AZ + AR + .12), DTRIM, bevel=.008))
text_on('REX', .065, (x, -KD / 2 - .029, AZ + AR + .12), (math.pi / 2, 0, 0), WDD, dh, name='DogNameText')
# straw and a folded plaid blanket on the floor inside
body.append(blob('DogStraw', [{'co': (x + a_, b_, K0 + .01), 'r': .1, 'size': (2.2, 2.2, .35)} for (a_, b_) in ((-.15, .1), (.12, .2), (0, -.15), (.18, -.25), (-.2, -.28))], STRAW, res=.012, ratio=.5))
body.append(plump('DogBlanket', (.42, .5, .05), (x + .05, .12, K0 + .04), mat('DogBlanketRed', 0x3F6C8E, .9), crown=.015, bevel=.02))
# roof: two slopes of staggered shingle rows, a ridge board, snow along the top and over the upper rows
RL = KW / 2 / math.cos(KP) + .1; RD = KD + .2
NR, NC = 7, 9
for sx in (-1, 1):
    deck_c = (x + sx * (RL / 2 - .045) * math.cos(KP), KR + .03 - (RL / 2 - .045) * math.sin(KP))
    rf.append(box('DogDeck', (RL, RD, .025), (deck_c[0], 0, deck_c[1]), WDD, rot=(0, sx * KP, 0)))
    for r_ in range(NR):   # bottom row first, each overlapping the one below
        s = RL - .04 - r_ * (RL - .1) / (NR - 1)   # distance down the slope from the ridge
        cx, cz = x + sx * (s - .03) * math.cos(KP), KR + .03 - (s - .03) * math.sin(KP) + .025 * math.cos(KP)
        off = (r_ % 2) * .5
        for c_ in range(NC + (r_ % 2)):
            py = -RD / 2 + (c_ + .5 - off) * RD / NC
            if abs(py) > RD / 2 - .01: continue
            w_ = RD / NC - .008; rs = random.Random(r_ * 31 + c_ * 7 + (sx > 0))
            rf.append(box('DogShingle', (.11, w_, .014), (cx + sx * rs.uniform(-.004, .004), py, cz + rs.uniform(0, .004)), SHG[rs.randrange(3)], rot=(rs.uniform(-.03, .03), sx * (KP + .05), 0)))
    rf.append(box('DogRoofSnow', (RL * .45, RD - .04, .05), (x + sx * RL * .27 * math.cos(KP), 0, KR + .07 - RL * .27 * math.sin(KP)), SNOWW, rot=(0, sx * KP, 0), bevel=.022))
    for sy in (-1, 1): rf.append(box('DogRake', (RL, .03, .06), (deck_c[0] - sx * .02, sy * (RD / 2 - .005), deck_c[1] - .02), DTRIM, rot=(0, sx * KP, 0), bevel=.005))
rf.append(box('DogRidge', (.07, RD + .02, .05), (x, 0, KR + .06), WDD, bevel=.006))
rf.append(turned('DogRidgeSnow', (x, -RD / 2 + .01, KR + .09), (x, RD / 2 - .01, KR + .09), [(0, .035), (.06, .06), (.94, .06), (1, .035)], SNOWW, seg=8))
# a steel bowl with a little snow in it and a bone, by the door
BW = Vector((x + .34, -KD / 2 - .2, 0))
out.append(turned('DogBowl', BW, BW + Vector((0, 0, .055)), [(0, .07), (.4, .085), (1, .1)], mat('DogSteel', 0xB8C0C8, .3), seg=16))
out.append(turned('DogBowlIn', BW + Vector((0, 0, .03)), BW + Vector((0, 0, .056)), [(0, .06), (1, .09)], mat('DogBowlInside', 0x7E8790, .35), seg=16))
out.append(blob('DogBowlSnow', [{'co': tuple(BW + Vector((0, 0, .045))), 'r': .045, 'size': (1.8, 1.8, .35)}], SNOWW, res=.008, ratio=.5))
BN = Vector((x - .3, -KD / 2 - .22, .02)); BONE = mat('DogBone', 0xEFE6D2, .7)
out.append(turned('DogBoneShaft', BN - Vector((.07, 0, 0)), BN + Vector((.07, 0, 0)), [(0, .014), (.5, .012), (1, .014)], BONE, seg=8))
for sd in (-1, 1):
    for sy in (-1, 1): out.append(ico('DogBoneKnob', .019, tuple(BN + Vector((sd * .075, sy * .014, 0))), BONE, sub=1))
out.append(blob('DogDrift', [{'co': (x + a_, b_, 0), 'r': r_, 'size': (2.6, 1.5, .45)} for (a_, b_, r_) in ((-.2, KD / 2 + .1, .2), (.25, KD / 2 + .08, .18), (KW / 2 + .08, .2, .17), (-KW / 2 - .08, -.15, .18))], SNOWW, res=.02, ratio=.4))
put(join_as(body, 'DogBody'), dh); put(join_as(rf, 'DogRoof'), dh); put(join_as(out, 'DogYard'), dh)

# ---- 2.0's sauna: a cedar barrel sauna on two cradles. Staves run front to back round the barrel, held by three
#      black steel bands, and reach past the front wall into a little hood over a plank stoop. The front end is vertical
#      boards with a full-height door (1.9 m, the keeper is 1.7) with a round warm porthole ("SaunaWindow"), a carved
#      SAUNA board, a lantern hook left of the door ("SaunaLamp"); the door is on a pivot at its right edge ("SaunaDoor"),
#      swinging out to the right. A stovepipe rises from the back of the barrel ("SaunaSmoke"), "SaunaSteam" marks the
#      doorway. Outside: a bench with a bucket and ladle on the left, split logs stacked along the right, snow on top.
#      Faces -Y (the game's +Z). 1.0 keeps its log Prop_sauna.
x = 74
bs = item('Prop_barrelsauna', x)
CED, CED2, CEDE = mat('BarrelCedar', 0xC08A55, .8), mat('BarrelCedar2', 0xAD7746, .8), mat('BarrelEnd', 0xD7A873, .8)
BAND, PANE3, INS = mat('BarrelBand', 0x26221F, .45), mat('SaunaWindow', 0xFFC878, .4), mat('BarrelInside', 0x3A2416, 1.0)
BR, BZ = 1.15, 1.45                # barrel radius and the height of its axis
YF, YB, YH = -1.1, 1.15, -1.48     # the front wall, the back wall, the front tip of the hood
FL = .55                           # the floor inside
DW, DTP = .72, FL + 1.9            # door width and top
shell, ends, door, yard = [], [], [], []
NS = 30
for k in range(NS):   # staves, alternating tones, each a slightly bevelled board round the circle
    a = (k + .5) / NS * 2 * math.pi; w = 2 * math.pi * BR / NS * .97
    shell.append(box('BarrelStave', (w, YB - YH + .06, .06), (x + math.cos(a) * BR, (YB + YH) / 2, BZ + math.sin(a) * BR), CED if k % 2 else CED2, rot=(0, -a + math.pi / 2, 0), bevel=.01))
for yy in (YH + .18, (YF + YB) / 2, YB - .14):   # steel bands
    shell.append(torus('BarrelBand', BR + .035, .016, (x, yy, BZ), BAND, rot=(math.pi / 2, 0, 0), seg=40, ring=5))
# the inside: a dark lining, a slatted floor and a bench along the back (seen through the open door)
shell.append(turned('BarrelLining', (x, YF + .05, BZ), (x, YB - .05, BZ), [(0, BR - .04), (1, BR - .04)], INS, seg=30, smooth=False))
for i in range(7): shell.append(box('BarrelFloor', (.24, YB - YF - .1, .03), (x - .78 + i * .26, (YF + YB) / 2, FL - .015), CED2))
shell.append(box('BarrelBench', (1.6, .45, .05), (x, YB - .35, FL + .55), CED, bevel=.01))
shell.append(box('BarrelBenchFront', (1.6, .03, .5), (x, YB - .57, FL + .3), CED2))
# the cradles: two curved saddles under the barrel
cr = [(-.95, 0), (.95, 0), (.95, .32)] + [(xx, BZ - math.sqrt(BR * BR - xx * xx) - .01) for xx in [.9 - i * .15 for i in range(13)]] + [(-.95, .32)]
for yy in (YF + .25, YB - .25):
    o = xz_wall('BarrelCradle', cr, yy, .12, WDD); o.location.x += x; shell.append(o)
# the front wall: vertical boards inside the circle, round the doorway; the back wall the same, with a round window
def disc(n, r):
    return [(r * math.cos(t / n * 2 * math.pi), BZ + r * math.sin(t / n * 2 * math.pi)) for t in range(n)]
DX0, DX1 = -DW / 2, DW / 2
RW = BR - .02
circ = disc(40, RW)
# the front: round the circle from the door's right foot, over the top, to its left foot, then up and over the doorway
a1 = math.atan2(-math.sqrt(RW * RW - DX1 * DX1), DX1); a0 = math.pi - a1   # a0 > a1 the long way round, through the top
fo = [(RW * math.cos(a1 + t / 36 * ((a0 - a1) % (2 * math.pi))), BZ + RW * math.sin(a1 + t / 36 * ((a0 - a1) % (2 * math.pi)))) for t in range(37)]
fw = xz_wall('BarrelFront', fo + [(DX0, DTP), (DX1, DTP)], YF, .06, CEDE)
fw.location.x += x; ends.append(fw)
zf = BZ - math.sqrt(RW * RW - DX1 * DX1)
ends.append(box('BarrelSill', (DW + .02, .08, FL - zf + .02), (x, YF, (zf + FL) / 2), CEDE))   # under the door, down to the circle
bw = xz_wall('BarrelBack', circ, YB, .06, CEDE); bw.location.x += x; ends.append(bw)
for sy, yy in ((-1, YF - .035), (1, YB + .035)):   # board lines down both ends
    for i in range(-8, 9):
        px = i * .13; h = math.sqrt(max(0, (BR - .05) ** 2 - px * px))
        if h < .1: continue
        z0, z1 = BZ - h, BZ + h
        segs = [(z0, z1)]
        if sy < 0 and DX0 - .04 < px < DX1 + .04: segs = [(z0, FL - .02), (DTP + .08, z1)]
        for (a_, b_) in segs:
            if b_ - a_ > .05: ends.append(box('BarrelBoardLine', (.012, .012, b_ - a_), (x + px, yy, (a_ + b_) / 2), mat('BarrelBoardGap', 0x8C5E36, .9)))
# the back's round window
ends.append(cone('BarrelBackWin', .2, .2, .02, (x, YB + .04, BZ + .25), PANE3, verts=20, rot=(math.pi / 2, 0, 0)))
ends.append(torus('BarrelBackWinRim', .21, .03, (x, YB + .05, BZ + .25), WDD, rot=(math.pi / 2, 0, 0), seg=20, ring=6))
# door frame and the stoop
for xx in (DX0 - .035, DX1 + .035): ends.append(box('BarrelDoorFrame', (.07, .1, DTP - FL + .04), (x + xx, YF - .03, (FL + DTP) / 2 + .02), WDD, bevel=.006))
ends.append(box('BarrelDoorFrame', (DW + .2, .1, .08), (x, YF - .03, DTP + .04), WDD, bevel=.006))
for i in range(5): ends.append(box('BarrelStoop', (1.5, .075, .05), (x, YF - .06 - i * .08, FL - .025), CED if i % 2 else CED2, bevel=.006))
ends.append(box('BarrelStep', (.8, .26, .05), (x, YH - .12, FL / 2), CED, bevel=.008))
for sx in (-1, 1): ends.append(box('BarrelStepLeg', (.06, .2, FL / 2), (x + sx * .34, YH - .12, FL / 4), WDD))
for sx in (-1, 1): ends.append(box('BarrelStoopPost', (.08, .08, FL), (x + sx * .7, YH + .08, FL / 2), WDD))
# the SAUNA board over the door, the lantern hook on the left
ends.append(box('BarrelSign', (.5, .035, .14), (x + .74, YF - .05, 1.55), WDL, bevel=.01))
text_on('SAUNA', .09, (x + .74, YF - .07, 1.55), (math.pi / 2, 0, 0), WDD, bs, name='SaunaSignText')
put(empty('SaunaLamp', (x + DX0 - .26, YF - .16, 1.78)), bs)
ends.append(box('SaunaLampHook', (.03, .16, .03), (x + DX0 - .26, YF - .09, 1.86), IRN))
put(empty('SaunaSteam', (x, YF - .15, DTP - .15)), bs)
# the door: four planks, rails and a Z brace on the outside, the porthole, a carved wooden pull; pivot at its right edge
dr = put(empty('SaunaDoor', (x + DX1 - .01, YF - .01, 0)), bs)
pw = (DW - .02) / 4
for j in range(4): put(box('SaunaDoorPlank', (pw - .006, .045, DTP - FL - .03), (x + DX0 + .01 + pw / 2 + j * pw, YF - .01, (FL + DTP) / 2), CED if j % 2 else CED2, bevel=.006), dr)
for zz in (FL + .3, DTP - .35): put(box('SaunaDoorRail', (DW - .06, .03, .09), (x, YF - .05, zz), WDL, bevel=.006), dr)
put(box('SaunaDoorZ', (.07, .03, DTP - FL - .9), (x, YF - .05, (FL + DTP) / 2 - .05), WDL, rot=(0, math.atan2(DW - .16, DTP - FL - .9), 0)), dr)
put(cone('SaunaPorthole', .11, .11, .05, (x, YF - .01, DTP - .55), PANE3, verts=18, rot=(math.pi / 2, 0, 0)), dr)
put(torus('SaunaPortRim', .12, .025, (x, YF - .05, DTP - .55), WDD, rot=(math.pi / 2, 0, 0), seg=18, ring=6), dr)
put(turned('SaunaDoorPull', (x + DX0 + .1, YF - .07, FL + .85), (x + DX0 + .1, YF - .07, FL + 1.15), [(0, .015), (.5, .022), (1, .015)], WDL, seg=8), dr)
for zz in (FL + .85, FL + 1.15): put(box('SaunaDoorPullFoot', (.03, .05, .03), (x + DX0 + .1, YF - .04, zz), WDL), dr)
# the stovepipe out of the back of the barrel, with a rain cap and a snow collar
PX, PY = x + .45, YB - .55
pz0 = BZ + math.sqrt(BR * BR - .45 * .45) - .05
shell.append(cone('SaunaPipe', .07, .07, 1.0, (PX, PY, pz0 + .5), IRN, verts=12))
shell.append(cone('SaunaPipeCap', .13, .03, .09, (PX, PY, pz0 + 1.1), IRN, verts=12))
for zz in (.3, .75): shell.append(cone('SaunaPipeBand', .077, .077, .03, (PX, PY, pz0 + zz), IRN, verts=12))
shell.append(cone('SaunaPipeCollar', .14, .09, .08, (PX, PY, pz0 + .05), BAND, verts=12))
put(empty('SaunaSmoke', (PX, PY, pz0 + 1.18)), bs)
# snow along the top of the barrel and on the hood
snow_pts = []
for i in range(9):
    yy = YH + .1 + i * (YB - YH - .15) / 8
    snow_pts.append({'co': (x + .05 * math.sin(i), yy, BZ + BR + .02), 'r': .12, 'size': (3.6, 1.6, .5)})
yard.append(blob('BarrelSnow', snow_pts, SNOWW, res=.025, ratio=.4))
# outside: a slab bench on the left with a bucket and ladle, split logs along the right side, drifts
BX = x - BR - .35
yard.append(box('SaunaBenchTop', (.32, .9, .05), (BX, -.2, .42), WDL, bevel=.01))
for yy in (-.55, .15): yard.append(box('SaunaBenchLeg', (.26, .07, .4), (BX, yy, .2), WD, bevel=.008))
bk = Vector((BX, -.45, .445))
yard.append(turned('SaunaBucket', bk, bk + Vector((0, 0, .2)), [(0, .1), (1, .125)], CED2, seg=14))
for zz in (.04, .16): yard.append(turned('SaunaBucketHoop', bk + Vector((0, 0, zz - .012)), bk + Vector((0, 0, zz + .012)), [(0, .108 + zz * .12), (1, .11 + zz * .12)], BAND, seg=14))
yard.append(turned('SaunaWater', bk + Vector((0, 0, .17)), bk + Vector((0, 0, .175)), [(0, .115), (1, .115)], mat('SaunaWaterTop', 0x3E5F78, .2), seg=14))
yard.append(tube('SaunaLadle', [tuple(bk + Vector((0, -.02, .16))), tuple(bk + Vector((0, .1, .32))), tuple(bk + Vector((0, .2, .42)))], .012, WDL, seg=5))
yard.append(turned('SaunaLadleCup', bk + Vector((0, -.04, .1)), bk + Vector((0, -.04, .17)), [(0, .02), (.5, .04), (1, .045)], WDL, seg=8))
LBARK, LEND = mat('Bark', 0x5E3F28), mat('WoodEnd', 0xD9B27C)
LX = x + BR + .3; k_ = 0
for r_, n_ in enumerate((6, 5, 4)):
    for c_ in range(n_):
        rr = .09 + ((k_ * 7) % 5 - 2) * .003; L = .45 + (k_ % 3 - 1) * .02
        yy = YF + .3 + c_ * .19 + r_ * .095; zz = .09 + r_ * .165
        yard.append(cone('SaunaLog', rr * 1.04, rr, L, (LX, yy, zz), LBARK, verts=9, rot=(0, math.pi / 2, 0)))
        for sd in (1, -1): yard.append(cone('SaunaLogEnd', rr * .91, rr * .91, .012, (LX + sd * (L / 2 + .001), yy, zz), LEND, verts=9, rot=(0, math.pi / 2, 0)))
        k_ += 1
yard.append(blob('SaunaWoodSnow', [{'co': (LX, YF + .5 + k * .19, .52), 'r': .07, 'size': (2.2, 1.6, .35)} for k in range(4)], SNOWW, res=.012, ratio=.5))
yard.append(blob('SaunaDrift', [{'co': (x + a_, b_, 0), 'r': r_, 'size': (2.4, 1.6, .55)} for (a_, b_, r_) in ((-.6, YB + .15, .25), (.4, YB + .15, .28), (-BR - .05, .5, .22), (BR - .1, YB - .2, .2))], SNOWW, res=.02, ratio=.4))
put(join_as(shell, 'BarrelShell'), bs); put(join_as(ends, 'BarrelEnds'), bs); put(join_as(yard, 'BarrelYard'), bs)

if PREVIEW:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'MATERIAL'; sh.show_shadows = True
    sc.render.resolution_x = sc.render.resolution_y = 440
    if not sc.world: sc.world = bpy.data.worlds.new('World')
    sc.world.color = (0.16, 0.13, 0.12)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); coll().objects.link(cam); sc.camera = cam
    for rt in roots:
        k, tz = {'Prop_bird': (.09, .07), 'Prop_hare': (.22, .2), 'Prop_chimes': (.3, -.25), 'Prop_bootmat': (.4, .1), 'Prop_boulder1': (.45, .3), 'Prop_boulder2': (.3, .15), 'Prop_boulder3': (.6, .3), 'Prop_shrub': (.4, .3),
                'Prop_rocker': (.5, .5), 'Prop_sled': (.5, .1), 'Prop_firepit': (.8, .2), 'Prop_icicles': (1.6, 0), 'Prop_icehut': (.9, .8), 'Prop_feeder': (.8, 1.1), 'Prop_signpost': (1.0, 1.1), 'Prop_telescope': (.7, 1.0), 'Prop_sauna': (1.5, 1.2), 'Prop_doghouse': (.6, .5), 'Prop_barrelsauna': (1.7, 1.3)}.get(rt.name, (1, 1.4))
        cam.location = rt.location + Vector((1.6 * k * 2.1, -2.6 * k * 2.1, tz + .2 * k * 2)); cam.rotation_euler = (rt.location + Vector((.1 * k, 0, tz)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PREVIEW, rt.name + '.png'); bpy.ops.render.render(write_still=True)

for rt in roots: rt.location = (0, 0, 0)
bpy.ops.object.select_all(action='DESELECT')
for rt in roots:
    rt.select_set(True)
    for c in rt.children_recursive: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'props.glb'), export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_cameras=False, export_lights=False)
print('PROPS_OK', len(roots))
