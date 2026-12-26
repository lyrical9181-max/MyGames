#!/usr/bin/env bash
# 11개 중계 클립: speech -> rubberband(tempo=1.22,pitch=1.06,formant=shifted) -> 2-pass loudnorm I=-14 -> 64k mono mp3
set -u
cd /workspace
ROOT=projects/hey_loser/assets_v2
SCR=$ROOT/src/commentary_v2_scripts
RAW=$ROOT/src/commentary_v2_raw
OUT=$ROOT/commentary_v2
mkdir -p "$RAW" "$OUT"
chmod +x projects/hey_loser/tools/gen_cutscene.sh 2>/dev/null
for name in opening dabi_ult dabi_pen nyangmurabi_ult sittungba_ult ramjwi_ult geobukking_ult cheezepang_ult capybaratte_ult penguin_ult finish_loser; do
  raw="$RAW/$name.mp3"
  if [ ! -s "$raw" ]; then
    if [ "$name" = "dabi_pen" ]; then
      speech --file "$SCR/$name.txt" --speaker "캐스터=ko-kr-podcaster-9" --speaker "해설=ko-kr-storyteller-1" --out "$raw" > "$RAW/$name.json" 2>&1
    else
      speech --file "$SCR/$name.txt" --voice ko-kr-podcaster-9 --out "$raw" > "$RAW/$name.json" 2>&1
    fi
  fi
  if [ ! -s "$raw" ]; then echo "SPEECH FAILED $name: $(cat "$RAW/$name.json" 2>/dev/null | head -c 300)"; continue; fi
  # pass 1: measure loudness after rubberband
  ln=$(ffmpeg -hide_banner -nostats -i "$raw" -af "rubberband=tempo=1.22:pitch=1.06:formant=shifted,loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json" -f null - 2>&1 | python3 -c '
import sys,re,json
s=sys.stdin.read(); m=re.search(r"\{\s*\"input_i\".*?\}", s, re.S)
d=json.loads(m.group(0)) if m else {}
print("%s:%s:%s:%s"%(d.get("input_i","-18"),d.get("input_tp","-2"),d.get("input_lra","7"),d.get("input_thresh","-28")))')
  I=${ln%%:*}; rest=${ln#*:}; TP=${rest%%:*}; rest=${rest#*:}; LRA=${rest%%:*}; THR=${rest#*:}
  ffmpeg -y -v error -i "$raw" -af "rubberband=tempo=1.22:pitch=1.06:formant=shifted,loudnorm=I=-14:TP=-1.5:LRA=11:measured_I=$I:measured_TP=$TP:measured_LRA=$LRA:measured_thresh=$THR:offset=0:linear=true,aresample=44100" -ac 1 -ar 44100 -c:a libmp3lame -b:a 64k "$OUT/$name.mp3"
  dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/$name.mp3")
  sz=$(stat -c %s "$OUT/$name.mp3")
  echo "$name dur=$dur size=$sz (loud I=$I)"
done
