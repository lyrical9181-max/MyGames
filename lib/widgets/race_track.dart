import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/character.dart';
import '../models/race_models.dart';
import '../services/race_engine.dart';
import '../utils/num_utils.dart';
import 'racer_art.dart';

/// 실시간 경주 트랙 — 잔디 8레인 + 흰 레인 라인 + 결승선 체크무늬
/// 주자 스프라이트/스킬 연출이 [time] 에 맞춰 그려집니다.
class RaceTrack extends StatelessWidget {
  final RaceSimulation simulation;
  final double time;

  const RaceTrack({super.key, required this.simulation, required this.time});

  static const double leftPad = 24.0;
  static const double rightPad = 26.0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double w = constraints.maxWidth;
            final double h = constraints.maxHeight;
            const int lanes = 8;
            final double laneH = h / lanes;
            final double trackW = math.max(40.0, w - leftPad - rightPad);
            final List<int> order = simulation.ranksAt(time);
            final int leader = order.isEmpty ? -1 : order.first;
            final double flagSize = clampDouble(laneH * 0.5, 11.0, 18.0);
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TrackPainter(laneH: laneH, leftPad: leftPad, trackW: trackW),
                  ),
                ),
                for (int i = 0; i < simulation.participants.length; i++)
                  ..._buildRacer(i, laneH, leftPad, trackW, leader),
                Positioned(
                  right: 2,
                  top: 1,
                  child: Text('🏁', style: TextStyle(fontSize: flagSize, height: 1.0)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildRacer(int i, double laneH, double leftPad, double trackW, int leader) {
    final RaceParticipant p = simulation.participants[i];
    final RacerCharacter c = p.character;
    final double progress = simulation.progressOf(i, time);
    final double x = leftPad + progress * trackW;
    final double spriteH = clampDouble(laneH * 0.84, 16.0, 50.0);
    final double spriteW = spriteH * 1.18;
    final double laneTop = i * laneH;
    final double top = laneTop + (laneH - spriteH) / 2;
    final bool finished = simulation.hasFinished(i, time);
    final bool running = !finished;
    final double phase = time * 24.0 + i * 1.9;
    final RaceEvent? fx = simulation.activeEventFor(i, time);

    double lift = 0.0;
    double rot = 0.0;
    double scale = 1.0;
    bool boosted = false;
    double fxT = 0.0;
    if (fx != null) {
      fxT = clampDouble((time - fx.time) / fx.duration, 0.0, 1.0);
      final double env = math.sin(math.pi * fxT);
      switch (fx.effect) {
        case 'fly':
        case 'thunder':
        case 'rocket':
          lift = -laneH * 0.55 * env; // 공중으로 날아오름
          rot = -0.12;
          boosted = true;
          break;
        case 'citrus':
          lift = -laneH * 0.08 * env;
          boosted = true;
          break;
        case 'udada':
          rot = math.sin(time * 30.0) * 0.05;
          boosted = true;
          break;
        case 'roll':
          rot = time * 16.0; // 공처럼 떼굴떼굴
          scale = 0.92;
          break;
        case 'slide':
          rot = -0.30; // 배 슬라이딩
          lift = laneH * 0.14;
          break;
        case 'pose':
          rot = -0.10;
          break;
        case 'jump':
          lift = -laneH * 0.40 * math.sin(fxT * math.pi * 2).abs();
          break;
        case 'flip':
          rot = math.pi + math.sin(time * 26.0) * 0.10; // 뒤집혀 버둥버둥
          lift = laneH * 0.08;
          break;
        case 'offtrack':
          lift = math.sin(fxT * math.pi * 2) * laneH * 0.32; // 코스 이탈
          rot = 0.15;
          break;
        case 'flash':
          boosted = true;
          scale = 1.06;
          break;
        case 'pee':
        case 'snack':
        case 'stroll':
        case 'zzz':
        case 'banana':
          scale = 0.97;
          break;
        default:
          break;
      }
    }
    if (c.art == CharacterArt.penguin && running) {
      rot += math.sin(phase) * 0.07; // 뒤뚱뒤뚱
    }

    final List<Widget> widgets = <Widget>[];
    if (fx != null) {
      final Widget? deco = _effectDecoration(fx, fxT, x, laneTop, laneH, spriteW, trackW);
      if (deco != null) widgets.add(deco);
    }
    widgets.add(Positioned(
      left: x - spriteW / 2,
      top: top,
      width: spriteW,
      height: spriteH,
      child: RacerSprite(
        character: c,
        size: spriteH,
        runPhase: phase,
        running: running && fx?.effect != 'roll' && fx?.effect != 'slide',
        showCrown: i == leader && running,
        boosted: boosted,
        liftPx: lift + yawBob(c, phase, running) * laneH,
        rotation: rot,
        scale: scale,
      ),
    ));
    return widgets;
  }

  /// 다비/치즈팡/펭귄 등은 살짝 통통 튀며 달림
  double yawBob(RacerCharacter c, double phase, bool running) {
    if (!running) return 0.0;
    return math.sin(phase * 2.0) * 0.03;
  }

  Widget? _effectDecoration(
    RaceEvent fx,
    double fxT,
    double x,
    double laneTop,
    double laneH,
    double spriteW,
    double trackW,
  ) {
    final double fs = clampDouble(laneH * 0.38, 11.0, 20.0);
    switch (fx.effect) {
      case 'pee':
        return Positioned(
          left: clampDouble(x - spriteW * 0.95, leftPad, leftPad + trackW - 40),
          top: laneTop + laneH * 0.70,
          child: Row(
            children: <Widget>[
              Container(
                width: 24,
                height: 9,
                decoration: BoxDecoration(
                  color: const Color(0xE6FFE066),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFFC107), width: 1),
                ),
              ),
              const SizedBox(width: 2),
              Text('💦', style: TextStyle(fontSize: fs, height: 1.0)),
            ],
          ),
        );
      case 'snack':
        return Positioned(
          left: clampDouble(x + spriteW * 0.32, leftPad, leftPad + trackW - 24),
          top: laneTop + laneH * 0.02,
          child: Text('🍖', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'flash':
        return Positioned(
          left: 0,
          top: laneTop + laneH * 0.22,
          width: clampDouble(x + spriteW * 0.5, 60.0, leftPad + trackW + 10),
          height: laneH * 0.56,
          child: Opacity(
            opacity: clampDouble(1.0 - fxT * 0.55, 0.25, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: <Color>[
                    const Color(0x00FFF176),
                    const Color(0xCCFFD166),
                    const Color(0xFFFFFDE7),
                  ],
                ),
                borderRadius: BorderRadius.circular(laneH * 0.28),
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('⚡', style: TextStyle(fontSize: fs * 1.25, height: 1.0)),
              ),
            ),
          ),
        );
      case 'slide':
        return Positioned(
          left: clampDouble(x - spriteW * 1.4, leftPad, leftPad + trackW - 30),
          top: laneTop + laneH * 0.62,
          width: clampDouble(spriteW * 1.25, 20.0, 70.0),
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0x00E1F5FE), Color(0xFFE1F5FE)],
              ),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      case 'roll':
        return Positioned(
          left: clampDouble(x - spriteW * 1.15, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.30,
          child: Text('💨', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'fly':
        return Positioned(
          left: clampDouble(x - spriteW * 1.05, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.08,
          child: Text('✨', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'thunder':
        return Positioned(
          left: clampDouble(x - spriteW * 1.25, leftPad, leftPad + trackW - 30),
          top: laneTop + laneH * 0.02,
          child: Text('⚡', style: TextStyle(fontSize: fs * 1.2, height: 1.0)),
        );
      case 'rocket':
        return Positioned(
          left: clampDouble(x - spriteW * 1.30, leftPad, leftPad + trackW - 30),
          top: laneTop + laneH * 0.40,
          child: Text('🔥', style: TextStyle(fontSize: fs * 1.1, height: 1.0)),
        );
      case 'citrus':
        return Positioned(
          left: clampDouble(x + spriteW * 0.38, leftPad, leftPad + trackW - 22),
          top: laneTop + laneH * 0.05,
          child: Text('🍊', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'udada':
        return Positioned(
          left: clampDouble(x - spriteW * 1.10, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.15,
          child: Text('💥', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'pose':
        return Positioned(
          left: clampDouble(x - spriteW * 0.1, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.0,
          child: Text('✨', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'flip':
        return Positioned(
          left: clampDouble(x - spriteW * 1.05, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.25,
          child: Text('💫', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'zzz':
        return Positioned(
          left: clampDouble(x - spriteW * 0.2, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.0,
          child: Text('💤', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'offtrack':
        return Positioned(
          left: clampDouble(x - spriteW * 1.15, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.30,
          child: Text('💦', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'stroll':
        return Positioned(
          left: clampDouble(x + spriteW * 0.36, leftPad, leftPad + trackW - 22),
          top: laneTop + laneH * 0.04,
          child: Text('🍃', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'banana':
        return Positioned(
          left: clampDouble(x - spriteW * 0.25, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.26,
          child: Text('🍌', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      case 'jump':
        return Positioned(
          left: clampDouble(x + spriteW * 0.30, leftPad, leftPad + trackW - 26),
          top: laneTop + laneH * 0.02,
          child: Text('❗', style: TextStyle(fontSize: fs, height: 1.0)),
        );
      default:
        return null;
    }
  }
}

/// 트랙 배경 페인터 (정적)
class _TrackPainter extends CustomPainter {
  final double laneH;
  final double leftPad;
  final double trackW;

  const _TrackPainter({required this.laneH, required this.leftPad, required this.trackW});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Rect full = Offset.zero & size;
    final double finishX = leftPad + trackW;

    // 잔디 배경
    canvas.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF3E9B47), Color(0xFF2C7C35)],
        ).createShader(full),
    );

    // 8개 레인 (교차 톤) + 흰 레인 라인
    for (int i = 0; i < 8; i++) {
      if (i.isEven) {
        canvas.drawRect(
          Rect.fromLTWH(0, i * laneH, w, laneH),
          Paint()..color = const Color(0x14FFFFFF),
        );
      }
      // 잔디 마름질 세로 줄무늬 (은은)
      for (double sx = leftPad; sx < finishX; sx += 26) {
        if (((sx - leftPad) / 26).floor().isEven) {
          canvas.drawRect(
            Rect.fromLTWH(sx, i * laneH, math.min(26.0, finishX - sx), laneH),
            Paint()..color = const Color(0x07000000),
          );
        }
      }
      // 레인 구분선 (흰색)
      canvas.drawLine(
        Offset(leftPad, (i + 1) * laneH),
        Offset(finishX, (i + 1) * laneH),
        Paint()
          ..color = Colors.white.withOpacity(0.85)
          ..strokeWidth = 2.0,
      );
    }

    // 왼쪽 번호 거터
    canvas.drawRect(
      Rect.fromLTWH(0, 0, leftPad, h),
      Paint()..color = const Color(0x3D000000),
    );

    // 거리 표시 (250 / 500 / 750m)
    final List<double> ticks = <double>[0.25, 0.5, 0.75];
    for (final double f in ticks) {
      final double x = leftPad + trackW * f;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, h),
        Paint()
          ..color = Colors.white.withOpacity(0.35)
          ..strokeWidth = 1.5,
      );
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: '${(f * 1000).round()}m',
          style: TextStyle(
            fontSize: clampDouble(laneH * 0.20, 8.0, 11.0),
            fontWeight: FontWeight.w700,
            color: Colors.white.withOpacity(0.75),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, 1));
    }

    // START 라인
    canvas.drawRect(
      Rect.fromLTWH(leftPad - 2, 0, 4, h),
      Paint()..color = Colors.white.withOpacity(0.9),
    );

    // ★ FINISH 체크무늬
    const double cell = 8.0;
    final double bandLeft = finishX - cell;
    final Paint black = Paint()..color = const Color(0xFF1B1B1B);
    final Paint white = Paint()..color = Colors.white;
    final int rows = (h / cell).ceil();
    for (int r = 0; r < rows; r++) {
      final double top = r * cell;
      final double hh = math.min(cell, h - top);
      if (hh <= 0) break;
      for (int c = 0; c < 2; c++) {
        final bool isBlack = (r + c) % 2 == 0;
        canvas.drawRect(
          Rect.fromLTWH(bandLeft + c * cell, top, cell, hh),
          isBlack ? black : white,
        );
      }
    }
    // 체크무늬 양옆 빨간 테두리
    final Paint redLine = Paint()..color = const Color(0xFFE53935);
    canvas.drawRect(Rect.fromLTWH(bandLeft - 2, 0, 2, h), redLine);
    canvas.drawRect(Rect.fromLTWH(finishX + cell, 0, 2, h), redLine);

    // 레인 번호 (1 ~ 8)
    for (int i = 0; i < 8; i++) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            color: Colors.white.withOpacity(0.92),
            fontFamily: 'BarlowCondensed',
            fontWeight: FontWeight.w700,
            fontSize: clampDouble(laneH * 0.42, 11.0, 16.0),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((leftPad - tp.width) / 2, i * laneH + (laneH - tp.height) / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter old) {
    return old.laneH != laneH || old.leftPad != leftPad || old.trackW != trackW;
  }
}
