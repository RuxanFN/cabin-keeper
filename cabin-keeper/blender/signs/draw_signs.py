"""
Draws every shop sign: the picture (<key>.png, 2048 px wide, a little grain and worn edges, its colours bled past the edge) and its outline
(outlines.json) for clay_signs.py. Then build that shop's script again. Needs Chrome (Google's open fonts), Pillow, scipy.
    python signs/draw_signs.py [key ...]
"""
import math, random, subprocess, os, sys, html, json, tempfile
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from concurrent.futures import ThreadPoolExecutor
HERE=os.path.dirname(os.path.abspath(__file__)); S=tempfile.mkdtemp(); os.makedirs(S+'/art'); CR="#F6EBD2"
def T(x,y,t,f,s,q,w=None,sh=None,ol=None,ls=0,wt=400,a='middle',ex=''):
    b=f'font-family="\'{f}\'" font-weight="{wt}" font-size="{s}" text-anchor="{a}" letter-spacing="{ls}" {ex}'+(f' data-w="{w}"' if w else '')
    t=html.escape(t); o=''
    if ol: o+=f'<text x="{x}" y="{y}" {b} fill="{ol[1]}" stroke="{ol[1]}" stroke-width="{ol[0]}" stroke-linejoin="round">{t}</text>'
    if sh:
        n,c=sh
        for i in range(n,0,-2): o+=f'<text x="{x+i}" y="{y+i}" {b} fill="{c}">{t}</text>'
    return o+f'<text x="{x}" y="{y}" {b} fill="{q}">{t}</text>'
def P(d,f='none',st=None,w=0,ex=''): return f'<path d="{d}" fill="{f}"'+(f' stroke="{st}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"' if st else '')+f' {ex}/>'
def C(x,y,r,f,st=None,w=0): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}"'+(f' stroke="{st}" stroke-width="{w}"' if st else '')+'/>'
def E(x,y,a,b,f,r=0,ex=''): return f'<ellipse cx="{x}" cy="{y}" rx="{a}" ry="{b}" fill="{f}" transform="rotate({r} {x} {y})" {ex}/>'
def R(x,y,w,h,f,r=0,st=None,sw=0): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}"'+(f' stroke="{st}" stroke-width="{sw}"' if st else '')+'/>'
def G(t,s): return f'<g transform="{t}">{s}</g>'
def poly(p): return 'M'+'L'.join(f'{x:.1f},{y:.1f}' for x,y in p)+'Z'
_h=[(0,-100),(16,-66),(40,-78),(33,-34),(58,-58),(66,-44),(94,-50),(84,-22),(98,-12),(56,16),(62,34),(10,28)]
LEAF=poly(_h+[(-x,y) for x,y in reversed(_h[1:])])
def leaf(x,y,s,f,v,r=0): return G(f'translate({x} {y}) rotate({r}) scale({s})',P('M0,10 Q4,50 -6,76','none',f,9)+P(LEAF,f,f,5)+''.join(P(d,'none',v,3.5) for d in('M0,28 L0,-72','M0,18 L62,-36','M0,18 L-62,-36','M0,26 L56,14','M0,26 L-56,14')))
def wheat(x,y,s,q,d,m=1):
    o=P('M0,150 Q-14,20 0,-110','none',d,7)
    for i in range(6):
        for g in(-1,1): o+=E(g*17-5,70-i*32,10,24,q,g*32)
    return G(f'translate({x} {y}) scale({s*m} {s}) rotate(14)',o+E(0,-122,10,25,q))
D={}
# 1 bakery
n=12; w=1420/n; o='M40,140 Q40,100 80,100 L470,100 Q750,-30 1030,100 L1420,100 Q1460,100 1460,140 L1460,430'+''.join(f' A{w/2:.1f},{w/2:.1f} 0 0 1 {1460-w*(i+1):.1f},430' for i in range(n))+'Z'
D['bakery']=(1500,520,P(o,'#A93F5E')+P('M70,170 Q70,130 110,130 L480,130 Q750,5 1020,130 L1390,130 Q1430,130 1430,170 L1430,412 L70,412 Z','none','#F3D9B0',7)
 +wheat(190,265,.88,'#F0BE5C','#C98A34')+wheat(1310,265,.88,'#F0BE5C','#C98A34',-1)+T(750,318,'Bakery','Oleo Script Swash Caps',262,CR,860,(12,'#6E2039'),wt=700))
