# 🎮 헤이루저 Unity 3D 스타터 — PC 10분 세팅 가이드

> 진짜 3D 경기장 · 도쿄 경마장식 대형 관중석 · 선두 그룹만 크게 담는 TV 중계 카메라 ·
> 2~4명을 한 방에 제치는 필살기 폭풍 가속 · **컷신 중에도 절대 안 끊기는 5채널 방송 오디오** —
> 전부 들어 있는 Unity 프로젝트 뼈대입니다. 코드는 이미 다 써 있고, PC에서 할 일은 **설치 → 열기 → 메뉴 한 번 → Play** 뿐이에요.

---

## 0. 이번 버전에서 바뀐 것 (지적한 3가지 문제 → 해결)

| 지적한 문제 | 이번 Unity 3D 버전의 해결 |
|---|---|
| ❌ 흰 네모 박스 + 초록 엑셀 격자 | ✅ **진짜 3D 경기장**: 잔디결 줄무늬 8레인 트랙 + 흙 트랙 + 흰 가드레일 + 100~900m 거리 마커 + 8칸 출발 게이트 + 빨강/하양 결승 폴대 + 체크무늬 결승선 + FINISH 아치 + **5단 대형 관중석(관중 약 1,700명이 계속 점프!)** + 카메라 플래시 + 응원 깃발 + LIVE 전광판 + 뭉게구름/푸른 하늘 + 투광등/스포트라이트. 캐릭터는 **배경을 지운 누끼 PNG**(`*_cutout.png`)를 3D 빌보드로 세워 빌보드 위에 "박스"가 안 보입니다. |
| ❌ 필살기 컷신이 터졌는데 속도가 그대로 | ✅ 발동 즉시 **폭풍 가속 2.8~4.0배**(실제 속도)로 **라이벌 2~4명을 한 번에 추월**(10,000판 검증: 87.7%가 2~4명, 평균 3.0계단 순위 상승) + 흙먼지 3배 + 금빛/청록 잔상 트레일 + 카메라 줌인·셰이크. 최종 순위는 여전히 **Fisher–Yates 무편향 셔플로 8명 우승·꼴찌 모두 정확히 12.5%** |
| ❌ 컷신이 나오면 해설이 끊김 | ✅ **5채널 독립 AudioSource**. 해설은 전용 `CommentarySource`(priority 0), 컷신 소리는 `VideoPlayer.audioOutputMode = AudioSource` → 별도 `CutsceneSource`(volume 0.28)로만 나감. 어떤 코드도 컷신 때문에 해설을 pause/mute 하지 않습니다. 여기에 **발굽 소리 루프**(속도 연동 피치/볼륨) + **관중 함성 루프**(결승선 접근 시 상승) + **효과음**(출발 벨, 필살기 쾅, 결승 팡파르)까지 5채널. |
| ➕ 추가 요청: 도쿄올림픽(재팬월드컵) 경마장 느낌 · 관객 | ✅ 3단 이상 관중석 + 수백~수천 관중(인스턴싱) + 점프(결승선 가까울수록 점프 폭·속도 2배) + 카메라 플래시 + 배너/깃발 + 거리 마커 + `LIVE` 전광판 + 상단 HUD(경주명·타이머·`남은 320m`) + 하단 TV 순위 바(1~8 번호 배지 실시간 이동) |
| ➕ 추가 요청: 선두 그룹만 크게 (전원 한 화면 X) | ✅ 카메라 기본 샷 = **1~3위 선두 그룹만 큼직하게 담는 낮은 3/4 측면 추적**. 필살기 발동 시 그 선수에게 빠르게 **휩팬·줌 클로즈업**(폭주하며 선두 그룹으로 치고 들어오는 장면), **결승선 150m 전부터 포토피니시 앵글 + 슬로모션(0.45배속)** |
| ➕ 추가 요청: 생동감 있게 달리기 | ✅ `RacerVisualController.cs`: 속도 비례 **갤럽 바운스 + 전진 피치 기울기 + 좌우 스트라이드 흔들림 + 스쿼시&스트레치**, 발밑 **흙먼지/잔디 파편 파티클**(폭주 시 3배), 패널티 코믹 포즈(다비 오줌 웅크림+부들부들+노란 웅덩이, 거북킹 뒤집혀 다리 버둥, 치즈팡 제자리 점프, 펭귄 코스 이탈 등), 나중에 3D 리깅 모델을 붙이면 **Animator `Speed` 파라미터 하나로 연결되는 훅**까지 준비됨 |

