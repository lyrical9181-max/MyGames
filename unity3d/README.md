# 헤이루저 (Hey Loser) — Unity 3D 스타터

「헤이루저」를 **진짜 3D 경기장 + TV 중계 카메라 + 5채널 방송 오디오**로 즐기는 Unity 프로젝트 뼈대입니다.
설치·실행 방법은 **[UNITY_SETUP_GUIDE.md](UNITY_SETUP_GUIDE.md)** 를 따라 하세요 (PC 10분).

## 한눈에

- **엔진**: Unity 2022.3 LTS (또는 Unity 6) · 빌트인 렌더 파이프라인 · 외부 패키지/polyglot 의존성 없음
- **씬 조립**: 상단 메뉴 `HeyLoser → Setup 3D Race Scene` 한 번 → `▶ Play`
- **레이스 규칙**: 최종 순위는 Fisher–Yates 무편향 셔플로 먼저 확정(8명 우승/꼴찌 각 12.5%) → 필살기·단점은 그 위에서 확률 발동
- **필살기**: 발동 즉시 폭풍 가속 **2.8~4.0x** → 실제로 **라이벌 2~4명 추월**(87.7%) + 트레일/먼지 3배/카메라 줌·셰이크
- **사운드**: `CommentarySource` · `CutsceneSource` · `HoofStepLoop` · `CrowdCheerLoop` · `SfxSource` — 독립 5채널(컷신 중 해설 절대 안 끊김)
- **경기장**: 잔디 트랙 8레인 + 흙 트랙 + 가드레일/거리 마커 + 출발 게이트 + FINISH 아치 + 5단 관중석 + 관중 ~1,700명(인스턴싱 점프) + 플래시 + 깃발 + 전광판 + 구름/조명
- **카메라**: 선두 1~3위 그룹만 크게 추적 → 필살기 선수에게 휩팬·줌 → 결승선 150m 전 포토피니시+슬로모션

## ☁️ PC 없이 GitHub Actions 로 Android APK 만들기

이 폴더(`unity3d/`)는 **`lyrical9181-max/MyGames`** 저장소에 그대로 들어 있습니다.
`GameCI unity-builder@v4` 워크플로가 **Unity 2022.3.47f1** 로 Android `.apk` 를 대신 빌드해 줍니다.

1. 저장소 → **Settings → Secrets and variables → Actions** 에 `UNITY_LICENSE` · `UNITY_EMAIL` · `UNITY_PASSWORD` 3개 시크릿 등록
2. 저장소 → **Actions → Unity 3D Android APK 빌드 → Run workflow**
3. 끝나면 실행 결과 아래 **Artifacts** 에서 `hey_loser_3d-apk` 다운로드 → `hey_loser_3d.apk` 설치

- 빌드 스크립트: `Assets/HeyLoser/Editor/HeyLoserBuildCLI.cs` (`HeyLoser.Editor.HeyLoserBuildCLI.BuildAndroid`)
  - 레이스 씬(`Assets/Scenes/HeyLoserRace.unity`) 자동 생성·저장 + Build Settings 등록 → Android 전환 → `build/Android/hey_loser_3d.apk` 빌드
  - 씬 조립은 `HeyLoserSceneSetup.SetupSceneInternal()` (대화상자 없는 버전)을 그대로 재사용
- 라이선스 `.alf` 파일 받기용 워크플로: `.github/workflows/unity-get-license.yml` (`game-ci/unity-request-activation-file@v2.1.0`)
- `.apk` 결과물은 `unity3d/build/Android/hey_loser_3d.apk` 한 개이며, Artifact 로 업로드됩니다.

## 검증 요약 (10,000판)

| 항목 | 결과 |
|---|---|
| 우승률 | 12.29% ~ 12.85% (기대 12.50%, 최대 편차 0.35%p) |
| 꼴찌율 | 전원 12.50% |
| 최종 순위 = 확정 순위 | 10,000판 모두 일치 |
| 필살기 2~4명 추월 | 87.7% (5명+ 10.5% · 1명↓ 1.6%) |
| 평균 순위 상승 | 2.97계단 |
| 가속 배율 | 2.8x ~ 4.0x |

재현: `python3 tools/verify_fairness.py --races 10000`
C# 컴파일 검사 + C#↔파이썬 동치성 검사: `bash tools/compile_check/run_compile_check.sh`

## 에셋 출처

- 캐릭터 8종: `Assets/HeyLoser/Art/Characters/{id}.png` (기존 완성 원본) + `{id}_cutout.png` (rembg u2netp 누끼)
- 필살기 컷신 8종: `Assets/StreamingAssets/Cutscenes/{id}.mp4` (기존 540p · `nyangmurabi` = 벽력일섬 **v2**)
- 중계 해설 11종: `Assets/HeyLoser/Audio/Commentary/*.mp3` (기존 폭주 캐스터 + 무덤덤 해설)
- SFX 5종: `Assets/HeyLoser/Audio/SFX/*.wav` — `tools/make_sfx.py` 로 절차 합성 (hoof_loop, crowd_loop, start_bell, ult_boom, finish_fanfare)

> 실제 Unity 에디터에서의 Play/빌드 검증은 이 환경에서 하지 못했습니다. Roslyn 정적 컴파일 + 시뮬레이터 동치성 + Monte Carlo 로 로직을 검증했고, 첫 실행 시 Console 메시지를 알려주시면 바로 대응합니다.
