"""
What mends the fence on the day after night 7 (Christian, 2027-01-01): Ada's claw hammer and a cut nail.

  blender.exe -b --factory-startup --python blender/build_clay_mend.py -- mend [--out <dir>] [--preview <png>]

Writes godot/assets/models/clay_mend.glb (godot/scripts/fence_mend.gd); the build itself is build_clay_props.py's.
The hammer stands on +Z with its grip round the origin and strikes toward +Y (the game's -Z); the nail lies along +Y, its head's face on the origin.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_clay_props import *
RES['mend'] = 1024
ash = grain(0xC48B54, 0x8A5730, 2, 80)
steel = lumpy(0x8D949B, 0x565C64, .55, 55)
face_ = lumpy(0xB9C0C6, 0x8D949B, .5, 70)
wrap = lumpy(0xA8362B, 0x74211B, .5, 60)
HEAD = .205


@prop('mend', 'Mend_hammer', .0016)
def hammer(p):
    c = p.part('MendHammer', 3600)
    c.lathe([(0, -.092), (.0150, -.090), (.0178, -.080), (.0160, -.050), (.0150, -.010), (.0158, .030), (.0140, .075), (.0122, .120), (.0125, .175), (.0120, HEAD + .026), (0, HEAD + .026)], ash, r=.003)
    for z in (-.066, -.046, -.026, -.006, .014, .034): c.torus((0, 0, z), .0150, .0052, wrap)   # the grip, wound with red cord
    c.box((0, 0, HEAD - .020), (.036, .044, .040), steel, .010)
    with c.at((0, .0, HEAD), ax=-90):   # along +Y: the neck and the face
        c.lathe([(0, .010), (.0145, .010), (.0130, .030), (.0150, .040), (.0215, .046), (.0225, .052), (.0225, .066), (.0195, .0705), (0, .0715)], lambda x, y, z: face_(x, y, z), r=.002)
    for s in (-1, 1):   # the claw, split, curving down behind
        c.line([(s * .006, -.016, HEAD + .006), (s * .010, -.045, HEAD + .007), (s * .014, -.070, HEAD - .004), (s * .017, -.088, HEAD - .026)], .0088, steel, .0050)


@prop('mend', 'Mend_nail', .0011)
def nail(p):
    c = p.part('MendNail', 700)
    with c.at((0, 0, 0), ax=-90): c.lathe([(0, 0), (.0125, .0), (.0142, .0022), (.0125, .0050), (.0058, .0072), (.0052, .0120), (.0050, .096), (.0030, .108), (0, .118)], steel, r=.0008)


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if '--preview' in A: preview(['mend'], os.path.abspath(A[A.index('--preview') + 1]))
    else: build('mend')
