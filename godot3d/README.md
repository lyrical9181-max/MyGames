# 헤이루저 (Hey Loser) — Godot 4.3 진짜 3D 경마 방송

「헤이루저」를 **Godot 4.3 (MIT 완전 무료 · 라이선스 0개)** 으로 만든 진짜 3D 경마 게임 프로젝트입니다.
PC 없이 **GitHub Actions 만으로 Android `.apk`** 가 자동 빌드됩니다. (Unity Personal 은 라이선스 `.ulf` 가 필요해 서버 빌드가 막히지만, Godot 은 그런 절차가 전혀 없습니다.)

## 한눈에

- **엔진**: Godot 4.3 (`gl_compatibility` 렌더러 — 구형 태블릿·중저가 폰에서도 크래시 없이 빠름) · 외부 에셋/플러그인 0개
- **씬**: `scenes/main.tscn` 하나(`scripts/main.gd`)가 경기장·주자·카메라·HUD·오디오·컷신을 코드로 전부 조립
- **가로 고정**: `1280×720` · `canvas_items` · `expand` · `sensor_landscape`
- **레이스 규칙**: 최종 순위는 Fisher–Yates 무편향 셔플로 먼저 확정(8명 우승/꼴찌 각 정확히 12.5%) → 그 위에서 확률적 필살기·단점이 터져 엎치락뒤치락
- **필살기**: 발동 즉시 **폭풍 가속 2.8~4.0x** → 실제로 라이벌 **2~4명 추월** + 카메라 휩팬·줌·셰이크 + 흙먼지 3배
- **컷신**: 960×540 · 24fps **Ogg Theora `.ogv`** 8종 (Godot `VideoStreamPlayer` 100% 호환, `nyangmurabi` = 벽력일섬 v2)
- **사운드**: 독립 5채널 — `Commentary`(해설 1.0, 컷신 중에도 절대 안 끊김) · `Cutscene`(0.28) · `HoofLoop`(속도 연동) · `CrowdLoop`(결승 상승) · `SFX`(출발벨·쾅·팡파르)
- **달리기 애니메이션 (v3.1)**: 8명 전원 `3072×384` **8프레임 러닝 스프라이트 시트**(셀 384×384, `hframes=8`) — 정지 PNG를 위아래로 튀기는 대신 실제 팔·다리·귀·꼬리·망치 번개·로켓 불꽃이 구르는 1사이클을 **속도에 비례해 재생** (정지 0fps · 질주 ~10~14fps · 필살기 폭주 ~24~30fps). 카메라가 반대편에서 볼 땐 `flip_h` 자동
- **관중**: `MultiMeshInstance3D` **약 1,500명** (8색) — 셰이더로 경기 내내 폴짝폴짝 점프(결승 접근 시 폭·속도 2배) + 카메라 플래시 + 점광원

## 폴더 구조

