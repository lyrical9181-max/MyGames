class_name RacerVisual
extends Node3D
## 주자 1명의 3D 연출 — v3.1: 실제 달리기 스프라이트 시트 애니메이션.
##   · 8프레임 러닝 사이클 스프라이트 시트(spritesheet_{id}.png, 3072x384, hframes=8)를
##     Sprite3D(카메라 빌보드)에 올려 실제 속도에 비례해 프레임을 재생 (정지 0fps, 질주 10~12fps, 폭주 24~30fps)
##   · 시트가 없으면 기존 누끼 PNG로 자동 폴백
##   · 바닥 그림자 + 폭주 잔상/스피드 스트릭 + 발밑 흙먼지
##   · 프레임 안에 이미 상하 바운스가 있어 갤럽 hop/roll/yaw/스쿼시는 줄이고 전진 피치 기울기(lean)만 유지
##   · 발밑 흙먼지 CPUParticles3D (필살기 폭주 시 3배 — ult 이미터 동시 가동!)
##   · 패널티 코믹 포즈: 다비 오줌(웅크림+부들부들+노란 웅덩이), 잠듦, 냠냠, 폼잡기, 뒤집힘, 제자리 점프, 산책, 코스이탈

enum State { IDLE, RUNNING, ULTIMATE, PENALTY, FINISHED }

const VISUAL_HEIGHT := 3.4          # 스프라이트 셀 1칸(384px)이 차지하는 월드 높이
const SHEET_FRAMES := 8              # 가로 프레임 수 (hframes)
const SHEET_CELL_PX := 384.0         # 시트 셀 한 칸의 픽셀 크기
const SHEET_FOOT_MARGIN := 16.0 / 384.0  # 셀 아래쪽 발 기준선 여백 비율
const BASE_STRIDE_HZ := 2.3
const HOP_AMPLITUDE := 0.11          # (v3.0: 0.30) 프레임 자체 바운스가 있어 줄임
const MAX_LEAN_DEGREES := 18.0
const LANE_SWAY_AMPLITUDE := 0.45
# 러닝 사이클 재생 속도 — speed_ratio(= 현재 속도 / BASE_PACE)에 비례
const RUN_FPS_PER_RATIO := 12.0
const RUN_FPS_MIN := 3.0
const RUN_FPS_MAX := 30.0

var racer_index: int = 0
var engine: RaceEngine = null
var track: TrackBuilder = null
var camera_node: Camera3D = null
var data: Dictionary = {}

var state: int = State.IDLE
var current_speed: float = 0.0
var speed_ratio: float = 0.0

var _pivot: Node3D = null
var _sprite: Sprite3D = null
var _ghost: Sprite3D = null
var _streak: MeshInstance3D = null
var _shadow: MeshInstance3D = null
var _puddle: MeshInstance3D = null
var _dust_normal: CPUParticles3D = null
var _dust_ult: CPUParticles3D = null

var _last_pos: float = 0.0
var _has_last: bool = false
var _phase: float = 0.0
var _lean: float = 0.0
var _sway_x: float = 0.0
var _time: float = 0.0
var _event_start_clock: float = 0.0
var _last_event_seen: RaceEventData = null
var _ult_fx_hold: float = 0.0
var _fx_ready: bool = false
var _has_sheet: bool = false
var _run_scale: float = 1.0
var _run_phase: float = 0.0     # 스프라이트 프레임 누적 위상
var _run_frame: int = 0
var _anim_fps: float = 0.0


func setup(index: int, engine_ref: RaceEngine, track_ref: TrackBuilder, cam: Camera3D) -> void:
	racer_index = index
	engine = engine_ref
	track = track_ref
	camera_node = cam
	data = RacerCatalog.by_index(index)
	name = "Racer_%d_%s" % [index + 1, str(data.id)]
	_fx_ready = false
	_ensure_visuals()
	reset_visual()


func _lane_x() -> float:
	if track != null:
		return RacerCatalog.lane_x(racer_index)
	return RacerCatalog.lane_x(racer_index)


