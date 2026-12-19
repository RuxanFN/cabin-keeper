# Tripo GLB export -> assets/models/tripo/<key>.glb (see godot/README.md, "Tripo people").
#   bash conv.sh <key> "<downloaded>.glb" ['{"turn": 180}']
# Run from this folder. Blender 5.3: $BLENDER, else the usual portable path. Work files go to ./work (gitignored).
set -e
k=$1; src=$2; opt=${3:-{\}}
B=${BLENDER:-"$LOCALAPPDATA/Programs/blender-5.3.0-windows-x64/blender.exe"}
mkdir -p work; touch work/.gdignore; W=$(cygpath -w "$PWD/work" 2>/dev/null || echo "$PWD/work")
"$B" -b --factory-startup --python stage1.py -- "$src" "$W/$k.blend" 1000000 | grep -E "^faces|rror:" || true
"$B" -b --factory-startup --python stage2.py -- "$W/$k.blend" "$W/${k}_lo.blend" "$opt" | grep -E "lo faces|baked|rror:" || true
"$B" -b --factory-startup --python stage3.py -- "$W/${k}_lo.blend" "$W/$k.glb" "$opt" | grep -E "^H |angle|rror|Traceback" || true
"$B" -b --factory-startup --python render.py -- "$W/${k}_rig.blend" "$W/r_$k" | grep -E "rror:" || true
python -c "
from PIL import Image
ims=[Image.open('work/r_${k}_%d.png'%i) for i in range(4)]
s=Image.new('RGB',(1600,500));[s.paste(im,(i*400,0)) for i,im in enumerate(ims)];s.save('work/strip_${k}.png')" || true
cp "work/$k.glb" ../../assets/models/tripo/
echo "built assets/models/tripo/$k.glb; look at tools/tripo/work/strip_$k.png"
