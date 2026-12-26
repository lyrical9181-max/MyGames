import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/race_models.dart';
import '../services/race_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/countdown_overlay.dart';
import '../widgets/live_rank_board.dart';
import '../widgets/race_track.dart';
import 'result_screen.dart';

/// 실시간 경주 트랙 화면 — 60fps AnimationController 로 시뮬레이션을 재생
class RaceScreen extends StatefulWidget {
  final List<RaceParticipant> participants;
  final int seed;
  final String stake;
  final String roomName;
  final String roomCode;

  /// true 면 이 화면에서 3·2·1 카운트다운을 직접 표시 (빠른 연습 / 다시 달리기)
  /// false 면 대기실에서 이미 카운트다운을 마쳤으므로 바로 출발
  final bool showCountdown;

  const RaceScreen({
    super.key,
    required this.participants,
    required this.seed,
    this.stake = '아아 쏘기 ☕',
    this.roomName = '헤이루저',
    required this.roomCode,
    this.showCountdown = true,
  });

  @override
  State<RaceScreen> createState() => _RaceScreenState();
}

class _RaceScreenState extends State<RaceScreen> with SingleTickerProviderStateMixin {
  late final RaceSimulation _sim;
  late final AnimationController _controller;
  bool _running = false;
  bool _finishing = false;
  bool _showGo = false;
  Timer? _goTimer;

  @override
  void initState() {
    super.initState();
    _sim = RaceEngine.simulate(participants: widget.participants, seed: widget.seed);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: math.max(1000, (_sim.duration * 1000).round())),
    )..addStatusListener(_onStatus);
    if (!widget.showCountdown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _beginRace(goFlash: true);
      });
    }
  }

  @override
  void dispose() {
    _goTimer?.cancel();
    _controller.removeStatusListener(_onStatus);
    _controller.dispose();
    super.dispose();
  }

  void _onCountdownDone() {
    _beginRace(goFlash: false);
  }

  void _beginRace({required bool goFlash}) {
    if (!mounted || _running) return;
    setState(() {
      _running = true;
      _showGo = goFlash;
    });
    HapticFeedback.heavyImpact();
    _controller.forward();
    if (goFlash) {
      _goTimer?.cancel();
      _goTimer = Timer(const Duration(milliseconds: 850), () {
        if (mounted) setState(() => _showGo = false);
      });
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _finishRace();
    }
  }

  void _finishRace() {
    if (_finishing || !mounted) return;
    setState(() => _finishing = true);
    Future<void>.delayed(const Duration(milliseconds: 850), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            simulation: _sim,
            stake: widget.stake,
            roomName: widget.roomName,
            roomCode: widget.roomCode,
          ),
        ),
      );
    });
  }

  void _skipToResult() {
    if (!_running || _finishing) return;
    _controller.stop();
    _controller.value = 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grassDark,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? _) {
                final double t = _controller.value * _sim.duration;
                return Column(
                  children: <Widget>[
                    _buildHeader(t),
                    Expanded(child: RaceTrack(simulation: _sim, time: t)),
                    LiveRankBoard(simulation: _sim, time: t),
                  ],
                );
              },
            ),
            // 이벤트 팝업 (가운데 위쪽)
            if (_running)
              Positioned(
                top: 50,
                left: 16,
                right: 16,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (BuildContext context, Widget? _) {
                      final double t = _controller.value * _sim.duration;
                      final RaceEvent? ev = _sim.popupAt(t);
                      return AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (Widget child, Animation<double> anim) {
                          return FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, -0.35),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          );
                        },
                        child: ev == null
                            ? const SizedBox.shrink(key: ValueKey<String>('no-event'))
                            : _EventBubble(
                                key: ValueKey<String>('${ev.time.toStringAsFixed(3)}-${ev.code}'),
                                event: ev,
                                nickname: _sim.participants[ev.racerIndex].nickname,
                              ),
                      );
                    },
                  ),
                ),
              ),
            // 출발! 플래시 (대기실 카운트다운 후 경기장 진입 시)
            if (_showGo)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Text(
                      '출발!',
                      style: TextStyle(
                        fontFamily: 'Jua',
                        fontSize: 96,
                        color: AppColors.gold,
                        shadows: const <Shadow>[
                          Shadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 6)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            // 카운트다운 (이 화면에서 직접 시작하는 경우)
            if (widget.showCountdown && !_running)
              CountdownOverlay(dark: true, onComplete: _onCountdownDone),
            // 결승! 배너
            if (_finishing)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    color: Colors.black.withOpacity(0.35),
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
                      decoration: BoxDecoration(
                        color: AppColors.boardDark,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.gold, width: 2.5),
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text('🏁', style: TextStyle(fontSize: 40)),
                          SizedBox(height: 4),
                          Text(
                            '결승! 결과 집계 중...',
                            style: TextStyle(fontFamily: 'Jua', fontSize: 22, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(double t) {
    final List<int> order = _sim.ranksAt(t);
    final String leaderName = order.isEmpty ? '-' : _sim.participants[order.first].nickname;
    final double shown = t > _sim.lastFinishTime ? _sim.lastFinishTime : t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 2),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.red,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'LIVE',
              style: TextStyle(
                fontFamily: 'BarlowCondensed',
                fontWeight: FontWeight.w700,
                fontSize: 15,
                letterSpacing: 1.5,
                height: 1.1,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '1위 $leaderName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 15, color: Colors.white, height: 1.2),
                ),
                Text(
                  '${widget.roomName} · 벌칙: ${widget.stake}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Jua', fontSize: 11, color: Colors.white.withOpacity(0.75)),
                ),
              ],
            ),
          ),
          Text(
            '${shown.toStringAsFixed(2)}s',
            style: const TextStyle(
              fontFamily: 'BarlowCondensed',
              fontWeight: FontWeight.w700,
              fontSize: 24,
              color: AppColors.gold,
            ),
          ),
          IconButton(
            tooltip: '결과 바로보기',
            onPressed: _running && !_finishing ? _skipToResult : null,
            icon: Icon(
              Icons.skip_next_rounded,
              color: _running ? Colors.white : Colors.white24,
            ),
          ),
        ],
      ),
    );
  }
}

class _EventBubble extends StatelessWidget {
  final RaceEvent event;
  final String nickname;

  const _EventBubble({super.key, required this.event, required this.nickname});

  @override
  Widget build(BuildContext context) {
    final Color accent = event.isGood ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
    final Color bg = event.isGood ? const Color(0xFFFFF8E1) : const Color(0xFFFFEBEE);
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: accent, width: 2.2),
          boxShadow: <BoxShadow>[
            BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(event.emoji, style: const TextStyle(fontSize: 19, height: 1.0)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '$nickname · ${event.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Jua', fontSize: 15.5, color: accent, height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