func _load_cutout() -> Texture2D:
	var path: String = "res://assets/characters/%s_cutout.png" % str(data.character_art_key)
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		if tex != null:
			return tex
	return null


## v3.1 러닝 스프라이트 시트 (8프레임 가로 시트). 없으면 null.
func _load_sheet() -> Texture2D:
	var path: String = "res://assets/characters/spritesheet_%s.png" % str(data.character_art_key)
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		if tex != null and tex.get_height() > 0 and tex.get_width() >= tex.get_height() * SHEET_FRAMES:
			return tex
	return null


func _ensure_visuals() -> void:
	if _fx_ready:
		return
	if _pivot == null:
		_pivot = Node3D.new()
		_pivot.name = "Pivot"
		add_child(_pivot)

	var sheet: Texture2D = _load_sheet()
	_has_sheet = sheet != null
	_run_scale = float(data.run_scale) if data.has("run_scale") else 1.0
	var tex: Texture2D = sheet if _has_sheet else _load_cutout()
	var pixel: float = VISUAL_HEIGHT / 1024.0
	var hframes: int = 1
	var sprite_y: float = VISUAL_HEIGHT * 0.5
	if _has_sheet:
		hframes = SHEET_FRAMES
		pixel = (VISUAL_HEIGHT / SHEET_CELL_PX) * _run_scale
		# 셀 아래 발 기준선 여백만큼 내려서 발이 지면(y=0)에 닿게
		sprite_y = VISUAL_HEIGHT * 0.5 - VISUAL_HEIGHT * SHEET_FOOT_MARGIN * _run_scale
	elif tex != null and tex.get_height() > 0:
		pixel = VISUAL_HEIGHT / float(tex.get_height())
	var accent: Color = data.accent_color if data.has("accent_color") else Color(1, 0.85, 0.3)

	# 1) 캐릭터 빌보드 (카메라를 향하도록 매 프레임 수동 정렬 — 피벗의 기울기/바운스가 살아 있게)
	if _sprite == null:
		_sprite = Sprite3D.new()
		_sprite.name = "Billboard"
		_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_sprite.shaded = false
		_sprite.double_sided = false
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if _has_sheet else SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.alpha_scissor_threshold = 0.05
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pivot.add_child(_sprite)
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if _has_sheet else SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture = tex
	_sprite.hframes = hframes
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.pixel_size = pixel
	_sprite.position = Vector3(0.0, sprite_y, 0.0)
	_sprite.modulate = Color(1, 1, 1, 1)
	_sprite.visible = tex != null

	# 2) 고스트 잔상 (폭주 중 뒤에 남는 반투명 잔상) — 같은 시트의 현재 프레임을 반투명으로
	if _ghost == null:
		_ghost = Sprite3D.new()
		_ghost.name = "Ghost"
		_ghost.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_ghost.shaded = false
		_ghost.double_sided = false
		_ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		_ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pivot.add_child(_ghost)
	_ghost.texture = tex
	_ghost.hframes = hframes
	_ghost.vframes = 1
	_ghost.frame = 0
	_ghost.pixel_size = pixel
	_ghost.position = Vector3(0.0, sprite_y, -2.2)
	_ghost.modulate = Color(accent.r, accent.g, accent.b, 0.38)
	_ghost.visible = false

	# 3) 스피드 스트릭 (폭주 중 캐릭터 뒤를 감싸는 강조색 잔광)
	if _streak == null:
		_streak = MeshInstance3D.new()
		_streak.name = "SpeedStreak"
		var qm := QuadMesh.new()
		qm.size = Vector2(1.9, 3.8)
		_streak.mesh = qm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sm.billboard_keep_scale = true
		sm.albedo_color = Color(accent.r, accent.g, accent.b, 0.30)
		_streak.material_override = sm
		_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pivot.add_child(_streak)
	_streak.position = Vector3(0.0, VISUAL_HEIGHT * 0.52, -1.3)
	_streak.visible = false

	# 4) 바닥 그림자 블롭
	if _shadow == null:
		_shadow = MeshInstance3D.new()
		_shadow.name = "ShadowBlob"
		var sq := QuadMesh.new()
		sq.size = Vector2(2.6, 1.5)
		_shadow.mesh = sq
		var shm := StandardMaterial3D.new()
		shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shm.albedo_color = Color(0, 0, 0, 0.34)
		_shadow.material_override = shm
		_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shadow)
	_shadow.position = Vector3(0.0, 0.068, 0.0)
	_shadow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_shadow.scale = Vector3(_run_scale, _run_scale, 1.0)

	# 5) 다비 오줌 웅덩이 (pee 패널티 전용)
	if _puddle == null:
		_puddle = MeshInstance3D.new()
		_puddle.name = "Puddle"
		var pq := QuadMesh.new()
		pq.size = Vector2(1.0, 1.0)
		_puddle.mesh = pq
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.albedo_color = Color(1.0, 0.86, 0.18, 0.78)
		_puddle.material_override = pm
		_puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_puddle)
	_puddle.position = Vector3(0.5, 0.072, 0.6)
	_puddle.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_puddle.visible = false

	# 6) 흙먼지 파티클 (일반 + 폭주 3배용)
	if _dust_normal == null:
		_dust_normal = _make_dust_emitter(30, 2.4, 0.42, false)
		_dust_normal.name = "DustNormal"
		add_child(_dust_normal)
	if _dust_ult == null:
		_dust_ult = _make_dust_emitter(84, 4.2, 0.60, true)
		_dust_ult.name = "DustUltimate"
		add_child(_dust_ult)

	_fx_ready = true


