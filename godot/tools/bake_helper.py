"""The tutorial helper's pixel art, hand placed: Biscuit's frames (assets/ui/pixel/helper_cat.png, drawn by ui/helper_cat.gd), the paw stamp, the snowy
plank Biscuit rides, the pointer over the thing to use, and the list's own icons in assets/px. One pixel per art pixel.
Run from godot/: python tools/bake_helper.py (Pillow)"""
import math
from PIL import Image,ImageDraw
C={'#':(84,42,28),'o':(240,154,78),'l':(255,190,120),'d':(214,116,48),'p':(248,170,164),'w':(255,250,240),'c':(240,222,200),'k':(58,32,30),'y':(168,78,36),'b':(250,168,130),'n':(236,120,116),'m':(150,82,62)}
W,H=64,54
HEAD=['...###........', '..#ooo#.......', '..#oppo#......', '.#ooppoo######', '.#oppooooodood', '.#oopoooooodod', '#ooooooooooodd', '#ooooooooooooo', '#ooooooooooooo', '#ooookkkoooooo', '#oookkkkkoooow', '#dookkkkkoooww', '#oookkkkkoowww', '#dookyyykowwnn', '#bbbokkkowwwwn', '#bbbboowwwmwwm', '.#bboowwwwwmmw', '.#oooowwwwwwww', '..##oowwwwwwww', '....##########']
BODY=['..#ooowww', '.#oooowww', '.#oooowww', '#ooooowww', '#doooowww', '#ooooowww', '#doooowww', '#oo#www#w', '#oo#www#w', '.########']
def sprite(rows):
    w=len(rows[0]); i=Image.new('RGBA',(w*2,len(rows))); p=i.load()
    for y,r in enumerate(rows):
        for x,c in enumerate(r):
            if c in C: p[x,y]=p[2*w-1-x,y]=C[c]+(255,)
    return i
def head(eyes,mouth,look=0):
    i=sprite(HEAD); p=i.load(); D=ImageDraw.Draw(i)
    for ex in(4,19):
        if eyes=='open':
            p_=[(ex+1+look,10),(ex+2+look,10),(ex+1+look,11),(ex+2+look,11)]
            for q in p_: p[q]=C['w']+(255,)
        else:
            D.rectangle((ex,9,ex+4,14),fill=C['o']+(255,))
            y=(12,11,11,11,12) if eyes=='happy' else (12,13,13,13,12)
            for k in range(5): p[ex+k,y[k]]=C['k']+(255,)
            if eyes=='happy': p[ex,13]=p[ex+4,13]=C['k']+(255,)
    if eyes!='open':
        for x in(1,2,3,24,25,26): p[x,14]=C['b']+(255,)
    if mouth=='open':
        D.rectangle((12,16,15,17),fill=(168,66,60,255)); D.line((13,17,14,17),fill=(244,150,144,255))
    return i
def outline(im):
    a=im.getchannel('A').load(); o=Image.new('RGBA',im.size); q=o.load()
    for y in range(im.height):
        for x in range(im.width):
            if not a[x,y] and any(0<=x+i<im.width and 0<=y+j<im.height and a[x+i,y+j] for i,j in((1,0),(-1,0),(0,1),(0,-1))): q[x,y]=C['#']+(255,)
    o.alpha_composite(im); return o