```
godot3d/
├─ project.godot              # Godot 4.3 · Mobile · gl_compatibility · 1280x720 가로
├─ export_presets.cfg         # Android debug APK (com.heyloser.godot3d, v3.1.0 / code 2, arm64-v8a + armeabi-v7a)
├─ scenes/main.tscn           # 루트 노드 1개 + main.gd
├─ scripts/
│  ├─ main.gd                 # 전체 흐름(카운트다운→레이스→컷신→포토피니시→결과→다시하기)
│  ├─ racer_catalog.gd        # 8인 캐릭터·밸런스 파라미터·트랙 상수 (verify_fairness.py 와 1:1)
│  ├─ seeded_rng.gd           # MINSTD Lehmer 결정론 난수
│  ├─ race_event_data.gd      # 필살기/패널티 이벤트 1건
│  ├─ race_simulation.gd      # 60Hz 시뮬레이터 (Fisher–Yates + 폭풍 가속 + 결승선 시계 보정)
│  ├─ race_engine.gd          # 실시간 재생 엔진 (시그널: ultimate/penalty/rank/finish/complete)
│  ├─ track_builder.gd        # 도쿄 경마장 3D 경기장 + 관중 MultiMesh + 깃발 + 전광판 + 구름
│  ├─ racer_visual.gd         # v3.1 러닝 스프라이트 시트 재생(속도 비례 fps·폭주 30fps) + 전진 피치 + 흙먼지 3배 + 패널티 코믹 포즈 8종
│  ├─ race_camera.gd          # 선두 1~3위 타이트 추적 → 필살기 휩팬·줌 → 150m 포토피니시 슬로모션(0.45x)
│  ├─ broadcast_audio.gd      # 5채널 독립 AudioStreamPlayer
│  ├─ race_hud.gd             # ● LIVE · 타이머 · 남은 거리 · 순위 배지(1~8 미끄럼) · 배너 · 결과 화면
│  └─ cutscene_overlay.gd     # .ogv VideoStreamPlayer + 스킬 타이틀 + 건너뛰기 + 대체 카드
└─ assets/
   ├─ characters/spritesheet_*.png # ★v3.1 러닝 스프라이트 시트 8장 (3072×384 = 384×384 셀 8프레임, RGBA)
   ├─ characters/run_sheets_preview.jpg  # 8명 합본 검수 시트 (프로젝트 문서용 · APK export 제외)
   ├─ characters/*_cutout.png      # 투명 누끼 8장 (1024×1024 · 컷신 대체 카드/폴백용)
   ├─ cutscenes/*.ogv              # 필살기 컷신 8종 (Ogg Theora 960×540 24fps 3.0초)
   ├─ cutscenes/audio/*.ogg        # 컷신 오디오 8종 (Cutscene 채널 전용)
   ├─ audio/commentary/*.mp3       # 폭주 캐스터 + 무덤덤 해설 11종
   ├─ audio/sfx/*.wav              # 절차 합성 SFX 5종
   └─ fonts/NotoSansKR-Bold.ttf    # 한글 폰트 (Noto Sans KR, 가변굵기 wght 700) — 실기기 한글 깨짐 0%
```

## PC 없이 GitHub Actions 로 Android APK 만들기

