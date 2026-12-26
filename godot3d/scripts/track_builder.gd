class_name TrackBuilder
extends Node3D
## 도쿄 경마장 스타일 3D 경기장을 코드로 통째로 짓는다.
##   푸른 낮 하늘(ProceduralSkyMaterial) + 태양광 + 잔디 트랙(줄무늬 8레인) + 양옆 흙 트랙
##   + 흰 가드레일 + 거리 마커(100m~900m) + 8칸 출발 게이트 + 빨강/하양 결승 폴대
##   + 체크무늬 결승 아치 + LIVE 전광판 + 관중 ~1,450명(MultiMesh, 점프) + 카메라 플래시 + 깃발/구름

const LANE_COUNT := 8
const LANE_WIDTH := 5.0
const TRACK_LENGTH := 1000.0

const TURF_HALF_WIDTH := 22.0      # 잔디 트랙 반폭 (8레인 40m + 여유 2m)
const DIRT_HALF_WIDTH := 27.0      # 흙 트랙 반폭
const RAIL_X := 28.5               # 가드레일 X
const Z_START := -60.0
const Z_END := 1060.0

const STAND_START_X := 32.0
const TIER_DEPTH := 5.2
const TIER_RISE := 1.7
const TIER_BASE_Y := 1.4
const TIER_COUNT_MAIN := 5         # +X 쪽(메인, 카메라 반대편) 5단
const TIER_COUNT_SIDE := 3         # -X 쪽(카메라 쪽) 3단

const CROWD_COLORS := [
	Color(0.95, 0.27, 0.25), Color(1.00, 0.80, 0.18), Color(0.20, 0.50, 0.95),
	Color(0.20, 0.80, 0.62), Color(0.95, 0.45, 0.75), Color(1.00, 0.55, 0.15),
	Color(0.95, 0.95, 0.95), Color(0.60, 0.40, 0.90),
]
const BANNER_COLORS := [
	Color(0.86, 0.35, 0.17), Color(0.84, 0.16, 0.16), Color(0.96, 0.71, 0.00), Color(0.26, 0.38, 0.93),
	Color(0.16, 0.62, 0.56), Color(0.97, 0.50, 0.00), Color(0.31, 0.80, 0.77), Color(0.11, 0.44, 0.72),
]

var built: bool = false
var crowd_excitement: float = 0.35
var crowd_count: int = 0

var _mats: Dictionary = {}
var _font: Font = null
var _z_mid: float = (Z_START + Z_END) * 0.5
var _z_span: float = Z_END - Z_START
var _crowd_mat: ShaderMaterial = null
var _flash_mat: ShaderMaterial = null
var _flag_pivots: Array = []      # [{ "node": Node3D, "phase": float, "base": Vector3 }]
var _flash_light: OmniLight3D = null
var _flash_light_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

var scoreboard_title: Label3D = null
var scoreboard_leader: Label3D = null
var scoreboard_distance: Label3D = null


func _ready() -> void:
	build_if_needed()


func build_if_needed() -> void:
	if built:
		return
	built = true
	_rng.seed = 20261226
	_load_font()
	_build_environment()
	_build_ground_and_track()
	_build_rails_and_markers()
	_build_start_gate()
	_build_finish_area()
	_build_stands()
	_build_crowd()
	_build_banners_and_flags()
	_build_scoreboard()
	_build_floodlights_and_lights()
	_build_clouds()


func _load_font() -> void:
	var path := "res://assets/fonts/NotoSansKR-Bold.ttf"
	if ResourceLoader.exists(path):
		_font = load(path)


# ── 머티리얼/프리미티브 헬퍼 ──────────────────────────────────

