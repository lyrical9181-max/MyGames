import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../models/character.dart';
import '../models/player_slot.dart';
import '../models/race_models.dart';
import '../models/room.dart';
import '../services/auth_service.dart';
import '../services/invite_service.dart';
import '../services/room_helpers.dart';
import '../services/room_service.dart';
import '../theme/app_theme.dart';
import '../widgets/racer_art.dart';
import 'lobby_screen.dart';
import 'race_screen.dart';

/// 로그인 후 첫 화면 — 방 목록 / 방 만들기 / 방 코드로 입장 / 빠른 연습 레이스
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final RoomService _service = RoomServiceFactory.instance.roomService;
  final AuthService _auth = AuthServiceFactory.instance;
  StreamSubscription<List<Room>>? _roomsSub;
  List<Room> _rooms = <Room>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _roomsSub = _service.watchRoomList().listen((List<Room> rooms) {
      if (mounted) setState(() => _rooms = rooms);
    }, onError: (_) {});
    InviteService.instance.incomingRoomCode.addListener(_onIncomingCode);
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumeIncomingCode());
  }

  @override
  void dispose() {
    _roomsSub?.cancel();
    InviteService.instance.incomingRoomCode.removeListener(_onIncomingCode);
    super.dispose();
  }

  void _onIncomingCode() => _consumeIncomingCode();

  void _consumeIncomingCode() {
    final String? code = InviteService.instance.incomingRoomCode.value;
    if (code == null) return;
    InviteService.instance.incomingRoomCode.value = null;
    if (!mounted) return;
    final bool isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (!isCurrent) return;
    _showJoinDialog(initialCode: code);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openLobby(String code) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LobbyScreen(roomCode: code)),
    );
  }

  // ── 방 만들기 ────────────────────────────────────────────────────────
  Future<void> _showCreateDialog() async {
    final TextEditingController nameCtrl = TextEditingController(text: '금요일 밤 경마');
    final TextEditingController stakeCtrl = TextEditingController(text: '아아 쏘기 ☕');
    final TextEditingController nickCtrl = TextEditingController(text: myDefaultNickname());
    final bool? created = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('🏠 방 만들기', style: TextStyle(fontFamily: 'Jua', fontSize: 22)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameCtrl,
                  maxLength: 18,
                  decoration: const InputDecoration(labelText: '방 이름', counterText: ''),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: stakeCtrl,
                  maxLength: 24,
                  decoration: const InputDecoration(labelText: '오늘의 벌칙 / 내기', counterText: ''),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nickCtrl,
                  maxLength: 10,
                  decoration: const InputDecoration(labelText: '내 닉네임', counterText: ''),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('만들기')),
          ],
        );
      },
    );
    final String name = nameCtrl.text.trim();
    final String stake = stakeCtrl.text.trim();
    final String nick = nickCtrl.text.trim();
    nameCtrl.dispose();
    stakeCtrl.dispose();
    nickCtrl.dispose();
    if (created != true || !mounted) return;

    final String finalNick = nick.isEmpty ? myDefaultNickname() : nick;
    if (_auth.currentUser != null && _auth.currentUser!.nickname != finalNick) {
      await _auth.updateProfile(nickname: finalNick);
    }
    final String code = await _service.generateUniqueCode();
    await _service.createRoom(
      code: code,
      name: name.isEmpty ? '헤이루저 방' : name,
      stake: stake.isEmpty ? '아아 쏘기 ☕' : stake,
      nickname: finalNick,
    );
    if (!mounted) return;
    _openLobby(code);
  }

  // ── 방 코드로 입장 ────────────────────────────────────────────────────
  Future<void> _showJoinDialog({String? initialCode}) async {
    final TextEditingController codeCtrl = TextEditingController(text: initialCode ?? '');
    String? error;
    final String? joinedCode = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setLocal) {
            return AlertDialog(
              title: const Text('🔑 방 코드로 입장', style: TextStyle(fontFamily: 'Jua', fontSize: 22)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: codeCtrl,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.characters,
                    style: const TextStyle(
                      fontFamily: 'BarlowCondensed',
                      fontWeight: FontWeight.w700,
                      fontSize: 30,
                      letterSpacing: 8,
                    ),
                    decoration: InputDecoration(
                      labelText: '방 코드 (4자리)',
                      hintText: 'ABCD',
                      counterText: '',
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '초대 링크(heyloser://room?id=XXXX)는 자동으로 채워져요',
                    style: TextStyle(fontFamily: 'Jua', fontSize: 11.5, color: AppColors.inkSoft),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('취소')),
                FilledButton(
                  onPressed: () async {
                    final String code = codeCtrl.text.trim().toUpperCase();
                    if (code.length != 4) {
                      setLocal(() => error = '4자리 방 코드를 입력해 주세요');
                      return;
                    }
                    final Room? room = await _service.fetchRoom(code);
                    if (!ctx.mounted) return;
                    if (room == null) {
                      setLocal(() => error = '방을 찾을 수 없어요. 코드를 확인해 주세요!');
                      return;
                    }
                    Navigator.pop(ctx, code);
                  },
                  child: const Text('입장'),
                ),
              ],
            );
          },
        );
      },
    );
    codeCtrl.dispose();
    if (joinedCode == null || !mounted) return;
    _openLobby(joinedCode);
  }

  // ── 빠른 연습 레이스 (봇 8인, 바로 출발) ────────────────────────────────
  Future<void> _startQuickRace() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final String code = await _service.generateUniqueCode();
      final String me = myDefaultNickname();
      Room room = await _service.createRoom(
        code: code,
        name: '빠른 연습 레이스',
        stake: '아아 쏘기 ☕',
        nickname: me,
      );
      // 내 자리(0번): 첫 번째 남은 캐릭터로 자동 배정, 나머지는 봇으로 채움
      final List<RacerCharacter> chars = List<RacerCharacter>.of(RacerCharacter.all);
      final List<PlayerSlot> slots = List<PlayerSlot>.of(room.slots);
      slots[0] = slots[0].copyWith(characterId: chars[0].id, isReady: true);
      room = fillEmptySlotsWithBots(room.copyWith(slots: slots));
      final int seed = RoomCode.randomSeed();
      final List<RaceParticipant> participants = participantsOf(room);
      // 레이스 시작 전 방 상태 초기화(다음에 대기실로 돌아왔을 때를 위해)
      final Room reset = room.copyWith(
        seed: RoomCode.randomSeed(),
        slots: <PlayerSlot>[
          for (final PlayerSlot s in room.slots) s.copyWith(isReady: s.isBot),
        ],
      );
      await _service.updateRoom(room.copyWith(seed: seed));
      await _service.updateRoom(reset);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RaceScreen(
            participants: participants,
            seed: seed,
            stake: room.stake,
            roomName: room.name,
            roomCode: room.code,
            showCountdown: true,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── 프로필 수정 ────────────────────────────────────────────────────────
  Future<void> _showEditProfileDialog() async {
    final AppUser? user = _auth.currentUser;
    if (user == null) return;
    final TextEditingController nickCtrl = TextEditingController(text: user.nickname);
    String emoji = user.avatarEmoji;
    int colorValue = user.avatarColorValue;
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setLocal) {
            return AlertDialog(
              title: const Text('프로필 수정', style: TextStyle(fontFamily: 'Jua', fontSize: 22)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: nickCtrl,
                      maxLength: 10,
                      decoration: const InputDecoration(labelText: '닉네임', counterText: ''),
                    ),
                    const SizedBox(height: 10),
                    const Text('아바타 이모지', style: TextStyle(fontFamily: 'Jua', fontSize: 13, color: AppColors.inkSoft)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: DemoKakaoAuthService.avatarEmojis.map((String e) {
                        final bool sel = e == emoji;
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setLocal(() => emoji = e),
                          child: Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: sel ? AppColors.kakaoYellow : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: sel ? AppColors.ink : Colors.black12, width: sel ? 2 : 1),
                            ),
                            child: Text(e, style: const TextStyle(fontSize: 20)),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    const Text('아바타 색', style: TextStyle(fontFamily: 'Jua', fontSize: 13, color: AppColors.inkSoft)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: DemoKakaoAuthService.avatarColors.map((int cv) {
                        final bool sel = cv == colorValue;
                        return InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setLocal(() => colorValue = cv),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Color(cv),
                              shape: BoxShape.circle,
                              border: Border.all(color: sel ? AppColors.ink : Colors.black12, width: sel ? 3 : 1),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('저장')),
              ],
            );
          },
        );
      },
    );
    final String nick = nickCtrl.text.trim();
    nickCtrl.dispose();
    if (saved == true) {
      await _auth.updateProfile(
        nickname: nick.isEmpty ? null : nick,
        avatarEmoji: emoji,
        avatarColorValue: colorValue,
      );
      _toast('프로필을 저장했어요!');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ValueListenableBuilder<AppUser?>(
          valueListenable: _auth.userNotifier,
          builder: (BuildContext context, AppUser? user, Widget? _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: <Widget>[
                _buildHeader(user),
                const SizedBox(height: 14),
                _buildCreateButton(),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _showJoinDialog,
                  icon: const Icon(Icons.key_outlined),
                  label: const Text('방 코드로 입장'),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _busy ? null : _startQuickRace,
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.grass),
                        )
                      : const Icon(Icons.bolt),
                  label: const Text('⚡ 빠른 연습 레이스 — 봇 8인으로 바로 달리기'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    const Text(
                      '🏇 열린 방',
                      style: TextStyle(fontFamily: 'Jua', fontSize: 19, color: AppColors.ink),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_rooms.length}개',
                      style: const TextStyle(fontFamily: 'Jua', fontSize: 14, color: AppColors.inkSoft),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: '새로고침',
                      onPressed: () => setState(() {}),
                      icon: const Icon(Icons.refresh, color: AppColors.inkSoft),
                    ),
                  ],
                ),
                if (_rooms.isEmpty)
                  _emptyRoomsCard()
                else
                  ..._rooms.map(_roomCard),
                const SizedBox(height: 14),
                _inviteInfoCard(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(AppUser? user) {
    final String nick = user?.nickname ?? '게스트';
    final Color color = user?.avatarColor ?? AppColors.kakaoYellow;
    final String emoji = user?.avatarEmoji ?? '🏇';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF1B5E20), Color(0xFF2E7D32)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppColors.grassDark.withOpacity(0.25), blurRadius: 12, offset: const Offset(0, 5)),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '안녕, $nick님! 🏇',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 20, color: Colors.white, height: 1.2),
                ),
                const SizedBox(height: 2),
                Text(
                  '헤이루저 8인 경마 파티 — 꼴찌가 커피 쏜다 ☕',
                  style: TextStyle(fontFamily: 'Jua', fontSize: 12.5, color: Colors.white.withOpacity(0.85)),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '프로필 수정',
            onPressed: _showEditProfileDialog,
            icon: const Icon(Icons.edit_outlined, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateButton() {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: FilledButton.icon(
        onPressed: _showCreateDialog,
        icon: const Icon(Icons.add_home_outlined, size: 26),
        label: const Text('방 만들기', style: TextStyle(fontFamily: 'Jua', fontSize: 22)),
      ),
    );
  }

  Widget _emptyRoomsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        children: const <Widget>[
          Text('🏁', style: TextStyle(fontSize: 34)),
          SizedBox(height: 6),
          Text(
            '아직 열린 방이 없어요',
            style: TextStyle(fontFamily: 'Jua', fontSize: 17, color: AppColors.ink),
          ),
          SizedBox(height: 4),
          Text(
            '첫 번째 방을 만들거나, 친구에게 받은 방 코드로 입장해 보세요!',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Jua', fontSize: 12.5, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _roomCard(Room room) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openLobby(room.code),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.grass.withOpacity(0.25)),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.grass.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    room.code,
                    style: const TextStyle(
                      fontFamily: 'BarlowCondensed',
                      fontWeight: FontWeight.w700,
                      fontSize: 19,
                      letterSpacing: 1.5,
                      color: AppColors.grassDark,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        room.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: 'Jua', fontSize: 17, color: AppColors.ink, height: 1.2),
                      ),
                      Text(
                        '벌칙: ${room.stake}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: 'Jua', fontSize: 12.5, color: AppColors.inkSoft),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${room.filledCount}/${Room.maxPlayers}명 · 레디 ${room.readyCount}명${room.allReady ? ' · 출발 준비 완료!' : ''}',
                        style: TextStyle(
                          fontFamily: 'Jua',
                          fontSize: 11.5,
                          color: room.allReady ? AppColors.grass : AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.inkSoft),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inviteInfoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8D6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF0D96A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const <Widget>[
          Text('💬', style: TextStyle(fontSize: 20)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              '친구 초대: 방에 들어가 [카톡으로 친구 초대]를 누르면 초대 문구와 딥링크(heyloser://room?id=XXXX)가 공유돼요.\n'
              '• 지금은 이 기기에서 혼자·봇과 8인 레이스를 100% 즐길 수 있고,\n'
              '• Firebase Realtime DB를 연결하면 여러 기기 실시간 멀티플레이로 확장돼요.',
              style: TextStyle(fontFamily: 'Jua', fontSize: 12, height: 1.45, color: Color(0xFF5D4A00)),
            ),
          ),
        ],
      ),
    );
  }
}
