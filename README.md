# 🏇 헤이루저 (Hey Loser)

**8인 캐릭터 경마 파티 게임 — 꼴찌가 커피 쏜다 ☕**

친구들끼리 내기(커피 쏘기, 점심 사기, 벌칙 정하기)할 때 쓰는 유쾌한 **8인 경마 파티 게임**입니다.
설치하자마자 **혼자서도 봇 8인과 100% 플레이**할 수 있고, 카카오톡 초대 링크·딥링크, 카카오 로그인(데모 → 실연동 슬롯), Firebase Realtime DB(어댑터 슬롯)까지 확장 가능한 구조로 만들어져 있습니다.

- **앱 이름**: 헤이루저
- **패키지명**: `com.heyloser.app`
- **딥링크**: `heyloser://room?id=XXXX`
- **Flutter**: 3.24.5 stable 호환 (Material 3 · Dart null-safety · 3rd-party 런타임 플러그인 0개)

---

## 1. 설치 가능한 APK 받기 (GitHub Actions)

저장소에 push 하면 GitHub Actions(`.github/workflows/build-apk.yml`)가 자동으로 **릴리스 APK**를 만듭니다.

1. GitHub 저장소 → 상단 **Actions** 탭
2. **Build Android APK** 워크플로의 최신 실행 클릭
3. 페이지 아래 **Artifacts** 에서 `hey-loser-apk-<실행번호>` 다운로드 (zip 안에 `app-release.apk`)
4. 안드로이드 폰에서 zip을 풀고 `app-release.apk` 설치 → *"출처를 알 수 없는 앱 설치 허용"* 을 켜면 바로 설치됩니다.

> 수동 실행: Actions → Build Android APK → **Run workflow** (원하면 `split_per_abi=true` 로 ABI별 분할 APK도 함께 빌드)

### 워크플로가 하는 일

| 단계 | 내용 |
|---|---|
| 1~4 | 체크아웃, Java 17(temurin), Flutter 3.24.5(stable), 버전 확인 |
| 5 | `lib/`, `assets/`, `pubspec.yaml`, 커스텀 Android 설정 백업 |
| 6 | `flutter create --platforms=android --org com.heyloser --project-name hey_loser .` → **누락된 보일러플레이트(gradlew, gradle-wrapper.jar, 리소스 등)만 보강** (기존 파일은 덮어쓰지 않음) |
| 7~8 | 자동 생성된 중복 MainActivity(`com.heyloser.hey_loser`) 삭제 후, 우리 소스/설정 복원 → **패키지명 `com.heyloser.app` 유지** |
| 9~11 | `flutter pub get` → `flutter analyze` / `flutter test` (참고용, 실패해도 빌드 계속) |
| 12~13 | `flutter build apk --release` (universal `app-release.apk`), 옵션으로 `--split-per-abi` |
| 14~15 | `app-release.apk` 를 Artifact 로 업로드 |

> 릴리스 APK는 Flutter 기본 템플릿대로 **debug keystore 로 서명**되어 있어 그대로 사이드로드 설치가 가능합니다.
> Play 스토어 배포 전에는 `android/key.properties` + `signingConfigs.release` 로 교체하세요.

### GitHub에 올리기 (처음 한 번)

```bash
cd projects/hey_loser
git init -b main
git add .
git commit -m "feat: 헤이루저 Flutter 프로젝트 + APK 빌드 워크플로"
# GitHub CLI 로 저장소 생성 + 푸시 (gh 로그인 상태)
gh repo create hey-loser --public --source=. --remote=origin --push
# 또는 이미 만든 저장소가 있다면
# git remote add origin https://github.com/<계정>/hey-loser.git && git push -u origin main
```

push 후 Actions 자동 실행 → `gh run watch` 로 진행 상황을 볼 수 있습니다.

---

## 2. 화면 구성 & 플레이 방법

1. **온보딩 / 로그인** — 카카오 옐로(`#FEE500`) **"카카오로 3초 만에 시작하기"** 버튼이 메인 CTA.
   데모 모드에서는 닉네임·아바타(이모지+색)가 자동 발급되고, 홈에서 언제든 수정할 수 있어요.
