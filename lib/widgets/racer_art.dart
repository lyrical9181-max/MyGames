import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/character.dart';
import 'racer_assets.dart';

/// 캐릭터 벡터 아트 페인터 — 8인 전원 고유 디자인 (CustomPainter)
///
/// 1. 다비: 갈색 비글 — 긴 귀 2개가 달릴 때 펄럭펄럭
/// 2. 냥무라비: 삼각 나무 삿갓 + 눈 감은 표정 + 오른쪽 칼집 + 양손으로 잡은 칼자루
/// 3. 시뚱바: 통통한 노란 먹보 — 벌린 입(냠냠), 배 점무늬
/// 4. 람쥐썬더: 토르 망치 + 가슴 번개 마크 + 풍성한 꼬리
/// 5. 거북킹: 등껍질 로켓(노즐+불꽃) + 금색 테두리 껍질 + 왕관
/// 6. 치즈팡: 통통 치즈 고양이 — 뾰족 귀, 치즈 구멍 무늬, 수염
/// 7. 카피바라떼: 머리 위 귤(꼭지+잎), 평온한 눈
/// 8. 펭귄총사: 펭귄 몸통/날개/부리 + 총사 깃털
class RacerPainter extends CustomPainter {
  final RacerCharacter character;
  final double runPhase;
  final bool running;
  final bool boosted;

