class_name RaceSimulation
extends RefCounted
## 미리 계산된 레이스 시뮬레이션 결과 (재생 전용).
##   samples[racer][step] = step*DT 초 시점의 거리(m). 선형 보간으로 60fps 부드럽게 재생.
##   완주 시각(finish_times)은 Fisher–Yates 로 먼저 확정된 최종 순위 그대로이며,
##   필살기/패널티가 아무리 터져도 최종 순위는 절대 바뀌지 않는다.
##
## 이 파일의 수식·상수·난수 호출 순서는 `tools/verify_fairness.py` · Unity `RaceEngine.cs` 와 1:1 이다.
## v4.0: 전체 경주 1.5배 가속 — 1등 완주 시각 23.5~25.5초 → 15.6~17.0초 (경쾌한 약 17초 경주).

const TRACK := 1000.0
const DT := 1.0 / 60.0
const MAX_T := 60.0
const TAIL_SECONDS := 1.4
const K_CONTROL := 1.15
const CTRL_MIN := 0.55
const CTRL_MAX := 1.60
const V_BASE := 40.0
const ULT_MAX_WAIT := 2.5
const PEN_MAX_WAIT := 1.0
const HANDICAP := 0.50
const ULT_MIN_DUR := 0.40
const CLEARANCE := 4.0
const HOLD_TAU := 1.5
const CORR_WINDOW := 6.0

# 한 방에 제칠 라이벌 수 (2명 42% · 3명 38% · 4명 20%)
const PASS_CHOICE_VALUE := [2, 3, 4]
const PASS_CHOICE_WEIGHT := [0.42, 0.38, 0.20]


class Sched:
	extends RefCounted
	var time: float = 0.0
	var racer: int = 0
	var seq: int = 0
	var is_ult: bool = false
	var code: String = ""
	var mult: float = 1.0
	var dur: float = 0.0
	var passes: int = 0


class Active:
	extends RefCounted
	var end_t: float = 0.0
	var mult: float = 1.0
	var is_ult: bool = false
	var start: float = 0.0
	var dur: float = 0.0
	var ev: RaceEventData
	var ahead: Array = []
	var target: int = 0
	var passed: int = 0


var seed_value: int = 0
var racers: Array = []
var finish_times: PackedFloat32Array = PackedFloat32Array()
var finish_order: Array = []
var duration: float = 0.0
var last_finish_time: float = 0.0
var raw_finish: PackedFloat32Array = PackedFloat32Array()
var finish_shift: PackedFloat32Array = PackedFloat32Array()
var events: Array = []
var samples: Array = []          # Array of PackedFloat32Array
var max_speed: PackedFloat32Array = PackedFloat32Array()


func racer_count() -> int:
	return racers.size()


func step_count() -> int:
	return samples[0].size() if samples.size() > 0 else 0


## 시각 t(초)의 거리(m). 샘플 사이는 선형 보간.
func position_at(racer: int, t: float) -> float:
	var s: PackedFloat32Array = samples[racer]
	var n: int = s.size()
	if n == 0:
		return 0.0
	if t <= 0.0:
		return s[0]
	var exact: float = t / DT
	var i0: int = int(floor(exact))
	if i0 >= n - 1:
		return s[n - 1]
	var f: float = exact - float(i0)
	return s[i0] + (s[i0 + 1] - s[i0]) * f


## 0.0 ~ 1.0 진행률
func progress_at(racer: int, t: float) -> float:
	return clampf(position_at(racer, t) / TRACK, 0.0, 1.0)


## 시각 t 에 이 주자가 이미 완주했는지
func has_finished(racer: int, t: float) -> bool:
	return t >= finish_times[racer]


## 시각 t 기준 순위. 이미 완주한 주자는 finish_times 순서로 락 → 뒤에서 스킬이 터져도 순위가 바뀌지 않는다.
## order[] (0-based, 1등부터 racerIndex) 와 rank_of[] (1-based, index = racer) 를 함께 채운다.
func fill_ranks(t: float, order: Array, rank_of: Array) -> void:
	var n: int = racers.size()
	for i in n:
		order[i] = i
	# 삽입 정렬 (n ≤ 8)
	for i in range(1, n):
		var v: int = order[i]
		var j: int = i - 1
		while j >= 0 and compare_racers(v, order[j], t) < 0:
			order[j + 1] = order[j]
			j -= 1
		order[j + 1] = v
	if rank_of != null:
		for k in n:
			rank_of[order[k]] = k + 1


