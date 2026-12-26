import 'character.dart';

/// 대기실의 8개 캐릭터 슬롯 하나
class PlayerSlot {
  final int index; // 0 ~ 7
  final String? characterId; // null 이면 빈 자리
  final String nickname;
  final bool isReady;
  final bool isBot;
  final bool isHost;

  const PlayerSlot({
    required this.index,
    this.characterId,
    this.nickname = '',
    this.isReady = false,
    this.isBot = false,
    this.isHost = false,
  });

  bool get isFilled => characterId != null;

  RacerCharacter? get character => RacerCharacter.byId(characterId);

  String get displayName {
    final String trimmed = nickname.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return character?.name ?? '참가자 ${index + 1}';
  }

  PlayerSlot copyWith({
    String? characterId,
    bool clearCharacter = false,
    String? nickname,
    bool? isReady,
    bool? isBot,
    bool? isHost,
  }) {
    return PlayerSlot(
      index: index,
      characterId: clearCharacter ? null : (characterId ?? this.characterId),
      nickname: nickname ?? this.nickname,
      isReady: isReady ?? this.isReady,
      isBot: isBot ?? this.isBot,
      isHost: isHost ?? this.isHost,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'index': index,
        'characterId': characterId,
        'nickname': nickname,
        'isReady': isReady,
        'isBot': isBot,
        'isHost': isHost,
      };

  factory PlayerSlot.fromJson(int index, Map<String, dynamic> json) {
    return PlayerSlot(
      index: index,
      characterId: json['characterId'] as String?,
      nickname: json['nickname'] as String? ?? '',
      isReady: json['isReady'] as bool? ?? false,
      isBot: json['isBot'] as bool? ?? false,
      isHost: json['isHost'] as bool? ?? false,
    );
  }
}
