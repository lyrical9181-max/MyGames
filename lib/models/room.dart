import 'player_slot.dart';

/// 경마 방 상태 (대기실 → 레이스 → 결과)
class Room {
  static const int maxPlayers = 8;

  final String code; // 4자리 방 코드 (예: 'A7K2')
  final String name; // 방 이름
  final String stake; // 오늘의 벌칙/내기 (예: '아아 쏘기 ☕')
  final int seed; // 다음 레이스 시드 (모든 참가자가 같은 레이스를 봐야 할 때 공유)
  final bool excludeEmpty; // true: 채워진 자리만으로 레이스 / false: 8자리 모두 채워야 출발
  final List<PlayerSlot> slots; // 항상 길이 8
  final DateTime updatedAt;

  const Room({
    required this.code,
    required this.name,
    required this.stake,
    required this.seed,
    required this.excludeEmpty,
    required this.slots,
    required this.updatedAt,
  });

  factory Room.initial({
    required String code,
    required String name,
    required String stake,
    required String nickname,
    required int seed,
  }) {
    final List<PlayerSlot> slots = List<PlayerSlot>.generate(
      maxPlayers,
      (int i) => PlayerSlot(
        index: i,
        nickname: i == 0 ? nickname.trim() : '',
        isHost: i == 0,
      ),
    );
    return Room(
      code: code,
      name: name,
      stake: stake,
      seed: seed,
      excludeEmpty: true,
      slots: slots,
      updatedAt: DateTime.now(),
    );
  }

  int get filledCount => slots.where((PlayerSlot s) => s.isFilled).length;

  int get readyCount => slots.where((PlayerSlot s) => s.isFilled && s.isReady).length;

  /// 전원 레디 조건: 채워진 자리가 최소 2개 이상이고 모두 READY
  /// (excludeEmpty == false 이면 8자리 전부 채워져야 함)
  bool get allReady {
    final int filled = filledCount;
    if (filled < 2) return false;
    if (!excludeEmpty && filled < maxPlayers) return false;
    for (final PlayerSlot s in slots) {
      if (s.isFilled && !s.isReady) return false;
    }
    return true;
  }

  Room copyWith({
    String? name,
    String? stake,
    int? seed,
    bool? excludeEmpty,
    List<PlayerSlot>? slots,
  }) {
    return Room(
      code: code,
      name: name ?? this.name,
      stake: stake ?? this.stake,
      seed: seed ?? this.seed,
      excludeEmpty: excludeEmpty ?? this.excludeEmpty,
      slots: slots ?? this.slots,
      updatedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'name': name,
        'stake': stake,
        'seed': seed,
        'excludeEmpty': excludeEmpty,
        'slots': slots.map((PlayerSlot s) => s.toJson()).toList(),
        'updatedAt': updatedAt.millisecondsSinceEpoch,
      };

  factory Room.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawSlots = json['slots'] as List<dynamic>? ?? <dynamic>[];
    final List<PlayerSlot> slots = List<PlayerSlot>.generate(maxPlayers, (int i) {
      if (i < rawSlots.length && rawSlots[i] is Map) {
        return PlayerSlot.fromJson(i, Map<String, dynamic>.from(rawSlots[i] as Map));
      }
      return PlayerSlot(index: i);
    });
    return Room(
      code: json['code'] as String? ?? 'XXXX',
      name: json['name'] as String? ?? '헤이루저 방',
      stake: json['stake'] as String? ?? '아아 쏘기 ☕',
      seed: (json['seed'] as num?)?.toInt() ?? 1,
      excludeEmpty: json['excludeEmpty'] as bool? ?? true,
      slots: slots,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['updatedAt'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}