  const RacerPainter({
    required this.character,
    this.runPhase = 0.0,
    this.running = false,
    this.boosted = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final _Art a = _Art(canvas, size, runPhase, running, boosted);
    switch (character.art) {
      case CharacterArt.dabi:
        _paintDabi(a);
        break;
      case CharacterArt.nyangmurabi:
        _paintNyangmurabi(a);
        break;
      case CharacterArt.sittungba:
        _paintSittungba(a);
        break;
      case CharacterArt.ramjwi:
        _paintRamjwi(a);
        break;
      case CharacterArt.geobukking:
        _paintGeobukking(a);
        break;
      case CharacterArt.cheezepang:
        _paintCheezepang(a);
        break;
      case CharacterArt.capybaratte:
        _paintCapybaratte(a);
        break;
      case CharacterArt.penguin:
        _paintPenguin(a);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant RacerPainter old) {
    return old.runPhase != runPhase ||
        old.running != running ||
        old.boosted != boosted ||
        old.character.id != character.id;
  }

  // ── 1. 다비 (수컷 비글) ──────────────────────────────────────────────
  void _paintDabi(_Art a) {
    final Color fur = character.color; // #8B5A2B
    final Color furDark = a.darken(fur, 0.28);
    final Color tan = const Color(0xFFD9B382);
    final Color cream = const Color(0xFFFFF6E5);
    final double s1 = a.running ? math.sin(a.phase) : 0.0;
    final double s2 = a.running ? math.sin(a.phase + math.pi) : 0.0;

    // 꼬리 (짧게 위로, 신나서 흔들)
    final double wag = a.running ? math.sin(a.phase * 2) * 0.05 : 0.0;
    a.line(0.22, 0.50, 0.10 + wag, 0.36, cream, 0.06);

    // 다리 4개
    a.leg(0.30, 0.66, 0.27 + 0.12 * s1, 0.93, tan, 0.065);
    a.leg(0.40, 0.66, 0.39 + 0.12 * s2, 0.93, cream, 0.065);
    a.leg(0.62, 0.66, 0.60 + 0.12 * s2, 0.93, cream, 0.065);
    a.leg(0.72, 0.66, 0.74 + 0.12 * s1, 0.93, tan, 0.065);

    // 몸통 + 배 + 등 무늬
    a.oval(0.48, 0.56, 0.56, 0.34, fur);
    a.oval(0.47, 0.64, 0.40, 0.16, cream);
    a.oval(0.42, 0.45, 0.26, 0.14, furDark);
    // 목
    a.oval(0.72, 0.44, 0.20, 0.22, fur);
    // 머리 + 주둥이
    a.oval(0.82, 0.30, 0.26, 0.26, fur);
    a.oval(0.92, 0.37, 0.17, 0.14, cream);
    a.oval(0.90, 0.27, 0.10, 0.10, tan);
    a.circle(0.975, 0.345, 0.032, const Color(0xFF2B1B12)); // 코
    // 웃는 입
    a.canvas.drawPath(
      Path()
        ..moveTo(0.90 * a.w, 0.39 * a.h)
        ..quadraticBezierTo(0.93 * a.w, 0.42 * a.h, 0.96 * a.w, 0.39 * a.h),
      a.stroke(furDark, 0.018),
    );
    // 눈
    a.circle(0.86, 0.27, 0.045, Colors.white);
    a.circle(0.868, 0.27, 0.026, const Color(0xFF1B1B1B));
    a.circle(0.875, 0.258, 0.009, Colors.white);
    // 볼터치
    a.circle(0.80, 0.34, 0.024, const Color(0xCCFF8A9B));

    // ★ 비글 긴 귀 2개 — 달리면 펄럭펄럭!
    final double flap1 = a.running ? math.sin(a.phase * 1.1) * 0.55 + 0.30 : 0.45;
    final double flap2 = a.running ? math.sin(a.phase * 1.1 + 0.9) * 0.55 + 0.30 : 0.35;
    a.rotateAt(0.735, 0.215, -flap1, () {
      a.canvas.drawOval(
        Rect.fromCenter(center: Offset(-0.02 * a.w, 0.15 * a.h), width: 0.15 * a.w, height: 0.34 * a.h),
        a.fill(furDark),
      );
    });
    a.rotateAt(0.845, 0.185, -flap2, () {
      a.canvas.drawOval(
        Rect.fromCenter(center: Offset(0.02 * a.w, 0.15 * a.h), width: 0.15 * a.w, height: 0.34 * a.h),
        a.fill(fur),
      );
    });
    // 빨간 목걸이
    a.line(0.70, 0.42, 0.76, 0.49, const Color(0xFFD62828), 0.045);
  }

  // ── 2. 냥무라비 (삿갓 + 칼집 사무라이 강아지) ────────────────────────
  void _paintNyangmurabi(_Art a) {
    final Color red = character.color; // #D62828
    final Color white = const Color(0xFFF6F1E7);
    final Color hat = character.accentColor; // #C9A15A (나무 삿갓)
    final Color hatDark = a.darken(hat, 0.35);
    final Color sheath = const Color(0xFF2B1B12);
    final Color gold = const Color(0xFFE3B341);
    final double s1 = a.running ? math.sin(a.phase) : 0.0;

    // 꼬리
    a.line(0.22, 0.50, 0.10, 0.40, white, 0.06);
    // 다리 (흰색)
    a.leg(0.34, 0.66, 0.33 + 0.05 * s1, 0.93, white, 0.06);
    a.leg(0.46, 0.66, 0.46, 0.93, white, 0.06);
    a.leg(0.60, 0.66, 0.60, 0.93, white, 0.06);
    a.leg(0.72, 0.66, 0.73, 0.93, white, 0.06);

    // 몸통 — 빨간 하오리
    a.oval(0.48, 0.58, 0.52, 0.32, red);
    a.oval(0.48, 0.64, 0.36, 0.16, white);
    // 머리 (흰색)
    a.oval(0.80, 0.335, 0.25, 0.235, white);
    // 옆으로 늘어진 강아지 귀
    a.oval(0.665, 0.36, 0.07, 0.13, white);
    a.oval(0.925, 0.35, 0.06, 0.12, white);

    // 눈 감은 표정 (⌒ ⌒)
    final Paint eye = a.stroke(const Color(0xFF3A2A20), 0.02);
    a.canvas.drawPath(
      Path()
        ..moveTo(0.74 * a.w, 0.345 * a.h)
        ..quadraticBezierTo(0.765 * a.w, 0.375 * a.h, 0.79 * a.w, 0.345 * a.h),
      eye,
    );
    a.canvas.drawPath(
      Path()
        ..moveTo(0.825 * a.w, 0.345 * a.h)
        ..quadraticBezierTo(0.85 * a.w, 0.375 * a.h, 0.875 * a.w, 0.345 * a.h),
      eye,
    );
    // 눈 아래 빨간 줄무늬 (젠이츠 모티브)
    a.line(0.745, 0.39, 0.765, 0.41, red, 0.018);
    a.line(0.78, 0.41, 0.80, 0.39, red, 0.018);
    a.line(0.83, 0.39, 0.85, 0.41, red, 0.018);
    // 작은 코
    a.circle(0.885, 0.385, 0.02, const Color(0xFF3A2A20));

    // ★ 삼각 나무 삿갓
    final Path hatPath = Path()
      ..moveTo(0.60 * a.w, 0.26 * a.h)
      ..lineTo(0.80 * a.w, 0.045 * a.h)
      ..lineTo(1.00 * a.w, 0.26 * a.h)
      ..close();
    a.canvas.drawPath(hatPath, a.fill(hat));
    a.canvas.drawPath(hatPath, a.stroke(hatDark, 0.02));
    a.line(0.80, 0.045, 0.72, 0.26, hatDark, 0.012);
    a.line(0.80, 0.045, 0.88, 0.26, hatDark, 0.012);
    a.line(0.62, 0.245, 0.98, 0.245, red, 0.028);

    // ★ 오른쪽에 찬 칼집 + 양손으로 쥔 칼자루
    a.line(0.64, 0.50, 0.92, 0.74, sheath, 0.06);
    a.circle(0.925, 0.745, 0.028, gold);
    a.line(0.64, 0.50, 0.54, 0.40, red, 0.052);
    a.circle(0.555, 0.415, 0.03, gold);
    a.circle(0.645, 0.505, 0.045, gold); // 손잡이(츠바)
    // 양손 (흰 앞발 두 개)
    a.circle(0.60, 0.455, 0.042, white);
    a.circle(0.645, 0.50, 0.042, white);
  }

  // ── 3. 시뚱바 (노란 먹보) ────────────────────────────────────────────
  void _paintSittungba(_Art a) {
    final Color y = character.color; // #F4B400
    final Color yDark = a.darken(y, 0.25);
    final Color cream = const Color(0xFFFFF3C4);
    final double s1 = a.running ? math.sin(a.phase) : 0.0;
    final double s2 = a.running ? math.sin(a.phase + math.pi) : 0.0;

    // 꼬리
    final double wag = a.running ? math.sin(a.phase * 2) * 0.06 : 0.0;
    a.line(0.16, 0.50, 0.05 + wag, 0.36, yDark, 0.06);
    // 짧은 다리 4개
    a.leg(0.30, 0.70, 0.27 + 0.10 * s1, 0.93, yDark, 0.065);
    a.leg(0.42, 0.72, 0.41 + 0.10 * s2, 0.93, yDark, 0.065);
    a.leg(0.60, 0.72, 0.60 + 0.10 * s2, 0.93, yDark, 0.065);
    a.leg(0.72, 0.70, 0.74 + 0.10 * s1, 0.93, yDark, 0.065);
    // 통통 몸통
    a.oval(0.48, 0.56, 0.62, 0.46, y);
    a.oval(0.50, 0.66, 0.40, 0.22, cream);
    // 등 반점
    a.oval(0.28, 0.44, 0.12, 0.09, yDark);
    a.oval(0.44, 0.37, 0.10, 0.08, yDark);
    // 늘어진 귀 2개
    a.oval(0.34, 0.30, 0.12, 0.18, yDark);
    a.oval(0.54, 0.24, 0.11, 0.16, yDark);
    // 반짝이는 큰 눈 2개
    a.circle(0.62, 0.44, 0.055, Colors.white);
    a.circle(0.63, 0.445, 0.032, const Color(0xFF1B1B1B));
    a.circle(0.638, 0.432, 0.011, Colors.white);
    a.circle(0.78, 0.42, 0.05, Colors.white);
    a.circle(0.79, 0.425, 0.03, const Color(0xFF1B1B1B));
    a.circle(0.798, 0.412, 0.010, Colors.white);
    a.circle(0.56, 0.55, 0.03, const Color(0xB3FF6B6B));
    // 벌린 입 (냠냠!)
    final double chomp = a.running ? (math.sin(a.phase * 1.6) * 0.5 + 0.5) : 0.4;
    a.oval(0.75, 0.57, 0.13, 0.08 + 0.05 * chomp, const Color(0xFF7A2E1D));
    a.oval(0.75, 0.59 + 0.03 * chomp, 0.08, 0.04 + 0.02 * chomp, const Color(0xFFFF8A9B));
    a.rect(0.70, 0.535, 0.03, 0.02, Colors.white);
    a.circle(0.70, 0.40, 0.018, yDark);
  }

  // ── 4. 람쥐썬더 (토르 망치 + 번개) ────────────────────────────────────
  void _paintRamjwi(_Art a) {
    final Color body = character.color; // #4361EE
    final Color bodyDark = a.darken(body, 0.25);
    final Color bolt = character.accentColor; // #FFD166
    final Color lightBody = a.lighten(body, 0.35);
    final double s1 = a.running ? math.sin(a.phase) : 0.0;
    final double s2 = a.running ? math.sin(a.phase + math.pi) : 0.0;

    // ★ 람쥐 꼬리 (풍성하게 말려 올라간 꼬리)
    a.oval(0.12, 0.40, 0.16, 0.30, lightBody);
    a.oval(0.10, 0.34, 0.09, 0.16, bolt);
    // 다리 4개
    a.leg(0.30, 0.68, 0.28 + 0.10 * s1, 0.93, bodyDark, 0.065);
    a.leg(0.42, 0.68, 0.41 + 0.10 * s2, 0.93, bodyDark, 0.065);
    a.leg(0.60, 0.68, 0.60 + 0.10 * s2, 0.93, bodyDark, 0.065);
    a.leg(0.70, 0.68, 0.72 + 0.10 * s1, 0.93, bodyDark, 0.065);
    // 몸통 (으쓱!)
    a.oval(0.46, 0.57, 0.50, 0.33, body);
    a.oval(0.46, 0.64, 0.34, 0.15, lightBody);
    // 가슴 번개 마크
    final Path boltPath = Path()
      ..moveTo(0.47 * a.w, 0.47 * a.h)
      ..lineTo(0.41 * a.w, 0.575 * a.h)
      ..lineTo(0.465 * a.w, 0.575 * a.h)
      ..lineTo(0.43 * a.w, 0.67 * a.h)
      ..lineTo(0.54 * a.w, 0.55 * a.h)
      ..lineTo(0.48 * a.w, 0.55 * a.h)
      ..lineTo(0.52 * a.w, 0.47 * a.h)
      ..close();
    a.canvas.drawPath(boltPath, a.fill(bolt));
    // 머리
    a.oval(0.80, 0.31, 0.26, 0.25, body);
    // 뾰족 귀 2개 (안쪽 노랑)
    a.poly(<List<double>>[
      <double>[0.68, 0.21],
      <double>[0.70, 0.05],
      <double>[0.79, 0.185],
    ], body);
    a.poly(<List<double>>[
      <double>[0.82, 0.185],
      <double>[0.90, 0.045],
      <double>[0.94, 0.21],
    ], body);
    a.poly(<List<double>>[
      <double>[0.705, 0.185],
      <double>[0.715, 0.10],
      <double>[0.765, 0.18],
    ], bolt);
    a.poly(<List<double>>[
      <double>[0.845, 0.18],
      <double>[0.895, 0.095],
      <double>[0.915, 0.19],
    ], bolt);
    // 주둥이
    a.oval(0.905, 0.37, 0.15, 0.13, lightBody);
    a.circle(0.955, 0.35, 0.028, const Color(0xFF1B1B1B));
    // 자신만만한 눈 + 눈썹
    a.circle(0.80, 0.30, 0.045, Colors.white);
    a.circle(0.808, 0.30, 0.026, const Color(0xFF1B1B1B));
    a.circle(0.815, 0.288, 0.009, Colors.white);
    a.line(0.745, 0.245, 0.815, 0.265, bodyDark, 0.022);
    a.canvas.drawPath(
      Path()
        ..moveTo(0.87 * a.w, 0.39 * a.h)
        ..quadraticBezierTo(0.90 * a.w, 0.42 * a.h, 0.93 * a.w, 0.385 * a.h),
      a.stroke(bodyDark, 0.018),
    );
    // ★ 토르 망치 (들어 올린 앞발)
    a.line(0.80, 0.42, 0.90, 0.20, const Color(0xFF7A4A1D), 0.05);
    a.rotateAt(0.92, 0.14, -0.25, () {
      final RRect head = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 0.24 * a.w, height: 0.135 * a.h),
        Radius.circular(0.025 * a.w),
      );
      a.canvas.drawRRect(head, a.fill(const Color(0xFFB0BEC5)));
      a.canvas.drawRRect(head, a.stroke(const Color(0xFF546E7A), 0.018));
      a.canvas.drawRect(
        Rect.fromCenter(center: Offset(-0.10 * a.w, 0), width: 0.025 * a.w, height: 0.135 * a.h),
        a.fill(bolt),
      );
      a.canvas.drawRect(
        Rect.fromCenter(center: Offset(0.10 * a.w, 0), width: 0.025 * a.w, height: 0.135 * a.h),
        a.fill(bolt),
      );
    });
    a.circle(0.79, 0.42, 0.045, body);
    // 번개 스파크
    a.line(0.70, 0.12, 0.74, 0.16, bolt, 0.022);
    a.line(0.74, 0.16, 0.71, 0.18, bolt, 0.022);
    a.line(0.98, 0.24, 1.01, 0.20, bolt, 0.018);
  }

