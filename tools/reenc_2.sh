#!/bin/bash
cd /workspace/projects/hey_loser
enc() {
  id=$1; br=$2; in=$3; out=$4; pl=assets_v2/src/v2_enc/pass_$id
  common=(ffmpeg -y -v error -i "$in" -vf "scale=960:540:flags=lanczos,fps=24" -c:v libx264 -preset slow -b:v ${br}k -maxrate $((br*5/3))k -bufsize $((br*2))k -pix_fmt yuv420p -profile:v main -level 3.1 -passlogfile "$pl")
  "${common[@]}" -pass 1 -an -f mp4 /dev/null
  "${common[@]}" -pass 2 -movflags +faststart -c:a aac -b:a 96k -ar 44100 -ac 2 -t 3.0 "$out"
  rm -f ${pl}*
  echo "$id $(stat -c %s $out) bytes"
}
enc dabi_fly 590 assets_v2/cutscene_dabi_fly.mp4 assets_v2/cutscene_dabi_fly_540p.mp4
enc nyangmurabi_issen_v2 1060 assets_v2/cutscene_nyangmurabi_issen_v2.mp4 assets_v2/cutscene_nyangmurabi_issen_v2_540p.mp4
for f in assets_v2/cutscene_*_540p.mp4; do echo "$(basename $f) $(stat -c %s $f) $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate,nb_frames -show_entries format=duration -of csv=p=0 $f | tr '\n' ' ')"; done
