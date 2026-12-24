# ------------------------------------------------------------ what is drawn when. The splash ends in solid snow; the game's live menu comes out of it
END = 121; CUT = END + 1
def show(o, a, b_):
    """Drawn only from frame a until frame b_."""
    for f, h in ((1, a > 1), (a, False), (b_, b_ <= END)): o.hide_render = o.hide_viewport = h; o.keyframe_insert('hide_render', frame=f); o.keyframe_insert('hide_viewport', frame=f)
small = [o for o in C['05 Mini world'].objects]
for k in ('01 Room', '02 Table and props', '03 Globe', '04 Logo', '06 Biscuit'):
    for o in C[k].objects:
        if o.type != 'EMPTY' and o.type != 'ARMATURE': show(o, 1, CUT)
show(sn, 1, CUT)
for o in small:
    if any(q.name.startswith('Tree_') for q in [o.parent] if q): show(o, 1, CUT)
