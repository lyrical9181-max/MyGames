# 헤이루저 (Hey Loser) — Godot 4.3 진짜 3D 경마 방송 (v4.0)

「헤이루저」를 **Godot 4.3 (MIT 완전 무료 · 라이선스 0개)** 으로 만든 진짜 3D 경마 게임 프로젝트입니다.
PC 없이 **GitHub Actions 만으로 Android `.apk`** 가 자동 빌드됩니다. (Unity Personal 은 라이선스 `.ulf` 가 필요해 서버 빌드가 막히지만, Godot 은 그런 절차가 전혀 없습니다.)

## 한눈에 (v4.0)

- **엔진**: Godot 4.3 (`gl_compatibility` 렌더러 — 구형 태블릿·중저가 폰에서도 크래시 없이 빠름) · 외부 플러그인 0개
- **씬**: `scenes/main.tscn` 하나(`scripts/main.gd`)가 경기장·주자·카메라·HUD·오디오·컷신을 코드로 전부 조립
- **가로 고정**: `1280×720` · `canvas_items` · `expand` · `sensor_landscape`
- **레이스 규칙**: 최종 순위는 Fisher–Yates 무편향 셔플로 먼저 확정(8명 우승/꼴찌 각 정확히 12.5%) → 그 위에서 확률적 필살기·단점이 터져 엎치락뒤치락
- **★ v4.0 진짜 3D 캐릭터**: 2D 스프라이트 완전 폐기. **100% 무료(CC0) 3D 관절 `.glb` 모델 8종**(`MeshInstance3D + Skeleton3D + AnimationPlayer`)이 실제로 사지를 움직이며 달린다 (Gallop/Run/Move 클립 내장, 정지 모델 0개)
- **★ v4.0 경주 1.5배 가속**: 1등 완주 23.5~25.5초 → **15.6~17.0초** (실측 15.76~16.99초, 꼴찌까지 19.0초 이내). `BASE_PACE` 40→60, 컷신 최소 간격 3.6→2.4초
- **★ v4.0 인게임 필살기 3D 액션**: 컷신이 끝나면 평범하게 뛰지 않는다 — 폭주(surge) 구간 내내 캐릭터 컨셉대로 몸이 움직인다 (아래 표)
- **★ v4.0 스마트 중계**: 선두 교체·선두권(1~2위) 진입/이탈·필살기·패널티 순간에 해당 선수 해설 mp3를 우선순위 큐로 연결, 달리는 내내 빈 구간 0.3초 넘으면 선두권 해설 자동 연결
- **필살기**: 발동 즉시 **폭풍 가속 2.8~4.0x** → 실제로 라이벌 **2~4명 추월** + 카메라 휩팬·줌·셰이크 + 흙먼지 3배
- **컷신**: 960×540 · 24fps **Ogg Theora `.ogv`** 8종 (Godot `VideoStreamPlayer` 100% 호환, `nyangmurabi` = 벽력일섬 v2)
- **사운드**: 독립 5채널 — `Commentary`(해설 1.0, 컷신 중에도 절대 안 끊김) · `Cutscene`(0.28) · `HoofLoop`(속도 연동) · `CrowdLoop`(결승 상승) · `SFX`(출발벨·쾅·팡파르)
- **관중**: `MultiMeshInstance3D` **약 1,500명** (8색) — 셰이더로 경기 내내 폴짝폴짝 점프(결승 접근 시 폭·속도 2배) + 카메라 플래시 + 점광원

## v4.0 — CC0 진짜 3D GLB 모델 8종 (전부 출처·라이선스 기록: `assets/models3d/CREDITS.txt`)