  // ── 5. 거북킹 (등껍질 로켓 + 왕관) ───────────────────────────────────
  void _paintGeobukking(_Art a) {
    final Color skin = character.color; // #2A9D8F
    final Color shell = a.darken(skin, 0.30);
    final Color rim = character.accentColor; // #F2C14E
    final Color skinLight = a.lighten(skin, 0.35);

    // 다리 4개 (짧고 둥근)
    a.oval(0.28, 0.86, 0.15, 0.14, skin);
    a.oval(0.42, 0.88, 0.15, 0.13, skinLight);
    a.oval(0.58, 0.88, 0.15, 0.13, skinLight);
    a.oval(0.70, 0.86, 0.15, 0.14, skin);

    // ★ 등껍질 로켓 (뒤쪽 분사구 + 불꽃)
    a.poly(<List<double>>[
      <double>[0.12, 0.62],
      <double>[0.22, 0.56],
      <double>[0.22, 0.72],
      <double>[0.12, 0.68],
    ], const Color(0xFF78909C));
    if (a.boosted || a.running) {
      final double fl = 0.8 + 0.2 * math.sin(a.phase * 2.3);
      a.poly(<List<double>>[
        <double>[0.13, 0.625],
        <double>[0.13, 0.685],
        <double>[0.13 - 0.12 * fl, 0.655 + 0.02 * math.sin(a.phase * 3)],
      ], const Color(0xFFFF8F00));
      a.poly(<List<double>>[
        <double>[0.13, 0.64],
        <double>[0.13, 0.67],
        <double>[0.13 - 0.07 * fl, 0.655],
      ], const Color(0xFFFFEB3B));
    }

    // 껍질 (돔)
    final Rect shellRect =
        Rect.fromCenter(center: a.p(0.47, 0.64), width: 0.62 * a.w, height: 0.56 * a.h);
    a.canvas.drawArc(shellRect, math.pi, math.pi, true, a.fill(shell));
    a.circle(0.36, 0.50, 0.07, a.darken(shell, 0.16));
    a.circle(0.50, 0.44, 0.075, a.darken(shell, 0.16));
    a.circle(0.63, 0.51, 0.065, a.darken(shell, 0.16));
    a.circle(0.46, 0.575, 0.06, a.darken(shell, 0.16));
    a.canvas.drawArc(shellRect, math.pi, math.pi, true, a.stroke(rim, 0.035));

    // 목 + 머리
    a.oval(0.78, 0.56, 0.20, 0.20, skin);
    a.oval(0.86, 0.44, 0.20, 0.20, skin);
    a.oval(0.905, 0.50, 0.11, 0.09, skinLight);
    a.circle(0.81, 0.41, 0.036, Colors.white);
    a.circle(0.817, 0.41, 0.021, const Color(0xFF1B1B1B));
    a.circle(0.822, 0.402, 0.007, Colors.white);
    a.circle(0.885, 0.41, 0.034, Colors.white);
    a.circle(0.892, 0.41, 0.020, const Color(0xFF1B1B1B));
    a.circle(0.897, 0.402, 0.007, Colors.white);
    a.circle(0.78, 0.49, 0.022, const Color(0xB3FF8A9B));

    // ★ 왕관
    a.poly(<List<double>>[
      <double>[0.76, 0.34],
      <double>[0.775, 0.22],
      <double>[0.815, 0.285],
      <double>[0.855, 0.20],
      <double>[0.895, 0.285],
      <double>[0.93, 0.22],
      <double>[0.945, 0.34],
    ], rim);
    a.rect(0.76, 0.325, 0.185, 0.035, a.darken(rim, 0.2));
  }

