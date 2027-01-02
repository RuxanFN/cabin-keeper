"""Every pixel picture of a thing you carry (it_*), of a row on the checklist (it_*) and of the shop (up_*), from the game's own clay models, the
way the town food's are made (bake_food_icons.py), so all of them match (Christian, 2027-01-02). What each one is: clay_icons_blender.py.
Run from godot/: python tools/bake_clay_icons.py <blender.exe> [name ...]   (needs Pillow; the PNGs are committed)"""
import glob, os, shutil, subprocess, sys, tempfile
from PIL import Image, ImageEnhance, ImageFilter
import bake_shop_icons
from bake_shop_icons import Pen

UP_SHADE, SHADE = "#C9A97E", "#24150F"   # the shop's shadow falls on paper; the others hang over the scene and on wood
SAME = {"up_axe": "it_axe", "up_rod": "it_rod", "up_crate": "it_crate", "up_decorate": "it_paint", "up_cookies": "it_cookies", "up_pie": "it_pie", "it_plant": "up_plants"} | {"up_" + d: "it_" + d for d in "stew porridge chowder carrotsoup mushsoup onionsoup fishstew".split()}
# the checklist's rows: drawn a second time, smaller, as <name>_s (helper_list.gd)
LIST = ["it_" + n for n in "axe basket blanket book broom carrot chat coin cookies crate cup door dough fish fishstew flame flour house keys kitten lantern map moon oats paint pantry paw pick plant potato rod shovel soup taxi vinyl window wood wrench".split()]

def icon(path, n=26):
    """A render down to the 26x26 the others use (`n` for the checklist's, smaller): lit to the same brightness, its edges drawn sharper first so they live through it, 28 colours."""
    im = Image.open(path).convert("RGBA"); al = im.getchannel("A"); rgb = im.convert("RGB")
    lum = sorted(v for v, a in zip(rgb.convert("L").resize((104, 104)).tobytes(), al.resize((104, 104)).tobytes()) if a > 200); top = lum[int(len(lum) * .97)]
    rgb = ImageEnhance.Brightness(rgb).enhance(min(1.7, 236 / max(top, 1)))
    back = Image.new("RGB", im.size, tuple(int(c) for c in Image.composite(rgb, Image.new("RGB", im.size), al).resize((1, 1), Image.BOX).getpixel((0, 0)))); back.paste(rgb, mask=al)
    sharp = back.filter(ImageFilter.UnsharpMask(radius=11, percent=130, threshold=0)); pre = Image.composite(sharp, Image.new("RGB", im.size), al)
    small, cov = pre.resize((n, n), Image.BOX), al.resize((n, n), Image.BOX); px, cv = small.load(), cov.load()
    for y in range(n):
        for x in range(n): k = max(cv[x, y], 1) / 255; px[x, y] = tuple(min(255, round(c / k)) for c in px[x, y])
    small = ImageEnhance.Color(small).enhance(1.3).quantize(28, Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    p = Pen(); p.im.paste(small, (0, 0), cov.point(lambda v: 255 if v > 105 else 0)); return p.done()


if __name__ == "__main__":
    tmp, only = tempfile.mkdtemp(), sys.argv[2:]
    subprocess.run([sys.argv[1], "-b", "--factory-startup", "--python-exit-code", "1", "--python", "tools/clay_icons_blender.py", "--", tmp, *only], check=True, stdout=subprocess.DEVNULL)
    src = {os.path.basename(f)[:-4]: f for f in glob.glob(tmp + "/*.png")}
    src |= {k: src[v] for k, v in SAME.items() if v in src}
    for n, f in sorted(src.items()):
        bake_shop_icons.SHADE = UP_SHADE if n.startswith("up_") else SHADE
        icon(f).save(f"assets/px/{n}.png")
        if n in LIST:
            im = icon(f, 19).crop((0, 0, 21, 21))   # without its floor line, which would run into the next row
            im.putdata([(0, 0, 0, 0) if q[:3] == (36, 21, 15) else q for q in im.get_flattened_data()]); im.save(f"assets/px/{n}_s.png")
    shutil.rmtree(tmp); print(len(src), "icons")