func _make_dust_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 1)
	return m


func _make_dust_emitter(amount: int, speed: float, size: float, ult: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.55
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.32
	p.direction = Vector3(0.0, 0.35, -1.0)
	p.spread = 22.0
	p.gravity = Vector3(0.0, 1.8, 0.0)
	p.initial_velocity_min = speed * 0.55
	p.initial_velocity_max = speed * 1.15
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	p.speed_scale = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _make_dust_material()
	p.mesh = q
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.0)])
	p.color_ramp = ramp
	var base_col: Color = Color(0.72, 0.58, 0.40, 0.85)
	if data.has("accent_color"):
		var ac: Color = data.accent_color
		base_col = base_col.lerp(ac, 0.6 if ult else 0.22)
	p.color = base_col
	p.position = Vector3(0.0, 0.14, -0.7)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.fixed_fps = 30 if not ult else 60
	return p


func reset_visual() -> void:
	_has_last = false
	_last_pos = 0.0
	current_speed = 0.0
	speed_ratio = 0.0
	_phase = 0.0
	_run_phase = 0.0
	_run_frame = 0
	_anim_fps = 0.0
	_lean = 0.0
	_sway_x = 0.0
	_ult_fx_hold = 0.0
	_last_event_seen = null
	state = State.IDLE
	if _sprite != null:
		_sprite.frame = 0
	if _ghost != null:
		_ghost.frame = 0
	if _streak != null:
		_streak.visible = false
	if _ghost != null:
		_ghost.visible = false
	if _puddle != null:
		_puddle.visible = false
	if _dust_normal != null:
		_dust_normal.emitting = false
		_dust_normal.restart()
	if _dust_ult != null:
		_dust_ult.emitting = false
		_dust_ult.restart()
	position = Vector3(_lane_x(), 0.0, 0.0)
	rotation = Vector3.ZERO
	if _pivot != null:
		_pivot.position = Vector3.ZERO
		_pivot.rotation = Vector3.ZERO
		_pivot.scale = Vector3.ONE