---

## 1. 준비물 (무료)

1. **Unity Hub** — <https://unity.com/download> 에서 내려받아 설치
2. **Unity Editor** — Hub → Installs → Install Editor →
   - **Unity 2022.3 LTS** (권장) 또는 **Unity 6**
   - 모듈(Modules)에서 **Android Build Support** 체크(그 안의 *OpenJDK*, *Android SDK & NDK Tools* 도 함께 체크) — 나중에 APK 뽑을 때 필요해요. PC에서 먼저 구경만 할 거면 나중에 설치해도 됩니다.
3. 이 ZIP 파일(`hey_loser_unity_starter.zip`)을 원하는 폴더에 **풀기** (예: `C:\HeyLoser\hey_loser_unity` — **경로에 한글/공백이 섞이면 일부 도구가 싫어하니 영문 경로 권장**)

---

## 2. 10분 세팅 — 순서대로 따라 하기

### STEP 1 · 프로젝트 열기
1. **Unity Hub → Projects → Add → Add project from disk** → 압축을 푼 `hey_loser_unity` 폴더 선택
2. 목록에 생긴 `hey_loser_unity` 클릭 → 에디터 버전이 다르면 Hub가 설치된 버전을 고르라고 하면 **2022.3 LTS(또는 Unity 6)** 선택
   (Unity 6로 열면 "이전 버전 프로젝트를 업그레이드할까요?" 창이 뜨는데 **Confirm/Continue** 누르면 됩니다)
3. 처음 열면 임포트에 1~2분 걸립니다. 콘솔(Console) 창에 빨간 에러가 없으면 정상!

### STEP 2 · 원클릭 씬 조립
4. 상단 메뉴 **`HeyLoser` → `Setup 3D Race Scene`** 클릭 → "3D 레이스 씬 준비 완료!" 창이 뜨면 **확인**
   - 자동으로 만들어지는 것:
     - `HeyLoserGame` (RaceGameManager + RaceEngine + BroadcastAudioManager)
     - 오디오 5채널: `CommentarySource` · `CutsceneSource` · `HoofStepLoop` · `CrowdCheerLoop` · `SfxSource`
     - `Main Camera` (Camera + AudioListener + RaceCameraController)
     - `Track` (RaceTrackBuilder — Play 하면 경기장 전체가 생성됨)
     - `Racers` (Racer_1_dabi … Racer_8_penguin — 누끼 PNG 텍스처 연결됨)
     - `HUDCanvas` (Canvas + CanvasScaler + HeyLoserHUD)
     - `CutsceneOverlay` (VideoPlayer + CutsceneOverlayController)
     - `EventSystem` / `Sun`
   - 해설 mp3 11종·SFX 5종·캐릭터 PNG 연결, UI 가로 고정, 씬 저장(`Assets/Scenes/HeyLoserRace.unity`), Build Settings 등록까지 한 번에 끝납니다.

### STEP 3 · ▶ Play
5. 상단 가운데 **▶ Play** 버튼을 누르면:
   1. **인트로 카메라** — 출발 게이트와 "제1회 헤이루저 월드컵" 배너, 관중석이 보이며 카메라가 천천히 밀고 들어갑니다
   2. **카운트다운 3 · 2 · 1 · GO!** → 출발 벨 + opening 해설("출발했습니다아아아! 제1회 헤이루저 월드컵!…") + 발굽·관중 루프 시작
   3. **질주** — 카메라는 1~3위 선두 그룹만 크게 추적, 하단 순위 바에서 1~8 번호 배지가 실시간으로 미끄러지며 역전, 상단에 `● LIVE` · 경주명 · 타이머 · `남은 320m`
   4. **필살기 발동** → 화면 중앙 16:9 **3초 컷신** 등장(우상단 `건너뛰기 ▶▶`) + 폭주 캐스터 해설 mp3(**컷신 중에도 끊기지 않음**) + "쾅!" 효과음 → 컷신이 끝나면 카메라가 그 선수에게 **휩팬·줌인** → **폭풍 가속**으로 2~4명을 제치며 트레일·먼지·셰이크!
   5. **패널티** — 예: 다비가 멈춰 오줌(웅크림+부들부들+노란 웅덩이) + 해설 "아… 저거 오줌 싸는 거죠. 아주 당당합니다."
   6. **결승선 150m 전** — 포토피니시 앵글 + 슬로모션 → 완주 → 팡파르 + "오늘의 영예의 꼴찌, 헤이 루저어어어!" → **`HEY LOSER!` 결과 화면**(꼴찌 하이라이트 + 전체 순위표 + `다시하기`)
   7. **다시하기** 버튼(또는 결과 화면에서 `Space`) → 새 시드로 한 판 더!