  // ── 6. 치즈팡 (통통 치즈 고양이) ─────────────────────────────────────
  void _paintCheezepang(_Art a) {
    final Color o = character.color; // #F77F00
    final Color oDark = a.darken(o, 0.25);
    final Color cheese = const Color(0xFFFFE08A);
    final Color pink = const Color(0xFFFFB4C8);
    final double s1 = a.running ? math.sin(a.phase) : 0.0;
    final double s2 = a.running ? math.sin(a.phase + math.pi) : 0.0;

    // 동그랗게 말린 꼬리
    a.line(0.18, 0.52, 0.10, 0.40, oDark, 0.06);
    a.circle(0.09, 0.35, 0.045, oDark);
    // 짧고 통통한 다리
    a.leg(0.32, 0.72, 0.30 + 0.08 * s1, 0.93, oDark, 0.07);
    a.leg(0.44, 0.74, 0.43 + 0.08 * s2, 0.93, oDark, 0.07);
    a.leg(0.60, 0.74, 0.60 + 0.08 * s2, 0.93, oDark, 0.07);
    a.leg(0.72, 0.72, 0.74 + 0.08 * s1, 0.93, oDark, 0.07);
    // 통통 몸통
    a.oval(0.48, 0.58, 0.62, 0.44, o);
    a.oval(0.46, 0.65, 0.40, 0.22, cheese);
    // ★ 치즈 구멍 무늬
    a.circle(0.28, 0.48, 0.045, oDark);
    a.circle(0.40, 0.42, 0.032, oDark);
    a.circle(0.30, 0.63, 0.028, oDark);
    // 고양이 등 줄무늬
    a.line(0.42, 0.375, 0.42, 0.43, oDark, 0.025);
    a.line(0.48, 0.36, 0.48, 0.42, oDark, 0.025);
    // 머리
    a.oval(0.80, 0.40, 0.30, 0.28, o);
    // ★ 뾰족 고양이 귀 2개
    a.poly(<List<double>>[
      <double>[0.655, 0.28],
      <double>[0.67, 0.08],
      <double>[0.78, 0.225],
    ], o);
    a.poly(<List<double>>[
      <double>[0.82, 0.225],
      <double>[0.93, 0.075],
      <double>[0.948, 0.285],
    ], o);
    a.poly(<List<double>>[
      <double>[0.685, 0.255],
      <double>[0.69, 0.14],
      <double>[0.755, 0.235],
    ], pink);
    a.poly(<List<double>>[
      <double>[0.845, 0.235],
      <double>[0.915, 0.135],
      <double>[0.923, 0.26],
    ], pink);
    // 이마 줄무늬
    a.line(0.78, 0.30, 0.78, 0.35, oDark, 0.022);
    a.line(0.83, 0.295, 0.83, 0.35, oDark, 0.022);
    // 눈
    a.circle(0.74, 0.40, 0.05, Colors.white);
    a.circle(0.75, 0.405, 0.030, const Color(0xFF1B1B1B));
    a.circle(0.757, 0.393, 0.010, Colors.white);
    a.circle(0.87, 0.395, 0.048, Colors.white);
    a.circle(0.88, 0.40, 0.028, const Color(0xFF1B1B1B));
    a.circle(0.887, 0.388, 0.010, Colors.white);
    // 분홍 코 + ω 입
    a.poly(<List<double>>[
      <double>[0.795, 0.47],
      <double>[0.825, 0.47],
      <double>[0.81, 0.495],
    ], pink);
    final Paint mouth = a.stroke(oDark, 0.018);
    a.canvas.drawPath(
      Path()
        ..moveTo(0.775 * a.w, 0.51 * a.h)
        ..quadraticBezierTo(0.795 * a.w, 0.535 * a.h, 0.81 * a.w, 0.51 * a.h),
      mouth,
    );
    a.canvas.drawPath(
      Path()
        ..moveTo(0.81 * a.w, 0.51 * a.h)
        ..quadraticBezierTo(0.825 * a.w, 0.535 * a.h, 0.845 * a.w, 0.51 * a.h),
      mouth,
    );
    // 수염
    a.line(0.68, 0.50, 0.60, 0.475, oDark, 0.014);
    a.line(0.68, 0.535, 0.60, 0.55, oDark, 0.014);
    a.line(0.91, 0.495, 0.975, 0.47, oDark, 0.014);
    a.line(0.91, 0.53, 0.975, 0.55, oDark, 0.014);
    a.circle(0.69, 0.52, 0.032, const Color(0xB3FF8A9B));
  }

