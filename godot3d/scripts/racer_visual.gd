class_name RacerVisual
extends Node3D
## 주자 1명의 3D 연출 — v4.0: 100% 무료(CC0) 진짜 3D 관절·애니메이션 `.glb` 모델.
##   · 2D 스프라이트/Sprite3D 완전 폐기 → `assets/models3d/{model_file}` (MeshInstance3D + Skeleton3D + AnimationPlayer)
##   · 모델 앞면(+Z) 확인 완료 → 진행 방향(+Z)과 일치 (추가 회전 없음)
##   · AABB 기준 정규화: 높이 `model_height`(1.8~2.4m), 발바닥 y=0 접지, 몸통 중심 x/z=0
##   · 실시간 AnimationPlayer 속도 연동:
##       평상시 질주  speed_scale = clamp(speed_ratio * 1.4, 0.7, 2.8)  (Gallop/Run/Move 루프)
##       필살기 폭주  speed_scale = 2.6~3.4 + 전진 기울기 + 흙먼지 3배 + 잔상(고스트 2겹)
##       패널티       Idle/WalkSlow/Eating/Death/Gallop_Jump 등 코믹 클립 + 포즈
##   · 시각적 개성: 머리 위 번호 배지(컬러 플레이트 + 숫자) · 목 스카프(accent) · 캐릭터 소품
##       (람쥐썬더=묠니르 망치, 카피바라떼=머리 위 귤, 치즈팡=치즈 모자, 거북킹=로켓 등껍질, 냥무라비=카타나)
##   · 바닥 그림자 + 폭주 스피드 스트릭 + 발밑 흙먼지 2중 이미터 + 다비 오줌 웅덩이

enum State { IDLE, RUNNING, ULTIMATE, PENALTY, FINISHED }

const MODEL_DIR := "res://assets/models3d/"
const DEFAULT_HEIGHT := 2.15      # 모델이 없거나 model_height 미지정 시 기본 키(m)
const BASE_STRIDE_HZ := 2.3
const HOP_AMPLITUDE := 0.05       # 3D 갤럽 클립 자체 바운스가 있어 보조 hop 은 작게
const MAX_LEAN_DEGREES := 16.0
const LANE_SWAY_AMPLITUDE := 0.45

# ── AnimationPlayer speed_scale 규칙 (브리프) ─────────────────────────
const RUN_SPEED_PER_RATIO := 1.4
const RUN_SPEED_MIN := 0.7
const RUN_SPEED_MAX := 2.8
const ULT_SPEED_MIN := 2.6
const ULT_SPEED_MAX := 3.4

var racer_index: int = 0
var engine: RaceEngine = null
var track: TrackBuilder = null
var camera_node: Camera3D = null
var data: Dictionary = {}

var state: int = State.IDLE
var current_speed: float = 0.0
var speed_ratio: float = 0.0

# ── v4.0 3D 모델 상태 (테스트/검증용으로 공개) ─────────────────────────
var has_3d_model: bool = false
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim: AnimationPlayer = null
var _clips: Dictionary = {}          # 논리 이름(run/idle/walk/...) → 실제 AnimationPlayer 클립명
var _current_clip: String = ""
var _anim_speed: float = 1.0
var _model_height: float = DEFAULT_HEIGHT
var _norm_scale: float = 1.0
var _model_aabb: AABB = AABB()        # 정규화 후 (racer root 로컬) AABB — min_y ≈ 0
var _model_size: Vector3 = Vector3(1.6, 2.15, 2.4)

var _pivot: Node3D = null
var _model_holder: Node3D = null      # _pivot 아래에서 모델 정규화(scale/offset)를 담는 노드
var _streak: MeshInstance3D = null
var _shadow: MeshInstance3D = null
var _puddle: MeshInstance3D = null
var _dust_normal: CPUParticles3D = null
var _dust_ult: CPUParticles3D = null
var _ult_spark: CPUParticles3D = null
var _badge: Node3D = null
var _badge_plate: MeshInstance3D = null
var _badge_label: Label3D = null
var _props: Array = []               # {node, bone, offset, base_rot}
var _ghosts: Array = []              # {node, anim, lag, dist}
var _ghosts_ready: bool = false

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
# ── v4.0 인게임 3D 필살기 액션 상태 ───────────────────────────────────
var _ult_effect: String = ""
var _action_t: float = 0.0
var _act_y: float = 0.0
var _act_pitch: float = 0.0
var _act_roll_x: float = 0.0
var _act_scale: Vector3 = Vector3.ONE
var _spin_total: float = 0.0
var _spinning: bool = false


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
	return RacerCatalog.lane_x(racer_index)


func _accent() -> Color:
	return data.accent_color if data.has("accent_color") else Color(1, 0.85, 0.3)


func _body_color() -> Color:
	return data.color if data.has("color") else Color(0.9, 0.3, 0.3)


# ══════════════════════════════════════════════════════════════════════
#  모델 로드 · 정규화 · 클립 해석
# ══════════════════════════════════════════════════════════════════════

func _model_path() -> String:
	var f: String = str(data.get("model_file", str(data.get("character_art_key", str(data.id))) + ".glb"))
	return MODEL_DIR + f


func _load_model_scene() -> PackedScene:
	var path: String = _model_path()
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is PackedScene:
			return res as PackedScene
	return null


## 후보 목록에서 실제 클립명을 찾는다. 정확 일치(접미사 | 포함) > 부분 포함 순.
func _resolve_clip(candidates: Array) -> String:
	if _anim == null:
		return ""
	var list: PackedStringArray = _anim.get_animation_list()
	for cand in candidates:
		var c: String = str(cand).to_lower()
		for nm in list:
			var low: String = nm.to_lower()
			var tail: String = low.get_slice("|", low.get_slice_count("|") - 1)
			if low == c or tail == c:
				return nm
	for cand in candidates:
		var c2: String = str(cand).to_lower()
		for nm in list:
			if nm.to_lower().find(c2) >= 0:
				return nm
	return ""


func _set_clip_loop(clip: String, loop: bool) -> void:
	if _anim == null or clip == "":
		return
	if not _anim.has_animation(clip):
		return
	var a: Animation = _anim.get_animation(clip)
	if a == null:
		return
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE


