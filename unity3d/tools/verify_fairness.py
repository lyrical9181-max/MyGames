#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
헤이루저 (Hey Loser) Unity판 경주 엔진 검증 스크립트  (10,000판 Monte Carlo)
=====================================================================================
`Assets/HeyLoser/Scripts/RaceEngine.cs` 의 `RaceSimulator` 와 **동일한 수식 / 상수 / 난수 호출 순서**를
그대로 옮긴 파이썬 레퍼런스 구현입니다. (SeededRng = MINSTD Lehmer, dt = 1/60, 트랙 1000m)

[공정 순위 구조 — Flutter v2 엔진과 동일]
  1) 레이스 시작 시 Fisher–Yates 무편향 셔플로 최종 순위(finalOrder)를 먼저 확정
     → 8명 모두 우승/꼴찌 확률이 수학적으로 정확히 1/8 = 12.5%.
  2) finalOrder 순서대로 완주 시각(finishTime, 1등 ~23.5–25.5초 + 간격)을 배정.
  3) 전원 같은 기준 페이스(V_BASE = 40 m/s)로 달리는 "펠로톤" 위에서
     필살기(폭풍 가속 2.8~4.0x, 발동하면 실제로 라이벌 2~4명을 제친다!)와
     단점(급감속/정지)이 확률 발동 → 추월·역전 드라마.
  4) 시뮬레이션 후 결승선 직전 마지막 구간에서만 시계를 부드럽게 밀어 확정 완주 시각에 맞춘다
     → "자기 확정 순위·시각에 정확히 결승선 통과" 보장 (경기 중반 스토리는 왜곡 없음).
  5) 이미 완주한 주자의 순위는 finishTime 으로 락 — 어떤 스킬도 덮어쓸 수 없다(구조적으로 불가능).

검증 항목
  - 10,000판 우승률 / 꼴찌율 / 3위권 진입률 (목표: ~12.5% / ~12.5% / ~37.5%)
  - 필살기 발동 시 "한 방에 제친 라이벌 수" 분포 (목표: 2~4명이 대부분)
  - 필살기 순간 속도 배율(2.8~4.0x) 및 최고 속도
  - 결승선 시계 보정 폭 (마지막 구간에서 얼마나 밀었는지, 초)
  - 최종 순위 = Fisher–Yates 확정 순위 일치 여부, 완주 시각 일치 여부

사용법:
  python3 tools/verify_fairness.py                    # 10,000판 측정 + 결과표
  python3 tools/verify_fairness.py --races 2000
  python3 tools/verify_fairness.py --json result.json
  python3 tools/verify_fairness.py --self-test        # 시드 1 상세 타임라인 덤프
