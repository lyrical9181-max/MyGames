class_name RaceEngine
extends Node
## 레이스 재생 엔진 — RaceSimulation 을 실시간으로 재생하면서 시그널을 쏜다.
##
##   ultimate_triggered(racer, ev), penalty_triggered(racer, ev),
##   rank_changed(racer, old_rank, new_rank), racer_finished(racer, rank), race_complete(final_order)
##
## 컷신을 보여주고 싶을 때: ultimate_triggered 핸들러 안에서 set_paused(true) → 컷신 종료 후 set_paused(false).
## (정지 중에는 race_time 이 멈추고, 같은 프레임에 걸린 나머지 이벤트는 재개 후 순서대로 발화됩니다)

signal race_started
signal ultimate_triggered(racer: Dictionary, ev: RaceEventData)
signal penalty_triggered(racer: Dictionary, ev: RaceEventData)
signal rank_changed(racer: Dictionary, old_rank: int, new_rank: int)
signal racer_finished(racer: Dictionary, final_rank: int)
signal race_complete(final_order: Array)

const DEFAULT_SEED := 20261226

var use_fixed_seed: bool = false
var fixed_seed: int = DEFAULT_SEED
var playback_speed: float = 1.0

var simulation: RaceSimulation = null
var is_running: bool = false
var is_complete: bool = false
var is_paused: bool = false
var race_time: float = 0.0
var current_seed: int = 0

var _racers: Array = []
var _event_cursor: int = 0
var _rank_order: Array = []
var _rank_of: Array = []
var _prev_rank_of: Array = []
var _finished_fired: Array = []
var _final_order: Array = []


func _init() -> void:
	_racers = RacerCatalog.all()
	set_process(false)


func ensure_buffers() -> void:
	var n: int = RacerCatalog.count()
	if _rank_order.size() != n:
		_rank_order = []
		_rank_order.resize(n)
		_rank_of = []
		_rank_of.resize(n)
		_prev_rank_of = []
		_prev_rank_of.resize(n)
		_finished_fired = []
		_finished_fired.resize(n)
		_final_order = []
		_final_order.resize(n)


## 레이스 시작. seed_override >= 0 이면 그 시드, 아니면 fixed/랜덤 시드.
func begin_race(seed_override: int = -1) -> void:
	ensure_buffers()
	var n: int = _racers.size()
	var s: int
	if seed_override >= 0:
		s = seed_override
	elif use_fixed_seed:
		s = fixed_seed
	else:
		s = (randi() % 2147483646) + 1

	current_seed = s
	simulation = RaceSimulation.simulate(_racers, s)
	race_time = 0.0
	_event_cursor = 0
	is_running = true
	is_complete = false
	is_paused = false
	playback_speed = 1.0

	for i in n:
		_prev_rank_of[i] = 0
		_finished_fired[i] = false

	simulation.fill_ranks(0.0, _rank_order, _rank_of)
	for i in n:
		_prev_rank_of[i] = _rank_of[i]

	race_started.emit()


func set_paused(paused: bool) -> void:
	is_paused = paused


func stop_race() -> void:
	is_running = false
	is_paused = false


func get_rank_order() -> Array:
	if simulation == null:
		return []
	simulation.fill_ranks(race_time, _rank_order, _rank_of)
	return _rank_order.duplicate()


## 현재 순위(1등부터 racerIndex)를 buffer 에 채운다. 반환 = 채운 개수.
func fill_rank_order(buffer: Array) -> int:
	if simulation == null or buffer == null:
		return 0
	simulation.fill_ranks(race_time, _rank_order, _rank_of)
	var n: int = min(_rank_order.size(), buffer.size())
	for i in n:
		buffer[i] = _rank_order[i]
	return n


func get_rank_of(racer_index: int) -> int:
	if simulation == null:
		return racer_index + 1
	simulation.fill_ranks(race_time, _rank_order, _rank_of)
	return _rank_of[racer_index]


func position_of(racer_index: int) -> float:
	return simulation.position_at(racer_index, race_time) if simulation != null else 0.0


## 엔진 진행 (main.gd 가 매 프레임 호출)
func tick(dt: float) -> void:
	if not is_running or is_paused or simulation == null:
		return
	var n: int = simulation.racer_count()

	race_time += dt * playback_speed
	if race_time > simulation.duration:
		race_time = simulation.duration

	# ---- 1) 예약 이벤트 발화 ----
	var evs: Array = simulation.events
	while _event_cursor < evs.size() and evs[_event_cursor].time <= race_time:
		var ev: RaceEventData = evs[_event_cursor]
		_event_cursor += 1
		var rc: Dictionary = _racers[ev.racer_index]
		if ev.kind == RaceEventData.KIND_ULTIMATE:
			ultimate_triggered.emit(rc, ev)
		else:
			penalty_triggered.emit(rc, ev)
		if not is_running or is_paused:
			return   # 핸들러가 컷신을 위해 정지시킨 경우

	# ---- 2) 순위 변동 시그널 ----
	simulation.fill_ranks(race_time, _rank_order, _rank_of)
	for i in n:
		var r: int = _rank_of[i]
		if _prev_rank_of[i] != 0 and r != _prev_rank_of[i] and not _finished_fired[i]:
			rank_changed.emit(_racers[i], _prev_rank_of[i], r)
		_prev_rank_of[i] = r

	# ---- 3) 완주 시그널 ----
	for i in n:
		if not _finished_fired[i] and race_time >= simulation.finish_times[i]:
			_finished_fired[i] = true
			var rank: int = 1
			for k in n:
				if simulation.finish_order[k] == i:
					rank = k + 1
					break
			racer_finished.emit(_racers[i], rank)

	# ---- 4) 레이스 종료 ----
	if not is_complete and race_time >= simulation.duration - 0.0001:
		is_complete = true
		is_running = false
		for k in n:
			_final_order[k] = _racers[simulation.finish_order[k]]
		race_complete.emit(_final_order.duplicate())
