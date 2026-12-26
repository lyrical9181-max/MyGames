import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';

/// 로그인 추상화.
///
/// - 지금(첫 APK): `DemoKakaoAuthService` — 카카오 SDK 키 없이도 "카카오로 3초 만에 시작하기"
///   버튼으로 닉네임·아바타를 자동 발급/수정할 수 있습니다.
/// - 추후: `KakaoAuthService` (kakao_flutter_sdk_user 연결 슬롯 — 아래 클래스의 주석 코드 참고).
abstract class AuthService {
  AppUser? get currentUser;

  ValueNotifier<AppUser?> get userNotifier;

  bool get isSignedIn => currentUser != null;

  /// 카카오 로그인(또는 데모 로그인)
  Future<AppUser> signInWithKakao();

  /// 닉네임 / 아바타 수정
  Future<void> updateProfile({String? nickname, String? avatarEmoji, int? avatarColorValue});

  Future<void> signOut();
}

/// AuthService 팩토리 — kakao_flutter_sdk_user 연결 후 [create]의 반환값만 바꾸면 됩니다.
class AuthServiceFactory {
  AuthServiceFactory._();

  static AuthService? _instance;

  static AuthService get instance => _instance ??= create();

  static AuthService create() {
    // TODO(kakao): kakao_flutter_sdk_user 의존성 추가 + KakaoSdk.init(nativeAppKey: ...) 후
    //   `return KakaoAuthService();` 로 교체하세요.
    return DemoKakaoAuthService();
  }

  static void setInstanceForTest(AuthService? service) {
    _instance = service;
  }
}

/// 데모 카카오 로그인 서비스.
/// 실제 카카오 서버 없이도 닉네임·아바타를 자동 발급하고 수정할 수 있습니다.
/// (메모리 보관 — 추후 shared_preferences 로 영구 저장 가능)
class DemoKakaoAuthService implements AuthService {
  AppUser? _user;
  final ValueNotifier<AppUser?> _notifier = ValueNotifier<AppUser?>(null);
  final Random _random = Random();

  static const List<String> _nickPrefix = <String>[
    '달리는', '배고픈', '느긋한', '폭주', '엎치락', '뒤치락', '귤먹는', '천둥', '뒤뚱', '야광',
  ];
  static const List<String> _nickSuffix = <String>[
    '비글', '사무라이', '먹보', '챔피언', '거북', '치즈냥', '카피바라', '펭귄', '망치', '로켓',
  ];
  static const List<String> avatarEmojis = <String>['🏇', '🐶', '⚔️', '🐱', '🐢', '🐧', '🐿️', '🦫'];
  static const List<int> avatarColors = <int>[
    0xFFFEE500, 0xFFF77F00, 0xFF4361EE, 0xFF2A9D8F, 0xFF4ECDC4, 0xFFD62828, 0xFF8B5A2B, 0xFF9B6BFF,
  ];

  @override
  AppUser? get currentUser => _user;

  @override
  ValueNotifier<AppUser?> get userNotifier => _notifier;

  @override
  bool get isSignedIn => _user != null;

  String _randomNickname() {
    final String a = _nickPrefix[_random.nextInt(_nickPrefix.length)];
    final String b = _nickSuffix[_random.nextInt(_nickSuffix.length)];
    final int num = 100 + _random.nextInt(900);
    return '$a$b$num';
  }

  @override
  Future<AppUser> signInWithKakao() async {
    // 카카오 로그인 화면이 뜨는 느낌의 짧은 지연
    await Future<void>.delayed(const Duration(milliseconds: 420));
    _user ??= AppUser(
      id: 'demo-kakao-${DateTime.now().millisecondsSinceEpoch}',
      nickname: _randomNickname(),
      avatarEmoji: avatarEmojis[_random.nextInt(avatarEmojis.length)],
      avatarColorValue: avatarColors[_random.nextInt(avatarColors.length)],
      provider: 'demo-kakao',
    );
    _notifier.value = _user;
    return _user!;
  }