## a 가 b 보다 앞서면 음수
func compare_racers(a: int, b: int, t: float) -> int:
	var fa: bool = t >= finish_times[a]
	var fb: bool = t >= finish_times[b]
	if fa and fb:
		if finish_times[a] < finish_times[b]:
			return -1
		if finish_times[a] > finish_times[b]:
			return 1
		return (a - b)
	if fa:
		return -1
	if fb:
		return 1
	var pa: float = position_at(a, t)
	var pb: float = position_at(b, t)
	if pa > pb:
		return -1
	if pa < pb:
		return 1
	return (a - b)


## 시각 t 에 이 주자에게 진행 중인 이벤트(필살기/패널티). 없으면 null.
func active_event_at(racer: int, t: float) -> RaceEventData:
	var found: RaceEventData = null
	for e in events:
		if e.time > t:
			break
		if e.racer_index != racer:
			continue
		if t < e.time + e.duration:
			found = e
	return found


## 시각 t 까지 발동한 이벤트 개수 (진행 티커용)
func event_count_until(t: float) -> int:
	var c: int = 0
	for e in events:
		if e.time <= t:
			c += 1
		else:
			break
	return c


# ─────────────────────────────────────────────────────────────
#  시뮬레이터 (Fisher–Yates 공정 순위 + 폭풍 가속)
# ─────────────────────────────────────────────────────────────

static func _d(v: float) -> float:
	# RacerData 의 float 값을 Python 레퍼런스와 같은 10진수로 정규화 (예: 1.8 → 1.8)
	return round(float(v) * 100000.0) / 100000.0


static func _pick_weighted_count(rng: SeededRng, values: Array, weights: Array) -> int:
	var total: float = 0.0
	for w in weights:
		total += float(w)
	var r: float = rng.next_double() * total
	var acc: float = 0.0
	for i in weights.size():
		acc += float(weights[i])
		if r < acc:
			return int(values[min(i, values.size() - 1)])
	return int(values[values.size() - 1])


static func _pick_weighted(rng: SeededRng, values: Array, weights: Array) -> int:
	var total: float = 0.0
	for w in weights:
		total += float(w)
	var r: float = rng.next_double() * total
	var acc: float = 0.0
	for i in weights.size():
		acc += float(weights[i])
		if r < acc:
			return int(values[i])
	return int(values[values.size() - 1])


static func _corr_delta(tk: float, racer: int, finish_time: PackedFloat64Array, shift: PackedFloat64Array) -> float:
	var x: float = (tk - (finish_time[racer] - CORR_WINDOW)) / CORR_WINDOW
	if x <= 0.0:
		return 0.0
	if x >= 1.0:
		return shift[racer]
	return shift[racer] * (x * x * (3.0 - 2.0 * x))


