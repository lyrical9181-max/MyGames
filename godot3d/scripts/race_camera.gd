class_name RaceCamera
extends Camera3D
## 진짜 경마 TV 중계 카메라 — "한 화면에 전원이 다 나올 필요 없다. 선두 그룹만 크게."
##  1) 기본(LeadPack): 1~3위 선두 그룹만 큼직하게 담는 낮은 3/4 측면 추적 앵글.
##  2) 필살기 포커스(UltimateFocus): 컷신 직후 필살기 선수에게 빠르게 휩팬·줌 → 폭풍 가속 클로즈업.
##  3) 결승선 150m 전(PhotoFinish): 선두 1~2마리 포토피니시 앵글 + 슬로모션(0.45배속).
##  4) Intro: 출발 게이트 와이드 샷 / Result: 결승선 주변 천천히 회전.
## 슬로모션은 requested_time_scale() 을 main.gd 가 엔진 playback_speed 에 넣어 실행한다.

enum ShotMode { INTRO, LEAD_PACK, ULTIMATE_FOCUS, PHOTO_FINISH, RESULT }

# 선두 그룹 추적
var side_distance: float = 18.5
var cam_height: float = 4.8
var pack_back_offset: float = 4.5
var look_ahead: float = 9.0
var look_height: float =2.2
var fov_lead_pack: float = 31.0
var follow_smooth_time: float = 0.20

# 필살기 포커스
var focus_side_distance: float = 13.0
var focus_height: float = 3.4
var focus_back_offset: float = 1.5
var focus_look_ahead: float = 4.5
var fov_focus: float = 26.0
var focus_smooth_time: float = 0.11
var focus_min_seconds: float = 1.9
var focus_extra_seconds: float = 0.8

# 결승선 포토피니시
var photo_finish_distance: float = 150.0
var slow_motion_scale: float = 0.45
var photo_side_distance: float = 11.0
var photo_height: float = 2.9
var photo_back_offset: float = 5.5
var fov_photo: float = 29.0

# 인트로
var intro_pos_a := Vector3(-46.0, 21.0, -46.0)
var intro_pos_b := Vector3(-27.0, 9.5, -15.0)
var intro_look_a := Vector3(0.0, 5.0, 26.0)
var intro_look_b := Vector3(0.0, 4.2, 34.0)
var fov_intro: float = 44.0

var engine: RaceEngine = null
var racer_roots: Array = []

var mode: int = ShotMode.INTRO
var focus_racer: int = 0

var _cam_pos := Vector3(0, 12, -30)
var _cam_vel := Vector3.ZERO
var _look_at := Vector3(0, 4, 0)
var _look_vel := Vector3.ZERO
var _fov: float = 40.0
var _focus_until_race_time: float = 0.0
var _shake_amp: float = 0.0
var _shake_time: float = 0.0
var _shake_dur: float = 0.0
var _clock: float = 0.0
var _intro_start_clock: float = 0.0
var _result_clock: float = 0.0
var _result_angle: float = 0.6
var _photo_enter_clock: float = 0.0
var _snap_next: bool = false
var _rank_order: Array = []
var _rank_of: Array = []
var _noise := FastNoiseLite.new()


func setup(engine_ref: RaceEngine, roots: Array) -> void:
	engine = engine_ref
	racer_roots = roots
	var n: int = RacerCatalog.count()
	_rank_order.resize(n)
	_rank_of.resize(n)
	near = 0.3
	far = 2600.0
	current = true
	fov = _fov
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.05
	_noise.seed = 1337


func requested_time_scale() -> float:
	return slow_motion_scale if mode == ShotMode.PHOTO_FINISH else 1.0


func is_photo_finish() -> bool:
	return mode == ShotMode.PHOTO_FINISH


func reset_to_intro(snap: bool) -> void:
	mode = ShotMode.INTRO
	_intro_start_clock = _clock
	_shake_amp = 0.0
	_shake_time = 0.0
	if snap:
		_snap_next = true


func on_race_started() -> void:
	if mode == ShotMode.INTRO or mode == ShotMode.RESULT:
		mode = ShotMode.LEAD_PACK
	_snap_next = false


