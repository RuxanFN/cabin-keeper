"""
The upgrades.py models laid out in a scene of their own, and saved as upgrades.blend beside this file.

In an open Blender (or through Blender MCP): exec this file with __file__ set. It works only in its own scene, "CK_Upgrades":
nothing else in the open file is changed, and the .blend it writes holds that scene alone.
Headless: blender.exe -b --factory-startup --python upgrades_scene.py
"""
import bpy, importlib, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path: sys.path.insert(0, HERE)
import upgrades
importlib.reload(upgrades)
NAME = 'CK_Upgrades'
AT = {'Item_bed': 0, 'Item_kettle': 1.6, 'Item_stove': 2.6, 'Decor_clock': 3.8, 'Decor_gramophone': 4.8, 'Item_armchair': 6.0, 'Item_rocker': 7.4, 'Item_rod': 8.6, 'Item_xmastree': 9.8, 'Item_loveseat': 11.6, 'Decor_washstand': 13.2, 'Decor_checkIn': 14.2}

sc = bpy.data.scenes.get(NAME) or bpy.data.scenes.new(NAME)
for o in list(sc.collection.all_objects): bpy.data.objects.remove(o)
for k in (bpy.data.meshes, bpy.data.materials, bpy.data.images):   # our own leftovers from an earlier run
    for d in [d for d in k if d.users == 0 and (d.get('ck') or d.name.startswith('Up'))]: k.remove(d)
had = set(bpy.data.materials)
for name, x in AT.items():
    root = bpy.data.objects.new(name, None); root.empty_display_size = .1; root.location = (x, 0, 0); sc.collection.objects.link(root)
    upgrades.ITEMS[name](root)
for m in set(bpy.data.materials) - had: m['ck'] = True
for o in sc.collection.all_objects:
    if o.type == 'MESH': o.data['ck'] = True
bpy.data.libraries.write(os.path.join(HERE, 'upgrades.blend'), {sc}, fake_user=True, compress=True)
print({r: (sum(1 for c in bpy.data.objects[r].children_recursive if c.type == 'MESH'), sum(len(p.vertices) - 2 for c in bpy.data.objects[r].children_recursive if c.type == 'MESH' for p in c.data.polygons)) for r in AT})