func lit(c: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "L_%s_%.2f_%.2f" % [c.to_html(true), roughness, metallic]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic
	_mats[key] = m
	return m


func unlit(c: Color) -> StandardMaterial3D:
	var key := "U_" + c.to_html(true)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material, node_name: String = "Box", shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.name = node_name
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cyl(parent: Node, pos: Vector3, radius: float, height: float, mat: Material, node_name: String = "Cyl") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.name = node_name
	parent.add_child(mi)
	return mi


func _ball(parent: Node, pos: Vector3, radii: Vector3, mat: Material, node_name: String = "Ball", segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = segs
	mesh.rings = max(4, segs / 2)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = radii
	mi.name = node_name
	parent.add_child(mi)
	return mi


## Label3D 는 +Z 쪽에서 읽힌다. facing_deg = 0 이면 +Z 를 향함(카메라가 +Z 쪽에 있을 때).
func _label(parent: Node, pos: Vector3, facing_deg: float, text: String, color: Color, height_m: float, node_name: String = "Label") -> Label3D:
	var l := Label3D.new()
	l.text = text
	if _font != null:
		l.font = _font
	l.font_size = 64
	l.pixel_size = height_m / 64.0
	l.modulate = color
	l.outline_modulate = Color(0.0, 0.0, 0.0, 0.55)
	l.outline_size = 6
	l.shaded = false
	l.double_sided = false
	l.position = pos
	l.rotation_degrees = Vector3(0.0, facing_deg, 0.0)
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.name = node_name
	parent.add_child(l)
	return l


# ── 1) 하늘 · 안개 · 태양 ────────────────────────────────────

func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.50, 0.92)
	sm.sky_horizon_color = Color(0.68, 0.84, 0.98)
	sm.sky_curve = 0.10
	sm.ground_bottom_color = Color(0.18, 0.32, 0.14)
	sm.ground_horizon_color = Color(0.68, 0.84, 0.98)
	sm.ground_curve = 0.06
	sm.sun_angle_max = 14.0
	sm.sun_curve = 0.08
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.84, 0.97)
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.25

	var we := WorldEnvironment.new()
	we.environment = env
	we.name = "WorldEnvironment"
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, 90.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_fade_start = 0.85
	add_child(sun)


# ── 2) 잔디 바닥 · 잔디 트랙(줄무늬) · 흙 트랙 · 레인 구분선 ──

func _build_ground_and_track() -> void:
	var grass := lit(Color(0.20, 0.50, 0.16), 0.95)
	var turf_a := lit(Color(0.25, 0.60, 0.20), 0.95)
	var turf_b := lit(Color(0.20, 0.53, 0.17), 0.95)
	var dirt := lit(Color(0.62, 0.45, 0.29), 0.95)
	var lane_line := lit(Color(0.92, 0.95, 0.90), 0.85)

	var root := Node3D.new()
	root.name = "TrackGeometry"
	add_child(root)

	# 넓은 잔디밭
	_box(root, Vector3(0.0, -0.5, _z_mid), Vector3(520.0, 1.0, _z_span + 500.0), grass, "Ground", false)

	# 잔디 트랙 (잔디결 줄무늬 20m 주기)
	_box(root, Vector3(0.0, 0.0, _z_mid), Vector3(TURF_HALF_WIDTH * 2.0, 0.06, _z_span), turf_b, "TurfBase", false)
	var stripes: int = int(ceil(_z_span / 20.0))
	for i in stripes:
		var z: float = Z_START + 10.0 + float(i) * 20.0
		_box(root, Vector3(0.0, 0.035, z), Vector3(TURF_HALF_WIDTH * 2.0, 0.02, 10.0), turf_a if i % 2 == 0 else turf_b, "Stripe_%d" % i, false)

	# 양옆 흙 트랙
	var dirt_w: float = DIRT_HALF_WIDTH - TURF_HALF_WIDTH
	var dirt_x: float = (DIRT_HALF_WIDTH + TURF_HALF_WIDTH) * 0.5
	_box(root, Vector3(-dirt_x, 0.0, _z_mid), Vector3(dirt_w, 0.05, _z_span), dirt, "DirtLeft", false)
	_box(root, Vector3(dirt_x, 0.0, _z_mid), Vector3(dirt_w, 0.05, _z_span), dirt, "DirtRight", false)

	# 레인 구분선 (7개)
	for i in LANE_COUNT - 1:
		var x: float = RacerCatalog.lane_x(i) + LANE_WIDTH * 0.5
		_box(root, Vector3(x, 0.06, _z_mid), Vector3(0.10, 0.015, _z_span - 10.0), lane_line, "LaneLine_%d" % i, false)
	# 안쪽/바깥쪽 흰 경계선
	_box(root, Vector3(-TURF_HALF_WIDTH + 0.15, 0.06, _z_mid), Vector3(0.14, 0.015, _z_span - 10.0), lane_line, "EdgeLineL", false)
	_box(root, Vector3(TURF_HALF_WIDTH - 0.15, 0.06, _z_mid), Vector3(0.14, 0.015, _z_span - 10.0), lane_line, "EdgeLineR", false)


# ── 3) 흰색 가드레일 + 거리 마커 100m~900m ───────────────────