# 2 cafe
b='M30,170 L90,170 Q90,130 130,130 L1770,130 Q1810,130 1810,170 L1870,170 L1870,400 L1810,400 Q1810,440 1770,440 L130,440 Q90,440 90,400 L30,400Z'
st=''.join(P(f'M{x},{158} q-26,-26 0,-50 t0,-50','none','#C9B48C',12) for x in(900,950,1000))
D['cafe']=(1900,560,P(b,'#22384F')+P('M54,194 L114,194 Q114,154 154,154 L1746,154 Q1786,154 1786,194 L1846,194 L1846,376 L1786,376 Q1786,416 1746,416 L154,416 Q114,416 114,376 L54,376Z','none','#D9A84E',7)+C(950,280,262,'#D9A84E')+C(950,280,250,'#22384F')+C(950,280,232,CR)+st
 +E(950,430,150,24,'#8B4A2E')+E(950,423,150,22,'#C96F45')+P('M1040,235 q92,-14 84,54 q-10,66 -110,66','none','#B4552F',24)+P('M820,190 L1080,190 Q1076,420 990,424 L910,424 Q824,420 820,190Z','#C9643A')+P('M842,215 Q850,390 912,408','none','#E39A6C',14)+E(950,190,130,24,'#E39A6C')+E(950,193,112,17,'#4B2718')
 +T(405,340,'Coffee','Abril Fatface',190,CR,520,(8,'#0F1D2C'))+T(1495,340,'House','Abril Fatface',190,CR,520,(8,'#0F1D2C')))
# 3 diner
p='M250,230 L1330,190 Q1400,188 1390,250 L1330,590 Q1320,640 1260,642 L170,660 Q100,660 112,600 L170,300 Q182,232 250,230Z'
arrow='M330,120 L1370,82 Q1560,76 1560,250 L1560,470'
D['diner']=(1760,760,G('translate(1760 0) scale(-1 1)',P(arrow,'none','#8E2219',104)+P(arrow,'none','#E9B23E',84)+P('M1430,460 L1690,460 L1560,650Z','#E9B23E','#8E2219',14)+''.join(C(x,y,13,'#FFF3CF') for x,y in[(400+i*88,118-i*3.25) for i in range(11)]+[(1475,110),(1540,170),(1560,250),(1560,335),(1560,420),(1560,505),(1560,580)])
 +P(p,'#1E6F78')+P(p,'none','#F6EBD2',9,'transform="translate(37 21) scale(.951)"'))+leaf(1405,335,.9,'#D8432F','#8E2219',10)
 +T(870,500,'Diner','Yesteryear',345,CR,800,(16,'#0C3A41'))+T(1010,605,'HOT COFFEE AND PIE','Josefin Sans',56,'#F2C355',760,ls=7,wt=700))
# 4 burger
ant='M720,340 C610,350 520,322 430,300 C280,276 130,214 52,96 Q46,78 64,84 L132,124 L140,56 Q146,42 156,54 L206,108 L228,34 Q236,22 244,36 L286,98 L318,26 Q328,14 334,30 L364,102 L408,42 Q420,32 422,48 L436,128 L484,92 Q496,86 496,100 L500,176 C520,222 556,240 600,244 L622,172 Q632,158 638,174 L664,250 L760,300Z'
let='M150,560 '+''.join(f'q{37.5},{60 if i%2==0 else -20} 75,0 ' for i in range(20))+'L1650,500 L150,500Z'
rnd=random.Random(3); ses=''.join(E(x,y,17,10,'#FBE8BE',rnd.randint(-50,50)) for x,y in[(480,400),(600,330),(700,400),(820,300),(900,380),(1010,310),(1110,395),(1220,335),(1330,410),(720,268),(1090,262)])
D['burger']=(1800,980,P(ant,'#EBD6A6','#8A6536',10)+G('translate(1800 0) scale(-1 1)',P(ant,'#EBD6A6','#8A6536',10))
 +P('M210,520 C210,130 1590,130 1590,520Z','#D98B3C')+P('M300,440 C350,320 480,265 640,245','none','#F0B566',24)+ses+R(170,770,1460,140,'#D98B3C',68)+R(230,860,1340,50,'#B96F2B',24)
 +R(140,560,1520,230,'#4A2616',70)+P(let,'#7FA83F')+P('M170,500 L1630,500 L1630,545 L170,545Z','#F2B93B')+P('M420,540 L640,540 L530,600Z M1180,540 L1400,540 L1290,600Z','#F2B93B')
 +T(900,752,'Burger Moose','Chango',170,'#FFD75E',1300,(8,'#1F0E07')))