def cat(eyes='open',mouth='smile',tail=0.,bob=0,hx=0,hy=0,ear=0,reach=None,sleep=False,look=0):
    """Biscuit, sitting: seat y 47, middle x 23. reach 0..1: the mitten lifts and pats down just past the body's right side."""
    o=Image.new('RGBA',(W,H))
    t=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(t); s=round(1.6*math.sin(tail))   # tail: a fat curl up the left side
    for k,(x,y) in enumerate([(14,44),(11,44),(9,42),(8,40),(8,37),(9+s*.5,35),(9+s,33)]):
        d.ellipse((round(x)-2,round(y)-2,round(x)+2,round(y)+2),fill=C['w' if k==6 else 'd' if k==4 else 'o'])
    o.alpha_composite(outline(t))
    if sleep:
        b=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(b); d.ellipse((9,35,37,52),fill=C['o']); d.rectangle((0,47,63,53),fill=(0,0,0,0)); o.alpha_composite(outline(b)); hy+=5
    else: o.alpha_composite(sprite(BODY),(14+round(hx*.5),38))
    o.alpha_composite(head(eyes,mouth,look),(9+hx,20+bob+hy))
    if reach is not None:
        b=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(b); x=34+round(4*reach[0]); y=40+reach[1]
        d.ellipse((x-5,y-1,x+2,y+3),fill=C['o']); d.ellipse((x,y-1,x+4,y+3),fill=C['w']); b=outline(b); q=b.load()
        for yy in(y+2,): q[x+3,yy]=C['c']+(255,)
        o.alpha_composite(b) if reach[1]>=0 else o.alpha_composite(b)
        if reach[1]>=0: ImageDraw.Draw(o).rectangle((28,y+1,30,y+2),fill=C['o'])
    return o
def paw(im,x,y,k=1.,c=(196,84,58)):
    rows=["...##...##...","...###.###...","...###.###...","##.###.###.##","###.#...#.###","###.......###",".##..###..##.","....#####....","..#########..","..#########..","..#########..","...###.###..."]
    n=Image.new('RGBA',(15,14)); p=n.load()   # four toes and a pad, a dark line round it all
    for j,r in enumerate(rows):
        for i,ch in enumerate(r):
            if ch=='#': p[i+1,j+1]=c+(255,)
    n=outline(n)
    if k!=1: s=max(1,round(9*k)); n=n.resize((s,s),0)
    im.alpha_composite(n,(x,y))
def pix(rows, pal):
    i = Image.new('RGBA', (len(rows[0]), len(rows))); p = i.load()
    for y, r in enumerate(rows):
        assert len(r) == len(rows[0]), (y, r)
        for x, c in enumerate(r):
            if c in pal: p[x, y] = pal[c] + (255,)
    return i
OUT = (46, 30, 26)
TAILS = [0., .66, 1.57, -.66, -1.57]   # sin -> 0, 1, 2, -1, -2 pixels
def frames():
    f = []
    for eyes in ('open', 'shut'):
        for bob in (0, 1): f += [cat(eyes=eyes, tail=t, bob=bob) for t in TAILS]   # 0-9 awake, 10-19 a blink
    f += [cat(mouth='open', tail=t) for t in TAILS]                 # 20 talking
    f += [cat(eyes='happy', tail=t) for t in TAILS]                 # 25 pleased
    f += [cat(eyes='happy', mouth='open', tail=t) for t in TAILS]   # 30 delighted
    for n in range(10):                                             # 35 winds up, dabs, comes back
        k = n / 9.
        ease = lambda t: max(0, min(1, t)) ** 2 * (3 - 2 * max(0, min(1, t)))
        e = -.25 * math.sin(k / .25 * math.pi) if k < .25 else (ease((k - .25) / .2) if k < .45 else (1 if k < .62 else 1 - ease((k - .62) / .38)))
        f.append(cat(eyes='happy', tail=TAILS[n % 5], hx=int(round(2 * max(0, e))), hy=int(round(max(0, e))), reach=(.4 + .6 * max(0, e), 0 if .4 < k < .64 else -3 if .1 < k < .8 else 0)))
    f += [cat(sleep=True, eyes='shut', tail=t, bob=b) for t, b in ((0, 0), (.66, 0), (.66, 1), (0, 1))]   # 45 asleep, breathing
    f += [cat(tail=t, look=-1) for t in TAILS]                      # 49 looking your way
    return f
