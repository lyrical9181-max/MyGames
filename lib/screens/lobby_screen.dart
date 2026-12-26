import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/character.dart';
import '../models/player_slot.dart';
import '../models/race_models.dart';
import '../models/room.dart';
import '../services/invite_service.dart';
import '../services/room_helpers.dart';
import '../services/room_service.dart';
import '../theme/app_theme.dart';
import '../widgets/character_picker_sheet.dart';
import '../widgets/countdown_overlay.dart';
import '../widgets/racer_art.dart';
import 'race_screen.dart';

/// 대기실 — 방 코드/벌칙/초대, 8인 캐릭터 슬롯, 봇 채우기, 전원 레디 시 자동 카운트다운
class LobbyScreen extends StatefulWidget {
  final String roomCode;

  const LobbyScreen({super.key, required this.roomCode});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final RoomService _service = RoomServiceFactory.instance.roomService;
  StreamSubscription<Room>? _sub;
  Room? _room;
  bool _countdownActive = false;
  bool _launching = false;
  int _countdownKey = 0;
  bool _didInitHostNickname = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sub = _service.watchRoom(widget.roomCode).listen(_onRoom, onError: (Object e) {
      if (mounted) setState(() => _error = '방을 불러오지 못했어요: $e');
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _onRoom(Room room) {
    if (!mounted) return;
    // 방장(0번) 닉네임이 비어 있으면 내 프로필 닉네임으로 채워줌
    if (!_didInitHostNickname && room.slots.isNotEmpty) {
      _didInitHostNickname = true;
      final PlayerSlot host = room.slots[0];
      if (host.isHost && host.nickname.trim().isEmpty) {
        final List<PlayerSlot> slots = List<PlayerSlot>.of(room.slots);
        slots[0] = host.copyWith(nickname: myDefaultNickname());
        _service.updateRoom(room.copyWith(slots: slots));
        return;
      }
    }
    setState(() => _room = room);
    _evaluateAutoStart(room);
  }

  void _evaluateAutoStart(Room room) {
    final bool shouldStart = room.allReady;
    if (shouldStart && !_countdownActive && !_launching) {
      setState(() {
        _countdownActive = true;
        _countdownKey++;
      });
    } else if (!shouldStart && _countdownActive) {
      setState(() => _countdownActive = false);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _updateRoom(Room room) async {
    await _service.updateRoom(room);
  }

  Future<void> _updateSlots(List<PlayerSlot> slots) async {
    final Room? room = _room;
    if (room == null) return;
    await _updateRoom(room.copyWith(slots: slots));
  }

  // ── 방 이름/벌칙 편집 ──────────────────────────────────────────────────
  Future<void> _editRoomInfo({required bool isName}) async {
    final Room? room = _room;
    if (room == null) return;
    final TextEditingController ctrl = TextEditingController(text: isName ? room.name : room.stake);
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text(isName ? '방 이름 수정' : '오늘의 벌칙 / 내기', style: const TextStyle(fontFamily: 'Jua', fontSize: 21)),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: isName ? 18 : 24,
            decoration: InputDecoration(
              labelText: isName ? '방 이름' : '벌칙 (예: 아아 쏘기 ☕)',
              counterText: '',
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('취소')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('저장'),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (result == null || result.isEmpty || !mounted) return;
    final Room? cur = _room;
    if (cur == null) return;
    await _updateRoom(isName ? cur.copyWith(name: result) : cur.copyWith(stake: result));
  }

  // ── 슬롯 편집 / 레디 / 봇 / 빈자리 제외 ──────────────────────────────────
  Future<void> _editSlot(PlayerSlot slot) async {
    final Room? room = _room;
    if (room == null) return;
    final SlotEditResult? res = await showCharacterPickerSheet(
      context,
      slot: slot,
      defaultNickname: myDefaultNickname(),
    );
    if (res == null || !mounted) return;
    final Room? cur = _room;
    if (cur == null) return;
    final List<PlayerSlot> slots = List<PlayerSlot>.of(cur.slots);
    if (res.characterId == null) {
      slots[slot.index] = slot.copyWith(
        clearCharacter: true,
        nickname: '',
        isReady: false,
        isBot: false,
      );
    } else {
      final bool sameChar = slot.characterId == res.characterId;
      slots[slot.index] = slot.copyWith(
        characterId: res.characterId,
        nickname: res.nickname,
        isBot: res.isBot,
        isReady: res.isBot ? true : (sameChar ? slot.isReady : false),
      );
    }
    await _updateSlots(slots);
  }

  Future<void> _toggleReady(PlayerSlot slot) async {
    final Room? room = _room;
    if (room == null || !slot.isFilled || slot.isBot) return;
    HapticFeedback.selectionClick();
    final List<PlayerSlot> slots = List<PlayerSlot>.of(room.slots);
    slots[slot.index] = slot.copyWith(isReady: !slot.isReady);
    await _updateSlots(slots);
  }

  Future<void> _fillBots() async {
    final Room? room = _room;
    if (room == null) return;
    if (room.filledCount >= Room.maxPlayers) {
      _toast('이미 8자리가 모두 찼어요!');
      return;
    }
    final Room filled = fillEmptySlotsWithBots(room);
    await _updateRoom(filled);
    _toast('빈 자리를 봇으로 채웠어요 🤖');
  }

  Future<void> _toggleExcludeEmpty(bool v) async {
    final Room? room = _room;
    if (room == null) return;
    await _updateRoom(room.copyWith(excludeEmpty: v));
  }

  // ── 초대 / 코드 복사 ────────────────────────────────────────────────────
  Future<void> _copyCode() async {
    final Room? room = _room;
    if (room == null) return;
    await InviteService.instance.copyText(room.code);
    _toast('방 코드 ${room.code} 복사 완료! 📋');
  }

  Future<void> _shareInvite() async {
    final Room? room = _room;
    if (room == null) return;
    final String text = InviteService.instance.buildInviteText(
      roomCode: room.code,
      roomName: room.name,
      stake: room.stake,
    );
    // (추후) 카카오 SDK 직접 공유: KakaoInviteHook.shareRoomToKakao(...)
    final bool shared =
        await InviteService.instance.shareWithAndroidSheet(text, title: '헤이루저 초대');
    if (!shared) {
      await InviteService.instance.copyText(text);
      _toast('초대 문구를 복사했어요! 카톡에 붙여넣어 보내세요 💬');
    }
  }

  // ── 레이스 시작 ─────────────────────────────────────────────────────────
  Future<void> _startRace() async {
    final Room? room = _room;
    if (room == null || _launching) return;
    _launching = true;
    final List<RaceParticipant> participants = participantsOf(room);
    final int seed = room.seed == 0 ? RoomCode.randomSeed() : room.seed;
    // 다음 대기실 방문을 위해: 사람은 레디 해제, 새 시드 준비 (봇은 계속 레디)
    final Room nextRoom = room.copyWith(
      seed: RoomCode.randomSeed(),
      slots: <PlayerSlot>[
        for (final PlayerSlot s in room.slots) s.copyWith(isReady: s.isBot),
      ],
    );
    await _updateRoom(nextRoom);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => RaceScreen(
          participants: participants,
          seed: seed,
          stake: room.stake,
          roomName: room.name,
          roomCode: room.code,
          showCountdown: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Room? room = _room;
    return Scaffold(
      appBar: AppBar(
        title: const Text('대기실'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Stack(
          children: <Widget>[
            if (room == null)
              Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Text('😵', style: TextStyle(fontSize: 44)),
                            const SizedBox(height: 8),
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('홈으로 돌아가기'),
                            ),
                          ],
                        ),
                      )
                    : const CircularProgressIndicator(),
              )
            else
              _buildLobby(room),
            if (_countdownActive && room != null)
              CountdownOverlay(
                key: ValueKey<int>(_countdownKey),
                onComplete: _startRace,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLobby(Room room) {
    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
            children: <Widget>[
              _roomBanner(room),
              const SizedBox(height: 10),
              _stakeCard(room),
              const SizedBox(height: 10),
              _inviteRow(room),
              const SizedBox(height: 10),
              _controlsRow(room),
              const SizedBox(height: 12),
              _slotGrid(room),
            ],
          ),
        ),
        _bottomBar(room),
      ],
    );
  }

  Widget _roomBanner(Room room) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF1B5E20), Color(0xFF2E7D32)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppColors.grassDark.withOpacity(0.25), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        room.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: 'Jua', fontSize: 22, color: Colors.white, height: 1.2),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _editRoomInfo(isName: true),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(Icons.edit_outlined, size: 18, color: Colors.white.withOpacity(0.85)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Text(
                      '방 코드',
                      style: TextStyle(fontFamily: 'Jua', fontSize: 11.5, color: Colors.white.withOpacity(0.8)),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.28),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        room.code,
                        style: const TextStyle(
                          fontFamily: 'BarlowCondensed',
                          fontWeight: FontWeight.w700,
                          fontSize: 24,
                          letterSpacing: 5,
                          height: 1.1,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    IconButton(
                      tooltip: '방 코드 복사',
                      visualDensity: VisualDensity.compact,
                      onPressed: _copyCode,
                      icon: const Icon(Icons.copy_rounded, color: Colors.white, size: 20),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stakeCard(Room room) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.grass.withOpacity(0.25)),
      ),
      child: Row(
        children: <Widget>[
          const Text('☕', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '오늘의 벌칙 / 내기',
                  style: TextStyle(fontFamily: 'Jua', fontSize: 11.5, color: AppColors.inkSoft),
                ),
                Text(
                  room.stake,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 18, color: AppColors.ink, height: 1.2),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '벌칙 수정',
            onPressed: () => _editRoomInfo(isName: false),
            icon: const Icon(Icons.edit_outlined, color: AppColors.inkSoft, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _inviteRow(Room room) {
    return Row(
      children: <Widget>[
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.kakaoYellow,
              foregroundColor: AppColors.kakaoInk,
              minimumSize: const Size(64, 50),
              textStyle: const TextStyle(fontFamily: 'Jua', fontSize: 17),
            ),
            onPressed: _shareInvite,
            icon: const Icon(Icons.share_outlined, size: 20),
            label: const Text('카톡으로 친구 초대'),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(50, 50),
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          onPressed: _copyLinkOnly,
          child: const Icon(Icons.link),
        ),
      ],
    );
  }

  Future<void> _copyLinkOnly() async {
    final Room? room = _room;
    if (room == null) return;
    final String link = '${InviteService.instance.buildInviteText(roomCode: room.code, roomName: room.name, stake: room.stake)}\n${InviteService.instance.deepLinkFor(room.code)}';
    await InviteService.instance.copyText(link);
    _toast('초대 링크 복사 완료! 📋');
  }

  Widget _controlsRow(Room room) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(50, 42), padding: const EdgeInsets.symmetric(horizontal: 12)),
          onPressed: _fillBots,
          icon: const Icon(Icons.smart_toy_outlined, size: 18),
          label: const Text('봇 채우기', style: TextStyle(fontFamily: 'Jua', fontSize: 15)),
        ),
        FilterChip(
          selected: room.excludeEmpty,
          onSelected: _toggleExcludeEmpty,
          showCheckmark: false,
          avatar: Icon(
            room.excludeEmpty ? Icons.filter_alt_off_outlined : Icons.filter_alt_outlined,
            size: 17,
            color: room.excludeEmpty ? AppColors.grassDark : AppColors.inkSoft,
          ),
          selectedColor: AppColors.grass.withOpacity(0.18),
          side: BorderSide(color: room.excludeEmpty ? AppColors.grass : Colors.black26),
          label: Text(
            '빈 자리 제외',
            style: TextStyle(
              fontFamily: 'Jua',
              fontSize: 14,
              color: room.excludeEmpty ? AppColors.grassDark : AppColors.inkSoft,
            ),
          ),
        ),
        Text(
          room.excludeEmpty ? '(채워진 자리만으로 출발)' : '(8자리 모두 채워야 출발)',
          style: const TextStyle(fontFamily: 'Jua', fontSize: 11, color: AppColors.inkSoft),
        ),
      ],
    );
  }

  Widget _slotGrid(Room room) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 9,
      crossAxisSpacing: 9,
      childAspectRatio: 1.42,
      children: room.slots.map((PlayerSlot s) => _slotCard(s)).toList(),
    );
  }

  Widget _slotCard(PlayerSlot slot) {
    if (!slot.isFilled) {
      return InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _editSlot(slot),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.6),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.grass.withOpacity(0.35), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(Icons.add_circle_outline, color: AppColors.grass, size: 28),
              const SizedBox(height: 4),
              Text(
                '${slot.index + 1}번 자리 · 비어 있음',
                style: const TextStyle(fontFamily: 'Jua', fontSize: 12.5, color: AppColors.inkSoft),
              ),
              Text(
                '눌러서 캐릭터 선택',
                style: TextStyle(fontFamily: 'Jua', fontSize: 11.5, color: AppColors.grass.withOpacity(0.9)),
              ),
            ],
          ),
        ),
      );
    }

    final RacerCharacter ch = slot.character!;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _editSlot(slot),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: slot.isReady ? AppColors.grass : ch.color.withOpacity(0.45),
              width: slot.isReady ? 2.2 : 1.4,
            ),
            color: slot.isReady ? AppColors.grass.withOpacity(0.06) : Colors.white,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CharacterAvatar(character: ch, size: 38, showEmoji: false),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            if (slot.isHost) _miniBadge('👑', AppColors.gold),
                            if (slot.isBot) _miniBadge('🤖', const Color(0xFF90CAF9)),
                            Flexible(
                              child: Text(
                                slot.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Jua',
                                  fontSize: 14.5,
                                  height: 1.15,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${ch.name} · ${ch.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Jua', fontSize: 10.5, height: 1.25, color: AppColors.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      slot.isReady ? '출발 준비 완료!' : (slot.isBot ? '봇 레디' : '레디를 눌러주세요'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Jua',
                        fontSize: 10.5,
                        color: slot.isReady ? AppColors.grass : AppColors.inkSoft,
                      ),
                    ),
                  ),
                  _ReadyPill(
                    isReady: slot.isReady,
                    canToggle: !slot.isBot,
                    onTap: () => _toggleReady(slot),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniBadge(String icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 2),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: color.withOpacity(0.35), borderRadius: BorderRadius.circular(6)),
      child: Text(icon, style: const TextStyle(fontSize: 10, height: 1.0)),
    );
  }

  Widget _bottomBar(Room room) {
    final int filled = room.filledCount;
    final int ready = room.readyCount;
    String msg;
    if (filled < 2) {
      msg = '최소 2명이 필요해요! [봇 채우기]를 눌러 친구를 불러보세요 🤖';
    } else if (!room.allReady) {
      msg = 'READY $ready / $filled — 전원 READY 하면 3·2·1 카운트다운 후 자동 출발!';
    } else {
      msg = '전원 READY! 곧 출발합니다 🏁';
    }
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom * 0.3),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.grass.withOpacity(0.2))),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, -3)),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(fontFamily: 'Jua', fontSize: 13, color: AppColors.ink, height: 1.3),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: room.allReady ? AppColors.grass : AppColors.grass.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$ready/$filled READY',
              style: TextStyle(
                fontFamily: 'BarlowCondensed',
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: room.allReady ? Colors.white : AppColors.grassDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadyPill extends StatelessWidget {
  final bool isReady;
  final bool canToggle;
  final VoidCallback onTap;

  const _ReadyPill({required this.isReady, required this.canToggle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: canToggle ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isReady ? AppColors.grass : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isReady ? AppColors.grassDark : AppColors.grass.withOpacity(0.6), width: 1.5),
        ),
        child: Text(
          isReady ? 'READY!' : 'READY',
          style: TextStyle(
            fontFamily: 'BarlowCondensed',
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 0.5,
            height: 1.1,
            color: isReady ? Colors.white : AppColors.grassDark,
          ),
        ),
      ),
    );
  }
}
