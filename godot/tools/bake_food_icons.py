"""Draws the town food's pictures for the menus and the hotbar: assets/px/fd_<id>.png, from the clay models in
assets/models/food.glb and carnival_food.glb. Blender renders each whole thing (with its drink in), then it is shrunk to the 26x26 grid the other
icons use, held to a few colours, and given their dark outline and shadow (bake_item_icons.py's Pen).
Run from godot/ after blender/build_food.py: python tools/bake_food_icons.py <blender.exe> [preview.png]   (needs Pillow)"""
import subprocess, sys, tempfile, os, glob
from PIL import Image, ImageEnhance
sys.path.insert(0, os.path.dirname(__file__))
from bake_item_icons import Pen

RENDER = r'''
import bpy, sys, os
from mathutils import Vector
out = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
for f in ('food', 'carnival_food'): bpy.ops.import_scene.gltf(filepath='assets/models/%s.glb' % f)
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'TEXTURE'
sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = 416; sc.view_settings.view_transform = 'Standard'
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'
obs = {o.name: o for o in sc.objects if o.type == 'MESH'}
for name in [n for n in obs if n.endswith('_0')]:
    show = [obs[n] for n in (name, name[:-2] + '_fill') if n in obs]
    for o in obs.values(): o.hide_render = o not in show
    e = Vector((-.35, -1, .85)).normalized(); q = (-e).to_track_quat('-Z', 'Y'); cam.rotation_euler = q.to_euler()
    pts = [q.inverted() @ (o.matrix_world @ v.co) for o in show for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    cam.data.ortho_scale = max(hi.x - lo.x, hi.y - lo.y) * 1.01
    cam.location = q @ Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, hi.z + 1))
    sc.render.filepath = os.path.join(out, name[:-2] + '.png'); bpy.ops.render.render(write_still=True)
'''

def icon(path):
    im = Image.open(path).convert('RGBA')
    im = im.resize((26, 26), Image.BOX); a = im.getchannel('A').point(lambda v: 255 if v > 110 else 0)
    # BOX mixes the clear edge in as black: take each pixel's colour from the covered part alone
    big = Image.open(path).convert('RGBA'); pre = Image.new('RGB', big.size); pre.paste(big.convert('RGB'), mask=big.getchannel('A'))
    small, cov = pre.resize((26, 26), Image.BOX).load(), big.getchannel('A').resize((26, 26), Image.BOX).load()
    rgb = Image.new('RGB', (26, 26))
    for y in range(26):
        for x in range(26):
            k = max(cov[x, y], 1) / 255; rgb.putpixel((x, y), tuple(min(255, round(c / k)) for c in small[x, y]))
    rgb = ImageEnhance.Contrast(ImageEnhance.Color(ImageEnhance.Brightness(rgb).enhance(1.25)).enhance(1.25)).enhance(1.1)
    rgb = rgb.quantize(12, Image.MEDIANCUT, dither=Image.Dither.NONE).convert('RGB')
    p = Pen(); p.im.paste(rgb, mask=a); return p.done()

def ticket():   # the one thing on a menu with no clay model
    p = Pen(); p.p([(2, 11), (20, 5), (24, 15), (6, 21)], '#F0A040').l([(2, 11), (20, 5)], '#FFD074').l([(6, 21), (24, 15)], '#C8702E').l([(16, 7), (20, 16)], '#C8702E')
    p.l([(7, 12), (13, 10)], '#8A2433').l([(8, 15), (14, 13)], '#8A2433').l([(9, 18), (12, 17)], '#8A2433'); return p.done()

if __name__ == '__main__':
    tmp = tempfile.mkdtemp()
    subprocess.run([sys.argv[1], '-b', '--factory-startup', '--python-exit-code', '1', '--python-expr', RENDER, '--', tmp], check=True, stdout=subprocess.DEVNULL)
    ims = {os.path.basename(f)[:-4]: icon(f) for f in sorted(glob.glob(tmp + '/*.png'))}
    ims['ticket'] = ticket()
    for n, im in ims.items(): im.save(f'assets/px/fd_{n}.png')
    if len(sys.argv) > 2:
        sheet = Image.new('RGB', (8 * 180, -(-len(ims) // 8) * 190), '#F6EBD0')
        for i, im in enumerate(ims.values()): b = im.resize((168, 174), 0); sheet.paste(b, (i % 8 * 180 + 6, i // 8 * 190 + 8), b)
        sheet.save(sys.argv[2])
    print(len(ims), 'food icons')
