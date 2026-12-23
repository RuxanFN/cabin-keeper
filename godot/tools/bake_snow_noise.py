"""Bakes assets/snow_noise.png: the random numbers behind shaders/snow.gdshader's noise, one per grid cell (0-255 each way, wrapping).
Same hash the shader used to work out per pixel. Run: python tools/bake_snow_noise.py (from godot/). Needs Pillow and numpy."""
import numpy as np
from PIL import Image

i = np.arange(256)
i = np.where(i < 128, i, i - 256).astype(np.float64)   # cells -128..127: round the inn the pattern is the old one
x, y = np.meshgrid(i, i)
q = np.stack([x, y, x]) * 0.1031 % 1.0
q = q + (q * (q[[1, 2, 0]] + 33.33)).sum(0)   # q += dot(q, q.yzx + 33.33)
v = (q[0] + q[1]) * q[2] % 1.0
assert 0.45 < v.mean() < 0.55 and v.std() > 0.25
Image.fromarray((v * 255.0 + 0.5).astype(np.uint8), "L").save("assets/snow_noise.png")
