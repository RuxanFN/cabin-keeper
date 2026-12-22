"""Draws the HUD's weather pictures: assets/px/w_<kind>.png (HudTop.weather_kind), each 19x17 art pixels with the dark
outline of the other icons round it (21x19). Light from the top left, cold blue shadows, one warm accent at most.
Run from godot/: python tools/bake_weather_icons.py [preview.png]   (needs Pillow; the PNGs are committed)"""
import sys
from PIL import Image

W, H = 19, 17
INK = "#2E1E1A"
KEY = {"W": "#FFFFFF", "w": "#E6EFF9", "s": "#BFD0E6", "d": "#8FA5C6", "D": "#6A80A6",      # snow, light to shade
       "i": "#D3ECFA", "j": "#8FC4EA", "k": "#5A93C8", "l": "#38629A",                      # ice
       "y": "#FFF3C4", "Y": "#FFD66E", "o": "#F0A040", "O": "#B8622A",                      # star and lamp light
       "R": "#F29A84", "r": "#DB5547", "q": "#8A2A2C",                                      # red wool
       "g": "#7DB06A", "G": "#4A8050", "h": "#2C5A44", "t": "#8A5A3C", "T": "#5E3A27",      # fir and wood
       "n": "#7C8AAE", "N": "#566389", "m": "#3C4668", "f": "#F2BE88", "x": "#2E1E1A"}      # rock, night cloth, a face
FAIR = ["#8FA5C6", "#BFD0E6", "#E6EFF9", "#FFFFFF"]
STORM = ["#3F4865", "#5B6685", "#7F8BA9", "#AEB9D0"]
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


class Art:
    def __init__(s): s.px = {}
    def put(s, x, y, c):
        if 0 <= x < W and 0 <= y < H: s.px[x, y] = c
    def map(s, x, y, rows):
        for j, row in enumerate(rows):
            for i, k in enumerate(row):
                if k != ".": s.put(x + i, y + j, KEY[k])
        return s
    def cloud(s, lumps, base, ramp):
        """Round lumps (centre x, y, radius; later ones in front) cut flat at `base`, each lit as a ball from the top left."""
        for y in range(base + 1):
            for x in range(W):
                for cx, cy, r in reversed(lumps):
                    dx, dy = (x - cx) / r, (y - cy) / r
                    if dx * dx + dy * dy <= 1.0:
                        lit = -0.45 * dx - 0.9 * dy + (0.0 if y < base else -0.5)
                        s.put(x, y, ramp[0 if lit < -0.35 else 1 if lit < 0.05 else 2 if lit < 0.5 else 3]); break
        return s
    def flake(s, x, y): return s.map(x, y, [".W.", "WiW", ".W."])
    def done(s):
        im = Image.new("RGBA", (W + 2, H + 2))
        for x, y in s.px:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): im.putpixel((x + 1 + dx, y + 1 + dy), rgb(INK))
        for (x, y), c in s.px.items(): im.putpixel((x + 1, y + 1), rgb(c))
        return im


def light(a):   # a small cloud, a few flakes
    a.cloud([(9, 3.6, 3.7), (4.6, 5.8, 2.9), (13.6, 5.6, 3.1), (9.4, 6.6, 2.6)], 8, FAIR)
    a.flake(3, 11).flake(12, 10).flake(8, 14)
def snow(a):   # a full cloud, steady snow
    a.cloud([(7, 3.8, 3.9), (12.6, 4.4, 3.3), (2.9, 6.6, 3.0), (15.6, 6.6, 3.0), (6.4, 7.2, 2.7), (11, 7.4, 2.9)], 9, FAIR)
    a.flake(1, 11).flake(8, 11).flake(15, 11).flake(4, 14).flake(12, 14)
def blizzard(a):   # a storm cloud, snow driven sideways
    a.cloud([(7, 3.6, 3.7), (12.6, 4, 3.2), (2.9, 5.8, 3.0), (15.6, 5.8, 3.0), (6.4, 6.4, 2.7), (11, 6.6, 2.8)], 8, STORM)
    for x in (1, 8, 15): a.map(x - 1, 10, ["..WW", "iWW.", "j..."])
    for x in (4, 11): a.map(x - 1, 13, ["..WW", "iWW.", "j..."])
    a.map(17, 14, ["W"]).map(0, 15, ["W"])
