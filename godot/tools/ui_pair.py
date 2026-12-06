"""Side-by-side UI pairs, 1.0 (ref/) on the left and 2.0 (new/) on the right.
Usage: python tools/ui_pair.py <ui dir> <name> [x,y,w,h [zoom]]   -> <ui dir>/<name>.png (a crop is side by side, scaled by zoom)
       python tools/ui_pair.py <ui dir> --all                       -> every name present in both folders"""
import sys, os
from PIL import Image
d = sys.argv[1]
def pair(name, crop=None, zoom=1, out=None):
    a = Image.open(f"{d}/ref/{name}.png").convert("RGB"); b = Image.open(f"{d}/new/{name}.png").convert("RGB")
    if crop:
        x, y, w, h = crop
        a, b = a.crop((x, y, x + w, y + h)), b.crop((x, y, x + w, y + h))
        a, b = a.resize((w * zoom, h * zoom), Image.NEAREST), b.resize((w * zoom, h * zoom), Image.NEAREST)
        im = Image.new("RGB", (a.width * 2 + 6, a.height), (255, 0, 255)); im.paste(a, (0, 0)); im.paste(b, (a.width + 6, 0))
    else:
        im = Image.new("RGB", (a.width * 2 + 6, a.height), (255, 0, 255)); im.paste(a, (0, 0)); im.paste(b, (a.width + 6, 0))
    out = out or f"{d}/{name}.png"; im.save(out); print("pair", out)
if sys.argv[2] == "--all":
    os.makedirs(f"{d}/pairs", exist_ok=True)
    for f in sorted(os.listdir(f"{d}/ref")):
        n = f[:-4]
        if os.path.exists(f"{d}/new/{n}.png"): pair(n, out=f"{d}/pairs/{n}.png")
else:
    crop = tuple(int(v) for v in sys.argv[3].split(",")) if len(sys.argv) > 3 else None
    pair(sys.argv[2], crop, int(sys.argv[4]) if len(sys.argv) > 4 else 2, f"{os.environ.get('TEMP','.')}/crop_{sys.argv[2]}_{sys.argv[3].split(',')[0]}_{sys.argv[3].split(',')[1]}.png" if crop else None)