## 레이스 시뮬레이션 1판 생성. 같은 (racers, seed) → 언제나 완전히 동일한 결과.
static func simulate(racers: Array, seed_value: int) -> RaceSimulation:
	var rng := SeededRng.new(seed_value)
	var n: int = racers.size()
	var finish_time := PackedFloat64Array()
	finish_time.resize(n)

	# ---- A) 최종 순위: Fisher–Yates 무편향 셔플 ----
	var final_order: Array = []
	final_order.resize(n)
	for i in n:
		final_order[i] = i
	for i in range(n - 1, 0, -1):
		var j: int = rng.next_index(i + 1)
		var tmp: int = final_order[i]
		final_order[i] = final_order[j]
		final_order[j] = tmp

	# ---- B) final_order 순서대로 완주 시각 배정 ----
	# v4.0: v3.1(23.5~25.5초) 대비 1.5배 빠른 경주 — 1등 15.6~17.0초, 꼴찌까지 약 18~20초
	var tcur: float = rng.range_f(15.6, 17.0)
	if n > 0:
		finish_time[final_order[0]] = tcur
	for k in range(1, n):
		var gap: float = rng.range_f(0.06, 0.40)
		if rng.chance(0.22):
			gap += rng.range_f(0.20, 0.70)
		tcur += gap
		finish_time[final_order[k]] = tcur

	# ---- C) 속도 흔들림(사인파 3겹) + 목표 곡선 파라미터 (난수 호출 순서 고정) ----
	var phase_a := PackedFloat64Array(); phase_a.resize(n)
	var phase_b := PackedFloat64Array(); phase_b.resize(n)
	var phase_c := PackedFloat64Array(); phase_c.resize(n)
	var w_a := PackedFloat64Array(); w_a.resize(n)
	var w_b := PackedFloat64Array(); w_b.resize(n)
	var w_c := PackedFloat64Array(); w_c.resize(n)
	var curve_amp := PackedFloat64Array(); curve_amp.resize(n)
	var curve_w := PackedFloat64Array(); curve_w.resize(n)
	var curve_phi := PackedFloat64Array(); curve_phi.resize(n)
	for i in n:
		phase_a[i] = rng.range_f(0.0, 2.0 * PI)
	for i in n:
		phase_b[i] = rng.range_f(0.0, 2.0 * PI)
	for i in n:
		phase_c[i] = rng.range_f(0.0, 2.0 * PI)
	for i in n:
		w_a[i] = rng.range_f(0.9, 1.5)
	for i in n:
		w_b[i] = rng.range_f(2.0, 3.0)
	for i in n:
		w_c[i] = rng.range_f(4.5, 6.5)
	for i in n:
		curve_amp[i] = rng.range_f(8.0, 22.0)
	for i in n:
		curve_w[i] = rng.range_f(0.5, 1.1)
	for i in n:
		curve_phi[i] = rng.range_f(0.0, 2.0 * PI)

	# 최종 순위별 작전 기울기: 우승자 = -H(뒤에서 추입) … 꼴찌 = +H(앞에서 선행 후 망함)
	var rank_pos: Array = []
	rank_pos.resize(n)
	for k in n:
		rank_pos[final_order[k]] = k
	var handicap := PackedFloat64Array(); handicap.resize(n)
	for i in n:
		handicap[i] = -HANDICAP + 2.0 * HANDICAP * float(rank_pos[i]) / float(max(1, n - 1))

	# ---- D) 캐릭터별 이벤트 예약 (확률 발동) ----
	var scheduled: Array = []   # Array of Sched
	var seq: int = 0
	for i in n:
		var rc: Dictionary = racers[i]
		var T: float = finish_time[i]
		if rng.chance(_d(rc.skill_probability)):
			var cnt: int = _pick_weighted_count(rng, rc.skill_counts, rc.skill_count_weights)
			for _c in cnt:
				var tm: float = rng.range_f(3.0, max(3.5, T - 7.0))
				var passes: int = _pick_weighted(rng, PASS_CHOICE_VALUE, PASS_CHOICE_WEIGHT)
				var sc := Sched.new()
				sc.time = tm
				sc.racer = i
				sc.seq = seq
				seq += 1
				sc.is_ult = true
				sc.code = "ult_" + str(rc.id)
				sc.mult = _d(rc.surge_multiplier)
				sc.dur = _d(rc.surge_duration)
				sc.passes = passes
				scheduled.append(sc)
		if rng.chance(_d(rc.penalty_probability)):
			var pcnt: int = _pick_weighted_count(rng, rc.penalty_counts, rc.penalty_count_weights)
			for _c in pcnt:
				var ptm: float = rng.range_f(3.5, max(4.0, T - 4.2))
				var ps := Sched.new()
				ps.time = ptm
				ps.racer = i
				ps.seq = seq
				seq += 1
				ps.is_ult = false
				ps.code = "pen_" + str(rc.id)
				ps.mult = _d(rc.penalty_multiplier)
				ps.dur = _d(rc.penalty_duration)
				ps.passes = 0
				scheduled.append(ps)
	scheduled.sort_custom(func(a: Sched, b: Sched) -> bool:
		if a.time != b.time:
			return a.time < b.time
		return a.seq < b.seq)

	# ---- E) 원시(raw) 시뮬레이션 ----
	var pos := PackedFloat64Array(); pos.resize(n)
	var offset := PackedFloat64Array(); offset.resize(n)
	var raw_samples: Array = []
	for i in n:
		var lst := PackedFloat64Array()
		lst.append(0.0)
		raw_samples.append(lst)
	var max_speed_seen := PackedFloat64Array(); max_speed_seen.resize(n)
	var raw_finish_exact := PackedFloat64Array(); raw_finish_exact.resize(n)
	for i in n:
		raw_finish_exact[i] = -1.0
	var active: Array = []
	active.resize(n)
	var raw_events: Array = []
	var pending: Array = []
	var sched_idx: int = 0
	var finished: int = 0
	var t: float = 0.0
	var offset_decay: float = exp(-DT / HOLD_TAU)
	var guard: int = 0

	while t < MAX_T and finished < n:
		guard += 1
		if guard > 200000:
			break

		while sched_idx < scheduled.size() and scheduled[sched_idx].time <= t:
			pending.append(scheduled[sched_idx])
			sched_idx += 1

		# ---- 대기 중인 예약 이벤트 발동 ----
		if pending.size() > 0:
			var still: Array = []
			for s in pending:
				var ss: Sched = s
				var ri: int = ss.racer
				if raw_finish_exact[ri] >= 0.0 or pos[ri] >= TRACK - 15.0:
					continue
				if active[ri] != null:
					if t - ss.time < PEN_MAX_WAIT:
						still.append(ss)
					continue
				if ss.is_ult:
					var ahead: Array = []
					for j in n:
						if j != ri and raw_finish_exact[j] < 0.0 and pos[j] > pos[ri] + 0.05:
							ahead.append(j)
					var target: int = min(ss.passes, ahead.size())
					if target < 2 and t - ss.time < ULT_MAX_WAIT:
						still.append(ss)
						continue
					if target < 2:
						continue   # 라이벌 2명 이상이 앞에 없으면 필살기 불발
					var ev := RaceEventData.new()
					ev.time = float(t)
					ev.duration = 0.0
					ev.racer_index = ri
					ev.kind = RaceEventData.KIND_ULTIMATE
					ev.code = ss.code
					ev.title = str(racers[ri].skill_name)
					ev.effect = str(racers[ri].ultimate_effect)
					ev.is_good = true
					ev.speed_multiplier = float(ss.mult)
					ev.target_passes = target
					ev.passes = 0
					raw_events.append(ev)
					var act := Active.new()
					act.end_t = t + ss.dur
					act.mult = ss.mult
					act.is_ult = true
					act.start = t
					act.dur = ss.dur
					act.ev = ev
					act.ahead = ahead
					act.target = target
					act.passed = 0
					active[ri] = act
				else:
					var pev := RaceEventData.new()
					pev.time = float(t)
					pev.duration = float(ss.dur)
					pev.racer_index = ri
					pev.kind = RaceEventData.KIND_PENALTY
					pev.code = ss.code
					pev.title = str(racers[ri].penalty_name)
					pev.effect = str(racers[ri].penalty_effect)
					pev.is_good = false
					pev.speed_multiplier = float(ss.mult)
					pev.target_passes = 0
					pev.passes = 0
					raw_events.append(pev)
					var pact := Active.new()
					pact.end_t = t + ss.dur
					pact.mult = ss.mult
					pact.is_ult = false
					pact.start = t
					pact.dur = ss.dur
					pact.ev = pev
					pact.ahead = []
					pact.target = 0
					pact.passed = 0
					active[ri] = pact
			pending = still

		# ---- 속도 계산 & 적분 ----
		for i in n:
			if raw_finish_exact[i] >= 0.0:
				raw_samples[i].append(TRACK)
				continue
			var Ti: float = finish_time[i]
			var xi: float = t / Ti
			if xi > 1.0:
				xi = 1.0
			var hx: float = handicap[i]
			var env: float = sin(PI * t / Ti) if t < Ti else 0.0
			var base_target: float = TRACK * (xi + hx * xi * xi * (1.0 - xi)) \
				+ curve_amp[i] * sin(curve_w[i] * t + curve_phi[i]) * env
			var vseg: float = (TRACK / Ti) * (1.0 + hx * (2.0 * xi - 3.0 * xi * xi))
			if vseg < 8.0:
				vseg = 8.0

			# 필살기 종료 후 유지 오프셋은 천천히(τ=1.5s) 원래 궤도로 돌아간다
			offset[i] *= offset_decay
			var act2: Active = active[i]
			if act2 != null:
				if act2.is_ult:
					var passed: int = 0
					for j in act2.ahead:
						var jj: int = j
						if pos[jj] < pos[i] - CLEARANCE and raw_finish_exact[jj] < 0.0:
							passed += 1
					act2.passed = passed
					if (passed >= act2.target and t - act2.start >= ULT_MIN_DUR) or t >= act2.end_t:
						act2.ev.duration = float(max(DT, t - act2.start))
						act2.ev.passes = passed
						active[i] = null
						act2 = null
						# 지금 앞서 있는 자리를 잠시 유지(숨 고르기) → 천천히 원래 궤도로 복귀
						var off: float = pos[i] - base_target
						offset[i] = off if off > 0.0 else 0.0
				elif t >= act2.end_t:
					act2.ev.duration = float(t - act2.start)
					active[i] = null
					act2 = null

			var target: float = base_target + offset[i]
			var ctrl: float = vseg + K_CONTROL * (target - pos[i])
			var lo: float = CTRL_MIN * vseg
			var hi: float = CTRL_MAX * vseg
			if ctrl < lo:
				ctrl = lo
			elif ctrl > hi:
				ctrl = hi

			var wob: float = 0.5 * sin(t * w_a[i] + phase_a[i]) \
				+ 0.3 * sin(t * w_b[i] + phase_b[i]) \
				+ 0.2 * sin(t * w_c[i] + phase_c[i])
			var speed: float = ctrl * (1.0 + _d(racers[i].wobble) * wob)
			if act2 != null:
				speed *= act2.mult
			if speed > max_speed_seen[i]:
				max_speed_seen[i] = speed

			var prev: float = pos[i]
			var nxt: float = prev + speed * DT
			if nxt >= TRACK:
				var frac: float = (TRACK - prev) / (nxt - prev) if nxt > prev else 1.0
				if frac < 0.0:
					frac = 0.0
				if frac > 1.0:
					frac = 1.0
				raw_finish_exact[i] = t + frac * DT
				pos[i] = TRACK
				finished += 1
				active[i] = null
				raw_samples[i].append(TRACK)
			else:
				pos[i] = nxt
				raw_samples[i].append(nxt)
		t += DT

	# 안전장치: 정상적으로는 발생하지 않음
	for i in n:
		if raw_finish_exact[i] < 0.0:
			raw_finish_exact[i] = t + 0.5 + float(i) * 1e-6

	# ---- F) 결승선 시계 보정: 마지막 CORR_WINDOW 초 동안만 시계를 부드럽게 밀어 확정 완주 시각에 맞춘다 ----
	var last_finish: float = 0.0
	for i in n:
		if finish_time[i] > last_finish:
			last_finish = finish_time[i]
	var duration: float = last_finish + TAIL_SECONDS
	var n_steps: int = int(ceil(duration / DT)) + 2
	var shift := PackedFloat64Array(); shift.resize(n)
	for i in n:
		shift[i] = raw_finish_exact[i] - finish_time[i]

	var samples: Array = []
	for i in n:
		var rs: PackedFloat64Array = raw_samples[i]
		var row := PackedFloat32Array()
		row.resize(n_steps)
		for k in n_steps:
			var tk: float = float(k) * DT
			if tk >= finish_time[i]:
				row[k] = float(TRACK)
			else:
				var x: float = (tk - (finish_time[i] - CORR_WINDOW)) / CORR_WINDOW
				var delta: float
				if x <= 0.0:
					delta = 0.0
				elif x >= 1.0:
					delta = shift[i]
				else:
					delta = shift[i] * (x * x * (3.0 - 2.0 * x))
				var tau: float = tk + delta
				if tau <= 0.0:
					row[k] = float(rs[0])
				else:
					var exact: float = tau / DT
					var i0: int = int(floor(exact))
					if i0 >= rs.size() - 1:
						row[k] = float(rs[rs.size() - 1])
					else:
						var f: float = exact - float(i0)
						row[k] = float(rs[i0] + (rs[i0 + 1] - rs[i0]) * f)
		samples.append(row)

	# 이벤트 시각: 보정 구간 이전은 raw 타임라인 그대로 = 최종 타임라인.
	var events: Array = []
	for raw_ev in raw_events:
		var ev2: RaceEventData = raw_ev
		var ri2: int = ev2.racer_index
		var t0: float = float(ev2.time) + _corr_delta(float(ev2.time), ri2, finish_time, shift)
		var t1r: float = float(ev2.time) + float(ev2.duration)
		var t1: float = t1r + _corr_delta(t1r, ri2, finish_time, shift)
		ev2.time = float(t0)
		ev2.duration = float(max(0.0, t1 - t0))
		events.append(ev2)
	events.sort_custom(func(a: RaceEventData, b: RaceEventData) -> bool:
		if a.time != b.time:
			return a.time < b.time
		return a.racer_index < b.racer_index)

	var sim := RaceSimulation.new()
	sim.seed_value = seed_value
	sim.racers = racers
	var ft := PackedFloat32Array(); ft.resize(n)
	var rf := PackedFloat32Array(); rf.resize(n)
	var fs := PackedFloat32Array(); fs.resize(n)
	var ms := PackedFloat32Array(); ms.resize(n)
	for i in n:
		ft[i] = float(finish_time[i])
		rf[i] = float(raw_finish_exact[i])
		fs[i] = float(shift[i])
		ms[i] = float(max_speed_seen[i])
	sim.finish_times = ft
	sim.raw_finish = rf
	sim.finish_shift = fs
	sim.max_speed = ms
	var fo: Array = []
	fo.resize(n)
	for k in n:
		fo[k] = int(final_order[k])
	sim.finish_order = fo
	sim.last_finish_time = float(last_finish)
	sim.duration = float(duration)
	sim.events = events
	sim.samples = samples
	return sim
