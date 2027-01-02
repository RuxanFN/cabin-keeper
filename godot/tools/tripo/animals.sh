# Sculpts every animal (or those named) into assets/models/animals: bash tools/tripo/animals.sh [deer fox ...], from godot/. BLENDER: Blender 5.3's program file.
cd "$(dirname "$0")"; mkdir -p ../../assets/models/animals
printf '%s\n' ${@:-deer fox moose reindeer polarbear dog hare bird bullfinch pigeon crow pup_gold pup_brown pup_spot bun_white bun_tan bun_grey kit_ginger kit_grey kit_cream budgie_green budgie_white macaw fish huskygrey huskyblack huskyred huskywhite} | xargs -P 4 -I{} sh -c '"$BLENDER" -b --factory-startup --python animals.py -- {} ../../assets/models/animals/{}.glb .004 2>&1 | grep -E "^built|Error|line [0-9]+"'
bash vram.sh