  @override
  Future<void> updateProfile({String? nickname, String? avatarEmoji, int? avatarColorValue}) async {
    final AppUser? cur = _user;
    if (cur == null) return;
    final String nick = (nickname ?? cur.nickname).trim();
    _user = cur.copyWith(
      nickname: nick.isEmpty ? cur.nickname : nick,
      avatarEmoji: avatarEmoji ?? cur.avatarEmoji,
      avatarColorValue: avatarColorValue ?? cur.avatarColorValue,
    );
    _notifier.value = _user;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _notifier.value = null;
  }
}

/// ─────────────────────────────────────────────────────────────────────────────
/// [KakaoAuthService — 실제 카카오 로그인 연동 슬롯]
///
/// 1) pubspec.yaml 에 추가:
///      dependencies:
///        kakao_flutter_sdk_user: ^1.9.5      # (또는 kakao_flutter_sdk: ^1.9.5)
/// 2) main() 에서 초기화:
///      KakaoSdk.init(nativeAppKey: 'YOUR_NATIVE_APP_KEY');
/// 3) android/app/src/main/AndroidManifest.xml 의 <application> 안에 추가:
///      <meta-data android:name="com.kakao.sdk.AppKey"
///                 android:value="YOUR_NATIVE_APP_KEY"/>
/// 4) Android 키 해시 등록 (README 의 '카카오 로그인 연결' 참고)
/// 5) AuthServiceFactory.create() 에서 이 클래스를 반환하도록 교체.
///
/// 아래 signInWithKakao() 안의 주석을 그대로 활성화하면 됩니다.
/// ─────────────────────────────────────────────────────────────────────────────
class KakaoAuthService implements AuthService {
  AppUser? _user;
  final ValueNotifier<AppUser?> _notifier = ValueNotifier<AppUser?>(null);

  @override
  AppUser? get currentUser => _user;

  @override
  ValueNotifier<AppUser?> get userNotifier => _notifier;

  @override
  bool get isSignedIn => _user != null;

  @override
  Future<AppUser> signInWithKakao() async {
    // ── kakao_flutter_sdk_user 연결 후 아래 주석을 활성화하세요 ──
    // import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
    //
    // if (await isKakaoTalkInstalled()) {
    //   await UserApi.instance.loginWithKakaoTalk();
    // } else {
    //   await UserApi.instance.loginWithKakaoAccount();
    // }
    // final User kakaoUser = await UserApi.instance.me();
    // final String nickname = kakaoUser.kakaoAccount?.profile?.nickname ?? '카카오러';
    // final String? profileImage = kakaoUser.kakaoAccount?.profile?.profileImageUrl;
    // final AppUser user = AppUser(
    //   id: 'kakao-${kakaoUser.id}',
    //   nickname: nickname,
    //   avatarEmoji: '🏇',
    //   avatarColorValue: 0xFFFEE500,
    //   provider: 'kakao',
    // );
    // _user = user;
    // _notifier.value = user;
    // return user;
    throw UnimplementedError(
      'KakaoAuthService 는 kakao_flutter_sdk_user 연결 후 사용할 수 있어요. '
      '지금은 DemoKakaoAuthService 를 사용하세요.',
    );
  }

  @override
  Future<void> updateProfile({String? nickname, String? avatarEmoji, int? avatarColorValue}) async {
    final AppUser? cur = _user;
    if (cur == null) return;
    _user = cur.copyWith(
      nickname: (nickname ?? cur.nickname).trim().isEmpty ? cur.nickname : nickname!.trim(),
      avatarEmoji: avatarEmoji ?? cur.avatarEmoji,
      avatarColorValue: avatarColorValue ?? cur.avatarColorValue,
    );
    _notifier.value = _user;
  }

  @override
  Future<void> signOut() async {
    // await UserApi.instance.logout();
    _user = null;
    _notifier.value = null;
  }
}
