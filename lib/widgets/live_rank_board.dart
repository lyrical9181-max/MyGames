import 'package:flutter/material.dart';

import '../models/race_models.dart';
import '../services/race_engine.dart';
import '../theme/app_theme.dart';

/// 실시간 순위 전광판 (2열 × 4행) — [time] 시점 순위를 매 프레임 갱신
class LiveRankBoard extends StatelessWidget {
  final RaceSimulation simulation;
  final double time;

  const LiveRankBoard({super.key, required this.simulation, required this.time});

  @override
  Widget build(BuildContext context) {
    final List<int> order = simulation.ranksAt(time);
    final int n = order.length;
    final int rows = (n / 2).ceil();
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 2, 8, 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.boardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int r = 0; r < rows; r++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Row(
                children: <Widget>[
                  Expanded(child: _cell(order[r * 2], r * 2)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: (r * 2 + 1 < n)
                        ? _cell(order[r * 2 + 1], r * 2 + 1)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(int racerIndex, int rankIdx) {
    final RaceParticipant p = simulation.participants[racerIndex];
    final bool finished = simulation.hasFinished(racerIndex, time);
    Color badge;
    Color badgeText;
    if (rankIdx == 0) {
      badge = const Color(0xFFFFD54F);
      badgeText = Colors.black87;
    } else if (rankIdx == 1) {
      badge = const Color(0xFFCFD8DC);
      badgeText = Colors.black87;
    } else if (rankIdx == 2) {
      badge = const Color(0xFFFFAB91);
      badgeText = Colors.black87;
    } else {
      badge = Colors.white24;
      badgeText = Colors.white;
    }
    return SizedBox(
      height: 21,
      child: Row(
        children: <Widget>[
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: badge, borderRadius: BorderRadius.circular(6)),
            child: Text(
              '${rankIdx + 1}',
              style: TextStyle(
                fontFamily: 'BarlowCondensed',
                fontWeight: FontWeight.w700,
                fontSize: 13,
                height: 1.0,
                color: badgeText,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(p.character.emoji, style: const TextStyle(fontSize: 12, height: 1.0)),
          const SizedBox(width: 3),
          Expanded(
            child: Text(
              p.nickname,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Jua',
                fontSize: 12,
                height: 1.1,
                color: finished ? const Color(0xFFFFE082) : Colors.white,
              ),
            ),
          ),
          if (finished) const Text('🏁', style: TextStyle(fontSize: 11, height: 1.0)),
        ],
      ),
    );
  }
}
