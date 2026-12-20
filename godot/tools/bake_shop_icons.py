"""Draws the 2.0 shop icons (assets/px/up_<upgrade id>.png, up_crate, up_decorate, coin_small) to match the 16x16 sprites
bake_px.mjs takes from 1.0: light from the top left, and a dark outline put round each shape here.
Run from godot/: python tools/bake_shop_icons.py   (needs Pillow; the PNGs are committed)"""
from PIL import Image, ImageDraw

INK = "#3A241C"
W, WH, WL = "#A06A42", "#CB9560", "#6E4429"          # wood
S, SH, SL = "#8E8A94", "#C9C8D2", "#5A5662"          # iron and stone
R, RH, RL = "#C8423A", "#F08A74", "#8E2A2C"          # red
G, GH, GL = "#4F7F45", "#86B15E", "#335A35"          # green
Y, YH, YL = "#F0B04E", "#FFE39A", "#C27A30"          # gold and flame
C, CH, CL = "#F1E2C6", "#FFFBF2", "#CDB48F"          # cream
B, BH, BL = "#6F9CC6", "#BFE0F4", "#44668F"          # blue
P, PH, PL = "#A97BB5", "#D3AEDC", "#74508A"          # plum
N, NH, NL = "#B8733E", "#E0A063", "#82491F"          # copper and leather

class Pen:
    def __init__(s):
        s.im = Image.new("RGBA", (16, 16)); s.d = ImageDraw.Draw(s.im); s.d.fontmode = "1"
    def r(s, x, y, w, h, c): s.d.rectangle([x, y, x + w - 1, y + h - 1], fill=c); return s
    def e(s, x, y, w, h, c): s.d.ellipse([x, y, x + w - 1, y + h - 1], fill=c); return s
    def p(s, pts, c): s.d.polygon(pts, fill=c); return s
    def l(s, pts, c, w=1): s.d.line(pts, fill=c, width=w); return s
    def dots(s, pts, c):
        for q in pts: s.im.putpixel(q, tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + (255,))
        return s