| # | 주자 | 모델 파일 | 원본 모델 · 출처(전부 CC0 1.0) | AABB 키/길이 | 질주 클립 (AnimationPlayer) | 내장 클립 수 | 스켈레톤 본 |
|---|---|---|---|---|---|---|---|
| 1 | 다비 | `dabi.glb` | ShibaInu · Quaternius *Ultimate Animated Animal Pack* | 2.15m / 2.74m | `AnimalArmature\|Gallop` | 12 | 62 |
| 2 | 냥무라비 | `nyangmurabi.glb` | Wolf · Quaternius *Ultimate Animated Animal Pack* | 2.05m / 4.25m | `AnimalArmature\|Gallop` | 12 | 67 |
| 3 | 시뚱바 | `sittungba.glb` | Pig · Quaternius *Farm Animal Pack* (SpeciesQuest CC0 GLB 변환) | 1.90m / 4.05m | `Run` | 6 | 24 |
| 4 | 람쥐썬더 | `ramjwi.glb` | Stag(뿔 포함) · Quaternius *Ultimate Animated Animal Pack* | 2.31m / 2.08m | `AnimalArmature\|Gallop` | 13 | 53 |
| 5 | 거북킹 | `geobukking.glb` | Bull · Quaternius *Ultimate Animated Animal Pack* | 2.25m / 3.96m | `AnimalArmature\|Gallop` | 12 | 56 |
| 6 | 치즈팡 | `cheezepang.glb` | Fox · Quaternius *Ultimate Animated Animal Pack* | 1.85m / 4.07m | `AnimalArmature\|Gallop` | 12 | 67 |
| 7 | 카피바라떼 | `capybaratte.glb` | Alpaca · Quaternius *Ultimate Animated Animal Pack* | 2.30m / 1.83m | `AnimalArmature\|Gallop` | 13 | 61 |
| 8 | 펭귄총사 | `penguin.glb` | Penguin · Carve *Creatures* (CC0) | 1.85m / 0.93m | `Move` | 5 | 7 |

- 공식 팩 페이지: `quaternius.com/packs/ultimateanimatedanimals.html`(CC0), `quaternius.com/packs/farmanimal.html`(CC0), `getcarve.app/assets/collections/creatures`(CC0). 미러·변환 파일의 정확한 URL·해시는 `assets/models3d/CREDITS.txt`.
- **왜 이 동물들인가**: 원래 캐릭터(비글·사무라이 강아지·햄스터·다람쥐·거북·치즈 고양이·카피바라·펭귄)와 같은 종의 **애니메이션 GLB**가 CC0 무료 소스에 없어, 가장 가까운 동물 + 고유 색/번호 배지/소품으로 8인을 구분. (Quaternius *Cute Monsters* 펭귄은 미러본에 Idle 1클립만 남아 있고 공식 Drive는 할당량 초과, *Animal Pack Vol.2* 고양이는 Walking 2클립뿐이라 제외)
- **정규화 (`racer_visual.gd`)**: 모델 AABB를 재서 **높이 `model_height`(1.85~2.35m)**, **발바닥 `min_y = 0.000` 접지**, 몸통 중심 x/z=0, **앞면 `+Z`**(머리 본 z > 몸통 본 z, 진행 방향과 일치하므로 추가 회전 없음 — 8종 전부 검증).
- **시각적 개성**(Godot 기본 메쉬로 코드 생성, 오리지널): 머리 위 **번호 배지**(캐릭터 대표색 플레이트 + 흰 숫자, `Label3D` 빌보드·`no_depth_test`) · **목 스카프**(accent 색) · 소품 — 냥무라비 **카타나** · 람쥐썬더 **묠니르 망치** · 치즈팡 **치즈 모자** · 카피바라떼 **머리 위 귤** · 거북킹 **초록 등껍질 돔 + 로켓 노즐** · 펭귄총사 **깃털** · 시뚱바 **노란 턱받이**.
- **2D 스프라이트 폐기**: `spritesheet_*.png` 8장(7.9MB)과 `Sprite3D` 빌보드 코드 삭제. 컷신 대체 카드용 투명 누끼 `*_cutout.png` 8장만 유지.

### AnimationPlayer 실시간 속도 연동

