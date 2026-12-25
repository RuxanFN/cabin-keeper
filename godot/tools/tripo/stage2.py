# hi-poly Tripo body (stage1) -> low-poly game body with Tripo's colour, roughness/metal and surface detail baked onto it.
# Decimating Tripo's mesh slides its corners across colour borders (red bled onto gold, white onto the hat), so the maps
# are baked fresh from the hi-poly onto the low one's own UVs: colour and roughness/metal as emission (no lighting, metal
# kept as it is), and a tangent normal map that carries the creases, seams and stitching the low mesh can't.
# (Until 2026-12-18 this voxel-remeshed, smoothed six times and baked colour only, at 1024 px: everything melted to clay.)
import bpy, sys, time, json
import numpy as np
a = sys.argv[sys.argv.index('--')+1:]
src, out = a[0], a[1]; opt = json.loads(a[2]) if len(a) > 2 else {}
TRIS = opt.get('tris', 60000); RES = opt.get('res', 2048)
bpy.ops.wm.open_mainfile(filepath=src)
t = time.time()
hi = bpy.data.objects['Body']; hi.name = 'Hi'
H = hi.dimensions.z
lo = hi.copy(); lo.data = hi.data.copy(); lo.name = 'Body'; bpy.context.collection.objects.link(lo)
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = lo; lo.select_set(True)
if opt.get('face'):   # a sculpt's face: smooth, so the thinning below would leave it a few big triangles that bake the hair's colour onto the
    # forehead and lose the eyes (TripoSkin.surf). It is thinned to `face` points by itself, then left alone while the rest is.
    co = np.empty(len(lo.data.vertices) * 3); lo.data.vertices.foreach_get('co', co); x, y, z = co.reshape(-1, 3).T
    fv = np.flatnonzero((np.abs(x) < .09) & (y < -.05) & (z > .765) & (z < .905)); lo.vertex_groups.new(name='Face').add(fv.tolist(), 1.0, 'REPLACE')
    tris = sum(len(p.vertices) - 2 for p in lo.data.polygons)
    for r, inv in ((1 - 2 * (len(fv) - opt['face']) / tris, False), (TRIS / (tris - 2 * (len(fv) - opt['face'])), True)):
        m = lo.modifiers.new('d', 'DECIMATE'); m.ratio = r; m.use_collapse_triangulate = True; m.vertex_group = 'Face'; m.vertex_group_factor = 1; m.invert_vertex_group = inv
        bpy.ops.object.modifier_apply(modifier='d')
    lo.vertex_groups.clear()
for _ in range(4):
    tris = sum(len(p.vertices) - 2 for p in lo.data.polygons)
    if tris <= TRIS * 1.1: break
    m = lo.modifiers.new('d', 'DECIMATE'); m.ratio = max(TRIS / tris, .002); m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier='d')
print('lo faces', len(lo.data.polygons), round(time.time() - t))
bpy.ops.object.shade_smooth()
lo.data.materials.clear()
while lo.data.uv_layers: lo.data.uv_layers.remove(lo.data.uv_layers[0])
lo.data.uv_layers.new(name='UV')
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.002)
bpy.ops.object.mode_set(mode='OBJECT')
def under():   # triangles that share a spot of the map with one in front of them: smart_project lays an apron and the cloth just behind it
    me = lo.data; uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UV'].data.foreach_get('uv', uv); T = uv.reshape(-1, 3, 2) * RES   # on one island, and each baked its colour over the other's
    C = np.empty(len(me.polygons) * 3, np.float32); me.polygons.foreach_get('center', C); C = C.reshape(-1, 3); N = np.empty(C.size, np.float32); me.polygons.foreach_get('normal', N); N = N.reshape(-1, 3)
    own = np.full((RES, RES), -1); back = set()
    for i, (p, q, r) in enumerate(T):
        l = np.maximum(np.floor(np.minimum(np.minimum(p, q), r)).astype(int), 0); h = np.minimum(np.ceil(np.maximum(np.maximum(p, q), r)).astype(int) + 1, RES)
        X, Y = np.arange(l[0], h[0]) + .5, (np.arange(l[1], h[1]) + .5)[:, None]; e = lambda u, v: (v[0] - u[0]) * (Y - u[1]) - (v[1] - u[1]) * (X - u[0])
        s = 1 if (q[0] - p[0]) * (r[1] - p[1]) > (q[1] - p[1]) * (r[0] - p[0]) else -1; m = (e(p, q) * s > 1e-3) & (e(q, r) * s > 1e-3) & (e(r, p) * s > 1e-3)
        v = own[l[1]:h[1], l[0]:h[0]]
        for o in np.unique(v[m & (v >= 0)]): back.add(int(o) if (C[o] - C[i]) @ N[i] < 0 else i)
        v[m] = i
    return back
