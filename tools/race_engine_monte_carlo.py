#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
헤이루저 (Hey Loser) 경주 엔진 Monte Carlo 검증 스크립트  (v2 — 공정 순위 구조)
=====================================================================================
`lib/services/race_engine.dart` 의 RaceEngine.simulate() 와 **동일한 수식 / 상수 / 난수 호출 순서**를
그대로 옮긴 파이썬 구현입니다. (SeededRng = MINSTD Lehmer, dt = 1/60, 트랙 1000m)

[v2 공정 순위 구조]
  1) 레이스 시작 시 Fisher–Yates 무편향 셔플(rng)로 최종 순위(finalOrder)를 먼저 확정
     → 8명 모두 1등(우승) / 꼴찌(HEY LOSER!) 확률이 수학적으로 정확히 1/8 = 12.5%.
  2) finalOrder 순서대로 완주 시각(finishTime, 1등 ~23.5–25.5초, 간격 랜덤)을 배정.
  3) 각 주자는 "목표 페이스 곡선(targetPace) + 비례 제어"로 달리며, 캐릭터 고유의
     필살기/패널티(확률 발동!)가 그 위에서 가속·정지·역전 연출을 만든다.
     → 시뮬레이션 후 각 주자의 타임라인을 확정 완주 시각에 맞춰 미세 보정(time-warp)하여
       "자기 확정 순위·시각에 정확히 결승선 통과"를 보장.
  4) 이미 완주한 주자의 순위는 finishTime 으로 락 — 어떤 스킬도 덮어쓸 수 없다(구조적으로 불가능).

사용법:
  python3 tools/race_engine_monte_carlo.py                  # 10,000판 측정 + 결과표
  python3 tools/race_engine_monte_carlo.py --races 2000
  python3 tools/race_engine_monte_carlo.py --json result.json