### 조작 키
| 키 | 동작 |
|---|---|
| `Space` / `Enter` / `Esc` / 마우스 클릭 | 컷신 건너뛰기, 결과 화면에서 다시하기 |
| `R` | 언제든 레이스 재시작 |
| `M` | 소리 ON/OFF (화면 오른쪽 위 `소리 ON/OFF` 버튼과 동일) |
| 화면 왼쪽 위 `다시하기` 버튼 | 레이스 재시작 |

> 💡 매 판 **시드가 랜덤**이라 결과·필살기 타이밍이 매번 다릅니다.
> 늘 같은 판을 재현하고 싶으면 `HeyLoserGame → RaceGameManager → Use Fixed Seed` 체크 + `Fixed Seed` 입력.

---

## 3. 5채널 오디오 구조 (컷신 중 해설이 안 끊기는 이유)

```
HeyLoserGame
 ├─ CommentarySource  ← 채널1 · 해설 mp3 11종 (priority 0). 어떤 코드도 컷신 때문에 이 소스를 멈추지 않는다
 ├─ CutsceneSource    ← 채널2 · VideoPlayer.audioOutputMode = AudioSource → SetTargetAudioSource(0, CutsceneSource), volume 0.28
 ├─ HoofStepLoop      ← 채널3 · hoof_loop.wav ("두구두구" 갤럽). 선두 속도에 따라 피치 0.9→1.55 / 볼륨 상승
 ├─ CrowdCheerLoop    ← 채널4 · crowd_loop.wav (관중 "와아아아"). 결승선에 가까울수록 볼륨·피치 상승
 └─ SfxSource         ← 채널5 · start_bell / ult_boom / finish_fanfare (PlayOneShot)
```

- 컷신을 여는 순간 레이스 **시뮬레이션(시계)만** 멈춥니다(`RaceEngine.SetPaused(true)`). 해설은 채널1에서 그대로 흐르고, 컷신 소리는 채널2에서만 납니다.
- 컷신이 끝나면(또는 건너뛰면) 시계가 재개되고, 그때부터 **폭주 가속 구간**(0.4~1.8초)이 화면에 펼쳐집니다.
- 컷신 빈도 규칙(Flutter 버전과 동일): 같은 캐릭터 컷신은 한 판에 1번, 최소 간격 3.6초(레이스 시간), 한 판 최대 4번 — `RaceGameManager` Inspector에서 조절 가능.

---

## 4. 공정성·필살기 검증 결과 (10,000판)

`python3 tools/verify_fairness.py --races 10000` 실행 결과 (원본: `tools/verify_fairness_10000_result.json`)