| 상태 | 클립 | `speed_scale` |
|---|---|---|
| 출발 대기 (IDLE) | `Idle` | 1.0 |
| 평상시 질주 (RUNNING) | `Gallop` / `Run` / `Move` | `clamp(speed_ratio × 1.4, 0.7, 2.8)` (speed_ratio = 현재속도/BASE_PACE 60) |
| 필살기 폭주 (ULTIMATE) | 질주 클립 | `clamp(2.8 + (배율−3.0)×0.5, 2.6, 3.4)` — 배율 2.8~4.0 → 2.70~3.30 |
| 컷신 일시정지 중 | 유지 | 0.25 (슬로모션) |
| 완주 후 | `Idle` | 1.0 (우승자는 폴짝 hop) |
| 패널티 | pee→`Idle_2_HeadLow` 0.9 · zzz→`Idle_2` 0.45 · snack→`WalkSlow` 0.55 · pose→`Idle_2` 0.7 · flip→`Death` 1.0 · jump→`Gallop_Jump` 1.15 · stroll→`Walk` 0.85 · offtrack→`Move` 0.95 | 각 코믹 포즈(웅크림·180° 뒤집힘·제자리 점프·옆 슬라이딩…)와 결합 |

### v4.0 인게임 필살기 3D 액션 (surge 구간 내내)

| 주자(효과) | 실제 3D 몸동작 | 파티클/잔상 |
|---|---|---|
| 다비 `fly` | 지면에서 붕 떠올라 **y=1.9±0.18m 공중 비행 질주** (실측 최대 2.19m), 전진 기울기 | 옅은 하늘빛 스파크 + 흙먼지 3배 + 잔상 2겹 |
| 시뚱바 `roll` | **+X 축 `rotation.x` 360° 고속 회전(780°/s) 떼굴떼굴 구르기** — 공처럼 Z 0.50 스쿼시, y 0.72m 띄움, 끝나면 다음 360° 배수에서 정지 (실측 누적 1,224°) | 노란 스파크 + 잔상 |
| 냥무라비 `issen` | 초고속 일섬 대시 — 전진 기울기 −7°, 살짝 뜸, 앞으로 치고 나감 | **황금/백금 잔상 2겹** + 금빛 번개 스파크 트레일 |
| 거북킹 `rocket` | **앞들고 폭주** (`rotation.x` +17° 피치 업, 22Hz 진동) | 등껍질 노즐에서 **주황 불꽃 폭발** 스파크(초당 96개) + 잔상 |
| 람쥐썬더 `thunder` | **공중 도약** — y = 0.95 + 0.45·|sin(6.5t)| (실측 1.43m) | 노란 번개 스파크 + 잔상 |
| 치즈팡 `udada` | 우다다 고속 대시 (통통 튀는 전진, 기울기 −6°) | 주황 스파크 + 잔상 |
| 카피바라떼 `citrus` | 공포의 100m 질주 대시 (기울기 −5°) | 귤빛 스파크 + 잔상 |
| 펭귄총사 `slide` | **배 슬라이딩 — `rotation.x` → 75°** 엎드려 미끄러짐 (실측 68.1°까지, 상승률 22/s) | 얼음빛 물보라 스파크 + 잔상 |

### v4.0 스마트 중계 (`broadcast_audio.gd` + `main.gd`)

- **우선순위 큐**: `queue_commentary(key, priority, volume, cooldown)` → 채널이 비면 높은 priority부터 바로 재생. 필살기(즉시, 컷신과 동기) · 컷신 없는 필살기(80) · 패널티(전용 음성 있으면 즉시, 없으면 그 선수 해설 60) · 선두 교체(30) · 2위 진입(20) · 선두권 이탈 시 현 선두(15) · 자동 채움(5, 선두→2→3위 순환, 4초 쿨다운).
- **빈 구간 최소화**: 달리는 중 해설이 0.3초 넘게 비면 선두권 선수의 해설 mp3를 자동 큐잉. 선수별 클립 쿨다운으로 같은 클립이 연달아 나오지 않음. 2.2초 넘게 묵은 선두권 변동 해설은 건너뜀.
- **기존 5채널 유지**: 컷신 중 해설 절대 안 끊김(1.0 유지, 컷신 채널 0.28) · 발굽 루프(속도 연동) · 관중 함성 · SFX 그대로.
- 실측(9판): 한 판당 해설 재생 8~11회, 달리는 동안 해설 재생 비율 100%(헤드리스 더미 오디오 기준), 컷신×해설 동시 재생 17회 모두 정상.

