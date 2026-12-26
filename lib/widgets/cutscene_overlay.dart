import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/character.dart';
import '../theme/app_theme.dart';
import 'racer_assets.dart';

/// 필살기 발동 순간 화면 중앙에 크게 뜨는 3초 컷신 오버레이 (v2.0)
///
/// - 16:9 mp4(`assets/v2/cutscenes/{id}.mp4`)를 자동 재생하고, 끝나면 [onDone] 호출
/// - 재생 실패/에셋 누락 시에도 크래시 없이 3D 캐릭터 이미지로 부드럽게 대체(fallback)
/// - 우측 상단 "건너뛰기" 버튼 제공
class CutsceneOverlay extends StatefulWidget {
  final RacerCharacter character;
  final String nickname;
  final String skillTitle;

  /// 재생 완료/건너뛰기/실패 시 호출
  final VoidCallback onDone;

  /// 안전 최대 재생 시간(초) — 이 시간이 지나면 무조건 종료
  final double maxSeconds;

  const CutsceneOverlay({
    super.key,
    required this.character,
    required this.nickname,
    required this.skillTitle,
    required this.onDone,
    this.maxSeconds = 3.35,
  });

  @override
  State<CutsceneOverlay> createState() => _CutsceneOverlayState();
}

class _CutsceneOverlayState extends State<CutsceneOverlay> {
  VideoPlayerController? _controller;
  Timer? _timer;
  bool _ready = false; // 영상 첫 프레임 재생 가능
  bool _failed = false; // 영상 재생 실패 → 이미지 fallback
  bool _done = false; // onDone 1회 보장

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      Duration(milliseconds: (widget.maxSeconds * 1000).round()),
      _finish,
    );
    _start();
  }

  Future<void> _start() async {
    final String path = RacerAssets.cutscenePath(widget.character.id);
    try {
      final VideoPlayerController c = VideoPlayerController.asset(path);
      _controller = c;
      c.addListener(_onVideoTick);
      await c.initialize();
      if (!mounted || _done) {
        _disposeController(c);
        return;
      }
      if (c.value.hasError) {
        _fallback();
        return;
      }
      await c.setVolume(0.28);
      await c.setLooping(false);
      await c.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      _fallback();
    }
  }

  /// 영상 재생 실패 → 3D 캐릭터 이미지 플래시로 약 1.1초 대체 후 종료
  void _fallback() {
    if (!mounted || _done) return;
    final VideoPlayerController? c = _controller;
    _controller = null;
    if (c != null) c.removeListener(_onVideoTick);
    setState(() {
      _failed = true;
      _ready = false;
    });
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1100), _finish);
    if (c != null) _disposeController(c);
  }

  void _onVideoTick() {
    final VideoPlayerController? c = _controller;
    if (c == null) return;
    final VideoPlayerValue v = c.value;
    if (v.hasError) {
      _fallback();
      return;
    }
    if (!v.isInitialized) return;
    final Duration total = v.duration;
    if (total > Duration.zero && v.position >= total - const Duration(milliseconds: 70)) {
      _finish();
    }
  }

  void _disposeController(VideoPlayerController c) {
    c.removeListener(_onVideoTick);
    c.dispose().catchError((Object _) {});
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _timer?.cancel();
    _timer = null;
    final VideoPlayerController? c = _controller;
    _controller = null;
    if (c != null) _disposeController(c);
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    final VideoPlayerController? c = _controller;
    _controller = null;
    if (c != null) _disposeController(c);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RacerCharacter ch = widget.character;
    return Container(
      color: Colors.black.withOpacity(0.86),
      child: SafeArea(
        child: Stack(
          children: <Widget>[
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // 상단 이름표 (누구의 필살기인지)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: ch.color,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: AppColors.gold, width: 2),
                        boxShadow: <BoxShadow>[
                          BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 3)),
                        ],
                      ),
                      child: Text(
                        '${ch.emoji} ${widget.nickname} · ${ch.skillName}',
                        style: const TextStyle(fontFamily: 'Jua', fontSize: 18, color: Colors.white, height: 1.2),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // 16:9 컷신 무대
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.gold, width: 3),
                          boxShadow: <BoxShadow>[
                            BoxShadow(color: Colors.black.withOpacity(0.55), blurRadius: 22, offset: const Offset(0, 8)),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _buildStage(ch),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.skillTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Jua',
                        fontSize: 26,
                        color: AppColors.gold,
                        shadows: <Shadow>[Shadow(color: Color(0xCC000000), blurRadius: 8, offset: Offset(0, 3))],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ch.name} — ${ch.skillName}',
                      style: TextStyle(fontFamily: 'Jua', fontSize: 13, color: Colors.white.withOpacity(0.8)),
                    ),
                  ],
                ),
              ),
            ),
            // 건너뛰기 버튼
            Positioned(
              top: 4,
              right: 8,
              child: TextButton.icon(
                onPressed: _finish,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.black.withOpacity(0.55),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                    side: BorderSide(color: Colors.white.withOpacity(0.55), width: 1.2),
                  ),
                ),
                icon: const Icon(Icons.skip_next_rounded, size: 20),
                label: const Text(
                  '건너뛰기',
                  style: TextStyle(fontFamily: 'Jua', fontSize: 13, height: 1.1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 영상 or 로딩(3D 캐릭터 포스터) or 실패(캐릭터 이미지 대체)
  Widget _buildStage(RacerCharacter ch) {
    final VideoPlayerController? c = _controller;
    final bool playing = _ready && c != null && !_failed;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // 포스터: 영상 준비 전/실패 시 보여줄 3D 실사 캐릭터 이미지
        Image.asset(
          RacerAssets.charPath(ch.id),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
            return Container(
              color: ch.color.withOpacity(0.35),
              alignment: Alignment.center,
              child: Text(ch.emoji, style: const TextStyle(fontSize: 72)),
            );
          },
        ),
        if (playing) VideoPlayer(c),
        if (!playing && !_failed)
          Container(
            color: Colors.black.withOpacity(0.30),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 34,
              height: 34,
              child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.gold),
            ),
          ),
        if (_failed)
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${ch.name} 필살기 발동!',
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 14, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
