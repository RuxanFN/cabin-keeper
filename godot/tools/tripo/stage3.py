# low-poly Tripo body (T-pose, facing +X) -> game person: faces -Y (glTF +Z), shoulders at 1.2 m, arms down, skinned to a
# skeleton whose joints match people.gltf (Person > Torso > Head / ArmL > ElbowL ..., Person > LegL > KneeL ...)
import bpy, sys, math, json
import numpy as np
from mathutils import Vector, Matrix
a = sys.argv[sys.argv.index('--')+1:]
src, out = a[0], a[1]; opt = json.loads(a[2]) if len(a) > 2 else {}
bpy.ops.wm.open_mainfile(filepath=src)
o = bpy.data.objects['Body']
me = o.data; n = len(me.vertices)
P = np.empty(n * 3); me.vertices.foreach_get('co', P); P = P.reshape(n, 3)
P = P @ np.array(o.matrix_world.to_3x3()).T
o.matrix_world = Matrix.Identity(4)
# face -Y with the arms along X: Tripo's GLB exports already do; an older one faced +X with its arms along Y
if np.ptp(P[:, 1]) > np.ptp(P[:, 0]): P = P[:, [1, 0, 2]] * np.array([1, -1, 1])
if 'turn' in opt: P = P @ np.array(Matrix.Rotation(math.radians(opt['turn']), 3, 'Z')).T
at = np.array([(P[:, 0].max() + P[:, 0].min()) / 2, np.median(P[:, 1]), P[:, 2].min()])
if 'h' in opt: at[:2] = 0   # a sculpt stands where it was made; h: its height without the hat, which the shares below are of
P -= at
H = opt.get('h', P[:, 2].max()); X, Y, Z = P[:, 0], P[:, 1], P[:, 2]; ax = np.abs(X); mx = ax.max()
def sm(v, a, b): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
# arms: the outer part of the span; their axis height, band and the torso's width below the armpits
outer = ax > .62 * mx
za = float(np.median(Z[outer]))
mid = (ax > .5 * mx) & (ax < .62 * mx) & (np.abs(Z - za) < .12 * H)   # near the arm's height: not a stick held behind
zlo, zhi = (float(v) for v in np.percentile(Z[mid], [4, 96]))   # percentiles: a held stick or pipe must not stretch the band
r = (zhi - zlo) / 2
chest = (Z > zlo - .09 * H) & (Z < zlo - .03 * H) & (ax < .5 * mx)
w = float(min(X[chest].max(), -X[chest].min())) if chest.any() else .2 * mx   # the narrower side: a bag or satchel widens one
xs = opt.get('shoulder', .82) * w
xe = xs + (mx - xs) * opt.get('elbow', .5)
# hips: the lowest height the gap between the legs closes; long coats and skirts close it near the ground
zc = 0.0
for z in np.arange(.02 * H, .6 * H, .004 * H):
    if ((np.abs(X) < .015 * H) & (np.abs(Z - z) < .004 * H) & (np.abs(Y) < .1 * H)).any(): zc = z; break