  // ── 7. 카피바라떼 (머리 위 귤) ───────────────────────────────────────
  void _paintCapybaratte(_Art a) {
    final Color mint = character.color; // #4ECDC4
    final Color mintDark = a.darken(mint, 0.25);
    final Color mintLight = a.lighten(mint, 0.42);
    final Color orange = character.accentColor; // #FF9F1C
    final double s1 = a.running ? math.sin(a.phase) : 0.0;
    final double s2 = a.running ? math.sin(a.phase + math.pi) : 0.0;

    // 다리 4개 (통통)
    a.leg(0.30, 0.72, 0.28 + 0.07 * s1, 0.93, mintDark, 0.075);
    a.leg(0.42, 0.74, 0.41 + 0.07 * s2, 0.93, mintDark, 0.075);
    a.leg(0.58, 0.74, 0.58 + 0.07 * s2, 0.93, mintDark, 0.075);
    a.leg(0.70, 0.72, 0.72 + 0.07 * s1, 0.93, mintDark, 0.075);
    // 몸통 (통통한 카피바라)
    final RRect body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: a.p(0.48, 0.59), width: 0.60 * a.w, height: 0.40 * a.h),
      Radius.circular(0.16 * a.h),
    );
    a.canvas.drawRRect(body, a.fill(mint));
    a.oval(0.47, 0.66, 0.40, 0.18, mintLight);
    // 머리 (큼직한 사각 주둥이)
    final RRect head = RRect.fromRectAndRadius(
      Rect.fromCenter(center: a.p(0.81, 0.40), width: 0.30 * a.w, height: 0.28 * a.h),
      Radius.circular(0.09 * a.h),
    );
    a.canvas.drawRRect(head, a.fill(mint));
    a.oval(0.93, 0.46, 0.10, 0.11, mintLight);
    // 작은 동그란 귀 2개
    a.circle(0.705, 0.275, 0.035, mintDark);
    a.circle(0.845, 0.265, 0.032, mintDark);
    // 평온한 눈
    a.oval(0.76, 0.385, 0.035, 0.022, const Color(0xFF1B1B1B));
    a.oval(0.865, 0.38, 0.033, 0.021, const Color(0xFF1B1B1B));
    // 평온한 코/입
    a.circle(0.935, 0.44, 0.022, const Color(0xFF1B3B38));
    a.canvas.drawPath(
      Path()
        ..moveTo(0.90 * a.w, 0.485 * a.h)
        ..quadraticBezierTo(0.92 * a.w, 0.50 * a.h, 0.945 * a.w, 0.485 * a.h),
      a.stroke(mintDark, 0.016),
    );
    a.circle(0.72, 0.47, 0.026, const Color(0x99FF8A9B));

    // ★ 머리 위 귤 (시그니처!)
    final double bob = a.running ? math.sin(a.phase * 1.4) * 0.012 : 0.0;
    a.circle(0.79, 0.155 + bob, 0.085, orange);
    a.circle(0.765, 0.13 + bob, 0.028, const Color(0xFFFFC15E));
    a.line(0.79, 0.07 + bob, 0.80, 0.03 + bob, const Color(0xFF6D4C41), 0.018);
    a.rotateAt(0.80, 0.03 + bob, 0.5, () {
      a.canvas.drawOval(
        Rect.fromCenter(center: Offset(0.05 * a.w, 0), width: 0.10 * a.w, height: 0.05 * a.h),
        a.fill(const Color(0xFF43A047)),
      );
    });
  }

  // ── 8. 펭귄총사 (뒤뚱 펭귄) ──────────────────────────────────────────
  void _paintPenguin(_Art a) {
    final Color blue = character.color; // #1D70B8
    final Color blueDark = a.darken(blue, 0.28);
    final Color white = const Color(0xFFF7FAFC);
    final Color beak = character.accentColor; // #FF9F1C
    final double s1 = a.running ? math.sin(a.phase) : 0.0;
    final double s2 = a.running ? math.sin(a.phase + math.pi) : 0.0;

    // 뒤뚱거리는 발 2개
    a.oval(0.42 + 0.06 * s1, 0.93, 0.16, 0.09, beak);
    a.oval(0.62 + 0.06 * s2, 0.93, 0.16, 0.09, beak);
    // 뒤쪽 날개 (펄럭)
    a.rotateAt(0.46, 0.48, a.running ? math.sin(a.phase) * 0.5 : 0.25, () {
      a.canvas.drawOval(
        Rect.fromCenter(center: Offset(-0.06 * a.w, 0.12 * a.h), width: 0.13 * a.w, height: 0.30 * a.h),
        a.fill(blueDark),
      );
    });
    // 몸통 + 배
    a.oval(0.50, 0.57, 0.46, 0.56, blue);
    a.oval(0.60, 0.62, 0.30, 0.38, white);
    // 머리
    a.oval(0.68, 0.29, 0.28, 0.28, blue);
    a.oval(0.745, 0.32, 0.19, 0.17, white);
    // 눈
    a.circle(0.77, 0.275, 0.036, const Color(0xFF1B1B1B));
    a.circle(0.778, 0.263, 0.011, Colors.white);
    a.circle(0.865, 0.27, 0.034, const Color(0xFF1B1B1B));
    a.circle(0.873, 0.258, 0.011, Colors.white);
    // ★ 부리
    a.poly(<List<double>>[
      <double>[0.875, 0.315],
      <double>[1.000, 0.345],
      <double>[0.875, 0.385],
    ], beak);
    a.line(0.875, 0.35, 0.975, 0.345, a.darken(beak, 0.25), 0.014);
    a.circle(0.72, 0.38, 0.028, const Color(0xB3FF8A9B));
    // 앞쪽 날개
    a.rotateAt(0.56, 0.52, a.running ? math.sin(a.phase + 1.2) * 0.5 - 0.1 : -0.25, () {
      a.canvas.drawOval(
        Rect.fromCenter(center: Offset(-0.10 * a.w, 0.13 * a.h), width: 0.12 * a.w, height: 0.28 * a.h),
        a.fill(blueDark),
      );
    });
    // ★ 총사 깃털 장식
    a.canvas.drawPath(
      Path()
        ..moveTo(0.61 * a.w, 0.15 * a.h)
        ..quadraticBezierTo(0.56 * a.w, 0.05 * a.h, 0.66 * a.w, 0.025 * a.h),
      a.stroke(beak, 0.03),
    );
    a.circle(0.665, 0.03, 0.025, beak);
    // 제복 단추
    a.circle(0.60, 0.50, 0.018, const Color(0xFFF2C14E));
    a.circle(0.60, 0.58, 0.018, const Color(0xFFF2C14E));
  }
}

