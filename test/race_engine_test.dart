import 'package:flutter_test/flutter_test.dart';
import 'package:hey_loser/models/character.dart';
import 'package:hey_loser/models/race_models.dart';
import 'package:hey_loser/services/race_engine.dart';

List<RaceParticipant> _eightRacers() {
  final List<RaceParticipant> list = <RaceParticipant>[];
  for (int i = 0; i < RacerCharacter.all.length; i++) {
    list.add(RaceParticipant(
      slotIndex: i,
      nickname: '러너${i + 1}',
      characterId: RacerCharacter.all[i].id,
      isBot: i != 0,
    ));
  }
  return list;
}

void main() {
  test('같은 seed → 완전히 동일한 레이스 (결정론)', () {
    final RaceSimulation a = RaceEngine.simulate(participants: _eightRacers(), seed: 20261226);
    final RaceSimulation b = RaceEngine.simulate(participants: _eightRacers(), seed: 20261226);
    expect(a.finishOrder, b.finishOrder);
    for (int i = 0; i < 8; i++) {
      expect(a.finishTimes[i], b.finishTimes[i]);
      expect(a.progressOf(i, 12.5), b.progressOf(i, 12.5));
    }
    expect(a.events.length, b.events.length);
    expect(a.duration, b.duration);
  });

  test('순위는 1..8 로 유일하고 완주 시각은 엄격히 증가한다', () {
    for (int seed = 1; seed <= 150; seed++) {
      final RaceSimulation sim = RaceEngine.simulate(participants: _eightRacers(), seed: seed);
      final List<RaceEntry> result = sim.buildResult();
      expect(result.length, 8);
      double prev = -1;
      for (int k = 0; k < result.length; k++) {
        expect(result[k].rank, k + 1);
        expect(result[k].finishTime, greaterThan(prev));
        prev = result[k].finishTime;
      }
      expect(result.first.finishTime, greaterThanOrEqualTo(23.5));
      expect(result.last.finishTime, lessThan(34.0));
      // 확정 완주 시각에 정확히 결승선 통과, 그 직전에는 아직 트랙 안
      for (final RaceEntry e in result) {
        expect(sim.positionOf(e.racerIndex, e.finishTime), closeTo(1000.0, 0.001));
        expect(sim.positionOf(e.racerIndex, e.finishTime - 0.05), lessThan(1000.0));
      }
    }
  });

  test('완주 확정된 주자의 순위는 뒤늦은 스킬로도 바뀌지 않는다 (순위 락)', () {
    for (int seed = 1; seed <= 80; seed++) {
      final RaceSimulation sim = RaceEngine.simulate(participants: _eightRacers(), seed: seed);
      final List<RaceEntry> result = sim.buildResult();
      final double tAfterFirst = result.first.finishTime + 0.01;
      final List<int> ranks = sim.ranksAt(tAfterFirst);
      expect(ranks.first, result.first.racerIndex);
      final List<int> finalRanks = sim.ranksAt(sim.lastFinishTime + 0.5);
      expect(finalRanks, result.map((RaceEntry e) => e.racerIndex).toList());
    }
  });

  test('8인 모두 우승·꼴찌를 고르게 나눠 가진다 (구조적 공정성)', () {
    final Map<String, int> wins = <String, int>{};
    final Map<String, int> lasts = <String, int>{};
    const int n = 1200;
    for (int seed = 1; seed <= n; seed++) {
      final RaceSimulation sim = RaceEngine.simulate(participants: _eightRacers(), seed: seed);
      final List<RaceEntry> result = sim.buildResult();
      final String w = result.first.participant.characterId;
      final String l = result.last.participant.characterId;
      wins[w] = (wins[w] ?? 0) + 1;
      lasts[l] = (lasts[l] ?? 0) + 1;
    }
    for (final RacerCharacter c in RacerCharacter.all) {
      final double winRate = (wins[c.id] ?? 0) / n;
      final double lastRate = (lasts[c.id] ?? 0) / n;
      expect((winRate - 0.125).abs(), lessThan(0.035), reason: '${c.id} 우승률 $winRate');
      expect((lastRate - 0.125).abs(), lessThan(0.035), reason: '${c.id} 꼴찌율 $lastRate');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
