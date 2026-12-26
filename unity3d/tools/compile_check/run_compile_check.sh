#!/usr/bin/env bash
# =====================================================================================================
#  헤이루저 Unity C# 스크립트 정적 컴파일 검사 (실제 Unity 대신 Microsoft Roslyn csc + UnityEngine 스텁)
# -----------------------------------------------------------------------------------------------------
#  · Assets/HeyLoser/Scripts/*.cs + Assets/HeyLoser/Editor/*.cs 를 UNITY_EDITOR 정의와 함께 컴파일해
#    문법 오류 · 타입 오류 · 누락 멤버를 잡는다. (Unity 에디터 자체는 아님 — API 시그니처는 스텁 기준)
#  · 추가로 simcheck: RacerData.cs + RaceEngine.cs 를 실행해 C# 시뮬레이터 결과를 JSON 으로 뽑는다
#    (tools/verify_fairness.py 의 파이썬 레퍼런스와 200판 완전 일치 확인용).
#
#  사용법:  bash tools/compile_check/run_compile_check.sh  [/path/to/dotnet]
#  필요:    .NET 8 SDK (dotnet) — 없으면 DOTNET_ROOT 환경변수 또는 기본 경로 /workspace/.local/dotnet 사용
# =====================================================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
DOTNET_DIR="${DOTNET_DIR:-/workspace/.local/dotnet}"
DOTNET="$DOTNET_DIR/dotnet"
if [ ! -x "$DOTNET" ]; then
  DOTNET="$(command -v dotnet || true)"
fi
if [ -z "$DOTNET" ] || [ ! -x "$DOTNET" ]; then
  echo "dotnet 을 찾을 수 없습니다. DOTNET_DIR 을 지정하세요."; exit 2
fi
SDK_DIR="$(ls -d "$DOTNET_DIR"/sdk/* 2>/dev/null | sort -V | tail -1)"
CSC="$SDK_DIR/Roslyn/bincore/csc.dll"
FW_DIR="$(ls -d "$DOTNET_DIR"/shared/Microsoft.NETCore.App/* 2>/dev/null | sort -V | tail -1)"
if [ ! -f "$CSC" ]; then echo "csc.dll 없음: $CSC"; exit 2; fi

export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1 DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
export TMPDIR="${TMPDIR:-/workspace/.cache/tmp}"; mkdir -p "$TMPDIR"
OUT="$HERE/out"; mkdir -p "$OUT"

REFS="$OUT/refs.rsp"
: > "$REFS"
for d in "$FW_DIR"/*.dll; do echo "-r:$d" >> "$REFS"; done

echo "== 1) Unity 스크립트 컴파일 검사 (UNITY_EDITOR) =="
"$DOTNET" "$CSC" -nologo -target:library -define:UNITY_EDITOR -out:"$OUT/HeyLoserScripts.dll" \
  -nowarn:CS0169,CS0414,CS0649,CS0067,CS0219,CS0108,CS0114 \
  @"$REFS" \
  "$HERE/UnityStubs.cs" "$HERE/UnityEditorStubs.cs" \
  "$ROOT"/Assets/HeyLoser/Scripts/*.cs "$ROOT"/Assets/HeyLoser/Editor/*.cs 2>&1 | tee "$OUT/compile.log" | tail -40
if grep -q "error CS" "$OUT/compile.log"; then echo "컴파일 실패"; exit 1; fi
echo "컴파일 성공: $(grep -c 'warning CS' "$OUT/compile.log") warnings"

echo "== 2) 시뮬레이터 실행 검사 (RacerData.cs + RaceEngine.cs) =="
"$DOTNET" "$CSC" -nologo -target:exe -out:"$HERE/simcheck/SimCheck.dll" \
  -nowarn:CS0169,CS0414,CS0649,CS0067 \
  @"$REFS" \
  "$HERE/simcheck/UnityMiniStubs.cs" "$HERE/simcheck/Program.cs" \
  "$ROOT/Assets/HeyLoser/Scripts/RacerData.cs" "$ROOT/Assets/HeyLoser/Scripts/RaceEngine.cs" 2>&1 | tail -10
"$DOTNET" "$HERE/simcheck/SimCheck.dll" 1 3 | head -c 400; echo
echo "완료: $OUT/HeyLoserScripts.dll"
