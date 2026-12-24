"""
Pictures of the game's own buildings for the tourist map (godot/tools/bake_tourist_map.py paints with them).

  blender.exe -b --factory-startup --python map_sprites.py -- <godot/assets/models> <out_dir>

Two pictures each, on transparent: <key>_c.png is the plain colour with no light on it, <key>_l.png where the sun falls.
"""
import bpy, json, math, os, sys
from mathutils import Vector
M, OUT = sys.argv[sys.argv.index('--') + 1:][:2]
A, B = -32, 32   # which way it is turned
WANT = [('home', 'clay_cabin', '', A), ('arcade', 'clay_arcade', '', A), ('gas', 'clay_gas', '', A), ('bakery', 'clay_bakery', '', B), ('cafe', 'clay_cafe', '', A), ('grocery', 'clay_grocery', '', B),
        ('diner', 'clay_diner', '', A), ('post', 'clay_post', '', A), ('hardware', 'clay_hardware', '', B), ('records', 'clay_records', '', A), ('townhall', 'clay_townhall', '', A), ('inn', 'clay_inn', '', B),
        ('library', 'clay_library', '', B), ('church', 'clay_church', '', A), ('icecream', 'clay_icecream', '', B), ('mill', 'clay_mill', '', A), ('boathouse', 'clay_boathouse', '', B),
        ('cota', 'village_cota', '', A), ('cotb', 'village_cotb', '', B), ('cotd', 'village_cotd', '', A), ('trawler', 'village_trawler', '', A), ('netloft', 'village_netloft', '', A)] + \
       [('house%02d' % n, 'clay_house%02d' % n, '', (A, B)[i % 2]) for i, n in enumerate((1, 2, 3, 4, 6, 8, 9, 12, 14, 15))] + \
       [('hut', 'roadside', 'Road_passhut', A), ('tower', 'roadside', 'Road_tower', A), ('cocoa', 'roadside', 'Road_cocoa', A), ('bench', 'roadside', 'Road_bench', A), ('sled', 'sledrun', 'Run_sled', A), ('car', 'keeper_car', '', A)]

SIZES = {}
for key, src, part, turn in WANT:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=os.path.join(M, src + '.glb'))
    def chain(o):
        while o: yield o.name; o = o.parent
    for o in [o for o in sc.objects if o.type == 'MESH']:
        if 'colonly' in o.name or part and not any(n.startswith(part) for n in chain(o)): bpy.data.objects.remove(o)   # the colliders are not to be seen
    ms = [o for o in sc.objects if o.type == 'MESH']
    for m in bpy.data.materials:
        b = m.node_tree and m.node_tree.nodes.get('Principled BSDF')
        if b: m.diffuse_color = b.inputs['Base Color'].default_value
        if any(w in m.name for w in ('Glass', 'Glow', 'Lit', 'Lamp', 'Flame', 'Room')): m.diffuse_color = (1, .6, .12, 1)
    P = [o.matrix_world @ Vector(c) for o in ms for c in o.bound_box]
    az, el = math.radians(turn), math.radians(24)
    d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))); q = (-d).to_track_quat('-Z', 'Y')
    r, u = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0)); xs, ys = [p.dot(r) for p in P], [p.dot(u) for p in P]
    cam = bpy.data.objects.new('C', bpy.data.cameras.new('C')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * 1.02; cam.data.clip_end = 2000
    cam.location = r * (max(xs) + min(xs)) / 2 + u * (max(ys) + min(ys)) / 2 + d * 300; cam.rotation_euler = q.to_euler()
    sun = bpy.data.lights.new('S', 'SUN'); sun.energy = 3.4; sun.angle = .01; so = bpy.data.objects.new('S', sun)
    ld = r * (.75 if turn < 0 else -.75) + u * .75 + d * .62; so.rotation_euler = ld.to_track_quat('Z', 'Y').to_euler(); sc.collection.objects.link(so)   # on the front, off the side wall
    rd = sc.render; rd.film_transparent = True; sc.view_settings.view_transform = 'Standard'; rd.resolution_x = rd.resolution_y = 560
    rd.image_settings.file_format = 'PNG'; rd.image_settings.color_mode = 'RGBA'
    rd.filepath = os.path.join(OUT, key + '_c.png')
    if key == 'home':   # its logs mix their colour in the shader, which Workbench does not read: glow in it instead
        rd.engine = 'BLENDER_EEVEE'
        for m in bpy.data.materials:
            t = m.node_tree; b = t and t.nodes.get('Principled BSDF')
            if not b: continue
            e, bc = t.nodes.new('ShaderNodeEmission'), b.inputs['Base Color']; e.inputs[0].default_value = bc.default_value
            if bc.links: t.links.new(bc.links[0].from_socket, e.inputs[0])
            for o in t.nodes:
                if o.type == 'OUTPUT_MATERIAL': t.links.new(e.outputs[0], o.inputs[0])
    else: rd.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'FLAT'; sh.color_type = 'TEXTURE'
    bpy.ops.render.render(write_still=True)
    w = bpy.data.materials.new('White'); w.use_nodes = True; w.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.8, .8, .8, 1); w.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1
    bpy.context.view_layer.material_override = w
    rd.engine = 'BLENDER_EEVEE'; rd.filepath = os.path.join(OUT, key + '_l.png'); bpy.ops.render.render(write_still=True)
    SIZES[key] = 560 / cam.data.ortho_scale   # picture pixels a metre, so the map can draw them all to one scale
    print('SPR', key, flush=True)
json.dump(SIZES, open(os.path.join(OUT, 'sizes.json'), 'w'))
