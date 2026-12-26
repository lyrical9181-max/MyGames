using System;
using System.Collections.Generic;
using UnityEngine;

namespace HeyLoser
{
    /// <summary>시뮬레이션에서 만들어진 레이스 이벤트 1건 (최종 타임라인 기준)</summary>
    [Serializable]
    public class RaceEvent
    {
        public float time;            // 발동 시각(초, 레이스 시작 기준)
        public float duration;        // 폭주/패널티 지속(초) — 실제로 폭주한 시간
        public int racerIndex;
        public RaceEventKind kind;
        public string code;           // "ult_dabi" / "pen_dabi" …
        public string title;          // "펄럭펄럭 비행" / "쉬야 타임..." …
        public string effect;         // "fly" / "pee" …
        public bool isGood;
        public float speedMultiplier; // 폭주 배율(2.8~4.0x) 또는 패널티 배율(0~0.35x)
        public int targetPasses;      // 발동 시 한 방에 넘겠다고 잡은 라이벌 수(2~4)
        public int passes;            // 실제로 제친 라이벌 수 (검증 결과)

        public float EndTime { get { return time + duration; } }
    }

    /// <summary>
    /// 미리 계산된 레이스 시뮬레이션 결과 (재생 전용).
    ///   samples[racer][step] = step*Dt 초 시점의 거리(m). 선형 보간으로 60fps 부드럽게 재생.
    ///   완주 시각(finishTimes)은 Fisher–Yates 로 먼저 확정된 최종 순위 그대로이며,
    ///   필살기/패널티가 아무리 터져도 최종 순위는 절대 바뀌지 않는다.
    /// </summary>
    public class RaceSimulation
    {
        public const float TrackLength = 1000f;   // 트랙 길이(m)
        public const float Dt = 1f / 60f;         // 시뮬레이션 스텝(60Hz)
        public const float TailSeconds = 1.4f;    // 마지막 주자 완주 후 여운(초)

        public int seed;
        public RacerData[] racers;
        public float[] finishTimes;      // 주자별 완주 시각(초) — 확정 순위 순서대로 증가
        public int[] finishOrder;        // 최종 순위 (1등부터 racerIndex 나열)
        public float duration;           // 재생 총 길이(초) = lastFinishTime + TailSeconds
        public float lastFinishTime;
        public float[] rawFinish;        // 보정 전 원시 완주 시각(디버그)
        public float[] finishShift;      // 결승선 시계 보정량(초) = rawFinish - finishTime
        public RaceEvent[] events;       // 시각순
        public float[][] samples;        // [racerIndex][step]
        public float[] maxSpeed;         // 주자별 최고 속도(m/s, 디버그)

        public int RacerCount { get { return racers != null ? racers.Length : 0; } }
        public int StepCount { get { return samples != null && samples.Length > 0 ? samples[0].Length : 0; } }

        /// <summary>시각 t(초)의 거리(m). 샘플 사이는 선형 보간.</summary>
        public float PositionAt(int racer, float t)
        {
            float[] s = samples[racer];
            if (s == null || s.Length == 0) return 0f;
            if (t <= 0f) return s[0];
            double exact = t / Dt;
            int i0 = (int)Math.Floor(exact);
            if (i0 >= s.Length - 1) return s[s.Length - 1];
            float f = (float)(exact - i0);
            return s[i0] + (s[i0 + 1] - s[i0]) * f;
        }

        /// <summary>0.0 ~ 1.0 진행률</summary>
        public float ProgressAt(int racer, float t)
        {
            float p = PositionAt(racer, t) / TrackLength;
            if (p < 0f) p = 0f;
            if (p > 1f) p = 1f;
            return p;
        }

        /// <summary>시각 t 에 이 주자가 이미 완주했는지</summary>
        public bool HasFinished(int racer, float t)
        {
            return t >= finishTimes[racer];
        }

        /// <summary>
        /// 시각 t 기준 순위. 이미 완주한 주자는 finishTimes 순서로 락 → 뒤에서 스킬이 터져도 순위가 바뀌지 않는다.
        /// order[] 에 1등부터 racerIndex 를 채우고, rankOf[] (1-based, 0=미사용) 도 함께 채운다.
        /// </summary>
        public void FillRanks(float t, int[] order, int[] rankOf)
        {
            int n = RacerCount;
            for (int i = 0; i < n; i++) order[i] = i;

            // 삽입 정렬 (n ≤ 8)
            for (int i = 1; i < n; i++)
            {
                int v = order[i];
                int j = i - 1;
                while (j >= 0 && CompareRacers(v, order[j], t) < 0)
                {
                    order[j + 1] = order[j];
                    j--;
                }
                order[j + 1] = v;
            }
            if (rankOf != null)
            {
                for (int k = 0; k < n; k++) rankOf[order[k]] = k + 1;
            }
        }

