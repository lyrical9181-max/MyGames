import 'character.dart';

/// 레이스에 출전하는 주자 1명
class RaceParticipant {
  final int slotIndex;
  final String nickname;
  final String characterId;
  final bool isBot;

  const RaceParticipant({
    required this.slotIndex,
    required this.nickname,
    required this.characterId,
    this.isBot = false,
  });

  RacerCharacter get character => RacerCharacter.byId(characterId) ?? RacerCharacter.all.first;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'slotIndex': slotIndex,
        'nickname': nickname,
        'characterId': characterId,
        'isBot': isBot,
      };

  factory RaceParticipant.fromJson(Map<String, dynamic> json) {
    return RaceParticipant(
      slotIndex: (json['slotIndex'] as num?)?.toInt() ?? 0,
      nickname: json['nickname'] as String? ?? '참가자',
      characterId: json['characterId'] as String? ?? RacerCharacter.all.first.id,
      isBot: json['isBot'] as bool? ?? false,
    );
  }
}

/// 경주 중 발생한 이벤트 분류
enum RaceEventKind { generic, skill, penalty, startle, issen }

/// 경주 중 발생한 이벤트 1건 (속도 보정 + 연출 정보)
class RaceEvent {
  final double time; // 레이스 시작(0초) 기준 발생 시각(초)
  final int racerIndex; // participants 인덱스
  final RaceEventKind kind;
  final String code; // 'skill_dabi', 'pen_dabi', 'issen', 'boost', ...
  final String emoji;
  final String title; // 예: '펄럭펄럭 비행!'
  final bool isGood;
  final double speedMultiplier; // 지속 시간 동안 적용되는 속도 배율
  final double duration; // 지속(초)
  final String? effect; // 연출 키: fly/pee/flash/roll/snack/thunder/pose/rocket/flip/udada/jump/citrus/stroll/slide/offtrack/banana/zzz
  final double? jumpMeters; // 일섬: 순간이동 거리(연출 참고용)

  const RaceEvent({
    required this.time,
    required this.racerIndex,
    required this.kind,
    required this.code,
    required this.emoji,
    required this.title,
    required this.isGood,
    required this.speedMultiplier,
    required this.duration,
    this.effect,
    this.jumpMeters,
  });
}

/// 최종 순위표 한 줄
class RaceEntry {
  final int rank; // 1부터 시작
  final int racerIndex;
  final RaceParticipant participant;
  final double finishTime; // 완주 기록(초)

  const RaceEntry({
    required this.rank,
    required this.racerIndex,
    required this.participant,
    required this.finishTime,
  });
}
