# hi-poly Tripo body -> clean low-poly copy (voxel remesh, decimate, smart UVs) with the colour baked across
import bpy, sys, time
a = sys.argv[sys.argv.index('--')+1:]
src, out = a[0], a[1]; TRIS = int(a[2]) if len(a) > 2 else 12000; RES = int(a[3]) if len(a) > 3 else 1024
bpy.ops.wm.open_mainfile(filepath=src)
t = time.time()
hi = bpy.data.objects['Body']; hi.name = 'Hi'
H = hi.dimensions.z
lo = hi.copy(); lo.data = hi.data.copy(); lo.name = 'Body'; bpy.context.collection.objects.link(lo)
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = lo; lo.select_set(True)
base = lo.data.copy()
DIVS = [int(v) for v in a[4].split(',')] if len(a) > 4 else (260, 200, 160, 130, 100, 80)   # force a finer one: a coarse remesh welds thick fur arms to the body
for div in DIVS:   # finest voxels that still give a closed shape: thin double layers punch tunnels through it
    lo.data = base.copy()
    lo.data.remesh_voxel_size = H / div; lo.data.use_remesh_fix_poles = True
    bpy.ops.object.voxel_remesh()
    chi = len(lo.data.vertices) - len(lo.data.edges) + len(lo.data.polygons)
    print('voxel H/%d euler %d' % (div, chi))
    if chi > -20 or div == DIVS[-1]: break
import bmesh   # voxel remesh of Tripo's inner layers leaves thousands of tiny loose shells; keep only real parts
bm = bmesh.new(); bm.from_mesh(lo.data); bm.faces.ensure_lookup_table()
seen = set(); comps = []
for f in bm.faces:
    if f.index in seen: continue
    st = [f]; seen.add(f.index); c = []
    while st:
        g = st.pop(); c.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen: seen.add(h.index); st.append(h)
    comps.append(c)
big = max(len(c) for c in comps)
drop = [f for c in comps if len(c) < .002 * big for f in c]
print('shells', len(comps), 'dropped', len(drop), 'faces')
bmesh.ops.delete(bm, geom=drop, context='FACES'); bm.to_mesh(lo.data); bm.free()
sm = lo.modifiers.new('s', 'SMOOTH'); sm.factor = .6; sm.iterations = 6
bpy.ops.object.modifier_apply(modifier='s')
print('remesh', len(lo.data.polygons), round(time.time() - t))
for _ in range(5):   # one collapse pass can stall well above the target on some meshes; repeat until under it
    tris = sum(len(p.vertices) - 2 for p in lo.data.polygons)
    if tris <= TRIS * 1.1: break
    m = lo.modifiers.new('d', 'DECIMATE'); m.ratio = max(TRIS / tris, .05)
    bpy.ops.object.modifier_apply(modifier='d')
    print('pass', tris, '->', len(lo.data.polygons))
print('lo faces', len(lo.data.polygons), round(time.time() - t))
bpy.ops.object.shade_smooth()
lo.data.materials.clear()
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.22, island_margin=.003)
bpy.ops.object.mode_set(mode='OBJECT')
img = bpy.data.images.new('BodyTex', RES, RES); 
mat = bpy.data.materials.new('Body'); mat.use_nodes = True
nt = mat.node_tree; bsdf = nt.nodes['Principled BSDF']; bsdf.inputs['Roughness'].default_value = .75
tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img; nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
nt.nodes.active = tex
lo.data.materials.append(mat)
for m in hi.data.materials:   # Cycles leaves metal out of the diffuse colour (base x (1 - metallic)): bake it as plain colour
    if m and m.use_nodes:
        for nd in m.node_tree.nodes:
            if nd.type == 'BSDF_PRINCIPLED':
                for l in list(nd.inputs['Metallic'].links): m.node_tree.links.remove(l)
                nd.inputs['Metallic'].default_value = 0.0
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 4; sc.cycles.device = 'CPU'
bk = sc.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = H * .01; bk.max_ray_distance = H * .03; bk.margin = 4
hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo
bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
print('baked', round(time.time() - t))
bpy.data.objects.remove(hi)
img.file_format = 'PNG'; img.pack()
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