# 5 pizza
D['pizza']=(1500,900,P('M750,40 L1290,640 L210,640Z','#8E241C','#8E241C',24)+P('M750,50 L1270,640 L230,640Z','#F0B93F')+''.join(C(x,y,r,'#B8342A')+C(x-r*.25,y-r*.25,r*.62,'#CE4A38') for x,y,r in[(600,430,54),(850,370,50),(960,530,58),(700,560,56),(430,575,46),(1130,590,36)])
 +''.join(P(f'M{x},{y} q30,-34 62,-8 q-24,38 -62,8Z','#4F8A3C') for x,y in[(740,455),(520,520),(840,575),(960,400)])
 +P('M750,50 L926,250 Q930,300 900,296 Q872,290 868,250 Q858,226 838,246 L832,330 Q820,360 798,336 L790,262 Q766,236 744,268 L738,300 Q716,330 698,296 L692,258 Q668,232 650,262 Q640,318 604,300 Q576,284 576,248Z','#FDF6E6')
 +P('M80,740 Q60,610 190,618 Q750,560 1310,618 Q1440,610 1420,740 Q1430,860 1300,850 Q750,810 200,850 Q70,860 80,740Z','#C67A35')+P('M130,700 Q140,650 210,652 Q750,596 1290,652','none','#E5A55B',18)
 +T(750,778,'Summit Pies','Ranchers',182,CR,1120,(9,'#6A2B12'),ls=6))
# 6 ice cream
mel='M330,150 L1800,150 Q1860,150 1860,210 L1860,235 Q1856,300 1812,300 Q1764,300 1764,250 Q1730,212 1700,250 L1700,380 Q1696,420 1664,420 Q1630,420 1630,370 L1630,262 Q1590,220 1550,262 Q1540,292 1500,280 Q1440,230 1340,236 Q1230,240 1150,232 Q1080,226 1040,262 Q1020,290 985,280 Q960,240 900,234 L330,240Z'
def scoop(x,y,r,q,h): return C(x,y,r,q)+''.join(C(x-r+r*.4*i,y+r*.66,r*.27,q) for i in range(6))+P(f'M{x-r*.6},{y-r*.2} Q{x-r*.5},{y-r*.65} {x-r*.05},{y-r*.72}','none',h,r*.13)
D['icecream']=(1900,840,R(240,150,1620,470,'#C22F45',60)+R(262,172,1576,426,'#FFF6E4',44)+P(mel,'#F3A0B4','#F3A0B4',0)+P('M470,186 L1740,186','none','#FBC9D4',14)
 +P('M120,430 L460,430 L290,820Z','#D9964A','#9C5F26',12)+''.join(P(d,'none','#9C5F26',8) for d in('M190,440 L345,690','M280,440 L385,600','M370,440 L420,520','M390,440 L235,690','M300,440 L195,600','M210,440 L160,520'))
 +scoop(290,370,150,'#8CCDB4','#C3E9DA')+scoop(290,190,132,'#FBE7C4','#FFFFFF')+C(290,52,40,'#C22F45')+P('M292,20 Q300,-4 330,6','none','#5B7A35',9)
 +T(1130,488,'The Scoop','Pacifico',196,'#C22F45',1000,(8,'#F3C6C0')))
# 7 grocery
g='M40,240 L380,240 Q900,-130 1420,240 L1760,240 L1760,590 L40,590Z'
app=P('M0,-60 C-50,-110 -140,-70 -128,20 C-118,110 -50,140 0,112 C50,140 118,110 128,20 C140,-70 50,-110 0,-60Z','#C73A2C')+P('M-92,-10 Q-88,-52 -50,-58','none','#F08A6C',16)+P('M0,-60 Q0,-110 24,-128','none','#5A3A1E',13)+P('M10,-88 Q60,-150 112,-112 Q66,-66 10,-88Z','#8FBF4D')
pear=P('M0,-120 C-46,-120 -50,-60 -66,-20 C-110,30 -96,122 0,122 C96,122 110,30 66,-20 C50,-60 46,-120 0,-120Z','#E3BC3C')+P('M-54,30 Q-60,70 -30,92','none','#F7DE86',15)+P('M0,-118 Q0,-150 20,-164','none','#5A3A1E',13)+P('M8,-134 Q56,-176 98,-144 Q56,-104 8,-134Z','#8FBF4D')
D['grocery']=(1800,630,P(g,'#1D4B34')+P('M66,266 L390,266 Q900,-96 1410,266 L1734,266 L1734,564 L66,564Z','none','#E8B84E',8)+G('translate(215 420) scale(.88)',app)+G('translate(1585 425) scale(.88)',pear)
 +T(900,258,"Pruitt's",'Playball',172,'#F2C75C',560,(7,'#0C2A1C'))+T(900,508,'GROCERY','Alfa Slab One',225,CR,1080,(12,'#0C2A1C'),ls=8))