"""
import argparse
import json
import math
import statistics

TRACK = 1000.0
DT = 1.0 / 60.0
MAX_T = 60.0
TAIL_SECONDS = 1.4
K_CONTROL = 1.15          # 목표 페이스 추종 이득
CTRL_MIN = 0.55           # 제어 속도 하한 배수
CTRL_MAX = 1.60           # 제어 속도 상한 배수 (만회 스퍼트)

CHARACTER_IDS = [
    'dabi', 'nyangmurabi', 'sittungba', 'ramjwi',
    'geobukking', 'cheezepang', 'capybaratte', 'penguin',
]

# ---------------------------------------------------------------------------
# 캐릭터별 레이스 파라미터 (lib/services/race_engine.dart 의 kRaceParams 와 1:1)
#   모든 필살기/단점은 레이스 시작 확률 굴림(s_p / p_p)을 통과해야만 발동한다.
# ---------------------------------------------------------------------------
PARAMS = {
    # 1. 다비 — 필살기 '펄럭펄럭 비행'(×1.85, 1.9s) / 단점 '쉬야 타임...'(완전 정지 1.8s)
    'dabi': dict(
        wobble=0.10,
        s_p=0.55, s_counts=[(1, 0.40), (2, 0.40), (3, 0.20)], s_mult=1.85, s_dur=1.9,
        p_p=0.45, p_counts=[(1, 0.60), (2, 0.40)], p_mult=0.0, p_dur=1.8,
    ),
    # 2. 냥무라비 — 일섬!!(선두 바로 앞 순간이동) / 단점 '또 잠듦...'(×0.10, 1.8s)
    #    최종 순위에 따라 일섬 연출이 달라진다(상위권=각성 일섬 보장 / 중위권=확률 / 하위권=안 터지거나 늦게·짧게)
    'nyangmurabi': dict(
        wobble=0.09,
        p_mult=0.10, p_dur=1.8,
        top_issen_p=0.35,        # 상위권: 2번째 일섬 추가 확률
        mid_issen_p=0.52,        # 중위권: 일섬 발동 확률
        mid_doze_p=0.40,         # 중위권(일섬 없음): '또 잠듦' 확률
        bottom_doze_p=0.20,      # 하위권: '또 잠듦' 확률
    ),
    # 3. 시뚱바 — 필살기 '떼굴떼굴!'(×1.95, 2.0s) / 단점 '냠냠...'(완전 정지 1.6s)
    'sittungba': dict(
        wobble=0.10,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=1.95, s_dur=2.0,
        p_p=0.70, p_counts=[(1, 0.35), (2, 0.40), (3, 0.25)], p_mult=0.0, p_dur=1.6,
    ),
    # 4. 람쥐썬더 — 필살기 '번개 돌진!'(×2.20, 1.6s) / 단점 '폼 잡는 중...'(×0.20, 1.7s)
    'ramjwi': dict(
        wobble=0.12,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=2.20, s_dur=1.6,
        p_p=0.45, p_counts=[(1, 0.55), (2, 0.45)], p_mult=0.20, p_dur=1.7,
    ),
    # 5. 거북킹 — 필살기 '로켓 점화!!'(×2.60, 1.7s) / 단점 '어억 뒤집힘...'(×0.28, 1.6s)
    'geobukking': dict(
        wobble=0.08,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=2.60, s_dur=1.7,
        p_p=0.45, p_counts=[(1, 0.55), (2, 0.45)], p_mult=0.28, p_dur=1.6,
    ),
    # 6. 치즈팡 — 필살기 '우다다 폭발!!'(×2.00, 1.9s) / 단점 '깜짝이야!'(제자리 점프 0.9s, 앞사람 반응 50%)
    'cheezepang': dict(
        wobble=0.12,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=2.00, s_dur=1.9,
        p_p=0.60, p_counts=[(1, 0.65), (2, 0.35)], p_mult=0.0, p_dur=0.9,
        p_adjacent_chance=0.50,
    ),
    # 7. 카피바라떼 — 필살기 '귤 떨어져!!'(×2.50, 1.9s) / 단점 '평온 산책'(×0.40, 1.8s)
    'capybaratte': dict(
        wobble=0.06,
        s_p=0.50, s_counts=[(1, 0.50), (2, 0.50)], s_mult=2.50, s_dur=1.9,
        p_p=0.50, p_counts=[(1, 0.55), (2, 0.45)], p_mult=0.40, p_dur=1.8,
    ),
    # 8. 펭귄총사 — 필살기 '배 슬라이딩~'(×2.10, 2.0s) / 단점 '어? 너무 갔네...'(×0.05, 2.0s)
    'penguin': dict(
        wobble=0.12,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=2.10, s_dur=2.0,
        p_p=0.45, p_counts=[(1, 1.0)], p_mult=0.05, p_dur=2.0,
    ),
}

GLOBAL_CUM = [0.30, 0.47, 0.65, 0.80, 1.00]          # boost, cheer, banana, water, slip
LEADER_CUM = [0.45, 0.70, 0.88, 1.00]                 # glanceLeader, banana, water, slip

SKILL_EFFECT = {
    'dabi': 'fly', 'sittungba': 'roll', 'ramjwi': 'thunder', 'geobukking': 'rocket',
    'cheezepang': 'udada', 'capybaratte': 'citrus', 'penguin': 'slide',
}
PENALTY_EFFECT = {
    'dabi': 'pee', 'nyangmurabi': 'zzz', 'sittungba': 'snack', 'ramjwi': 'pose',
    'geobukking': 'flip', 'cheezepang': 'jump', 'capybaratte': 'stroll', 'penguin': 'offtrack',
}


class SeededRng:
    """Dart 의 SeededRng 와 동일: MINSTD(48271) Lehmer RNG."""
    __slots__ = ('s',)

    def __init__(self, seed: int):
        self.s = abs(int(seed)) % 2147483646 + 1

    def _next(self) -> int:
        self.s = (self.s * 48271) % 2147483647
        return self.s

    def next_double(self) -> float:
        return self._next() / 2147483647.0

    def range(self, a: float, b: float) -> float:
        return a + (b - a) * self.next_double()

    def next_int(self, n: int) -> int:
        return self._next() % n

    def chance(self, p: float) -> bool:
        return self.next_double() < p


def pick_weighted(rng: SeededRng, items):
    total = 0.0
    for _, w in items:
        total += w
    r = rng.next_double() * total
    acc = 0.0
    for v, w in items:
        acc += w
        if r < acc:
            return v
    return items[-1][0]


class SimEvent:
    __slots__ = ('time', 'racer', 'code', 'mult', 'dur', 'effect', 'good', 'source')

    def __init__(self, time, racer, code, mult, dur, effect, good, source):
        self.time = time
        self.racer = racer
        self.code = code
        self.mult = mult
        self.dur = dur
        self.effect = effect
        self.good = good
        self.source = source


def simulate(participants, seed, params=PARAMS):
    """participants: 캐릭터 id 리스트(1~8명). race_engine.dart simulate() 와 1:1."""
    rng = SeededRng(seed)
    ids = list(participants)
    n = len(ids)
    track = TRACK

    # ---- A) 최종 순위: Fisher–Yates 무편향 셔플 → 우승/꼴찌 확률 정확히 1/n ----
    final_order = list(range(n))
    for i in range(n - 1, 0, -1):
        j = rng.next_int(i + 1)
        final_order[i], final_order[j] = final_order[j], final_order[i]

    # ---- B) finalOrder 순서대로 완주 시각 배정 ----
    finish_time = [0.0] * n
    tcur = rng.range(23.5, 25.5)
    finish_time[final_order[0]] = tcur
    for k in range(1, n):
        gap = rng.range(0.06, 0.40)
        if rng.chance(0.22):
            gap += rng.range(0.20, 0.70)
        tcur += gap
        finish_time[final_order[k]] = tcur

    # ---- C) 속도 흔들림 사인파 + 목표 곡선 파라미터 (난수 호출 순서 고정) ----
    phase_a = [rng.range(0, 2 * math.pi) for _ in range(n)]
    phase_b = [rng.range(0, 2 * math.pi) for _ in range(n)]
    phase_c = [rng.range(0, 2 * math.pi) for _ in range(n)]
    w_a = [rng.range(0.9, 1.5) for _ in range(n)]
    w_b = [rng.range(2.0, 3.0) for _ in range(n)]
    w_c = [rng.range(4.5, 6.5) for _ in range(n)]
    curve_amp = [rng.range(6.0, 16.0) for _ in range(n)]
    curve_w = [rng.range(0.45, 1.05) for _ in range(n)]
    curve_phi = [rng.range(0, 2 * math.pi) for _ in range(n)]

    # ---- D) 캐릭터별 이벤트 예약 (확률 발동) ----
    scheduled = []            # (time, racer, seq, code, mult, dur, good, source)
    penalty_on = [False] * n
    seq = 0
    # 냥무라비 전용 상태
    nyang_idx = ids.index('nyangmurabi') if 'nyangmurabi' in ids else -1
    nyang_wake_t = None
    nyang_slow = 1.0
    nyang_issen = []          # [(time, jump|None)]
    nyang_issen_i = 0
    nyang_woke = False

    for i in range(n):
        cid = ids[i]
        P = params[cid]
        T = finish_time[i]
        if cid == 'nyangmurabi':
            rank = final_order.index(i) + 1
            if rank <= min(3, n):                      # 상위권 → 각성 일섬 보장
                nyang_slow = rng.range(0.58, 0.68)
                t1 = min(T * rng.range(0.58, 0.74), T - 2.0)
                nyang_wake_t = t1
                nyang_issen = [(t1, None)]
                if rng.chance(P['top_issen_p']):
                    t2 = min(T - 1.2, t1 + rng.range(2.0, 3.5))
                    if t2 > t1 + 0.8:
                        nyang_issen.append((t2, None))
            elif rank >= max(n - 1, 2):                # 하위권 → 일섬 없음 / 너무 늦게·짧게
                nyang_slow = rng.range(0.62, 0.72)
                nyang_wake_t = T * rng.range(0.42, 0.58)
                r = rng.next_double()
                if r < 0.45:
                    nyang_issen = []
                elif r < 0.80:
                    nyang_issen = [(T * rng.range(0.68, 0.80), rng.range(6.0, 16.0))]
                else:
                    nyang_issen = []
                if rng.chance(P['bottom_doze_p']):
                    scheduled.append((rng.range(3.0, max(3.2, nyang_wake_t)), i, seq,
                                      'pen_nyangmurabi', P['p_mult'], P['p_dur'], False, 'penalty'))
                    seq += 1
            else:                                       # 중위권 → 확률적 일섬
                if rng.chance(P['mid_issen_p']):
                    nyang_slow = rng.range(0.66, 0.76)
                    t1 = min(T * rng.range(0.45, 0.68), T - 2.5)
                    nyang_wake_t = t1
                    nyang_issen = [(t1, None)]
                else:
                    nyang_slow = 1.0
                    nyang_wake_t = None
                    nyang_issen = []
                    if rng.chance(P['mid_doze_p']):
                        scheduled.append((rng.range(3.0, max(3.2, T - 2.8)), i, seq,
                                          'pen_nyangmurabi', P['p_mult'], P['p_dur'], False, 'penalty'))
                        seq += 1
            continue

        skill_on = rng.chance(P['s_p'])
        pen_on = rng.chance(P['p_p'])
        penalty_on[i] = pen_on
        hi = max(3.3, T - 2.8)
        if skill_on:
            cnt = pick_weighted(rng, P['s_counts'])
            for _ in range(cnt):
                scheduled.append((rng.range(3.0, hi), i, seq, 'skill_' + cid,
                                  P['s_mult'], P['s_dur'], True, 'skill'))
                seq += 1
        if pen_on:
            cnt = pick_weighted(rng, P['p_counts'])
            for _ in range(cnt):
                scheduled.append((rng.range(3.0, hi), i, seq, 'pen_' + cid,
                                  P['p_mult'], P['p_dur'], False, 'penalty'))
                seq += 1
    scheduled.sort(key=lambda x: (x[0], x[2]))
    sched_idx = 0

    # ---- E) 원시(raw) 시뮬레이션 ----
    pos = [0.0] * n
    seg_t0 = [0.0] * n          # 현재 목표 구간 시작 시각
    seg_p0 = [0.0] * n          # 현재 목표 구간 시작 위치
    raw_finish = [-1.0] * n
    finished = 0
    active = [[] for _ in range(n)]     # racer -> [(end_time, mult)]
    raw_samples = [[0.0] for _ in range(n)]
    events = []
    t = 0.0
    next_global = rng.range(1.4, 2.6)
    order = list(range(n))
    leader_pos = 0.0

    def busy(i, now):
        for end_t, _m in active[i]:
            if end_t > now:
                return True
        return False

    def add_event(racer, code, mult, dur, effect, good, source, now):
        events.append(SimEvent(now, racer, code, mult, dur, effect, good, source))
        active[racer].append((now + dur, mult))

    def maybe_startle(source_racer, now):
        if 'cheezepang' not in ids:
            return
        ci = ids.index('cheezepang')
        if raw_finish[ci] >= 0 or ci == source_racer or not penalty_on[ci] or busy(ci, now):
            return
        try:
            idx_in_order = order.index(source_racer)
        except ValueError:
            return
        if idx_in_order + 1 < len(order) and order[idx_in_order + 1] == ci:
            pp = params['cheezepang']
            if rng.chance(pp['p_adjacent_chance']):
                add_event(ci, 'cheeseStartle', 0.0, pp['p_dur'], 'jump', False, 'startle', now)

    while t < MAX_T and finished < n:
        # 미완주자 순위 (완주자는 finishTime 락)
        order = sorted([i for i in range(n) if raw_finish[i] < 0], key=lambda i: -pos[i])
        leader_pos = pos[order[0]] if order else 0.0

        # 예약 이벤트 발동
        while sched_idx < len(scheduled) and scheduled[sched_idx][0] <= t:
            _t0, ri, _seq, code, mult, dur, good, source = scheduled[sched_idx]
            sched_idx += 1
            if raw_finish[ri] >= 0 or pos[ri] >= track - 15 or busy(ri, t):
                continue
            eff = None
            if source == 'skill':
                eff = SKILL_EFFECT.get(ids[ri])
            elif source == 'penalty':
                eff = PENALTY_EFFECT.get(ids[ri])
            add_event(ri, code, mult, dur, eff, good, source, t)
            maybe_startle(ri, t)

        # 냥무라비: 잠에서 깨어 재정렬(wake) + 일섬!
        if nyang_idx >= 0 and raw_finish[nyang_idx] < 0:
            ni = nyang_idx
            if (not nyang_woke) and nyang_wake_t is not None and t >= nyang_wake_t:
                nyang_woke = True
                seg_t0[ni] = t
                seg_p0[ni] = pos[ni]
            while nyang_issen_i < len(nyang_issen) and nyang_issen[nyang_issen_i][0] <= t:
                _t_issen, jump = nyang_issen[nyang_issen_i]
                nyang_issen_i += 1
                if raw_finish[ni] >= 0:
                    break
                if jump is None:
                    tgt = leader_pos + rng.range(0.0, 12.0)
                else:
                    tgt = pos[ni] + jump
                if tgt > track - 1.0:
                    tgt = track - 1.0
                events.append(SimEvent(t, ni, 'issen', 1.0, 0.9, 'flash', True, 'skill'))
                if tgt > pos[ni]:
                    pos[ni] = tgt
                seg_t0[ni] = t
                seg_p0[ni] = pos[ni]
                maybe_startle(ni, t)

        # 공용 돌발 이벤트
        if t >= next_global:
            cand = [i for i in order if pos[i] < track - 30 and not busy(i, t) and ids[i] != 'nyangmurabi']
            if cand:
                leader_event = rng.chance(0.30)
                target = cand[0] if leader_event else cand[rng.next_int(len(cand))]
                r = rng.next_double()
                if leader_event:
                    if r < LEADER_CUM[0]:
                        code, mult, dur, good, eff = 'glanceLeader', 0.76, 1.4, False, None
                    elif r < LEADER_CUM[1]:
                        code, mult, dur, good, eff = 'banana', 0.55, 1.6, False, 'banana'
                    elif r < LEADER_CUM[2]:
                        code, mult, dur, good, eff = 'water', 0.80, 1.3, False, None
                    else:
                        code, mult, dur, good, eff = 'slip', 0.62, 1.2, False, None
                else:
                    if r < GLOBAL_CUM[0]:
                        code, mult, dur, good, eff = 'boost', 1.45, 1.4, True, None
                    elif r < GLOBAL_CUM[1]:
                        code, mult, dur, good, eff = 'cheer', 1.24, 1.6, True, None
                    elif r < GLOBAL_CUM[2]:
                        code, mult, dur, good, eff = 'banana', 0.55, 1.6, False, 'banana'
                    elif r < GLOBAL_CUM[3]:
                        code, mult, dur, good, eff = 'water', 0.80, 1.3, False, None
                    else:
                        code, mult, dur, good, eff = 'slip', 0.62, 1.2, False, None
                add_event(target, code, mult, dur, eff, good, 'generic', t)
                maybe_startle(target, t)
            next_global = t + rng.range(1.4, 2.6)

        # ---- 속도 계산 & 적분 ----
        for i in range(n):
            if raw_finish[i] >= 0:
                raw_samples[i].append(track)
                continue
            T = finish_time[i]
            v = track / T
            cid = ids[i]
            P = params[cid]
            env = math.sin(math.pi * t / T) if t < T else 0.0
            wobble_term = curve_amp[i] * math.sin(curve_w[i] * t + curve_phi[i]) * env

            if i == nyang_idx and (not nyang_woke) and nyang_wake_t is not None:
                vseg = v * nyang_slow
                target = vseg * t + wobble_term
            else:
                rem_t = T - seg_t0[i]
                if rem_t < 0.08:
                    rem_t = 0.08
                vseg = (track - seg_p0[i]) / rem_t
                target = seg_p0[i] + vseg * (t - seg_t0[i]) + wobble_term

            ctrl = vseg + K_CONTROL * (target - pos[i])
            lo = CTRL_MIN * vseg
            hi = CTRL_MAX * vseg
            if ctrl < lo:
                ctrl = lo
            elif ctrl > hi:
                ctrl = hi

            wob = (0.5 * math.sin(t * w_a[i] + phase_a[i]) +
                   0.3 * math.sin(t * w_b[i] + phase_b[i]) +
                   0.2 * math.sin(t * w_c[i] + phase_c[i]))
            speed = ctrl * (1.0 + P['wobble'] * wob)

            for end_t, mult in active[i]:
                if end_t > t:
                    speed *= mult

            nxt = pos[i] + speed * DT
            if nxt >= track:
                if nxt > pos[i]:
                    frac = (track - pos[i]) / (nxt - pos[i])
                else:
                    frac = 1.0
                if frac < 0.0:
                    frac = 0.0
                raw_finish[i] = t + frac * DT
                pos[i] = track
                finished += 1
                raw_samples[i].append(track)
            else:
                pos[i] = nxt
                raw_samples[i].append(nxt)

        t += DT

    # 안전장치: 미완주자 (발생하지 않아야 함)
    for i in range(n):
        if raw_finish[i] < 0:
            raw_finish[i] = t + 0.5 + i * 1e-6
            raw_samples[i].append(track)

    # ---- F) 타임라인 정규화(time-warp): 확정 완주 시각에 정확히 결승선 통과 ----
    duration = max(finish_time) + TAIL_SECONDS
    n_steps = int(math.ceil(duration / DT)) + 1
    warp = [raw_finish[i] / finish_time[i] for i in range(n)]
    # (샘플 배열은 메모리를 아끼기 위해 최종판은 Dart 에서만 생성; 통계용으로는 warp 와 이벤트만 반환)

    # 이벤트 시각을 최종 타임라인으로 보정
    final_events = []
    for e in events:
        w_i = warp[e.racer]
        final_events.append(SimEvent(e.time * w_i, e.racer, e.code, e.mult, e.dur * w_i, e.effect, e.good, e.source))
    final_events.sort(key=lambda e: e.time)

    # 리더 교체 횟수 (최종 타임라인 기준, 궤적 통계)
    def raw_pos_at(i, tau):
        s = raw_samples[i]
        if tau <= 0:
            return s[0]
        exact = tau / DT
        i0 = int(exact)
        if i0 >= len(s) - 1:
            return s[-1]
        f = exact - i0
        return s[i0] + (s[i0 + 1] - s[i0]) * f

    lead_changes = 0
    last_leader = None
    check_t = 0.5
    while check_t < max(finish_time) - 0.3:
        best_i = -1
        best_p = -1.0
        for i in range(n):
            if check_t >= finish_time[i]:
                continue
            p_i = raw_pos_at(i, check_t * warp[i])
            if p_i > best_p:
                best_p = p_i
                best_i = i
        if best_i >= 0:
            if last_leader is not None and best_i != last_leader:
                lead_changes += 1
            last_leader = best_i
        check_t += 0.25

    warp_err = max(abs(warp[i] - 1.0) for i in range(n))
    return dict(finish=finish_time, order=final_order, events=final_events,
                first_finish=min(finish_time), last_finish=max(finish_time),
                warp_err=warp_err, lead_changes=lead_changes)


def run_batch(ids, n_races, seed0=1, params=PARAMS):
    win = {c: 0 for c in ids}
    last = {c: 0 for c in ids}
    top3 = {c: 0 for c in ids}
    first_time = []
    last_time = []
    spreads = []
    warps = []
    lcs = []
    for k in range(n_races):
        res = simulate(ids, seed0 + k, params)
        fo = res['order']
        win[ids[fo[0]]] += 1
        last[ids[fo[-1]]] += 1
        for i in fo[:min(3, len(fo))]:
            top3[ids[i]] += 1
        first_time.append(res['first_finish'])
        last_time.append(res['last_finish'])
        spreads.append(res['last_finish'] - res['first_finish'])
        warps.append(res['warp_err'])
        lcs.append(res['lead_changes'])
    return dict(win=win, last=last, top3=top3, first_time=first_time, last_time=last_time,
                spreads=spreads, warps=warps, lcs=lcs)


def print_table(ids, n_races, r):
    win, last, top3 = r['win'], r['last'], r['top3']
    print('=' * 72)
    print(' 헤이루저 레이스 엔진 Monte Carlo — %d판 (8인 동시 레이스, v2 공정 순위 구조)' % n_races)
    print('=' * 72)
    print('%-14s %10s %10s %10s' % ('캐릭터', '우승률', '꼴찌율', 'TOP3율'))
    print('-' * 72)
    for c in ids:
        print('%-14s %9.2f%% %9.2f%% %9.2f%%' % (
            c, 100.0 * win[c] / n_races, 100.0 * last[c] / n_races, 100.0 * top3[c] / n_races))
    print('-' * 72)
    print('평균 1등 완주 %.2fs / 평균 마지막 완주 %.2fs / 평균 격차 %.2fs' % (
        statistics.mean(r['first_time']), statistics.mean(r['last_time']), statistics.mean(r['spreads'])))
    print('평균 리더 교체 %.1f회 / 타임워프 최대보정 %.4f' % (
        statistics.mean(r['lcs']), max(r['warps'])))
    wins = [100.0 * win[c] / n_races for c in ids]
    lasts = [100.0 * last[c] / n_races for c in ids]
    print('우승률 범위 %.2f%%~%.2f%% (12.50%% 대비 최대편차 %.2f%%p)' % (
        min(wins), max(wins), max(abs(w - 12.5) for w in wins)))
    print('꼴찌율 범위 %.2f%%~%.2f%% (12.50%% 대비 최대편차 %.2f%%p)' % (
        min(lasts), max(lasts), max(abs(l - 12.5) for l in lasts)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--races', type=int, default=10000)
    ap.add_argument('--seed0', type=int, default=1)
    ap.add_argument('--json', type=str, default=None)
    args = ap.parse_args()

    ids = CHARACTER_IDS
    r = run_batch(ids, args.races, seed0=args.seed0)
    print_table(ids, args.races, r)
    if args.json:
        out = {
            'races': args.races, 'seed0': args.seed0,
            'win_rate': {c: round(100.0 * r['win'][c] / args.races, 2) for c in ids},
            'last_rate': {c: round(100.0 * r['last'][c] / args.races, 2) for c in ids},
            'top3_rate': {c: round(100.0 * r['top3'][c] / args.races, 2) for c in ids},
            'avg_first_finish_sec': round(statistics.mean(r['first_time']), 2),
            'avg_last_finish_sec': round(statistics.mean(r['last_time']), 2),
            'avg_spread_sec': round(statistics.mean(r['spreads']), 2),
            'avg_lead_changes': round(statistics.mean(r['lcs']), 2),
            'max_warp_error': round(max(r['warps']), 4),
        }
        with open(args.json, 'w', encoding='utf-8') as f:
            json.dump(out, f, ensure_ascii=False, indent=2)
        print('saved', args.json)


if __name__ == '__main__':
    main()