for _ in range(3):   # those get islands of their own
    back = under(); print('under another on the map', len(back), round(time.time() - t))
    if len(back) < 20: break
    sel = np.zeros(len(lo.data.polygons), bool); sel[list(back)] = True
    bpy.context.tool_settings.mesh_select_mode = (False, False, True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='DESELECT'); bpy.ops.object.mode_set(mode='OBJECT')
    lo.data.polygons.foreach_set('select', sel); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.smart_project(angle_limit=.6, island_margin=.002)
    bpy.ops.object.mode_set(mode='OBJECT'); uvs = lo.data; uv = np.empty(len(uvs.loops) * 2, np.float32); uvs.uv_layers['UV'].data.foreach_get('uv', uv); uv = uv.reshape(-1, 3, 2); uv[sel] = uv[sel] * .35 + (1.5, 0); uvs.uv_layers['UV'].data.foreach_set('uv', uv.ravel())   # off to the side, small: hardly seen
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=False, margin_method='FRACTION', margin=.002); bpy.ops.object.mode_set(mode='OBJECT')
imgs = {k: bpy.data.images.new(k, RES, RES, float_buffer=False) for k in ('BodyTex', 'BodyRM', 'BodyNrm')}
imgs['BodyRM'].colorspace_settings.name = 'Non-Color'; imgs['BodyNrm'].colorspace_settings.name = 'Non-Color'
mat = bpy.data.materials.new('Body'); mat.use_nodes = True; nt = mat.node_tree; bsdf = nt.nodes['Principled BSDF']
tx = {k: nt.nodes.new('ShaderNodeTexImage') for k in imgs}
for k, n in tx.items(): n.image = imgs[k]
nt.links.new(tx['BodyTex'].outputs['Color'], bsdf.inputs['Base Color'])
sep = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(tx['BodyRM'].outputs['Color'], sep.inputs['Color'])
nt.links.new(sep.outputs['Green'], bsdf.inputs['Roughness']); nt.links.new(sep.outputs['Blue'], bsdf.inputs['Metallic'])
nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tx['BodyNrm'].outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
lo.data.materials.append(mat)
# the hi-poly's own maps, to bake from: its base colour and roughness/metal texture nodes
hm = hi.data.materials[0]; hn = hm.node_tree
hb = next(n for n in hn.nodes if n.type == 'BSDF_PRINCIPLED')
src_col = hb.inputs['Base Color'].links[0].from_socket
rm_vc = None
if 'RM' in hi.data.color_attributes: rm_vc = hn.nodes.new('ShaderNodeVertexColor'); rm_vc.layer_name = 'RM'   # a sculpt with metal on it (clay.py)
rm_node = next((n for n in hn.nodes if n.type == 'TEX_IMAGE' and n.image and '_rm' in n.image.name), None)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 1; sc.cycles.device = 'CPU'
bk = sc.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = H * .004; bk.max_ray_distance = H * .02; bk.margin = 8
hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo
def bake(kind, img, emit=None):
    nt.nodes.active = tx[img]
    if emit is not None:
        for l in list(hb.inputs['Emission Color'].links): hn.links.remove(l)
        hn.links.new(emit, hb.inputs['Emission Color']); hb.inputs['Emission Strength'].default_value = 1.0
    bpy.ops.object.bake(type=kind)
    print('baked', img, round(time.time() - t))
bake('EMIT', 'BodyTex', src_col)
if rm_node: bake('EMIT', 'BodyRM', rm_node.outputs['Color'])
elif rm_vc: bake('EMIT', 'BodyRM', rm_vc.outputs['Color'])
else: imgs['BodyRM'].generated_color = (1, .75, 0, 1)
bake('NORMAL', 'BodyNrm')
bpy.data.objects.remove(hi)
worn = bpy.data.objects.get('Worn')   # a sculpt's loose piece (headphones): its vertex colours onto a small map of its own
if worn:
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = worn; worn.select_set(True)
    worn.data.uv_layers.new(name='UV'); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
    wt = worn.data.materials[0].node_tree; wb = wt.nodes['Principled BSDF']; col = wb.inputs['Base Color'].links[0].from_socket
    imgs['WornTex'] = bpy.data.images.new('WornTex', 512, 512); wi = wt.nodes.new('ShaderNodeTexImage'); wi.image = imgs['WornTex']; wt.nodes.active = wi
    wt.links.new(col, wb.inputs['Emission Color']); wb.inputs['Emission Strength'].default_value = 1.0
    bk.use_selected_to_active = False; bpy.ops.object.bake(type='EMIT')
    wb.inputs['Emission Strength'].default_value = 0.0; wt.links.remove(wb.inputs['Emission Color'].links[0]); wt.links.new(wi.outputs['Color'], wb.inputs['Base Color'])
    worn.data.color_attributes.remove(worn.data.color_attributes['Col'])
for img in imgs.values(): img.file_format = 'PNG'; img.pack()
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
