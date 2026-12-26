/// v2.0 에셋 경로 모음 — 3D 실사 캐릭터(webp), 필살기 컷신(mp4), 중계 음성(mp3)
class RacerAssets {
  RacerAssets._();

  /// 3D 실사 캐릭터 이미지 (512x512 WebP) — assets/v2/chars/{id}.webp
  static String charPath(String characterId) => 'assets/v2/chars/$characterId.webp';

  /// 필살기 컷신 (960x540, 3초, 소리 포함) — assets/v2/cutscenes/{id}.mp4
  ///  - dabi.mp4 = 헬리콥터 귀 이륙, nyangmurabi.mp4 = 벽력일섬 v2
  static String cutscenePath(String characterId) => 'assets/v2/cutscenes/$characterId.mp4';

  /// 중계 음성 클립 (64kbps mono) — assets/v2/audio/{clip}.mp3
  /// (audioplayers 의 AssetSource 는 'assets/' 접두사를 뗀 'v2/audio/...' 상대 경로를 받습니다)
  static String audioAssetKey(String clip) => 'v2/audio/$clip.mp3';

  /// 필살기 컷신 + 폭주 캐스터 중계가 준비된 캐릭터 (8인 전원)
  static const Map<String, String> cutsceneAudioClip = <String, String>{
    'dabi': 'dabi_ult',
    'nyangmurabi': 'nyangmurabi_ult',
    'sittungba': 'sittungba_ult',
    'ramjwi': 'ramjwi_ult',
    'geobukking': 'geobukking_ult',
    'cheezepang': 'cheezepang_ult',
    'capybaratte': 'capybaratte_ult',
    'penguin': 'penguin_ult',
  };

  static bool hasCutscene(String characterId) => cutsceneAudioClip.containsKey(characterId);
}
