import 'package:audioplayers/audioplayers.dart';

import '../widgets/racer_assets.dart';

/// v2.0 중계 음성 재생기 — 폭주 캐스터/무덤덤 해설 mp3 클립을 한 번에 하나씩 재생합니다.
///
/// - 어떤 오류(에셋 누락, 오디오 포커스, 에뮬레이터 등)가 나도 절대 크래시하지 않고 조용히 무시합니다.
/// - [enabled] 를 끄면 즉시 정지하고 이후 요청도 무시합니다 (경기 화면의 🔊 버튼).
class HeyLoserMedia {
  HeyLoserMedia._();

  static AudioPlayer? _player;
  static bool enabled = true;

  static AudioPlayer get _p {
    _player ??= AudioPlayer(playerId: 'heyloser_voice');
    return _player!;
  }

  /// 앱 시작 시 1회 호출 (오디오 모드 설정)
  static Future<void> init() async {
    try {
      final AudioPlayer p = _p;
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setPlayerMode(PlayerMode.mediaPlayer);
      await p.setVolume(1.0);
    } catch (_) {
      // 무시 — 재생 시 다시 시도
    }
  }

  /// 클립 이름(예: 'opening', 'dabi_ult', 'dabi_pen', 'finish_loser') 재생
  static Future<void> play(String clip) async {
    if (!enabled) return;
    try {
      final AudioPlayer p = _p;
      await p.stop();
      await p.play(AssetSource(RacerAssets.audioAssetKey(clip)), volume: 1.0);
    } catch (_) {
      // 재생 실패해도 게임 진행에는 영향 없음
    }
  }

  static Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {
      // 무시
    }
  }

  static Future<void> setEnabled(bool value) async {
    enabled = value;
    if (!value) await stop();
  }

  static Future<void> dispose() async {
    try {
      await _player?.dispose();
    } catch (_) {
      // 무시
    }
    _player = null;
  }
}
