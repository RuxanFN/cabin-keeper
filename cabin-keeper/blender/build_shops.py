"""
Rebuilds the town's shops, three at once, at low priority (Kevin, 2026-12-30: "make it as fast as possible"):

    python build_shops.py [music bait gems ...] [--out dir] [--import]      no names: all 19

A shop's parts and maps that have not changed come from last time (clay_cache.py): about 15 s for a new sign, 1 to 2 minutes for a new
shape. `--import` then brings them into Godot with their maps compressed (tripo/vram.sh).
"""
import argparse, os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__)); BLENDER = os.environ.get('BLENDER', r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe')
BASH = next((b for b in (r'C:\Program Files\Git\bin\bash.exe',) if os.path.exists(b)), 'bash')   # plain `bash` can be Windows' own Linux one
SHOPS = {k: (f'build_{k}.py',) for k in 'bakery cafe diner burger pizza icecream grocery hardware clothing records music pets arcade cinema gas'.split()}
SHOPS |= {'syrup': ('build_syrup.py', 'mill'), 'bait': ('build_village.py', 'bait'), 'smoke': ('build_village.py', 'smoke'), 'gems': ('build_mine.py', 'shop')}


def build(k, out):
    t = time.time(); f, *a = SHOPS[k]
    r = subprocess.run([BLENDER, '-b', '--factory-startup', '--python-exit-code', '1', '--python', os.path.join(HERE, f), '--', *a, *(['--out', out] if out else [])], cwd=HERE, capture_output=True, text=True, encoding='utf8', errors='replace', creationflags=getattr(subprocess, 'BELOW_NORMAL_PRIORITY_CLASS', 0))
    ok = r.returncode == 0 and ' OK' in r.stdout and 'Traceback' not in r.stdout + r.stderr
    print(f'{k:10s} {"ok" if ok else "FAILED"} {time.time() - t:.0f} s', flush=True)
    if not ok: print((r.stdout + r.stderr)[-1500:], flush=True)
    return ok


if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('shops', nargs='*'); p.add_argument('--out'); p.add_argument('--import', dest='imp', action='store_true'); q = p.parse_args()
    if bad := set(q.shops) - set(SHOPS): p.error(f'no shop called {", ".join(sorted(bad))}; there are {", ".join(SHOPS)}')
    t = time.time(); out = os.path.abspath(q.out) if q.out else None
    if out: os.makedirs(out, exist_ok=True)
    with ThreadPoolExecutor(3) as ex: done = list(ex.map(lambda k: build(k, out), q.shops or SHOPS))   # clay_kit.py's CPU counts on three
    import clay_cache; clay_cache.prune()
    print(f'{sum(done)} of {len(done)} built in {time.time() - t:.0f} s')
    if not all(done): sys.exit(1)
    if q.imp: sys.exit(subprocess.run([BASH, '../../godot/tools/tripo/vram.sh'], cwd=HERE).returncode)