2. **홈 (방 목록 / 방 만들기)** — 내 프로필(닉네임·아바타) 표시·수정, **방 만들기**, **방 코드로 입장**,
   **빠른 연습 레이스(봇 8인 즉시 출발)**, 열린 방 목록. 내 닉네임은 대기실 슬롯에 자동 반영됩니다.
3. **대기실** — 방 이름/방 코드 복사/오늘의 벌칙(예: "아아 쏘기 ☕") 수정, **카톡으로 친구 초대**,
   8인 캐릭터 슬롯(캐릭터 선택·닉네임·READY 토글), **봇 채우기**, **빈 자리 제외** 토글.
   전원 READY 가 되면 **자동 3·2·1 카운트다운** 후 출발!
4. **실시간 경주 트랙** — 잔디 8레인 + 흰 레인 라인 + 결승선 체크무늬, 60fps `AnimationController` 재생,
   스킬·단점 연출(공중 비행·뒤집힘·배 슬라이딩·일섬 번개 섬광 등), 실시간 순위 전광판, 이벤트 팝업.
5. **결과** — 1등 왕관(👑) & 콘페티, 꼴찌 빨간 도장 **`HEY LOSER!`** + 오늘의 벌칙, 전체 순위표(완주 기록 초 단위),
   **다시 달리기** / **대기실로**.

---

## 3. 8인 캐릭터 (전원 확정)

| # | 캐릭터 | 포인트 색 | 필살기 (확률 발동) | 단점 (확률 발동) |
|---|---|---|---|---|
| 1 | **다비** (수컷 비글) | `#8B5A2B` | 🪽 펄럭펄럭 비행 — 귀를 펄럭이며 공중으로 날아올라 빨라진다 | 💧 쉬야 타임... — 갑자기 멈춰 오줌 싸느라 시간 버림 |
| 2 | **냥무라비** (삼각 삿갓 사무라이 강아지) | `#D62828` | ⚡ 일섬!! — 번개 베기 섬광과 함께 선두 앞으로 순간이동 (이미 1등이 들어왔으면 2등으로!) | 😴 평소엔 명상 중 / 또 잠듦... — 눈 감고 제자리걸음 |
| 3 | **시뚱바** (노란 먹보) | `#F4B400` | 🌀 떼굴떼굴! — 발 걸려 넘어져 공처럼 굴러가며 폭풍 가속 | 🍖 냠냠... — 먹이 먹느라 멈춘다 |
| 4 | **람쥐썬더** (토르 망치) | `#4361EE` + `#FFD166` | ⚡ 번개 돌진! — 번개 타고 공중에 떠서 망치 잡고 날아간다 | 🕺 폼 잡는 중... — 멋진 포즈 잡느라 주춤 |
| 5 | **거북킹** (초록 거북) | `#2A9D8F` | 🚀 로켓 점화!! — 등껍질 로켓으로 하늘을 뚫고 날아간다 | 🔄 어억 뒤집힘... — 뒤집혀서 버둥거림 |
| 6 | **치즈팡** (통통 치즈 고양이) | `#F77F00` | 💥 우다다 폭발!! — 우다다 모드로 무적 질주 | 😱 깜짝이야! — 앞사람이 낸 소리에 놀라 제자리 점프 |
| 7 | **카피바라떼** (머리 위 귤) | `#4ECDC4` | 🍊 귤 떨어져!! — 귤이 떨어지기 직전 공포의 100m 질주 | 🍃 평온 산책 — 세상 평온하게 느릿느릿 |
| 8 | **펭귄총사** (뒤뚱 펭귄) | `#1D70B8` | 🐧 배 슬라이딩~ — 배로 빙판처럼 쭉 미끄러진다 | ❓ 어? 너무 갔네... — 너무 미끄러져 코스 이탈 |

