"""
Pictures of the game's own buildings for the tourist map (godot/tools/bake_tourist_map.py paints with them).

  blender.exe -b --factory-startup --python map_sprites.py -- <godot/assets/models> <out_dir> [key ...]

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

RIM, N = 9.0, 10   # fair_ride.gd: the wheel's cars hang off its rim
WHEEL = [('WheelFrame', (0, 0, 0)), ('Wheel', (0, 11.75, 0))] + [(('CarRed', 'CarTeal', 'CarGold', 'CarTeal')[i % 4], (0, 11.75 + RIM * math.cos(i * math.tau / N), RIM * math.sin(i * math.tau / N))) for i in range(N)]
WANT += [('syrup', 'clay_syrup', '', A), ('mine_tower', 'mine_tower', '', B), ('mine_shop', 'mine_shop', '', A), ('mine_caba', 'mine_caba', '', B), ('mine_cabb', 'mine_cabb', '', A), ('mine_den', 'mine_den', [('NoColDenRock', (0, 0, 0)), ('NoColDenHome', (0, 0, 0))], A),
         ('wheel', 'carnival_rides', WHEEL, 58), ('carousel', 'carnival_rides', [('CarouselBase', (0, 0, 0)), ('Carousel', (0, 0, 0))], A), ('stand', 'carnival_stalls', [('Stand', (0, 0, 0))], A), ('splash', 'carnival_stalls', [('WaterBooth', (0, 0, 0))], B)] + \
        [('balloon_' + n.lower(), 'carnival_balloons', [('Basket', (0, 0, 0)), ('Envelope_' + n, (0, 3.45, 0))], A) for n in ('Sunrise', 'Quilt', 'Stars', 'Pines')]   # a list: these pieces, each at its place (Godot metres)

WANT += [('lodge', 'clay_ski_lodge', [('Lodge', (0, 0, 0))], A), ('skitower', 'clay_ski', [('Tower', (0, 0, 0))], A), ('chair', 'clay_ski', [('ChairRed', (0, 0, 0))], A)]   # the ski hill

WANT += [(k, 'clay_' + k, '', (A, B)[i % 2]) for i, k in enumerate(('clothing', 'cinema', 'pets', 'police', 'fire', 'burger', 'pizza', 'doctor', 'music'))]   # the east side
WANT += [('station', 'clay_station', '', -90), ('farm', 'way_farm', '', A), ('barn', 'way_barn', '', B)] + [(k, 'way_' + k, '', (A, B)[i % 2]) for i, k in enumerate(('gold', 'rose', 'sage', 'slate', 'teal'))] + [(k, 'village_' + k, '', (A, B)[i % 2]) for i, k in enumerate(('bait', 'cotc', 'sauna', 'smoke'))]   # the railway's, and two on the way into town
WANT = [w for w in WANT if w[0] in sys.argv] or WANT   # name some to redo only those
SIZES = {}
for key, src, part, turn in WANT:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=os.path.join(M, src + '.glb'))
    def chain(o):
        while o: yield o.name; o = o.parent
    if isinstance(part, list):
        src_ = {n: sc.objects[n] for n, _ in part}; put = []
        for n, (x, y, z) in part: o = src_[n].copy(); o.parent = None; o.matrix_world = src_[n].matrix_world.copy(); o.location += Vector((x, -z, y)); put.append(o)
        for o in list(sc.objects): bpy.data.objects.remove(o)
        for o in put: sc.collection.objects.link(o)
        bpy.context.view_layer.update(); part = ''
    for o in [o for o in sc.objects if o.type == 'MESH']:
        if 'colonly' in o.name or part and not any(n.startswith(part) for n in chain(o)): bpy.data.objects.remove(o)   # the colliders are not to be seen
    ms = [o for o in sc.objects if o.type == 'MESH']
    for m in bpy.data.materials:
        b = m.node_tree and m.node_tree.nodes.get('Principled BSDF')
        if b: m.diffuse_color = b.inputs['Base Color'].default_value
        if any(w in m.name for w in ('Glass', 'Glow', 'Lit', 'Lamp', 'Flame', 'Room')): m.diffuse_color = (1, .6, .12, 1)
    P = [p for o in ms for p in (o.matrix_world @ v.co for v in o.data.vertices) if p.z > -50]   # the diner hides a few points a kilometre down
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
f = os.path.join(OUT, 'sizes.json'); json.dump((json.load(open(f)) if os.path.exists(f) else {}) | SIZES, open(f, 'w'))
