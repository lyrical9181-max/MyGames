import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 초대/딥링크/공유 서비스.
///
/// - 딥링크: `heyloser://room?id=XXXX` (AndroidManifest intent-filter + MainActivity.kt)
/// - 공유: 네이티브 MethodChannel(`shareText`) → Android 공유 시트(카카오톡 선택 가능),
///         실패 시 Clipboard 복사로 자동 대체 (플러그인 의존성 0개)
/// - 카카오 SDK 직접 연동 자리는 아래 [KakaoInviteHook] 참고
class InviteService {
  InviteService._();

  static final InviteService instance = InviteService._();

  static const MethodChannel _channel = MethodChannel('com.heyloser.app/native');
  static const String deepLinkScheme = 'heyloser';

  /// 앱으로 들어온 초대 방 코드 (홈 화면이 listen)
  final ValueNotifier<String?> incomingRoomCode = ValueNotifier<String?>(null);

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onNewLink' && call.arguments is String) {
        final String? code = extractRoomCode(call.arguments as String);
        if (code != null) incomingRoomCode.value = code;
      }
      return null;
    });
    try {
      final String? link = await _channel.invokeMethod<String>('getInitialLink');
      final String? code = extractRoomCode(link);
      if (code != null) incomingRoomCode.value = code;
    } on MissingPluginException {
      // iOS/데스크톱/테스트 환경: 딥링크 없음
    } catch (_) {
      // 무시
    }
  }

  String deepLinkFor(String roomCode) => '$deepLinkScheme://room?id=$roomCode';

  String buildInviteText({
    required String roomCode,
    required String roomName,
    required String stake,
  }) {
    return '🏇 헤이루저 — 8인 경마 파티에 초대합니다!\n'
        '방 이름: $roomName\n'
        '오늘의 벌칙: $stake\n'
        '방 코드: $roomCode\n\n'
        '▶ 앱에서 [방 코드로 입장] → $roomCode 입력!\n'
        '▶ 또는 이 링크로 바로 입장: ${deepLinkFor(roomCode)}';
  }

  /// `heyloser://room?id=XXXX` 또는 4자리 코드 문자열에서 방 코드 추출
  String? extractRoomCode(String? raw) {
    if (raw == null) return null;
    final String trimmed = raw.trim();
    if (RegExp(r'^[A-Za-z0-9]{4}$').hasMatch(trimmed)) return trimmed.toUpperCase();
    try {
      final Uri uri = Uri.parse(trimmed);
      final String? id = uri.queryParameters['id'] ?? uri.queryParameters['code'];
      if (id != null && RegExp(r'^[A-Za-z0-9]{4}$').hasMatch(id)) return id.toUpperCase();
      if (uri.pathSegments.isNotEmpty) {
        final String seg = uri.pathSegments.last;
        if (RegExp(r'^[A-Za-z0-9]{4}$').hasMatch(seg)) return seg.toUpperCase();
      }
    } catch (_) {
      // 파싱 실패
    }
    return null;
  }

  /// Android 네이티브 공유 시트(카카오톡 등) 띄우기. 성공 시 true.
  Future<bool> shareWithAndroidSheet(String text, {String title = '헤이루저 초대'}) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>(
        'shareText',
        <String, dynamic>{'text': text, 'title': title},
      );
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }
}

/// ─────────────────────────────────────────────────────────────────────────────
/// [Kakao SDK 초대 연동 자리 — 추후]
///
/// 1) pubspec.yaml 에 추가: `kakao_flutter_sdk_share` (또는 `kakao_flutter_sdk`)
/// 2) main() 에서 `KakaoSdk.init(nativeAppKey: 'YOUR_NATIVE_APP_KEY');` (auth_service.dart 참고)
/// 3) 아래 shareRoomToKakao() 주석 코드를 활성화하고, 대기실의 '카톡으로 친구 초대'
///    버튼에서 `InviteService.instance.shareWithAndroidSheet(...)` 전에 호출하세요.
///    (카카오톡이 설치되어 있지 않거나 실패하면 지금의 공유 시트/클립보드로 자연스럽게 대체됩니다.)
/// ─────────────────────────────────────────────────────────────────────────────
class KakaoInviteHook {
  KakaoInviteHook._();

  static Future<bool> shareRoomToKakao({
    required String roomCode,
    required String roomName,
    required String stake,
  }) async {
    // final String text = InviteService.instance.buildInviteText(
    //   roomCode: roomCode, roomName: roomName, stake: stake);
    // await ShareClient.instance.shareText(
    //   text: text,
    //   url: Uri.parse(InviteService.instance.deepLinkFor(roomCode)),
    // );
    // return true;
    return false;
  }
}