def insul(p): p.e(1,7,9,7,G).e(6,4,9,10,G).e(3,3,7,8,G).e(4,4,4,3,GH).e(9,6,4,2,GH).dots([(3,9),(8,11),(12,10),(6,8)],GL).dots([(2,9),(10,6)],"#B5D482").r(3,13,10,1,GL)
def windows(p): p.r(2,1,12,13,W).r(2,1,12,1,WH).r(4,3,8,9,B).r(4,3,8,3,BH).r(7,3,2,9,W).r(4,7,8,1,W).dots([(5,5),(10,9),(11,4)],CH).r(1,13,14,2,C)
def hearth(p): p.r(1,2,14,13,"#A35B45").r(1,2,14,2,WH).dots([(2,5),(5,5),(10,5),(13,7),(2,9),(13,11),(2,13)],"#D08A6C").r(4,7,8,8,"#2B1A18").e(5,9,6,6,R).e(6,10,4,5,Y).r(7,12,2,3,YH)
def stove(p): p.r(7,0,3,5,S).r(2,5,12,8,SL).r(2,5,12,1,SH).r(3,6,1,6,S).r(5,7,6,4,"#2B1A18").r(6,8,4,3,Y).r(7,9,2,2,YH).r(3,13,2,2,SL).r(11,13,2,2,SL)
def bigpot(p): p.r(2,5,12,8,S).r(3,13,10,1,SL).r(3,6,2,6,SH).r(1,4,14,2,SH).r(0,7,2,2,SL).r(14,7,2,2,SL).r(4,3,8,1,"#D9824B").dots([(5,1),(6,0),(10,1),(9,2)],CH)
def pot2(p): p.r(2,5,12,7,R).r(3,6,2,4,RH).r(2,11,12,1,RL).e(3,2,10,5,C).r(3,4,10,1,CL).r(7,1,2,1,WL).r(3,12,10,2,SL).r(7,12,2,1,Y)
def spices(p): p.r(1,12,14,2,W).r(1,12,14,1,WH).r(2,5,3,7,R).r(2,5,1,7,RH).r(7,5,3,7,Y).r(7,5,1,7,YH).r(12,5,3,7,G).r(12,5,1,7,GH).r(2,3,3,2,CL).r(7,3,3,2,CL).r(12,3,3,2,CL)
def sugarcookie(p): p.e(1,1,14,14,"#EBC88C").e(2,2,10,9,"#F9E3B4").dots([(5,4),(10,9),(4,9)],R).dots([(8,6),(11,5)],B).dots([(7,11),(6,7)],G).dots([(9,3),(12,8)],P)
def snickerdoodle(p): p.e(1,1,14,14,N).e(2,2,10,9,NH).l([(4,5),(7,8),(6,11)],NL).l([(8,3),(9,6),(12,7)],NL).l([(9,10),(11,11)],NL).dots([(4,3),(10,4),(7,5),(3,8)],YH)
def gingerbread(p): p.e(5,0,6,6,N).r(2,6,12,3,N).r(5,5,6,7,N).r(4,11,3,4,N).r(9,11,3,4,N).dots([(6,2),(9,2),(7,8),(7,10)],CH).r(7,4,2,1,R).r(2,6,1,3,CH).r(13,6,1,3,CH).r(4,14,3,1,CH).r(9,14,3,1,CH)
def kettle2(p): p.l([(4,5),(4,2),(11,2),(11,5)],WL).e(3,4,10,10,N).e(4,5,4,5,NH).r(4,13,8,1,NL).p([(12,8),(15,5),(15,7),(12,11)],N).r(6,3,4,2,NL)
def cot(p): p.r(1,4,2,10,W).r(13,7,2,7,W).r(3,9,10,3,R).r(3,9,10,1,RH).r(3,7,4,2,CH).r(7,8,6,1,C).dots([(8,10),(11,10)],C).r(1,4,2,1,WH).r(3,12,10,1,WL)
def bench(p): p.r(2,3,12,2,W).r(2,3,12,1,WH).r(2,6,12,1,W).r(1,9,14,2,W).r(1,9,14,1,WH).r(2,5,1,4,WL).r(13,5,1,4,WL).r(2,11,2,4,WL).r(12,11,2,4,WL).r(5,7,5,2,R).r(5,7,5,1,RH)
def loft(p): p.r(1,5,14,2,W).r(1,5,14,1,WH).r(2,2,4,3,CH).r(6,3,8,2,B).r(6,3,8,1,BH).r(9,7,1,8,W).r(13,7,1,8,W).r(10,9,3,1,WH).r(10,11,3,1,WH).r(10,13,3,1,WH).r(2,7,1,8,WL)
def potty2(p): p.r(3,3,10,12,B).r(3,3,2,12,BH).r(2,1,12,2,CH).r(6,5,5,9,BL).r(7,6,3,1,CH).dots([(9,10)],Y).r(3,14,10,1,BL)
def nookfire(p): p.p([(4,1),(8,1),(10,6),(2,6)],Y).l([(4,2),(3,5)],YH).r(6,6,1,7,WL).r(4,13,5,1,WL).r(9,10,6,3,R).r(9,10,6,1,RH).r(10,13,1,2,WL).r(14,13,1,2,WL)
def nookquiet(p): p.r(2,1,12,14,WL).r(2,1,12,1,WH).r(3,2,10,5,"#4A2C1D").r(3,9,10,5,"#4A2C1D").r(3,3,2,4,R).r(5,2,2,5,G).r(7,3,1,4,Y).r(9,3,2,4,B).r(11,2,2,5,P).r(3,10,2,4,B).r(5,11,2,3,Y).r(8,10,2,4,R).r(10,9,2,5,G).r(2,7,12,2,W)
def nookview(p): p.r(2,1,12,9,W).r(4,2,8,6,BL).e(8,2,4,4,YH).dots([(5,3),(6,6),(9,7)],CH).r(1,10,14,3,R).r(1,10,14,1,RH).r(2,13,12,2,WL).r(2,1,1,8,WH)
def innsign(p): p.r(1,1,14,2,W).r(1,1,14,1,WH).r(2,3,1,12,WL).r(5,3,1,2,S).r(13,3,1,2,S).r(4,5,11,5,W).r(4,5,11,1,WH).r(6,7,1,2,CH).r(8,7,2,2,CH).r(11,7,2,2,CH).r(8,11,3,4,Y).r(9,12,1,2,YH)
def feeder(p): p.p([(1,6),(8,1),(14,6)],R).l([(3,5),(8,1)],RH).r(4,7,8,4,BH).r(4,9,8,2,Y).r(2,11,12,1,W).r(7,12,2,3,WL).e(10,7,4,4,S).dots([(13,8)],Y).dots([(11,8)],INK)
def telescope(p): p.l([(3,10),(12,4)],YL,4).l([(3,9),(12,3)],Y,2).l([(4,8),(10,4)],YH).r(12,1,2,5,Y).l([(7,9),(4,14)],WL).l([(8,9),(11,14)],WL).r(8,9,1,6,W)
def sauna(p): p.r(2,7,12,8,W).r(2,9,12,1,WL).r(2,12,12,1,WL).r(2,7,12,1,WH).p([(0,7),(8,3),(15,7)],C).r(7,9,3,6,WL).r(3,10,2,2,Y).dots([(11,3),(12,1),(11,0),(13,2)],CH)
def pack(p, c, ch, cl, big):
    if big: p.r(2,1,12,3,R).r(2,1,12,1,RH).r(5,1,1,3,RL).r(10,1,1,3,RL)
    else: p.r(6,1,4,2,cl)
    p.r(3,4,10,11,c).r(3,4,10,1,ch).r(4,5,1,5,ch).r(3,8,10,1,cl).r(5,10,6,4,cl).r(5,10,6,1,ch).r(7,7,2,3,Y).r(2,9,1,5,cl).r(13,9,1,5,cl)