zh = zc + .02 * H if .35 * za < zc < .6 * za else .5 * za
zh = opt.get('hip', zh / za) * za
zk = opt.get('knee', .5) * zh
feet = Z < .1 * H
xl = float(np.mean(np.abs(X[feet]))) if feet.any() else .08 * H
zn = za + opt.get('neck', .06) * H
print('H %.3f span %.3f za %.3f band %.3f-%.3f torso w %.3f xs %.3f xe %.3f crotch %.3f hip %.3f knee %.3f legx %.3f neck %.3f' % (H, mx, za, zlo, zhi, w, xs, xe, zc, zh, zk, xl, zn))
# weights
side = np.sign(X)
near = 1 - sm(ax, w + .03 * H, w + opt.get('drape', .07) * H)   # (drape: fur or sleeves hanging under the arm stay with the body that far out) by the body only the arm's own height band goes with it; further out, everything does
band = sm(Z, zlo - .015 * H, zlo + .02 * H) * (1 - sm(Z, zhi + .015 * H, zhi + .04 * H))
bl = opt.get('blend', 1.0)   # width of the shoulder's soft join; a narrow one stops thick shoulder fur fanning out
wa = sm(ax, xs - .03 * bl * H, xs + .05 * bl * H) * (near * band + 1 - near)
# only the arm itself: far below its band (curled shoe tips, a satchel, a cape's hem) or well in front of or behind it (a cape,
# a stick on the back) stays with the body, or the arms swing it about when they move
ya = float(np.median(Y[outer]))
wa *= sm(Z, zlo - opt.get('below', .12) * H, zlo - .05 * H)
wa *= 1 - sm(np.abs(Y - ya), 1.4 * r + opt.get('depth', .02) * H, 2.2 * r + opt.get('depth', .02) * H + .02 * H)
wa *= 1 - sm(Z, zn, zn + .03 * H) * (1 - sm(ax, .55 * mx, .65 * mx))   # a wide hat brim stays with the head; big mittens rise above the neck too
wa *= 1 - sm(Z, zhi + .005 * H, zhi + .03 * H) * (1 - sm(ax, xs + .45 * (xe - xs), xe))   # sitting on top of the shoulder (epaulettes, a cape's yoke, collars): the body's, or the arms-down swing tips it over the arm
we = wa * sm(ax, xe - .03 * H, xe + .03 * H)
wl = (1 - sm(Z, zh - .05 * H, zh + .02 * H)) * (1 - wa)
wk = wl * (1 - sm(Z, zk - .03 * H, zk + .03 * H))
wh = sm(Z, zn - .025 * H, zn + .004 * H) * (1 - wa)   # the whole head turns as one; the blend is at the neck, not up the face (it skewed a turned face)
legL = sm(X, -.03 * H, .03 * H)   # +X is the person's left
xf = mx - opt.get('knuckle', .05) * H   # the mitten's knuckles: its far half (the fingers) curls round what it holds
wf = we * sm(ax, xf - .012 * H, xf + .012 * H)
we = we - wf
W = {'Head': wh, 'ArmL': (wa - we - wf) * (side > 0), 'ElbowL': we * (side > 0), 'ArmR': (wa - we - wf) * (side < 0), 'ElbowR': we * (side < 0),
     'FingL': wf * (side > 0), 'FingR': wf * (side < 0),
     'LegL': (wl - wk) * legL, 'KneeL': wk * legL, 'LegR': (wl - wk) * (1 - legL), 'KneeR': wk * (1 - legL)}
W['Torso'] = np.clip(1 - sum(W.values()), 0, 1)
if 'slim' in opt:   # very thick arms (the yeti's fur) hang out wide: pull the arm in toward its own axis first
    f = 1 - wa * (1 - opt['slim'])
    P[:, 2] = za + (P[:, 2] - za) * f; P[:, 1] = P[:, 1] * f