if __name__ == '__main__':
    fr = frames(); sheet = Image.new('RGBA', (W * 10, H * 6))
    for i, a in enumerate(fr): sheet.alpha_composite(a, ((i % 10) * W, (i // 10) * H))
    sheet.save('assets/ui/pixel/helper_cat.png')
    p = Image.new('RGBA', (15, 14)); paw(p, 0, 0, c=(240, 128, 74)); p.save('assets/ui/pixel/helper_paw.png')
    k = Image.new('RGBA', (46, 9)); d = ImageDraw.Draw(k)   # the plank: snow on its left end, a nail on its right
    d.rectangle((0, 2, 44, 8), fill=OUT); d.rectangle((1, 3, 43, 7), fill=(150, 100, 66)); d.line((1, 3, 43, 3), fill=(196, 142, 96)); d.line((8, 6, 20, 6), fill=(118, 74, 48)); d.line((26, 5, 33, 5), fill=(118, 74, 48)); d.point((40, 5), fill=(230, 210, 180))
    d.rectangle((1, 2, 10, 2), fill=(240, 246, 252)); d.rectangle((2, 1, 7, 1), fill=(247, 251, 255)); d.line((1, 3, 4, 3), fill=(201, 214, 230))
    k.save('assets/ui/pixel/helper_plank.png')
    G = {'#': OUT, 'y': (255, 201, 131), 'Y': (255, 231, 168), 'o': (217, 150, 63), 's': (247, 251, 255), 'b': (201, 214, 230)}
    pix(['..#########..', '.#sssssssss#.', '#ssbsssssbss#', '#YYYYYYYYYYy#', '#YyyyyyyyyyO#'.replace('O', 'o'), '.#YyyyyyyyO#.'.replace('O', 'o'), '..#Yyyyyyo#..', '...#Yyyyo#...', '....#Yyo#....', '.....#y#.....', '......#......'], G).save('assets/ui/pixel/helper_here.png')
    broom = Image.new('RGBA', (16, 16)); d = ImageDraw.Draw(broom)
    d.line((14, 1, 8, 8), fill=OUT, width=4); d.line((13, 1, 8, 7), fill=(178, 122, 74), width=2); d.line((14, 1, 9, 6), fill=(222, 170, 112))
    d.polygon([(6, 6), (10, 10), (7, 15), (0, 14), (1, 8)], fill=OUT); d.polygon([(6, 8), (8, 10), (6, 14), (1, 13), (2, 9)], fill=(240, 190, 96)); d.line((3, 10, 4, 13), fill=(200, 140, 60)); d.line((5, 10, 6, 12), fill=(200, 140, 60)); d.line((6, 7, 9, 10), fill=(196, 64, 50), width=2)
    broom.save('assets/px/it_broom.png')
    F = {'#': OUT, 'w': (255, 248, 230), 'c': (232, 214, 182), 'd': (201, 178, 142), 'r': (200, 66, 58), 'e': (62, 107, 58), 'g': (240, 190, 96), 'k': (74, 46, 36), 'u': (90, 128, 166), 'U': (150, 190, 220), 'y': (244, 184, 72), 'Y': (255, 220, 130), 'o': (205, 132, 44), 'h': (168, 118, 80), 'H': (196, 146, 106), 'l': (94, 58, 39), 'R': (240, 138, 116)}
    pix(['................', '....########....', '...#wcwcwcwd#...', '....#rrrrrr#....', '...#wwwwwwcd#...', '..#wwwwwwwwcd#..', '..#wwwgwwwwcd#..', '..#wwggwgwwcd#..', '..#wwwggwwwcd#..', '..#wwggwgwwcd#..', '..#wwwggwwwcd#..', '..#wwwgwwwwcd#..', '..#cwwwwwwccd#..', '..#dccccccddd#..', '...##########...', '................'], F).save('assets/px/flour.png')
    pix(['................', '.####....#####..', '.#wc######cwd##.', '.#ewwc#wwwd#wcd#', '.#eewc#wwwd#wcd#', '.#wewwcwwrdwwcd#', '.#wggwcwwwdwwcd#', '.#wwggcwwudwwcd#', '.#wrwggguudwgcd#', '.#wwwwcwggggwcd#', '.#wwwwc#uud#wcd#', '.#wc######ww#cd#', '.####....#####d#', '............###.', '................', '................'], F).save('assets/px/map.png')
    pix(['................', '......##..##....', '..##.#ee##ee#...', '.#ee##eeeeee#...', '.#eeeeleeele##..', '..#eeeleeleeee#.', '...##eeleleee#..', '.....#eellee#...', '......#ell##....', '...##########...', '...#RRrrrrrr#...', '....#Rrrrrr#....', '....#Rrrrrr#....', '.....#rrrr#.....', '.....######.....', '................'], F).save('assets/px/plant.png')
    pix(['................', '...........###..', '..........#yYy#.', '.........#yYyo#.', '........#yYyo#..', '.......#dYyo#...', '......#dddo#....', '.....#rddd#.....', '....#rrrd#......', '..##rRrr#.......', '.#rrRRrr#.......', '.#rrrrr#........', '..#####.........', '..uUuuUu##......', '.UuuUuuuUuu.....', '................'], F).save('assets/px/paint.png')
    pix(['................', '...##########...', '..#rrrrrrrrrr#..', '..#rRrrrrrrrr#..', '..#rrwwwwwwrr#..', '..#rrwkkkkwrr#..', '..#rrwwwwwwrr#..', '..#rrwkkkwwrr#..', '..#rrwwwwwwrr#..', '..#rrrrrrrrrr#..', '..#rrrrrrrrrr#..', '..############..', '..#wccwccwccw#..', '..#rrrrrrrrrr#..', '...##########...', '................'], F).save('assets/px/book.png')
    pix(['................', '......####......', '......#YY#......', '...##########...', '..#UU#UUUU#UU#..', '..#Uu#Uuuu#uu#..', '.#Uuu#uuuu#uuu#.', '#YYYYYYYYYYYYYY#', '#yyyyyyyyyyyyyy#', '#Ykkwkkwkkwkkwy#', '#Ywkkwkkwkkwkko#', '#yyyyyyyyyyyyyo#', '#o##yyyyyyyy##o#', '##dd########dd##', '.#dd#......#dd#.', '..##........##..'], F).save('assets/px/taxi.png')
    pix(['................', '....####........', '..##YYYy##......', '.#YYy##Yyy#.....', '.#Yy#..#yy#.....', '.#Yy#..#yy#.....', '.#Yyy##yyo#.....', '..##yyyyo##.....', '....##yyyy#.....', '......#yyyy#....', '.......#yyyy#...', '........#yyyy#..', '.......#yy#yyo#.', '........##.#yo#.', '............##..', '................'], F).save('assets/px/carkeys.png')
    pix(['................', '..........###...', '.........#wc#...', '........#wcc#.#.', '........#wcd##c#', '........#wccwwc#', '.......#wwccccd#', '......#wwccddd#.', '.....#wwcd####..', '....#wwcd#......', '...#wwcd#.......', '..#wwcd#........', '.#wc#d#.........', '.#cd##..........', '..###...........', '................'], dict(F, w=(247, 251, 255), c=(201, 214, 230), d=(146, 164, 186))).save('assets/px/wrench.png')
    pix(['................', '################', '#HHHHHHHHHHHHHH#', '#l##########ll##', '#l.#rR#.#ww#.ll#'.replace('ll#', 'l.#'), '#l.#rr#.#wc#.l.#', '#HHHHHHHHHHHHHH#', '#hhhhhhhhhhhhhh#', '#l.##..##...ll.#'.replace('ll.', 'l..'), '#l#yy##oo#.#e#.#', '#l#yo##oo#.#e#.#', '#HHHHHHHHHHHHHH#', '#hhhhhhhhhhhhhh#', '#l............l#', '##............##', '................'], F).save('assets/px/pantry.png')