- 모든 필살기·단점은 **레이스 시작 시 확률 굴림**을 통과해야만 터집니다. 어떤 판은 평범하게 달리고, 어떤 판은 필살기 대역전, 어떤 판은 패널티 자멸!
- 캐릭터 벡터 아트는 `lib/widgets/racer_art.dart` 의 `RacerPainter`(CustomPainter)가 그립니다 — 비글 긴 귀, 삿갓+칼집, 먹보 입, 토르 망치+번개, 등껍질 로켓, 치즈 구멍+고양이 귀, 머리 위 귤, 펭귄 날개/부리.

### ⚖️ 공정한 순위 구조 (`lib/services/race_engine.dart`)

- 레이스 시작 시 **Fisher–Yates 무편향 셔플(rng)** 로 최종 순위(`finalOrder`)를 먼저 확정 →
  **모든 캐릭터의 우승·꼴찌(`HEY LOSER!`) 확률이 수학적으로 정확히 1/8 = 12.5%**.
- `finalOrder` 순서대로 완주 시각(1등 ~23.5–25.5초, 간격 랜덤)을 배정하고, 각 주자는 **목표 페이스 곡선 + 비례 제어**로 달립니다.
  확률 발동한 필살기/패널티가 그 위에서 가속·정지·역전 드라마를 만들고, 완주 시각에 맞춰 미세 보정(time-warp)되어 **자기 확정 순위·시각에 정확히 결승선을 통과**합니다.
- **완주 확정(finishTime 기록)된 주자의 순위는 어떤 스킬로도 덮어쓸 수 없습니다.**
  이미 1등이 들어온 뒤 냥무라비의 `일섬`이 터지면, 미완주 선두 앞으로 파고들어 "현재 시각"으로 완주 → 자연스럽게 2등이 됩니다.

### Monte Carlo 검증 (10,000판, `tools/race_engine_monte_carlo.py`)

`race_engine.dart` 와 동일한 수식/상수/난수 순서를 옮긴 파이썬 스크립트입니다.

```bash
python3 tools/race_engine_monte_carlo.py --races 10000
```

| 캐릭터 | 우승률 | 꼴찌율 | TOP3율 |
|---|---|---|---|
| 다비 (dabi) | 12.52% | 12.50% | 37.58% |
| 냥무라비 (nyangmurabi) | 12.85% | 12.50% | 37.65% |
| 시뚱바 (sittungba) | 12.50% | 12.50% | 37.41% |
| 람쥐썬더 (ramjwi) | 12.65% | 12.50% | 37.59% |
| 거북킹 (geobukking) | 12.49% | 12.50% | 37.71% |
| 치즈팡 (cheezepang) | 12.29% | 12.50% | 37.43% |
| 카피바라떼 (capybaratte) | 12.33% | 12.50% | 37.10% |
| 펭귄총사 (penguin) | 12.37% | 12.50% | 37.53% |

- 우승률 범위 **12.29% ~ 12.85%** (12.50% 대비 최대 편차 0.35%p = 표본 오차)
- 꼴찌율 8명 모두 **12.50%**
- 평균 1등 완주 24.50초 / 평균 마지막 완주 26.80초 / 평균 격차 2.30초 / 평균 리더 교체 14.7회
- 결과 JSON: `tools/monte_carlo_10000_result.json`

---

## 4. 프로젝트 구조