## 필살기 컷신 종료 직후 호출 — 해당 선수에게 빠르게 휩팬·줌인.
func focus_ultimate(racer_index: int, surge_duration: float) -> void:
	if engine == null or engine.simulation == null:
		return
	if mode == ShotMode.RESULT:
		return
	focus_racer = racer_index
	mode = ShotMode.ULTIMATE_FOCUS
	var hold: float = maxf(focus_min_seconds, surge_duration + focus_extra_seconds)
	_focus_until_race_time = engine.race_time + hold
	shake(0.10, 0.25)


func on_race_complete() -> void:
	mode = ShotMode.RESULT
	_result_clock = _clock
	_result_angle = 0.6


func shake(amplitude: float, duration: float) -> void:
	if amplitude >= _shake_amp or _shake_time <= 0.0:
		_shake_amp = amplitude
		_shake_dur = maxf(0.05, duration)
		_shake_time = _shake_dur


func _racer_x(racer_index: int) -> float:
	if racer_index >= 0 and racer_index < racer_roots.size() and racer_roots[racer_index] != null:
		return (racer_roots[racer_index] as Node3D).position.x
	return RacerCatalog.lane_x(racer_index)


func _smooth_damp(cur: float, target: float, vel: float, smooth_time: float, max_speed: float, dt: float) -> Array:
	dt = maxf(dt, 0.00001)
	smooth_time = maxf(0.0001, smooth_time)
	var omega: float = 2.0 / smooth_time
	var x: float = omega * dt
	var exp_f: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change: float = cur - target
	var max_change: float = max_speed * smooth_time
	change = clampf(change, -max_change, max_change)
	var temp: float = (vel + omega * change) * dt
	vel = (vel - omega * temp) * exp_f
	var output: float = target + (change + temp) * exp_f
	# 오버슈트 방지
	if (target - cur > 0.0) == (output > target):
		output = target
		vel = (output - target) / dt
	return [output, vel]


func _smooth_damp_vec(cur: Vector3, target: Vector3, vel: Vector3, smooth_time: float, max_speed: float, dt: float) -> Array:
	var rx: Array = _smooth_damp(cur.x, target.x, vel.x, smooth_time, max_speed, dt)
	var ry: Array = _smooth_damp(cur.y, target.y, vel.y, smooth_time, max_speed, dt)
	var rz: Array = _smooth_damp(cur.z, target.z, vel.z, smooth_time, max_speed, dt)
	return [Vector3(rx[0], ry[0], rz[0]), Vector3(rx[1], ry[1], rz[1])]


func _perlin(x: float, y: float) -> float:
	return _noise.get_noise_2d(x, y) * 0.5 + 0.5


## main.gd 가 매 프레임 호출 (udt = 실시간 delta)
func update_camera(udt: float) -> void:
	_clock += udt
	if engine == null or engine.simulation == null:
		_update_intro(udt)
		_apply_pose(udt)
		return

	var sim: RaceSimulation = engine.simulation
	var t: float = engine.race_time
	sim.fill_ranks(t, _rank_order, _rank_of)
	var leader: int = _rank_order[0]
	var leader_pos: float = sim.position_at(leader, t)
	var leader_remain: float = RaceSimulation.TRACK - leader_pos

	# 모드 전이
	if mode == ShotMode.INTRO and engine.is_running:
		mode = ShotMode.LEAD_PACK
	if mode == ShotMode.LEAD_PACK:
		if leader_remain <= photo_finish_distance:
			mode = ShotMode.PHOTO_FINISH
			_photo_enter_clock = _clock
			shake(0.06, 0.2)
	elif mode == ShotMode.ULTIMATE_FOCUS:
		if t >= _focus_until_race_time:
			mode = ShotMode.PHOTO_FINISH if leader_remain <= photo_finish_distance else ShotMode.LEAD_PACK
			if mode == ShotMode.PHOTO_FINISH:
				_photo_enter_clock = _clock
	if mode == ShotMode.PHOTO_FINISH and engine.is_complete:
		mode = ShotMode.RESULT
		_result_clock = _clock
		_result_angle = 0.6

	match mode:
		ShotMode.INTRO:
			_update_intro(udt)
		ShotMode.LEAD_PACK:
			_update_lead_pack(sim, t, udt)
		ShotMode.ULTIMATE_FOCUS:
			_update_ultimate_focus(sim, t, udt)
		ShotMode.PHOTO_FINISH:
			_update_photo_finish(sim, t, udt)
		ShotMode.RESULT:
			_update_result(sim, t, udt)

	_apply_pose(udt)