func _build_rails_and_markers() -> void:
	var rail := lit(Color(0.95, 0.95, 0.95), 0.6)
	var post := lit(Color(0.82, 0.84, 0.86), 0.7)
	var sign_bg := lit(Color(0.08, 0.12, 0.26), 0.7)
	var sign_white := lit(Color(0.97, 0.97, 0.95), 0.7)

	var root := Node3D.new()
	root.name = "Fence"
	add_child(root)

	for s in [-1, 1]:
		var x: float = float(s) * RAIL_X
		_box(root, Vector3(x, 0.50, _z_mid), Vector3(0.10, 0.12, _z_span), rail, "RailLow")
		_box(root, Vector3(x, 0.92, _z_mid), Vector3(0.10, 0.12, _z_span), rail, "RailMid")
		_box(root, Vector3(x, 1.34, _z_mid), Vector3(0.12, 0.14, _z_span), rail, "RailTop")
		var posts: int = int(ceil(_z_span / 10.0)) + 1
		for i in posts:
			var z: float = Z_START + float(i) * 10.0
			_box(root, Vector3(x, 0.75, z), Vector3(0.14, 1.5, 0.14), post, "Post", false)

	# 거리 마커 (100m ~ 900m) — 양쪽 레일 바깥, 안쪽(트랙)을 향해 글씨
	for d in range(100, 901, 100):
		for s in [-1, 1]:
			var sf: float = float(s)
			var x: float = sf * (RAIL_X + 1.1)
			_box(root, Vector3(x, 1.0, float(d)), Vector3(0.12, 2.0, 0.12), post, "MarkerPost_%d" % d, false)
			_box(root, Vector3(x, 2.55, float(d)), Vector3(0.14, 1.05, 2.5), sign_bg, "MarkerBoard_%d" % d, false)
			_box(root, Vector3(x, 3.12, float(d)), Vector3(0.16, 0.12, 2.5), sign_white, "MarkerStripe_%d" % d, false)
			# +X 쪽 마커는 -X(카메라 쪽)을 향해(-90°), -X 쪽 마커는 +X 를 향해(+90°)
			_label(root, Vector3(x - sf * 0.10, 2.52, float(d)), -90.0 * sf, "%dm" % d, Color(1, 1, 1), 0.62, "MarkerText_%d" % d)


# ── 4) 출발 게이트 8칸 + 번호판 + 출발 배너 ──────────────────

func _build_start_gate() -> void:
	var frame := lit(Color(0.93, 0.93, 0.95), 0.5)
	var frame_red := lit(Color(0.86, 0.16, 0.14), 0.5)
	var plate := lit(Color(0.07, 0.10, 0.22), 0.6)
	var num_colors := [
		Color(1, 0.86, 0.3), Color(1, 0.45, 0.4), Color(1, 0.86, 0.3), Color(0.55, 0.72, 1),
		Color(0.5, 0.92, 0.82), Color(1, 0.62, 0.25), Color(0.45, 0.9, 0.86), Color(0.65, 0.82, 1),
	]
	var root := Node3D.new()
	root.name = "StartGate"
	add_child(root)

	for i in LANE_COUNT:
		var x: float = RacerCatalog.lane_x(i)
		var half: float = LANE_WIDTH * 0.5 - 0.35
		_box(root, Vector3(x - half, 1.6, -1.2), Vector3(0.16, 3.2, 0.16), frame, "GatePostL_%d" % i)
		_box(root, Vector3(x + half, 1.6, -1.2), Vector3(0.16, 3.2, 0.16), frame, "GatePostR_%d" % i)
		_box(root, Vector3(x, 3.25, -1.2), Vector3(half * 2.0 + 0.16, 0.14, 0.16), frame if i % 2 == 0 else frame_red, "GateTop_%d" % i)
		_box(root, Vector3(x, 4.35, -1.2), Vector3(1.5, 1.1, 0.12), plate, "GatePlate_%d" % i, false)
		_box(root, Vector3(x, 4.95, -1.2), Vector3(1.6, 0.1, 0.14), frame, "GatePlateEdge_%d" % i, false)
		# 번호는 출발선 뒤(-Z)에서 보이게: +Z 를 -Z 로 돌림(180°)
		_label(root, Vector3(x, 4.35, -1.29), 180.0, str(i + 1), num_colors[i % num_colors.size()], 0.72, "GateNumber_%d" % i)

	# 출발선
	_box(root, Vector3(0, 0.075, 0), Vector3(TURF_HALF_WIDTH * 2.0, 0.02, 0.5), lit(Color(0.97, 0.97, 0.97), 0.7), "StartLine", false)

	# 출발 배너 "제1회 헤이루저 월드컵"
	var banner := lit(Color(0.06, 0.09, 0.24), 0.7)
	_box(root, Vector3(0, 7.4, -1.2), Vector3(42.0, 2.7, 0.35), banner, "StartBanner")
	_box(root, Vector3(0, 8.85, -1.2), Vector3(42.4, 0.22, 0.45), frame_red, "StartBannerTrim")
	_box(root, Vector3(0, 5.95, -1.2), Vector3(42.4, 0.22, 0.45), frame_red, "StartBannerTrim2")
	_label(root, Vector3(0, 7.4, -1.43), 180.0, "제1회 헤이루저 월드컵", Color(1, 0.95, 0.7), 1.55, "StartBannerText")
	_box(root, Vector3(-21, 5.6, -1.2), Vector3(0.3, 11.2, 0.3), frame, "BannerPostL")
	_box(root, Vector3(21, 5.6, -1.2), Vector3(0.3, 11.2, 0.3), frame, "BannerPostR")


