import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// 3 · 2 · 1 · 출발! 카운트다운 오버레이.
/// [onComplete] 은 "출발!" 이 잠깐 보인 뒤 호출됩니다. (총 약 3초)
class CountdownOverlay extends StatefulWidget {
  final int from;
  final VoidCallback onComplete;
  final bool dark;

  const CountdownOverlay({
    super.key,
    this.from = 3,
    required this.onComplete,
    this.dark = false,
  });

  @override
  State<CountdownOverlay> createState() => _CountdownOverlayState();
}

class _CountdownOverlayState extends State<CountdownOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _current;
  Timer? _timer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _current = widget.from;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
    )..forward();
    HapticFeedback.mediumImpact();
    _timer = Timer.periodic(const Duration(milliseconds: 750), (Timer timer) {
      if (!mounted) return;
      if (_current <= 0) {
        timer.cancel();
        if (!_done) {
          _done = true;
          widget.onComplete();
        }
        return;
      }
      setState(() {
        _current -= 1;
        _controller.forward(from: 0);
      });
      if (_current == 0) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.lightImpact();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool go = _current == 0;
    final Color bg = widget.dark
        ? AppColors.grassDark.withOpacity(0.90)
        : AppColors.grass.withOpacity(0.94);
    return Positioned.fill(
      child: Container(
        color: bg,
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                go ? '🏁 레이스 시작!' : '모두 준비됐어요! 곧 출발합니다',
                style: const TextStyle(fontFamily: 'Jua', fontSize: 20, color: Colors.white70),
              ),
              const SizedBox(height: 18),
              ScaleTransition(
                scale: CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
                child: FadeTransition(
                  opacity: CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.6)),
                  child: Text(
                    go ? '출발!' : '$_current',
                    style: TextStyle(
                      fontFamily: go ? 'Jua' : 'BarlowCondensed',
                      fontWeight: FontWeight.w800,
                      fontSize: go ? 110 : 180,
                      height: 1.0,
                      color: go ? AppColors.gold : Colors.white,
                      shadows: const <Shadow>[
                        Shadow(color: Color(0x80000000), blurRadius: 16, offset: Offset(0, 6)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              if (!go)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 36),
                  child: Text(
                    '전원 레디 완료! 손에 땀을 쥐고 지켜보세요 🏇',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Jua', fontSize: 16, color: Colors.white.withOpacity(0.85)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