# arms down, as a curve: each arm bends down over the shoulder from near the neck out past the shoulder joint, the way a
# real shoulder rounds into the arm (swinging it about one pivot left a square 90-degree shoulder); the part above the
# armpit bends with it, the side of the body below it does not. First each mitten turns on the forearm (more toward the
# wrist, none at the elbow) until its palm faces down in the T-pose, so the hanging arm rests palm to the leg, thumb forward.
L = mx - xs
phi = math.asin(min(.9, max(.12, (w + r * 1.1 - xs) / (.55 * L)))) + opt.get('splay', 0.0)
th = math.pi / 2 - phi
print('arm angle from vertical %.1f deg' % math.degrees(phi))
xb = .45 * w                                   # where the bend starts, by the neck
Lb = (xs - xb) + .35 * (xe - xs)               # how long the curve is
ya = float(np.median(Y[outer]))
for s, k in ((1, 'L'), (-1, 'R')):
    arm = (W['Arm' + k] + W['Elbow' + k] + W['Fing' + k]) > .002
    hand = arm & (X * s > mx - .09 * H)   # the mitten, past its cuff
    if hand.sum() > 20:   # the flat of the mitten: its thinnest direction across the arm
        Q = np.stack([Y[hand] - Y[hand].mean(), Z[hand] - Z[hand].mean()], 1)
        ev, evec = np.linalg.eigh(Q.T @ Q)
        t0 = evec[:, 0]
        # turn that to vertical by the smallest turn: bent down, the flat then faces the leg (palm in), never the front
        tw = math.pi / 2 - math.atan2(t0[1], t0[0])
        tw = (tw + math.pi / 2 - .35) % math.pi - math.pi / 2 + .35   # a quarter turn is +90, never -90 (that showed the palm, thumb back)
        if ev[0] > .6 * ev[1]:
            tw = 0.0   # a round mitten has no flat side to turn
        tw = opt.get('twist' + k, tw)
        f = sm(X * s, xe, xe + .6 * (mx - xe)) * (W['Arm' + k] + W['Elbow' + k] + W['Fing' + k])
        a_ = tw * f; c, sn = np.cos(a_), np.sin(a_)
        dy, dz = Y - ya, Z - za
        Yn = ya + dy * c - dz * sn; Zn = za + dy * sn + dz * c
        P[:, 1] = np.where(arm, Yn, P[:, 1]); P[:, 2] = np.where(arm, Zn, P[:, 2])
        print('palm twist %s %.0f deg (flatness %.2f)' % (k, math.degrees(tw), ev[0] / ev[1]))
X, Y, Z = P[:, 0], P[:, 1], P[:, 2]
def bend(x, z, s):
    u = x * s - xb; v = z - za; R = Lb / th
    a_ = np.clip(u / Lb, 0, 1) * th
    bx = xb + (R + v) * np.sin(a_); bz = za - R + (R + v) * np.cos(a_)
    over = np.maximum(u - Lb, 0)
    bx = bx + over * np.cos(th); bz = bz - over * np.sin(th)
    bx = np.where(u <= 0, x * s, bx); bz = np.where(u <= 0, z, bz)
    return bx * s, bz
cap = sm(Z, zlo - .01 * H, zlo + .03 * H) * (1 - sm(Z, zn - .02 * H, zn + .01 * H))   # the shoulder: above the armpit, below the neck (a hat brim is not)
cap *= 1 - sm(np.abs(Y - ya), 1.4 * r + .02 * H, 2.2 * r + .04 * H)   # and level with the arm front to back (a pack or a cape behind it is not)
for s, k in ((1, 'L'), (-1, 'R')):
    side = (X * s) > 0
    m = np.clip(np.maximum(W['Arm' + k] + W['Elbow' + k] + W['Fing' + k], cap * sm(ax, xb, xs)), 0, 1) * side
    bx, bz = bend(X, Z, s)
    P[:, 0] = P[:, 0] + (bx - P[:, 0]) * m; P[:, 2] = P[:, 2] + (bz - P[:, 2]) * m
    X, Z = P[:, 0], P[:, 2]
for s, k in ((1, 'L'), (-1, 'R')):   # check: the hanging mitten's flat should face sideways (0 deg), not forward (90)
    hm = ((W['Arm' + k] + W['Elbow' + k] + W['Fing' + k]) > .5) & (Z < np.percentile(Z[(W['Arm' + k] + W['Elbow' + k] + W['Fing' + k]) > .5], 12))
    if hm.sum() > 20:
        Q = np.stack([X[hm] - X[hm].mean(), Y[hm] - Y[hm].mean()], 1)
        ev, evec = np.linalg.eigh(Q.T @ Q)
        print('palm %s faces %.0f deg from the leg (flatness %.2f)' % (k, math.degrees(math.atan2(abs(evec[1, 0]), abs(evec[0, 0]))), ev[0] / ev[1]))
J = {'Torso': Vector((0, 0, 0)), 'Head': Vector((0, 0, zn)), 'LegL': Vector((xl, 0, zh)), 'LegR': Vector((-xl, 0, zh)),
     'KneeL': Vector((xl, 0, zk)), 'KneeR': Vector((-xl, 0, zk))}