# ── 5) 결승선: 체크무늬 + 빨강/하양 결승 폴대 + FINISH 아치 ──

func _build_finish_area() -> void:
	var zf: float = TRACK_LENGTH
	var black := lit(Color(0.05, 0.05, 0.07), 0.7)
	var white := lit(Color(0.96, 0.96, 0.96), 0.6)
	var red := lit(Color(0.86, 0.13, 0.12), 0.5)
	var beam := lit(Color(0.07, 0.11, 0.28), 0.7)
	var gold := lit(Color(1.0, 0.80, 0.25), 0.4, 0.3)
	var root := Node3D.new()
	root.name = "FinishArea"
	add_child(root)

	# 체크무늬 결승선 (폭 44m × 세로 4m, 16×2칸)
	var width: float = TURF_HALF_WIDTH * 2.0
	var cols: int = 16
	var cell: float = width / float(cols)
	for cx in cols:
		for rz in 2:
			var dark: bool = ((cx + rz) % 2) == 0
			_box(root, Vector3(-width * 0.5 + cell * (float(cx) + 0.5), 0.075, zf - 1.0 + float(rz) * 2.0),
				Vector3(cell, 0.02, 2.0), black if dark else white, "Check", false)

	# 아치 기둥 (빨강/하양 교대 6단) — 좌우
	var pillar_x: float = TURF_HALF_WIDTH + 2.2
	for s in [-1, 1]:
		var sf: float = float(s)
		for k in 6:
			_cyl(root, Vector3(sf * pillar_x, 1.15 + float(k) * 2.3, zf), 0.55, 2.3, red if k % 2 == 0 else white, "ArchPillar")

	# 윗보 + 체크무늬 띠 + FINISH 글씨
	_box(root, Vector3(0, 14.1, zf), Vector3(pillar_x * 2.0 + 2.0, 1.6, 1.3), beam, "ArchBeam")
	for k in 12:
		var x: float = -pillar_x + 2.0 + float(k) * ((pillar_x * 2.0 - 4.0) / 11.0)
		_box(root, Vector3(x, 14.95, zf), Vector3((pillar_x * 2.0 - 4.0) / 11.0, 0.35, 1.4), white if k % 2 == 0 else black, "ArchChecker", false)
	# FINISH 글씨: 카메라(결승선 뒤쪽 -Z, -X)에서 읽히도록 아치 윗보의 -Z 면에
	_label(root, Vector3(0.0, 14.05, zf - 0.70), 180.0, "FINISH", Color(1, 0.80, 0.25), 1.25, "FinishText")
	# 반대편(+Z)에서도 볼 수 있게 한 장 더
	_label(root, Vector3(0.0, 14.05, zf + 0.70), 0.0, "FINISH", Color(1, 0.80, 0.25), 1.25, "FinishTextBack")

	# 빨강/하양 결승 폴대 (레일 옆)
	for s in [-1, 1]:
		var sf: float = float(s)
		for k in 4:
			_cyl(root, Vector3(sf * (RAIL_X + 0.9), 0.9 + float(k) * 1.8, zf + 2.5), 0.26, 1.8, red if k % 2 == 0 else white, "FinishPole")
		_ball(root, Vector3(sf * (RAIL_X + 0.9), 7.45, zf + 2.5), Vector3(0.70, 0.70, 0.70), gold, "FinishPoleBall", 16)

	# "HEY LOSER!" 지면 문구 (결승선 앞, 위를 향해 눕고 -X 카메라 쪽에서 읽히게)
	var gt := _label(root, Vector3(0.0, 0.12, zf - 12.0), 0.0, "HEY  LOSER!", Color(1, 0.96, 0.75), 2.2, "FinishGroundText")
	gt.rotation_degrees = Vector3(-90.0, 90.0, 0.0)
	gt.outline_size = 0


# ── 6) 관중석 (양쪽 5단 · 3단) ───────────────────────────────

func _tier_top_y(tier: int) -> float:
	return TIER_BASE_Y + TIER_RISE * float(tier)


func _tier_seat_x(side: int, tier: int) -> float:
	return float(side) * (STAND_START_X + TIER_DEPTH * float(tier) + TIER_DEPTH * 0.52)


