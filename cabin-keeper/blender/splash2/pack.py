"""python pack.py: packs frames/f0001-f0121.png as JPEGs for godot/scripts/boot.gd ("KCSP", how many, their sizes, the JPEGs)."""
import io, os, struct
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + '/../../../godot/assets/splash/globe.bin'
def jpg(i): b = io.BytesIO(); Image.open(HERE + '/frames/f%04d.png' % i).convert('RGB').save(b, 'JPEG', quality=93, subsampling=0, optimize=True); return b.getvalue()
with ThreadPoolExecutor(8) as ex: J = list(ex.map(jpg, range(1, 122)))
open(OUT, 'wb').write(b'KCSP' + struct.pack('<I', len(J)) + struct.pack('<%dI' % len(J), *map(len, J)) + b''.join(J)); print(len(J), 'frames', round(os.path.getsize(OUT) / 1e6, 1), 'MB')
