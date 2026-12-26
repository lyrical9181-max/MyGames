import 'dart:math' as math;

import '../models/race_models.dart';
import '../utils/num_utils.dart';

/// 가중치 있는 "발동 횟수" 항목 (예: 1회 40%, 2회 40%, 3회 20%)
class WeightedCount {
  final int count;
  final double weight;
  const WeightedCount(this.count, this.weight);
}

/// 캐릭터별 레이스 파라미터.
/// `tools/race_engine_monte_carlo.py` 의 PARAMS 와 1:1 로 유지됩니다.
class CharacterRaceParams {
  final double wobble; // 부드러운 속도 흔들림 진폭

  final double skillProb; // 레이스 시작 시 필살기 발동 확률
  final List<WeightedCount> skillCounts; // 발동 시 터지는 횟수 분포
  final double skillMultiplier;
  final double skillDuration;

  final double penaltyProb; // 레이스 시작 시 단점 발동 확률
  final List<WeightedCount> penaltyCounts;
  final double penaltyMultiplier;
  final double penaltyDuration;

  final double adjacentStartleChance; // 치즈팡: 바로 앞 주자의 이벤트에 반응할 확률 (0이면 미사용)

  // 냥무라비 전용 (최종 순위에 따라 일섬 연출이 달라짐)
  final double topIssenP; // 상위권(1~3위): 2번째 일섬 추가 확률 (첫 일섬은 보장)
  final double midIssenP; // 중위권: 일섬 발동 확률
  final double midDozeP; // 중위권(일섬 없음): '또 잠듦' 확률
  final double bottomDozeP; // 하위권: '또 잠듦' 확률

  const CharacterRaceParams({
    required this.wobble,
    this.skillProb = 0.55,
    this.skillCounts = const <WeightedCount>[],
    this.skillMultiplier = 1.5,
    this.skillDuration = 1.8,
    this.penaltyProb = 0.45,
    this.penaltyCounts = const <WeightedCount>[],
    this.penaltyMultiplier = 0.5,
    this.penaltyDuration = 1.6,
    this.adjacentStartleChance = 0.0,
    this.topIssenP = 0.35,
    this.midIssenP = 0.52,
    this.midDozeP = 0.40,
    this.bottomDozeP = 0.20,
  });
}

const WeightedCount _w1 = WeightedCount(1, 0.50);
const WeightedCount _w2 = WeightedCount(2, 0.50);

