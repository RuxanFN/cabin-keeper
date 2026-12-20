# hi-poly Tripo body (stage1) -> low-poly game body with Tripo's colour, roughness/metal and surface detail baked onto it.
# Decimating Tripo's mesh slides its corners across colour borders (red bled onto gold, white onto the hat), so the maps
# are baked fresh from the hi-poly onto the low one's own UVs: colour and roughness/metal as emission (no lighting, metal
# kept as it is), and a tangent normal map that carries the creases, seams and stitching the low mesh can't.
# (Until 2026-12-18 this voxel-remeshed, smoothed six times and baked colour only, at 1024 px: everything melted to clay.)
import bpy, sys, time, json
a = sys.argv[sys.argv.index('--')+1:]
src, out = a[0], a[1]; opt = json.loads(a[2]) if len(a) > 2 else {}
TRIS = opt.get('tris', 60000); RES = opt.get('res', 2048)
bpy.ops.wm.open_mainfile(filepath=src)
t = time.time()
hi = bpy.data.objects['Body']; hi.name = 'Hi'
H = hi.dimensions.z
lo = hi.copy(); lo.data = hi.data.copy(); lo.name = 'Body'; bpy.context.collection.objects.link(lo)
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = lo; lo.select_set(True)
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
else: imgs['BodyRM'].generated_color = (1, .75, 0, 1)
bake('NORMAL', 'BodyNrm')
bpy.data.objects.remove(hi)
for img in imgs.values(): img.file_format = 'PNG'; img.pack()
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
