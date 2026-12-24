# ------------------------------------------------------------ the snow in the globe: flakes carried by the water her tap sets turning
# Change these and run build.py again. Baked to snow.pc2, which the Mesh Cache modifier on "Globe snow" plays.
import numpy as np, struct
FLAKES, TAP, FALL, SPIN, LIFT = 1100, 34, .060, .70, .85
rg = np.random.default_rng(5); fps = 30; SUB = 4; dt = 1 / fps / SUB
def gnd(p): t = np.clip((p[:, 1] + .02) / .11, 0, 1); q = np.clip((np.abs(p[:, 0]) - .10) / .12, 0, 1); return -.158 + .118 * t * t * (3 - 2 * t) * (1 - .75 * q * q * (3 - 2 * q)) + .004
pos = np.zeros((FLAKES, 3)); a = rg.uniform(0, 2 * np.pi, FLAKES); r_ = .20 * np.sqrt(rg.random(FLAKES)); pos[:, 0], pos[:, 1] = r_ * np.cos(a), r_ * np.sin(a); pos[:, 2] = gnd(pos)
idle = np.arange(FLAKES) < 55; d_ = rg.normal(size=(55, 3)); d_ /= np.linalg.norm(d_, axis=1)[:, None]; pos[:55] = d_ * .235 * rg.random(55)[:, None] ** (1 / 3); pos[:55, 2] = np.maximum(pos[:55, 2], gnd(pos[:55]))
vel = np.zeros_like(pos); wait = rg.gamma(1.4, .11, FLAKES); up = rg.uniform(.35, 1.35, FLAKES)[:, None]; term = FALL * rg.uniform(.6, 1.35, FLAKES); ph = rg.uniform(0, 6.28, (4, 3)); out_ = []
def water(p, t):
    """The water's own speed: a turn round the glass, up at the wall and down the middle, broken up by eddies, dying away."""
    if t <= 0: return np.zeros_like(p)
    r = np.hypot(p[:, 0], p[:, 1]) + 1e-6; q = r / .25; grow = 1 - np.exp(-t / .10); die = np.exp(-t / 1.5); w = np.zeros_like(p)
    s = SPIN * grow * die * q * np.clip(1.25 - q * q * .7, 0, 1); w[:, 0] += -p[:, 1] / r * s; w[:, 1] += p[:, 0] / r * s
    w[:, 2] += LIFT * grow * np.exp(-t / .55) * (.35 + q * q) * np.clip(1 - (p[:, 2] + .05) / .30, 0, 1.2)
    for i, k in enumerate((14, 23, 37, 52)):
        m = .30 * grow * np.exp(-t / 1.1) * (14 / k) ** .5
        w[:, 0] += m * np.sin(k * p[:, 1] + ph[i, 0] + t * 2.1) * np.cos(k * p[:, 2] + ph[i, 1]); w[:, 1] += m * np.sin(k * p[:, 2] + ph[i, 1] - t * 1.7) * np.cos(k * p[:, 0] + ph[i, 2]); w[:, 2] += m * .8 * np.sin(k * p[:, 0] + ph[i, 2] + t) * np.cos(k * p[:, 1] + ph[i, 0])
    return w
for fr in range(1, 136):
    out_.append(pos.copy())
    for s in range(SUB):
        t = (fr - TAP) / fps + s * dt; w = water(pos, t) * up; held = (t < wait) & ~idle; rest = (pos[:, 2] <= gnd(pos) + .0005) & (np.linalg.norm(w, axis=1) < .07)
        want = w - np.stack([0 * term, 0 * term, term], 1); vel += (want - vel) * (1 - math.exp(-dt / .07)); vel[held | rest] = 0; pos += vel * dt
        g = gnd(pos); low = pos[:, 2] < g; pos[low, 2] = g[low]; vel[low, 2] = np.abs(vel[low, 2]) * .2; R_ = np.linalg.norm(pos, axis=1); o_ = R_ > GR - .006; k = ((GR - .006) / R_[o_])[:, None]; nrm = pos[o_] / R_[o_][:, None]; pos[o_] *= k; vel[o_] -= nrm * np.maximum(0, (vel[o_] * nrm).sum(1))[:, None]
        inb = (np.abs(pos[:, 0]) < .185) & (np.abs(pos[:, 1] - KY) < DP / 2 + .004) & (pos[:, 2] < KZ - GC + 7 * CE + .012); sg = np.where(pos[inb, 1] > KY, 1, -1); pos[inb, 1] = KY + sg * (DP / 2 + .004)
with open(HERE + '/snow.pc2', 'wb') as f:
    f.write(struct.pack('<12siiffi', b'POINTCACHE2\0', 1, FLAKES, 1., 1., 135)); [f.write(p.astype('<f4').tobytes()) for p in out_]
def flakes(n, pts, rad, k, m):
    """Points, each drawn as a small lump of snow."""
    o = mesh(n, [tuple(p) for p in pts], [], m, k); at_ = o.data.attributes.new('size', 'FLOAT', 'POINT'); at_.data.foreach_set('value', rad)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1); l_ = bpy.context.object; l_.name = n + ' (one flake)'; into(l_, '07 Snow'); l_.scale = (1, 1, .8); l_.data.materials.append(m); l_.data.polygons.foreach_set('use_smooth', [True] * len(l_.data.polygons)); l_.hide_render = l_.hide_viewport = True
    g = bpy.data.node_groups.new(n, 'GeometryNodeTree'); g.interface.new_socket('Geometry', in_out='INPUT', socket_type='NodeSocketGeometry'); g.interface.new_socket('Geometry', in_out='OUTPUT', socket_type='NodeSocketGeometry'); nn = g.nodes.new
    i, o_, inst, info, at2 = nn('NodeGroupInput'), nn('NodeGroupOutput'), nn('GeometryNodeInstanceOnPoints'), nn('GeometryNodeObjectInfo'), nn('GeometryNodeInputNamedAttribute')
    info.inputs['Object'].default_value = l_; at2.inputs['Name'].default_value = 'size'; g.links.new(i.outputs[0], inst.inputs['Points']); g.links.new(info.outputs['Geometry'], inst.inputs['Instance']); g.links.new(at2.outputs[0], inst.inputs['Scale']); g.links.new(inst.outputs[0], o_.inputs[0])
    return o, g
FLK = mat('Snowflake', 'F2F6FF', .8); pbsdf(FLK).inputs['Emission Color'].default_value = (.75, .85, 1, 1); pbsdf(FLK).inputs['Emission Strength'].default_value = .12
sn, sg_ = flakes('Globe snow', out_[0], rg.uniform(.0010, .0024, FLAKES), '07 Snow', FLK); par(sn, globe); sn.location = (0, 0, GC)
mc = sn.modifiers.new('Swirl', 'MESH_CACHE'); mc.cache_format = 'PC2'; mc.filepath = HERE + '/snow.pc2'; mc.frame_start = 1; gm = sn.modifiers.new('Flakes', 'NODES'); gm.node_group = sg_
