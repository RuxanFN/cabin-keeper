"""python godot_screen.py <the engine's own boot logo, a PNG out of the Godot 4.7.2 exe> <out.png>
The first screen: the official Godot logo, unchanged, on the night colour the splash fades up from (boot.gd NIGHT). Godot draws it
itself (project.godot boot_splash) and splash.gd carries on with it."""
import sys
from PIL import Image
pic = Image.new('RGB', (1920, 1080), (11, 16, 32))
lg = Image.open(sys.argv[1]).convert('RGBA')
lg = lg.crop(lg.getbbox())
lg = lg.resize((round(lg.width * 1.5), round(lg.height * 1.5)), Image.LANCZOS)
pic.paste(lg, ((1920 - lg.width) // 2, (1080 - lg.height) // 2), lg)
pic.save(sys.argv[2])
print(lg.size)