# 8 hardware
te=''.join(f'L{1940-i*56},{430+i*2+34:.0f} L{1940-(i+1)*56},{430+(i+1)*2:.0f} ' for i in range(27))
han='M440,60 C330,20 180,40 110,120 C40,200 40,330 90,430 C130,520 260,560 350,540 L380,500 L470,520 L500,60Z'
D['hardware']=(2000,600,P(f'M400,70 L1900,190 Q1950,200 1945,240 L1940,430 {te} L400,482Z','#6E7B82')+P('M400,78 L1896,198 Q1938,206 1934,242 L1930,420 L400,466Z','#C6CED0')+P('M400,84 L1890,204','none','#EEF2F0',9)
 +P(han,'#7A4420')+P('M432,82 C330,50 200,66 134,138 C74,210 72,320 114,418 C146,496 262,532 336,516 L366,476 L456,492 L476,84Z','#A8622E')+P('M190,190 C240,130 330,130 360,170 C390,220 340,250 344,310 C346,370 320,430 260,424 C190,410 150,270 190,190Z','#1B2B3E')+P('M120,250 Q126,170 200,116','none','#CE8A4E',15)+''.join(C(x,y,21,'#E3BC5A')+P(f'M{x-13},{y+5} L{x+13},{y-5}','none','#8A6424',6) for x,y in[(432,170),(440,290),(432,410)])
 +T(1205,398,'Hardware','Holtwood One SC',215,'#1F3A57',1330))
# 9 clothing
def zig(x0,y0,x1,y1,s):
    p=[];nx=round((x1-x0)/s);ny=round((y1-y0)/s)
    for i in range(nx): p+=[(x0+i*s,y0),(x0+i*s+s/2,y0-s*.45)]
    for i in range(ny): p+=[(x1,y0+i*s),(x1+s*.45,y0+i*s+s/2)]
    for i in range(nx): p+=[(x1-i*s,y1),(x1-i*s-s/2,y1+s*.45)]
    for i in range(ny): p+=[(x0,y1-i*s),(x0-s*.45,y1-i*s-s/2)]
    return poly(p)
pl='<defs><pattern id="pl" width="88" height="88" patternUnits="userSpaceOnUse" x="40" y="40"><rect width="88" height="88" fill="#B5342B"/><rect width="44" height="88" fill="#1C1614" opacity=".55"/><rect width="88" height="44" fill="#1C1614" opacity=".55"/></pattern></defs>'
fir=lambda x,y,s:G(f'translate({x} {y}) scale({s})',R(-9,60,18,40,'#8A5A34')+''.join(P(f'M0,{-100+i*42} L{38+i*14},{-10+i*42} L{-38-i*14},{-10+i*42}Z','#E9DDBF') for i in range(3)))
D['clothing']=(1840,600,pl+P(zig(40,40,1800,560,40),'url(#pl)')+R(128,128,1584,344,'#1F4A38',26)+R(148,148,1544,304,'none',16,'#E8C46A',5).replace('/>',' stroke-dasharray="26 15" stroke-linecap="round"/>')
 +fir(250,300,1.05)+fir(1590,300,1.05)+T(920,330,'Flannel & Fur','Berkshire Swash',205,CR,1130,(8,'#0D271C'))+T(920,418,'WARM CLOTHES','Josefin Sans',62,'#E8C46A',700,ls=16,wt=700))
# 10 records
D['records']=(1700,860,C(850,440,410,'#15131A')+''.join(C(850,440,r,'none','#3A3542',4) for r in range(190,400,26))+P('M850,440 L560,168 A398,398 0 0 1 700,72Z','#FFFFFF" opacity=".13')+P('M850,440 L1140,168 A398,398 0 0 0 1050,95Z','#FFFFFF" opacity=".09')+C(850,440,160,'#E8842F')+C(850,440,140,'#F4B14A')+C(850,372,20,'#15131A')
 +P('M110,500 L1590,460 Q1640,460 1640,510 L1620,760 Q1616,800 1570,802 L120,820 Q70,820 66,776 L60,550 Q60,502 110,500Z','#1F7F7C')+P('M126,528 L1576,490 Q1610,490 1610,520 L1592,744 Q1590,772 1560,774 L134,792 Q98,792 96,764 L90,566 Q90,530 126,528Z','none','#F4B14A',8)
 +G('rotate(-1.2 850 650)',T(850,722,'Records','Shrikhand',255,CR,1240,(14,'#0D4442'))))
# 11 music
strs='';ty=[(1640,60),(1790,48),(1940,40),(1640,600),(1790,612),(1940,620)]
for i,(px,py) in enumerate([(1640,165),(1790,150),(1940,140),(1640,495),(1790,510),(1940,520)]):
    y=[255,285,315,405,375,345][i]; yy=[215,268,318,452,398,346][i]
    strs+=P(f'M50,{yy} L1500,{yy} L{px},{py}','none','#FBE9B4',6)
