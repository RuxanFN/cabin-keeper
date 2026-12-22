# Re-run stage3 on every model's stage2 output (work/<key>_lo.blend) and copy the result in: for a stage3 change, no rebake.
#   bash restage3.sh [key ...]
B=${BLENDER:-"$LOCALAPPDATA/Programs/blender-5.3.0-windows-x64/blender.exe"}
W=$(cygpath -w "$PWD/work" 2>/dev/null || echo "$PWD/work")
only="$*"
while IFS=$'\t' read -r t k o; do
  [[ "$t" == \#* || -z "$k" || "$k" == yeti ]] && continue
  [[ -n "$only" && " $only " != *" $k "* ]] && continue
  [[ -z "$o" ]] && o='{}'
  if "$B" -b --factory-startup --python stage3.py -- "$W/${k}_lo.blend" "$W/$k.glb" "$o" > "work/s3_$k.txt" 2>&1; then
    cp "work/$k.glb" ../../assets/models/tripo/ && echo "s3 $k $(grep -E 'arm angle' "work/s3_$k.txt")"
  else
    echo "S3 FAIL $k (work/s3_$k.txt)"
  fi
done < <(tr -d '\r' < models.tsv)
bash vram.sh
