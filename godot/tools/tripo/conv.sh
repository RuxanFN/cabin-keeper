# Tripo GLB export -> assets/models/tripo/<key>.glb (see godot/README.md, "Tripo people").
#   bash conv.sh <key> "<downloaded>.glb" ['{"turn": 180}']
#   bash conv.sh <key> --sculpt [options]      someone sculpted by sculpt_<key>.py instead of a Tripo download
# Run from this folder. Blender 5.3: $BLENDER, else the usual portable path. Work files go to ./work (gitignored).
set -e
k=$1; src=$2; opt=${3:-{\}}
if [ "$src" = --sculpt ] && [ -z "$3" ]; then opt='{"neck": 0.075, "face": 3000}'; fi   # their collars and bow ties sit high: the head's blend starts above them
if [ "$src" = --sculpt ] && [ -z "$3" ] && [[ $k == grand* ]]; then opt='{"neck": 0.075, "face": 3000, "tris": 40000, "hip": 0.53333, "knee": 0.53125}'; fi   # the keepers: hips and knees at the heights the car, the benches and the prints use (KeeperBody)
if [ "$k$src$3" = yeti--sculpt ]; then opt='{"shoulder_h": 1.4, "splay": -0.3}'; fi   # taller than everyone, his thick arms held out
if [[ $k == grand*_* ]]; then export HAT=${k#*_}; fi   # a keeper in another hat (keeper_kit.py hat)
f=sculpt_${k%%_*}.py; if [ "$src" = --sculpt ] && [ ! -f $f ] && [[ $k != crowd* ]]; then f=sculpt_guests.py; [ -z "$3" ] && opt='{"neck": 0.075, "face": 3000, "h": 1.0}'; fi   # the guests and visitors that were Tripo's
if [ "$src" = --sculpt ] && [ ! -f $f ]; then f=sculpt_crowd.py; [ -z "$3" ] && opt='{"neck": 0.075, "face": 2500, "tris": 26000, "res": 1024}'; fi   # crowd<n>
B=${BLENDER:-"$LOCALAPPDATA/Programs/blender-5.3.0-windows-x64/blender.exe"}
mkdir -p work; touch work/.gdignore; W=$(cygpath -w "$PWD/work" 2>/dev/null || echo "$PWD/work")
if [ "$src" = --sculpt ]; then "$B" -b --factory-startup --python $f -- "$W/$k.blend" | grep -E "^sculpted|rror:"; else
"$B" -b --factory-startup --python stage1.py -- "$src" "$W/$k.blend" 1000000 | grep -E "^faces|rror:" || true; fi
"$B" -b --factory-startup --python stage2.py -- "$W/$k.blend" "$W/${k}_lo.blend" "$opt" | grep -E "lo faces|baked|rror:" || true
"$B" -b --factory-startup --python stage3.py -- "$W/${k}_lo.blend" "$W/$k.glb" "$opt" | grep -E "^H |angle|rror|Traceback" || true
"$B" -b --factory-startup --python render.py -- "$W/${k}_rig.blend" "$W/r_$k" | grep -E "rror:" || true
python -c "
from PIL import Image
ims=[Image.open('work/r_${k}_%d.png'%i) for i in range(4)]
s=Image.new('RGB',(1600,500));[s.paste(im,(i*400,0)) for i,im in enumerate(ims)];s.save('work/strip_${k}.png')" || true
cp "work/$k.glb" ../../assets/models/tripo/
bash vram.sh
echo "built assets/models/tripo/$k.glb; look at tools/tripo/work/strip_$k.png"