func _build_stands() -> void:
	var concrete := lit(Color(0.72, 0.74, 0.78), 0.95)
	var concrete_dark := lit(Color(0.60, 0.63, 0.68), 0.95)
	var wall := lit(Color(0.86, 0.87, 0.90), 0.95)
	var fascia_cols := [
		Color(0.10, 0.30, 0.72), Color(0.96, 0.96, 0.96), Color(0.82, 0.14, 0.16),
		Color(0.96, 0.96, 0.96), Color(0.10, 0.30, 0.72),
	]
	var root := Node3D.new()
	root.name = "Stands"
	add_child(root)

	for side in [-1, 1]:
		var sf: float = float(side)
		var tiers: int = TIER_COUNT_MAIN if side > 0 else TIER_COUNT_SIDE
		for k in tiers:
			var top_y: float = _tier_top_y(k)
			var x0: float = sf * (STAND_START_X + TIER_DEPTH * float(k))
			var cx: float = x0 + sf * TIER_DEPTH * 0.5
			_box(root, Vector3(cx, top_y * 0.5, _z_mid), Vector3(TIER_DEPTH, top_y, _z_span), concrete if k % 2 == 0 else concrete_dark, "Tier_%d_%d" % [side, k])
			var fm := lit(fascia_cols[k % fascia_cols.size()], 0.8)
			_box(root, Vector3(x0 - sf * 0.12, top_y - 0.45, _z_mid), Vector3(0.22, 0.9, _z_span), fm, "TierFascia_%d_%d" % [side, k], false)
		var back_x: float = sf * (STAND_START_X + TIER_DEPTH * float(tiers) + 0.3)
		_box(root, Vector3(back_x, 9.5, _z_mid), Vector3(0.6, 19.0, _z_span), wall, "StandBackWall_%d" % side)
		_box(root, Vector3(sf * (STAND_START_X - 0.6), 0.9, _z_mid), Vector3(0.5, 1.8, _z_span), wall, "StandFrontWall_%d" % side)


# ── 7) 관중 ~1,450명 (MultiMesh) + 점프 셰이더 + 카메라 플래시 ─

func _build_crowd() -> void:
	var spawns: Array = []   # [{ "pos": Vector3, "yaw": float, "color": int, "scale": float }]
	var z_start: float = -18.0
	var z_end: float = TRACK_LENGTH + 55.0

	# +X 메인 관중석: 1~4단을 빽빽하게 (3.6m 간격)
	for tier in TIER_COUNT_MAIN - 1:
		var x: float = _tier_seat_x(1, tier)
		var y: float = _tier_top_y(tier)
		var z: float = z_start
		while z <= z_end:
			if _rng.randf() >= 0.12:
				spawns.append({
					"pos": Vector3(x + (_rng.randf() - 0.5) * 1.6, y, z + (_rng.randf() - 0.5) * 1.2),
					"yaw": -90.0, "color": _rng.randi_range(0, CROWD_COLORS.size() - 1), "scale": 0.92 + _rng.randf() * 0.26,
				})
			z += 3.6

	# -X 관중석(카메라 쪽): 1~2단, 조금 성기게 (5.0m 간격)
	for tier in TIER_COUNT_SIDE - 1:
		var x: float = _tier_seat_x(-1, tier)
		var y: float = _tier_top_y(tier)
		var z: float = z_start
		while z <= z_end:
			if _rng.randf() >= 0.30:
				spawns.append({
					"pos": Vector3(x + (_rng.randf() - 0.5) * 1.6, y, z + (_rng.randf() - 0.5) * 1.6),
					"yaw": 90.0, "color": _rng.randi_range(0, CROWD_COLORS.size() - 1), "scale": 0.92 + _rng.randf() * 0.26,
				})
			z += 5.0

	# 맨 꼭대기 5단에도 듬성듬성 (6.0m 간격)
	var top_tier: int = TIER_COUNT_MAIN - 1
	var top_x: float = _tier_seat_x(1, top_tier)
	var top_y: float = _tier_top_y(top_tier)
	var tz: float = z_start
	while tz <= z_end:
		if _rng.randf() >= 0.30:
			spawns.append({
				"pos": Vector3(top_x + (_rng.randf() - 0.5) * 1.8, top_y, tz + (_rng.randf() - 0.5) * 1.8),
				"yaw": -90.0, "color": _rng.randi_range(0, CROWD_COLORS.size() - 1), "scale": 0.92 + _rng.randf() * 0.26,
			})
		tz += 6.0

	crowd_count = spawns.size()

	# 사람 모양 메시 (몸통 캡슐 + 머리 구) — SurfaceTool 로 합친다
	var person_mesh := _build_person_mesh()

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = person_mesh
	mm.instance_count = crowd_count
	for i in crowd_count:
		var sp: Dictionary = spawns[i]
		var b := Basis(Vector3.UP, deg_to_rad(float(sp.yaw)))
		b = b.scaled(Vector3(float(sp.scale), float(sp.scale), float(sp.scale)))
		mm.set_instance_transform(i, Transform3D(b, sp.pos))
		mm.set_instance_color(i, CROWD_COLORS[int(sp.color) % CROWD_COLORS.size()])

	_crowd_mat = ShaderMaterial.new()
	_crowd_mat.shader = _make_crowd_shader()
	_crowd_mat.set_shader_parameter("excitement", crowd_excitement)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CrowdMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = _crowd_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-70, -5, Z_START - 40), Vector3(140, 40, _z_span + 120))
	add_child(mmi)

	# 카메라 플래시 (반짝이는 흰 점들 — 셰이더로 확률 점멸)
	var flash_src: Array = []
	var step: int = 37
	var fi: int = 0
	while fi < crowd_count:
		flash_src.append(spawns[fi])
		fi += step
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.22
	flash_mesh.height = 0.44
	flash_mesh.radial_segments = 6
	flash_mesh.rings = 3
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.mesh = flash_mesh
	fmm.instance_count = flash_src.size()
	for i in flash_src.size():
		var p: Vector3 = flash_src[i].pos
		fmm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, p.y + 1.7, p.z)))
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = _make_flash_shader()
	var fmmi := MultiMeshInstance3D.new()
	fmmi.name = "CrowdFlashes"
	fmmi.multimesh = fmm
	fmmi.material_override = _flash_mat
	fmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fmmi.custom_aabb = AABB(Vector3(-70, -5, Z_START - 40), Vector3(140, 45, _z_span + 120))
	add_child(fmmi)

	# 실제 점광원 하나: 관중석 사이에서 번쩍 (플래시 순간에만 energy > 0)
	var fl := OmniLight3D.new()
	fl.name = "CrowdFlashLight"
	fl.light_color = Color(1.0, 0.98, 0.92)
	fl.light_energy = 0.0
	fl.omni_range = 26.0
	fl.position = Vector3(38.0, 10.0, 200.0)
	add_child(fl)
	_flash_light = fl


