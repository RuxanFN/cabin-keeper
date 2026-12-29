"""
Finished work of build_cabin_clay.py kept on disk (blender/cache/, not in git), so what did not change is not made again.

Two levels: a sculpted piece (piece_*.npz) and a whole baked map (map_*.blend). Each file's name ends in a key made from
everything that shapes it: the pieces' own functions with their code, defaults, captured values and the globals they read
(all the way down), the voxel size, and the text of the kit that meshes and bakes. A change anywhere gives a new name, so
a stale file is never read. Something that cannot be keyed stops the build rather than being guessed at.
`--fresh` ignores the cache.
"""
import glob, hashlib, os, sys, types
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.join(HERE, 'cache')
FRESH = '--fresh' in sys.argv
STATE = {'SCULPTED', '_words', 'clay_words', 'PIECES', '_ALL'}   # lists and word cache a build fills as it goes: not what shapes a piece
KIT = hashlib.sha1()
for f in ('clay_kit.py', 'clay_shop.py'):
    KIT.update(open(os.path.join(HERE, f), 'rb').read())
KIT.update(('%s %s' % (bpy.app.version_string, np.__version__)).encode())
_memo = {}


def digest(*v):
    """A short hash of everything something is made from, the kit included."""
    h = KIT.copy()
    _feed(h, v)
    return h.hexdigest()[:16]


def _code(h, c, names):
    h.update(c.co_code)
    names.update(c.co_names)
    for k in c.co_consts:
        if isinstance(k, types.CodeType): _code(h, k, names)
        else: h.update(repr(k).encode())


def _function(f):
    if id(f) not in _memo:
        _memo[id(f)] = (f, 'again')   # (kept with f: an id may be reused once its function is gone)
        h, names = hashlib.sha1(), set()
        _code(h, f.__code__, names)
        _feed(h, f.__defaults__); _feed(h, f.__kwdefaults__)
        for cell in f.__closure__ or ():
            _feed(h, cell.cell_contents)
        for n in sorted(names - STATE):
            if n in f.__globals__:
                h.update(n.encode()); _feed(h, f.__globals__[n])
        _feed(h, f.__dict__)   # (clay_kit.of(): what a colour is made of)
        _memo[id(f)] = (f, h.hexdigest())
    return _memo[id(f)][1]


def _feed(h, v):
    h.update(type(v).__name__.encode())
    if v is None or isinstance(v, (bool, int, float, str, bytes, np.generic, range)):
        h.update(repr(v).encode())
    elif isinstance(v, (tuple, list, Vector)):
        h.update(str(len(v)).encode())
        for x in v: _feed(h, x)
    elif isinstance(v, Matrix):
        _feed(h, [tuple(r) for r in v])
    elif isinstance(v, np.ndarray):
        h.update(('%s%s' % (v.dtype, v.shape)).encode()); h.update(np.ascontiguousarray(v).tobytes())
    elif isinstance(v, dict):
        for k in sorted(v, key=repr):
            _feed(h, k); _feed(h, v[k])
    elif isinstance(v, (set, frozenset)):
        _feed(h, sorted(v, key=repr))
    elif isinstance(v, types.FunctionType):
        h.update(_function(v).encode())
    elif isinstance(v, types.MethodType):
        _feed(h, v.__self__); _feed(h, v.__func__)
    elif isinstance(v, np.random.Generator):
        _feed(h, v.bit_generator.state)
    elif isinstance(v, (types.ModuleType, types.BuiltinFunctionType, np.ufunc, type)):
        h.update(getattr(v, '__name__', '').encode())
    else:
        raise TypeError('clay_cache cannot key a %s: give it a case in _feed' % type(v).__name__)


def path(kind, name, key, ext):
    """Where `name`'s file with this key lives; its older keys are removed."""
    os.makedirs(DIR, exist_ok=True)
    out = os.path.join(DIR, '%s_%s_%s.%s' % (kind, name, key, ext))
    for old in glob.glob(os.path.join(DIR, '%s_%s_%s.%s' % (kind, glob.escape(name), '[0-9a-f]' * 16, ext))):
        if old != out: os.remove(old)
    return out


def hit(file): return not FRESH and os.path.exists(file)


def save_meshes(file, obs):
    """obs: [(slot, object)] as sculpt_slots returns them."""
    d = {'slots': np.array([s for s, _ in obs])}
    for i, (_, o) in enumerate(obs):
        me = o.data; n, f = len(me.vertices), len(me.polygons)
        co = np.empty(n * 3, np.float32); me.vertices.foreach_get('co', co)
        quads = np.empty(f * 4, np.int32); me.loops.foreach_get('vertex_index', quads)
        col = np.empty(n * 4, np.float32); me.color_attributes['Col'].data.foreach_get('color', col)
        dark = np.empty(n, np.float32); me.attributes['Dark'].data.foreach_get('value', dark)
        d.update({'co%d' % i: co, 'q%d' % i: quads, 'col%d' % i: col, 'dark%d' % i: dark, 'at%d' % i: np.array((o['foot'], o['low'], o['S']))})
    np.savez(file + '.tmp.npz', **d)
    os.replace(file + '.tmp.npz', file)   # a build cut off leaves no half file under the real name


def load_meshes(file):
    """[(slot, object)], as save_meshes got them."""
    out = []
    with np.load(file) as d:
        for i, slot in enumerate(d['slots']):
            slot = str(slot)
            me = bpy.data.meshes.new(slot); me.from_pydata(d['co%d' % i].reshape(-1, 3), [], d['q%d' % i].reshape(-1, 4)); me.update()
            me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', d['col%d' % i]); me.attributes.new('Dark', 'FLOAT', 'POINT').data.foreach_set('value', d['dark%d' % i])
            me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
            o = bpy.data.objects.new(slot, me); bpy.context.collection.objects.link(o)
            o['foot'], o['low'], o['S'] = d['at%d' % i].tolist()
            out.append((slot, o))
    return out


def save_baked(file, obs):
    """A baked map's objects, with their material and images."""
    bpy.data.libraries.write(file + '.tmp', set(obs), compress=False)
    os.replace(file + '.tmp', file)


def load_baked(file):
    with bpy.data.libraries.load(file) as (src, dst):
        dst.objects = list(src.objects)
    for o in dst.objects:
        bpy.context.collection.objects.link(o)
    return dst.objects


def check():
    """build_cabin_clay.py --check-cache: the key moves when a piece does, and only then."""
    global _probe
    def make(w, k=1.0):
        return lambda x: x * w + k
    assert digest(make(2)) == digest(make(2))
    assert digest(make(2)) != digest(make(3))
    assert digest(make(2)) != digest(make(2, 2.0))
    _probe = 1.0
    f = lambda x: x + _probe
    a = digest(f); _probe = 2.0; _memo.clear()
    assert digest(f) != a
    print('CACHE KEY OK')