        /// <summary>a 가 b 보다 앞서면 음수</summary>
        public int CompareRacers(int a, int b, float t)
        {
            bool fa = t >= finishTimes[a];
            bool fb = t >= finishTimes[b];
            if (fa && fb)
            {
                int c = finishTimes[a].CompareTo(finishTimes[b]);
                return c != 0 ? c : a.CompareTo(b);
            }
            if (fa) return -1;
            if (fb) return 1;
            float pa = PositionAt(a, t);
            float pb = PositionAt(b, t);
            if (pa > pb) return -1;
            if (pa < pb) return 1;
            return a.CompareTo(b);
        }

        /// <summary>시각 t 에 이 주자에게 진행 중인 이벤트(필살기/패널티). 없으면 null.</summary>
        public RaceEvent ActiveEventAt(int racer, float t)
        {
            RaceEvent found = null;
            RaceEvent[] evs = events;
            for (int i = 0; i < evs.Length; i++)
            {
                RaceEvent e = evs[i];
                if (e.time > t) break;
                if (e.racerIndex != racer) continue;
                if (t < e.time + e.duration) found = e;
            }
            return found;
        }

        /// <summary>시각 t 까지 발동한 이벤트 개수 (진행 티커용)</summary>
        public int EventCountUntil(float t)
        {
            int c = 0;
            RaceEvent[] evs = events;
            for (int i = 0; i < evs.Length; i++)
            {
                if (evs[i].time <= t) c++; else break;
            }
            return c;
        }
    }

    /// <summary>시드 기반 결정론적 난수 (MINSTD Lehmer — verify_fairness.py 와 동일)</summary>
    public sealed class SeededRng
    {
        private long _s;

        public SeededRng(int seed)
        {
            long a = seed < 0 ? -(long)seed : seed;
            _s = (a % 2147483646L) + 1L;
        }

        private long Next()
        {
            _s = (_s * 48271L) % 2147483647L;
            return _s;
        }

        public double NextDouble() { return Next() / 2147483647.0; }
        public double Range(double a, double b) { return a + (b - a) * NextDouble(); }
        public int NextInt(int maxExclusive) { return (int)(Next() % maxExclusive); }
        public bool Chance(double p) { return NextDouble() < p; }
    }

    /// <summary>
    /// 헤이루저 경주 시뮬레이터 (Unity판 v3.0 — 공정 순위 구조 + 폭풍 가속).
    ///
    ///  A) Fisher–Yates 무편향 셔플로 최종 순위(finalOrder)를 먼저 확정 → 8명 모두 우승/꼴찌 확률 정확히 12.5%.
    ///  B) 최종 순위 순서대로 완주 시각(finishTime, 1등 ~23.5–25.5초 + 간격) 배정.
    ///  C) 주자별 속도 흔들림 사인파 + 작전 기울기(handicap): 느린 주자는 앞에서 선행, 빠른 주자는 뒤에서 추입.
    ///  D) 캐릭터별 필살기/패널티 확률 예약.
    ///  E) 60Hz 원시 시뮬레이션 — 필살기 발동 시 순간 "폭풍 가속"(surgeMultiplier 2.8~4.0x)으로
    ///     라이벌 2~4명을 실제로 제치고, 4m 이상 앞서면 폭주 종료 → 앞선 자리를 잠시 유지(τ=1.5s) 후 원래 궤도로 복귀.
    ///     패널티는 급감속/정지 → 끝나면 최대 1.6배 속도로 만회 스퍼트.
    ///  F) 결승선 직전 마지막 6초 구간에서만 시계를 부드럽게 보정(smoothstep)해 확정 완주 시각에 정확히 통과.
    ///
    /// 이 클래스의 수식·상수·난수 호출 순서는 `tools/verify_fairness.py` 와 1:1 이다.
    /// (10,000판 검증: 우승/꼴찌 12.5% ± 0.35%p, 최종 순위 불일치 0판, 필살기 2~4명 추월 87.7%, 평균 3.0계단 상승)
    /// </summary>
    public static class RaceSimulator
    {
        // ── 상수 (verify_fairness.py 와 동일) ──────────────────────────
        public const double Track = 1000.0;
        public const double Dt = 1.0 / 60.0;
        public const double MaxT = 60.0;
        public const double TailSeconds = 1.4;
        public const double KControl = 1.15;      // 목표 페이스 추종 이득
        public const double CtrlMin = 0.55;       // 제어 속도 하한 배수 (폭주 후 숨 고르기)
        public const double CtrlMax = 1.60;       // 제어 속도 상한 배수 (패널티 후 만회 스퍼트)
        public const double VBase = 40.0;         // 기준 페이스 (1000m / 25초)
        public const double UltMaxWait = 2.5;     // 필살기 발동 대기(라이벌 2명 이상이 앞에 올 때까지)
        public const double PenMaxWait = 1.0;     // 단점 발동 대기(진행 중 이벤트가 끝날 때까지)
        public const double Handicap = 0.50;      // 최종 순위별 작전 기울기 H
        public const double UltMinDur = 0.40;     // 필살기 최소 지속(초)
        public const double Clearance = 4.0;      // 제친 라이벌과 최소 이만큼(m) 앞서야 폭주 종료
        public const double HoldTau = 1.5;        // 폭주 후 앞선 자리 유지 오프셋의 감쇠 시간상수(초)
        public const double CorrWindow = 6.0;     // 결승선 시계 보정 구간(초)

