# Elias Brandt, the ice fisher (data/town_folk.gd): weathered, a short grey beard, a fur-lined parka, a fishing hat of
# ochre wool stuck with flies, a wooden perch on his belt.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clay import *

SKIN, WARM = 0xD8A07C, 0xC85A48
PINE, PDARK, FUR, FDARK, OCHRE, ODARK, LEATHER, LDARK, CREAM = 0x476B57, 0x2B4638, 0xDCCBA2, 0xAD9668, 0xA97A3A, 0x74501F, 0x855432, 0x53321C, 0xEFE3CA
def lines(c, x, y, z):
    u = np.abs(x); c = mix(c, WARM, .30 * bump(z, .820, .016) * bump(u, .055, .030) * (y < 0))   # wind-burnt
    return mix(c, 0xA8674A, .45 * (y < 0) * (bump(np.hypot(u - .066, z - .846), .0230, .0014) * (u > .080) + bump(z, .8980 - 1.2 * x * x, .0014) * (u < .035)))
H = Head(SKIN, WARM, 0x6E6A66, jaw=(.0980, .0890, .0790), nose=(.0185, .0215, .0155), mouth=(.7800, .0190, 6), bw=.0082, brows=((.0180, .8770), (.0370, .8775), (.0570, .8680)), tint=lines)
G = Hair(0x85807A, 0x57534F, 0xB4AFA8, seed=31); combed(H, G, thick=.0105); beard(H, G, chin=(.0560, .0440, .0330), cz=.7520, full=-.0010, n=15, gap=.84)
for s in (1, -1): G.lock([H.on(s * 70, 22, .000), H.on(s * 73, 6, .003), H.on(s * 74, -10, .002), H.on(s * 71, -20, -.001)], [.0110, .0125, .0115, .0070], .5)
yarn = lumpy(OCHRE, ODARK, .40, 60); beanie(yarn, lumpy(OCHRE, ODARK, .55, 60), top=.0980, h=.0250)
for ax, up, body, wing in ((-34, .004, 0xB8402E, 0xF4EACF), (-54, -.003, 0x3E6E8A, 0xF0C24C), (38, .002, 0xE8C050, 0x5E9048)):   # flies hooked in the cuff
    a_ = math.radians(ax); o = np.array([math.sin(a_), -math.cos(a_), 0]); c = o * (.1270, .1240, 0) + (0, .004, .8950 + .0145 * math.cos(a_) + up); t = np.cross(o, (0, 0, 1)); rod(c - t * .0095, c + t * .0095, .0058, body, .0036, k=.001)
    for d in (.35, -.35, .0): rod(c - t * .0070, c - t * .0230 + np.array([0, 0, d * .034]) + o * .003, .0024, wing, .0048, k=.001)

BODY = [(.320, .1580, .1290, 0), (.430, .1520, .1220, 0), (.500, .1430, .1140, 0), (.580, .1370, .1080, 0), (.635, .1290, .0990, .001), (.685, .1020, .0790, .004), (.720, .0660, .0610, .006), (.750, .0440, .0460, .008)]
shell = lumpy(PINE, PDARK, .40, 45); fur = lumpy(FUR, FDARK, .55, 170)
C = coat(BODY, shell, rs=(.0680, .0640, .0610, .0600, .0630, .0610), hem=.3300, flap=.0160)
P(lambda x, y, z: smax(loft(x, y, z, BODY) - .0120 - fuzz(x, y, z, .0040), np.abs(z - .3360) - .0170, .012), fur, (-.20, .20, -.17, .17, .30, .37), .002)
ring(.3400, .0520, .0170, fur, long=1.2, rib=0, amp=0)
furcollar(fur, r=.0690, w=.0290, z0=.7180)   # the hood, down
hood(shell, fur)
for z in (.6300, .5600, .4900, .4200):   # toggles
    y0 = front(C, 0, z) - .0030; rod((-.0230, y0 + .001, z), (.0230, y0 + .001, z), .0028, LEATHER, k=.001); rod((-.0140, y0 - .0040, z - .0010), (.0140, y0 - .0040, z + .0010), .0062, 0xC99A62, k=.001)
for s in (1, -1): pouch(C, s * .0920, .4150, .0340, .0350, shell); strip([(s * .0920 - .0320, front(C, s * .092 - .032, .448) - .010, .4460), (s * .0920, front(C, s * .092, .448) - .0140, .4430), (s * .0920 + .0320, front(C, s * .092 + .032, .448) - .010, .4460)], [.0100] * 3, .45, lumpy(PDARK, 0x1C2E24, .3, 60), fwd, k=.001)
# a little carved perch hanging from his pocket
fx, fz = .0940, .3700; fy = front(C, fx, .39) - .0170
P(lambda x, y, z: smin(ell(x, y, z, (fx, fy, fz), (.0105, .0070, .0230)), ell(x, y, z, (fx, fy, fz - .0270), (.0120, .0035, .0085)), .006), lambda x, y, z: mix(mix(paint(len(x), 0x8FA04A), 0x3E4C22, .8 * (np.sin(z * 520) > .45) * (z > fz - .018) * (z < fz + .010)), 0xD0562E, 1.0 * (z < fz - .0220)), (fx - .02, fx + .02, fy - .015, fy + .015, fz - .045, fz + .03), .001)
rod((fx, fy, fz + .0220), (fx, fy + .006, fz + .0500), .0016, CREAM, k=.001); blob((fx - .0050, fy - .0060, fz + .0110), (.0022, .0018, .0022), 0x1E1A18, .0005)
hands(lumpy(LEATHER, LDARK, .45, 60))
trousers(lumpy(0x454552, 0x2B2B36, .45, 42), rs=(.0570, .0565, .0550, .0570, .0590))
boots(lumpy(0x5E4632, 0x3C2A1C, .45, 40), lumpy(0xC9B48E, 0xA08C66, .4, 60), 0x33231A, lace=0xC8B890)
P(lambda x, y, z: np.hypot(np.hypot(np.abs(x) - FX + .006, (y - .013) / 1.16) - .0530, (z - .1520) / 1.35) - .0150 - fuzz(x, y, z, .0040), fur, (-.18, .18, -.08, .11, .11, .20), .001)
build()