| 항목 | 결과 |
|---|---|
| 우승률 (8명) | 12.29% ~ 12.85% (기대 12.50%, 최대 편차 0.35%p → **PASS**) |
| 꼴찌율 (8명) | **전원 12.50%** |
| 3위권 진입률 | 37.10% ~ 37.71% (기대 37.50%) |
| 필살기 발동 | 55,862회 (판당 5.59회, 99.5%의 판에서 최소 1회) |
| 가속 배율 | **x2.8 ~ x4.0** (관측 최고 속도 x7.44 · 297.7 m/s) |
| 한 방에 제친 라이벌 수 | 2명 42.9% · 3명 28.5% · 4명 16.2% → **2~4명 87.7%**, 5명+ 10.5%, 1명↓ 1.6% |
| 발동 전→후 순위 상승 | 평균 **2.97계단** · 평균 지속 0.76초 |
| 단점(패널티) | 54,815회 (판당 5.48회) |
| 최종 순위 = Fisher–Yates 확정 순위 | **10,000판 모두 일치 (불일치 0)** |
| 완주 시각 = 확정 시각 | **불일치 0건** (결승선 직전 6초만 시계를 부드럽게 보정, 평균 0.034초) |
| 레이스 길이 | 1등 평균 24.5초 · 꼴찌 평균 26.8초 · 평균 간격 2.3초 |

- 같은 수식·상수·난수 순서를 C#(`RaceEngine.cs`)과 파이썬(`tools/verify_fairness.py`)에 **1:1 이식**했고,
  C# 컴파일러(Roslyn)로 만든 실행 파일로 200판을 돌려 **최종 순위·완주 시각·모든 이벤트·궤적 샘플이 완전 일치**함을 확인했습니다
  (`bash tools/compile_check/run_compile_check.sh`).

---

## 5. 폴더 구조 & 파일 역할

```
hey_loser_unity/
├─ UNITY_SETUP_GUIDE.md          ← 이 문서
├─ README.md
├─ Packages/manifest.json        ← 필요한 Unity 모듈 (ugui, video, audio, particlesystem …)
├─ ProjectSettings/ProjectVersion.txt
├─ Assets/
│  ├─ HeyLoser/
│  │  ├─ Scripts/
│  │  │  ├─ RacerData.cs              캐릭터 8인 데이터 · 색 · 필살기/단점 · 레이스 파라미터(검증값과 동일)
│  │  │  ├─ RaceEngine.cs             ★ 12.5% 공정 Fisher–Yates 셔플 · 폭풍 가속 시뮬레이터 · 콜백(OnUltimateTriggered 등)
│  │  │  ├─ RaceCameraController.cs   ★ 선두 그룹 추적 · 필살기 휩팬/줌 · 포토피니시+슬로모션 · 인트로/결과 샷
│  │  │  ├─ BroadcastAudioManager.cs  ★ 5채널 독립 AudioSource (해설 절대 안 끊김 · 발굽/함성/효과음 믹스)
│  │  │  ├─ CutsceneOverlayController.cs  3초 16:9 컷신(VideoPlayer→RenderTexture), 스킵 버튼, 3.4초 타임아웃, 실패 시 fallback
│  │  │  ├─ RaceTrackBuilder.cs       ★ 원클릭 3D 경기장 생성(관중석 5단+3단, 펜스, 마커, 출발 게이트, 결승 아치, 전광판, 구름, 조명)
│  │  │  ├─ CrowdStandsController.cs  관중 ~1,700명 GPU 인스턴싱 점프 · 카메라 플래시 · 깃발 · 외부 관중 에셋 Animator 훅
│  │  │  ├─ RacerVisualController.cs  ★ 생동감 질주 애니메이션(바운스·기울기·흔들림) · 먼지 파티클 · 잔상 트레일 · 패널티 코믹 포즈 · Animator 훅
│  │  │  ├─ HeyLoserHUD.cs            방송 HUD (LIVE · 경주명 · 타이머 · 남은 거리 · 순위 바 · 필살기/패널티 배너 · 결과 화면)
│  │  │  └─ RaceGameManager.cs        전체 흐름 오케스트레이터(카운트다운 → 출발 → 컷신/폭주 → 결승 → 결과 → 다시하기)
│  │  ├─ Editor/HeyLoserSceneSetup.cs  메뉴 HeyLoser → Setup 3D Race Scene / Open Race Scene / Validate Assets
│  │  ├─ Art/Characters/{id}.png         ← 기존 1024² 캐릭터 원본 8장 (AI 3D 변환용 원본)
│  │  ├─ Art/Characters/{id}_cutout.png  ← 배경 제거 누끼 8장 (3D 빌보드용 · 지금 화면에 나오는 캐릭터)
│  │  ├─ Audio/Commentary/*.mp3          ← 기존 폭주 해설 11종
│  │  └─ Audio/SFX/*.wav                 ← 절차 합성 SFX 5종 (hoof_loop, crowd_loop, start_bell, ult_boom, finish_fanfare)
│  └─ StreamingAssets/Cutscenes/{id}.mp4 ← 필살기 컷신 8종 (nyangmurabi = 벽력일섬 v2)
└─ tools/
   ├─ verify_fairness.py           10,000판 공정성·필살기 검증 (C# 엔진과 1:1 레퍼런스 구현)
   ├─ verify_fairness_10000_result.json
   ├─ make_sfx.py                  SFX 5종 절차 합성 재현 스크립트 (numpy)
   ├─ make_cutouts.py              누끼 PNG 생성 스크립트 (rembg u2netp · 없으면 규칙 기반 대체)
   └─ compile_check/               Roslyn 컴파일 검사용 Unity 스텁 + 스크립트 (Unity 프로젝트 밖이라 에디터가 무시)
```

