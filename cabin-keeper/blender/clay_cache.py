"""
Finished parts, kept between builds (Kevin, 2026-12-30: "speed it up"): a piece whose code and numbers are the same as last time is not
sculpted or thinned again (clay_kit.py sculpt, bake). Kept in the repo's .git folder, so every worktree shares it and none of it is
committed; the oldest go when it passes LIMIT. A piece it cannot read for certain is simply made again. CLAY_CACHE=0 turns it off.
"""
import hashlib, os, subprocess, sys, types
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); LIMIT = 4 << 30
SKIP = {'SCULPTED', '_words'}   # clay_kit's own running lists: what a part takes from them it already holds


class Unsure(Exception): pass


def key(*what):
    """A name for these values, functions and all they lean on; None when something in them cannot be read."""
    H = hashlib.blake2b(repr((sys.version, np.__version__, getattr(sys.modules.get('bpy'), 'app', None) and sys.modules['bpy'].app.version)).encode(), digest_size=20); seen = {}
    def put(tag, b=b''): b = b if isinstance(b, bytes) else str(b).encode(); H.update(f'{tag}:{len(b)}:'.encode() + b)
    def code(c, G):
        put('code', c.co_code); put('vars', repr((c.co_varnames, c.co_freevars, c.co_cellvars, c.co_names, c.co_flags)))
        for k in c.co_consts: code(k, G) if isinstance(k, types.CodeType) else walk(k)
        for n in c.co_names:
            if n in G and n not in SKIP: put('g', n); walk(G[n])
    def walk(v):
        if v is None or isinstance(v, (bool, int, float, complex, str, bytes, np.generic)): return put(type(v).__name__, repr(v))
        if v is Ellipsis or isinstance(v, (range, slice, np.dtype)): return put('r', repr(v))
        if id(v) in seen: return put('again', seen[id(v)][0])
        seen[id(v)] = (len(seen), v)   # (held, so no other thing gets its id)
        if isinstance(v, np.ndarray):
            if v.dtype == object: raise Unsure('object array')
            return put('array', repr((v.shape, v.dtype.str)) + hashlib.blake2b(np.ascontiguousarray(v)).hexdigest())
        if isinstance(v, (tuple, list)): put(type(v).__name__, len(v)); return [walk(q) for q in v]
        if isinstance(v, (set, frozenset)): return put('set', repr(sorted(map(repr, v))))
        if isinstance(v, dict): put('dict', len(v)); return [(walk(a), walk(b)) for a, b in v.items()]
        if isinstance(v, types.FunctionType):
            put('def'); code(v.__code__, v.__globals__); walk(v.__defaults__); walk(v.__kwdefaults__); return [walk(q.cell_contents) for q in v.__closure__ or ()]
        if isinstance(v, types.MethodType): put('method'); walk(v.__func__); return walk(v.__self__)
        if isinstance(v, (types.BuiltinFunctionType, np.ufunc)): put('builtin', getattr(v, '__qualname__', v.__name__)); return walk(v.__self__) if not isinstance(getattr(v, '__self__', None), (types.ModuleType, type(None), type)) else None
        if isinstance(v, types.ModuleType):
            f = getattr(v, '__file__', None) or ''; put('module', v.__name__); return put('src', open(f, 'rb').read()) if os.path.dirname(os.path.abspath(f)) == HERE else None
        if isinstance(v, type):
            put('class', v.__qualname__)
            return [(put('m', n), walk(q)) for n, q in vars(v).items() if isinstance(q, types.FunctionType)] if getattr(sys.modules.get(v.__module__), '__file__', '') and os.path.dirname(os.path.abspath(sys.modules[v.__module__].__file__)) == HERE else None
        if type(v).__module__ == 'numpy' and callable(v): return put('np', getattr(v, '__name__', repr(type(v))))
        if isinstance(v, types.SimpleNamespace) or hasattr(v, '__dict__') and not type(v).__module__.startswith(('numpy', 'bpy', '_bpy', 'mathutils')): walk(type(v)); return walk(vars(v))
        raise Unsure(type(v).__name__)
    try: walk(what)
    except (Unsure, RecursionError, ValueError) as e: print('not kept:', repr(e)[:90], flush=True); return None
    return H.hexdigest()


def _dir():
    if os.environ.get('CLAY_CACHE') == '0': return None
    try: d = subprocess.run(['git', '-C', HERE, 'rev-parse', '--path-format=absolute', '--git-common-dir'], capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError): return None
    d = os.path.join(d, 'clay-cache'); os.makedirs(d, exist_ok=True); return d
DIR = _dir()


def load(k):
    if not (DIR and k): return None
    f = os.path.join(DIR, k + '.npz')
    try:
        with np.load(f) as z: out = {n: z[n] for n in z.files}
        os.utime(f); return out
    except Exception: return None   # not there, or cut off half way: made again


def save(k, **arrays):
    if not (DIR and k): return
    f = os.path.join(DIR, k + '.npz'); t = f'{f}.{os.getpid()}.tmp'
    try:
        with open(t, 'wb') as h: np.savez_compressed(h, **arrays)
        os.replace(t, f)
    except OSError as e: print('not kept:', e, flush=True); os.path.exists(t) and os.remove(t)


def prune():
    if not DIR: return
    old = sorted((os.stat(os.path.join(DIR, f)).st_mtime, os.stat(os.path.join(DIR, f)).st_size, f) for f in os.listdir(DIR) if f.endswith('.npz')); size = sum(q[1] for q in old)
    for _, s, f in old:
        if size <= LIMIT: break
        try: os.remove(os.path.join(DIR, f)); size -= s
        except OSError: pass   # another build is reading it


if __name__ == '__main__':   # python clay_cache.py: the check
    def part(r, c=(1, 2)): return lambda x: np.sin(x) * r + c[0]
    a = np.arange(6.)
    assert key(part(1), a) == key(part(1), a.copy())
    assert len({key(part(1), a), key(part(2), a), key(part(1, (3, 2)), a), key(part(1), a + 1), key(lambda x: np.cos(x), a)}) == 5
    assert key(object()) is None
    print('CACHE OK')