        // 한 방에 제칠 라이벌 수 (2명 42% · 3명 38% · 4명 20%)
        private static readonly int[] PassChoiceValue = { 2, 3, 4 };
        private static readonly double[] PassChoiceWeight = { 0.42, 0.38, 0.20 };

        private class Sched
        {
            public double time;
            public int racer;
            public int seq;
            public bool isUlt;
            public string code;
            public double mult;
            public double dur;
            public int passes;
        }

        private class Active
        {
            public double end;
            public double mult;
            public bool isUlt;
            public double start;
            public double dur;
            public RaceEvent ev;
            public List<int> ahead;
            public int target;
            public int passed;
        }

        /// <summary>RacerData 의 float 값을 Python 레퍼런스와 똑같은 10진수 double 로 정규화 (예: 1.8f → 1.8)</summary>
        private static double D(float v) { return Math.Round((double)v, 5); }

        private static int PickWeightedCount(SeededRng rng, int[] values, float[] weights)
        {
            double total = 0.0;
            for (int i = 0; i < weights.Length; i++) total += weights[i];
            double r = rng.NextDouble() * total;
            double acc = 0.0;
            for (int i = 0; i < weights.Length; i++)
            {
                acc += weights[i];
                if (r < acc) return values[Math.Min(i, values.Length - 1)];
            }
            return values[values.Length - 1];
        }

        private static int PickWeighted(SeededRng rng, int[] values, double[] weights)
        {
            double total = 0.0;
            for (int i = 0; i < weights.Length; i++) total += weights[i];
            double r = rng.NextDouble() * total;
            double acc = 0.0;
            for (int i = 0; i < weights.Length; i++)
            {
                acc += weights[i];
                if (r < acc) return values[i];
            }
            return values[values.Length - 1];
        }

