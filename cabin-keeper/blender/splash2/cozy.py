# ------------------------------------------------------------ what makes it an evening in: the inn's string lights, a picture, candles
STR = [mat('Bulb ' + h, h, .35, Emission_Color=(*[(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)], 1), Emission_Strength=2.6) for h in ('FFB347', 'FF7B5C', 'F7E27C', '9FD9A0', '8EC5FF')]      # inn_dress.gd STRING_COLS
WIRE = mat('Light wire', '1E2A1E', .7)
bulb = lathe('Bulb', [(r * 1.0, z * 1.0) for r, z in ((.0005, 0), (.0115, -.002), (.0125, -.016), (.019, -.024), (.025, -.036), (.026, -.05), (.022, -.064), (.014, -.077), (.005, -.085), (.0005, -.087))], STR[0], '01 Room', 24)      # its _bulb_mesh
cap = lathe('Bulb cap', [(.0005, .010), (.009, .010), (.0115, -.012), (.0005, -.012)], WIRE, '01 Room', 16)
def strand(a, b, sag, n):
    """The string lights from a to b, hanging `sag` at the middle: bulbs every so often on a wire."""
    P_ = [Vector(a).lerp(Vector(b), i / 60) - Vector((0, 0, sag * (1 - (i / 30 - 1) ** 2))) for i in range(61)]
    cu = bpy.data.curves.new('Light wire', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = .0035; sp = cu.splines.new('POLY'); sp.points.add(60); cu.materials.append(WIRE)
    for q, w_ in zip(sp.points, P_): q.co = (*w_, 1)
    C['01 Room'].objects.link(bpy.data.objects.new('Light wire', cu))
    for i in range(n):
        at_ = P_[round((i + .5) / n * 60)]; tilt = Matrix.Rotation(R.uniform(-.14, .14), 4, 'Y')
        for src_ in (bulb, cap):
            o = src_.copy(); C['01 Room'].objects.link(o); o.matrix_basis = T(at_) @ tilt @ S(.75)
            if src_ is bulb: o.material_slots[0].link = 'OBJECT'; o.material_slots[0].material = STR[i % 5]
strand((-1.55, 1.02, RUN + .92), (.42, 1.02, RUN + .92), .20, 11); strand((.42, 1.02, RUN + .92), (1.75, 1.02, RUN + .88), .15, 8)
for o in (bulb, cap): bpy.data.objects.remove(o)
pic = put('Decor_frame', '01 Room', T((.855, 1.05, RUN + .535)) @ S(.80))      # Biscuit and her kittens in pixels (picture.py)
ART = mat('Pixel Biscuit', 'FFFFFF', .85); n = ART.node_tree; tx, co = n.nodes.new('ShaderNodeTexImage'), n.nodes.new('ShaderNodeTexCoord')
tx.image = bpy.data.images.load(HERE + '/picture.png'); tx.interpolation = 'Closest'
for a, b in ((co.outputs['UV'], tx.inputs[0]), (tx.outputs[0], pbsdf(ART).inputs['Base Color'])): n.links.new(a, b)
for o in pic.children:
    if o.name.startswith('DecorCanvas'):
        o.material_slots[0].link = 'OBJECT'; o.material_slots[0].material = ART
        u_ = [tuple(q.uv) for q in o.data.uv_layers[0].data]; print('CANVAS', min(u_), max(u_), [round(q, 3) for q in o.dimensions])
def candle(name, at_, yaw):
    c_ = put(name, '02 Table and props', T(at_) @ RZ(yaw)); bpy.context.view_layer.update(); top_ = max((o.matrix_world @ Vector(q)).z for o in c_.children for q in o.bound_box)
    f_ = put('Decor_flame', '02 Table and props', T((at_[0], at_[1], top_ - .008)))
    for o in f_.children:
        o.visible_shadow = False
        for s_ in o.material_slots:
            if s_.material and s_.material.use_nodes: s_.link = 'OBJECT'; s_.material = FLAME
    return Vector((at_[0], at_[1], top_ + .02))
FLAME = mat('Candle flame', 'FFC98A', .5, Emission_Color=(1, .50, .14, 1), Emission_Strength=14)
WICKS = [candle('Decor_candleM', (.425, .36, RUN), .4), candle('Decor_candleS', (.455, .47, RUN), 2.1)]
CUT_ = 122
# the cocoa is hot: thin wisps curling off it, always rising
bpy.context.view_layer.update(); mb = [o.matrix_world @ Vector(q) for o in mug.children if 'andle' not in o.name for q in o.bound_box]; MX, MZ = Vector((.585, -.10, 0)), max(q.z for q in mb)
def wisp(i, dx, wide, high, amt):
    m = bpy.data.materials.new('Steam %d' % i); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); nn, L_ = t.nodes.new, t.links.new
    def M(op, a, b=0., c=None):
        q = nn('ShaderNodeMath'); q.operation = op
        for k, v in enumerate((a, b, c)):
            if v is None: continue
            if isinstance(v, (int, float)): q.inputs[k].default_value = v
            else: L_(v, q.inputs[k])
        return q.outputs[0]
    uv_ = nn('ShaderNodeTexCoord'); sx = nn('ShaderNodeSeparateXYZ'); L_(uv_.outputs['UV'], sx.inputs[0]); u, v = sx.outputs[0], sx.outputs[1]
    clock = nn('ShaderNodeValue'); clock.name = 'Rise'
    for f in (1, CUT_): clock.outputs[0].default_value = f / 30 * .42; clock.outputs[0].keyframe_insert('default_value', frame=f)
    for c in curves(t): c.extrapolation = 'LINEAR'; [setattr(q, 'interpolation', 'LINEAR') for q in c.keyframe_points]
    def noise_(su, sv, w_, det):
        cb, ns = nn('ShaderNodeCombineXYZ'), nn('ShaderNodeTexNoise'); L_(M('MULTIPLY', u, su), cb.inputs[0]); L_(M('MULTIPLY', M('SUBTRACT', v, clock.outputs[0]), sv), cb.inputs[1]); cb.inputs[2].default_value = i * 5.3 + w_; ns.inputs['Scale'].default_value = 1; ns.inputs['Detail'].default_value = det; L_(cb.outputs[0], ns.inputs['Vector']); return ns.outputs[0]
    bent = M('ADD', M('SUBTRACT', u, .5), M('MULTIPLY', M('SUBTRACT', noise_(.4, 3.4, 0, 1), .5), M('MULTIPLY', M('POWER', v, .8), 1.5)))      # it wanders more the higher it gets
    thick = M('ADD', M('MULTIPLY', v, .13), .055); body_ = M('EXPONENT', M('MULTIPLY', M('POWER', M('ABSOLUTE', M('DIVIDE', bent, thick)), 2.), -1.))
    fade = M('MULTIPLY', M('SMOOTH_MIN', M('MULTIPLY', v, 7.), 1., .3), M('POWER', M('SUBTRACT', 1., v), 1.3)); edge = M('MULTIPLY', M('SUBTRACT', 1., M('POWER', M('ABSOLUTE', M('MULTIPLY', M('SUBTRACT', u, .5), 2.)), 4.)), 1.)
    a_ = M('MULTIPLY', M('MULTIPLY', M('MULTIPLY', body_, fade), edge), M('MULTIPLY', M('ADD', noise_(5, 5, 9, 3), .15), amt)); clampd = M('MINIMUM', M('MAXIMUM', a_, 0.), 1.)
    o_, mx, tr, em = nn('ShaderNodeOutputMaterial'), nn('ShaderNodeMixShader'), nn('ShaderNodeBsdfTransparent'), nn('ShaderNodeEmission'); em.inputs[0].default_value = (1, .86, .70, 1); em.inputs[1].default_value = .75
    L_(clampd, mx.inputs[0]); L_(tr.outputs[0], mx.inputs[1]); L_(em.outputs[0], mx.inputs[2]); L_(mx.outputs[0], o_.inputs[0])
    o = mesh('Steam %d' % i, [(-wide / 2, 0, 0), (wide / 2, 0, 0), (wide / 2, 0, high), (-wide / 2, 0, high)], [(0, 1, 2, 3)], m, '02 Table and props'); l_ = o.data.uv_layers.new()
    for q, c in zip(l_.data, ((0, 0), (1, 0), (1, 1), (0, 1))): q.uv = c
    o.location = (MX.x + dx, MX.y + .01 * i, MZ - .012); o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
for i, a in enumerate(((-.018, .13, .24, 1.25), (.020, .12, .20, 1.1), (.002, .15, .30, .9))): wisp(i, *a)