/// 8인 캐릭터 레이스 파라미터 (Monte Carlo 10,000판으로 검증된 최종 밸런스)
///
/// [공정 순위 구조]
///  - 레이스 시작 시 Fisher–Yates 셔플로 최종 순위(finalOrder)를 먼저 확정 →
///    모든 캐릭터의 우승/꼴찌 확률이 수학적으로 정확히 1/참가자수 (= 8인 기준 12.5%).
///  - 아래 파라미터(필살기·단점)는 그 위에서 **확률적으로 발동**해 가속/정지/역전 드라마를 만든다.
///    (평범하게 달리는 판, 필살기 대역전, 패널티 자멸이 모두 존재)
const Map<String, CharacterRaceParams> kRaceParams = <String, CharacterRaceParams>{
  // 1. 다비 — 펄럭펄럭 비행(×1.85, 1.9s) / 쉬야 타임...(완전 정지 1.8s)
  'dabi': CharacterRaceParams(
    wobble: 0.10,
    skillProb: 0.55,
    skillCounts: <WeightedCount>[WeightedCount(1, 0.40), WeightedCount(2, 0.40), WeightedCount(3, 0.20)],
    skillMultiplier: 1.85,
    skillDuration: 1.9,
    penaltyProb: 0.45,
    penaltyCounts: <WeightedCount>[WeightedCount(1, 0.60), WeightedCount(2, 0.40)],
    penaltyMultiplier: 0.0,
    penaltyDuration: 1.8,
  ),
  // 2. 냥무라비 — 일섬!!(선두 바로 앞으로 순간이동 / 이미 1등이 들어왔으면 2등으로!) / 또 잠듦...(×0.10, 1.8s)
  'nyangmurabi': CharacterRaceParams(
    wobble: 0.09,
    penaltyMultiplier: 0.10,
    penaltyDuration: 1.8,
    topIssenP: 0.35,
    midIssenP: 0.52,
    midDozeP: 0.40,
    bottomDozeP: 0.20,
  ),
  // 3. 시뚱바 — 떼굴떼굴!(×1.95, 2.0s) / 냠냠...(완전 정지 1.6s)
  'sittungba': CharacterRaceParams(
    wobble: 0.10,
    skillProb: 0.55,
    skillCounts: <WeightedCount>[_w1, _w2],
    skillMultiplier: 1.95,
    skillDuration: 2.0,
    penaltyProb: 0.70,
    penaltyCounts: <WeightedCount>[
      WeightedCount(1, 0.35),
      WeightedCount(2, 0.40),
      WeightedCount(3, 0.25),
    ],
    penaltyMultiplier: 0.0,
    penaltyDuration: 1.6,
  ),
  // 4. 람쥐썬더 — 번개 돌진!(×2.20, 1.6s) / 폼 잡는 중...(×0.20, 1.7s)
  'ramjwi': CharacterRaceParams(
    wobble: 0.12,
    skillProb: 0.55,
    skillCounts: <WeightedCount>[_w1, _w2],
    skillMultiplier: 2.20,
    skillDuration: 1.6,
    penaltyProb: 0.45,
    penaltyCounts: <WeightedCount>[WeightedCount(1, 0.55), WeightedCount(2, 0.45)],
    penaltyMultiplier: 0.20,
    penaltyDuration: 1.7,
  ),
  // 5. 거북킹 — 로켓 점화!!(×2.60, 1.7s) / 어억 뒤집힘...(×0.28, 1.6s)
  'geobukking': CharacterRaceParams(
    wobble: 0.08,
    skillProb: 0.55,
    skillCounts: <WeightedCount>[_w1, _w2],
    skillMultiplier: 2.60,
    skillDuration: 1.7,
    penaltyProb: 0.45,
    penaltyCounts: <WeightedCount>[WeightedCount(1, 0.55), WeightedCount(2, 0.45)],
    penaltyMultiplier: 0.28,
    penaltyDuration: 1.6,
  ),
  // 6. 치즈팡 — 우다다 폭발!!(×2.00, 1.9s) / 깜짝이야!(제자리 점프 0.9s, 앞사람 반응 50%)
  'cheezepang': CharacterRaceParams(
    wobble: 0.12,
    skillProb: 0.55,
    skillCounts: <WeightedCount>[_w1, _w2],
    skillMultiplier: 2.00,
    skillDuration: 1.9,
    penaltyProb: 0.60,
    penaltyCounts: <WeightedCount>[WeightedCount(1, 0.65), WeightedCount(2, 0.35)],
    penaltyMultiplier: 0.0,
    penaltyDuration: 0.9,
    adjacentStartleChance: 0.50,
  ),
  // 7. 카피바라떼 — 귤 떨어져!!(×2.50, 1.9s) / 평온 산책(×0.40, 1.8s)
  'capybaratte': CharacterRaceParams(
    wobble: 0.06,
    skillProb: 0.50,
    skillCounts: <WeightedCount>[_w1, _w2],
    skillMultiplier: 2.50,
    skillDuration: 1.9,
    penaltyProb: 0.50,
    penaltyCounts: <WeightedCount>[WeightedCount(1, 0.55), WeightedCount(2, 0.45)],
    penaltyMultiplier: 0.40,
    penaltyDuration: 1.8,
  ),
  // 8. 펭귄총사 — 배 슬라이딩~(×2.10, 2.0s) / 어? 너무 갔네...(×0.05, 2.0s)
  'penguin': CharacterRaceParams(
    wobble: 0.12,
    skillProb: 0.55,
    skillCounts: <WeightedCount>[_w1, _w2],
    skillMultiplier: 2.10,
    skillDuration: 2.0,
    penaltyProb: 0.45,
    penaltyCounts: <WeightedCount>[const WeightedCount(1, 1.0)],
    penaltyMultiplier: 0.05,
    penaltyDuration: 2.0,
  ),
};

CharacterRaceParams raceParamsFor(String characterId) =>
    kRaceParams[characterId] ?? kRaceParams['dabi']!;

/// 미리 계산된 레이스 시뮬레이션 결과 (재생 전용 + 순위/이벤트 정보)
class RaceSimulation {
  static const double trackLength = 1000.0; // 트랙 길이 (m)
  static const double dt = 1.0 / 60.0; // 시뮬레이션 스텝 (60Hz)
  static const double tailSeconds = 1.4; // 마지막 주자 완주 후 여운(초)
  static const double kControl = 1.15; // 목표 페이스 추종 이득
  static const double ctrlMin = 0.55; // 제어 속도 하한 배수
  static const double ctrlMax = 1.60; // 제어 속도 상한 배수 (만회 스퍼트)