---

## 6. Inspector에서 바로 바꿀 수 있는 것들

| 어디 | 무엇 | 기본값 |
|---|---|---|
| `RaceGameManager` | `Cutscenes Enabled` / `Max Cutscenes Per Race` / `Cutscene Min Gap` | 켜짐 / 4 / 3.6초 |
| `RaceGameManager` | `Use Fixed Seed` + `Fixed Seed` | 꺼짐(랜덤) / 20261226 |
| `RaceGameManager` | `Countdown Step Seconds` | 0.85 |
| `RaceEngine` | `Playback Speed` (포토피니시 슬로모션은 카메라가 자동 제어) | 1 |
| `RacerData` (코드 상수 `RacerCatalog`) | 캐릭터별 `surgeMultiplier`(2.8~4.0) · `surgeDuration` · 발동 확률 | `RacerData.cs` |
| `Main Camera → RaceCameraController` | `Side Distance`(18.5) · `Cam Height`(4.8) · `Look Ahead`(9) · `Fov Lead Pack`(31) · `Focus Side Distance`(13) · `Fov Focus`(26) · `Photo Finish Distance`(150) · `Slow Motion Scale`(0.45) · 인트로 좌표 | — |
| `Main Camera → RaceCameraController` | `Racer Roots` (8명 Transform 배열 — 비어 있으면 자동 연결 안 됨, 셋업 메뉴를 쓰면 자동) | — |
| `Track → RaceTrackBuilder` | `Track Length`(1000) · `Lane Width`(5) · `Sky Color` · `Sun Color` · `Stand Seed`(관중 배치 랜덤) — **Play 중에는 필드가 안전하게 반영 안 되니 Play 전에 수정** | — |
| `Track → Crowd → CrowdStandsController` | `Base Jump Amp` · `Base Jump Freq` · `Finish Boost`(1 = 결승 때 2배) · `Flash Base Interval` · `Excitement`(실행 중 자동) | — |
| `Racers → Racer_* → RacerVisualController` | `Visual Height`(3.4) · `Hop Amplitude` · `Max Lean Degrees` · `Base Stride Hz` · `Model Root` · `Animator` · `Use Rigged Model` | — |
| `CutsceneOverlay` | `Max Seconds`(3.4) · `Prepare Timeout`(1.1) · `Fallback Hold Seconds`(1.25) | — |
| `HeyLoserGame → BroadcastAudioManager` | `Commentary Volume`(1.0) · `Cutscene Volume`(0.28) · `Hoof Volume Max`(0.42) · `Crowd Volume Max`(0.38) · `Sfx Volume`(0.9) | — |

> ⚠️ `Track`·`Crowd`·`Racers` 의 하위 오브젝트(경기장·관중·빌보드·파티클)는 **Play 하는 순간 코드로 생성**됩니다. Play 중 Hierarchy에서 바꾼 값은 Play를 끄면 사라지니, 영구 변경은 스크립트 상수/Inspector 기본값을 고치세요.

---

## 7. STEP 4 (다음 단계) — 캐릭터 PNG 8장을 진짜 3D 모델로 바꿔 끼우기