for s, k in ((1, 'L'), (-1, 'R')):
    for name, x in (('Arm', xs), ('Elbow', xe), ('Hand', mx - opt.get('hand', .05) * H), ('Fing', xf)):
        bx, bz = bend(np.array([x * s]), np.array([za]), s)
        J[name + k] = Vector((float(bx[0]), 0, float(bz[0])))
# shoulders at 1.2 m like people.gltf
k = k_all = opt.get('shoulder_h', 1.2) / za
P *= k
for j in J: J[j] = J[j] * k
me.vertices.foreach_set('co', P.ravel()); me.update()
# skeleton: bones point up with no roll, so each has no rotation of its own in glTF; Person > Torso > ..., Person > LegL > KneeL
PAR = {'Torso': None, 'Head': 'Torso', 'ArmL': 'Torso', 'ElbowL': 'ArmL', 'ArmR': 'Torso', 'ElbowR': 'ArmR', 'LegL': None, 'KneeL': 'LegL', 'LegR': None, 'KneeR': 'LegR',
       'FingL': 'ElbowL', 'FingR': 'ElbowR'}
person = bpy.data.objects.new('Person', None); bpy.context.collection.objects.link(person)
arm = bpy.data.objects.new('Skel', bpy.data.armatures.new('Skel')); bpy.context.collection.objects.link(arm); arm.parent = person
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
for j in PAR:
    b = arm.data.edit_bones.new('b_' + j); b.head = J[j]; b.tail = J[j] + Vector((0, 0, .08)); b.roll = 0
for j, p in PAR.items():
    if p: arm.data.edit_bones['b_' + j].parent = arm.data.edit_bones['b_' + p]
bpy.ops.object.mode_set(mode='OBJECT')
# joints as plain nodes with the same names and hierarchy as people.gltf (Guest rotates these; TripoSkin copies them to the bones)
E = {}
for j in PAR:
    e = bpy.data.objects.new(j, None); bpy.context.collection.objects.link(e); E[j] = e
for j, p in PAR.items():
    E[j].parent = E[p] if p else person
    E[j].location = J[j] - (J[p] if p else Vector())
for k in 'LR':   # where the mitten is, for Guest.hand_offs (people.gltf's is Guest.HAND_OFF)
    e = bpy.data.objects.new('Hand' + k, None); bpy.context.collection.objects.link(e); e.parent = E['Elbow' + k]; e.location = J['Hand' + k] - J['Elbow' + k]
o.parent = arm
worn = bpy.data.objects.get('Worn')   # something solid sculpt_<key>.py hangs on the chest (headphones): not skinned, it rides the Torso joint
if worn: worn.data.transform(Matrix.Scale(k_all, 4) @ Matrix.Translation(-Vector(at))); worn.parent = E['Torso']
for j in PAR:
    g = o.vertex_groups.new(name='b_' + j); wj = W[j]
    for i in np.nonzero(wj > .002)[0]: g.add([int(i)], float(wj[i]), 'REPLACE')
md = o.modifiers.new('Armature', 'ARMATURE'); md.object = arm
img = bpy.data.images.get('BodyTex')
if img and img.size[0] > opt.get('tex', 1024): img.scale(opt.get('tex', 1024), opt.get('tex', 1024))
bpy.ops.wm.save_as_mainfile(filepath=out.replace('.glb', '_rig.blend'), compress=True)
bpy.ops.object.select_all(action='SELECT')
rm = bpy.data.images.get('BodyRM')
if rm is not None:
    px = np.array(rm.pixels[:], dtype=np.float32).reshape(-1, 4)
    px[:, 1] = np.where(px[:, 2] > .5, px[:, 1], .78 + .22 * px[:, 1])   # matte clay; metal keeps its own
    rm.pixels[:] = px.ravel()
    rm.update()
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_skins=True, export_animations=False,
    export_image_format='WEBP', export_image_quality=88, export_apply=False)
print('JOINTS', {j: [round(v, 3) for v in J[j]] for j in J})
