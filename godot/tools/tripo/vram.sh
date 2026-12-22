# Imports new or rebuilt models with their maps compressed in video memory (godot/README.md, "Texture memory"): bash vram.sh
# conv.sh, rebuild_all.sh, restage3.sh and animals.sh end with it; run it again after tripo_lids.tscn has painted a new face.
# Two imports, since Godot only unpacks a new model's maps when they have no settings file yet.
set -e
cd "$(dirname "$0")/../.."
command -v godot_console >/dev/null || { echo "godot_console is not on the PATH"; exit 1; }
imp() { godot_console --headless --path . --import 2>&1 | grep "ERROR" || true; }
imp
n=0
for f in assets/models/tripo/*_{BodyTex,BodyRM,WornTex,BodyNrm}.webp.import assets/models/tripo/*_facecol.png.import assets/models/animals/*_{Tex,Nrm}.webp.import; do
  grep -q '^compress/mode=2' "$f" && continue
  how=high_quality=true; [[ $f == *Nrm.* ]] && how=normal_map=1   # BC7; normals BC5. The _lids.png masks stay lossless
  sed -i -e 's|^compress/mode=.*|compress/mode=2|' -e "s|^compress/${how%=*}=.*|compress/$how|" "$f"
  n=$((n+1))
done
if [ $n -gt 0 ]; then imp; fi
echo "$n maps newly compressed"