/// 페인터용 그리기 헬퍼 (좌표는 박스 비율 0..1)
class _Art {
  final Canvas canvas;
  final double w;
  final double h;
  final double phase;
  final bool running;
  final bool boosted;

  _Art(this.canvas, Size size, this.phase, this.running, this.boosted)
      : w = size.width,
        h = size.height;

  Offset p(double fx, double fy) => Offset(fx * w, fy * h);

  Paint fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  Paint stroke(Color c, double width) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = width * h
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  void oval(double cx, double cy, double rw, double rh, Color c) {
    canvas.drawOval(
      Rect.fromCenter(center: p(cx, cy), width: rw * w, height: rh * h),
      fill(c),
    );
  }

  void circle(double cx, double cy, double r, Color c) {
    canvas.drawCircle(p(cx, cy), r * h, fill(c));
  }

  void rect(double x, double y, double rw, double rh, Color c) {
    canvas.drawRect(Rect.fromLTWH(x * w, y * h, rw * w, rh * h), fill(c));
  }

  void line(double x1, double y1, double x2, double y2, Color c, double width) {
    canvas.drawLine(p(x1, y1), p(x2, y2), stroke(c, width));
  }

  void poly(List<List<double>> pts, Color c) {
    final Path path = Path()..moveTo(pts.first[0] * w, pts.first[1] * h);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i][0] * w, pts[i][1] * h);
    }
    path.close();
    canvas.drawPath(path, fill(c));
  }

  void leg(double x1, double y1, double x2, double y2, Color c, double width) {
    canvas.drawLine(p(x1, y1), p(x2, y2), stroke(c, width));
    canvas.drawCircle(p(x2, y2), width * h * 0.62, fill(c));
  }

  void rotateAt(double fx, double fy, double angle, void Function() draw) {
    canvas.save();
    canvas.translate(fx * w, fy * h);
    canvas.rotate(angle);
    draw();
    canvas.restore();
  }

  Color darken(Color c, double f) => Color.lerp(c, Colors.black, f)!;

  Color lighten(Color c, double f) => Color.lerp(c, Colors.white, f)!;
}