        /// <summary>레이스 시뮬레이션 1판 생성. 같은 (racers, seed) → 언제나 완전히 동일한 결과.</summary>
        public static RaceSimulation Simulate(RacerData[] racers, int seed)
        {
            SeededRng rng = new SeededRng(seed);
            int n = racers.Length;
            double[] finishTime = new double[n];
            double[] rawFinish = new double[n];

            // ---- A) 최종 순위: Fisher–Yates 무편향 셔플 ----
            int[] finalOrder = new int[n];
            for (int i = 0; i < n; i++) finalOrder[i] = i;
            for (int i = n - 1; i > 0; i--)
            {
                int j = rng.NextInt(i + 1);
                int tmp = finalOrder[i];
                finalOrder[i] = finalOrder[j];
                finalOrder[j] = tmp;
            }

            // ---- B) finalOrder 순서대로 완주 시각 배정 ----
            double tcur = rng.Range(23.5, 25.5);
            if (n > 0) finishTime[finalOrder[0]] = tcur;
            for (int k = 1; k < n; k++)
            {
                double gap = rng.Range(0.06, 0.40);
                if (rng.Chance(0.22)) gap += rng.Range(0.20, 0.70);
                tcur += gap;
                finishTime[finalOrder[k]] = tcur;
            }

            // ---- C) 속도 흔들림(사인파 3겹) + 목표 곡선 파라미터 (난수 호출 순서 고정) ----
            double[] phaseA = new double[n];
            double[] phaseB = new double[n];
            double[] phaseC = new double[n];
            double[] wA = new double[n];
            double[] wB = new double[n];
            double[] wC = new double[n];
            double[] curveAmp = new double[n];
            double[] curveW = new double[n];
            double[] curvePhi = new double[n];
            for (int i = 0; i < n; i++) phaseA[i] = rng.Range(0.0, 2.0 * Math.PI);
            for (int i = 0; i < n; i++) phaseB[i] = rng.Range(0.0, 2.0 * Math.PI);
            for (int i = 0; i < n; i++) phaseC[i] = rng.Range(0.0, 2.0 * Math.PI);
            for (int i = 0; i < n; i++) wA[i] = rng.Range(0.9, 1.5);
            for (int i = 0; i < n; i++) wB[i] = rng.Range(2.0, 3.0);
            for (int i = 0; i < n; i++) wC[i] = rng.Range(4.5, 6.5);
            for (int i = 0; i < n; i++) curveAmp[i] = rng.Range(8.0, 22.0);
            for (int i = 0; i < n; i++) curveW[i] = rng.Range(0.5, 1.1);
            for (int i = 0; i < n; i++) curvePhi[i] = rng.Range(0.0, 2.0 * Math.PI);

            // 최종 순위별 작전 기울기: 우승자 = -H(뒤에서 추입) … 꼴찌 = +H(앞에서 선행 후 망함)
            int[] rankPos = new int[n];
            for (int k = 0; k < n; k++) rankPos[finalOrder[k]] = k;
            double[] handicap = new double[n];
            for (int i = 0; i < n; i++)
            {
                handicap[i] = -Handicap + 2.0 * Handicap * rankPos[i] / Math.Max(1, n - 1);
            }

            // ---- D) 캐릭터별 이벤트 예약 (확률 발동) ----
            List<Sched> scheduled = new List<Sched>();
            int seq = 0;
            for (int i = 0; i < n; i++)
            {
                RacerData rc = racers[i];
                double T = finishTime[i];
                if (rng.Chance(D(rc.skillProbability)))
                {
                    int cnt = PickWeightedCount(rng, rc.skillCounts, rc.skillCountWeights);
                    for (int c = 0; c < cnt; c++)
                    {
                        double tm = rng.Range(3.0, Math.Max(3.5, T - 7.0));
                        int passes = PickWeighted(rng, PassChoiceValue, PassChoiceWeight);
                        scheduled.Add(new Sched
                        {
                            time = tm, racer = i, seq = seq++, isUlt = true, code = "ult_" + rc.id,
                            mult = D(rc.surgeMultiplier), dur = D(rc.surgeDuration), passes = passes
                        });
                    }
                }
                if (rng.Chance(D(rc.penaltyProbability)))
                {
                    int cnt = PickWeightedCount(rng, rc.penaltyCounts, rc.penaltyCountWeights);
                    for (int c = 0; c < cnt; c++)
                    {
                        double tm = rng.Range(3.5, Math.Max(4.0, T - 4.2));
                        scheduled.Add(new Sched
                        {
                            time = tm, racer = i, seq = seq++, isUlt = false, code = "pen_" + rc.id,
                            mult = D(rc.penaltyMultiplier), dur = D(rc.penaltyDuration), passes = 0
                        });
                    }
                }
            }
            scheduled.Sort(delegate (Sched a, Sched b)
            {
                int c = a.time.CompareTo(b.time);
                return c != 0 ? c : a.seq.CompareTo(b.seq);
            });

            // ---- E) 원시(raw) 시뮬레이션 ----
            double[] pos = new double[n];
            double[] offset = new double[n];
            double[] segLen = new double[n];
            int[] rawSampleLen = new int[n];       // 주자별 원시 샘플 개수(측정 후 일괄 저장)
            List<double>[] rawSamples = new List<double>[n];
            for (int i = 0; i < n; i++) { rawSamples[i] = new List<double>(4096); rawSamples[i].Add(0.0); }
            double[] maxSpeedSeen = new double[n];
            int[] rawFinishFrame = new int[n];
            for (int i = 0; i < n; i++) rawFinishFrame[i] = -1;
            double[] rawFinishExact = new double[n];
            for (int i = 0; i < n; i++) rawFinishExact[i] = -1.0;
            Active[] active = new Active[n];
            List<RaceEvent> rawEvents = new List<RaceEvent>();
            List<Sched> pending = new List<Sched>();
            int schedIdx = 0;
            int finished = 0;
            double t = 0.0;
            double offsetDecay = Math.Exp(-Dt / HoldTau);
            int guard = 0;

            while (t < MaxT && finished < n)
            {
                guard++;
                if (guard > 200000) break;

                while (schedIdx < scheduled.Count && scheduled[schedIdx].time <= t)
                {
                    pending.Add(scheduled[schedIdx]);
                    schedIdx++;
                }

                // ---- 대기 중인 예약 이벤트 발동 ----
                if (pending.Count > 0)
                {
                    List<Sched> still = null;
                    for (int pi = 0; pi < pending.Count; pi++)
                    {
                        Sched s = pending[pi];
                        int ri = s.racer;
                        if (rawFinishExact[ri] >= 0.0 || pos[ri] >= Track - 15.0) continue;
                        if (active[ri] != null)
                        {
                            if (t - s.time < PenMaxWait)
                            {
                                if (still == null) still = new List<Sched>();
                                still.Add(s);
                            }
                            continue;
                        }
                        if (s.isUlt)
                        {
                            List<int> ahead = new List<int>();
                            for (int j = 0; j < n; j++)
                            {
                                if (j != ri && rawFinishExact[j] < 0.0 && pos[j] > pos[ri] + 0.05) ahead.Add(j);
                            }
                            int target = Math.Min(s.passes, ahead.Count);
                            if (target < 2 && t - s.time < UltMaxWait)
                            {
                                if (still == null) still = new List<Sched>();
                                still.Add(s);
                                continue;
                            }
                            if (target < 2) continue;   // 라이벌 2명 이상이 앞에 없으면 필살기 접지 않음(불발)

                            RaceEvent ev = new RaceEvent
                            {
                                time = (float)t, duration = 0f, racerIndex = ri, kind = RaceEventKind.Ultimate,
                                code = s.code, title = racers[ri].skillName, effect = racers[ri].ultimateEffect,
                                isGood = true, speedMultiplier = (float)s.mult, targetPasses = target, passes = 0
                            };
                            rawEvents.Add(ev);
                            active[ri] = new Active
                            {
                                end = t + s.dur, mult = s.mult, isUlt = true, start = t, dur = s.dur,
                                ev = ev, ahead = ahead, target = target, passed = 0
                            };
                        }
                        else
                        {
                            RaceEvent ev = new RaceEvent
                            {
                                time = (float)t, duration = (float)s.dur, racerIndex = ri, kind = RaceEventKind.Penalty,
                                code = s.code, title = racers[ri].penaltyName, effect = racers[ri].penaltyEffect,
                                isGood = false, speedMultiplier = (float)s.mult, targetPasses = 0, passes = 0
                            };
                            rawEvents.Add(ev);
                            active[ri] = new Active
                            {
                                end = t + s.dur, mult = s.mult, isUlt = false, start = t, dur = s.dur,
                                ev = ev, ahead = null, target = 0, passed = 0
                            };
                        }
                    }
                    pending = still ?? new List<Sched>();
                }

                // ---- 속도 계산 & 적분 ----
                for (int i = 0; i < n; i++)
                {
                    if (rawFinishExact[i] >= 0.0)
                    {
                        rawSamples[i].Add(Track);
                        continue;
                    }
                    double Ti = finishTime[i];
                    double xi = t / Ti;
                    if (xi > 1.0) xi = 1.0;
                    double hx = handicap[i];
                    double env = t < Ti ? Math.Sin(Math.PI * t / Ti) : 0.0;
                    double baseTarget = Track * (xi + hx * xi * xi * (1.0 - xi))
                        + curveAmp[i] * Math.Sin(curveW[i] * t + curvePhi[i]) * env;
                    double vseg = (Track / Ti) * (1.0 + hx * (2.0 * xi - 3.0 * xi * xi));
                    if (vseg < 8.0) vseg = 8.0;

                    // 필살기 종료 후 유지 오프셋은 천천히(τ=1.5s) 원래 궤도로 돌아간다
                    offset[i] *= offsetDecay;
                    Active act = active[i];
                    if (act != null)
                    {
                        if (act.isUlt)
                        {
                            int passed = 0;
                            for (int a = 0; a < act.ahead.Count; a++)
                            {
                                int j = act.ahead[a];
                                if (pos[j] < pos[i] - Clearance && rawFinishExact[j] < 0.0) passed++;
                            }
                            act.passed = passed;
                            if ((passed >= act.target && t - act.start >= UltMinDur) || t >= act.end)
                            {
                                act.ev.duration = (float)Math.Max(Dt, t - act.start);
                                act.ev.passes = passed;
                                active[i] = null;
                                act = null;
                                // 지금 앞서 있는 자리를 잠시 유지(숨 고르기) → 천천히 원래 궤도로 복귀
                                double off = pos[i] - baseTarget;
                                offset[i] = off > 0.0 ? off : 0.0;
                            }
                        }
                        else if (t >= act.end)
                        {
                            act.ev.duration = (float)(t - act.start);
                            active[i] = null;
                            act = null;
                        }
                    }

                    double target = baseTarget + offset[i];
                    double ctrl = vseg + KControl * (target - pos[i]);
                    double lo = CtrlMin * vseg;
                    double hi = CtrlMax * vseg;
                    if (ctrl < lo) ctrl = lo;
                    else if (ctrl > hi) ctrl = hi;

                    double wob = 0.5 * Math.Sin(t * wA[i] + phaseA[i])
                               + 0.3 * Math.Sin(t * wB[i] + phaseB[i])
                               + 0.2 * Math.Sin(t * wC[i] + phaseC[i]);
                    double speed = ctrl * (1.0 + D(racers[i].wobble) * wob);
                    if (act != null) speed *= act.mult;
                    if (speed > maxSpeedSeen[i]) maxSpeedSeen[i] = speed;

                    double prev = pos[i];
                    double nxt = prev + speed * Dt;
                    if (nxt >= Track)
                    {
                        double frac = nxt > prev ? (Track - prev) / (nxt - prev) : 1.0;
                        if (frac < 0.0) frac = 0.0;
                        if (frac > 1.0) frac = 1.0;
                        rawFinishExact[i] = t + frac * Dt;
                        pos[i] = Track;
                        finished++;
                        active[i] = null;
                        rawSamples[i].Add(Track);
                    }
                    else
                    {
                        pos[i] = nxt;
                        rawSamples[i].Add(nxt);
                    }
                }
                t += Dt;
            }

            // 안전장치: 정상적으로는 발생하지 않음
            for (int i = 0; i < n; i++)
            {
                if (rawFinishExact[i] < 0.0) rawFinishExact[i] = t + 0.5 + i * 1e-6;
            }

            // ---- F) 결승선 시계 보정: 마지막 CorrWindow 초 동안만 시계를 부드럽게 밀어 확정 완주 시각에 맞춘다 ----
            double lastFinish = 0.0;
            for (int i = 0; i < n; i++) if (finishTime[i] > lastFinish) lastFinish = finishTime[i];
            double duration = lastFinish + TailSeconds;
            int nSteps = (int)Math.Ceiling(duration / Dt) + 2;
            double[] shift = new double[n];
            for (int i = 0; i < n; i++) shift[i] = rawFinishExact[i] - finishTime[i];

            float[][] samples = new float[n][];
            for (int i = 0; i < n; i++)
            {
                double[] rs = rawSamples[i].ToArray();
                float[] row = new float[nSteps];
                for (int k = 0; k < nSteps; k++)
                {
                    double tk = k * Dt;
                    if (tk >= finishTime[i])
                    {
                        row[k] = (float)Track;
                    }
                    else
                    {
                        double x = (tk - (finishTime[i] - CorrWindow)) / CorrWindow;
                        double delta;
                        if (x <= 0.0) delta = 0.0;
                        else if (x >= 1.0) delta = shift[i];
                        else delta = shift[i] * (x * x * (3.0 - 2.0 * x));
                        double tau = tk + delta;
                        if (tau <= 0.0)
                        {
                            row[k] = (float)rs[0];
                        }
                        else
                        {
                            double exact = tau / Dt;
                            int i0 = (int)Math.Floor(exact);
                            if (i0 >= rs.Length - 1) row[k] = (float)rs[rs.Length - 1];
                            else
                            {
                                double f = exact - i0;
                                row[k] = (float)(rs[i0] + (rs[i0 + 1] - rs[i0]) * f);
                            }
                        }
                    }
                }
                samples[i] = row;
            }

            // 이벤트 시각: 보정 구간 이전은 raw 타임라인 그대로 = 최종 타임라인.
            RaceEvent[] events = new RaceEvent[rawEvents.Count];
            for (int i = 0; i < rawEvents.Count; i++)
            {
                RaceEvent ev = rawEvents[i];
                int ri = ev.racerIndex;
                double t0 = rawEvents[i].time + CorrDelta(ev.time, ri, finishTime, shift);
                double t1r = ev.time + ev.duration;
                double t1 = t1r + CorrDelta(t1r, ri, finishTime, shift);
                ev.time = (float)t0;
                ev.duration = (float)Math.Max(0.0, t1 - t0);
                events[i] = ev;
            }
            Array.Sort(events, delegate (RaceEvent a, RaceEvent b)
            {
                int c = a.time.CompareTo(b.time);
                return c != 0 ? c : a.racerIndex.CompareTo(b.racerIndex);
            });

            RaceSimulation sim = new RaceSimulation();
            sim.seed = seed;
            sim.racers = racers;
            sim.finishTimes = new float[n];
            sim.rawFinish = new float[n];
            sim.finishShift = new float[n];
            sim.maxSpeed = new float[n];
            for (int i = 0; i < n; i++)
            {
                sim.finishTimes[i] = (float)finishTime[i];
                sim.rawFinish[i] = (float)rawFinishExact[i];
                sim.finishShift[i] = (float)shift[i];
                sim.maxSpeed[i] = (float)maxSpeedSeen[i];
            }
            sim.finishOrder = finalOrder;
            sim.lastFinishTime = (float)lastFinish;
            sim.duration = (float)duration;
            sim.events = events;
            sim.samples = samples;
            return sim;
        }

