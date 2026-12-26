"""python picture.py: writes picture.png, the pixel art in the frame on the splash's wall: Biscuit on her rug, out of the opening
(godot/assets/intro/hearth_4.png), with her kittens drawn in beside her in the same colours. One dot here is one of the art's dots."""
import os
from PIL import Image, ImageEnhance
HERE = os.path.dirname(os.path.abspath(__file__))
PAL = {'o': '2a100a', 'L': 'ffbf6a', 'O': 'ee9540', 'D': 'cf6c2a', 'S': 'a84a1c', 'W': 'fff2e0', 'w': 'e8d4c4', 'P': 'e09090', 'K': '1c0d08', 'H': 'ffffff'}
HEAD = '''
..o..........o..
.oOo........oDo.
.oPOo......oDPo.
.oPPOooooooDPPo.
.oOOLLSOOSODDDo.
oOLLLLSOOSOODDDo
oOLLLLLOOOOODDDo
oOLHKLLOOOODHKDo
oOLKKLLOOOODKKDo
oOLKKLWPPWODKKDo
oOOLWWWWWWWWDDDo
.oOOWWWKKWWWDDo.
..ooOWWWWWWDoo..'''.split()
SIT = HEAD + '''
...oOOWWWWDDo...
..oOOLWWWWODDo..
..oOSOWWWWOSDo..
..oOOOWWWWODDo..
..oOSOOWWODSDoo.
..oOWWOooOWWDoDo
..oWWWWooWWWWoo.
...oooo..oooo...'''.split()
PEEK = HEAD[:12] + '''
.oWWWoWWWWoWWWo.
.owwwoooooowwwo.
..ooo......ooo..'''.split()
def draw(pic, rows, x, y, flip=False):
    for j, r in enumerate(rows):
        assert len(r) == 16, r
        for i, c in enumerate(r[::-1] if flip else r):
            if c != '.': pic.putpixel((x + i, y + j), tuple(bytes.fromhex(PAL[c])))
art = Image.open(HERE + '/../../../godot/assets/intro/hearth_4.png').convert('RGB'); art = art.resize((art.width // 2, art.height // 2), Image.NEAREST)
AT = (152, 102); pic = art.crop((*AT, AT[0] + 96, AT[1] + 64))
pic = ImageEnhance.Brightness(pic).enhance(1.12)
for x in (29, 40): draw(pic, [r.ljust(16, '.') for r in ('oKKo', 'KHKK', 'KKKK', 'oKKo')], x, 22)      # wide awake, for the picture
draw(pic, PEEK, 60, 13)
draw(pic, SIT, 5, 41)
draw(pic, SIT, 72, 41, True)
pic.save(HERE + '/picture.png')