/// v2.0: 3D 실사 캐릭터 이미지(Image.asset)를 쓰고, 로드 실패 시에만 기존 벡터 아트로 대체합니다.
Widget _charImageOrPainter(
  RacerCharacter character, {
  double runPhase = 0.0,
  bool running = false,
  bool boosted = false,
  BoxFit fit = BoxFit.cover,
}) {
  return Image.asset(
    RacerAssets.charPath(character.id),
    fit: fit,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
      return CustomPaint(
        painter: RacerPainter(
          character: character,
          runPhase: runPhase,
          running: running,
          boosted: boosted,
        ),
      );
    },
  );
}

/// 원형(라운드) 3D 실사 캐릭터 아바타 (카드/대기실/결과 화면용)
class CharacterAvatar extends StatelessWidget {
  final RacerCharacter character;
  final double size;
  final bool showEmoji;
  final bool highlight;
  final double runPhase;
  final bool running;

  const CharacterAvatar({
    super.key,
    required this.character,
    this.size = 56,
    this.showEmoji = true,
    this.highlight = false,
    this.runPhase = 0.7,
    this.running = false,
  });

  @override
  Widget build(BuildContext context) {
    final double radius = size * 0.28;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFEDEFF2),
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: highlight ? AppColorsAccent.gold : character.color.withOpacity(0.60),
                  width: highlight ? size * 0.075 : size * 0.055,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withOpacity(0.14),
                    blurRadius: size * 0.10,
                    offset: Offset(0, size * 0.04),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: _charImageOrPainter(character, runPhase: runPhase, running: running),
            ),
          ),
          if (showEmoji)
            Positioned(
              right: -size * 0.04,
              bottom: -size * 0.04,
              child: Container(
                padding: EdgeInsets.all(size * 0.045),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: character.color.withOpacity(0.5), width: 1.5),
                ),
                child: Text(
                  character.emoji,
                  style: TextStyle(fontSize: size * 0.24, height: 1.0),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 아바타 강조 테두리 색 (순환 import 방지용 로컬 상수)
class AppColorsAccent {
  AppColorsAccent._();
  static const Color gold = Color(0xFFFFC93C);
  static const Color red = Color(0xFFD32F2F);
}

/// 트랙/결과 화면용 주자 스프라이트 — 3D 실사 캐릭터 라운드 프로필 + 바운스/기울기/회전/먼지 지원
class RacerSprite extends StatelessWidget {
  final RacerCharacter character;
  final double size; // 높이(px)
  final double runPhase;
  final bool running;
  final bool showCrown;
  final bool showEmoji;
  final bool boosted;
  final double liftPx; // 세로 오프셋(px, 음수=위로)
  final double rotation; // 회전(rad)
  final double scale;

  const RacerSprite({
    super.key,
    required this.character,
    required this.size,
    this.runPhase = 0.0,
    this.running = false,
    this.showCrown = false,
    this.showEmoji = true,
    this.boosted = false,
    this.liftPx = 0.0,
    this.rotation = 0.0,
    this.scale = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final double box = size;
    final double bob = running ? math.sin(runPhase * 2) * size * 0.07 : 0.0;
    final double borderW = math.max(1.4, size * 0.055);
    return Transform.translate(
      offset: Offset(0, liftPx + bob),
      child: Transform.rotate(
        angle: rotation,
        child: Transform.scale(
          scale: scale,
          child: SizedBox(
            width: size * 1.18,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: <Widget>[
                // 질주 먼지 (부스트/필살기 중)
                if (boosted)
                  Positioned(
                    left: 0,
                    bottom: size * 0.02,
                    child: _DustPuffs(size: size),
                  ),
                // 3D 실사 캐릭터 라운드 프로필
                Positioned(
                  left: (size * 1.18 - box) / 2,
                  top: 0,
                  width: box,
                  height: box,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDEFF2),
                      borderRadius: BorderRadius.circular(box * 0.30),
                      border: Border.all(
                        color: boosted ? AppColorsAccent.gold : Colors.white,
                        width: boosted ? borderW * 1.5 : borderW,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withOpacity(0.28),
                          blurRadius: size * 0.12,
                          offset: Offset(0, size * 0.05),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _charImageOrPainter(
                      character,
                      runPhase: runPhase,
                      running: running,
                      boosted: boosted,
                    ),
                  ),
                ),
                if (showCrown)
                  Positioned(
                    top: -size * 0.30,
                    child: Text('👑', style: TextStyle(fontSize: size * 0.46, height: 1.0)),
                  ),
                if (showEmoji)
                  Positioned(
                    left: 0,
                    top: -size * 0.05,
                    child: Text(character.emoji, style: TextStyle(fontSize: size * 0.40, height: 1.0)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 달릴 때 뒤쪽에 피어오르는 작은 먼지 두 송이
class _DustPuffs extends StatelessWidget {
  final double size;

  const _DustPuffs({required this.size});

  @override
  Widget build(BuildContext context) {
    final double d = math.max(6.0, size * 0.34);
    return SizedBox(
      width: d * 1.5,
      height: d,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            bottom: 0,
            child: Container(
              width: d * 0.8,
              height: d * 0.8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFC9A77C).withOpacity(0.65),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              width: d * 0.62,
              height: d * 0.62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE4D3BC).withOpacity(0.70),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