```
hey_loser/
├── .github/workflows/build-apk.yml   # GitHub Actions APK 빌드
├── pubspec.yaml                       # 의존성: flutter 만 (플러그인 0개) + 폰트(Jua, Barlow Condensed)
├── assets/fonts/                      # Jua, BarlowCondensed (+ OFL 라이선스)
├── android/                           # package com.heyloser.app, 딥링크 heyloser://room, MainActivity.kt(공유/딥링크 채널)
├── lib/
│   ├── main.dart
│   ├── models/
│   │   ├── character.dart             # 8인 캐릭터 정의 (이름·색·성격·필살기·단점·아트 종류)
│   │   ├── app_user.dart              # 로그인 사용자 프로필
│   │   ├── player_slot.dart           # 대기실 슬롯
│   │   ├── room.dart                  # 방 상태/전원 레디 조건
│   │   └── race_models.dart           # 참가자·이벤트·순위표 모델
│   ├── services/
│   │   ├── race_engine.dart           # 경주 시뮬레이션 (공정 순위 + 페이스 제어 + 이벤트)
│   │   ├── room_service.dart          # RoomService 인터페이스 + LocalRoomService(기본)
│   │   ├── firebase_room_service.dart.example   # Firebase Realtime DB 어댑터 슬롯
│   │   ├── auth_service.dart          # AuthService + DemoKakaoAuthService + KakaoAuthService 슬롯
│   │   ├── invite_service.dart        # 딥링크/공유/클립보드 + KakaoInviteHook 슬롯
│   │   └── room_helpers.dart          # 봇 채우기 / 출전자 변환
│   ├── screens/
│   │   ├── welcome_screen.dart        # 온보딩 + "카카오로 3초 만에 시작하기"
│   │   ├── home_screen.dart           # 방 목록 / 방 만들기 / 코드 입장 / 빠른 연습
│   │   ├── lobby_screen.dart          # 대기실 (슬롯·레디·봇·초대·자동 카운트다운)
│   │   ├── race_screen.dart           # 실시간 레이스 (트랙 + 순위 보드 + 이벤트 팝업)
│   │   └── result_screen.dart         # 우승 왕관/콘페티 + HEY LOSER! 도장 + 순위표
│   ├── widgets/
│   │   ├── racer_art.dart             # CustomPainter 8인 벡터 아트 + 아바타 + 스프라이트
│   │   ├── race_track.dart            # 트랙 페인터 + 스킬 연출
│   │   ├── live_rank_board.dart       # 실시간 순위 전광판
│   │   ├── character_picker_sheet.dart# 캐릭터 선택 시트
│   │   ├── countdown_overlay.dart     # 3·2·1·출발!
│   │   └── confetti_overlay.dart      # 콘페티
│   ├── theme/app_theme.dart
│   └── utils/num_utils.dart
├── test/race_engine_test.dart         # 결정론·순위 락·공정성 단위 테스트
└── tools/race_engine_monte_carlo.py   # Monte Carlo 검증 스크립트
```

### 로컬에서 빌드하기 (Flutter 3.24.5 + Java 17 설치된 PC)

```bash
flutter create --platforms=android --org com.heyloser --project-name hey_loser .   # 최초 1회 (gradlew 등 보강)
flutter pub get
flutter run                 # 디버그 실행
flutter build apk --release # build/app/outputs/flutter-apk/app-release.apk
```

---

## 5. 카카오톡 로그인 연결 (Kakao Developers 콘솔)

첫 APK는 키 없이 동작하는 **데모 카카오 로그인**(닉네임·아바타 자동 발급/수정)으로 빌드되어 있습니다.
실제 카카오 로그인으로 전환하려면 아래 순서대로 진행하세요.

### ① 카카오 Developers 에서 앱 생성

1. <https://developers.kakao.com> 로그인 → **내 애플리케이션 → 애플리케이션 추가하기**
2. 앱 이름 `헤이루저`, 사업자/개인 정보 입력 후 저장
3. **앱 키** 화면에서 **네이티브 앱 키** 메모 (Android 앱에서 사용)

### ② Android 패키지명 + 키 해시 등록

1. **플랫폼 → Android 플랫폼 등록**
   - 패키지명: `com.heyloser.app`
   - 마켓 등록은 선택(플레이 스토어 배포 시)
2. **키 해시** 등록 (Kakao SDK 는 키 해시가 맞아야 카카오톡 로그인이 됩니다)
   - **디버그 키 해시** (로컬 디버그 빌드):
     ```bash
     keytool -exportcert -alias androiddebugkey -keystore ~/.android/debug.keystore \
       -storepass android -keypass android | openssl sha1 -binary | openssl base64
     ```
     (macOS/Linux 기본 디버그 키스토어 경로는 `~/.android/debug.keystore`)
   - **릴리스 키 해시**: 현재 워크플로 APK는 debug keystore 로 서명되므로 위 디버그 키 해시와 동일합니다.
     별도 릴리스 키스토어를 쓰게 되면 그 keystore 로 같은 명령을 실행해 해시를 등록하세요.
     ```bash
     keytool -exportcert -alias <keyAlias> -keystore <key.jks> | openssl sha1 -binary | openssl base64
     ```
   - 콘솔: **플랫폼 → Android → 키 해시**에 추가 (여러 개 등록 가능)