func _build_person_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := CapsuleMesh.new()
	body.radius = 0.30
	body.height = 1.05
	body.radial_segments = 8
	body.rings = 3
	st.append_from(body, 0, Transform3D(Basis(), Vector3(0, 0.55, 0)))
	var head := SphereMesh.new()
	head.radius = 0.23
	head.height = 0.46
	head.radial_segments = 8
	head.rings = 4
	st.append_from(head, 0, Transform3D(Basis(), Vector3(0, 1.24, 0)))
	st.generate_normals()
	return st.commit()


func _make_crowd_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded;

uniform float excitement = 0.4;
varying vec3 v_col;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = hash21(origin.xz) * 6.2831853;
	float spd = 4.2 + 8.0 * excitement;
	float amp = 0.10 + 0.62 * excitement;
	float j = abs(sin(TIME * spd + ph));
	VERTEX.y += j * amp;
	VERTEX.x += sin(TIME * spd * 0.5 + ph * 1.7) * 0.10 * excitement;
	v_col = COLOR.rgb;
}

void fragment() {
	float shade = 0.82 + 0.18 * clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = v_col * shade;
}
"""
	return sh


func _make_flash_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float excitement = 0.4;
varying float v_alpha;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = hash21(origin.xz) * 97.0;
	float rate = 2.2 + 4.0 * excitement;
	float t = TIME * rate + ph;
	float slot = floor(t);
	float r = hash21(vec2(slot, ph));
	float on = step(0.88, r);
	float pulse = on * sin(fract(t) * 3.14159);
	VERTEX *= mix(0.001, 4.0, pulse);
	v_alpha = pulse;
}

void fragment() {
	ALBEDO = vec3(1.0, 0.98, 0.92);
	ALPHA = v_alpha;
}
"""
	return sh


## 0.0 ~ 1.0 — 경기 내내 들뜸, 결승선 가까울수록 점프 폭·속도 2배
func set_crowd_excitement(value: float) -> void:
	crowd_excitement = clampf(value, 0.0, 1.3)
	if _crowd_mat != null:
		_crowd_mat.set_shader_parameter("excitement", crowd_excitement)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("excitement", crowd_excitement)


# ── 8) 현수막 + 응원 깃발 ────────────────────────────────────