        private static double CorrDelta(double tk, int racer, double[] finishTime, double[] shift)
        {
            double x = (tk - (finishTime[racer] - CorrWindow)) / CorrWindow;
            if (x <= 0.0) return 0.0;
            if (x >= 1.0) return shift[racer];
            return shift[racer] * (x * x * (3.0 - 2.0 * x));
        }
    }

    /// <summary>
    /// 레이스 재생 엔진 (MonoBehaviour) — 시뮬레이션을 실시간으로 재생하면서 콜백을 쏩니다.
    ///
    /// 이벤트 콜백:
    ///   OnRaceStart, OnUltimateTriggered(racer, skill), OnPenaltyTriggered(racer, pen),
    ///   OnRankChanged(racer, oldRank, newRank), OnRacerFinished(racer, rank), OnRaceComplete(finalOrder)
    ///
    /// 컷신을 보여주고 싶을 때는 OnUltimateTriggered 안에서 SetPaused(true) → 컷신 종료 후 SetPaused(false).
    /// (정지 중에는 raceTime 이 멈추고 같은 프레임에 걸린 나머지 이벤트는 재개 후 순서대로 발화됩니다)
    /// </summary>
    [DisallowMultipleComponent]
    public class RaceEngine : MonoBehaviour
    {
        [Header("시드")]
        [Tooltip("체크하면 fixedSeed 로 항상 같은 레이스를 재현합니다 (디버그/테스트용)")] public bool useFixedSeed = false;
        public int fixedSeed = 20261226;
        [Tooltip("체크 시 매 판 랜덤 시드로 새 레이스를 시작합니다")] public bool randomSeedEachRace = true;