def backpack(p): pack(p, N, NH, NL, False)
def backpack2(p): pack(p, G, GH, GL, True)
def bait(p): p.r(3,6,10,8,S).r(4,7,2,6,SH).r(3,13,10,1,SL).r(6,9,5,3,G).r(3,5,10,1,SH).l([(5,5),(4,2),(6,1),(7,3)],"#D97C7C").l([(10,5),(11,3),(9,2)],"#E89A94")
def sled(p): p.r(2,6,12,2,R).r(2,6,12,1,RH).r(4,8,1,4,W).r(11,8,1,4,W).l([(1,12),(13,12),(15,10)],WH).l([(1,13),(13,13)],WL).l([(2,6),(0,3)],C).r(5,4,6,2,W).r(5,4,6,1,WH)
def candles(p): p.r(2,8,3,6,C).r(2,8,1,6,CH).r(7,5,3,9,C).r(7,5,1,9,CH).r(12,9,3,5,C).r(12,9,1,5,CH).r(3,5,1,2,Y).r(8,2,1,2,Y).r(13,6,1,2,Y).dots([(3,6),(8,3),(13,7)],YH).r(1,14,14,1,WL)
def plants(p): p.r(5,10,6,5,N).r(4,9,8,2,NH).l([(8,9),(8,4)],GL).e(1,3,6,4,G).e(9,2,6,4,G).e(5,0,5,5,G).e(2,3,3,2,GH).e(11,2,3,2,GH).e(6,1,2,2,GH).r(9,12,2,3,NL)
def paintings(p): p.r(1,2,14,12,Y).r(1,2,14,1,YH).r(1,13,14,1,YL).r(3,4,10,8,BH).p([(3,11),(7,5),(10,11)],B).p([(7,11),(11,7),(12,11)],BL).dots([(7,5),(7,6),(6,7),(11,7)],CH).r(3,10,10,2,G).dots([(11,5)],YH)
def garland(p): p.l([(0,3),(4,8),(8,9),(11,8),(15,3)],G,4).dots([(2,4),(5,7),(8,8),(11,7),(13,4)],GH).dots([(1,5),(4,9),(10,10),(14,5)],GL).e(2,6,3,3,R).e(7,9,3,3,R).e(11,6,3,3,R).dots([(2,6),(7,9),(11,6)],RH)
def catbed(p): p.e(0,6,16,9,B).e(2,6,12,6,BL).e(3,6,10,6,"#E58A3C").r(4,4,1,3,"#E58A3C").r(7,4,1,3,"#E58A3C").r(4,6,4,3,"#F5A95C").dots([(5,7),(7,7)],INK).dots([(10,7),(11,8),(9,9)],"#B8601F").r(2,12,11,1,BH)
def crate(p): p.r(1,5,14,10,W).r(1,5,14,1,WH).r(1,8,14,1,WL).r(1,11,14,1,WL).r(2,5,1,10,WH).r(13,5,1,10,WL).e(3,1,4,4,R).e(9,2,4,3,"#E58A3C").r(7,1,2,4,G).dots([(4,2)],RH)
def decorate(p): p.r(2,6,10,9,C).r(2,6,2,9,CH).r(10,6,2,9,CL).r(3,15,8,1,CL).e(1,4,12,4,S).e(2,5,10,2,B).r(3,7,3,5,B).r(3,7,1,5,BH).r(4,12,1,1,B).r(8,7,2,3,B).r(2,14,10,1,CL).l([(9,5),(13,1)],W,2).dots([(13,0),(11,2)],WH).dots([(8,5),(9,5),(8,4)],BH)

ALL = [insul, windows, hearth, stove, bigpot, pot2, spices, sugarcookie, snickerdoodle, gingerbread, kettle2, cot, bench, loft, potty2, nookfire, nookquiet,
       nookview, innsign, feeder, telescope, sauna, backpack, backpack2, bait, sled, candles, plants, paintings, garland, catbed, crate, decorate]

def outline(im):
    big = Image.new("RGBA", (18, 18)); big.paste(im, (1, 1)); out = big.copy(); dark = tuple(int(INK[i:i + 2], 16) for i in (1, 3, 5))
    for y in range(18):
        for x in range(18):
            if big.getpixel((x, y))[3]: continue
            near = [big.getpixel((x + a, y + b)) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= x + a < 18 and 0 <= y + b < 18]
            near = [n for n in near if n[3]]
            if near:   # the shape's own colour, most of the way to ink
                out.putpixel((x, y), tuple(int(dark[i] * .8 + near[0][i] * .2) for i in range(3)) + (255,))
    return out

if __name__ == "__main__":
    for f in ALL:
        p = Pen(); f(p); outline(p.im).save(f"assets/px/up_{f.__name__}.png")
    coin = ["..###..", ".#HHg#.", "#HHggo#", "#Hgggo#", "#ggggo#", ".#goo#.", "..###.."]   # SignBtn's coin
    im = Image.new("RGBA", (7, 7))
    for y, row in enumerate(coin):
        for x, k in enumerate(row):
            if k != ".": im.putpixel((x, y), {"#": (46, 30, 26, 255), "H": (255, 231, 168, 255), "g": (255, 201, 131, 255), "o": (217, 150, 63, 255)}[k])
    im.save("assets/px/coin_small.png")