func _build_banners_and_flags() -> void:
	var root := Node3D.new()
	root.name = "BannersAndFlags"
	add_child(root)
	var pole_mat := lit(Color(0.78, 0.80, 0.84), 0.5, 0.2)

	var bi: int = 0
	var z: float = 30.0
	while z < TRACK_LENGTH:
		var c: Color = BANNER_COLORS[bi % BANNER_COLORS.size()]
		bi += 1
		var x: float = STAND_START_X + TIER_DEPTH - 0.35
		_box(root, Vector3(x, _tier_top_y(1) + 0.55, z), Vector3(0.14, 1.15, 10.0), lit(c, 0.8), "Banner", false)
		_box(root, Vector3(x - 0.08, _tier_top_y(1) + 0.55, z), Vector3(0.06, 0.22, 10.0), lit(Color(0.97, 0.97, 0.97), 0.8), "BannerStripe", false)
		z += 70.0

	var fi: int = 0
	var top_main_y: float = _tier_top_y(TIER_COUNT_MAIN - 1) + 0.2
	var top_main_x: float = STAND_START_X + TIER_DEPTH * float(TIER_COUNT_MAIN) - 1.2
	var fz: float = 18.0
	while fz <= TRACK_LENGTH + 40.0:
		_add_flag(root, Vector3(top_main_x, top_main_y, fz), 5.2, BANNER_COLORS[fi % BANNER_COLORS.size()], pole_mat, fi)
		fi += 1
		fz += 45.0

	var top_side_y: float = _tier_top_y(TIER_COUNT_SIDE - 1) + 0.2
	var top_side_x: float = -(STAND_START_X + TIER_DEPTH * float(TIER_COUNT_SIDE) - 1.2)
	fz = 40.0
	while fz <= TRACK_LENGTH + 20.0:
		_add_flag(root, Vector3(top_side_x, top_side_y, fz), 4.6, BANNER_COLORS[(fi * 3 + 1) % BANNER_COLORS.size()], pole_mat, fi)
		fi += 1
		fz += 90.0

	for k in 8:
		_add_flag(root, Vector3(-(STAND_START_X + TIER_DEPTH * float(TIER_COUNT_SIDE)) - 0.2, 12.5, 60.0 + float(k) * 125.0),
			6.5, BANNER_COLORS[(k * 5) % BANNER_COLORS.size()], pole_mat, 100 + k)


func _add_flag(root: Node3D, base_pos: Vector3, pole_height: float, color: Color, pole_mat: Material, idx: int) -> void:
	_cyl(root, base_pos + Vector3(0, pole_height * 0.5, 0), 0.09, pole_height, pole_mat, "FlagPole_%d" % idx)
	var pivot := Node3D.new()
	pivot.name = "FlagPivot_%d" % idx
	pivot.position = base_pos + Vector3(0, pole_height - 0.15, 0)
	root.add_child(pivot)
	_box(pivot, Vector3(0, -0.75, 1.35), Vector3(0.06, 1.35, 2.6), lit(color, 0.8), "Cloth", false)
	_box(pivot, Vector3(0, -0.75, 1.35), Vector3(0.08, 0.30, 2.6), lit(Color(0.97, 0.97, 0.97), 0.8), "ClothStripe", false)
	_flag_pivots.append({"node": pivot, "phase": float(idx) * 0.7, "base": pivot.rotation})


# ── 9) 대형 전광판 (LIVE + 경주명 + 1위 + 남은 거리) ─────────

func _build_scoreboard() -> void:
	var sx: float = 60.0
	var sy: float = 27.5
	var sz: float = 930.0
	var root := Node3D.new()
	root.name = "Scoreboard"
	add_child(root)
	var board := lit(Color(0.03, 0.05, 0.13), 0.5)
	var frame := lit(Color(0.86, 0.87, 0.90), 0.5)
	var leg := lit(Color(0.55, 0.58, 0.63), 0.5, 0.2)

	_box(root, Vector3(sx, sy, sz), Vector3(1.2, 13.5, 26.0), board, "ScoreboardBody")
	_box(root, Vector3(sx - 0.1, sy + 7.0, sz), Vector3(1.5, 0.5, 27.0), frame, "ScoreboardFrameTop")
	_box(root, Vector3(sx - 0.1, sy - 7.0, sz), Vector3(1.5, 0.5, 27.0), frame, "ScoreboardFrameBottom")
	_box(root, Vector3(sx - 0.1, sy, sz - 13.2), Vector3(1.5, 14.5, 0.5), frame, "ScoreboardFrameL")
	_box(root, Vector3(sx - 0.1, sy, sz + 13.2), Vector3(1.5, 14.5, 0.5), frame, "ScoreboardFrameR")
	_cyl(root, Vector3(sx - 0.6, 10.5, sz - 7.0), 0.6, 21.0, leg, "ScoreboardLeg1")
	_cyl(root, Vector3(sx - 0.6, 10.5, sz + 7.0), 0.6, 21.0, leg, "ScoreboardLeg2")

	# 화면은 -X(카메라 쪽)를 향해 → Label3D rot_y = -90°
	var tx: float = sx - 0.68
	_label(root, Vector3(tx, sy + 5.2, sz - 8.2), -90.0, "● LIVE", Color(1, 0.25, 0.22), 1.9, "SB_Live")
	_label(root, Vector3(tx, sy + 5.2, sz + 0.5), -90.0, "제1회 헤이루저 월드컵", Color(1, 0.96, 0.80), 1.35, "SB_Sub")
	scoreboard_title = _label(root, Vector3(tx, sy + 1.6, sz), -90.0, "제1회 헤이루저 월드컵", Color(0.92, 0.96, 1.0), 1.75, "SB_LiveLine")
	scoreboard_leader = _label(root, Vector3(tx, sy - 1.6, sz), -90.0, "1위 —", Color(1, 0.85, 0.25), 1.9, "SB_Leader")
	scoreboard_distance = _label(root, Vector3(tx, sy - 4.8, sz), -90.0, "남은 거리 1000m", Color(1, 1, 1), 1.45, "SB_Distance")
	_box(root, Vector3(tx - 0.05, sy + 6.5, sz), Vector3(0.1, 0.25, 22.0), lit(Color(0.9, 0.12, 0.12), 0.6), "SB_LiveBar", false)


