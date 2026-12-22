# Rebuild every model in models.tsv from its Tripo download (bakes Tripo's 2k maps onto a 60k-triangle body; see stage2.py).
#   bash rebuild_all.sh <downloads folder> [key ...]   (two at a time; the yeti is left out, see README)
set -e
D=$1; shift; only="$*"
B=${BLENDER:-"$LOCALAPPDATA/Programs/blender-5.3.0-windows-x64/blender.exe"}
mkdir -p work; touch work/.gdignore; W=$(cygpath -w "$PWD/work" 2>/dev/null || echo "$PWD/work")
one() {
  local t=$1 k=$2 o=${3:-{\}}
  "$B" -b --factory-startup --python stage1.py -- "$(cygpath -w "$D/$t.glb")" "$W/${k}_h.blend" 1000000 > work/log_$k.txt 2>&1
  "$B" -b --factory-startup --python stage2.py -- "$W/${k}_h.blend" "$W/${k}_lo.blend" "$o" >> work/log_$k.txt 2>&1
  "$B" -b --factory-startup --python stage3.py -- "$W/${k}_lo.blend" "$W/$k.glb" "$o" >> work/log_$k.txt 2>&1
  cp "work/$k.glb" ../../assets/models/tripo/ && echo "built $k" || echo "FAILED $k (work/log_$k.txt)"
}
n=0
while IFS=$'\t' read -r t k o; do
  k=${k%$'\r'}; o=${o%$'\r'}   # models.tsv may have Windows line ends
  [[ "$t" == \#* || -z "$k" || "$k" == yeti ]] && continue
  [[ -n "$only" && " $only " != *" $k "* ]] && continue
  one "$t" "$k" "$o" &
  n=$((n+1)); (( n % 2 == 0 )) && wait
done < models.tsv
wait
bash vram.sh