def coldsnap(a):   # one great ice crystal and the glass right down
    a.map(0, 2, [
        ".....W.....",
        "...W.W.W...",
        ".W..WWW..W.",
        "..i..W..i..",
        ".W.i.W.i.W.",
        "WWWWWjWWWWW",
        ".j.i.i.i.j.",
        "..i..i..i..",
        ".j..iii..j.",
        "...j.i.j...",
        ".....j....."])
    a.map(13, 0, ["..WW..", ".WwwD.", ".WwxD.", ".WwwD.", ".WwxD.", ".WwwD.", ".WwxD.", ".WwwD.", ".WwxD.", ".WjkD.", ".WjkD.", "WijkkD", "ijkkkl", "iWkkkl", "ijkkkl", "jkkkll", ".klll."])
def drift(a):   # wind curling over a bank of blown snow
    a.map(0, 0, [
        ".............WWW...",
        "............j...W..",
        "................W..",
        ".jiWWWWWWWWWWWWW...",
        "...................",
        "...................",
        "jiWWWWWWWW.........",
        "..........W........",
        "......j...W........",
        ".......WWW.........",
        "..............WWWw.",
        "............WWWWwww",
        ".........WWWWwwwwss",
        ".....WWWWWwwwwsssss",
        "WWWWWWwwwwwssssssdd",
        "wwwwwwwssssssdddddd",
        "ssssssssddddddddddd"])
def fog(a):   # a low cloud coming apart into bands of mist
    a.cloud([(8, 3.4, 3.5), (13, 4.2, 2.9), (4, 5.4, 2.6), (10.4, 5.8, 2.4)], 7, FAIR)
    a.map(0, 10, [
        "wWWWWWWWWWWws......",
        "...................",
        "...................",
        "....sswwWWWWWWWWWww",
        "...................",
        "...................",
        ".dsswwwwwwwwwss...."])
def late(a):   # someone out on the road with a lantern: bobble hat, scarf, pack on the back
    a.map(1, 0, [
        "......WW.........",
        ".....rRrrq.......",
        "....rRrrrrq......",
        "....WwwwwwsS.....".replace("S", "."),
        "....fxffxff......",
        "....fffffft......",
        "....gGGGGhh......",
        ".tt.nNGhNNNm.....",
        "tttTnNGhNNNNNNm..",
        "ttTTnNNNNNmmmmf..",
        "ttTTnNNNNNNm..T..",
        ".TT.nNNNNNNm.OOO.",
        "....nNNNNNmm.YyY.",
        "....NNNNNNmm.yWy.",
        ".....TT..TT..OOO.",
        "WWWWWTTTWTTTWWWWW",
        "wsssssssssssssssw"])
def solstice(a):   # midwinter: a snowy fir with the star on it
    a.map(2, 0, [
        ".......y.......",
        "......yYo......",
        "....yYYYYoo....",
        "......YYo......",
        ".....Yo.oo.....",
        "......WWg......",
        ".....WWgGG.....",
        "....WgrGGGh....",
        "......gGGh.....",
        "....WWWgGGG....",
        "...WWgGGYGGh...",
        "..WgGrGGGGhhh..",
        "....gGGGGhh....",
        "..WWWWgGGGGGG..",
        ".WWgGYGGGrGGhh.",
        "WgGGGGGGGGGhhhh",
        "......tTT......"])
def clear(a):   # every star out over the peak (no second moon: the night's own hangs in the row above)
    a.map(0, 0, [
        ".............y.....",
        "..W..........y.....",
        ".WiW........yYy....",
        "..W.......yyYWYyy..",
        "............yYy....",
        ".............y.....",
        "......WW.....y.....",
        ".....WWWs..........",
        "....WWWWsd.......W.",
        "....WWWssd.........",
        "...WWWWWssd..WW....",
        "..WWnWWsNsdDWWWs...",
        "..WnnnWNNNNWWWssd..",
        ".nnnnnnNNNmnWsNsdm.",
        ".nnnnnNNNNnnnNNNmm.",
        "nnnnnnNNNNNnnNNNNmm",
        "nnnnnNNNNNmnNNNNmmm"])


ALL = [clear, light, snow, blizzard, coldsnap, drift, fog, late, solstice]

if __name__ == "__main__":
    ims = []
    for f in ALL: a = Art(); f(a); ims.append(a.done())
    if len(sys.argv) > 1:   # a contact sheet on dark wood and on snow instead of the PNGs
        sheet = Image.new("RGB", (5 * 200, 2 * 180 + 190), "#4A3628"); sheet.paste("#C9D6E6", (0, 455, 1000, 550))
        for i, im in enumerate(ims):
            for s, x, y in ((9, i % 5 * 200 + 4, i // 5 * 180 + 4), (4, i * 110 + 6, 370), (4, i * 110 + 6, 465)):
                b = im.resize((im.width * s, im.height * s), 0); sheet.paste(b, (x, y), b)
        sheet.save(sys.argv[1]); sys.exit()
    for f, im in zip(ALL, ims): im.save(f"assets/px/w_{f.__name__}.png")
