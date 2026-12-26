import 'package:flutter/material.dart';

/// 캐릭터별 벡터 아트 종류 (lib/widgets/racer_art.dart 의 CustomPainter 가 사용)
enum CharacterArt {
  dabi, // 1. 비글 (긴 귀, 갈색)
  nyangmurabi, // 2. 삿갓 + 칼집 사무라이 강아지
  sittungba, // 3. 노란 먹보
  ramjwi, // 4. 토르 망치 + 번개
  geobukking, // 5. 등껍질 로켓 거북
  cheezepang, // 6. 통통 치즈 고양이
  capybaratte, // 7. 머리 위 귤 카피바라
  penguin, // 8. 펭귄 총사
}

/// 헤이루저 8인 캐릭터 (사용자 최종 확정 1~8번)
class RacerCharacter {
  final String id;
  final String name; // 이름 (예: 다비)
  final String title; // 별명/태그 (예: 귀 펄럭 비글)
  final String species; // 종/정체성 한 줄
  final String personality; // 한 줄 성격
  final String skillName; // 필살기 이름
  final String skillDesc; // 필살기 설명
  final String weaknessName; // 단점 이름
  final String weaknessDesc; // 단점 설명
  final String emoji; // 대표 이모지
  final Color color; // 대표 색
  final Color accentColor; // 포인트 색
  final CharacterArt art;

  const RacerCharacter({
    required this.id,
    required this.name,
    required this.title,
    required this.species,
    required this.personality,
    required this.skillName,
    required this.skillDesc,
    required this.weaknessName,
    required this.weaknessDesc,
    required this.emoji,
    required this.color,
    required this.accentColor,
    required this.art,
  });

  /// 카드에 표시할 "필살기 / 단점" 요약
  String get skillLine => '필살기 · $skillName';

