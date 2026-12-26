#!/bin/bash
id=$1
cd /workspace/projects/hey_loser
mkdir -p assets_v2/src/v2_check
for t in 0.05 0.45 0.85 1.25 1.65 2.05 2.45 2.85; do ffmpeg -y -v error -ss $t -i assets_v2/cutscene_$id.mp4 -frames:v 1 -q:v 3 assets_v2/src/v2_check/${id}_$t.jpg; done
python3 - "$id" <<'PY'
import sys
from PIL import Image
id=sys.argv[1]
ts=['0.05','0.45','0.85','1.25','1.65','2.05','2.45','2.85']
W,H=480,270
sh=Image.new('RGB',(W*4,H*2))
for i,t in enumerate(ts):
    im=Image.open(f'assets_v2/src/v2_check/{id}_{t}.jpg').convert('RGB').resize((W,H))
    sh.paste(im,((i%4)*W,(i//4)*H))
sh.save(f'assets_v2/src/v2_check/{id}_sheet.jpg',quality=82)
PY
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,duration -show_entries format=duration,size -of default=nw=1 assets_v2/cutscene_$id.mp4 | tr '\n' ' '; echo