## main.gd 가 매 프레임 호출 (delta = 실시간, 엔진 playback_speed 와 무관)
func update_visual(delta: float) -> void:
	if not _fx_ready:
		_ensure_visuals()
	_time += delta
	var dt: float = delta
	var time: float = _time

	if engine == null or engine.simulation == null:
		_anim_fps = 0.0
		_apply_sheet_frame()
		_apply_idle(dt, time)
		_face_camera()
		return

	var sim: RaceSimulation = engine.simulation
	var race_t: float = engine.race_time
	var pos: float = sim.position_at(racer_index, race_t)
	var paused: bool = engine.is_paused

	# ── 속도 계산 ─────────────────────────────────────────
	if not paused and _has_last and dt > 1e-5:
		var inst: float = (pos - _last_pos) / dt
		if inst < 0.0:
			inst = 0.0
		current_speed = lerpf(current_speed, inst, 1.0 - exp(-10.0 * dt))
	elif not paused and not _has_last:
		current_speed = 0.0
	_last_pos = pos
	_has_last = true
	speed_ratio = current_speed / RacerCatalog.BASE_PACE

	# ── 상태 판정 ─────────────────────────────────────────
	var finished: bool = race_t >= sim.finish_times[racer_index]
	var ev: RaceEventData = sim.active_event_at(racer_index, race_t)
	var new_state: int = State.RUNNING
	if (not engine.is_running) and (not engine.is_complete) and race_t <= 0.001:
		new_state = State.IDLE
	if finished:
		new_state = State.FINISHED
	elif ev != null:
		new_state = State.ULTIMATE if ev.kind == RaceEventData.KIND_ULTIMATE else State.PENALTY

	if ev != _last_event_seen:
		_last_event_seen = ev
		_event_start_clock = time
	state = new_state

	# ── 위치 (레인 앞뒤) ───────────────────────────────────
	var x: float = _lane_x() + sin(race_t * 1.25 + float(racer_index) * 1.7) * LANE_SWAY_AMPLITUDE
	var z: float = pos

	# ── 기본 질주 사이클 ───────────────────────────────────
	var speed_clamp: float = clampf(speed_ratio, 0.0, 2.2)
	var stepping: bool = (not paused) and (not finished) and (engine.is_running or race_t > 0.001)
	var stride_hz: float = BASE_STRIDE_HZ * (0.55 + 0.75 * minf(speed_clamp, 1.6))
	if new_state == State.ULTIMATE:
		stride_hz *= 1.45
		speed_clamp = clampf(speed_ratio + 0.6, 0.0, 2.6)
	if stepping:
		_phase += dt * stride_hz * TAU

	# ── 스프라이트 시트 재생 속도 (실제 속도 비례) ────────
	# 평상시 ~10~12fps, 필살기 폭주(2.8~4.0x) ~24~30fps, 거의 멈추면 0~3fps
	if new_state == State.IDLE or (new_state == State.PENALTY and speed_clamp < 0.04):
		_anim_fps = 0.0
	elif paused or not stepping:
		_anim_fps = 0.0
	elif new_state == State.FINISHED:
		_anim_fps = 6.0
	else:
		_anim_fps = clampf(RUN_FPS_PER_RATIO * speed_clamp, RUN_FPS_MIN if speed_clamp > 0.04 else 0.0, RUN_FPS_MAX)
	_run_phase += dt * _anim_fps

	var hop_amp: float = 0.04 + HOP_AMPLITUDE * minf(speed_clamp, 1.5)
	var hop: float = absf(sin(_phase)) * hop_amp
	var target_lean: float = -(lerpf(5.0, MAX_LEAN_DEGREES, clampf(speed_clamp / 1.4, 0.0, 1.0)) if stepping else 0.0)
	var roll: float = sin(_phase * 0.5) * (1.2 + 1.6 * minf(speed_clamp, 1.5))
	var yaw: float = sin(_phase * 0.5 + 0.9) * (2.0 + 1.6 * minf(speed_clamp, 1.5))
	var squash: float = 1.0 + 0.03 * sin(_phase * 2.0 + 0.6)
	var scale_mul: float = 1.0

	# ── 필살기 폭주 이펙트 ────────────────────────────────
	var is_ult: bool = new_state == State.ULTIMATE
	if is_ult:
		_ult_fx_hold = 0.55
	else:
		_ult_fx_hold = maxf(0.0, _ult_fx_hold - dt)
	var ult_fx: float = 1.0 if is_ult else clampf(_ult_fx_hold / 0.55, 0.0, 1.0) * 0.6

	if is_ult:
		target_lean = minf(target_lean - 9.0, -MAX_LEAN_DEGREES - 6.0)
		hop += absf(sin(_phase * 1.5)) * 0.10
		roll *= 1.3
		scale_mul = 1.06
	_lean = lerpf(_lean, target_lean, 1.0 - exp(-8.0 * dt))
	_sway_x = lerpf(_sway_x, 0.0, 1.0 - exp(-6.0 * dt))

	# ── 패널티 코믹 포즈 ─────────────────────────────────
	if new_state == State.PENALTY and ev != null:
		var pt: float = time - _event_start_clock
		var fx: String = ev.effect
		if fx == "pee":
			# 다비: 웅크리고 부들부들 + 노란 웅덩이가 조금씩 커진다
			_pivot.scale = Vector3(1.06, 0.80, 1.0)
			_lean = 2.0
			roll = sin(time * 42.0) * 2.2
			yaw = 0.0
			hop = 0.0
			_sway_x = sin(time * 37.0) * 0.05
			scale_mul = 1.0
			if _puddle != null:
				_puddle.visible = true
				var grow: float = clampf(pt / 1.2, 0.0, 1.0)
				_puddle.scale = Vector3(1.2 + 1.9 * grow, 0.8 + 1.1 * grow, 1.0)
		elif fx == "zzz":
			_lean = -2.0
			roll = sin(time * 1.6) * 9.0
			yaw = 0.0
			hop = 0.0
			squash = 1.0 + 0.02 * sin(time * 2.2)
		elif fx == "snack":
			_lean = -4.0
			roll = sin(time * 1.5) * 3.0
			hop = 0.0
			squash = 1.0 + 0.05 * sin(time * 16.0)
		elif fx == "pose":
			_lean = 9.0
			roll = sin(time * 2.4) * 4.0
			hop = absf(sin(time * 3.0)) * 0.06
			scale_mul = 1.07
			squash = 1.02
		elif fx == "flip":
			# 거북킹 뒤집힘: 180° 뒤집혀 다리 버둥
			roll = 180.0 + sin(time * 12.0) * 7.0
			_lean = 0.0
			yaw = 0.0
			hop = 0.0
			_sway_x = sin(time * 10.0) * 0.12
		elif fx == "jump":
			# 치즈팡 깜짝: 제자리 점프
			hop = absf(sin(time * 8.5)) * 0.85
			_lean = 0.0
			roll = sin(time * 30.0) * 2.0
			yaw = 0.0
			squash = 1.0 + 0.06 * sin(time * 17.0)
		elif fx == "stroll":
			_lean = -1.0
			roll = sin(time * 1.7) * 4.0
			hop = absf(sin(_phase * 0.6)) * 0.05
		elif fx == "offtrack":
			# 펭귄: 옆으로 슬라이딩 이탈했다가 돌아옴
			_sway_x = sin(clampf(pt / maxf(0.3, ev.duration), 0.0, 1.0) * PI) * 3.0
			roll = 10.0
			yaw = 26.0
			_lean = 0.0
			hop = absf(sin(_phase * 0.8)) * 0.08
		_phase += dt * 2.0    # 패널티 중에는 느린 보조 위상
	else:
		if _puddle != null and _puddle.visible:
			_puddle.visible = false
		var target_scale: Vector3 = Vector3(scale_mul * (2.0 - squash), scale_mul * squash, 1.0)
		_pivot.scale = _pivot.scale.lerp(target_scale, 1.0 - exp(-14.0 * dt))

	# ── 완주 후 ──────────────────────────────────────────
	if finished:
		var rank: int = 1
		for k in sim.finish_order.size():
			if sim.finish_order[k] == racer_index:
				rank = k + 1
				break
		var champion: bool = rank == 1
		var loser: bool = rank == sim.finish_order.size()
		_lean = 0.0
		if champion:
			hop = absf(sin(time * 5.5)) * 0.32
			roll = sin(time * 5.5) * 4.0
		elif loser:
			_lean = 12.0
			hop = 0.0
			roll = 0.0
			_pivot.scale = Vector3(1.04, 0.9, 1.0)
		else:
			hop = absf(sin(time * 2.2)) * 0.05
			roll = 0.0
		_sway_x = 0.0
	elif new_state == State.IDLE:
		# 출발 대기: 제자리 호흡 + 살짝 까딱
		hop = absf(sin(time * 2.2 + float(racer_index))) * 0.04
		_lean = 0.0
		roll = sin(time * 1.4 + float(racer_index)) * 1.5
		yaw = 0.0

	# ── 적용 ─────────────────────────────────────────────
	position = Vector3(x + _sway_x, 0.0, z)
	_pivot.position = Vector3(0.0, hop, 0.0)
	_pivot.rotation_degrees = Vector3(_lean, yaw, roll)

	_apply_sheet_frame()
	_update_fx(ult_fx, new_state, paused, stepping, speed_clamp)
	_face_camera()