pegs=''.join(P(f'M{x},{140 if y<300 else 520} L{x},{y}','none','#8C8F93',26)+E(x,y+(24 if y<300 else -24),46,34,'#F6EBD2') for x,y in ty)
D['music']=(2100,660,pegs+P('M40,170 L1500,170 Q1540,110 1600,104 L2010,84 Q2060,84 2040,140 Q1990,330 2040,520 Q2060,576 2010,576 L1600,556 Q1540,550 1500,490 L40,490Z','#5A2342')+P('M58,188 L1512,188 Q1552,128 1604,122 L2002,103 Q2030,104 2020,142 Q1972,330 2020,518 Q2030,556 2002,557 L1604,538 Q1552,532 1512,472 L58,472Z','#E3A32F')
 +strs+R(1488,186,22,288,CR)+''.join(C(x,y,19,'#D8DADB','#5E6468',6) for x,y in[(1640,165),(1790,150),(1940,140),(1640,495),(1790,510),(1940,520)])
 +T(775,395,'Loose Strings','Spicy Rice',235,'#4A1836',1340,ol=(34,'#E3A32F')))
# 12 pets
bone=C(190,190,150,'#')+C(190,450,150,'#')+C(2010,190,150,'#')+C(2010,450,150,'#')+R(190,120,1820,400,'#')
paw=lambda x,y,s,q:G(f'translate({x} {y}) scale({s})',P('M0,-6 C36,-6 66,34 60,62 C54,90 24,78 0,78 C-24,78 -54,90 -60,62 C-66,34 -36,-6 0,-6Z',q)+E(-62,-14,20,28,q,-24)+E(-24,-52,21,31,q,-8)+E(24,-52,21,31,q,8)+E(62,-14,20,28,q,24))
pine=lambda x,y,s:G(f'translate({x} {y}) scale({s})',R(-12,96,24,46,'#7A4A28')+''.join(P(f'M0,{-140+i*62} L{58+i*20},{-10+i*52} L{-58-i*20},{-10+i*52}Z','#2C6A45','#2C6A45',8) for i in range(3)))
D['pets']=(2200,640,bone.replace('"#"','"#B83A2C"')+C(190,190,130,CR)+C(190,450,130,CR)+C(2010,190,130,CR)+C(2010,450,130,CR)+R(190,140,1820,360,CR)
 +pine(225,322,1.15)+paw(1975,310,1.25,'#D9772E')+T(1100,262,'Tall Pines','Baloo 2',135,'#2C6A45',900,wt=800)+T(1090,442,'Pet Super Center','Baloo 2',205,'#B83A2C',1400,(6,'#EBC9A0'),wt=800))
# 13 arcade
u=20
def px(rows,x,y,m,s=u): return ''.join(f'<rect x="{x+i*s}" y="{y+j*s}" width="{s+.6}" height="{s+.6}" fill="{m[c]}"/>' for j,r in enumerate(rows) for i,c in enumerate(r) if c in m)
def step(i,q): return ''.join(R(x+i,y+i,1600-2*(x+i),H-2*i,q) for x,y,H in[(0,240,400),(40,200,480),(80,160,560),(300,100,680),(420,60,760)])
tree=["....g....","...ggg...","...glg...","..ggggg..","...ggg...","..gglgg..",".ggggggg.","..ggggg..",".gglgggg.","ggggggggg","....t....","....t...."]
joy=["....rrr....","...rrwrr...","...rrrrr...","...rrrrr...","....rrr....",".....s.....",".....s.....","..bbbsbbb..",".bybbbbbpb.",".bbbbbbbbb."]
D['arcade']=(1600,840,step(0,'#C93C9B')+step(20,'#171A3A')+px(joy,690,96,dict(r='#E8404A',w='#FFD0CC',s='#B9C0D8',b='#4A5BD0',y='#FFD54A',p='#5FE0D0'))
 +px(tree,95,330,dict(g='#2FA86A',l='#8BE6A0',t='#9A6238'))+px(tree,1325,330,dict(g='#2FA86A',l='#8BE6A0',t='#9A6238'))+T(803,540,'ARCADE','Press Start 2P',170,'#FFD54A',950,(16,'#B0482A'))+T(803,662,'PIXEL PINES','Press Start 2P',84,'#5FE0D0',920))
# 14 cinema
D['cinema']=(700,1960,P('M270,20 L430,20 L430,90 L520,90 L520,170 L610,170 L610,1700 Q610,1760 650,1800 L650,1930 L50,1930 L50,1800 Q90,1760 90,1700 L90,170 L180,170 L180,90 L270,90Z','#D9573C')+P('M294,44 L406,44 L406,114 L496,114 L496,194 L586,194 L586,1716 Q586,1770 626,1812 L626,1906 L74,1906 L74,1812 Q114,1770 114,1716 L114,194 L204,194 L204,114 L294,114Z','#143F50')
 +''.join(R(x,y,w,1790-y,q,w/2) for x,y,w,q in[(180,226,52,'#2C7C93'),(242,146,46,'#4FA5B8'),(298,76,104,'#2C7C93'),(412,146,46,'#4FA5B8'),(468,226,52,'#2C7C93'),(318,100,20,'#8FD3DB'),(364,120,14,'#8FD3DB'),(204,250,10,'#8FD3DB'),(490,260,10,'#8FD3DB')])
 +''.join(C(x,y,r,q) for x,y,r,q in[(140,1840,66,'#BFE6E8'),(560,1840,66,'#BFE6E8'),(240,1820,76,'#DDF3F1'),(460,1820,76,'#DDF3F1'),(350,1800,92,'#F6FBF6')])+R(74,1850,552,56,'#F6FBF6')
 +''.join(C(x,y,11,'#FFE3A0') for x in(140,560) for y in range(230,1720,76))+''.join(T(350,470+i*300,c,'Limelight',330,CR,None,(14,'#0B2530')) for i,c in enumerate('FALLS')))