func _update_intro(udt: float) -> void:
	var period: float = 9.0
	var k: float = _ping_pong((_clock - _intro_start_clock) / period, 1.0)
	var e: float = k * k * (3.0 - 2.0 * k)
	var pos: Vector3 = intro_pos_a.lerp(intro_pos_b, e)
	var look: Vector3 = intro_look_a.lerp(intro_look_b, e)
	var damp: float = 0.0 if _snap_next else 0.35
	var r1: Array = _smooth_damp_vec(_cam_pos, pos, _cam_vel, damp if damp > 0.0 else 0.0001, 500.0, udt)
	_cam_pos = r1[0]
	_cam_vel = r1[1]
	var r2: Array = _smooth_damp_vec(_look_at, look, _look_vel, damp if damp > 0.0 else 0.0001, 500.0, udt)
	_look_at = r2[0]
	_look_vel = r2[1]
	_fov = lerpf(_fov, lerpf(fov_intro, fov_intro * 0.82, e), 1.0 - exp(-4.0 * udt))
	if _snap_next:
		_cam_pos = pos
		_look_at = look
		_cam_vel = Vector3.ZERO
		_look_vel = Vector3.ZERO


func _ping_pong(t: float, length: float) -> float:
	var v: float = fmod(absf(t), 2.0 * length)
	if v > length:
		v = 2.0 * length - v
	return v


func _update_lead_pack(sim: RaceSimulation, t: float, udt: float) -> void:
	var r0: int = _rank_order[0]
	var r1: int = _rank_order[1]
	var r2: int = _rank_order[2]
	var z0: float = sim.position_at(r0, t)
	var z1: float = sim.position_at(r1, t)
	var z2: float = sim.position_at(r2, t)
	# 1~3위 그룹 중심 (3위가 너무 멀면 가중치를 줄여 선두에 바짝 붙는다)
	var gap13: float = maxf(0.0, z0 - z2)
	var w2: float = clampf(1.0 - (gap13 - 18.0) / 40.0, 0.0, 1.0) * 0.33
	var group_z: float = z0 * (1.0 - 0.30 - w2) + z1 * 0.30 + z2 * w2
	var group_x: float = (_racer_x(r0) * 0.55 + _racer_x(r1) * 0.30 + _racer_x(r2) * 0.15)
	group_x = clampf(group_x, -14.0, 14.0)

	# 선두 속도에 비례한 살짝 앞선 응시 + 카메라 위치
	var lead_speed: float = 0.0
	if t > 0.15:
		lead_speed = (sim.position_at(r0, t) - sim.position_at(r0, t - 0.12)) / 0.12
	var surge: float = clampf((lead_speed - 55.0) / 80.0, 0.0, 1.0)

	var desired_pos := Vector3(
		group_x - (side_distance + surge * 4.0),
		cam_height + surge * 0.8,
		group_z - pack_back_offset - surge * 2.0)
	var desired_look := Vector3(group_x + 1.0, look_height, group_z + look_ahead + surge * 3.0)

	var r1v: Array = _smooth_damp_vec(_cam_pos, desired_pos, _cam_vel, follow_smooth_time, 400.0, udt)
	_cam_pos = r1v[0]
	_cam_vel = r1v[1]
	var r2v: Array = _smooth_damp_vec(_look_at, desired_look, _look_vel, follow_smooth_time * 0.85, 400.0, udt)
	_look_at = r2v[0]
	_look_vel = r2v[1]
	_fov = lerpf(_fov, fov_lead_pack, 1.0 - exp(-3.5 * udt))


func _update_ultimate_focus(sim: RaceSimulation, t: float, udt: float) -> void:
	var r: int = clampi(focus_racer, 0, RacerCatalog.count() - 1)
	var rx: float = _racer_x(r)
	var rz: float = sim.position_at(r, t)
	var desired_pos := Vector3(rx - focus_side_distance, focus_height, rz - focus_back_offset)
	var desired_look := Vector3(rx + 0.5, 2.0, rz + focus_look_ahead)
	var r1v: Array = _smooth_damp_vec(_cam_pos, desired_pos, _cam_vel, focus_smooth_time, 900.0, udt)
	_cam_pos = r1v[0]
	_cam_vel = r1v[1]
	var r2v: Array = _smooth_damp_vec(_look_at, desired_look, _look_vel, focus_smooth_time, 900.0, udt)
	_look_at = r2v[0]
	_look_vel = r2v[1]
	_fov = lerpf(_fov, fov_focus, 1.0 - exp(-9.0 * udt))