  final List<RaceParticipant> participants;
  final int seed;
  final double duration; // 재생 총 길이(초) = lastFinishTime + tailSeconds
  final double lastFinishTime;
  final List<List<double>> _samples; // [주자][스텝] 거리(m) — 확정 완주 시각에 맞춰 보정된 최종 타임라인
  final List<double> finishTimes; // 주자별 완주 기록(초) — 확정된 순위는 절대 덮어쓰지 않음
  final List<int> finishOrder; // 최종 순위 (1등부터, 주자 인덱스 순서)
  final List<RaceEvent> events; // 시간순 (최종 타임라인 기준)
  final List<RaceEvent> popups; // 화면 팝업용 (헤드라인 이벤트, 최소 간격 유지)

  RaceSimulation._({
    required this.participants,
    required this.seed,
    required this.duration,
    required this.lastFinishTime,
    required List<List<double>> samples,
    required this.finishTimes,
    required this.finishOrder,
    required this.events,
    required this.popups,
  }) : _samples = samples;

  /// 시각 t(초)에서 주자 위치(m). 샘플 사이는 선형 보간 → 60fps 부드러운 재생.
  double positionOf(int racerIndex, double t) {
    final List<double> s = _samples[racerIndex];
    if (s.isEmpty) return 0.0;
    if (t <= 0) return s.first;
    final double exact = t / dt;
    final int i0 = exact.floor();
    if (i0 >= s.length - 1) return s.last;
    final double f = exact - i0;
    return s[i0] + (s[i0 + 1] - s[i0]) * f;
  }

  /// 0.0 ~ 1.0 진행률
  double progressOf(int racerIndex, double t) =>
      clampDouble(positionOf(racerIndex, t) / trackLength, 0.0, 1.0);

  /// 시각 t 에 이 주자가 이미 완주했는지
  bool hasFinished(int racerIndex, double t) => t >= finishTimes[racerIndex];

  /// 현재 시각 t 기준 순위 (1등부터).
  /// 이미 완주한 주자는 finishTime 순서로 락 — 뒤에서 스킬이 터져도 순위가 바뀌지 않는다.
  List<int> ranksAt(double t) {
    final List<int> idx = List<int>.generate(participants.length, (int i) => i);
    idx.sort((int a, int b) {
      final bool fa = t >= finishTimes[a];
      final bool fb = t >= finishTimes[b];
      if (fa && fb) return finishTimes[a].compareTo(finishTimes[b]);
      if (fa) return -1;
      if (fb) return 1;
      final double pa = positionOf(a, t);
      final double pb = positionOf(b, t);
      final int c = pb.compareTo(pa);
      return c != 0 ? c : a.compareTo(b);
    });
    return idx;
  }

  /// 시각 t 에 이 주자에게 진행 중인 이벤트(연출용). 없으면 null.
  RaceEvent? activeEventFor(int racerIndex, double t) {
    RaceEvent? found;
    for (final RaceEvent e in events) {
      if (e.time > t) break;
      if (e.racerIndex != racerIndex) continue;
      if (t < e.time + e.duration) found = e;
    }
    return found;
  }

  /// 시각 t 에 화면에 띄울 팝업 이벤트
  RaceEvent? popupAt(double t, {double hold = 1.7}) {
    for (int i = popups.length - 1; i >= 0; i--) {
      final RaceEvent e = popups[i];
      if (e.time > t) continue;
      if (t < e.time + hold) return e;
      return null;
    }
    return null;
  }

  /// 최종 순위표 (1위 ~ 꼴찌)
  List<RaceEntry> buildResult() {
    return List<RaceEntry>.generate(finishOrder.length, (int k) {
      final int racerIndex = finishOrder[k];
      return RaceEntry(
        rank: k + 1,
        racerIndex: racerIndex,
        participant: participants[racerIndex],
        finishTime: finishTimes[racerIndex],
      );
    });
  }
}

/// 시드 기반 결정론적 난수 (MINSTD Lehmer — Python 시뮬레이터와 동일)
class SeededRng {
  int _s;
  SeededRng(int seed) : _s = (seed.abs() % 2147483646) + 1;

  int _next() {
    _s = (_s * 48271) % 2147483647;
    return _s;
  }

  double nextDouble() => _next() / 2147483647.0;

  double range(double a, double b) => a + (b - a) * nextDouble();

  int nextInt(int max) => _next() % max;

  bool chance(double p) => nextDouble() < p;
}

class _Scheduled {
  final double time;
  final int racer;
  final int seq;
  final String code;
  final double mult;
  final double dur;
  final bool good;
  final String source; // 'skill' | 'penalty'
  const _Scheduled(this.time, this.racer, this.seq, this.code, this.mult, this.dur, this.good, this.source);
}

class _RawEvent {
  final double time;
  final int racer;
  final RaceEventKind kind;
  final String code;
  final double mult;
  final double dur;
  final String? effect;
  final bool good;
  final String source;
  final double? jumpMeters;
  const _RawEvent(this.time, this.racer, this.kind, this.code, this.mult, this.dur, this.effect, this.good, this.source, {this.jumpMeters});
}