func _resolve_all_clips() -> void:
	_clips.clear()
	_clips["run"] = _resolve_clip(data.get("run_clips", ["Gallop", "Run", "Move", "Walk"]))
	_clips["idle"] = _resolve_clip(["Idle"])
	_clips["idle2"] = _resolve_clip(["Idle_2"])
	_clips["headlow"] = _resolve_clip(["Idle_2_HeadLow", "Idle_Headlow", "Idle_2", "Idle"])
	_clips["walk"] = _resolve_clip(["Walk"])
	_clips["walkslow"] = _resolve_clip(["WalkSlow", "Walk"])
	_clips["jump"] = _resolve_clip(["Gallop_Jump", "Jump_ToIdle", "Jump_toIdle", "Jump"])
	_clips["eat"] = _resolve_clip(["Eating", "WalkSlow"])
	_clips["death"] = _resolve_clip(["Death"])
	_clips["attack"] = _resolve_clip(["Attack_Headbutt", "Attack"])
	# 루프 클립
	for k in ["run", "idle", "idle2", "headlow", "walk", "walkslow", "eat"]:
		_set_clip_loop(str(_clips.get(k, "")), true)
	for k in ["jump", "death", "attack"]:
		_set_clip_loop(str(_clips.get(k, "")), false)
	# idle2 가 없으면 idle 로 대체
	if str(_clips.get("idle2", "")) == "":
		_clips["idle2"] = str(_clips.get("idle", ""))
	if str(_clips.get("headlow", "")) == "":
		_clips["headlow"] = str(_clips.get("idle", ""))
	if str(_clips.get("walkslow", "")) == "":
		_clips["walkslow"] = str(_clips.get("walk", ""))
	if str(_clips.get("walk", "")) == "":
		_clips["walk"] = str(_clips.get("walkslow", ""))
	if str(_clips.get("eat", "")) == "":
		_clips["eat"] = str(_clips.get("headlow", ""))
	if str(_clips.get("jump", "")) == "":
		_clips["jump"] = str(_clips.get("run", ""))
	if str(_clips.get("death", "")) == "":
		_clips["death"] = str(_clips.get("headlow", ""))
	if str(_clips.get("attack", "")) == "":
		_clips["attack"] = str(_clips.get("run", ""))
	if str(_clips.get("run", "")) == "":
		_clips["run"] = str(_clips.get("walk", _resolve_clip(["Walk"])))


## 모델 전체(스킨드 메시 + 비스킨드 메시)의 model_holder 로컬 AABB.
## ※ Stag_Horns 처럼 뼈에 붙은 비스킨드 메시는 스켈레톤 포즈가 갱신된 뒤에야 위치가 맞는다.
func _compute_model_aabb(root: Node3D) -> AABB:
	var skel: Skeleton3D = null
	for sk in root.find_children("*", "Skeleton3D", true, false):
		var s3: Skeleton3D = sk as Skeleton3D
		if s3 != null:
			skel = s3
			s3.force_update_all_bone_transforms()
	var inv: Transform3D = root.global_transform.affine_inverse()
	var merged := AABB()
	var first: bool = true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var xf: Transform3D
		var par: Node = m.get_parent()
		if par is BoneAttachment3D and skel != null:
			# 뼈에 붙은 메시(예: Stag_Horns)는 BoneAttachment3D 가 아직 처리되기 전이면
			# global_transform 이 낡아서 본 포즈로 직접 계산한다
			var ba: BoneAttachment3D = par as BoneAttachment3D
			var bi: int = ba.bone_idx
			if bi < 0 and ba.bone_name != "":
				bi = skel.find_bone(ba.bone_name)
			if bi >= 0:
				xf = inv * (skel.global_transform * skel.get_bone_global_pose(bi) * m.transform)
			else:
				xf = inv * m.global_transform
		else:
			xf = inv * m.global_transform
		var a: AABB = xf * m.get_aabb()
		if first:
			merged = a
			first = false
		else:
			merged = merged.merge(a)
	return merged


## world(정규화 전) AABB → 발바닥 y=0, 중심 x/z=0, 높이 model_height 로 정규화
func _normalize_model(raw_aabb: AABB) -> void:
	_model_height = float(data.get("model_height", DEFAULT_HEIGHT))
	var raw_size: Vector3 = raw_aabb.size
	if raw_size.y <= 0.0001:
		raw_size.y = 1.0
	var s: float = _model_height / raw_size.y
	_norm_scale = s
	var cx: float = raw_aabb.position.x + raw_size.x * 0.5
	var cz: float = raw_aabb.position.z + raw_size.z * 0.5
	var holder := _model_holder
	holder.scale = Vector3.ONE * s
	holder.position = Vector3(-cx * s, -raw_aabb.position.y * s, -cz * s)
	_model_size = Vector3(raw_size.x * s, _model_height, raw_size.z * s)
	_model_aabb = AABB(Vector3(-_model_size.x * 0.5, 0.0, -_model_size.z * 0.5), _model_size)