## 폴더 구조

```
godot3d/
├─ project.godot              # Godot 4.3 · Mobile · gl_compatibility · 1280x720 가로 · v4.0.0
├─ export_presets.cfg         # Android debug APK (com.heyloser.godot3d, v4.0.0 / code 3, arm64-v8a + armeabi-v7a)
├─ scenes/main.tscn           # 루트 노드 1개 + main.gd
├─ scripts/
│  ├─ main.gd                 # 전체 흐름(카운트다운→레이스→컷신→포토피니시→결과→다시하기) + 스마트 중계 오케스트레이션
│  ├─ racer_catalog.gd        # 8인 캐릭터·밸런스 파라미터·모델/클립 정보·트랙 상수 (BASE_PACE 60)
│  ├─ seeded_rng.gd           # MINSTD Lehmer 결정론 난수
│  ├─ race_event_data.gd      # 필살기/패널티 이벤트 1건
│  ├─ race_simulation.gd      # 60Hz 시뮬레이터 (Fisher–Yates + 폭풍 가속 + 결승선 시계 보정, 1등 15.6~17.0초)
│  ├─ race_engine.gd          # 실시간 재생 엔진 (시그널: ultimate/penalty/rank/finish/complete)
│  ├─ track_builder.gd        # 도쿄 경마장 3D 경기장 + 관중 MultiMesh + 깃발 + 전광판 + 구름
│  ├─ racer_visual.gd         # ★v4.0 3D GLB 모델 정규화·AnimationPlayer 속도 연동·필살기 3D 액션·스카프/번호 배지/소품·잔상·먼지
│  ├─ race_camera.gd          # 선두 1~3위 타이트 추적 → 필살기 휩팬·줌 → 150m 포토피니시 슬로모션(0.45x)
│  ├─ broadcast_audio.gd      # 5채널 독립 AudioStreamPlayer + ★v4.0 스마트 중계 우선순위 큐
│  ├─ race_hud.gd             # ● LIVE · 타이머 · 남은 거리 · 순위 배지(1~8 미끄럼) · 배너 · 결과 화면
│  └─ cutscene_overlay.gd     # .ogv VideoStreamPlayer + 스킬 타이틀 + 건너뛰기 + 대체 카드
└─ assets/
   ├─ models3d/*.glb            # ★v4.0 CC0 3D 관절·애니메이션 모델 8종 (총 ~4.0MB) + CREDITS.txt
   ├─ characters/*_cutout.png   # 투명 누끼 8장 (1024×1024 · 컷신 대체 카드/폴백용)
   ├─ cutscenes/*.ogv           # 필살기 컷신 8종 (Ogg Theora 960×540 24fps 3.0초)
   ├─ cutscenes/audio/*.ogg     # 컷신 오디오 8종 (Cutscene 채널 전용)
   ├─ audio/commentary/*.mp3    # 폭주 캐스터 + 무덤덤 해설 11종
   ├─ audio/sfx/*.wav           # 절차 합성 SFX 5종
   └─ fonts/NotoSansKR-Bold.ttf # 한글 폰트 (Noto Sans KR, 가변굵기 wght 700) — 실기기 한글 깨짐 0%
```

## PC 없이 GitHub Actions 로 Android APK 만들기

