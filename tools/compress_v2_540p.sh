#!/bin/bash
set -u
cd /workspace/projects/hey_loser
mkdir -p assets_v2/src/v2_enc
for id in sittungba ramjwi geobukking cheezepang capybaratte penguin dabi_fly nyangmurabi_issen_v2; do
  in=assets_v2/cutscene_$id.mp4
  out=assets_v2/cutscene_${id}_540p.mp4
  [ "$id" = "dabi_fly" ] && out=assets_v2/cutscene_dabi_fly_540p.mp4
  for br in 1150 1000 850; do
    pl=assets_v2/src/v2_enc/pass_$id
    common=(ffmpeg -y -v error -i "$in" -vf "scale=960:540:flags=lanczos,fps=24" -c:v libx264 -preset slow -b:v ${br}k -maxrate $((br*5/3))k -bufsize $((br*2))k -pix_fmt yuv420p -profile:v main -level 3.1 -passlogfile "$pl")
    "${common[@]}" -pass 1 -an -f mp4 /dev/null
    "${common[@]}" -pass 2 -movflags +faststart -c:a aac -b:a 96k -ar 44100 -ac 2 -t 3.0 "$out"
    rm -f ${pl}*
    sz=$(stat -c %s "$out")
    if [ "$sz" -lt 563200 ]; then break; fi
  done
  echo "$id -> $out $((sz/1024))KB br=${br}k"
done
