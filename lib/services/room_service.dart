import 'dart:async';
import 'dart:math';

import '../models/player_slot.dart';
import '../models/room.dart';

/// 방(룸) 저장소 추상화.
///
/// - 기본: [LocalRoomService] — 설치 즉시 혼자서도 8인 레이스를 100% 즐길 수 있는 로컬/데모 구현.
/// - 실시간 멀티: `lib/services/firebase_room_service.dart.example` (Firebase Realtime DB 어댑터 슬롯)
///   → pubspec 에 firebase_core / firebase_database 추가 + google-services.json 넣고
///     이 인터페이스를 구현한 FirebaseRoomService 로 교체하면 됩니다.
abstract class RoomService {
  /// 중복되지 않는 4자리 방 코드 생성
  Future<String> generateUniqueCode();

  /// 방 생성 (slot 0 이 방장 = 생성자)
  Future<Room> createRoom({
    required String code,
    required String name,
    required String stake,
    required String nickname,
  });

  Future<Room?> fetchRoom(String code);

  /// 방 상태 실시간 스트림 (방 생성 직후에도 즉시 현재 방 상태 1회 방출)
  Stream<Room> watchRoom(String code);

  /// 이 기기(또는 서버)에 열려 있는 방 목록 실시간 스트림
  Stream<List<Room>> watchRoomList();

  Future<void> updateRoom(Room room);

  Future<void> leaveRoom(String code, int slotIndex);

  Future<void> dispose();
}

/// 방 코드 / 시드 유틸
class RoomCode {
  RoomCode._();

  static const String _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static final Random _random = Random();

  static String random() {
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < 4; i++) {
      buffer.write(_alphabet[_random.nextInt(_alphabet.length)]);
    }
    return buffer.toString();
  }

  static int randomSeed() => _random.nextInt(0x7FFFFFFE) + 1;

  static bool isValid(String code) => RegExp(r'^[A-Z0-9]{4}$').hasMatch(code);
}

/// 로컬/데모 구현 (메모리 보관 — 앱이 살아있는 동안 유지)
class LocalRoomService implements RoomService {
  final Map<String, Room> _rooms = <String, Room>{};
  final Map<String, StreamController<Room>> _controllers = <String, StreamController<Room>>{};
  final StreamController<List<Room>> _listController =
      StreamController<List<Room>>.broadcast(sync: true);

  List<Room> _sortedRooms() {
    final List<Room> list = _rooms.values.toList();
    list.sort((Room a, Room b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  void _emit(Room room) {
    final StreamController<Room>? controller = _controllers[room.code];
    if (controller != null && !controller.isClosed) {
      controller.add(room);
    }
    if (!_listController.isClosed) {
      _listController.add(_sortedRooms());
    }
  }

  @override
  Future<String> generateUniqueCode() async {
    for (int i = 0; i < 50; i++) {
      final String code = RoomCode.random();
      if (!_rooms.containsKey(code)) return code;
    }
    return RoomCode.random();
  }

  @override
  Future<Room> createRoom({
    required String code,
    required String name,
    required String stake,
    required String nickname,
  }) async {
    final Room room = Room.initial(
      code: code,
      name: name,
      stake: stake,
      nickname: nickname,
      seed: RoomCode.randomSeed(),
    );
    _rooms[code] = room;
    _emit(room);
    return room;
  }

  @override
  Future<Room?> fetchRoom(String code) async => _rooms[code.toUpperCase()];

  @override
  Stream<Room> watchRoom(String code) async* {
    final String key = code.toUpperCase();
    final Room? initial = _rooms[key];
    if (initial != null) yield initial;
    final StreamController<Room> controller = _controllers.putIfAbsent(
      key,
      () => StreamController<Room>.broadcast(sync: true),
    );
    yield* controller.stream;
  }

  @override
  Stream<List<Room>> watchRoomList() async* {
    yield _sortedRooms();
    yield* _listController.stream;
  }

  @override
  Future<void> updateRoom(Room room) async {
    final Room next = room.copyWith();
    _rooms[room.code] = next;
    _emit(next);
  }

  @override
  Future<void> leaveRoom(String code, int slotIndex) async {
    // 로컬 모드에서는 슬롯만 비웁니다.
    final Room? room = _rooms[code.toUpperCase()];
    if (room == null) return;
    final List<PlayerSlot> slots = List<PlayerSlot>.of(room.slots);
    if (slotIndex >= 0 && slotIndex < slots.length) {
      slots[slotIndex] = slots[slotIndex].copyWith(
        clearCharacter: true,
        nickname: '',
        isReady: false,
        isBot: false,
      );
      await updateRoom(room.copyWith(slots: slots));
    }
  }

  @override
  Future<void> dispose() async {
    for (final StreamController<Room> c in _controllers.values) {
      await c.close();
    }
    _controllers.clear();
    await _listController.close();
  }
}

/// 현재 앱에서 사용할 RoomService (추후 FirebaseRoomService 로 교체)
class RoomServiceFactory {
  RoomServiceFactory._();

  static RoomService? _instance;

  static RoomService get instance => _instance ??= create();

  static RoomService create() {
    // TODO(firebase): firebase_room_service.dart.example 참고 —
    //   Firebase.initializeApp() 후 `return FirebaseRoomService();` 로 교체
    return LocalRoomService();
  }

  static void setInstanceForTest(RoomService? service) {
    _instance = service;
  }
}