"""
import argparse
import json
import math
import os
import sys

TRACK = 1000.0
DT = 1.0 / 60.0
MAX_T = 60.0
TAIL_SECONDS = 1.4
K_CONTROL = 1.15          # 목표 페이스 추종 이득
CTRL_MIN = 0.55           # 제어 속도 하한 배수 (폭주 후 숨 고르기)
CTRL_MAX = 1.60           # 제어 속도 상한 배수 (패널티 후 만회 스퍼트)
V_BASE = 40.0             # 기준 페이스 (1000m / 25초)
T_BASE = TRACK / V_BASE
ULT_MAX_WAIT = 2.5        # 필살기 발동 대기(라이벌이 앞에 2명 이상 올 때까지)
PEN_MAX_WAIT = 1.0        # 단점 발동 대기(진행 중 이벤트가 끝날 때까지)
HANDICAP = 0.50           # 최종 순위별 작전 기울기 H: 느린 주자는 앞에서 치고 나가고(+, 선행) →
                          # 빠른 주자는 뒤에서 따라잡는다(-, 추입). 경기 중반 간격이 벌어져 추월극이 살아남.
ULT_MIN_DUR = 0.40        # 필살기 최소 지속(초) — 2명을 제치면 끝나도 최소 이만큼은 폭주한다
CLEARANCE = 4.0           # 제친 라이벌과 최소 이만큼(미터) 앞서야 폭주 종료 — 넘어가자마자 되빨리는 것 방지
HOLD_TAU = 1.5            # 필살기 종료 후 "앞서 자리 유지" 오프셋이 원래 궤도로 돌아오는 시간상수(초)

CORR_WINDOW = 6.0         # 결승선 직전 이 구간(초)에서만 시계를 부드럽게 밀고 당겨 확정 완주 시각에 맞춘다
                          # (경기 중반 스토리는 raw 타임라인 그대로 → time-warp 왜곡 없음)

CHARACTER_IDS = [
    'dabi', 'nyangmurabi', 'sittungba', 'ramjwi',
    'geobukking', 'cheezepang', 'capybaratte', 'penguin',
]

# ---------------------------------------------------------------------------
# 캐릭터별 레이스 파라미터 (RacerData.cs 의 값과 1:1 로 유지!)
#   s_mult = 폭풍 가속 배율(2.8~4.0x),  passes = 발동 시 한 방에 제칠 라이벌 수(2~4명)
# ---------------------------------------------------------------------------
PARAMS = {
    # 1. 다비 — 펄럭펄럭 비행(3.0x) / 쉬야 타임...(완전 정지 1.8s)
    'dabi': dict(
        wobble=0.09,
        s_p=0.55, s_counts=[(1, 0.40), (2, 0.40), (3, 0.20)], s_mult=3.0, s_dur=1.8,
        p_p=0.45, p_counts=[(1, 0.60), (2, 0.40)], p_mult=0.0, p_dur=1.8,
    ),
    # 2. 냥무라비 — 일섬!!(4.0x, 최속의 벽력일섬) / 또 잠듦...(0.10x, 1.8s)
    'nyangmurabi': dict(
        wobble=0.08,
        s_p=0.55, s_counts=[(1, 0.60), (2, 0.40)], s_mult=4.0, s_dur=1.5,
        p_p=0.40, p_counts=[(1, 0.70), (2, 0.30)], p_mult=0.10, p_dur=1.8,
    ),
    # 3. 시뚱바 — 떼굴떼굴!(2.8x) / 냠냠...(완전 정지 1.4s)
    'sittungba': dict(
        wobble=0.10,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=2.8, s_dur=1.8,
        p_p=0.65, p_counts=[(1, 0.35), (2, 0.40), (3, 0.25)], p_mult=0.0, p_dur=1.4,
    ),
    # 4. 람쥐썬더 — 번개 돌진!(3.4x) / 폼 잡는 중...(0.20x, 1.5s)
    'ramjwi': dict(
        wobble=0.10,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=3.4, s_dur=1.6,
        p_p=0.45, p_counts=[(1, 0.55), (2, 0.45)], p_mult=0.20, p_dur=1.5,
    ),
    # 5. 거북킹 — 로켓 점화!!(3.6x) / 어억 뒤집힘...(0.25x, 1.5s)
    'geobukking': dict(
        wobble=0.07,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=3.6, s_dur=1.6,
        p_p=0.45, p_counts=[(1, 0.55), (2, 0.45)], p_mult=0.25, p_dur=1.5,
    ),
    # 6. 치즈팡 — 우다다 폭발!!(3.2x) / 깜짝이야!(제자리 점프: 완전 정지 0.9s)
    'cheezepang': dict(
        wobble=0.10,
        s_p=0.55, s_counts=[(1, 0.50), (2, 0.50)], s_mult=3.2, s_dur=1.7,
        p_p=0.55, p_counts=[(1, 0.65), (2, 0.35)], p_mult=0.0, p_dur=0.9,
    ),
    # 7. 카피바라떼 — 귤 떨어져!!(3.3x) / 평온 산책(0.35x, 1.5s)
    'capybaratte': dict(
        wobble=0.06,
        s_p=0.52, s_counts=[(1, 0.55), (2, 0.45)], s_mult=3.3, s_dur=1.7,
        p_p=0.50, p_counts=[(1, 0.55), (2, 0.45)], p_mult=0.35, p_dur=1.5,
    ),
    # 8. 펭귄총사 — 배 슬라이딩~(3.1x) / 어? 너무 갔네...(0.05x, 1.6s)
    'penguin': dict(
        wobble=0.10,
        s_p=0.55, s_counts=[(1, 0.55), (2, 0.45)], s_mult=3.1, s_dur=1.8,
        p_p=0.45, p_counts=[(1, 1.0)], p_mult=0.05, p_dur=1.6,
    ),
}

PASS_CHOICES = [(2, 0.42), (3, 0.38), (4, 0.20)]   # 한 방에 제칠 라이벌 수 (2~4명)

SKILL_TITLES = {
    'dabi': '펄럭펄럭 비행', 'nyangmurabi': '일섬!!', 'sittungba': '떼굴떼굴!',
    'ramjwi': '번개 돌진!', 'geobukking': '로켓 점화!!', 'cheezepang': '우다다 폭발!!',
    'capybaratte': '귤 떨어져!!', 'penguin': '배 슬라이딩~',
}
PENALTY_TITLES = {
    'dabi': '쉬야 타임...', 'nyangmurabi': '또 잠듦...', 'sittungba': '냠냠...',
    'ramjwi': '폼 잡는 중...', 'geobukking': '어억 뒤집힘...', 'cheezepang': '깜짝이야!',
    'capybaratte': '평온 산책...', 'penguin': '어? 너무 갔네...',
}


class SeededRng:
    """MINSTD Lehmer — RaceEngine.cs 의 SeededRng 과 완전히 동일."""

    def __init__(self, seed: int):
        self.s = (abs(int(seed)) % 2147483646) + 1

    def _next(self) -> int:
        self.s = (self.s * 48271) % 2147483647
        return self.s

    def next_double(self) -> float:
        return self._next() / 2147483647.0

    def range(self, a: float, b: float) -> float:
        return a + (b - a) * self.next_double()

    def next_int(self, max_exclusive: int) -> int:
        return self._next() % max_exclusive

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


class RaceResult:
    """RaceSimulation.cs 와 1:1 대응."""

    def __init__(self):
        self.ids = []
        self.seed = 0
        self.finish_times = []     # 최종 타임라인 완주 시각(초)
        self.finish_order = []     # 1등부터 주자 인덱스
        self.final_order = []      # Fisher–Yates 확정 순위 (== finish_order)
        self.duration = 0.0
        self.last_finish_time = 0.0
        self.samples = []          # [주자][스텝] 거리(m) 60Hz
        self.raw_finish = []
        self.warp = []
        self.shift = []
        self.events = []           # 최종 타임라인 기준 이벤트
        self.raw_events = []       # 원시 타임라인 기준
        self.max_speed = []
        self.max_ult_ratio = 0.0
        self.raw_samples = []


def simulate(ids, seed: int) -> RaceResult:
    """RaceEngine.cs 의 RaceSimulator.Simulate 과 1:1 (난수 호출 순서 포함)."""
    rng = SeededRng(seed)
    n = len(ids)

    # ---- A) 최종 순위: Fisher–Yates 무편향 셔플 ----
    final_order = list(range(n))
    for i in range(n - 1, 0, -1):
        j = rng.next_int(i + 1)
        final_order[i], final_order[j] = final_order[j], final_order[i]

    # ---- B) finalOrder 순서대로 완주 시각 배정 ----
    finish_time = [0.0] * n
    tcur = rng.range(23.5, 25.5)
    if n > 0:
        finish_time[final_order[0]] = tcur
    for k in range(1, n):
        gap = rng.range(0.06, 0.40)
        if rng.chance(0.22):
            gap += rng.range(0.20, 0.70)
        tcur += gap
        finish_time[final_order[k]] = tcur

    # ---- C) 속도 흔들림(사인파 3겹) + 목표 곡선 파라미터 ----
    phase_a = [rng.range(0.0, 2.0 * math.pi) for _ in range(n)]
    phase_b = [rng.range(0.0, 2.0 * math.pi) for _ in range(n)]
    phase_c = [rng.range(0.0, 2.0 * math.pi) for _ in range(n)]
    w_a = [rng.range(0.9, 1.5) for _ in range(n)]
    w_b = [rng.range(2.0, 3.0) for _ in range(n)]
    w_c = [rng.range(4.5, 6.5) for _ in range(n)]
    curve_amp = [rng.range(8.0, 22.0) for _ in range(n)]
    curve_w = [rng.range(0.5, 1.1) for _ in range(n)]
    curve_phi = [rng.range(0.0, 2.0 * math.pi) for _ in range(n)]

    # 최종 순위별 작전 기울기: 0번(우승자) = -H(뒤에서 추입) … 꼴찌 = +H(앞에서 선행 후 망함)
    rank_pos = [0] * n
    for k in range(n):
        rank_pos[final_order[k]] = k
    handicap = [(-HANDICAP + 2.0 * HANDICAP * rank_pos[i] / max(1, n - 1)) for i in range(n)]

    # ---- D) 캐릭터별 이벤트 예약 (확률 발동) ----
    scheduled = []
    seq = 0
    for i in range(n):
        p = PARAMS[ids[i]]
        T = finish_time[i]
        if rng.chance(p['s_p']):
            cnt = pick_weighted(rng, p['s_counts'])
            for _ in range(cnt):
                tm = rng.range(3.0, max(3.5, T - 7.0))
                passes = pick_weighted(rng, PASS_CHOICES)
                scheduled.append(dict(time=tm, racer=i, seq=seq, kind='ult', code='ult_' + ids[i],
                                      mult=p['s_mult'], dur=p['s_dur'], passes=passes, good=True))
                seq += 1
        if rng.chance(p['p_p']):
            cnt = pick_weighted(rng, p['p_counts'])
            for _ in range(cnt):
                tm = rng.range(3.5, max(4.0, T - 4.2))
                scheduled.append(dict(time=tm, racer=i, seq=seq, kind='pen', code='pen_' + ids[i],
                                      mult=p['p_mult'], dur=p['p_dur'], passes=0, good=False))
                seq += 1
    scheduled.sort(key=lambda e: (e['time'], e['seq']))

    # ---- E) 원시(raw) 시뮬레이션 ----
    pos = [0.0] * n
    raw_finish = [-1.0] * n
    finished = 0
    active = [None] * n
    raw_events = []
    sched_idx = 0
    pending = []
    t = 0.0
    max_speed_seen = [0.0] * n
    max_ult_ratio = 0.0
    offset = [0.0] * n
    OFFSET_DECAY = math.exp(-DT / HOLD_TAU)
    raw_samples = [[0.0] for _ in range(n)]
    guard = 0

    while t < MAX_T and finished < n:
        guard += 1
        if guard > 200000:
            break

        while sched_idx < len(scheduled) and scheduled[sched_idx]['time'] <= t:
            pending.append(scheduled[sched_idx])
            sched_idx += 1

        # ---- 대기 중인 예약 이벤트 발동 ----
        if pending:
            still = []
            for s in pending:
                ri = s['racer']
                if raw_finish[ri] >= 0 or pos[ri] >= TRACK - 15.0:
                    continue
                if active[ri] is not None:
                    if t - s['time'] < PEN_MAX_WAIT:
                        still.append(s)
                    continue
                if s['kind'] == 'ult':
                    ahead = [j for j in range(n) if j != ri and raw_finish[j] < 0 and pos[j] > pos[ri] + 0.05]
                    target = min(s['passes'], len(ahead))
                    if target < 2 and t - s['time'] < ULT_MAX_WAIT:
                        still.append(s)
                        continue
                    if target < 2:
                        continue   # 끝내 라이벌 2명 이상이 앞에 없으면 필살기 접지 않는다(폭주 불발)
                    ev = dict(time=t, duration=0.0, racer=ri, kind='ult', code=s['code'],
                              mult=s['mult'], target=target, passes=0, good=True)
                    raw_events.append(ev)
                    active[ri] = dict(end=t + s['dur'], mult=s['mult'], kind='ult', start=t,
                                      passed=0, ev=ev, ahead=ahead, dur=s['dur'], target=target)
                else:
                    ev = dict(time=t, duration=s['dur'], racer=ri, kind='pen', code=s['code'],
                              mult=s['mult'], target=0, passes=0, good=False)
                    raw_events.append(ev)
                    active[ri] = dict(end=t + s['dur'], mult=s['mult'], kind='pen', start=t,
                                      passed=0, ev=ev, ahead=[], dur=s['dur'])
            pending = still

        # ---- 속도 계산 & 적분 ----
        for i in range(n):
            if raw_finish[i] >= 0:
                raw_samples[i].append(TRACK)
                continue
            Ti = finish_time[i]
            xi = min(1.0, t / Ti)
            hi_ = handicap[i]
            env = math.sin(math.pi * t / Ti) if t < Ti else 0.0
            base = TRACK * (xi + hi_ * xi * xi * (1.0 - xi)) \
                + curve_amp[i] * math.sin(curve_w[i] * t + curve_phi[i]) * env
            vseg = (TRACK / Ti) * (1.0 + hi_ * (2.0 * xi - 3.0 * xi * xi))
            if vseg < 8.0:
                vseg = 8.0

            # 필살기 종료 후 유지 오프셋은 천천히(τ=1.5s) 원래 궤도로 돌아간다
            offset[i] *= OFFSET_DECAY
            act = active[i]
            if act is not None:
                if act['kind'] == 'ult':
                    passed = 0
                    for j in act['ahead']:
                        if pos[j] < pos[i] - CLEARANCE and raw_finish[j] < 0:
                            passed += 1
                    act['passed'] = passed
                    if (passed >= act['target'] and t - act['start'] >= ULT_MIN_DUR) or t >= act['end']:
                        act['ev']['duration'] = max(DT, t - act['start'])
                        act['ev']['passes'] = passed
                        active[i] = None
                        act = None
                        # 지금 앞서 있는 자리를 잠시 유지(숨 고르기) → 천천히 원래 궤도로 복귀
                        offset[i] = max(0.0, pos[i] - base)
                elif t >= act['end']:
                    act['ev']['duration'] = t - act['start']
                    active[i] = None
                    act = None

            target = base + offset[i]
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
            speed = ctrl * (1.0 + PARAMS[ids[i]]['wobble'] * wob)
            if act is not None:
                speed *= act['mult']
            if speed > max_speed_seen[i]:
                max_speed_seen[i] = speed
            if act is not None and act['kind'] == 'ult':
                ratio = speed / V_BASE
                if ratio > max_ult_ratio:
                    max_ult_ratio = ratio

            prev = pos[i]
            nxt = prev + speed * DT
            if nxt >= TRACK:
                frac = (TRACK - prev) / (nxt - prev) if nxt > prev else 1.0
                raw_finish[i] = t + max(0.0, min(1.0, frac)) * DT
                pos[i] = TRACK
                finished += 1
                active[i] = None
                raw_samples[i].append(TRACK)
            else:
                pos[i] = nxt
                raw_samples[i].append(nxt)
        t += DT

    for i in range(n):
        if raw_finish[i] < 0:
            raw_finish[i] = t + 0.5 + i * 1e-6

    # ---- F) 결승선 시계 보정: 마지막 CORR_WINDOW 초 동안만 시계를 부드럽게 밀어 확정 완주 시각에 맞춘다 ----
    last_finish = max(finish_time) if n else 0.0
    duration = last_finish + TAIL_SECONDS
    n_steps = int(math.ceil(duration / DT)) + 2
    shift = [raw_finish[i] - finish_time[i] for i in range(n)]   # 시계 보정량(초) = rawFinish - finishTime

    def corr_delta(i, tk):
        x = (tk - (finish_time[i] - CORR_WINDOW)) / CORR_WINDOW
        if x <= 0.0:
            return 0.0
        if x >= 1.0:
            return shift[i]
        return shift[i] * (x * x * (3.0 - 2.0 * x))

    r = RaceResult()
    r.ids = list(ids)
    r.seed = seed
    r.finish_times = finish_time
    r.finish_order = final_order
    r.final_order = final_order
    r.duration = duration
    r.last_finish_time = last_finish
    r.raw_finish = raw_finish
    r.warp = [raw_finish[i] / finish_time[i] for i in range(n)]
    r.shift = shift
    r.max_speed = max_speed_seen
    r.max_ult_ratio = max_ult_ratio
    r.raw_samples = raw_samples

    def raw_pos_at(i, tau):
        s = raw_samples[i]
        if tau <= 0:
            return s[0]
        exact = tau / DT
        i0 = int(math.floor(exact))
        if i0 >= len(s) - 1:
            return s[-1]
        f = exact - i0
        return s[i0] + (s[i0 + 1] - s[i0]) * f

    samples = []
    for i in range(n):
        row = [0.0] * n_steps
        for k in range(n_steps):
            tk = k * DT
            if tk >= finish_time[i]:
                row[k] = TRACK
            else:
                row[k] = raw_pos_at(i, tk + corr_delta(i, tk))
        samples.append(row)
    r.samples = samples

    # 이벤트 시각: 보정 구간 이전은 raw 타임라인 그대로 = 최종 타임라인.
    events = []
    for ev in raw_events:
        ri = ev['racer']
        t0 = ev['time'] + corr_delta(ri, ev['time'])
        t1r = ev['time'] + ev['duration']
        t1 = t1r + corr_delta(ri, t1r)
        events.append(dict(time=t0, duration=max(0.0, t1 - t0), racer=ri,
                           kind=ev['kind'], code=ev['code'], mult=ev['mult'],
                           target=ev['target'], passes=ev['passes'], good=ev['good']))
    events.sort(key=lambda e: (e['time'], e['racer']))
    r.raw_events = raw_events
    r.events = events
    return r


def position_at(result: RaceResult, racer: int, t: float) -> float:
    s = result.samples[racer]
    if t <= 0:
        return s[0]
    exact = t / DT
    i0 = int(math.floor(exact))
    if i0 >= len(s) - 1:
        return s[-1]
    f = exact - i0
    return s[i0] + (s[i0 + 1] - s[i0]) * f


def ranks_at(result: RaceResult, t: float):
    """최종 타임라인 기준 t 초의 순위 (1등부터 주자 인덱스)."""
    n = len(result.ids)
    idx = list(range(n))

    def key(i):
        finished = t >= result.finish_times[i]
        return (0 if finished else 1, result.finish_times[i] if finished else -position_at(result, i, t), i)

    idx.sort(key=key)
    return idx


def run_verification(races: int, seed0: int, ids, verbose=True):
    n = len(ids)
    wins = [0] * n
    lasts = [0] * n
    tops3 = [0] * n
    ult_fires = 0
    ult_pass_hist = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}
    ult_pass_hist2 = {}      # '2':'..' 문자열 키 (JSON 용)
    ult_rank_gain_sum = 0.0
    ult_rank_gain_cnt = 0
    ult_rank_gain_hist = {}
    pen_fires = 0
    order_mismatch = 0
    finish_mismatch = 0
    max_warp_dev = 0.0
    warp_dev_sum = 0.0
    max_shift = 0.0
    shift_sum = 0.0
    first_finish_sum = 0.0
    last_finish_sum = 0.0
    totalspk = 0.0
    ult_mult_min = 99.0
    ult_mult_max = 0.0
    max_speed_all = 0.0
    ult_max_ratio = 0.0
    events_per_race_sum = 0.0
    ult_dur_sum = 0.0
    ult_dur_hist = {}
    pass_rate_2to4 = 0
    races_with_ult = 0

    for k in range(races):
        seed = seed0 + k
        r = simulate(ids, seed)
        wins[r.finish_order[0]] += 1
        lasts[r.finish_order[-1]] += 1
        for rank in range(min(3, n)):
            tops3[r.finish_order[rank]] += 1
        first_finish_sum += min(r.finish_times)
        last_finish_sum += r.last_finish_time
        totalspk += (max(r.finish_times) - min(r.finish_times))
        max_speed_all = max(max_speed_all, max(r.max_speed))
        ult_max_ratio = max(ult_max_ratio, r.max_ult_ratio)
        events_per_race_sum += len(r.events)
        for w in r.warp:
            dev = abs(w - 1.0)
            warp_dev_sum += dev
            if dev > max_warp_dev:
                max_warp_dev = dev
        for sv in r.shift:
            ad = abs(sv)
            shift_sum += ad
            if ad > max_shift:
                max_shift = ad

        # 최종 순위 검증: 최종 샘플에서 각 주자가 마지막으로 TRACK 에 도달한 시각 순
        fin_t = []
        for i in range(n):
            row = r.samples[i]
            idx_fin = len(row) - 1
            while idx_fin > 0 and row[idx_fin - 1] >= TRACK - 1e-9:
                idx_fin -= 1
            fin_t.append(idx_fin * DT)
        order_by_sample = sorted(range(n), key=lambda i: (fin_t[i], i))
        if order_by_sample != r.final_order:
            order_mismatch += 1
        for i in range(n):
            if abs(fin_t[i] - r.finish_times[i]) > DT * 1.01:
                finish_mismatch += 1

        has_ult = False
        for ev in r.events:
            if ev['kind'] == 'ult':
                has_ult = True
                ult_fires += 1
                mult = ev['mult']
                ult_dur_sum += ev['duration']
                dbin = str(round(ev['duration'] * 5) / 5.0)
                ult_dur_hist[dbin] = ult_dur_hist.get(dbin, 0) + 1
                ult_mult_min = min(ult_mult_min, mult)
                ult_mult_max = max(ult_mult_max, mult)
                t0 = ev['time']
                t1 = ev['time'] + ev['duration']
                ri = ev['racer']
                p0 = [position_at(r, j, t0) for j in range(n)]
                p1 = [position_at(r, j, t1) for j in range(n)]
                passed = 0
                for j in range(n):
                    if j == ri:
                        continue
                    if p0[j] > p0[ri] + 0.05 and r.finish_times[j] > t0 and p1[j] < p1[ri] - 0.05:
                        passed += 1
                ult_pass_hist[passed] = ult_pass_hist.get(passed, 0) + 1
                ult_pass_hist2[str(passed)] = ult_pass_hist2.get(str(passed), 0) + 1
                if 2 <= passed <= 4:
                    pass_rate_2to4 += 1
                # 순위 상승폭 (발동 전 → 발동 후)
                rk0 = ranks_at(r, t0).index(ri) + 1
                rk1 = ranks_at(r, t1).index(ri) + 1
                gain = rk0 - rk1
                ult_rank_gain_sum += gain
                ult_rank_gain_cnt += 1
                ult_rank_gain_hist[gain] = ult_rank_gain_hist.get(gain, 0) + 1
            elif ev['kind'] == 'pen':
                pen_fires += 1
        if has_ult:
            races_with_ult += 1

    res = dict(
        races=races,
        seed0=seed0,
        characters=list(ids),
        win_rate={ids[i]: round(100.0 * wins[i] / races, 2) for i in range(n)},
        last_rate={ids[i]: round(100.0 * lasts[i] / races, 2) for i in range(n)},
        top3_rate={ids[i]: round(100.0 * tops3[i] / races, 2) for i in range(n)},
        expected_win_pct=round(100.0 / n, 2),
        expected_top3_pct=round(300.0 / n, 2),
        ultimate=dict(
            fires=ult_fires,
            fires_per_race=round(ult_fires / races, 2),
            races_with_any_ult_pct=round(100.0 * races_with_ult / races, 2),
            passes_hist={str(k): v for k, v in sorted(ult_pass_hist.items())},
            passes_2to4_pct=round(100.0 * pass_rate_2to4 / max(1, ult_fires), 2),
            avg_rank_gain=round(ult_rank_gain_sum / max(1, ult_rank_gain_cnt), 3),
            rank_gain_hist={str(k): v for k, v in sorted(ult_rank_gain_hist.items())},
            multiplier_min=ult_mult_min,
            multiplier_max=ult_mult_max,
            max_observed_speed_ratio_vs_base=round(ult_max_ratio, 3),
            avg_duration_sec=round(ult_dur_sum / max(1, ult_fires), 2),
            duration_hist_sec={str(k): v for k, v in sorted(ult_dur_hist.items(), key=lambda kv: float(kv[0]))},
        ),
        penalty=dict(fires=pen_fires, fires_per_race=round(pen_fires / races, 2)),
        integrity=dict(
            final_order_mismatch=order_mismatch,
            finish_time_mismatch=finish_mismatch,
            avg_warp_dev=round(warp_dev_sum / (races * n), 5),
            max_warp_dev=round(max_warp_dev, 4),
            avg_finish_clock_shift_sec=round(shift_sum / (races * n), 3),
            max_finish_clock_shift_sec=round(max_shift, 3),
        ),
        timing=dict(
            avg_first_finish_sec=round(first_finish_sum / races, 2),
            avg_last_finish_sec=round(last_finish_sum / races, 2),
            avg_spread_sec=round(totalspk / races, 2),
            avg_events_per_race=round(events_per_race_sum / races, 2),
            max_speed_mps=round(max_speed_all, 2),
        ),
    )
    return res


def self_test(ids, seed):
    r = simulate(ids, seed)
    print(f'=== self-test seed={seed} ===')
    print('final order (1st→last):', [ids[i] for i in r.final_order])
    print('finish times:', [f'{ids[i]}={r.finish_times[i]:.2f}s' for i in r.final_order])
    print('raw finish / warp:', [f'{ids[i]}={r.raw_finish[i]:.2f}s/{r.warp[i]:.3f}' for i in range(len(ids))])
    print('events:')
    for ev in r.events:
        if ev['kind'] == 'ult':
            print(f"  t={ev['time']:6.2f}s  {ids[ev['racer']]:<12} ULT {ev['code']:<18} x{ev['mult']:.1f} "
                  f"dur={ev['duration']:.2f}s target={ev['target']} passes={ev['passes']}")
        else:
            print(f"  t={ev['time']:6.2f}s  {ids[ev['racer']]:<12} PEN {ev['code']:<18} x{ev['mult']:.2f} "
                  f"dur={ev['duration']:.2f}s")
    print('rank timeline:')
    for sec in range(0, int(r.duration) + 1):
        rk = ranks_at(r, float(sec))
        if sec == 0:
            print(f'  t={sec:2d}s  order=', ' '.join(ids[i][:2] for i in rk))
        else:
            print(f'  t={sec:2d}s  order=', ' '.join(ids[i][:2] for i in rk))
    return r


def main():
    ap = argparse.ArgumentParser(description='헤이루저 Unity 경주 엔진 10,000판 공정성 검증')
    ap.add_argument('--races', type=int, default=10000)
    ap.add_argument('--seed0', type=int, default=1)
    ap.add_argument('--json', type=str, default=None)
    ap.add_argument('--self-test', action='store_true')
    args = ap.parse_args()

    if args.self_test:
        self_test(CHARACTER_IDS, args.seed0)
        return

    res = run_verification(args.races, args.seed0, CHARACTER_IDS)
    W = 78
    print('=' * W)
    print('헤이루저 Unity 경주 엔진 — 공정성·필살기 폭풍 가속 검증')
    print('=' * W)
    print(f'시뮬레이션: {res["races"]:,}판 (seed {args.seed0}~{args.seed0 + args.races - 1}) / dt=1/60s / 트랙 1000m')
    print()
    print('[1] 공정성 — 우승률 / 꼴찌율 / 3위권 진입률  (기대값: 12.50% / 12.50% / 37.50%)')
    print(f'{"캐릭터":<14}{"우승%":>10}{"꼴찌%":>10}{"3위권%":>10}')
    for cid in CHARACTER_IDS:
        print(f'{cid:<14}{res["win_rate"][cid]:>10.2f}{res["last_rate"][cid]:>10.2f}{res["top3_rate"][cid]:>10.2f}')
    print()
    u = res['ultimate']
    print('[2] 필살기 폭풍 가속')
    print(f'  발동 횟수: {u["fires"]:,}회 (판당 {u["fires_per_race"]}회, 필살기 나오는 판 {u["races_with_any_ult_pct"]}%)')
    print(f'  가속 배율: x{u["multiplier_min"]:.1f} ~ x{u["multiplier_max"]:.1f} (관측 최고 속도 x{u["max_observed_speed_ratio_vs_base"]} · {res["timing"]["max_speed_mps"]} m/s)')
    print('  한 번에 제친 라이벌 수 분포:')
    hist = u['passes_hist']
    total = max(1, u['fires'])
    for k, v in hist.items():
        print(f'    {k}명: {v:>6}회 ({100.0 * v / total:5.1f}%) ' + '#' * int(60 * v / total))
    print(f'  → 2~4명을 한 방에 제친 비율: {u["passes_2to4_pct"]}%')
    print(f'  → 발동 전→후 평균 순위 상승폭: {u["avg_rank_gain"]}계단 · 평균 지속시간 {u["avg_duration_sec"]}초')
    print(f'  순위 상승폭 분포: {u["rank_gain_hist"]}')
    print(f'  지속시간 분포(초): {u["duration_hist_sec"]}')
    print()
    print('[3] 단점(패널티) 이벤트')
    print(f'  발동 {res["penalty"]["fires"]:,}회 (판당 {res["penalty"]["fires_per_race"]}회)')
    print()
    print('[4] 무결성 (확정 순위·시각이 최종 타임라인에서 그대로 유지되는가)')
    it = res['integrity']
    print(f'  최종 순위 불일치: {it["final_order_mismatch"]}판 / {res["races"]:,}판')
    print(f'  완주 시각 불일치: {it["finish_time_mismatch"]}건')
    print(f'  결승선 시계 보정(마지막 {CORR_WINDOW:.0f}초 구간만): 평균 {it["avg_finish_clock_shift_sec"]}초 · 최대 {it["max_finish_clock_shift_sec"]}초')
    print()
    print('[5] 타이밍')
    tm = res['timing']
    print(f'  1등 평균 {tm["avg_first_finish_sec"]}초 · 꼴찌 평균 {tm["avg_last_finish_sec"]}초 · 평균 간격 {tm["avg_spread_sec"]}초')
    print(f'  판당 평균 이벤트 {tm["avg_events_per_race"]}개')
    print('=' * W)

    ok = (it['final_order_mismatch'] == 0 and it['finish_time_mismatch'] == 0)
    # 허용 편차 = 3.5σ (이항분포 σ = sqrt(0.125*0.875/N)) — 10,000판이면 약 ±1.16%p
    tol = max(0.6, 350.0 * math.sqrt(0.125 * 0.875 / res['races']))
    worst = max(max(abs(res['win_rate'][c] - 12.5), abs(res['last_rate'][c] - 12.5)) for c in CHARACTER_IDS)
    print(f'우승/꼴찌 최대 편차: {worst:.2f}%p (허용 ±{tol:.2f}%p, 3.5σ) → {"PASS" if worst <= tol else "FAIL"}')
    print(f'무결성 → {"PASS" if ok else "FAIL"}')
    ult_ok = (u['passes_2to4_pct'] >= 85.0 and u['avg_rank_gain'] >= 2.5 and u['multiplier_min'] >= 2.8 and u['multiplier_max'] <= 4.0)
    print(f'필살기: 2~4명 제치기 {u["passes_2to4_pct"]}% (기준 ≥85%) · 평균 순위 상승 {u["avg_rank_gain"]}계단 (기준 ≥2.5) · 배율 x{u["multiplier_min"]:.1f}~x{u["multiplier_max"]:.1f} → {"PASS" if ult_ok else "FAIL"}')

    if args.json:
        with open(args.json, 'w', encoding='utf-8') as f:
            json.dump(res, f, ensure_ascii=False, indent=2)
        print('saved:', args.json)

    if not ok or worst > tol or not ult_ok:
        sys.exit(1)


if __name__ == '__main__':
    main()