1. 워크플로 파일 업로드: 저장소 `lyrical9181-max/MyGames` → **Code → Add file → Create new file**
   파일 이름: `.github/workflows/godot-build-apk.yml`
   내용: [godot-build-apk 워크플로 txt](../downloads/godot-build-apk.txt) 를 그대로 붙여넣고 **Commit changes**
   *(직접 열기: <https://github.com/lyrical9181-max/MyGames/new/main?filename=.github/workflows/godot-build-apk.yml>)*
2. 저장소 → **Actions 탭 → 왼쪽 "Godot 4.3 3D Android APK 빌드" → Run workflow → 초록색 Run workflow**
   (`godot3d/**` 푸시 시에도 자동 실행됩니다)
3. 끝나면 실행 기록 맨 아래 **Artifacts → `hey_loser_godot3d-apk`** 다운로드 → 압축을 풀면
   `hey_loser_godot3d.apk` (약 74MB, `com.heyloser.godot3d`, v3.1.0) → 폰에 설치!

- 서버 빌드 순서: Java 17 → Android SDK(`platform-tools`, `build-tools;34.0.0`, `platforms;android-34`) → Godot 4.3 엔진 + Android export template(`android_debug.apk`) → 에디터 설정(Android SDK·JDK·디버그 키스토어) → `--import` → `--export-debug "Android"` → `upload-artifact@v4`
- 서명은 매번 새 디버그 키로 되므로, 새 APK 를 설치하려면 기존 앱을 지우고 설치하세요.
- PC 에서 직접 열려면 **Godot 4.3** 에서 `godot3d/project.godot` 을 열고 `F5` (에디터 메뉴의 "Import" 로 먼저 임포트).

## 4대 피드백 반영 내역

| 지적 | 구현 |
|---|---|
| "평면 초록 격자에 흰 네모" | 푸른 낮 하늘(`ProceduralSkyMaterial`) + 태양광 + 줄무늬 잔디 8레인 + 흙 트랙 + 흰 가드레일 + `100m~900m` 마커 + 8칸 출발 게이트 + 빨강/하양 결승 폴대 + 체크무늬 결승 아치 + `FINISH` + `LIVE` 전광판 + 관중 ~1,500명 점프 + 플래시 + 깃발 + 구름 + 투광등 |
| "애들이 역동적으로 뛰어야지 뭔 사진 같은 거 두고 위아래로 움직이는 거" (v3.1) | 8명 전원 **8프레임 러닝 스프라이트 시트** — 옆모습 달리기 자세를 AI 영상으로 만들어 1사이클 8프레임을 투명 누끼(키잉+디스필)로 뽑고 발 기준선·크기를 통일. 실제 속도 비례 재생(질주 10~14fps → 폭주 24~30fps) + 갤럽 바운스는 줄이고 전진 기울기·흙먼지·잔상 유지 |
| "캐릭터가 너무 멈춰 있다" (v3.0) | 투명 누끼 `Sprite3D`(카메라 빌보드) + 그림자 블롭 + 갤럽 바운스·전진 피치 기울기·스트라이드 roll/yaw·스쿼시 + `CPUParticles3D` 흙먼지(폭주 시 3배 이미터) + 고스트 잔상·스피드 스트릭 + 패널티 코믹 포즈 8종(다비 오줌 웅덩이 포함) |
| "도쿄올림픽 같은 느낌" | 선두 1~3위만 큼직하게 담는 3/4 측면 TV 카메라 → 필살기 선수 휩팬·줌(0.11s) → 결승선 150m 전 포토피니시 앵글 + **0.45배속 슬로모션** → 결과 화면 주변 회전 |
| "아나운서+해설" | 폭주 캐스터+무덤덤 해설 mp3 11종. **해설은 별도 채널(1.0)이라 컷신(.ogv, 0.28)이 떠도 절대 끊기지 않음** + 발굽 루프(속도 연동) · 관중 함성(결승 상승) · SFX |

## v3.1 달리기 스프라이트 시트 (2026-12-27)

정지 컷아웃(`*_cutout.png`, 1024×1024) 1장을 위아래로 튀기던 v3.0 연출을, **실제로 팔·다리·귀·꼬리·망토·불꽃이 움직이는 옆모습 러닝 사이클**로 교체했습니다.

- **파이프라인**: 원본 컷아웃 → `images --edit`로 **오른쪽(+X) 향한 옆모습 달리기 출발 포즈** 1장(단색 초록 `#00FF00` / 거북킹만 초록 몸이라 마젠타 `#FF00FF`) → 16:9 여백 패딩 → `videos --image --duration 3` (1280×720 · 24fps · 72프레임) → 프레임별 **크로마 키잉 + 언믹스 + 디스필** → 실루엣 자기상관으로 **한 사이클 주기(P) 자동 검출** → 가장 역동적인 1사이클에서 **8프레임 등간격 샘플** → 가장자리 색 번짐(bleed) → 384×384 셀 가로 8칸 `spritesheet_<id>.png`
- **정렬 규칙**: 프레임마다 캐릭터 무게중심 x를 셀 중앙에, **발 기준선(bbox 하단)을 y=367에 통일**. 크기는 캐릭터별 고정 배율(세로만 바뀌며 커졌다 작아지지 않음). 세로 키가 작게 잡힌 거북킹·치즈팡·펭귄총사는 `racer_catalog.gd`의 `run_scale`로 화면 키를 보정
- **게임 연동 (`racer_visual.gd`)**: `Sprite3D.hframes=8, vframes=1` · `frame = int(_run_phase) % 8`. `_anim_fps = clamp(12.0 × speed_ratio, 3, 30)` — 멈추면 0fps, 평상시 ~10~14fps, 필살기 폭주(2.8~4.0x) ~28~30fps. `alpha_cut=DISABLED`(소프트 알파), 고스트 잔상도 같은 시트의 현재 프레임을 반투명으로

| # | 캐릭터 | 시트 | 원본 영상 1사이클 | 샘플 프레임(33ms) | 키(셀 px) | run_scale | 시트 크기 |
|---|---|---|---|---|---|---|---|
| 1 | 다비 | `spritesheet_dabi.png` | 16프레임 | 51·53·55·57·59·61·63·65 | 322 | 1.00 | 1.01MB |
| 2 | 냥무라비 | `spritesheet_nyangmurabi.png` | 16프레임 | 24·26·28·30·32·34·36·38 | 322 | 1.00 | 0.93MB |
| 3 | 시뚱바 | `spritesheet_sittungba.png` | 17프레임 | 18·20·22·24·26·29·31·33 | 322 | 1.00 | 1.02MB |
| 4 | 람쥐썬더 | `spritesheet_ramjwi.png` | 20프레임 | 49·51·54·57·59·61·64·67 | 322 | 1.00 | 1.00MB |
| 5 | 거북킹 | `spritesheet_geobukking.png` | 21프레임 | 25·28·30·33·35·38·41·43 | 288 | 1.12 | 1.12MB |
| 6 | 치즈팡 | `spritesheet_cheezepang.png` | 20프레임 | 14·16·19·22·24·26·29·32 | 213 | 1.22 | 0.91MB |
| 7 | 카피바라떼 | `spritesheet_capybaratte.png` | 25프레임 | 22·25·28·31·34·38·41·44 | 322 | 1.00 | 1.02MB |
| 8 | 펭귄총사 | `spritesheet_penguin.png` | 23프레임 | 45·48·51·54·57·59·62·65 | 294 | 1.09 | 0.87MB |

- 검수 합본: `assets/characters/run_sheets_preview.jpg` (8행 × 8프레임). 전부 오른쪽(+X) 향함, 배경 잔여 0%, 프레임별 발 기준선 y=367 일치
- 시뚱바는 첫 영상이 제자리 흔들기라 보폭·옆모습을 강조해 한 번 더 만들어 교체 (그래도 다른 주자보다 통통한 몸으로 뒤뚱뒤뚱 뛰는 동작)

## 검증 요약

- **GDScript 문법/리소스**: Godot 4.3-stable 헤드리스 `--check-only` 12개 스크립트 전부 통과, `--import` 정상, PNG·MP3·WAV·OGG·OGV·TTF 로딩 확인
- **시뮬레이터 동치성**: `tools/verify_fairness.py` 파이썬 레퍼런스와 **시드 1~200 (200판) 완전 일치** — 최종 순위 0건 불일치, 완주 시각 최대 오차 1e-6초, 이벤트 2,253건(필드 0건 불일치), 샘플 최대 오차 3.1e-5m
- **헤드리스 풀 플로우**: 카운트다운 → 레이스 → 필살기 컷신 2회(컷신 중 해설·컷신 채널 동시 재생, 해설 0.0dB / 컷신 -11.06dB 유지, 엔진 정지) → 포토피니시 → 결과 화면 → **다시하기** 정상, 스크립트 에러 0
- **APK 실제 빌드 검증**: 같은 워크플로 단계(Java 17 + Android SDK 34 + Godot 4.3 + export template)를 클린 환경에서 그대로 실행해 `hey_loser_godot3d.apk` (71.7MB) 생성·서명·검증 성공 — APK 안에 `.ogv` 8개, `.ogg` 8개, mp3 11개, wav 5개, 캐릭터 PNG 8개, 한글 폰트, `arm64-v8a` + `armeabi-v7a` 네이티브 라이브러리 포함 확인
- **v3.1 스프라이트 검증 (헤드리스 전용 테스트 `run_sheet_test.gd`, 시드 20261226)**:
  - 8명 전원 `has_sheet=true`, `hframes=8`, 텍스처 `3072×384`, `alpha_cut=DISABLED`, 고스트도 같은 시트 공유
  - 프레임 재생 실측: 평상 질주 평균 **9.7fps** (anim_fps 평균 9.8 · speed_ratio 0.82), 필살기 폭주 **27.5~30.0fps** (실측 최대 29.8fps), 패널티 저속 평균 ~5fps, 완주 후 정지
  - `flip_h` 방향 검사 49,771회 전부 카메라 로컬 +X의 월드 Z 성분과 일치 (불일치 0) — 메인 중계 카메라(왼쪽 뒤 3/4)에서는 달리기 방향이 화면 오른쪽
  - 풀 플로우(레이스→컷신 2회→포토피니시→결과→다시하기) 재실행: v3.0 과 동일한 순서/기록, 스크립트 에러 0
  - APK: 8개 `spritesheet_*.ctex` 포함(총 ~6.0MB), `run_sheets_preview.jpg` 는 export 제외
- Godot 에디터/실기기에서의 화면 확인은 이 환경에서 할 수 없었습니다(렌더링 GPU 없음). 실기기에서 이상한 점을 알려주시면 바로 대응합니다.

## 에셋 변환 메모 (mp4 → ogv)

컷신 8종은 `ffmpeg` 로 아래처럼 변환했습니다 (960×540 · 24fps · Theora q6 · Vorbis q4, 각 3.0초).

```bash
ffmpeg -i dabi.mp4 -vf "fps=24,scale=960:540:flags=lanczos" -c:v libtheora -q:v 6 -c:a libvorbis -q:a 4 -ar 44100 -ac 2 dabi.ogv
ffmpeg -i dabi.mp4 -vn -c:a libvorbis -q:a 4 -ar 44100 -ac 2 audio/dabi.ogg
```
