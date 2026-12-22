"""Every house's measurements and colours, the mill's and the boathouse's: for town_map.py (what is solid, glass and hollow) and build_houses.py (the clay)."""
from types import SimpleNamespace

def H(w, d, st, roof, pitch, side, roofc, door, shut, **k): return SimpleNamespace(w=w, d=d, st=st, roof=roof, pitch=pitch, side=side, roofc=roofc, door=door, shut=shut, **k)
HOUSES = {   # width, depth, storeys, which way the ridge runs, pitch, the colours of boards, roof, door, shutters; gables: sides with an attic window; chim: x, y, foot, top
    'house01': H(6.5, 7.0, 1, 'side', 38, 0x4F6E8C, 0x5A3A30, 0xC9A23A, 0x3E2B23, porch=False, gables=(-1,), chim=(2.45, 4.34, 4.93, 6.48), shrubs=False, wreath=True),
    'house02': H(8.0, 7.0, 1, 'side', 34, 0xB8573E, 0x3F4A3C, 0x8E2A26, 0x8E2A26, porch=True, gables=(1,), chim=(3.20, 4.34, 4.64, 6.11), shrubs=True, wreath=False),
    'house03': H(6.5, 6.0, 2, 'side', 42, 0xD8C49A, 0x3E2B23, 0x5A3A26, 0x3E2B23, porch=False, gables=(-1,), chim=(-2.45, 3.72, 7.70, 9.25), shrubs=False, wreath=True),
    'house04': H(8.0, 6.0, 1, 'side', 42, 0x7A5C8C, 0x3F4A3C, 0xC9A23A, None, porch=False, gables=(-1, 1), chim=(-3.20, 3.72, 4.90, 6.45), shrubs=True, wreath=True),
    'house06': H(6.5, 6.0, 2, 'side', 34, 0xE6E0D2, 0x4A505A, 0x2E5A3E, 0x2E4A3E, porch=False, gables=(-1, 1), chim=(-2.45, 3.72, 7.19, 8.57), shrubs=True, wreath=True),
    'house08': H(7.5, 7.0, 1, 'front', 38, 0xC98E4E, 0x5A3A30, 0x5A3A26, 0x8E2A26, porch=False, gables=(), chim=(-1.65, 4.34, 4.49, 6.68), shrubs=True, wreath=True),
    'house09': H(6.5, 6.0, 2, 'side', 38, 0x6F8F5E, 0x4A505A, 0x8E2A26, 0x2E4A3E, porch=True, gables=(-1, 1), chim=(2.45, 3.72, 7.43, 8.89), shrubs=True, wreath=True),
    'house12': H(8.0, 7.0, 2, 'front', 34, 0xB8573E, 0x3E2B23, 0x2E4A6E, 0x2E4A3E, porch=False, gables=(), chim=(1.76, 4.34, 7.16, 9.25), shrubs=True, wreath=True),
    'house14': H(7.5, 6.5, 2, 'side', 34, 0x7A5C8C, 0x4A505A, 0xC9A23A, 0x2E4A3E, porch=True, gables=(-1, 1), chim=(-2.95, 4.03, 7.32, 8.74), shrubs=False, wreath=False),
    'mill': H(7.0, 8.0, 2, 'front', 40, 0x6B4A32, 0x3E2B23, 0x5A3A26, None, porch=False, gables=(), chim=(-1.54, 4.96, 7.29, 9.49), shrubs=False, wreath=True, dx=-1.8),
    'boathouse': H(6.5, 8.0, 1, 'front', 40, 0x9A3A2E, 0x3E2B23, 0x7A2E26, None, porch=False, gables=(), chim=None, shrubs=False, wreath=False, sh=3.2),
    'house15': H(6.5, 7.0, 1, 'side', 38, 0x8C4A44, 0x4A505A, 0x8E2A26, 0xEFE3C8, porch=False, gables=(-1, 1), chim=(-2.45, 4.34, 4.93, 6.48), shrubs=False, wreath=True),
}
