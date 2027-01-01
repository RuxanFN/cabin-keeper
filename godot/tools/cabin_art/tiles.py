"""The reward pictures the cabin's own picture shows too small (50 x 34): renders/tile_lantern.png comes from `--ui-shots <dir> rank_tiles`."""
from PIL import Image, ImageDraw, ImageEnhance
import numpy as np
from pathlib import Path
from pixel import S, snap
for rank, name, box in ((1, 'lantern', (420, 20, 1200, 550)),):
    im = Image.open(S + 'renders/tile_%s.png' % name).convert('RGB').crop(box).resize((50, 34), Image.BOX)
    im = ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(1.25)).enhance(1.15)
    Image.fromarray(snap(np.asarray(im, float), None)).save(Path(S).parents[1] / ('assets/ui/rank/tile_%d.png' % rank))

# the porch rocker, drawn by hand from the side: a render of it is brown on brown at this size
im = Image.new('RGB', (50, 34), '#361a1c')
d = ImageDraw.Draw(im)
for y in range(0, 27, 6):   # the log wall, in the dark
    d.line((0, y, 49, y), '#522722')
    d.line((0, y + 5, 49, y + 5), '#1f1118')
d.rectangle((38, 2, 49, 13), '#17423c'); d.rectangle((40, 4, 49, 11), '#f9c873'); d.line((45, 4, 45, 11), '#17423c'); d.line((38, 14, 49, 14), '#e4eefe')   # the lit window
d.rectangle((0, 27, 49, 33), '#7d99de'); d.line((0, 27, 49, 27), '#c2d4f8'); d.ellipse((8, 29, 40, 33), '#5f7cca')
W, H, L = '#d6843f', '#f9c873', '#974b2f'
for dx in (0, 1, 2):   # the back, leaning
    d.line((13 + dx, 3, 18 + dx, 20), (H, W, L)[dx])
d.line((12, 2, 16, 2), H); d.line((12, 3, 16, 3), W)
d.line((17, 13, 32, 13), H); d.line((17, 14, 32, 14), W)   # the arm and its post
d.rectangle((30, 15, 31, 20), W); d.line((31, 15, 31, 20), L)
d.rectangle((18, 18, 33, 20), '#b2332f'); d.line((18, 18, 33, 18), '#e9d2c8'); d.line((18, 21, 34, 21), W); d.line((18, 22, 34, 22), L)   # cushion and seat
for x in (20, 31):
    d.rectangle((x, 23, x + 1, 28), W); d.line((x + 1, 23, x + 1, 28), L)
d.line((21, 25, 31, 25), L)
for x in range(11, 42):   # the rocker under it
    y = 30 - round((x - 26) ** 2 / 75)
    d.point((x, y), H); d.point((x, y + 1), L)
im.save(Path(S).parents[1] / 'assets/ui/rank/tile_2.png')