# 15 gas
pump=R(-62,-20,124,190,'#B4281F',14)+R(-42,2,84,62,CR,8)+P('M0,52 L24,18','none','#22303C',7)+R(-76,160,152,26,'#22303C',6)+C(0,-66,48,CR,'#22303C',9)+P('M0,-94 C16,-68 24,-60 24,-48 A24,24 0 0 1 -24,-48 C-24,-60 -16,-68 0,-94Z','#B4281F')+P('M62,40 q50,0 44,60 t30,30','none','#22303C',11)
D['gas']=(1300,1040,C(650,510,500,'#22303C')+C(650,510,480,CR)+C(650,510,446,'none','#B4281F',26)+G('translate(640 250) scale(.93)',pump)+P('M30,440 L1270,440 L1210,565 L1270,690 L30,690 L90,565Z','#22303C')+P('M62,460 L1238,460 L1186,565 L1238,670 L62,670 L114,565Z','#B4281F')
 +T(650,632,'HOLLIS','Bevan',205,CR,960,(10,'#5E0F0B'),ls=10)+T(650,800,'Oil and Gas','Playball',140,'#22303C',620)+T(650,882,'OPEN ALL WINTER','Josefin Sans',44,'#B4281F',400,ls=3,wt=700))
# 16 syrup
rn=random.Random(5); top=[(60+i*89,70+rn.uniform(-20,22)) for i in range(21)]; bot=[(1840-i*89,590+rn.uniform(-20,22)) for i in range(21)]
def smooth(p):
    n=len(p); d=f'M{(p[-1][0]+p[0][0])/2:.0f},{(p[-1][1]+p[0][1])/2:.0f}'
    for i in range(n): a,b=p[i],p[(i+1)%n]; d+=f' Q{a[0]:.0f},{a[1]:.0f} {(a[0]+b[0])/2:.0f},{(a[1]+b[1])/2:.0f}'
    return d+'Z'
slab=top+[(1868,200),(1848,330),(1872,470)]+bot+[(34,480),(54,330),(30,190)]
inn=[(950+(x-950)*.965,330+(y-330)*.86) for x,y in slab]
bark=''.join(P(f'M{x},{y} l{rn.randint(18,60)},{rn.randint(-3,3)}','none','#3A332E',rn.choice([5,8,11])) for x,y in[(rn.randint(90,1760),rn.choice([rn.randint(74,92),rn.randint(568,588)])) for _ in range(44)])
gr=''.join(P(f'M110,{y} C500,{y+rn.randint(-34,34)} 900,{y+rn.randint(-34,34)} 1790,{y+rn.randint(-16,16)}','none','#B97F42',rn.choice([3,4,6]),'opacity=".45"') for y in range(140,540,30))
D['syrup']=(1900,680,P(smooth(slab),'#EFE8DA')+bark+P(smooth(inn),'#D9A45F','#8A5A2E',7)+gr+leaf(310,285,1.55,'#C24A22','#F0B25A',-8)+P('M296,430 C312,462 326,476 326,494 A30,30 0 0 1 266,494 C266,476 280,462 296,430Z','#B4600F')+P('M282,490 q2,14 12,17','none','#F6C66A',7)
 +T(1150,325,'Birch Hill','Rye',205,'#4A2714',1220)+T(1150,500,'Maple Syrup','Rye',150,'#A3361B',1080))