지금은 누끼 PNG 빌보드가 3D 경기장 안에서 빌보드처럼 질주합니다. 원본 `Art/Characters/{id}.png`를 AI 3D 변환기로 `.glb`로 만들면 진짜 3D 모델로 갈아끼울 수 있어요.

### ① AI 3D 변환 (무료 크레딧으로 충분)
- **Tripo** (<https://www.tripo3d.ai>) 또는 **Meshy** (<https://www.meshy.ai>) — 둘 다 무료 크레딧 제공
- Image to 3D → `Assets/HeyLoser/Art/Characters/dabi.png` (원본 1024² · 밝은 회색 배경) 업로드
  - 팁: *"remove background"* 옵션이 있으면 켜세요(또는 `{id}_cutout.png` 업로드 — 배경이 이미 투명이라 결과가 더 깔끔)
  - 전신이 다 보이는 1번~8번 8장을 각각 변환 → `.glb`(또는 `.fbx`) 다운로드
  - 받은 파일 이름을 캐릭터 id와 맞추면 편해요: `dabi.glb`, `nyangmurabi.glb`, …
- **Unity로 가져오기**: 받은 파일을 `Assets/HeyLoser/Models/` 폴더에 드래그 → Unity가 자동으로 임포트
- **바닥 맞추기**: 모델을 `Racers/Racer_1_dabi` 아래의 자식으로 드래그하고
  - Local Position `(0, 0, 0)`, 크기는 `Scale` 약 `(0.8, 0.8, 0.8)`부터 시작해 빌보드 키(3.4m)에 맞게 조절
  - 모델이 +Z(진행 방향)를 정면으로 보고 있는지 확인 — 아니면 Rotation Y를 180/90° 돌려 맞추세요
- **리깅/애니메이션이 있다면(선택)**: 모델의 Animator에 파라미터 `Speed`(Float)를 추가하고 Run/Walk 등과 블렌드 →
  1. `RacerVisualController`의 **`Model Root`** 칸에 모델 루트 Transform, **`Animator`** 칸에 그 Animator 연결
  2. **`Use Rigged Model`** 체크 → 빌보드가 자동으로 숨겨지고, `Speed` 파라미터로 실제 달리기 애니메이션이 재생됩니다
     (트리거 `Ultimate` / `Penalty` 도 함께 전달됩니다 — Animator에 있으면 자동 발동)

> 리깅 애니메이션이 없는 `.glb`라면 `Use Rigged Model`을 **끄고** 두면 기존의 절차 질주(바운스·기울기·흔들림·먼지)가
> 3D 모델에 그대로 적용됩니다. (빌보드만 숨기고 싶으면 `Billboard` 오브젝트를 비활성화)

### ② 컷신·해설은 그대로
컷신 mp4(8종)와 해설 mp3(11종)는 이미 연결돼 있어 모델을 바꿔도 자동으로 그대로 나옵니다.

---

## 8. STEP 5 (다음 단계) — 무료 3D 관중·스타디움 에셋으로 고퀄 교체

지금 경기장은 외부 에셋 없이 코드로 만든 **절차 3D 스타디움**입니다(관중 ~1,700명 인스턴싱 점프). 더 고퀄로 만들고 싶을 때:

### ① 무료 에셋 찾기 (라이선스 확인 필수 · CC0/상업 이용 가능)
| 검색어 | 어디서 |
|---|---|
| `stadium crowd`, `grandstand`, `racecourse`, `horse racing track`, `stadium` | Unity Asset Store (무료 필터), Sketchfab (CC0/CC-BY), Poly Haven, Kenney (kenney.nl — CC0 모델 팩 다수), Quaternius |
| `animated crowd`, `cheering people` | Mixamo(캐릭터+애니메이션 무료), Sketchfab |
팁: **"관중 1명 모델 + 애니메이션(Cheering/Jumping/Idle)"** 하나만 구해도 인스턴싱으로 수천 명을 만들 수 있습니다.

### ② 끼우는 위치 (좌표 약속을 지키면 카메라·트랙과 자동으로 맞습니다)
- **트랙 좌표**: 레인 i의 X = `(i − 3.5) × 5m` (−17.5 … +17.5), 출발선 Z = 0, 결승선 Z = **1000**, 진행 방향 = **+Z**, 트랙 폭 = 44m(잔디) + 좌우 5m 흙
- **관중석 자리**: 카메라 반대편(메인) **+X 32m ~ 58m, 5단**, 카메라 쪽 −X 32m ~ 48m, 3단 — 높이 1.4m + 단당 1.7m
- **교체 방법 (가장 쉬운 순서)**:
  1. 무료 스타디움/관중석 모델을 `Assets/HeyLoser/Models/Stadium/` 에 임포트 → 씬(`HeyLoserRace`)에 배치하고 위치·스케일을 위 좌표에 맞춤
  2. **코드 생성 경기장을 끄는 법**: `RaceTrackBuilder.cs` 의 `BuildStadium()` 안에서 주석으로 안내된 줄을 따라 원하는 `BuildXxx()` 호출을 주석 처리한 뒤 저장 (컴포넌트를 "체크 해제(비활성화)" 하는 것만으로는 안 꺼집니다 — RaceGameManager 가 Play 때 직접 `BuildIfNeeded()` 를 부르기 때문)
     - `BuildStands()` + `BuildCrowd()` 만 주석 처리하면 "코드로 만든 트랙 + 내 스타디움" 조합이 됩니다 (인트로 카메라·전광판·결승 아치는 유지)
     - 전부 다 끄고 내 에셋만 쓰려면 `BuildStadium()` 첫 줄에 `built = true; return;` 을 넣으면 됩니다
     - `BuildCrowd()` 가 안 불리면 `Track/Crowd` 의 `CrowdStandsController` 는 비어 있어 아무 것도 안 그립니다
  3. **움직이는 관중 연결(선택)**: 무료 관중 모델의 Animator에 Float 파라미터 `Excitement`(0~1)를 만들고,
     `Track → Crowd → CrowdStandsController` 의 **`Crowd Animator`** 칸에 연결 → 경기 흐름(결승선 접근도)에 따라 자동으로 0.3 → 1.0이 들어갑니다
     (파라미터 이름이 다르면 `Excitement Param` 칸에 그 이름을 적으세요)
  4. **카메라 보정**: 스타디움이 커지면 `Main Camera → RaceCameraController` 의 `Side Distance`(18.5 → 22~26) · `Cam Height`(4.8 → 6) 로 화면을 살짝 넓혀 주세요
  5. **셰이더**: 빌트인 파이프라인(Standard) 기준입니다. URP/HDRP로 바꾸면 머티리얼을 URP/HDRP Lit으로 변환하고, `RaceTrackBuilder` 의 `LitShader`/`UnlitShader` 를 해당 셰이더로 바꿔 주세요

---

## 9. STEP 6 — Android APK 뽑기

1. `File → Build Settings` (Unity 6는 `File → Build Profiles`) → **Android** 선택 → **Switch Platform** (1~3분)
2. 목록에 `Scenes/HeyLoserRace` 가 체크돼 있는지 확인 (Setup 메뉴가 자동 등록)
3. `Player Settings`:
   - `Resolution and Presentation → Default Orientation` = **Landscape Left/Auto Rotation** (Setup 메뉴가 자동으로 설정해 둠)
   - `Other Settings → Package Name` 예: `com.heyloser.app`
   - `Other Settings → Minimum API Level` = Android 7.0(API 24) 이상 권장
   - `Other Settings → Scripting Backend` = Mono(기본) 또는 IL2CPP
4. **Build** → `.apk` 저장 → 폰에 설치!
- 컷신 mp4는 `StreamingAssets/Cutscenes/` 에 들어가고, 안드로이드에서는 첫 재생 때 앱 내부 저장소(`persistentDataPath/Cutscenes/`)로 자동 복사 후 재생됩니다 (`CutsceneOverlayController.PlayRoutine`).
- 하단 순위 바·상단 바 좌표가 16:9~20:9 화면에 맞춰 스케일됩니다(`CanvasScaler` 1920×1080, match 0.5).

---

## 10. 트러블슈팅 FAQ

| 증상 | 해결 |
|---|---|
| 씬에 아무것도 안 보이고 하늘만 보임 | `HeyLoser → Setup 3D Race Scene` 을 먼저 실행했는지 확인. **Play 버튼을 누르면** 경기장이 생성됩니다(에디트 화면에는 Track이 비어 있음) |
| 글자가 □□□ 로 보임 | 한글 OS 폰트를 못 찾은 경우입니다. Windows라면 `맑은 고딕(Malgun Gothic)`이 기본 설치돼 있어요. `UiFont.Get()`(CutsceneOverlayController.cs)의 폰트 목록에 설치된 한글 폰트를 추가하세요 |
| 컷신 영상이 안 나오고 캐릭터 카드가 뜸 | 정상 동작(fallback)입니다. `Assets/StreamingAssets/Cutscenes/{id}.mp4` 파일이 있는지, Console에 어떤 경고가 찍혔는지 확인하세요. Editor에서는 첫 Prepare에 1.1초 이상 걸리면 카드로 대체되니 두 번째부터는 정상 재생될 거예요 |
| 컷신 소리와 해설이 섞인다 | 정상입니다 — 해설(채널1)은 살짝 낮춰(×0.85) 계속 흐르고, 컷신 소리는 채널2(0.28)로 작게 깔립니다. `BroadcastAudioManager.Cutscene Volume` 으로 조절 |
| 머티리얼이 분홍색(핑크) | 셰이더 미포함 빌드일 때 발생합니다. Setup 메뉴가 만든 `Assets/HeyLoser/Generated/HL_Standard_Warmup.mat` 가 씬에 연결돼 있는지, `HeyLoserGame → RaceGameManager → Warmup Materials` 에 들어 있는지 확인하세요 |
| Play가 느리다(저사양 PC) | `RaceTrackBuilder.standSeed` 는 그대로 두고, `CrowdStandsController` 의 관중 수가 문제면 `BuildCrowd()` 의 간격 값(2.7 → 4.0 등)을 키우면 관중이 줄어듭니다. `Track → Crowd → CrowdStandsController.enabled = false` 로 관중만 끌 수도 있어요 |
| 매 판 필살기가 너무 자주 나온다 | `RaceGameManager → Max Cutscenes Per Race` 를 2~3으로 낮추고 `Cutscene Min Gap` 을 5~6으로 올려 보세요 |
| 에디터 버전 에러 | 2022.3 LTS 또는 Unity 6에서 여세요 (2021 이하에서는 `FindFirstObjectByType` 등 신식 API 미지원) |

---

## 11. 정직한 한계 & 검증 내역

이 프로젝트는 **서버에 Unity Editor가 없어서 실제 Unity 에디터에서의 Play/컴파일/APK 빌드까지는 확인하지 못했습니다.** 대신 아래를 자동 검증했습니다.

| 검증 | 방법 | 결과 |
|---|---|---|
| C# 문법·타입·멤버 오류 | Microsoft Roslyn(`csc.dll`) + UnityEngine/UnityEditor API 스텁(`tools/compile_check/run_compile_check.sh`) | **컴파일 성공 · 0 error** (경고 1건: 미사용 변수 — 무해) |
| C# ↔ 파이썬 엔진 동치성 | simcheck 실행 파일(`RacerData.cs`+`RaceEngine.cs`) vs `verify_fairness.py` — 200판 | 최종 순위·완주 시각·전 이벤트(시각·지속·추월 수)·궤적 샘플 **완전 일치** |
| 12.5% 공정성 | 10,000판 Monte Carlo | 우승·꼴찌 최대 편차 0.35%p **PASS** |
| 필살기 폭풍 가속 | 같은 10,000판에서 최종 타임라인 기준 측정 | 2~4명 추월 87.7%, 평균 3.0계단 상승, 배율 2.8~4.0x **PASS** |
| 에셋 무결성 | 8 캐릭터(원본+누끼) · 8 컷신(960×540·3.0초·h264+aac) · 11 해설 mp3 · 5 SFX wav 파일 존재·규격 확인 | OK |

⚠️ 스텁 컴파일은 "문서상의 Unity API 시그니처" 기준입니다. 실제 에디터에서 처음 여셨을 때 Console에 메시지가 뜬다면(특히 API 버전 차이) 그 내용을 알려주세요 — 바로 고쳐 드립니다.
