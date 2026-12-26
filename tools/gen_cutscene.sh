#!/usr/bin/env bash
# usage: gen_cutscene.sh <id>   — frames/assets_v2/src/v2_frames/<id>_start.png -> assets_v2/cutscene_<id>.mp4
# Retries on rate_limited (waits the advised seconds + slack) until the shell call's own time budget runs out.
set -u
cd /workspace
ID="$1"
FRAME="projects/hey_loser/assets_v2/src/v2_frames/${ID}_start.png"
OUT="projects/hey_loser/assets_v2/cutscene_${ID}.mp4"
PROMPT_FILE="projects/hey_loser/tools/prompts_v2/${ID}.txt"
PROMPT="$(cat "$PROMPT_FILE")"
for i in $(seq 1 20); do
  res="$(videos "$PROMPT" --image "$FRAME" --duration 3 --aspect-ratio 16:9 --out "$OUT" 2>&1)"
  ok="$(printf '%s' "$res" | python3 -c 'import sys,json
s=sys.stdin.read()
try:
  d=json.loads(s[s.index("{"):s.rindex("}")+1]); print("ok" if d.get("ok") else d.get("code","err")+" "+str(d.get("data",{}).get("retry_after_seconds","")))
except Exception as e: print("parse_error")')"
  echo "attempt $i: $ok"
  if [ "$ok" = "ok" ]; then echo "SUCCESS $OUT"; exit 0; fi
  wait_s="$(printf '%s' "$ok" | awk '{print $2}')"
  [ -z "$wait_s" ] && wait_s=31
  sleep $((wait_s + 4))
done
echo "FAILED after retries"; exit 1