  static const List<RacerCharacter> all = <RacerCharacter>[
    // 1. 다비 — 갈색 포인트 #8B5A2B, 수컷 비글
    RacerCharacter(
      id: 'dabi',
      name: '다비',
      title: '귀 펄럭 비글',
      species: '수컷 비글',
      personality: '귀를 펄럭이며 신나게 달리는 수컷 비글',
      skillName: '펄럭펄럭 비행',
      skillDesc: '귀가 펄럭거리며 공중으로 날아올라 엄청 빨라진다!',
      weaknessName: '쉬야 타임...',
      weaknessDesc: '갑자기 멈춰서 오줌 싸느라 시간을 버린다',
      emoji: '🐶',
      color: Color(0xFF8B5A2B),
      accentColor: Color(0xFFD9B382),
      art: CharacterArt.dabi,
    ),
    // 2. 냥무라비 — 빨간 포인트 #D62828, 삼각 나무 삿갓 사무라이 강아지 (젠이츠 모티브)
    RacerCharacter(
      id: 'nyangmurabi',
      name: '냥무라비',
      title: '떠돌이 사무라이',
      species: '삿갓 쓴 사무라이 강아지',
      personality: '삼각 삿갓을 눌러쓰고 눈 감은 채 칼을 양손으로 쥐고 있다',
      skillName: '일섬!!',
      skillDesc: '번개 베기 섬광과 함께 선두를 단숨에 추월한다! (결승선 근처면 한 방에 돌파)',
      weaknessName: '평소엔 명상 중...',
      weaknessDesc: '거의 제자리걸음 — 일섬이 터지지 않으면 그대로 진다',
      emoji: '⚔️',
      color: Color(0xFFD62828),
      accentColor: Color(0xFFC9A15A),
      art: CharacterArt.nyangmurabi,
    ),
    // 3. 시뚱바 — 노란 포인트 #F4B400
    RacerCharacter(
      id: 'sittungba',
      name: '시뚱바',
      title: '노란 먹보',
      species: '먹이 앞에선 폭주족',
      personality: '앞에 먹이가 보이면 엄청 빨리 달린다',
      skillName: '떼굴떼굴!',
      skillDesc: '지 혼자 발 걸려 넘어지면 공처럼 굴러가며 폭풍 가속!',
      weaknessName: '냠냠...',
      weaknessDesc: '중간중간 먹이 먹느라 멈춘다',
      emoji: '🍖',
      color: Color(0xFFF4B400),
      accentColor: Color(0xFFD98E00),
      art: CharacterArt.sittungba,
    ),
    // 4. 람쥐썬더 — #4361EE + #FFD166 번개, 토르 망치
    RacerCharacter(
      id: 'ramjwi',
      name: '람쥐썬더',
      title: '천둥 망치',
      species: '토르 망치 든 챔피언',
      personality: '토르 망치를 들고 우쭐하게 멋진 포즈로 달린다',
      skillName: '번개 돌진!',
      skillDesc: '갑자기 번개를 타고 공중에 살짝 떠서 망치를 잡고 날아간다!',
      weaknessName: '폼 잡는 중...',
      weaknessDesc: '멋진 포즈를 잡느라 잠깐 주춤한다',
      emoji: '⚡',
      color: Color(0xFF4361EE),
      accentColor: Color(0xFFFFD166),
      art: CharacterArt.ramjwi,
    ),
    // 5. 거북킹 — 초록 #2A9D8F
    RacerCharacter(
      id: 'geobukking',
      name: '거북킹',
      title: '로켓 등껍질',
      species: '느긋한 초록 거북',
      personality: '느긋하게 기어가다가도 등껍질 로켓이 점화되면 하늘을 뚫는다',
      skillName: '로켓 점화!!',
      skillDesc: '등껍질 로켓 점화로 하늘을 뚫고 날아간다!',
      weaknessName: '어억 뒤집힘...',
      weaknessDesc: '가끔 뒤집혀서 다리만 버둥거린다',
      emoji: '🐢',
      color: Color(0xFF2A9D8F),
      accentColor: Color(0xFFF2C14E),
      art: CharacterArt.geobukking,
    ),
    // 6. 치즈팡 — 주황 #F77F00, 통통한 치즈 고양이
    RacerCharacter(
      id: 'cheezepang',
      name: '치즈팡',
      title: '통통 치즈냥',
      species: '통통한 치즈 고양이',
      personality: '온몸이 치즈 무늬인 통통 고양이',
      skillName: '우다다 폭발!!',
      skillDesc: '우다다 모드가 켜지면 무적 질주!',
      weaknessName: '깜짝이야!',
      weaknessDesc: '앞사람이 낸 소리에 놀라서 제자리 점프',
      emoji: '🐱',
      color: Color(0xFFF77F00),
      accentColor: Color(0xFFFFD166),
      art: CharacterArt.cheezepang,
    ),
    // 7. 카피바라떼 — 민트 #4ECDC4, 머리 위 귤
    RacerCharacter(
      id: 'capybaratte',
      name: '카피바라떼',
      title: '귤 얹은 평화주의자',
      species: '머리 위에 귤을 올린 카피바라',
      personality: '머리 위에 귤을 올리고 세상 평온하게 산책한다',
      skillName: '귤 떨어져!!',
      skillDesc: '귤이 떨어지기 직전, 공포의 100m 질주!',
      weaknessName: '평온 산책',
      weaknessDesc: '세상 평온하게 느릿느릿 산책한다',
      emoji: '🍊',
      color: Color(0xFF4ECDC4),
      accentColor: Color(0xFFFF9F1C),
      art: CharacterArt.capybaratte,
    ),
    // 8. 펭귄총사 — 파랑 #1D70B8
    RacerCharacter(
      id: 'penguin',
      name: '펭귄총사',
      title: '뒤뚱 총사',
      species: '뒤뚱뒤뚱 펭귄',
      personality: '뒤뚱뒤뚱 걷지만 배로는 누구보다 빠르다',
      skillName: '배 슬라이딩~',
      skillDesc: '배로 슬라이딩 타며 빙판처럼 쭉 미끄러진다!',
      weaknessName: '어? 너무 갔네...',
      weaknessDesc: '너무 잘 미끄러져서 가끔 코스 이탈',
      emoji: '🐧',
      color: Color(0xFF1D70B8),
      accentColor: Color(0xFFFF9F1C),
      art: CharacterArt.penguin,
    ),
  ];

  static RacerCharacter? byId(String? id) {
    if (id == null) return null;
    for (final RacerCharacter c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}
