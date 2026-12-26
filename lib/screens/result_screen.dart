import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/race_models.dart';
import '../services/media_service.dart';
import '../services/race_engine.dart';
import '../services/room_service.dart';
import '../theme/app_theme.dart';
import '../utils/num_utils.dart';
import '../widgets/confetti_overlay.dart';
import '../widgets/racer_art.dart';
import 'lobby_screen.dart';
import 'race_screen.dart';

/// 결과 화면 — 1등 왕관 + 콘페티, 꼴찌 HEY LOSER! 도장 + 벌칙, 전체 순위표
class ResultScreen extends StatefulWidget {
  final RaceSimulation simulation;
  final String stake;
  final String roomName;
  final String roomCode;

  const ResultScreen({
    super.key,
    required this.simulation,
    required this.stake,
    required this.roomName,
    required this.roomCode,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with TickerProviderStateMixin {
  late final List<RaceEntry> _entries;
  late final AnimationController _crownCtrl;
  late final AnimationController _confettiCtrl;
  late final AnimationController _stampCtrl;
  Timer? _stampDelay;

  @override
  void initState() {
    super.initState();
    _entries = widget.simulation.buildResult();
    _crownCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 950))
      ..repeat(reverse: true);
    _confettiCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))
      ..repeat();
    _stampCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _stampDelay = Timer(const Duration(milliseconds: 380), () {
      if (mounted) {
        _stampCtrl.forward();
        HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  void dispose() {
    _stampDelay?.cancel();
    // 결과 화면을 떠나면 결승 중계 멘트도 정지
    HeyLoserMedia.stop();
    _crownCtrl.dispose();
    _confettiCtrl.dispose();
    _stampCtrl.dispose();
    super.dispose();
  }

  void _raceAgain() {
    final int seed = RoomCode.randomSeed();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => RaceScreen(
          participants: widget.simulation.participants,
          seed: seed,
          stake: widget.stake,
          roomName: widget.roomName,
          roomCode: widget.roomCode,
          showCountdown: true,
        ),
      ),
    );
  }

  void _backToLobby() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => LobbyScreen(roomCode: widget.roomCode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final RaceEntry winner = _entries.first;
    final RaceEntry? loser = _entries.length >= 2 ? _entries.last : null;
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Stack(
        children: <Widget>[
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: <Widget>[
                      const Text('🏁', style: TextStyle(fontSize: 22)),
                      const SizedBox(width: 6),
                      const Text(
                        '레이스 결과',
                        style: TextStyle(fontFamily: 'Jua', fontSize: 22, color: AppColors.ink),
                      ),
                      const Spacer(),
                      Flexible(
                        child: Text(
                          widget.roomName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Jua', fontSize: 13, color: AppColors.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    children: <Widget>[
                      _winnerCard(winner),
                      const SizedBox(height: 12),
                      if (loser != null) _loserCard(loser),
                      if (loser != null) const SizedBox(height: 12),
                      _rankingTable(winner),
                    ],
                  ),
                ),
                _bottomButtons(),
              ],
            ),
          ),
          Positioned.fill(
            child: ConfettiOverlay(
              animation: _confettiCtrl,
              seed: widget.simulation.seed % 1000,
            ),
          ),
        ],
      ),
    );
  }

  Widget _winnerCard(RaceEntry e) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF1B5E20), Color(0xFF2E7D32)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gold, width: 2.5),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppColors.grassDark.withOpacity(0.30), blurRadius: 14, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: <Widget>[
              CharacterAvatar(character: e.participant.character, size: 84, highlight: true),
              Positioned(
                top: -28,
                child: AnimatedBuilder(
                  animation: _crownCtrl,
                  builder: (BuildContext context, Widget? _) {
                    return Transform.translate(
                      offset: Offset(0, -5 * _crownCtrl.value),
                      child: Transform.rotate(
                        angle: -0.15 + 0.3 * _crownCtrl.value,
                        child: const Text('👑', style: TextStyle(fontSize: 36, height: 1.0)),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '우승! 🎉',
                  style: TextStyle(fontFamily: 'Jua', fontSize: 15, color: AppColors.gold, height: 1.2),
                ),
                Text(
                  '1등 · ${e.participant.nickname}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 24, color: Colors.white, height: 1.15),
                ),
                Text(
                  '${e.participant.character.name} (${e.participant.character.title})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Jua', fontSize: 12.5, color: Colors.white.withOpacity(0.85)),
                ),
                const SizedBox(height: 4),
                Text(
                  '완주 ${e.finishTime.toStringAsFixed(2)}초',
                  style: const TextStyle(
                    fontFamily: 'BarlowCondensed',
                    fontWeight: FontWeight.w700,
                    fontSize: 21,
                    color: AppColors.gold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _loserCard(RaceEntry e) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.red.withOpacity(0.45), width: 2),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '오늘의 꼴찌 💀',
                      style: TextStyle(fontFamily: 'Jua', fontSize: 14, color: AppColors.red, height: 1.2),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      e.participant.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'Jua', fontSize: 22, color: AppColors.ink, height: 1.15),
                    ),
                    Text(
                      '${e.participant.character.name} · 완주 ${e.finishTime.toStringAsFixed(2)}초',
                      style: const TextStyle(fontFamily: 'Jua', fontSize: 12, color: AppColors.inkSoft),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _stamp(),
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: AppColors.red.withOpacity(0.15)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Icon(Icons.local_cafe, color: AppColors.red, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '오늘의 벌칙',
                      style: TextStyle(fontFamily: 'Jua', fontSize: 11.5, color: AppColors.inkSoft, height: 1.2),
                    ),
                    Text(
                      widget.stake,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'Jua', fontSize: 21, color: AppColors.red, height: 1.2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stamp() {
    return AnimatedBuilder(
      animation: _stampCtrl,
      builder: (BuildContext context, Widget? child) {
        final double v = Curves.easeIn.transform(clampDouble(_stampCtrl.value, 0.0, 1.0));
        final double scale = 1.9 - 0.9 * v;
        return Opacity(
          opacity: clampDouble(0.25 + 0.75 * v, 0.0, 1.0),
          child: Transform.rotate(
            angle: -0.12,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: SizedBox(
        width: 136,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.red.withOpacity(0.06),
              border: Border.all(color: AppColors.red, width: 4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.red.withOpacity(0.8), width: 1.5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'HEY LOSER!',
                style: TextStyle(
                  fontFamily: 'BarlowCondensed',
                  fontWeight: FontWeight.w800,
                  fontSize: 30,
                  letterSpacing: 1.5,
                  height: 1.0,
                  color: AppColors.red,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rankingTable(RaceEntry winner) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Row(
              children: const <Widget>[
                SizedBox(
                  width: 34,
                  child: Text(
                    '순위',
                    style: TextStyle(fontFamily: 'Jua', fontSize: 12, color: AppColors.inkSoft),
                  ),
                ),
                Expanded(
                  child: Text(
                    '참가자',
                    style: TextStyle(fontFamily: 'Jua', fontSize: 12, color: AppColors.inkSoft),
                  ),
                ),
                Text(
                  '완주 기록',
                  style: TextStyle(fontFamily: 'Jua', fontSize: 12, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
          for (int i = 0; i < _entries.length; i++) ...<Widget>[
            Container(height: 1, color: Colors.black.withOpacity(0.06)),
            _rankRow(_entries[i], winner.finishTime),
          ],
        ],
      ),
    );
  }

  Widget _rankRow(RaceEntry e, double winnerTime) {
    final bool isWinner = e.rank == 1;
    final bool isLoser = e.rank == _entries.length && _entries.length >= 2;
    final String medal;
    if (e.rank == 1) {
      medal = '🥇';
    } else if (e.rank == 2) {
      medal = '🥈';
    } else if (e.rank == 3) {
      medal = '🥉';
    } else {
      medal = '${e.rank}';
    }
    final double gap = e.finishTime - winnerTime;
    return Container(
      color: isWinner
          ? const Color(0x1481C784)
          : (isLoser ? const Color(0x14E53935) : Colors.transparent),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 34,
            child: e.rank <= 3
                ? Text(medal, style: const TextStyle(fontSize: 19, height: 1.0))
                : Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.ink.withOpacity(0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      medal,
                      style: const TextStyle(
                        fontFamily: 'BarlowCondensed',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.ink,
                        height: 1.0,
                      ),
                    ),
                  ),
          ),
          CharacterAvatar(character: e.participant.character, size: 30, showEmoji: false),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  e.participant.nickname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 15, color: AppColors.ink, height: 1.2),
                ),
                Text(
                  '${e.participant.character.name}${e.participant.isBot ? ' 🤖' : ''}',
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 11, color: AppColors.inkSoft, height: 1.2),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${e.finishTime.toStringAsFixed(2)}초',
                style: const TextStyle(
                  fontFamily: 'BarlowCondensed',
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  height: 1.1,
                  color: AppColors.ink,
                ),
              ),
              if (e.rank > 1)
                Text(
                  '+${gap.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontFamily: 'BarlowCondensed',
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    height: 1.1,
                    color: AppColors.inkSoft,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomButtons() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 10 + MediaQuery.of(context).padding.bottom * 0.3),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.black.withOpacity(0.06))),
      ),
      child: Row(
        children: <Widget>[
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 54),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: _backToLobby,
            icon: const Icon(Icons.meeting_room_outlined, size: 20),
            label: const Text('대기실로', style: TextStyle(fontFamily: 'Jua', fontSize: 16)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: _raceAgain,
              icon: const Icon(Icons.replay),
              label: const Text('다시 달리기', style: TextStyle(fontFamily: 'Jua', fontSize: 20)),
            ),
          ),
        ],
      ),
    );
  }
}