func _ensure_visuals() -> void:
	if _fx_ready:
		return
	if _pivot == null:
		_pivot = Node3D.new()
		_pivot.name = "Pivot"
		add_child(_pivot)
	if _model_holder == null:
		_model_holder = Node3D.new()
		_model_holder.name = "ModelHolder"
		_pivot.add_child(_model_holder)

	var accent: Color = _accent()
	var body_col: Color = _body_color()

	# ── 1) 진짜 3D GLB 모델 ────────────────────────────────────────────
	has_3d_model = false
	if _model_root == null:
		var ps: PackedScene = _load_model_scene()
		if ps != null:
			var inst: Node = ps.instantiate()
			if inst is Node3D:
				_model_root = inst as Node3D
				_model_root.name = "Model"
				_model_holder.add_child(_model_root)
	var raw_aabb := AABB()
	if _model_root != null:
		raw_aabb = _compute_model_aabb(_model_root)
		has_3d_model = raw_aabb.size.y > 0.0001
	if has_3d_model:
		_normalize_model(raw_aabb)
		# 스켈레톤 · 애니메이션 플레이어
		var sks := _model_root.find_children("*", "Skeleton3D", true, false)
		if sks.size() > 0:
			_skeleton = sks[0] as Skeleton3D
		var aps := _model_root.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			_anim = aps[0] as AnimationPlayer
		if _anim != null:
			_resolve_all_clips()
		for mi in _model_root.find_children("*", "MeshInstance3D", true, false):
			var mm: MeshInstance3D = mi as MeshInstance3D
			if mm != null:
				mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		# 모델을 못 읽은 경우의 최소 폴백(정지 박스) — 현재 8종 전부 모델 보유
		_model_height = float(data.get("model_height", DEFAULT_HEIGHT))
		_model_size = Vector3(1.2, _model_height, 2.0)
		_model_aabb = AABB(Vector3(-0.6, 0, -1.0), _model_size)
		var box := MeshInstance3D.new()
		box.name = "FallbackBox"
		var bm := BoxMesh.new()
		bm.size = _model_size
		box.mesh = bm
		box.position = Vector3(0, _model_height * 0.5, 0)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = body_col
		box.material_override = bmat
		_model_holder.add_child(box)

	# ── 2) 스피드 스트릭 (폭주 잔광) ────────────────────────────────────
	if _streak == null:
		_streak = MeshInstance3D.new()
		_streak.name = "SpeedStreak"
		var qm := QuadMesh.new()
		qm.size = Vector2(2.4, _model_height * 1.5)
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
		add_child(_streak)
	_streak.position = Vector3(0.0, _model_height * 0.52, -_model_size.z * 0.30)
	_streak.visible = false

	# ── 3) 바닥 그림자 블롭 (모델 발자국 크기에 맞춤) ──────────────────
	if _shadow == null:
		_shadow = MeshInstance3D.new()
		_shadow.name = "ShadowBlob"
		var sq := QuadMesh.new()
		sq.size = Vector2(maxf(1.6, _model_size.x * 1.5), maxf(1.8, _model_size.z * 1.0))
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

	# ── 4) 다비 오줌 웅덩이 (pee 패널티 전용) ──────────────────────────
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
	_puddle.position = Vector3(0.45, 0.072, _model_size.z * 0.22)
	_puddle.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_puddle.visible = false

	# ── 5) 흙먼지 파티클 (일반 + 폭주 3배용) ───────────────────────────
	if _dust_normal == null:
		_dust_normal = _make_dust_emitter(30, 2.4, 0.42, false)
		_dust_normal.name = "DustNormal"
		add_child(_dust_normal)
	if _dust_ult == null:
		_dust_ult = _make_dust_emitter(84, 4.2, 0.60, true)
		_dust_ult.name = "DustUltimate"
		add_child(_dust_ult)
	var dust_z: float = -_model_size.z * 0.30
	_dust_normal.position = Vector3(0.0, 0.14, dust_z)
	_dust_ult.position = Vector3(0.0, 0.14, dust_z)

	# ── 5-b) 필살기 컨셉별 컬러 스파크/불꽃 이미터 ────────────────────
	if _ult_spark == null:
		_ult_spark = _make_ult_spark(str(data.get("ultimate_effect", "")))
		_ult_spark.name = "UltSpark"
		add_child(_ult_spark)

	# ── 6) 머리 위 번호 배지 + 목 스카프 + 캐릭터 소품 ─────────────────
	_build_badge()
	_build_props()

	_fx_ready = true


## 필살기 컨셉별 컬러 스파크/불꽃 이미터 (폭주 구간 내내 발사)
func _make_ult_spark(effect: String) -> CPUParticles3D:
	var col: Color = _accent()
	var amount: int = 48
	var life: float = 0.40
	var spd: float = 5.0
	var sz: float = 0.30
	var spread: float = 30.0
	var grav: Vector3 = Vector3(0.0, 1.2, 0.0)
	var pos: Vector3 = Vector3(0.0, 0.4, -_model_size.z * 0.30)
	var dir: Vector3 = Vector3(0.0, 0.35, -1.0)
	match effect:
		"fly":
			col = Color(0.82, 0.94, 1.0, 0.95)
			amount = 44; life = 0.42; spd = 4.5; sz = 0.30; spread = 30.0
			grav = Vector3(0.0, 0.4, 0.0); pos = Vector3(0.0, 0.15, -_model_size.z * 0.25)
			dir = Vector3(0.0, 0.25, -1.0)
		"roll":
			col = Color(0.98, 0.80, 0.25, 0.9)
			amount = 40; life = 0.38; spd = 4.0; sz = 0.36; spread = 40.0
			grav = Vector3(0.0, 1.6, 0.0); pos = Vector3(0.0, 0.5, -0.4)
			dir = Vector3(0.0, 0.5, -1.0)
		"issen":
			col = Color(1.0, 0.93, 0.58, 1.0)
			amount = 76; life = 0.42; spd = 7.0; sz = 0.34; spread = 14.0
			grav = Vector3(0.0, 0.3, 0.0); pos = Vector3(0.0, 0.9, -_model_size.z * 0.25)
			dir = Vector3(0.0, 0.10, -1.0)
		"rocket":
			col = Color(1.0, 0.48, 0.10, 0.95)
			amount = 96; life = 0.50; spd = 7.5; sz = 0.46; spread = 18.0
			grav = Vector3(0.0, 1.4, 0.0); pos = Vector3(0.0, 1.55, -_model_size.z * 0.32)
			dir = Vector3(0.0, 0.20, -1.0)
		"thunder":
			col = Color(1.0, 0.88, 0.30, 0.95)
			amount = 64; life = 0.40; spd = 5.5; sz = 0.30; spread = 38.0
			grav = Vector3(0.0, 0.9, 0.0); pos = Vector3(0.0, 1.2, -0.4)
			dir = Vector3(0.0, 0.6, -1.0)
		"udada":
			col = Color(1.0, 0.62, 0.15, 0.95)
			amount = 56; life = 0.36; spd = 5.2; sz = 0.32; spread = 36.0
			grav = Vector3(0.0, 1.0, 0.0); pos = Vector3(0.0, 0.5, -_model_size.z * 0.28)
			dir = Vector3(0.0, 0.35, -1.0)
		"citrus":
			col = Color(1.0, 0.66, 0.18, 0.95)
			amount = 56; life = 0.36; spd = 5.2; sz = 0.32; spread = 36.0
			grav = Vector3(0.0, 1.2, 0.0); pos = Vector3(0.0, 0.5, -_model_size.z * 0.28)
			dir = Vector3(0.0, 0.40, -1.0)
		"slide":
			col = Color(0.74, 0.92, 1.0, 0.95)
			amount = 76; life = 0.45; spd = 5.5; sz = 0.34; spread = 34.0
			grav = Vector3(0.0, 2.4, 0.0); pos = Vector3(0.0, 0.12, -0.25)
			dir = Vector3(0.0, 0.55, -1.0)
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = dir
	p.spread = spread
	p.gravity = grav
	p.initial_velocity_min = spd * 0.6
	p.initial_velocity_max = spd * 1.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.speed_scale = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	q.material = _make_dust_material()
	p.mesh = q
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.70), Color(1, 1, 1, 0.0)])
	p.color_ramp = ramp
	p.color = col
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.fixed_fps = 60
	return p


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
	var ac: Color = _accent()
	base_col = base_col.lerp(ac, 0.6 if ult else 0.22)
	p.color = base_col
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.fixed_fps = 30 if not ult else 60
	return p


