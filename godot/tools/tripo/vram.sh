# Imports new or rebuilt models with their maps compressed in video memory (godot/README.md, "Texture memory"): bash vram.sh
# conv.sh and animals.sh end with it; run it again after tripo_lids.tscn has painted a new face,
# or after a new or rebuilt .glb in assets/models.
# Two imports, since Godot only unpacks a new model's maps when they have no settings file yet.
set -e
cd "$(dirname "$0")/../.."
command -v godot_console >/dev/null || { echo "godot_console is not on the PATH"; exit 1; }
imp() { godot_console --headless --path . --import 2>&1 | grep "ERROR" || true; }
imp
shopt -s nullglob
# The gitignored maps of the 1.0 models (sync_assets.mjs, 5 MB in all) and people's _lids.png masks stay lossless.
all=(assets/models/tripo/*_{BodyTex,BodyRM,WornTex,BodyNrm}.webp.import assets/models/tripo/*_facecol.png.import assets/models/animals/*_{Tex,Nrm}.webp.import)
for f in assets/models/*.{webp,png,jpg}.import; do
  [[ ${f##*/} == @(items|cabin|decor|extras|furniture)_* || ! -e ${f%.import} ]] || all+=("$f")
done
mapfile -t todo < <(grep -L '^compress/mode=2' "${all[@]}")
nrm=() col=()
for f in "${todo[@]}"; do
  if [[ ${f##*/} =~ (Nrm|Normal|_normal)\. ]]; then nrm+=("$f"); else col+=("$f"); fi
done
if [ ${#nrm[@]} -gt 0 ]; then sed -i -e 's|^compress/mode=.*|compress/mode=2|' -e 's|^compress/normal_map=.*|compress/normal_map=1|' "${nrm[@]}"; fi   # BC5
if [ ${#col[@]} -gt 0 ]; then sed -i -e 's|^compress/mode=.*|compress/mode=2|' -e 's|^compress/high_quality=.*|compress/high_quality=true|' "${col[@]}"; fi   # BC7
if [ ${#todo[@]} -gt 0 ]; then sed -i 's|^process/size_limit=0|process/size_limit=4096|' "${todo[@]}"; imp; fi   # no map over 4096; a smaller one stays as it is
echo "${#todo[@]} maps newly compressed"