        [Header("재생")]
        public float playbackSpeed = 1f;
        [Tooltip("Update 에서 자동으로 Tick 할지 (끄면 외부에서 Tick 을 호출)")] public bool autoTick = true;

        // ── 콜백 ─────────────────────────────────────────────
        public event Action OnRaceStart;
        public event Action<RacerData, RaceEvent> OnUltimateTriggered;
        public event Action<RacerData, RaceEvent> OnPenaltyTriggered;
        public event Action<RacerData, int, int> OnRankChanged;     // (racer, oldRank, newRank) 1-based
        public event Action<RacerData, int> OnRacerFinished;        // (racer, finalRank) 1-based
        public event Action<RacerData[]> OnRaceComplete;            // finalOrder: 1등부터

        // ── 상태 ─────────────────────────────────────────────
        public RacerData[] Racers { get { return RacerCatalog.All; } }
        public RaceSimulation Simulation { get; private set; }
        public bool IsRunning { get; private set; }
        public bool IsComplete { get; private set; }
        public bool IsPaused { get; private set; }
        public float RaceTime { get; private set; }
        public int CurrentSeed { get; private set; }

        private int _eventCursor;
        private int[] _rankOrder;
        private int[] _rankOf;
        private int[] _prevRankOf;
        private bool[] _finishedFired;
        private RacerData[] _finalOrder;