class _Pres {
  final String emoji;
  final String title;
  const _Pres(this.emoji, this.title);
}

const Map<String, _Pres> _kPres = <String, _Pres>{
  'skill_dabi': _Pres('🪽', '펄럭펄럭 비행!'),
  'pen_dabi': _Pres('💧', '쉬야 타임...'),
  'skill_nyangmurabi': _Pres('⚡', '일섬!!'),
  'pen_nyangmurabi': _Pres('😴', '또 잠듦...'),
  'skill_sittungba': _Pres('🌀', '떼굴떼굴!'),
  'pen_sittungba': _Pres('🍖', '냠냠...'),
  'skill_ramjwi': _Pres('⚡', '번개 돌진!'),
  'pen_ramjwi': _Pres('🕺', '폼 잡는 중...'),
  'skill_geobukking': _Pres('🚀', '로켓 점화!!'),
  'pen_geobukking': _Pres('🔄', '어억 뒤집힘...'),
  'skill_cheezepang': _Pres('💥', '우다다 폭발!!'),
  'pen_cheezepang': _Pres('😱', '깜짝이야!'),
  'skill_capybaratte': _Pres('🍊', '귤 떨어져!!'),
  'pen_capybaratte': _Pres('🍃', '평온 산책...'),
  'skill_penguin': _Pres('🐧', '배 슬라이딩~'),
  'pen_penguin': _Pres('❓', '어? 너무 갔네...'),
  'cheeseStartle': _Pres('😱', '깜짝이야!'),
  'issen': _Pres('⚡', '일섬!!'),
  'boost': _Pres('⚡', '부스터 발동!'),
  'cheer': _Pres('📣', '관중 함성에 신남!'),
  'banana': _Pres('🍌', '바나나 밟음!'),
  'water': _Pres('💧', '물 한 모금 마심...'),
  'slip': _Pres('💦', '미끄러졌다!'),
  'glanceLeader': _Pres('👀', '앞사람 눈치 보는 중...'),
};

const Map<String, String> _kSkillEffect = <String, String>{
  'dabi': 'fly',
  'sittungba': 'roll',
  'ramjwi': 'thunder',
  'geobukking': 'rocket',
  'cheezepang': 'udada',
  'capybaratte': 'citrus',
  'penguin': 'slide',
};

const Map<String, String> _kPenaltyEffect = <String, String>{
  'dabi': 'pee',
  'nyangmurabi': 'zzz',
  'sittungba': 'snack',
  'ramjwi': 'pose',
  'geobukking': 'flip',
  'cheezepang': 'jump',
  'capybaratte': 'stroll',
  'penguin': 'offtrack',
};

int _pickWeightedCount(SeededRng rng, List<WeightedCount> items) {
  double total = 0.0;
  for (final WeightedCount w in items) {
    total += w.weight;
  }
  final double r = rng.nextDouble() * total;
  double acc = 0.0;
  for (final WeightedCount w in items) {
    acc += w.weight;
    if (r < acc) return w.count;
  }
  return items.last.count;
}

/// 헤이루저 경주 엔진 (v2 — 공정 순위 구조).
///
/// 같은 참가자 + 같은 seed → 언제나 완전히 동일한 레이스(순위/기록/이벤트).
/// `tools/race_engine_monte_carlo.py` 와 동일한 수식·상수·난수 순서를 사용합니다.
class RaceEngine {
  RaceEngine._();