func update_scoreboard(leader_text: String, remaining_meters: float, live: bool) -> void:
	if scoreboard_leader != null:
		scoreboard_leader.text = leader_text
	if scoreboard_distance != null:
		var m: int = int(ceil(max(0.0, remaining_meters)))
		scoreboard_distance.text = "남은 거리 %dm" % m
	if scoreboard_title != null:
		scoreboard_title.text = "제1회 헤이루저 월드컵" if live else "경기 종료"


# ── 10) 투광등 + 조명 ───────────────────────────────────────

func _build_floodlights_and_lights() -> void:
	var root := Node3D.new()
	root.name = "Floodlights"
	add_child(root)
	var pole_mat := lit(Color(0.58, 0.61, 0.66), 0.5, 0.25)
	var lamp_mat := unlit(Color(1.0, 0.97, 0.82))

	for s in [-1, 1]:
		var sf: float = float(s)
		for k in 3:
			var z: float = 140.0 + float(k) * 360.0
			var x: float = sf * 66.0
			_cyl(root, Vector3(x, 17.0, z), 0.45, 34.0, pole_mat, "LightTower")
			_box(root, Vector3(x - sf * 1.6, 34.2, z), Vector3(5.5, 2.4, 0.5), lamp_mat, "LightLamp", false)
			_box(root, Vector3(x - sf * 0.8, 34.2, z), Vector3(2.0, 0.3, 0.3), pole_mat, "LightLampArm", false)


# ── 11) 뭉게구름 ─────────────────────────────────────────────

func _build_clouds() -> void:
	var root := Node3D.new()
	root.name = "Clouds"
	add_child(root)
	var cloud := unlit(Color(0.98, 0.99, 1.0, 1.0))
	var crng := RandomNumberGenerator.new()
	crng.seed = 20261226 + 99
	for _c in 13:
		var cx: float = -300.0 + crng.randf() * 600.0
		var cy: float = 115.0 + crng.randf() * 60.0
		var cz: float = -200.0 + crng.randf() * 1500.0
		var puffs: int = 4 + crng.randi_range(0, 2)
		for _p in puffs:
			var ox: float = (crng.randf() - 0.5) * 95.0
			var oy: float = (crng.randf() - 0.5) * 16.0
			var oz: float = (crng.randf() - 0.5) * 55.0
			var w: float = 55.0 + crng.randf() * 55.0
			var h: float = 16.0 + crng.randf() * 12.0
			_ball(root, Vector3(cx + ox, cy + oy, cz + oz), Vector3(w, h, w * 0.72), cloud, "CloudPuff", 10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ── 매 프레임: 깃발 살랑 + 플래시 점광원 ─────────────────────

func _process(delta: float) -> void:
	if not built:
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	for i in _flag_pivots.size():
		var f: Dictionary = _flag_pivots[i]
		var node: Node3D = f.node
		var ph: float = float(f.phase)
		node.rotation = Vector3(sin(t * 1.9 + ph) * 0.07, sin(t * 1.3 + ph) * 0.22 * (0.5 + crowd_excitement), sin(t * 2.4 + ph) * 0.05)
	if _flash_light != null:
		_flash_light_timer -= delta
		if _flash_light_timer <= 0.0:
			_flash_light_timer = _rng.randf_range(0.10, 0.35)
			if _rng.randf() < 0.35 + 0.45 * crowd_excitement:
				_flash_light.position = Vector3(_rng.randf_range(33.0, 50.0), _rng.randf_range(7.0, 15.0), _rng.randf_range(-10.0, 1040.0))
				_flash_light.light_energy = _rng.randf_range(2.0, 5.0)
			else:
				_flash_light.light_energy = 0.0
		else:
			_flash_light.light_energy = move_toward(_flash_light.light_energy, 0.0, delta * 40.0)