        private void Awake()
        {
            EnsureBuffers();
        }

        private void EnsureBuffers()
        {
            int n = RacerCatalog.Count;
            if (_rankOrder == null || _rankOrder.Length != n)
            {
                _rankOrder = new int[n];
                _rankOf = new int[n + 1];
                _prevRankOf = new int[n];
                _finishedFired = new bool[n];
                _finalOrder = new RacerData[n];
            }
        }

        /// <summary>레이스 시작. seed 가 null 이면 랜덤(또는 fixedSeed) 시드 사용.</summary>
        public void BeginRace(int? seedOverride = null)
        {
            EnsureBuffers();
            RacerData[] racers = Racers;
            int seed;
            if (seedOverride.HasValue) seed = seedOverride.Value;
            else if (useFixedSeed) seed = fixedSeed;
            else seed = randomSeedEachRace ? UnityEngine.Random.Range(1, int.MaxValue - 1) : fixedSeed;

            CurrentSeed = seed;
            Simulation = RaceSimulator.Simulate(racers, seed);
            RaceTime = 0f;
            _eventCursor = 0;
            IsRunning = true;
            IsComplete = false;
            IsPaused = false;
            playbackSpeed = 1f;

            for (int i = 0; i < racers.Length; i++)
            {
                racers[i].state = RacerState.Running;
                _prevRankOf[i] = 0;
                _finishedFired[i] = false;
            }
            // 시작 순위(랭크 변동 검출의 기준선) = 레인 순서 1..8 으로 초기화
            Simulation.FillRanks(0f, _rankOrder, _rankOf);
            for (int i = 0; i < racers.Length; i++) _prevRankOf[i] = _rankOf[i];

            if (OnRaceStart != null) OnRaceStart();
        }