  static RaceSimulation simulate({
    required List<RaceParticipant> participants,
    required int seed,
  }) {
    final SeededRng rng = SeededRng(seed);
    final int n = participants.length;
    final List<String> ids = participants.map((RaceParticipant p) => p.characterId).toList();
    const double track = RaceSimulation.trackLength;
    const double dt = RaceSimulation.dt;

    // ---- A) 최종 순위: Fisher–Yates 무편향 셔플 → 우승/괼찌 확률 정확히 1/n ----
    final List<int> finalOrder = List<int>.generate(n, (int i) => i);
    for (int i = n - 1; i > 0; i--) {
      final int j = rng.nextInt(i + 1);
      final int tmp = finalOrder[i];
      finalOrder[i] = finalOrder[j];
      finalOrder[j] = tmp;
    }

    // ---- B) finalOrder 순서대로 완주 시각 배정 ----
    final List<double> finishTime = List<double>.filled(n, 0.0);
    double tcur = rng.range(23.5, 25.5);
    if (n > 0) finishTime[finalOrder[0]] = tcur;
    for (int k = 1; k < n; k++) {
      double gap = rng.range(0.06, 0.40);
      if (rng.chance(0.22)) {
        gap += rng.range(0.20, 0.70);
      }
      tcur += gap;
      finishTime[finalOrder[k]] = tcur;
    }

    // ---- C) 속도 흔들림 사인파 + 목표 곡선 파라미터 (난수 호출 순서 고정) ----
    final List<double> phaseA = List<double>.generate(n, (_) => rng.range(0, 2 * math.pi));
    final List<double> phaseB = List<double>.generate(n, (_) => rng.range(0, 2 * math.pi));
    final List<double> phaseC = List<double>.generate(n, (_) => rng.range(0, 2 * math.pi));
    final List<double> wA = List<double>.generate(n, (_) => rng.range(0.9, 1.5));
    final List<double> wB = List<double>.generate(n, (_) => rng.range(2.0, 3.0));
    final List<double> wC = List<double>.generate(n, (_) => rng.range(4.5, 6.5));
    final List<double> curveAmp = List<double>.generate(n, (_) => rng.range(6.0, 16.0));
    final List<double> curveW = List<double>.generate(n, (_) => rng.range(0.45, 1.05));
    final List<double> curvePhi = List<double>.generate(n, (_) => rng.range(0, 2 * math.pi));

    // ---- D) 캐릭터별 이벤트 예약 (확률 발동) ----
    final List<_Scheduled> scheduled = <_Scheduled>[];
    final List<bool> penaltyOn = List<bool>.filled(n, false);
    int seq = 0;

    final int nyangIdx = ids.indexOf('nyangmurabi');
    double? nyangWakeT;
    double nyangSlow = 1.0;
    final List<List<double>> nyangIssen = <List<double>>[]; // [[time, jump]] (jump < 0 이면 leader-relative)
    int nyangIssenIdx = 0;
    bool nyangWoke = false;

    for (int i = 0; i < n; i++) {
      final String cid = ids[i];
      final CharacterRaceParams p = raceParamsFor(cid);
      final double T = finishTime[i];

      if (cid == 'nyangmurabi') {
        final int rank = finalOrder.indexOf(i) + 1;
        if (rank <= math.min(3, n)) {
          // 상위권 → 각성 일섬 보장
          nyangSlow = rng.range(0.58, 0.68);
          final double t1 = math.min(T * rng.range(0.58, 0.74), T - 2.0);
          nyangWakeT = t1;
          nyangIssen.add(<double>[t1, -1.0]); // -1 = 선두 바로 앞 순간이동
          if (rng.chance(p.topIssenP)) {
            final double t2 = math.min(T - 1.2, t1 + rng.range(2.0, 3.5));
            if (t2 > t1 + 0.8) {
              nyangIssen.add(<double>[t2, -1.0]);
            }
          }
        } else if (rank >= math.max(n - 1, 2)) {
          // 하위권 → 일섬이 안 터지거나, 너무 늦게/짧게
          nyangSlow = rng.range(0.62, 0.72);
          final double wake = T * rng.range(0.42, 0.58);
          nyangWakeT = wake;
          final double r = rng.nextDouble();
          if (r < 0.45) {
            // 일섬 없음
          } else if (r < 0.80) {
            nyangIssen.add(<double>[T * rng.range(0.68, 0.80), rng.range(6.0, 16.0)]);
          }
          if (rng.chance(p.bottomDozeP)) {
            scheduled.add(_Scheduled(
              rng.range(3.0, math.max(3.2, wake)),
              i,
              seq++,
              'pen_nyangmurabi',
              p.penaltyMultiplier,
              p.penaltyDuration,
              false,
              'penalty',
            ));
          }
        } else {
          // 중위권 → 확률적 일섬
          if (rng.chance(p.midIssenP)) {
            nyangSlow = rng.range(0.66, 0.76);
            final double t1 = math.min(T * rng.range(0.45, 0.68), T - 2.5);
            nyangWakeT = t1;
            nyangIssen.add(<double>[t1, -1.0]);
          } else {
            nyangSlow = 1.0;
            nyangWakeT = null;
            if (rng.chance(p.midDozeP)) {
              scheduled.add(_Scheduled(
                rng.range(3.0, math.max(3.2, T - 2.8)),
                i,
                seq++,
                'pen_nyangmurabi',
                p.penaltyMultiplier,
                p.penaltyDuration,
                false,
                'penalty',
              ));
            }
          }
        }
        continue;
      }

      final bool skillOn = rng.chance(p.skillProb);
      final bool penOn = rng.chance(p.penaltyProb);
      penaltyOn[i] = penOn;
      final double hi = math.max(3.3, T - 2.8);
      if (skillOn) {
        final int cnt = _pickWeightedCount(rng, p.skillCounts);
        for (int k = 0; k < cnt; k++) {
          scheduled.add(_Scheduled(
            rng.range(3.0, hi),
            i,
            seq++,
            'skill_$cid',
            p.skillMultiplier,
            p.skillDuration,
            true,
            'skill',
          ));
        }
      }
      if (penOn) {
        final int cnt = _pickWeightedCount(rng, p.penaltyCounts);
        for (int k = 0; k < cnt; k++) {
          scheduled.add(_Scheduled(
            rng.range(3.0, hi),
            i,
            seq++,
            'pen_$cid',
            p.penaltyMultiplier,
            p.penaltyDuration,
            false,
            'penalty',
          ));
        }
      }
    }
    scheduled.sort((_Scheduled a, _Scheduled b) {
      final int c = a.time.compareTo(b.time);
      return c != 0 ? c : a.seq.compareTo(b.seq);
    });
    int schedIdx = 0;

    // ---- E) 원시(raw) 시뮬레이션 ----
    final List<double> pos = List<double>.filled(n, 0.0);
    final List<double> segT0 = List<double>.filled(n, 0.0);
    final List<double> segP0 = List<double>.filled(n, 0.0);
    final List<double> rawFinish = List<double>.filled(n, -1.0);
    int finished = 0;
    final List<List<double>> activeEnd = List<List<double>>.generate(n, (_) => <double>[]);
    final List<List<double>> activeMult = List<List<double>>.generate(n, (_) => <double>[]);
    final List<List<double>> rawSamples = List<List<double>>.generate(n, (_) => <double>[0.0]);
    final List<_RawEvent> rawEvents = <_RawEvent>[];
    double t = 0.0;
    double nextGlobal = rng.range(1.4, 2.6);
    List<int> order = List<int>.generate(n, (int i) => i);
    double leaderPos = 0.0;
    final int cheezeIdx = ids.indexOf('cheezepang');

    bool busy(int i, double now) {
      final List<double> ends = activeEnd[i];
      for (int k = 0; k < ends.length; k++) {
        if (ends[k] > now) return true;
      }
      return false;
    }

    void addEvent(int racer, _RawEvent ev) {
      rawEvents.add(ev);
      activeEnd[racer].add(ev.time + ev.dur);
      activeMult[racer].add(ev.mult);
    }

    // 치즈팡 '깜짝이야!': 단점 발동 ON 인 판에 한해, 바로 앞 순위 주자가 이벤트를 내면 놀람
    void maybeStartle(int sourceRacer, double now) {
      if (cheezeIdx < 0) return;
      final int ci = cheezeIdx;
      if (rawFinish[ci] >= 0 || ci == sourceRacer || !penaltyOn[ci] || busy(ci, now)) return;
      final int idxInOrder = order.indexOf(sourceRacer);
      if (idxInOrder < 0) return;
      if (idxInOrder + 1 < order.length && order[idxInOrder + 1] == ci) {
        final CharacterRaceParams pp = raceParamsFor('cheezepang');
        if (rng.chance(pp.adjacentStartleChance)) {
          addEvent(
            ci,
            _RawEvent(now, ci, RaceEventKind.startle, 'cheeseStartle', pp.penaltyMultiplier, pp.penaltyDuration, 'jump', false, 'startle'),
          );
        }
      }
    }

    while (t < 60.0 && finished < n) {
      // 미완주자 순위 (완주자는 finishTime 락 — 스킬이 덮어쓸 수 없음)
      order = List<int>.generate(n, (int i) => i).where((int i) => rawFinish[i] < 0).toList()
        ..sort((int a, int b) {
          final int c = pos[b].compareTo(pos[a]);
          return c != 0 ? c : a.compareTo(b);
        });
      leaderPos = order.isNotEmpty ? pos[order[0]] : 0.0;

      // ---- 예약 이벤트 발동 ----
      while (schedIdx < scheduled.length && scheduled[schedIdx].time <= t) {
        final _Scheduled s = scheduled[schedIdx];
        schedIdx++;
        final int ri = s.racer;
        if (rawFinish[ri] >= 0 || pos[ri] >= track - 15 || busy(ri, t)) continue;
        String? eff;
        if (s.source == 'skill') {
          eff = _kSkillEffect[ids[ri]];
        } else if (s.source == 'penalty') {
          eff = _kPenaltyEffect[ids[ri]];
        }
        addEvent(
          ri,
          _RawEvent(
            t,
            ri,
            s.source == 'skill' ? RaceEventKind.skill : RaceEventKind.penalty,
            s.code,
            s.mult,
            s.dur,
            eff,
            s.good,
            s.source,
          ),
        );
        maybeStartle(ri, t);
      }

      // ---- 냥무라비: 잠에서 깨어 재정렬(wake) + 일섬! ----
      if (nyangIdx >= 0 && rawFinish[nyangIdx] < 0) {
        final int ni = nyangIdx;
        if (!nyangWoke && nyangWakeT != null && t >= nyangWakeT) {
          nyangWoke = true;
          segT0[ni] = t;
          segP0[ni] = pos[ni];
        }
        while (nyangIssenIdx < nyangIssen.length && nyangIssen[nyangIssenIdx][0] <= t) {
          final double jump = nyangIssen[nyangIssenIdx][1];
          nyangIssenIdx++;
          if (rawFinish[ni] >= 0) break;
          double tgt;
          if (jump < 0) {
            // '미완주 선두' 바로 앞으로 순간이동 (이미 1등이 완주한 뒤라면 자연스럽게 2등 자리로)
            tgt = leaderPos + rng.range(0.0, 12.0);
          } else {
            // 하위권: 너무 늦게/짧게 터진 일섬
            tgt = pos[ni] + jump;
          }
          if (tgt > track - 1.0) tgt = track - 1.0;
          rawEvents.add(_RawEvent(t, ni, RaceEventKind.issen, 'issen', 1.0, 0.9, 'flash', true, 'skill'));
          if (tgt > pos[ni]) pos[ni] = tgt;
          segT0[ni] = t;
          segP0[ni] = pos[ni];
          maybeStartle(ni, t);
        }
      }

      // ---- 공용 돌발 이벤트 (모두에게 공평한 대칭 이벤트) ----
      if (t >= nextGlobal) {
        final List<int> cand = order
            .where((int i) => pos[i] < track - 30 && !busy(i, t) && ids[i] != 'nyangmurabi')
            .toList();
        if (cand.isNotEmpty) {
          final bool leaderEvent = rng.chance(0.30);
          final int target = leaderEvent ? cand[0] : cand[rng.nextInt(cand.length)];
          final double r = rng.nextDouble();
          String code;
          double mult;
          double dur;
          bool good;
          String? eff;
          if (leaderEvent) {
            if (r < 0.45) {
              code = 'glanceLeader';
              mult = 0.76;
              dur = 1.4;
              good = false;
              eff = null;
            } else if (r < 0.70) {
              code = 'banana';
              mult = 0.55;
              dur = 1.6;
              good = false;
              eff = 'banana';
            } else if (r < 0.88) {
              code = 'water';
              mult = 0.80;
              dur = 1.3;
              good = false;
              eff = null;
            } else {
              code = 'slip';
              mult = 0.62;
              dur = 1.2;
              good = false;
              eff = null;
            }
          } else {
            if (r < 0.30) {
              code = 'boost';
              mult = 1.45;
              dur = 1.4;
              good = true;
              eff = null;
            } else if (r < 0.47) {
              code = 'cheer';
              mult = 1.24;
              dur = 1.6;
              good = true;
              eff = null;
            } else if (r < 0.65) {
              code = 'banana';
              mult = 0.55;
              dur = 1.6;
              good = false;
              eff = 'banana';
            } else if (r < 0.80) {
              code = 'water';
              mult = 0.80;
              dur = 1.3;
              good = false;
              eff = null;
            } else {
              code = 'slip';
              mult = 0.62;
              dur = 1.2;
              good = false;
              eff = null;
            }
          }
          addEvent(
            target,
            _RawEvent(t, target, RaceEventKind.generic, code, mult, dur, eff, good, 'generic'),
          );
          maybeStartle(target, t);
        }
        nextGlobal = t + rng.range(1.4, 2.6);
      }

      // ---- 속도 계산 & 적분 (목표 페이스 곡선 + 비례 제어) ----
      for (int i = 0; i < n; i++) {
        if (rawFinish[i] >= 0) {
          rawSamples[i].add(track);
          continue;
        }
        final double T = finishTime[i];
        final double v = track / T;
        final String cid = ids[i];
        final CharacterRaceParams p = raceParamsFor(cid);
        final double env = t < T ? math.sin(math.pi * t / T) : 0.0;
        final double wobbleTerm = curveAmp[i] * math.sin(curveW[i] * t + curvePhi[i]) * env;

        double vseg;
        double target;
        if (i == nyangIdx && !nyangWoke && nyangWakeT != null) {
          vseg = v * nyangSlow;
          target = vseg * t + wobbleTerm;
        } else {
          double remT = T - segT0[i];
          if (remT < 0.08) remT = 0.08;
          vseg = (track - segP0[i]) / remT;
          target = segP0[i] + vseg * (t - segT0[i]) + wobbleTerm;
        }

        double ctrl = vseg + RaceSimulation.kControl * (target - pos[i]);
        final double lo = RaceSimulation.ctrlMin * vseg;
        final double hi = RaceSimulation.ctrlMax * vseg;
        if (ctrl < lo) {
          ctrl = lo;
        } else if (ctrl > hi) {
          ctrl = hi;
        }

        final double wob = 0.5 * math.sin(t * wA[i] + phaseA[i]) +
            0.3 * math.sin(t * wB[i] + phaseB[i]) +
            0.2 * math.sin(t * wC[i] + phaseC[i]);
        double speed = ctrl * (1.0 + p.wobble * wob);

        for (int k = 0; k < activeEnd[i].length; k++) {
          if (activeEnd[i][k] > t) speed *= activeMult[i][k];
        }

        final double prev = pos[i];
        final double nxt = prev + speed * dt;
        if (nxt >= track) {
          final double frac = nxt > prev ? (track - prev) / (nxt - prev) : 1.0;
          rawFinish[i] = t + (frac < 0.0 ? 0.0 : frac) * dt;
          pos[i] = track;
          finished++;
          rawSamples[i].add(track);
        } else {
          pos[i] = nxt;
          rawSamples[i].add(nxt);
        }
      }

      t += dt;
    }

    // 안전장치: 미완주자 (정상적으로는 발생하지 않음)
    for (int i = 0; i < n; i++) {
      if (rawFinish[i] < 0) {
        rawFinish[i] = t + 0.5 + i * 1e-6;
        rawSamples[i].add(track);
      }
    }

    // ---- F) 타임라인 정규화(time-warp): 확정 완주 시각에 정확히 결승선 통과 ----
    double lastFinish = 0.0;
    for (int i = 0; i < n; i++) {
      if (finishTime[i] > lastFinish) lastFinish = finishTime[i];
    }
    final double duration = lastFinish + RaceSimulation.tailSeconds;
    final int nSteps = (duration / dt).ceil() + 2;
    final List<double> warp = List<double>.generate(n, (int i) => rawFinish[i] / finishTime[i]);

    double rawPosAt(int i, double tau) {
      final List<double> s = rawSamples[i];
      if (tau <= 0) return s.first;
      final double exact = tau / dt;
      final int i0 = exact.floor();
      if (i0 >= s.length - 1) return s.last;
      final double f = exact - i0;
      return s[i0] + (s[i0 + 1] - s[i0]) * f;
    }

    // 최종 60Hz 샘플 (t >= finishTime[i] 이면 정확히 trackLength)
    final List<List<double>> samples = List<List<double>>.generate(n, (_) => List<double>.filled(nSteps, 0.0));
    for (int k = 0; k < nSteps; k++) {
      final double tk = k * dt;
      for (int i = 0; i < n; i++) {
        if (tk >= finishTime[i]) {
          samples[i][k] = track;
        } else {
          samples[i][k] = rawPosAt(i, tk * warp[i]);
        }
      }
    }

    // 이벤트 시각/지속시간을 최종 타임라인으로 보정
    final List<RaceEvent> finalEvents = <RaceEvent>[];
    for (int idx = 0; idx < rawEvents.length; idx++) {
      final _RawEvent e = rawEvents[idx];
      final double w = warp[e.racer];
      final _Pres pres = _kPres[e.code] ?? const _Pres('✨', '이벤트!');
      finalEvents.add(RaceEvent(
        time: e.time * w,
        racerIndex: e.racer,
        kind: e.kind,
        code: e.code,
        emoji: pres.emoji,
        title: pres.title,
        isGood: e.good,
        speedMultiplier: e.mult,
        duration: e.dur * w,
        effect: e.effect,
        jumpMeters: e.jumpMeters,
      ));
    }
    // 시간순 정렬 (동일 시각은 원래 순서 유지)
    final List<int> evOrder = List<int>.generate(finalEvents.length, (int i) => i)
      ..sort((int a, int b) {
        final int c = finalEvents[a].time.compareTo(finalEvents[b].time);
        return c != 0 ? c : a.compareTo(b);
      });
    final List<RaceEvent> events = evOrder.map((int i) => finalEvents[i]).toList();

    // 팝업: 헤드라인 이벤트를 최소 1.35초 간격으로 추림
    final List<RaceEvent> popups = <RaceEvent>[];
    for (final RaceEvent e in events) {
      if (popups.isEmpty || e.time >= popups.last.time + 1.35) {
        popups.add(e);
      }
    }

    return RaceSimulation._(
      participants: participants,
      seed: seed,
      duration: duration,
      lastFinishTime: lastFinish,
      samples: samples,
      finishTimes: finishTime,
      finishOrder: finalOrder,
      events: events,
      popups: popups,
    );
  }
}