# ══════════════════════════════════════════════════════════════════════
#  머리 위 번호 배지 · 스카프 · 소품
# ══════════════════════════════════════════════════════════════════════

func _unshaded_billboard(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = color
	m.no_depth_test = true
	m.disable_receive_shadows = true
	m.render_priority = 4
	return m


func _build_badge() -> void:
	if _badge != null:
		return
	_badge = Node3D.new()
	_badge.name = "NumberBadge"
	_badge.position = Vector3(0.0, _model_height + 0.62, 0.0)
	add_child(_badge)

	# 바깥 테두리(어두운 판) + 안쪽 색판(캐릭터 대표색)
	var outer := MeshInstance3D.new()
	outer.name = "PlateBorder"
	var oq := QuadMesh.new()
	oq.size = Vector2(1.16, 0.72)
	outer.mesh = oq
	outer.material_override = _unshaded_billboard(Color(0.06, 0.06, 0.10, 0.92))
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_badge.add_child(outer)

	_badge_plate = MeshInstance3D.new()
	_badge_plate.name = "Plate"
	var pq := QuadMesh.new()
	pq.size = Vector2(1.04, 0.60)
	_badge_plate.mesh = pq
	var bc: Color = _body_color()
	_badge_plate.material_override = _unshaded_billboard(Color(bc.r, bc.g, bc.b, 0.96))
	_badge_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_badge.add_child(_badge_plate)

	_badge_label = Label3D.new()
	_badge_label.name = "Number"
	_badge_label.text = str(int(data.number))
	_badge_label.font_size = 128
	_badge_label.pixel_size = 0.0040
	_badge_label.outline_size = 20
	_badge_label.outline_modulate = Color(0.05, 0.05, 0.08, 1.0)
	_badge_label.modulate = Color(1, 1, 1, 1)
	_badge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge_label.no_depth_test = true
	_badge_label.fixed_size = false
	_badge_label.render_priority = 6
	_badge_label.position = Vector3(0.0, 0.0, 0.02)
	_badge.add_child(_badge_label)


func _lit_mat(c: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _prop_mesh(mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _add_prop(node: Node3D, bone_candidates: Array, offset: Vector3, rot_deg: Vector3 = Vector3.ZERO, fixed_pos: Vector3 = Vector3.ZERO) -> void:
	add_child(node)
	var b: int = -1
	for c in bone_candidates:
		if _skeleton != null:
			var idx: int = _skeleton.find_bone(str(c))
			if idx >= 0:
				b = idx
				break
	_props.append({"node": node, "bone": b, "offset": offset, "base_rot": Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)), "fixed": fixed_pos})


## 목 스카프(토러스)를 만든다 — 반지름은 모델 키에 비례
func _make_scarf(radius_ratio: float, color: Color) -> Node3D:
	var n := Node3D.new()
	n.name = "Scarf"
	var r: float = _model_height * radius_ratio
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.62
	tm.outer_radius = r
	tm.rings = 24
	tm.ring_segments = 10
	var mat := _lit_mat(color, 0.75)
	n.add_child(_prop_mesh(tm, mat, Vector3.ZERO, Vector3.ZERO, "ScarfRing"))
	# 살짝 흔들리는 스카프 자락 (뒤쪽 -Z)
	var tail := BoxMesh.new()
	tail.size = Vector3(r * 0.55, r * 0.25, r * 1.15)
	n.add_child(_prop_mesh(tail, mat, Vector3(0, -r * 0.10, -r * 1.2), Vector3(-18, 0, 0), "ScarfTail"))
	return n


func _build_props() -> void:
	if _props.size() > 0 or _badge == null:
		return
	if _model_holder == null:
		return
	var accent: Color = _accent()
	var id: String = str(data.id)

	# ── 모두 공통: 목 스카프 (accent 색) ──────────────────────────────
	var scarf: Node3D = _make_scarf(0.15, accent)
	match id:
		"dabi":
			# 시바견: 목 스카프(밝은 tan)
			_add_prop(scarf, ["Neck3", "Neck2", "Neck1"], Vector3(0, 0.0, 0.05))
		"nyangmurabi":
			# 사무라이 늑대: 빨간 스카프 + 등 뒤 카타나
			scarf = _make_scarf(0.15, Color(0.86, 0.12, 0.12))
			_add_prop(scarf, ["Neck3", "Neck2", "Neck1"], Vector3(0, 0.0, 0.05))
			var katana := Node3D.new()
			katana.name = "Katana"
			var steel := _lit_mat(Color(0.82, 0.86, 0.92), 0.25, 0.85)
			var dark := _lit_mat(Color(0.12, 0.10, 0.12), 0.6)
			var gold := _lit_mat(Color(0.95, 0.78, 0.25), 0.35, 0.7)
			var blade := BoxMesh.new()
			blade.size = Vector3(0.035, 1.15, 0.075)
			katana.add_child(_prop_mesh(blade, steel, Vector3(0, 0.45, 0), Vector3.ZERO, "Blade"))
			var guard := BoxMesh.new()
			guard.size = Vector3(0.20, 0.035, 0.14)
			katana.add_child(_prop_mesh(guard, gold, Vector3(0, -0.14, 0), Vector3.ZERO, "Guard"))
			var grip := CylinderMesh.new()
			grip.top_radius = 0.032
			grip.bottom_radius = 0.032
			grip.height = 0.42
			katana.add_child(_prop_mesh(grip, dark, Vector3(0, -0.36, 0), Vector3.ZERO, "Grip"))
			_add_prop(katana, ["Torso3", "Torso2", "Torso"], Vector3(-0.20, 0.42, -0.28), Vector3(-38, 0, -28))
		"sittungba":
			# 먹보 돼지: 노란 턱받이 + 스카프
			scarf = _make_scarf(0.17, Color(0.98, 0.78, 0.10))
			_add_prop(scarf, ["Neck", "Shoulders"], Vector3(0, 0.0, 0.0))
			var bib := Node3D.new()
			bib.name = "Bib"
			var bm := BoxMesh.new()
			bm.size = Vector3(0.52, 0.45, 0.06)
			bib.add_child(_prop_mesh(bm, _lit_mat(Color(0.99, 0.90, 0.35), 0.8), Vector3.ZERO, Vector3.ZERO, "BibCloth"))
			_add_prop(bib, ["Shoulders", "Neck", "Body"], Vector3(0, -0.10, 0.52))
		"ramjwi":
			# 천둥 망치: 묠니르 해머 + 파란 스카프
			scarf = _make_scarf(0.14, Color(0.25, 0.42, 0.95))
			_add_prop(scarf, ["Neck3", "Neck2", "Neck1"], Vector3(0, 0.0, 0.05))
			var hammer := Node3D.new()
			hammer.name = "Mjolnir"
			var wood := _lit_mat(Color(0.35, 0.22, 0.12), 0.85)
			var iron := _lit_mat(Color(0.55, 0.60, 0.70), 0.35, 0.8)
			var gold2 := _lit_mat(Color(0.98, 0.82, 0.30), 0.4, 0.6)
			var handle := CylinderMesh.new()
			handle.top_radius = 0.05
			handle.bottom_radius = 0.06
			handle.height = 0.95
			hammer.add_child(_prop_mesh(handle, wood, Vector3(0, 0.0, 0), Vector3.ZERO, "Handle"))
			var head := BoxMesh.new()
			head.size = Vector3(0.30, 0.52, 0.52)
			hammer.add_child(_prop_mesh(head, iron, Vector3(0, 0.58, 0), Vector3.ZERO, "HammerHead"))
			var band := BoxMesh.new()
			band.size = Vector3(0.33, 0.10, 0.55)
			hammer.add_child(_prop_mesh(band, gold2, Vector3(0, 0.58, 0), Vector3.ZERO, "HammerBand"))
			_add_prop(hammer, ["Torso3", "Torso2", "Torso"], Vector3(0.44, 0.50, -0.10), Vector3(0, 0, -22))
		"geobukking":
			# 거북킹: 초록 등껍질 돔 + 로켓 노즐
			scarf = _make_scarf(0.15, Color(0.16, 0.62, 0.52))
			_add_prop(scarf, ["Neck3", "Neck2", "Neck1"], Vector3(0, 0.0, 0.05))
			var shell := Node3D.new()
			shell.name = "RocketShell"
			var dome := SphereMesh.new()
			dome.radius = 0.60
			dome.height = 0.62
			dome.radial_segments = 18
			dome.rings = 8
			var shell_mat := _lit_mat(Color(0.13, 0.55, 0.28), 0.7)
			shell.add_child(_prop_mesh(dome, shell_mat, Vector3(0, 0.0, 0), Vector3.ZERO, "ShellDome"))
			var rim := TorusMesh.new()
			rim.inner_radius = 0.52
			rim.outer_radius = 0.64
			rim.rings = 18
			rim.ring_segments = 8
			shell.add_child(_prop_mesh(rim, _lit_mat(Color(0.86, 0.72, 0.28), 0.6), Vector3(0, -0.10, 0), Vector3.ZERO, "ShellRim"))
			var nozzle := CylinderMesh.new()
			nozzle.top_radius = 0.14
			nozzle.bottom_radius = 0.20
			nozzle.height = 0.26
			shell.add_child(_prop_mesh(nozzle, _lit_mat(Color(0.35, 0.36, 0.40), 0.4, 0.7), Vector3(0, -0.16, -0.52), Vector3(70, 0, 0), "RocketNozzle"))
			_add_prop(shell, ["Torso2", "Torso3", "Back"], Vector3(0, 0.22, -0.10))
		"cheezepang":
			# 치즈 고양이: 머리 위 치즈 조각 모자 + 주황 스카프
			scarf = _make_scarf(0.14, Color(0.98, 0.55, 0.08))
			_add_prop(scarf, ["Neck3", "Neck2", "Neck1"], Vector3(0, 0.0, 0.05))
			var hat := Node3D.new()
			hat.name = "CheeseHat"
			var wedge := PrismMesh.new()
			wedge.size = Vector3(0.34, 0.24, 0.30)
			hat.add_child(_prop_mesh(wedge, _lit_mat(Color(1.0, 0.82, 0.20), 0.6), Vector3(0, 0.06, 0), Vector3(0, 25, 0), "CheeseWedge"))
			var hole1 := SphereMesh.new()
			hole1.radius = 0.035
			hole1.height = 0.07
			hat.add_child(_prop_mesh(hole1, _lit_mat(Color(0.90, 0.68, 0.10), 0.7), Vector3(0.06, 0.09, 0.13), Vector3.ZERO, "Hole1"))
			_add_prop(hat, ["Head"], Vector3(0, 0.14, 0.02))
		"capybaratte":
			# 카피바라떼: 머리 위 귤 + 파란 스카프
			scarf = _make_scarf(0.14, Color(0.20, 0.72, 0.68))
			_add_prop(scarf, ["Neck3", "Neck2", "Neck1"], Vector3(0, 0.0, 0.05))
			var mikan := Node3D.new()
			mikan.name = "Tangerine"
			var fruit := SphereMesh.new()
			fruit.radius = 0.15
			fruit.height = 0.27
			fruit.radial_segments = 16
			fruit.rings = 8
			mikan.add_child(_prop_mesh(fruit, _lit_mat(Color(1.0, 0.55, 0.08), 0.55), Vector3.ZERO, Vector3.ZERO, "Fruit"))
			var leaf := BoxMesh.new()
			leaf.size = Vector3(0.16, 0.025, 0.07)
			mikan.add_child(_prop_mesh(leaf, _lit_mat(Color(0.22, 0.62, 0.20), 0.7), Vector3(0.05, 0.14, 0), Vector3(0, 20, 18), "Leaf"))
			_add_prop(mikan, ["Head"], Vector3(0, 0.20, 0.0))
		"penguin":
			# 펭귄총사: 파란 스카프 + 등 뒤 작은 총사 모자(깃털)
			scarf = _make_scarf(0.20, Color(0.22, 0.52, 0.90))
			_add_prop(scarf, ["body"], Vector3(0, 0.92, 0.02))
			var plume := Node3D.new()
			plume.name = "Plume"
			var feather := BoxMesh.new()
			feather.size = Vector3(0.05, 0.42, 0.12)
			plume.add_child(_prop_mesh(feather, _lit_mat(Color(0.92, 0.22, 0.18), 0.7), Vector3(0, 0.20, 0), Vector3(0, 0, 18), "Feather"))
			_add_prop(plume, ["head"], Vector3(0, 0.06, -0.02))
		_:
			_add_prop(scarf, ["Neck3", "Neck2", "Neck", "body"], Vector3.ZERO)

	_update_props()


func _bone_world(bone_idx: int) -> Vector3:
	if _skeleton == null or bone_idx < 0:
		return Vector3.ZERO
	var pose: Transform3D = _skeleton.get_bone_global_pose(bone_idx)
	return _skeleton.global_transform * pose.origin


func _update_props() -> void:
	if _pivot == null:
		return
	for p in _props:
		var n: Node3D = p.node
		if n == null:
			continue
		var base_rot: Vector3 = p.base_rot
		var off: Vector3 = p.offset
		var local_pos := off
		var b: int = int(p.bone)
		if b >= 0 and _skeleton != null:
			var bw: Vector3 = _bone_world(b)
			local_pos = to_local(bw) + off
		else:
			local_pos = Vector3(off.x, float(p.fixed.y) if p.fixed != Vector3.ZERO else off.y, off.z)
		n.position = local_pos
		n.rotation = _pivot.rotation + base_rot
		n.visible = _pivot.visible


# ══════════════════════════════════════════════════════════════════════
#  잔상(고스트) — 폭주 시 뒤에 남는 반투명 3D 모델 2겹
# ══════════════════════════════════════════════════════════════════════

func _make_ghost_material(accent: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(accent.r, accent.g, accent.b, alpha)
	m.disable_receive_shadows = true
	return m


func _ghost_accent() -> Color:
	match str(data.ultimate_effect):
		"issen":
			return Color(1.0, 0.93, 0.58)
		"thunder":
			return Color(0.72, 0.88, 1.0)
		"rocket":
			return Color(1.0, 0.55, 0.18)
		"slide":
			return Color(0.72, 0.90, 1.0)
		_:
			return _accent()


func _ensure_ghosts() -> void:
	if _ghosts_ready:
		return
	_ghosts_ready = true
	if not has_3d_model or _pivot == null or _model_holder == null:
		return
	var ps: PackedScene = _load_model_scene()
	if ps == null:
		return
	var accent: Color = _ghost_accent()
	var lags: Array = [0.045, 0.095]
	var dists: Array = [0.9, 1.8]
	for i in 2:
		# duplicate() 는 스켈레톤/애니메이션 노드에서 오류를 내므로 PackedScene 새 인스턴스로 만든다
		var g := Node3D.new()
		g.name = "Ghost%d" % i
		g.visible = false
		add_child(g)
		var holder := Node3D.new()
		holder.name = "GhostHolder"
		holder.scale = _model_holder.scale
		holder.position = _model_holder.position
		g.add_child(holder)
		var inst: Node = ps.instantiate()
		if not (inst is Node3D):
			g.queue_free()
			continue
		holder.add_child(inst)
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var mm: MeshInstance3D = mi as MeshInstance3D
			if mm == null or mm.mesh == null:
				continue
			mm.material_override = _make_ghost_material(accent, 0.30 - 0.11 * float(i))
			mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gap: AnimationPlayer = null
		var gsk: Skeleton3D = null
		var aps := inst.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			gap = aps[0] as AnimationPlayer
		var sks := inst.find_children("*", "Skeleton3D", true, false)
		if sks.size() > 0:
			gsk = sks[0] as Skeleton3D
		_ghosts.append({"node": g, "anim": gap, "skeleton": gsk, "lag": float(lags[i]), "dist": float(dists[i])})


func _update_ghosts(fx_on: bool) -> void:
	if fx_on and not _ghosts_ready:
		_ensure_ghosts()
	for gh in _ghosts:
		var node: Node3D = gh.node
		if node == null:
			continue
		node.visible = fx_on
		if not fx_on:
			continue
		node.position = _pivot.position + Vector3(0.0, 0.0, -float(gh.dist) * (_model_size.z / 3.0))
		node.rotation = _pivot.rotation
		node.scale = _pivot.scale
		var ga: AnimationPlayer = gh.anim
		if ga != null and _anim != null and _anim.current_animation != "":
			var clip: String = _anim.current_animation
			if ga.current_animation != clip:
				ga.play(clip)
				ga.speed_scale = 0.0
			var t: float = _anim.current_animation_position - float(gh.lag)
			ga.seek(maxf(0.0, t), true)


# ══════════════════════════════════════════════════════════════════════
#  리셋
# ══════════════════════════════════════════════════════════════════════

func _play_clip(logic_key: String, speed: float = 1.0) -> void:
	if _anim == null:
		return
	var clip: String = str(_clips.get(logic_key, ""))
	if clip == "":
		return
	if _anim.current_animation != clip:
		_anim.play(clip)
		_anim.seek(0.0, true)
		_current_clip = clip
	_anim_speed = speed
	_anim.speed_scale = speed


func reset_visual() -> void:
	_has_last = false
	_last_pos = 0.0
	current_speed = 0.0
	speed_ratio = 0.0
	_phase = 0.0
	_lean = 0.0
	_sway_x = 0.0
	_ult_fx_hold = 0.0
	_last_event_seen = null
	state = State.IDLE
	_ult_effect = ""
	_action_t = 0.0
	_act_y = 0.0
	_act_pitch = 0.0
	_act_roll_x = 0.0
	_act_scale = Vector3.ONE
	_spin_total = 0.0
	_spinning = false
	if _ult_spark != null:
		_ult_spark.emitting = false
		_ult_spark.restart()
	if _streak != null:
		_streak.visible = false
	if _ghosts.size() > 0:
		_update_ghosts(false)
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
	_play_clip("idle", 1.0)
	_update_props()


# ══════════════════════════════════════════════════════════════════════
#  매 프레임 연출
# ══════════════════════════════════════════════════════════════════════

## main.gd 가 매 프레임 호출 (delta = 실시간, 엔진 playback_speed 와 무관)
func update_visual(delta: float) -> void:
	if not _fx_ready:
		_ensure_visuals()
	_time += delta
	var dt: float = delta
	var time: float = _time

	if engine == null or engine.simulation == null:
		_play_clip("idle", 1.0)
		_apply_idle(dt, time)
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
		_action_t = 0.0
	state = new_state

	# ── 위치 (레인 앞뒤) ───────────────────────────────────
	var x: float = _lane_x() + sin(race_t * 1.25 + float(racer_index) * 1.7) * LANE_SWAY_AMPLITUDE
	var z: float = pos

	# ── 기본 질주 위상 (보조 바운스/스웨이) ────────────────
	var speed_clamp: float = clampf(speed_ratio, 0.0, 2.2)
	var stepping: bool = (not paused) and (not finished) and (engine.is_running or race_t > 0.001)
	var stride_hz: float = BASE_STRIDE_HZ * (0.55 + 0.75 * minf(speed_clamp, 1.6))
	if new_state == State.ULTIMATE:
		stride_hz *= 1.45
		speed_clamp = clampf(speed_ratio + 0.6, 0.0, 2.6)
	if stepping:
		_phase += dt * stride_hz * TAU

	# ── AnimationPlayer 실시간 속도 연동 (핵심) ────────────
	var target_speed: float = 1.0
	var target_clip := "idle"
	if new_state == State.IDLE:
		target_clip = "idle"
		target_speed = 1.0
	elif finished:
		target_clip = "idle"
		target_speed = 1.0
	elif new_state == State.ULTIMATE:
		target_clip = "run"
		var mult: float = ev.speed_multiplier if ev != null else 3.0
		target_speed = clampf(2.8 + (mult - 3.0) * 0.5, ULT_SPEED_MIN, ULT_SPEED_MAX)
		if paused:
			target_speed = 0.25
	elif new_state == State.PENALTY and ev != null:
		var fx_pen: String = ev.effect
		match fx_pen:
			"pee":
				target_clip = "headlow"
				target_speed = 0.9
			"zzz":
				target_clip = "idle2"
				target_speed = 0.45
			"snack":
				target_clip = "eat"
				target_speed = 0.55
			"pose":
				target_clip = "idle2"
				target_speed = 0.7
			"flip":
				target_clip = "death"
				target_speed = 1.0
			"jump":
				target_clip = "jump"
				target_speed = 1.15
			"stroll":
				target_clip = "walk"
				target_speed = 0.85
			"offtrack":
				target_clip = "run"
				target_speed = 0.95
			_:
				target_clip = "idle"
				target_speed = 1.0
		if paused:
			target_speed = 0.25
	else:
		target_clip = "run"
		target_speed = clampf(speed_ratio * RUN_SPEED_PER_RATIO, RUN_SPEED_MIN, RUN_SPEED_MAX)
		if paused:
			target_speed = 0.25
	_play_clip(target_clip, target_speed)

	var hop_amp: float = 0.015 + HOP_AMPLITUDE * minf(speed_clamp, 1.5)
	var hop: float = absf(sin(_phase)) * hop_amp
	var target_lean: float = -(lerpf(4.0, MAX_LEAN_DEGREES, clampf(speed_clamp / 1.4, 0.0, 1.0)) if stepping else 0.0)
	var roll: float = sin(_phase * 0.5) * (1.0 + 1.3 * minf(speed_clamp, 1.5))
	var yaw: float = sin(_phase * 0.5 + 0.9) * (1.4 + 1.2 * minf(speed_clamp, 1.5))
	var squash: float = 1.0 + 0.02 * sin(_phase * 2.0 + 0.6)
	var scale_mul: float = 1.0

	# ── 필살기 폭주 이펙트 ────────────────────────────────
	var is_ult: bool = new_state == State.ULTIMATE
	if is_ult and ev != null:
		_ult_effect = str(ev.effect)
		_action_t += dt
		_ult_fx_hold = 0.55
	else:
		_ult_fx_hold = maxf(0.0, _ult_fx_hold - dt)
		if _ult_fx_hold <= 0.0:
			_action_t = 0.0
	var ult_fx: float = 1.0 if is_ult else clampf(_ult_fx_hold / 0.55, 0.0, 1.0) * 0.6

	if is_ult:
		target_lean = minf(target_lean - 8.0, -MAX_LEAN_DEGREES - 5.0)
		hop += absf(sin(_phase * 1.5)) * 0.05
		roll *= 1.25
		scale_mul = 1.05
	_lean = lerpf(_lean, target_lean, 1.0 - exp(-8.0 * dt))
	_sway_x = lerpf(_sway_x, 0.0, 1.0 - exp(-6.0 * dt))
	# 펭귄 배 슬라이딩: 앞으로 기울기(lean) 대신 rotation.x=75° 하나로 엎드린 자세
	if is_ult and not paused and _ult_effect == "slide":
		_lean = lerpf(_lean, 0.0, 1.0 - exp(-16.0 * dt))

	# ── v4.0 인게임 3D 필살기 액션 (컨셉별 실제 몸동작) ────────
	var air_target: float = 0.0
	var pitch_extra: float = 0.0
	var roll_x_target: float = 0.0
	var act_scale_target: Vector3 = Vector3.ONE
	if is_ult and not paused:
		match _ult_effect:
			"fly":
				# 다비(시바견): 지면에서 붕 떠올라 공중 비행 질주 (y=1.6~2.2m)
				air_target = 1.9 + sin(_action_t * 5.2) * 0.18
				pitch_extra = -4.0
			"roll":
				# 시뚱바(돼지): +X 축 기준 rotation.x 로 360° 떼굴떼굴 고속 회전 구르기
				_spinning = true
				air_target = 0.72
				act_scale_target = Vector3(1.02, 0.96, 0.50)
			"issen":
				# 냥무라비(늑대): 초고속 일섬 대시 (공중 살짝 뜸 + 전진)
				air_target = 0.12
				pitch_extra = -7.0
				roll_x_target = -6.0
			"rocket":
				# 거북킹(황소): 앞들고 폭주 + 등껍질 로켓 불꽃 폭발
				air_target = 0.42 + 0.10 * sin(_action_t * 22.0)
				pitch_extra = 17.0
			"thunder":
				# 람쥐썬더(사슴): 번개 타고 공중 점프 도약
				air_target = 0.95 + 0.45 * absf(sin(_action_t * 6.5))
				pitch_extra = -3.0
			"udada":
				# 치즈팡(여우): 우다다 고속 대시
				air_target = 0.10 + 0.12 * absf(sin(_action_t * 11.0))
				pitch_extra = -6.0
			"citrus":
				# 카피바라떼(알파카): 공포의 100m 질주 대시
				air_target = 0.08
				pitch_extra = -5.0
			"slide":
				# 펭귄총사: 배 슬라이딩 — rotation.x = 75° 로 엎드려 미끄러짐
				air_target = 0.16
				roll_x_target = 75.0
	# 360° 구르기 스핀 누적 (끝나면 다음 360° 배수에서 멈춤)
	if _spinning:
		if is_ult and not paused:
			_spin_total += 780.0 * dt
		else:
			var stop_at: float = ceil(_spin_total / 360.0 - 0.0001) * 360.0
			if _spin_total < stop_at:
				_spin_total = minf(stop_at, _spin_total + 900.0 * dt)
			if _spin_total >= stop_at - 0.01:
				_spin_total = 0.0
				_spinning = false
	var k_act: float = 1.0 - exp(-10.0 * dt)
	_act_y = lerpf(_act_y, air_target, k_act)
	_act_pitch = lerpf(_act_pitch, pitch_extra, k_act)
	_act_scale = _act_scale.lerp(act_scale_target, k_act)
	if roll_x_target != 0.0:
		_act_roll_x = lerpf(_act_roll_x, roll_x_target, 1.0 - exp(-22.0 * dt))
	elif _spinning or _spin_total > 0.0:
		_act_roll_x = 0.0
	else:
		_act_roll_x = lerpf(_act_roll_x, 0.0, 1.0 - exp(-12.0 * dt))

	# ── 패널티 코믹 포즈 ─────────────────────────────────
	if new_state == State.PENALTY and ev != null and not finished:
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
		var target_scale: Vector3 = Vector3(scale_mul * (2.0 - squash), scale_mul * squash, scale_mul * (2.0 - squash)) * _act_scale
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
			hop = absf(sin(time * 5.5)) * 0.22
			roll = sin(time * 5.5) * 4.0
		elif loser:
			_lean = 10.0
			hop = 0.0
			roll = 0.0
			_pivot.scale = Vector3(1.03, 0.92, 1.03)
		else:
			hop = absf(sin(time * 2.2)) * 0.03
			roll = 0.0
		_sway_x = 0.0
	elif new_state == State.IDLE:
		# 출발 대기: Idle 클립이 숨쉬는 동안 아주 살짝만 흔들림
		hop = 0.0
		_lean = 0.0
		roll = sin(time * 1.4 + float(racer_index)) * 1.0
		yaw = 0.0

	# ── 적용 ─────────────────────────────────────────────
	position = Vector3(x + _sway_x, 0.0, z)
	_pivot.position = Vector3(0.0, hop + _act_y, 0.0)
	_pivot.rotation_degrees = Vector3(_lean + _act_pitch + _spin_total + _act_roll_x, yaw, roll)

	_update_props()
	_update_fx(ult_fx, new_state, paused, stepping, speed_clamp)


func _update_fx(ult_fx: float, st: int, paused: bool, stepping: bool, speed_clamp: float) -> void:
	var fx_on: bool = ult_fx > 0.02
	if _streak != null:
		_streak.visible = fx_on
	_update_ghosts(fx_on)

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
	if _ult_spark != null:
		var want_spark: bool = fx_on and (not paused) and _action_t > 0.0
		_ult_spark.emitting = want_spark


func _apply_idle(dt: float, time: float) -> void:
	if _pivot == null:
		return
	position = Vector3(_lane_x(), 0.0, 0.0)
	_pivot.position = Vector3.ZERO
	_pivot.rotation_degrees = Vector3(0.0, 0.0, sin(time * 1.4 + float(racer_index)) * 1.0)
	if _streak != null:
		_streak.visible = false
	if _ghosts.size() > 0:
		_update_ghosts(false)
	if _dust_normal != null:
		_dust_normal.emitting = false
	if _dust_ult != null:
		_dust_ult.emitting = false
	if _ult_spark != null:
		_ult_spark.emitting = false
	_update_props()