# 17 bait
fb='M60,350 C200,140 560,60 900,80 C1250,96 1480,220 1640,290 L1920,110 Q1880,350 1930,600 L1640,420 C1450,510 1200,620 880,620 C520,630 200,530 60,350Z'
cl='<defs><clipPath id="fb"><path d="'+fb+'"/></clipPath></defs>'
sp=''.join(C(x,y,20,'#7FB3C9')+C(x,y,12,'#D9482F') for x,y in[(560,150),(700,128),(850,150),(1010,128),(1160,170),(1310,212),(1450,262)])
D['bait']=(2000,700,P('M700,110 Q860,-10 1120,40 L1080,130Z M820,600 L980,690 L1040,590Z','#A5442E','#A5442E',10)+cl+P(fb,'#2C5A54')+f'<g clip-path="url(#fb)">'+P('M0,470 Q900,560 1700,390 L1700,700 L0,700Z','#E8C58A')+P('M0,520 Q900,630 1700,440 L1700,700 L0,700Z','#E08A5A')+''.join(P(f'M{1700+i*0},{350} L{1960},{150+i*60}','none','#1C3F3B',9) for i in range(8))+'</g>'+sp
 +P('M430,130 Q520,330 420,560','none','#17342F',13)+C(235,300,44,'#F3D27A')+C(235,300,25,'#141A1A')+C(226,290,8,'#FFF')+P('M70,362 Q160,400 250,392','none','#17342F',12)
 +T(960,405,'Bait & Tackle','Carter One',190,CR,980,(9,'#12302C')))
# 18 smoke
pk=''.join(R(60+i*131,0,127,920,['#5A3A26','#664430','#553522','#6A4630','#5A3A26','#634029'][i%6]) for i in range(7))
sf=P('M-250,0 C-160,-110 60,-110 170,-14 L262,-86 Q236,0 262,86 L170,14 C60,110 -160,110 -250,0Z','#E0A24A','#8A4E1C',9)+P('M-120,-76 Q-84,0 -120,76','none','#8A4E1C',9)+C(-180,-16,13,'#3A1E0E')+''.join(P(f'M{x},{-40} q22,40 0,80','none','#B87430',8) for x in(-50,20,90))
sm=lambda x:P(f'M{x},380 c-50,-34 44,-60 0,-100 c-30,-34 34,-52 10,-84','none','#D9D0C0',17)
D['smoke']=(980,920,'<defs><clipPath id="rd"><circle cx="490" cy="460" r="418"/></clipPath><path id="ab" d="M150,460 A340,340 0 0 0 830,460"/></defs>'+C(490,460,440,'#2B2322')+f'<g clip-path="url(#rd)">{pk}</g>'+C(490,460,418,'none','#2B2322',8)
 +T(490,322,'Smoked','Smokum',205,CR,620,(7,'#22130B'))+G('translate(490 480) scale(1.18)',sf)+T(490,770,'Fish','Smokum',220,CR,420,(7,'#22130B')))
# 19 gems
out=[(40,360),(190,170),(470,110),(1130,110),(1410,170),(1560,360),(1410,560),(1130,630),(470,630),(190,560)]
tab=[(170,360),(280,240),(520,200),(1080,200),(1320,240),(1430,360),(1320,490),(1080,545),(520,545),(280,490)]
cols=['#8C5BC0','#A77BDA','#C7A3EE','#A77BDA','#7447A6','#5B3489','#6B3F9B','#4F2C7A','#6B3F9B','#7C4DB0']
cry=lambda x,h,w,l,m,d,r:G(f'translate({x} 170) rotate({r})',P(f'M{-w},0 L{-w},{-h+w} L0,{-h} L{w},{-h+w} L{w},0Z',m,'#3B2160',7)+P(f'M{-w},0 L{-w},{-h+w} L0,{-h} L{-w*.25},{-h+w*1.2} L{-w*.25},0Z',l)+P(f'M{w},0 L{w},{-h+w} L{w*.4},{-h+w*1.3} L{w*.4},0Z',d))
D['gems']=(1600,820,G('translate(0 130)',cry(640,190,44,'#BDEFE6','#6CCDBF','#3E9C92',-26)+cry(960,190,44,'#BDEFE6','#6CCDBF','#3E9C92',26)+cry(720,240,50,'#DCC4F7','#A77BDA','#7447A6',-11)+cry(885,235,48,'#DCC4F7','#A77BDA','#7447A6',12)+cry(800,285,58,'#F7D9A8','#E8A64A','#B87324',0)
 +P(poly(out),'#3B2160','#3B2160',22)+''.join(P(poly([out[i],out[(i+1)%10],tab[(i+1)%10],tab[i]]),cols[i],'#E3CFF7',4) for i in range(10))+P(poly(tab),'#271640','#E3CFF7',6)+T(800,438,'Gems & Geodes','Metamorphous',165,'#F4E6FF',1080,(7,'#0F0820'),wt=400)))