func _update_fx(ult_fx: float, st: int, paused: bool, stepping: bool, speed_clamp: float) -> void:
	var fx_on: bool = ult_fx > 0.02
	if _streak != null:
		_streak.visible = fx_on
	if _ghost != null:
		_ghost.visible = fx_on
		if fx_on and data.has("accent_color"):
			var ac: Color = data.accent_color
			_ghost.modulate = Color(ac.r, ac.g, ac.b, 0.14 + 0.30 * ult_fx)

	if _dust_normal != null:
		var want_normal: bool = false
		if paused or not stepping:
			want_normal = (st == State.PENALTY and speed_clamp < 0.2)
		else:
			want_normal = true
		_dust_normal.emitting = want_normal
		_dust_normal.speed_scale = lerpf(0.6, 1.5, clampf(speed_clamp / 1.3, 0.0, 1.0))
	if _dust_ult != null:
		var want_ult: bool = (not paused) and stepping and fx_on
		_dust_ult.emitting = want_ult


func _apply_idle(dt: float, time: float) -> void:
	if _pivot == null:
		return
	var hop: float = absf(sin(time * 2.0 + float(racer_index))) * 0.03
	position = Vector3(_lane_x(), 0.0, 0.0)
	_pivot.position = Vector3(0.0, hop, 0.0)
	_pivot.rotation_degrees = Vector3(0.0, 0.0, sin(time * 1.4 + float(racer_index)) * 1.0)
	if _streak != null:
		_streak.visible = false
	if _ghost != null and _ghost.visible:
		_ghost.visible = false
	if _dust_normal != null:
		_dust_normal.emitting = false
	if _dust_ult != null:
		_dust_ult.emitting = false