### ③ 카카오 로그인 활성화 + 동의 항목

1. **제품 설정 → 카카오 로그인 → 활성화 설정 ON**
2. **동의 항목** 에서 아래를 설정:
   - **닉네임** (`profile_nickname`) — 필수 동의
   - **프로필 사진** (`profile_image`) — 선택 동의 (원하면)
3. (선택) 카카오톡 공유를 쓰려면 **제품 설정 → 카카오톡 공유(메시지)** 도 활성화하고,
   **카카오 로그인 → Redirect URI** 는 `kakao_flutter_sdk_user` Android SDK 방식에서는 비워도 됩니다.

### ④ 네이티브 앱 키 입력 + 코드 활성화

1. `android/app/src/main/AndroidManifest.xml` 의 `<application>` 안에 추가:
   ```xml
   <meta-data
       android:name="com.kakao.sdk.AppKey"
       android:value="YOUR_NATIVE_APP_KEY"/>
   ```
   (문자열 리소스로 빼려면 `android/app/src/main/res/values/strings.xml` 에
   `<string name="kakao_app_key">YOUR_NATIVE_APP_KEY</string>` 후 `@string/kakao_app_key`)
2. `pubspec.yaml` 에 카카오 SDK 추가:
   ```yaml
   dependencies:
     kakao_flutter_sdk_user: ^1.9.5
   ```
3. `lib/main.dart` 에 초기화 추가:
   ```dart
   import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
   // main() 안:
   KakaoSdk.init(nativeAppKey: 'YOUR_NATIVE_APP_KEY');
   ```
4. `lib/services/auth_service.dart` 의 `KakaoAuthService.signInWithKakao()` 안 주석을 활성화하고,
   같은 파일 `AuthServiceFactory.create()` 를 `return KakaoAuthService();` 로 변경.
5. (카카오톡으로 직접 공유까지) `lib/services/invite_service.dart` 의 `KakaoInviteHook.shareRoomToKakao()` 주석을 활성화하고
   대기실 `_shareInvite()` 에서 먼저 호출하도록 연결.

> 키가 없거나 실패하면 기존 데모 로그인/Android 공유 시트/클립보드로 자연스럽게 대체되도록 설계되어 있습니다.

---

## 6. Firebase Realtime Database 실시간 멀티플레이 연결

기본은 기기 안에서 8인(나 1 + 봇 7) 레이스를 100% 즐기는 `LocalRoomService` 입니다.
여러 기기에서 같은 방 직인 실시간 멀티로 확장하는 절차:

1. **Firebase 콘솔** (<https://console.firebase.google.com>) → 프로젝트 만들기 → **Android 앱 추가**
   - 패키지명: `com.heyloser.app`
   - `google-services.json` 다운로드 → `android/app/google-services.json` 에 저장
2. 콘솔 **Realtime Database** 생성 (테스트 모드로 시작)
3. `pubspec.yaml` 에 추가:
   ```yaml
   dependencies:
     firebase_core: ^3.3.0
     firebase_database: ^11.0.3
   ```
4. `android/settings.gradle` 의 `plugins` 블록에 추가:
   ```groovy
   id "com.google.gms.google-services" version "4.4.2" apply false
   ```
   `android/app/build.gradle` 의 `plugins` 블록에 추가:
   ```groovy
   id "com.google.gms.google-services"
   ```
5. `lib/services/firebase_room_service.dart.example` 를 `firebase_room_service.dart` 로 복사(확장자 변경) 후 주석 해제
6. `lib/main.dart` 에서 `await Firebase.initializeApp(); runApp(...)` 호출
7. `lib/services/room_service.dart` 의 `RoomServiceFactory.create()` 가
   `return FirebaseRoomService();` 를 반환하도록 변경
8. 보안 규칙 예시 (테스트 후 콘솔에서 설정):
   ```json
   {
     "rules": {
       "rooms": {
         "$code": {
           ".read": true,
           ".write": true
         }
       }
     }
   }
   ```

DB 구조: `/rooms/{roomCode}/name, stake, seed, excludeEmpty, updatedAt` + `/rooms/{roomCode}/slots/{0..7}/{characterId, nickname, isReady, isBot, isHost}`

---

## 7. 참고

- **방 코드 / 초대**: 대기실의 방 코드 복사, `카톡으로 친구 초대`(Android 공유 시트 → 카카오톡 선택), 초대 링크 `heyloser://room?id=XXXX`(앱 설치 시 딥링크로 방 코드 자동 입력).
- **오프라인 플레이**: 네트워크 없이도 홈 → 방 만들기/빠른 연습으로 끝까지 플레이 가능.
- **라이선스**: 번들 폰트 Jua / Barlow Condensed 는 SIL Open Font License (`assets/fonts/OFL-*.txt`).

---

## v2.0 — 3D 실사 캐릭터 · 필살기 컷신 · 폭주 중계 (2026-12-26)

- **3D 실사 캐릭터 8종**: `assets/v2/chars/{id}.webp` (512×512 WebP) — 캐릭터 선택/로비/트랙/결과 화면 전면 적용 (`CharacterAvatar` · `RacerSprite` 가 `Image.asset` 사용, 로드 실패 시에만 기존 벡터 아트로 fallback).
- **필살기 컷신 8종 (3초, 960×540, 24fps, 소리 포함, 각 <550KB)**: `assets/v2/cutscenes/{id}.mp4`
  - `dabi.mp4` 헬리콥터 귀 이륙 · `nyangmurabi.mp4` 벽력일섬 v2 · `sittungba.mp4` 떼굴떼굴 볼링공 · `ramjwi.mp4` 번개 구름 서핑 · `geobukking.mp4` 쌍로켓 질주 · `cheezepang.mp4` 우다다 · `capybaratte.mp4` 황금 귤 파도 · `penguin.mp4` 배 슬라이딩
- **폭주 캐스터 + 무덤덤 해설 중계 11종 (64kbps mono)**: `assets/v2/audio/*.mp3`
  - `opening` · `dabi_ult` · `dabi_pen` · `{id}_ult` ×8 · `finish_loser`
  - 목소리: 캐스터 `ko-kr-podcaster-9` / 해설 `ko-kr-storyteller-1`, `rubberband tempo=1.22 pitch=1.06 formant=shifted` + `loudnorm I=-14`
- **경기 연출 (`lib/screens/race_screen.dart`, `lib/widgets/cutscene_overlay.dart`, `lib/services/media_service.dart`)**
  - 출발 → `opening.mp3`
  - 필살기/일섬 이벤트 → 화면 중앙 대형 오버레이로 3초 컷신 자동 재생 + `{id}_ult.mp3` 동시 재생, **건너뛰기** 버튼, 재생 실패 시 3D 캐릭터 이미지로 fallback
  - 같은 캐릭터 컷신은 한 경기에 1회, 최소 3.6초 간격으로 제한(과다 재생 방지)
  - 다비 패널티(`pen_dabi`) → `dabi_pen.mp3`, 마지막 주자 완주 → `finish_loser.mp3` (결과 화면까지 이어짐)
  - 경기 화면 상단 🔊 버튼으로 중계 소리 on/off
- **공정성**: `lib/services/race_engine.dart`(Fisher–Yates 무편향 셔플)는 **수정하지 않음** — 우승/꼴찌 확률 12.5% 유지.
- **패키지**: `video_player ^2.9.2` · `audioplayers ^6.1.0` (Flutter 3.24.5 / Dart 3.5.4 에서 각각 2.9.5+2.7.16, 6.4.0+5.2.0 으로 해석됨).