FONTS="Oleo+Script+Swash+Caps:wght@700&family=Josefin+Sans:wght@700&family=Abril+Fatface&family=Yesteryear&family=Chango&family=Ranchers&family=Pacifico&family=Playball&family=Alfa+Slab+One&family=Holtwood+One+SC&family=Berkshire+Swash&family=Shrikhand&family=Spicy+Rice&family=Baloo+2:wght@800&family=Press+Start+2P&family=Limelight&family=Bevan&family=Rye&family=Carter+One&family=Smokum&family=Metamorphous"
def page(k):
    W,H,b=D[k]
    return f'''<!DOCTYPE html><meta charset=utf-8><link rel=stylesheet href="https://fonts.googleapis.com/css2?family={FONTS}&display=block"><style>*{{margin:0}}body{{background:transparent;overflow:hidden}}svg{{display:block}}</style><svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{b}</svg><script>
document.fonts.ready.then(()=>document.querySelectorAll('text[data-w]').forEach(t=>{{const w=t.getComputedTextLength(),m=+t.dataset.w;if(w>m)t.setAttribute('font-size',t.getAttribute('font-size')*m/w)}}))</script>'''
def shot(k):
    W,H,_=D[k]; h=f'{S}/art/{k}.html'; open(h,'w',encoding='utf8').write(page(k)); o=f'{S}/art/{k}.png'
    if os.path.exists(o): os.remove(o)
    subprocess.run([r'C:\Program Files\Google\Chrome\Application\chrome.exe','--headless=new',f'--user-data-dir={S}/prof_{k}','--no-first-run','--hide-scrollbars','--default-background-color=00000000',f'--window-size={W},{H}','--force-device-scale-factor=1.5','--virtual-time-budget=8000',f'--screenshot={o}','file:///'+h],capture_output=True,timeout=50)
    return k,os.path.exists(o)
def loops(m):
    m=np.pad(m,1); nx={}
    H,W=m.shape
    def add(a,b): nx.setdefault(a,[]).append(b)
    for y,x in zip(*np.nonzero(m)):
        x=int(x);y=int(y)
        if not m[y-1,x]: add((x,y),(x+1,y))
        if not m[y,x+1]: add((x+1,y),(x+1,y+1))
        if not m[y+1,x]: add((x+1,y+1),(x,y+1))
        if not m[y,x-1]: add((x,y+1),(x,y))
    out=[]
    while nx:
        s=p=next(iter(nx)); L=[]
        while True:
            q=nx[p].pop()
            if not nx[p]: del nx[p]
            L.append(p); p=q
            if p==s: break
        out.append(np.array(L,float)-1)
    return out
def rdp(P,e):
    if len(P)<3: return P
    a,b=P[0],P[-1]; d=b-a; n=np.hypot(*d); v=P-a
    D=np.abs(d[0]*v[:,1]-d[1]*v[:,0])/n if n>1e-9 else np.hypot(*v.T)
    i=int(D.argmax())
    return np.vstack([rdp(P[:i+1],e)[:-1],rdp(P[i:],e)]) if D[i]>e else np.array([a,b])
def go(f):
    k=os.path.basename(f)[:-4]; im=np.asarray(Image.open(f).convert('RGBA')).astype(float)/255; A=im[...,3]; H,W=A.shape
    m=nd.binary_fill_holes(A>.5); idx=nd.distance_transform_edt(A<.97,return_distances=False,return_indices=True); c=im[...,:3][tuple(idx)]
    r=np.random.default_rng(len(k)); z=lambda a,b:nd.gaussian_filter(r.standard_normal((H,W)),(a,b))
    n=lambda q:q/q.std()
    grain=n(z(1.2,70)); cloud=n(nd.zoom(nd.gaussian_filter(r.standard_normal((H//8+1,W//8+1)),12),8,order=1)[:H,:W])
    e=nd.distance_transform_edt(m); g=1+.017*grain+.028*cloud-.13*np.exp(-e/14)
    c=np.clip(c*g[...,None],0,1); t=Image.fromarray((c*255).astype('uint8')); s=2048/max(W,H); t.resize((round(W*s/4)*4,round(H*s/4)*4),Image.LANCZOS).save(f'{HERE}/{k}.png',optimize=True)
    q=3; mm=m[:H//q*q,:W//q*q].reshape(H//q,q,W//q,q).mean((1,3))>.5; o=[]
    for L in loops(mm):
        if len(L)<60: continue
        L=nd.gaussian_filter1d(L,1.3,axis=0,mode='wrap'); i=len(L)//2
        P=np.vstack([rdp(L[:i+1],.35)[:-1],rdp(np.vstack([L[i:],L[:1]]),.35)[:-1]]); o.append((P*q/W).round(5).tolist())
    return k,dict(a=H/W,loops=o)
if __name__=='__main__':
    ks=sys.argv[1:] or list(D)
    with ThreadPoolExecutor(4) as x: done=list(x.map(shot,ks))
    assert all(ok for _,ok in done),done
    at=HERE+'/outlines.json'; O=json.load(open(at)) if os.path.exists(at) else {}
    O.update(go(f'{S}/art/{k}.png') for k in ks); json.dump(O,open(at,'w'),separators=(',',':')); print('signs drawn:',*ks)
