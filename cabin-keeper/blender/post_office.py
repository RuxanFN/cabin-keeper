# ---------------------------------------------------------------- Maplewood Falls: the post office (walk-in)
# Run by build_town.py (after the shops and the lettering helpers). All you see of it is clay: build_post.py (clay_post.glb)
# outside and build_post_inside.py (clay_post_in.glb) inside, on these measurements; here are its glass, ceiling, colliders and
# the porch's concrete floor (boots leave tracks on it). weather(), the texture pass every other building uses, is here too.
# Origin at the middle of the front wall on the ground, front facing Blender -Y (Godot +Z), like the shops.
X0 = 200
_W, _D, _DX = 7.0, 6.0, -1.75       # width, depth, the door's middle
_sides = [((s_ * 3.41, y_, 1.65), (.02, 1.0, 1.3)) for s_, y_ in ((1, 1.2), (-1, 4.9))]   # the side windows
po = clay_shell('Post', X0, _W, _D, .18, .05, 3.25, 3.4, 4.2, [(-.05, 2.65, .95, 2.45)], (_DX - .525, _DX + .525, 0, 2.84), (-1.0, 1.9, 2.5), (.4, 4.55, .05), steps=False,
    solid=[*[((s_ * 3.42, -1.1, 3.2), (.2, 2.2, .9)) for s_ in (-1, 1)], ((0, -1.1, 3.06), (_W, 2.2, .1)), *[((s_ * 3.2, -1.75, 1.35), (.56, .56, 2.7)) for s_ in (-1, 1)]],
    glass=[((_DX, -.002, 2.61), (1.05, .02, .46)), *_sides])
put(box('PoPorch', (_W + .06, 2.1, .06), (X0, -1.05, .03), mat('PoConcrete', 0xB9B5AE, .9)), po)

# ---------------------------------------------------------------- weathered textures (po_textures.py)
# Each flat material on a building's meshes with a recipe in po_textures.SPECS is swapped for a textured copy
# (albedo, roughness, normal; WEBP like the asphalt), and those meshes get box-mapped UVs in metres / the recipe's tile:
# faces looking along y take (x, z), along x take (y, z), up or down take (x, y). Other buildings keep their materials.
sys.path.insert(0, HERE); import po_textures as _pt
_tex_cache = {}
def _pbr(name, prefix):
    """A textured copy of material `name` (po_textures recipe): albedo, roughness and normal maps, metalness kept."""
    a, r, nrm, tile = _pt.make(name); n = a.shape[0]
    def img(nm, rgb, data):
        im = bpy.data.images.new(nm, n, n, alpha=False, is_data=data)
        if data: im.colorspace_settings.name = 'Non-Color'
        px = np.ones((n, n, 4), np.float32); px[..., :3] = rgb
        im.pixels.foreach_set(px.ravel()); im.update(); im.file_format = 'WEBP'; im.pack(); return im
    src = bpy.data.materials[name]; nm_ = (name if name.startswith(prefix) else prefix + name) + 'Tex'
    m = bpy.data.materials.new(nm_)
    m.use_nodes = True; nt = m.node_tree; bsdf = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
    sb = src.node_tree.nodes.get('Principled BSDF')
    if sb: bsdf.inputs['Metallic'].default_value = sb.inputs['Metallic'].default_value
    ta = nt.nodes.new('ShaderNodeTexImage'); ta.image = img(nm_ + 'Albedo', a, False)
    tr = nt.nodes.new('ShaderNodeTexImage'); tr.image = img(nm_ + 'Rough', r[..., None].repeat(3, -1), True)
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img(nm_ + 'Normal', nrm, True)
    sep = nt.nodes.new('ShaderNodeSeparateColor'); nmap = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(ta.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(tr.outputs['Color'], sep.inputs['Color']); nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness'])
    nt.links.new(tn.outputs['Color'], nmap.inputs['Color']); nt.links.new(nmap.outputs['Normal'], bsdf.inputs['Normal'])
    return m, tile
def _box_uv(o, tile, x0):
    me = o.data; mw = o.matrix_world; r3 = mw.to_3x3()
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    for p_ in me.polygons:
        n_ = r3 @ p_.normal; ax = max(range(3), key=lambda i: abs(n_[i]))
        for li in p_.loop_indices:
            w = mw @ me.vertices[me.loops[li].vertex_index].co; x, y, z = w.x - x0, w.y, w.z
            u, v = (x, z) if ax == 1 else (y, z) if ax == 0 else (x, y)
            uv.data[li].uv = (u / tile, v / tile)
def weather(root, x0=0.0, prefix='Po'):
    """Swap every material under `root` that has a recipe in po_textures.SPECS for its textured copy (one per prefix and
    material) and give those meshes box-mapped UVs. Other buildings keep their flat materials."""
    bpy.context.view_layer.update(); n = 0
    for o in [c for c in root.children_recursive if c.type == 'MESH']:
        hit = None
        for slot in o.material_slots:
            nm = slot.material.name if slot.material else ''
            if nm in _pt.SPECS:
                key = (prefix, nm)
                if key not in _tex_cache: _tex_cache[key] = _pbr(nm, prefix); n += 1
                slot.material, hit = _tex_cache[key]
        if hit: _box_uv(o, hit, x0)
    return n
print('PO_TEXTURED', weather(po, X0, 'Po'), 'materials')