## 현재 프레임 적용 — 셀 8장 중 달리는 위상(_run_phase)에 맞는 프레임
func _apply_sheet_frame() -> void:
	if not _has_sheet:
		return
	var f: int = int(_run_phase) % SHEET_FRAMES
	if f < 0:
		f += SHEET_FRAMES
	_run_frame = f
	if _sprite != null:
		_sprite.frame = f
	if _ghost != null:
		_ghost.frame = f


## 빌보드가 항상 카메라를 향하도록 (피벗의 기울기/바운스는 위치에만 반영)
## 시트는 오른쪽(+X)을 향한 옆모습이므로, 진행 방향(+Z)이 화면 오른쪽으로 보이는지
## (카메라 로컬 +X 축의 월드 Z 성분 > 0)에 따라 flip_h 를 맞춘다.
func _face_camera() -> void:
	if camera_node == null:
		return
	var cam_basis: Basis = camera_node.global_transform.basis.orthonormalized()
	var flip: bool = cam_basis.x.z < 0.0
	if _sprite != null and _sprite.visible:
		_sprite.flip_h = flip
		_sprite.global_transform = Transform3D(cam_basis, _sprite.global_position)
	if _ghost != null and _ghost.visible:
		_ghost.flip_h = flip
		_ghost.global_transform = Transform3D(cam_basis, _ghost.global_position)
