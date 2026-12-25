"""
The eight walk-in buildings of the east side (Christian, 2026-12-24): their measurements, once. town_map.py makes the bare shells from them (colliders,
window glass, ceilings) and stands them in town; build_<key>.py and build_<key>_inside.py sculpt the clay on them.
Metres, Blender's axes, the shop's own space: the front wall at y 0 facing -Y, z 0 the ground. Openings are (x0, x1, z0, z1).
"""
from types import SimpleNamespace as NS
T = .22   # every wall's thickness
def _win(xs, z0, z1): return [(a, b, z0, z1) for a, b in xs]
EAST = {
    # X: its spot in the blend. at: near (x, z), its setback from the walk. FL floor, CH ceiling, RF roof, FH the front wall's top. gaps: openings without glass.
    # solid: more boxes to bump into (centre, size). pad: ground it takes beside itself (metres on its -x side)
    'cinema': NS(name='Cinema', X=700, at=(180.4, 18.4, 1.5), w=12.4, d=16.0, FL=.06, CH=4.7, RF=6.4, FH=7.6, door=(-3.10, -2.10, .06, 2.45), steps=False,
        panes=_win([(-5.10, -4.15), (-4.10, -3.15), (-2.05, -1.10)], .06, 2.45) + [(-.70, .30, 1.10, 2.25)], gaps=[], pad=0,
        solid=[((g * 3.55, 5.40, 1.6), (4.90, .20, 3.2)) for g in (-1, 1)]),   # the wall between the lobby and the seats
    'pets': NS(name='Pets', X=730, at=(179.7, 4.0, 1.4), w=12.0, d=9.0, FL=.06, CH=3.3, RF=4.7, FH=5.0, door=(-4.60, -3.60, .06, 2.45), steps=False,
        panes=_win([(-5.65, -4.70)], .06, 2.75) + _win([(-3.50, -1.55), (-1.45, .50), (.60, 2.55)], .50, 2.75), gaps=[], pad=0, solid=[((1.55, -1.02, 1.5), (.46, .46, 3.0))]),
    'police': NS(name='Police', X=760, at=(151.0, -5.3, 2.3), w=12.0, d=9.0, FL=.36, CH=3.45, RF=3.9, FH=4.1, door=(-.55, .55, .36, 2.60), steps=False,
        panes=_win([(-1.45, -.70), (.70, 1.45)], .75, 2.60) + _win([(-5.25, -2.55), (2.55, 5.25)], 1.25, 2.55), gaps=[], pad=3.4,
        solid=[((0, -.70, -.02), (4.5, 1.40, .76)), ((0, -1.55, .0), (4.1, .34, .48)), ((0, -1.87, -.06), (4.1, .34, .36))] + [((g * 2.0, -1.12, 1.7), (.44, .44, 2.8)) for g in (-1, 1)]),
    'fire': NS(name='Fire', X=790, at=(150.6, -19.2, 1.0), w=12.6, d=10.5, FL=.06, CH=4.3, RF=6.5, FH=6.6, door=(3.05, 4.05, .06, 2.35), steps=False,
        panes=[(4.55, 5.75, 1.00, 2.35)], gaps=[(-5.70, -2.30, .06, 3.40)], pad=0, solid=[((2.0, 2.65, 2.2), (.16, 4.9, 4.4)), ((2.0, 8.25, 2.2), (.16, 4.1, 4.4))]),
    'burger': NS(name='Burger', X=820, at=(151.0, 27.5, 1.5), w=10.0, d=9.0, FL=.06, CH=3.0, RF=3.3, FH=3.3, door=(-.55, .55, .06, 2.40), steps=False,
        panes=_win([(-4.55, -2.75), (-2.65, -.85), (.85, 2.65), (2.75, 4.55)], .95, 2.40), gaps=[], pad=3.2, solid=[((-7.05, -.6, 2.0), (.40, .40, 4.4))]),
    'pizza': NS(name='Pizza', X=850, at=(120.9, 13.1, 1.3), w=9.0, d=9.0, FL=.30, CH=3.2, RF=3.4, FH=3.4, door=(1.35, 2.35, .30, 2.50), steps=True,
        panes=_win([(-3.90, -2.65), (-2.55, -1.30), (-1.20, .05)], .95, 2.60), gaps=[], pad=0, solid=[]),
    'doctor': NS(name='Doctor', X=880, at=(153.2, 14.1, 1.3), w=8.0, d=8.0, FL=.30, CH=3.2, RF=3.4, FH=3.4, door=(-.52, .52, .30, 2.45), steps=True,
        panes=_win([(-3.15, -1.45), (1.45, 3.15)], 1.00, 2.45), gaps=[], pad=0, solid=[]),
    'music': NS(name='Music', X=910, at=(122.0, -21.1, 1.6), w=10.0, d=9.0, FL=.06, CH=3.3, RF=3.7, FH=5.0, door=(2.95, 3.95, .06, 2.45), steps=False,
        panes=_win([(-4.50, -2.62), (-2.50, -.62), (-.50, 1.38)], .55, 2.75), gaps=[], pad=0, solid=[]),
}