func _update_photo_finish(sim: RaceSimulation, t: float, udt: float) -> void:
	var r0: int = _rank_order[0]
	var r1: int = _rank_order[1]
	var z0: float = sim.position_at(r0, t)
	var z1: float = sim.position_at(r1, t)
	var mid_z: float = (z0 + z1) * 0.5
	var mid_x: float = (_racer_x(r0) + _racer_x(r1)) * 0.5
	mid_x = clampf(mid_x, -12.0, 12.0)

	# 결승선을 살짝 포함해서 응시
	var focus_z: float = minf(mid_z + 2.0, RaceSimulation.TRACK + 1.0)
	var desired_pos := Vector3(mid_x - photo_side_distance, photo_height, mid_z - photo_back_offset)
	var desired_look := Vector3(mid_x, 1.9, focus_z + 3.5)

	var r1v: Array = _smooth_damp_vec(_cam_pos, desired_pos, _cam_vel, 0.16, 500.0, udt)
	_cam_pos = r1v[0]
	_cam_vel = r1v[1]
	var r2v: Array = _smooth_damp_vec(_look_at, desired_look, _look_vel, 0.14, 500.0, udt)
	_look_at = r2v[0]
	_look_vel = r2v[1]
	_fov = lerpf(_fov, fov_photo, 1.0 - exp(-5.0 * udt))

	# 결승선 접근 중 미세한 긴장감 셰이크
	var remain: float = RaceSimulation.TRACK - z0
	if remain < 60.0:
		var amt: float = lerpf(0.02, 0.07, 1.0 - clampf(remain / 60.0, 0.0, 1.0))
		if _shake_amp < amt and _shake_time <= 0.0:
			_shake_amp = amt
			_shake_dur = 0.1
			_shake_time = 0.1


func _update_result(sim: RaceSimulation, t: float, udt: float) -> void:
	var elapsed: float = _clock - _result_clock
	_result_angle += udt * 0.22
	var winner: int = sim.finish_order[0]
	var wz: float = sim.position_at(winner, t)
	var wx: float = _racer_x(winner)
	var center := Vector3(wx * 0.6, 2.0, minf(wz, RaceSimulation.TRACK + 4.0) - 2.0)
	var radius: float = 22.0 + minf(elapsed * 0.6, 6.0)
	var desired_pos := Vector3(
		center.x - radius * cos(_result_angle),
		7.5 + sin(elapsed * 0.5) * 0.8,
		center.z - 12.0 - radius * sin(_result_angle) * 0.5)
	var desired_look: Vector3 = center + Vector3(0.0, 1.2, 4.0)
	var r1v: Array = _smooth_damp_vec(_cam_pos, desired_pos, _cam_vel, 0.5, 200.0, udt)
	_cam_pos = r1v[0]
	_cam_vel = r1v[1]
	var r2v: Array = _smooth_damp_vec(_look_at, desired_look, _look_vel, 0.4, 200.0, udt)
	_look_at = r2v[0]
	_look_vel = r2v[1]
	_fov = lerpf(_fov, 36.0, 1.0 - exp(-2.5 * udt))


func _apply_pose(udt: float) -> void:
	# 셰이크
	var shake_pos := Vector3.ZERO
	var shake_roll: float = 0.0
	if _shake_time > 0.0:
		_shake_time -= udt
		var k: float = clampf(_shake_time / maxf(0.01, _shake_dur), 0.0, 1.0)
		var tt: float = _clock * 46.0
		shake_pos = Vector3(_perlin(tt, 0.3) - 0.5, _perlin(0.7, tt) - 0.5, 0.0) * (2.0 * _shake_amp * k)
		shake_roll = (_perlin(tt, 9.1) - 0.5) * 2.2 * _shake_amp * k
	var pos: Vector3 = _cam_pos + shake_pos
	global_position = pos
	var dir: Vector3 = _look_at - pos
	if dir.length_squared() > 1e-6:
		look_at(pos + dir, Vector3.UP)
		if shake_roll != 0.0:
			rotate_object_local(Vector3.FORWARD, deg_to_rad(shake_roll))
	fov = _fov
	_snap_next = false