        public void SetPaused(bool paused)
        {
            IsPaused = paused;
        }

        public void StopRace()
        {
            IsRunning = false;
            IsPaused = false;
        }

        /// <summary>현재 시각의 순위(1등부터 racerIndex). 반환 배열은 내부 버퍼이므로 복사해서 쓰세요.</summary>
        public int[] GetRankOrder()
        {
            if (Simulation == null) return new int[0];
            Simulation.FillRanks(RaceTime, _rankOrder, _rankOf);
            int[] copy = new int[_rankOrder.Length];
            Array.Copy(_rankOrder, copy, _rankOrder.Length);
            return copy;
        }

        /// <summary>현재 순위(1등부터 racerIndex)를 buffer 에 채운다 (GC 없음). 반환값 = 채운 개수.</summary>
        public int FillRankOrder(int[] buffer)
        {
            if (Simulation == null || buffer == null) return 0;
            Simulation.FillRanks(RaceTime, _rankOrder, _rankOf);
            int n = _rankOrder.Length < buffer.Length ? _rankOrder.Length : buffer.Length;
            Array.Copy(_rankOrder, buffer, n);
            return n;
        }

        public int GetRankOf(int racerIndex)
        {
            if (Simulation == null) return racerIndex + 1;
            Simulation.FillRanks(RaceTime, _rankOrder, _rankOf);
            return _rankOf[racerIndex];
        }

        public float PositionOf(int racerIndex)
        {
            return Simulation != null ? Simulation.PositionAt(racerIndex, RaceTime) : 0f;
        }

        private void Update()
        {
            if (autoTick) Tick(Time.deltaTime);
        }

        /// <summary>엔진 진행 (RaceGameManager 가 직접 호출해도 되고 autoTick 으로 자동 호출돼도 됩니다).</summary>
        public void Tick(float dt)
        {
            if (!IsRunning || IsPaused || Simulation == null) return;
            int n = Simulation.RacerCount;

            RaceTime += dt * playbackSpeed;
            if (RaceTime > Simulation.duration) RaceTime = Simulation.duration;

            // ---- 1) 예약 이벤트 발화 ----
            RaceEvent[] evs = Simulation.events;
            while (_eventCursor < evs.Length && evs[_eventCursor].time <= RaceTime)
            {
                RaceEvent ev = evs[_eventCursor];
                _eventCursor++;
                RacerData rc = Racers[ev.racerIndex];
                rc.state = ev.kind == RaceEventKind.Ultimate ? RacerState.Ultimate : RacerState.Penalty;
                if (ev.kind == RaceEventKind.Ultimate)
                {
                    if (OnUltimateTriggered != null) OnUltimateTriggered(rc, ev);
                }
                else
                {
                    if (OnPenaltyTriggered != null) OnPenaltyTriggered(rc, ev);
                }
                if (!IsRunning || IsPaused) return;   // 핸들러가 컷신을 위해 정지시킨 경우
            }

            // ---- 2) 순위 변동 콜백 ----
            Simulation.FillRanks(RaceTime, _rankOrder, _rankOf);
            for (int i = 0; i < n; i++)
            {
                int r = _rankOf[i + 1];
                if (_prevRankOf[i] != 0 && r != _prevRankOf[i] && !_finishedFired[i])
                {
                    if (OnRankChanged != null) OnRankChanged(Racers[i], _prevRankOf[i], r);
                }
                _prevRankOf[i] = r;
            }

            // ---- 3) 상태 갱신 + 완주 콜백 ----
            for (int i = 0; i < n; i++)
            {
                RacerData rc = Racers[i];
                if (!_finishedFired[i] && RaceTime >= Simulation.finishTimes[i])
                {
                    _finishedFired[i] = true;
                    rc.state = RacerState.Finished;
                    int rank = 1;
                    for (int k = 0; k < n; k++) if (Simulation.finishOrder[k] == i) { rank = k + 1; break; }
                    if (OnRacerFinished != null) OnRacerFinished(rc, rank);
                }
                else if (!_finishedFired[i])
                {
                    RaceEvent act = Simulation.ActiveEventAt(i, RaceTime);
                    rc.state = act == null ? RacerState.Running
                        : (act.kind == RaceEventKind.Ultimate ? RacerState.Ultimate : RacerState.Penalty);
                }
            }

            // ---- 4) 레이스 종료 ----
            if (!IsComplete && RaceTime >= Simulation.duration - 1e-4f)
            {
                IsComplete = true;
                IsRunning = false;
                for (int k = 0; k < n; k++) _finalOrder[k] = Racers[Simulation.finishOrder[k]];
                if (OnRaceComplete != null) OnRaceComplete(_finalOrder);
            }
        }
    }
}