1. 워크플로 파일 업로드: 저장소 `lyrical9181-max/MyGames` → **Code → Add file → Create new file**
   파일 이름: `.github/workflows/godot-build-apk.yml`
   내용: [godot-build-apk 워크플로 txt](../downloads/godot-build-apk.txt) 를 그대로 붙여넣고 **Commit changes**
   *(직접 열기: <https://github.com/lyrical9181-max/MyGames/new/main?filename=.github/workflows/godot-build-apk.yml>)*
2. 저장소 → **Actions 탭 → 왼쪽 "Godot 4.3 3D Android APK 빌드" → Run workflow → 초록색 Run workflow**
   (`godot3d/**` 푸시 시에도 자동 실행됩니다)
3. 끝나면 실행 기록 맨 아래 **Artifacts → `hey_loser_godot3d-apk`** 다운로드 → 압축을 풀면 `hey_loser_godot3d.apk` (약 70MB, `com.heyloser.godot3d`, v4.0.0) → 폰에 설치!

- 서버 빌드 순서: Java 17 → Android SDK(`platform-tools`, `build-tools;34.0.0`, `platforms;android-34`) → Godot 4.3 엔진 + Android export template(`android_debug.apk`) → 에디터 설정(Android SDK·JDK·디버그 키스토어) → `--import` → `--export-debug "Android"` → `upload-artifact@v4`
- 서명은 매번 새 디버그 키로 되므로, 새 APK 를 설치하려면 기존 앱을 지우고 설치하세요.
- PC 에서 직접 열려면 **Godot 4.3** 에서 `godot3d/project.godot` 을 열고 `F5` (에디터 메뉴의 "Import" 로 먼저 임포트).

## 주요 피드백 반영 내역

| 지적 | 구현 |
|---|---|
| "평면 초록 격자에 흰 네모" | 푸른 낮 하늘 + 태양광 + 줄무늬 잔디 8레인 + 흙 트랙 + 가드레일 + 마커 + 출발 게이트 + 체크무늬 결승 아치 + 전광판 + 관중 ~1,500명 + 깃발 + 구름 + 투광등 |
| "진짜 3D 캐릭터가 입체로 달려야 해" (v4.0) | CC0 3D `.glb` 8종(Mesh+Skeleton+AnimationPlayer). 실제 Gallop/Run/Move 클립을 속도 비례 재생, 8종 전부 바닥 접지·높이 정규화·+Z 정면 확인. 2D 스프라이트 폐기 |
| "전체 경주 1.5배 빠르게" (v4.0) | 1등 완주 15.6~17.0초 (실측 15.76~16.99초), BASE_PACE 60, 컷신 간격 2.4초, 발굽/관중/애니메이션 속도 연동 |
| "컷신 후 평범하게 뛰면 안 됨 — 컨셉대로 3D 몸동작" (v4.0) | 위 표 — 비행·360° 구르기·일섬 잔상·로켓 불꽃·공중 도약·우다다·질주·배 슬라이딩 75° |
| "빈 구간 줄이고 선두권 변동·필살기·패널티에 해설 연결" (v4.0) | 우선순위 큐 스마트 중계 (선두 교체 30 / 2위 진입 20 / 이탈 15 / 필살기 80·즉시 / 패널티 60 / 자동 채움 5) |
| "애들이 역동적으로 뛰어야지 뭔 사진 같은 거 두고 위아래로 움직이는 거" (v3.1) | 8프레임 러닝 스프라이트 시트(이후 v4.0에서 3D GLB 모델로 대체) |
| "도쿄올림픽 같은 느낌" | 선두 1~3위만 큼직하게 담는 3/4 측면 TV 카메라 → 필살기 선수 휩팬·줌 → 결승선 150m 전 포토피니시 앵글 + 0.45배속 슬로모션 → 결과 화면 주변 회전 |
| "아나운서+해설" | 폭주 캐스터+무덤덤 해설 mp3 11종. 해설은 별도 채널(1.0)이라 컷신(.ogv, 0.28)이 떠도 절대 끊기지 않음 |

## 검증 요약 (v4.0 · 2026-12-27)

- **정적**: Godot 4.3-stable 헤드리스 `--check-only` 5개 수정 스크립트 전부 통과, `--import` 정상(모델 8종 `.scn` 생성)
- **전용 헤드리스 테스트 `work/tests/model3d_test.gd` → `MODEL3D_TEST PASS` (9판, 시드 20261226 외 8판, 19개 항목 전부 true)**
  - 8명 전원 `has_3d_model=true`, `Skeleton3D`(본 7~67개), `AnimationPlayer`(클립 5~13개), 질주 클립 존재(`AnimalArmature|Gallop` ×6, `Run`, `Move`)
  - 독립 world AABB: 키 **1.85~2.31m**, `min_y = 0.000`(전원), 머리 본 z > 몸통 본 z (`face+Z=true` 전원)
  - `is_playing()` 검사 **81,395/81,395 회 true** (달리는 동안 전원 재생 중)
  - 평상시 `speed_scale` 규칙 일치 **0/81,287 불일치**, 범위 0.70~2.80 · speed_ratio 0.00~2.96 · 클립은 질주 클립만(Gallop 60,906 / Run 9,955 / Move 10,426 샘플)
  - 폭주 `speed_scale` 2.70~3.30 (규칙 2.6~3.4), 대기(Idle) 1.00 고정, 컷신 슬로모 0.25
  - 패널티 클립 8종 확인: snack→`WalkSlow` 0.55 · jump→`Gallop_Jump` 1.15 · pee→`Idle_2_HeadLow` 0.9 · pose→`Idle_2` 0.7 · offtrack→`Move` 0.95 · zzz→`Idle_2` 0.45 · stroll→`Walk` 0.85 · flip→`Death` 1.0
  - 필살기 3D 액션 8종 실측: fly 공중 최대 **2.19m** · roll 누적 회전 **1,224°** · issen 피치 −7°+황금 잔상/스파크 · rocket 피치 최대 **+17.0°**+불꽃 · thunder 도약 **1.43m** · udada/citrus 스파크+잔상 · slide `rotation.x` 최대 **68.1°**
  - 경주 시간: 1등 완주 **15.76~16.99초**, 마지막 완주 최대 19.02초, 시뮬레이션 길이 19.0~20.4초
  - 스마트 중계: 달리는 동안 해설 재생 비율 100%, 최대 무음 0.01초, 컷신×해설 동시 재생 **17/17 정상**(해설 0.0dB 유지), 판당 8~11클립 재생, 스마트 트리거 19~33회/판
- **헤드리스 풀 플로우 `flow_test.gd` (시드 20261226)**: 카운트다운 → 레이스 → ULT 5 / PEN 7 → 컷신(컷신·해설 채널 동시 재생, 엔진 정지) → COMPLETE `["sittungba","penguin","capybaratte","nyangmurabi","ramjwi","cheezepang","dabi","geobukking"]` (rt=19.90) → 결과 → 다시하기 동일 재현, **스크립트 에러 0** (더미 렌더러 `mesh_get_surface_count` 잡음은 헤드리스 전용 현상)
- **APK 실제 빌드 검증**: Java 17 + Android SDK 34 + Godot 4.3 + export template 로 `hey_loser_godot3d_v40.apk` **73,714,621 bytes (70.3 MiB)** 생성·서명·검증.
  - `apksigner verify` 통과(v1/v2/v3, CN=Android Debug, 인증서 SHA-256 `8094c8…`), `aapt`: `com.heyloser.godot3d`, **versionName 4.0.0 / versionCode 3**, sha256 `02f00f2bd6a4addf6681e2a9ddf341e836e3f7395a24e2cf3947d3646d08063b`
  - APK 내부: `*.glb-*.scn` **8개**, `.ogv` 8, `.ogg` 8, mp3 11, wav 5, `*.gdc` 12, 폰트, `arm64-v8a`+`armeabi-v7a` `libgodot_android.so` 확인. 스프라이트 시트 `.ctex` 없음
- **실기기 미검증**: GPU 렌더링(3D 모델 재질·소품 위치·회전 연출의 시각적 완성도, 실기기 프레임 드롭)과 실제 소리(헤드리스 더미 오디오에서는 재생 실시간 검증 불가)는 이 환경에 GPU·기기가 없어 확인하지 못했습니다. 실기기에서 어색한 부분을 알려주시면 바로 조정합니다.

## 에셋 변환 메모 (mp4 → ogv)

컷신 8종은 `ffmpeg` 로 아래처럼 변환했습니다 (960×540 · 24fps · Theora q6 · Vorbis q4, 각 3.0초).

```bash
ffmpeg -i dabi.mp4 -vf "fps=24,scale=960:540:flags=lanczos" -c:v libtheora -q:v 6 -c:a libvorbis -q:a 4 -ar 44100 -ac 2 dabi.ogv
ffmpeg -i dabi.mp4 -vn -c:a libvorbis -q:a 4 -ar 44100 -ac 2 audio/dabi.ogg
```
