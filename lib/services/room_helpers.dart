import '../models/character.dart';
import '../models/player_slot.dart';
import '../models/race_models.dart';
import '../models/room.dart';
import 'auth_service.dart';

/// 봇 닉네임 후보
const List<String> kBotNames = <String>[
  '쫄보킹', '야근왕', '치킨셔틀', '번개질주', '느긋한삶', '운빨대장', '뒷심장인', '스퍼트요정',
  '월요병', '퇴근러', '아아중독', '당첨금', '귤도둑', '뚱냥이', '뒤뚱대장', '거북이말',
];

/// 현재 로그인한 사용자의 닉네임 (데모/카카오 공통)
String myDefaultNickname() => AuthServiceFactory.instance.currentUser?.nickname ?? '나';

/// 빈 자리를 봇으로 채운 새 [Room] 반환 (남은 캐릭터에서 무작위 순서로 배정)
Room fillEmptySlotsWithBots(Room room) {
  final Set<String?> usedChars =
      room.slots.where((PlayerSlot s) => s.isFilled).map((PlayerSlot s) => s.characterId).toSet();
  final List<RacerCharacter> freeChars =
      RacerCharacter.all.where((RacerCharacter c) => !usedChars.contains(c.id)).toList();
  final List<String> freeNames = List<String>.of(kBotNames)
    ..removeWhere((String n) => room.slots.any((PlayerSlot s) => s.nickname == n));
  int ci = 0;
  final List<PlayerSlot> slots = <PlayerSlot>[];
  for (final PlayerSlot s in room.slots) {
    if (s.isFilled || ci >= freeChars.length) {
      slots.add(s);
      continue;
    }
    final RacerCharacter c = freeChars[ci++];
    final String name = freeNames.isNotEmpty ? freeNames.removeAt(0) : '${c.name}봇';
    slots.add(s.copyWith(characterId: c.id, nickname: name, isBot: true, isReady: true));
  }
  return room.copyWith(slots: slots);
}

/// 방의 채워진 자리 → 레이스 출전자 목록
List<RaceParticipant> participantsOf(Room room) {
  return room.slots.where((PlayerSlot s) => s.isFilled).map((PlayerSlot s) {
    return RaceParticipant(
      slotIndex: s.index,
      nickname: s.displayName,
      characterId: s.characterId!,
      isBot: s.isBot,
    );
  }).toList();
}
