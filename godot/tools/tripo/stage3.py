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
P[:, 0] -= (P[:, 0].max() + P[:, 0].min()) / 2; P[:, 1] -= np.median(P[:, 1]); P[:, 2] -= P[:, 2].min()
H = P[:, 2].max(); X, Y, Z = P[:, 0], P[:, 1], P[:, 2]; ax = np.abs(X); mx = ax.max()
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
we = wa * sm(ax, xe - .03 * H, xe + .03 * H)
wl = (1 - sm(Z, zh - .05 * H, zh + .02 * H)) * (1 - wa)
wk = wl * (1 - sm(Z, zk - .03 * H, zk + .03 * H))
wh = sm(Z, zn - .015 * H, zn + .03 * H) * (1 - wa)
legL = sm(X, -.03 * H, .03 * H)   # +X is the person's left
W = {'Head': wh, 'ArmL': (wa - we) * (side > 0), 'ElbowL': we * (side > 0), 'ArmR': (wa - we) * (side < 0), 'ElbowR': we * (side < 0),
     'LegL': (wl - wk) * legL, 'KneeL': wk * legL, 'LegR': (wl - wk) * (1 - legL), 'KneeR': wk * (1 - legL)}
W['Torso'] = np.clip(1 - sum(W.values()), 0, 1)
if 'slim' in opt:   # very thick arms (the yeti's fur) hang out wide: pull the arm in toward its own axis first
    f = 1 - wa * (1 - opt['slim'])
    P[:, 2] = za + (P[:, 2] - za) * f; P[:, 1] = P[:, 1] * f
# arms down: swing each arm about its shoulder (front-back axis) until its inside clears the body
L = mx - xs
phi = math.asin(min(.9, max(.12, (w + r * 1.1 - xs) / (.55 * L)))) + opt.get('splay', 0.0)
th = math.pi / 2 - phi
print('arm angle from vertical %.1f deg' % math.degrees(phi))
J = {'Torso': Vector((0, 0, 0)), 'Head': Vector((0, 0, zn)), 'ArmL': Vector((xs, 0, za)), 'ArmR': Vector((-xs, 0, za)),
     'ElbowL': Vector((xe, 0, za)), 'ElbowR': Vector((-xe, 0, za)), 'LegL': Vector((xl, 0, zh)), 'LegR': Vector((-xl, 0, zh)),
     'KneeL': Vector((xl, 0, zk)), 'KneeR': Vector((-xl, 0, zk))}
for s, k in ((1, 'L'), (-1, 'R')):
    R = np.array(Matrix.Rotation(s * th, 3, 'Y'))
    S = np.array(J['Arm' + k]); t = s * th * (W['Arm' + k] + W['Elbow' + k])   # each vertex turns by its share of the angle: no LBS pinch
    d = P - S; c, sn = np.cos(t), np.sin(t)
    P = np.stack([d[:, 0] * c + d[:, 2] * sn, d[:, 1], -d[:, 0] * sn + d[:, 2] * c], 1) + S
    J['Elbow' + k] = Vector(R @ (np.array(J['Elbow' + k]) - S) + S)
    J['Hand' + k] = Vector(R @ (np.array((s * (mx - opt.get('hand', .05) * H), 0, za)) - S) + S)
# shoulders at 1.2 m like people.gltf
k = opt.get('shoulder_h', 1.2) / za
P *= k
for j in J: J[j] = J[j] * k
me.vertices.foreach_set('co', P.ravel()); me.update()
# skeleton: bones point up with no roll, so each has no rotation of its own in glTF; Person > Torso > ..., Person > LegL > KneeL
PAR = {'Torso': None, 'Head': 'Torso', 'ArmL': 'Torso', 'ElbowL': 'ArmL', 'ArmR': 'Torso', 'ElbowR': 'ArmR', 'LegL': None, 'KneeL': 'LegL', 'LegR': None, 'KneeR': 'LegR'}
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
for j in PAR:
    g = o.vertex_groups.new(name='b_' + j); wj = W[j]
    for i in np.nonzero(wj > .002)[0]: g.add([int(i)], float(wj[i]), 'REPLACE')
md = o.modifiers.new('Armature', 'ARMATURE'); md.object = arm
img = bpy.data.images.get('BodyTex')
if img and img.size[0] > opt.get('tex', 1024): img.scale(opt.get('tex', 1024), opt.get('tex', 1024))
bpy.ops.wm.save_as_mainfile(filepath=out.replace('.glb', '_rig.blend'), compress=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_skins=True, export_animations=False,
    export_image_format='WEBP', export_image_quality=88, export_apply=False)
print('JOINTS', {j: [round(v, 3) for v in J[j]] for j in J})
