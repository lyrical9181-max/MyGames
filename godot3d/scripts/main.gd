extends Node
## 헤이루저 3D — 전체 흐름 오케스트레이터 (씬 루트).
##
##   인트로 카메라 → 카운트다운(3·2·1·GO!) → 출발(벨 + opening 해설 + 발굽/함성 루프)
##   → 필살기: [컷신 오버레이(.ogv) + 폭주 해설(절대 안 끊김!)] → 시뮬레이션 재개 → 폭풍 가속(2~4명 추월)
##   + 카메라 휩팬·줌 → 결승선 150m 전 포토피니시 + 슬로모션 → 완주 → 결과 화면(HEY LOSER!) → 다시하기
##
## scenes/main.tscn 의 루트 노드에 이 스크립트가 붙어 있고, 나머지(경기장·주자·카메라·HUD·5채널 오디오·컷신)
## 는 전부 _ready() 에서 코드로 자동 조립된다.

enum Phase { BOOT, COUNTDOWN, RACING, CUTSCENE, RESULT }

const COUNTDOWN_STEP := 0.85
const CUTSCENE_MIN_GAP := 2.4      # v4.0: 경주 1.5배 가속에 맞춰 컷신 간격도 조정 (기존 3.6s × 1/1.5)
const MAX_CUTSCENES_PER_RACE := 4

var phase: int = Phase.BOOT

var engine: RaceEngine = null
var track: TrackBuilder = null
var audio: BroadcastAudio = null
var cam: RaceCamera = null
var hud: RaceHUD = null
var cutscene: CutsceneOverlay = null
var racers: Array = []

var use_fixed_seed: bool = false
var fixed_seed: int = RaceEngine.DEFAULT_SEED
var auto_start: bool = true

var _played_cutscene: Dictionary = {}
var _cutscene_count: int = 0
var _last_cutscene_race_time: float = -99.0
var _dabi_pen_voice_played: bool = false
var _result_shown_at: float = 0.0
var _restart_serial: int = 0
var _scoreboard_timer: float = 0.0
var _hud_timer: float = 0.0
var _rank_buffer: Array = []
var _clock: float = 0.0
var _initialized: bool = false
var _tex_cache: Dictionary = {}
# v4.0 스마트 중계 (선두권 변동/빈 구간 자동 해설)
var _auto_comment_timer: float = 0.0
var _auto_comment_toggle: int = 0
var _smart_comment_hits: int = 0


func _ready() -> void:
	setup_all()
	if auto_start:
		request_restart()


## 필요한 오브젝트/컴포넌트/참조를 전부 보장한다 (씬은 이 스크립트 하나뿐이어도 동작).
func setup_all() -> void:
	if _initialized:
		return
	_initialized = true
	_rank_buffer.resize(RacerCatalog.count())

	# 1) 엔진
	engine = RaceEngine.new()
	engine.name = "RaceEngine"
	engine.use_fixed_seed = use_fixed_seed
	engine.fixed_seed = fixed_seed
	add_child(engine)

	# 2) 5채널 독립 오디오
	audio = BroadcastAudio.new()
	audio.name = "BroadcastAudio"
	add_child(audio)
	audio.setup()

	# 3) 3D 경기장
	track = TrackBuilder.new()
	track.name = "Track"
	add_child(track)
	track.build_if_needed()

	# 4) 중계 카메라
	cam = RaceCamera.new()
	cam.name = "RaceCamera"
	add_child(cam)

	# 5) 주자 8명
	var racers_root := Node3D.new()
	racers_root.name = "Racers"
	add_child(racers_root)
	racers.clear()
	for i in RacerCatalog.count():
		var rv := RacerVisual.new()
		racers_root.add_child(rv)
		rv.setup(i, engine, track, cam)
		racers.append(rv)
	cam.setup(engine, racers)
	cam.reset_to_intro(true)

	# 6) HUD
	hud = RaceHUD.new()
	hud.name = "RaceHUD"
	add_child(hud)
	hud.setup()
	hud.restart_requested.connect(request_restart)
	hud.mute_toggle_requested.connect(toggle_mute)
	hud.set_muted(audio.muted)

	# 7) 컷신 오버레이
	cutscene = CutsceneOverlay.new()
	cutscene.name = "CutsceneOverlay"
	add_child(cutscene)
	cutscene.setup(audio)
	cutscene.cutscene_finished.connect(_handle_cutscene_done)

	# 8) 엔진 시그널
	engine.ultimate_triggered.connect(_handle_ultimate)
	engine.penalty_triggered.connect(_handle_penalty)
	engine.rank_changed.connect(_handle_rank_changed)
	engine.racer_finished.connect(_handle_racer_finished)
	engine.race_complete.connect(_handle_race_complete)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_M:
			toggle_mute()
		elif kc == KEY_R:
			request_restart()
		elif phase == Phase.RESULT and _clock - _result_shown_at > 0.8 and (kc == KEY_SPACE or kc == KEY_ENTER):
			request_restart()


# ── 레이스 시작 / 재시작 ─────────────────────────────────────

func request_restart() -> void:
	if not _initialized:
		setup_all()
	_restart_serial += 1
	var serial: int = _restart_serial
	_run_restart(serial)


func _run_restart(serial: int) -> void:
	cutscene.hide_immediate()
	engine.stop_race()
	engine.set_paused(false)
	audio.reset_for_new_race()
	hud.hide_result()
	hud.hide_countdown()
	for r in racers:
		(r as RacerVisual).reset_visual()
	cam.reset_to_intro(true)
	track.set_crowd_excitement(0.30)
	_played_cutscene.clear()
	_cutscene_count = 0
	_last_cutscene_race_time = -99.0
	_dabi_pen_voice_played = false
	_scoreboard_timer = 0.0
	_hud_timer = 0.0
	_auto_comment_timer = 0.0
	_auto_comment_toggle = 0
	_smart_comment_hits = 0
	phase = Phase.COUNTDOWN

	await get_tree().process_frame
	if serial != _restart_serial or not is_inside_tree():
		return

	for n in [3, 2, 1]:
		var col: Color = Color(1.0, 0.86, 0.3) if n == 1 else Color(1, 1, 1)
		hud.show_countdown(str(n), col, COUNTDOWN_STEP)
		audio.play_countdown_tick()
		await get_tree().create_timer(COUNTDOWN_STEP).timeout
		if serial != _restart_serial or not is_inside_tree():
			return

	hud.show_countdown("GO!", Color(1.0, 0.88, 0.25), 0.85)
	_begin_race_now()
	await get_tree().create_timer(0.5).timeout
	if serial != _restart_serial or not is_inside_tree():
		return
	hud.hide_countdown()


func _begin_race_now() -> void:
	engine.begin_race(fixed_seed if use_fixed_seed else -1)
	engine.playback_speed = 1.0
	_auto_comment_timer = 0.0
	_auto_comment_toggle = 0
	audio.play_start_bell()
	audio.play_opening()
	audio.start_loops()
	cam.on_race_started()
	phase = Phase.RACING


# ── 엔진 시그널 핸들러 ───────────────────────────────────────

func _cutout_texture(racer: Dictionary) -> Texture2D:
	var key: String = str(racer.character_art_key)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path: String = "res://assets/characters/%s_cutout.png" % key
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_tex_cache[key] = tex
	return tex


func _handle_ultimate(racer: Dictionary, ev: RaceEventData) -> void:
	hud.show_ultimate_banner(racer, ev)
	cam.focus_ultimate(ev.racer_index, ev.duration)

	var race_t: float = engine.race_time
	var gap_ok: bool = (race_t - _last_cutscene_race_time) >= CUTSCENE_MIN_GAP
	var once_ok: bool = not _played_cutscene.has(str(racer.id))
	var can_cutscene: bool = cutscene != null and gap_ok and once_ok and _cutscene_count < MAX_CUTSCENES_PER_RACE

	if can_cutscene:
		phase = Phase.CUTSCENE
		_played_cutscene[str(racer.id)] = true
		_cutscene_count += 1
		_last_cutscene_race_time = race_t

		# ★ 컷신 동안 레이스 시뮬레이션만 멈춘다. 해설은 채널 1에서 계속 흐른다.
		engine.set_paused(true)
		audio.on_cutscene_started()
		audio.play_ultimate_commentary(racer)
		audio.play_ult_boom()
		cam.shake(0.18, 0.4)

		cutscene.play(
			str(racer.cutscene_key),
			str(racer.skill_name),
			"%d번 %s" % [int(racer.number), str(racer.display_name)],
			_cutout_texture(racer),
			racer.accent_color)
	else:
		audio.play_ult_boom()
		cam.shake(0.12, 0.32)
		# 컷신을 못 띄우는 필살기도 해설은 반드시 연결 (채널이 비면 바로, 말 중이면 끝나는 대로)
		if audio.queue_commentary(str(racer.commentary_key), 80, 1.0, 1.0):
			_smart_comment_hits += 1


func _handle_cutscene_done() -> void:
	audio.on_cutscene_ended()
	if phase == Phase.CUTSCENE:
		phase = Phase.RACING
		engine.set_paused(false)


func _handle_penalty(racer: Dictionary, ev: RaceEventData) -> void:
	hud.show_penalty_banner(racer, ev)
	cam.shake(0.05, 0.2)
	audio.play_penalty_buzz()
	if str(racer.id) == "dabi" and not _dabi_pen_voice_played and str(racer.penalty_voice_key) != "":
		_dabi_pen_voice_played = true
		audio.play_penalty_commentary(racer)
		_smart_comment_hits += 1
	elif str(racer.penalty_voice_key) != "":
		if not _dabi_pen_voice_played:
			_dabi_pen_voice_played = true
			audio.play_penalty_commentary(racer)
			_smart_comment_hits += 1
	else:
		# 패널티 전용 음성이 없는 선수 → 해당 선수의 해설 mp3 를 우선 큐잉해서 바로 연결
		if audio.queue_commentary(str(racer.commentary_key), 60, 0.92, 1.5):
			_smart_comment_hits += 1


## v4.0 스마트 중계: 선두 교체 / 선두권(1~2위) 진입·이탈 순간에 해당 선수 해설 mp3 우선 큐잉
func _handle_rank_changed(racer: Dictionary, old_rank: int, new_rank: int) -> void:
	if phase != Phase.RACING or audio == null or engine == null:
		return
	if not engine.is_running or engine.is_paused:
		return
	var key: String = str(racer.commentary_key)
	if new_rank == 1 and old_rank > 1:
		# 선두 교체!
		if audio.queue_commentary(key, 30, 1.0, 2.0):
			_smart_comment_hits += 1
	elif new_rank == 2 and old_rank > 2:
		# 선두권(2위) 진입!
		if audio.queue_commentary(key, 20, 0.95, 2.0):
			_smart_comment_hits += 1
	elif old_rank <= 2 and new_rank > 2:
		# 선두권에서 밀려남 → 지금 선두 해설로 이어 붙이기
		var order: Array = engine.get_rank_order()
		if order.size() > 0:
			var leader: Dictionary = RacerCatalog.by_index(int(order[0]))
			if audio.queue_commentary(str(leader.commentary_key), 15, 1.0, 2.0):
				_smart_comment_hits += 1


## 매 프레임: 해설 큐 소진 + 달리는 내내 빈 구간이 0.3초 넘으면 선두권 선수 해설 자동 연결
func _update_smart_commentary(delta: float) -> void:
	if audio == null:
		return
	audio.update_commentary(delta)
	if phase != Phase.RACING or engine == null or engine.simulation == null:
		return
	if engine.race_time < 0.5 or not engine.is_running or engine.is_paused:
		return
	if audio.is_commentary_playing() or audio.queue_size() > 0:
		return
	_auto_comment_timer -= delta
	if _auto_comment_timer > 0.0:
		return
	_auto_comment_timer = 0.30
	var order: Array = engine.get_rank_order()
	if order.size() < 3:
		return
	# 선두→2위→3위 순환하며 쿨다운에 걸리지 않는 첫 선수를 해설
	for k in 3:
		var idx: int = (_auto_comment_toggle + k) % 3
		var ri: int = int(order[idx])
		var rc: Dictionary = RacerCatalog.by_index(ri)
		if audio.queue_commentary(str(rc.commentary_key), 5, 0.92, 4.0):
			_auto_comment_toggle = (idx + 1) % 3
			_smart_comment_hits += 1
			return


func _handle_racer_finished(_racer: Dictionary, rank: int) -> void:
	if rank == 1:
		cam.shake(0.08, 0.3)


func _handle_race_complete(_final_order: Array) -> void:
	phase = Phase.RESULT
	_result_shown_at = _clock
	engine.playback_speed = 1.0
	audio.stop_loops()
	audio.clear_commentary_queue()
	audio.play_finish_fanfare()
	audio.play_finish_loser()
	hud.hide_countdown()
	hud.show_result(engine.simulation)
	cam.on_race_complete()


func toggle_mute() -> void:
	var muted: bool = audio.toggle_mute()
	hud.set_muted(muted)


# ── 매 프레임 ────────────────────────────────────────────────

func _process(delta: float) -> void:
	_clock += delta
	if not _initialized:
		return

	# 1) 레이스 진행 (슬로모션은 카메라가 요청한 배속)
	if phase == Phase.RACING:
		engine.playback_speed = cam.requested_time_scale()
		engine.tick(delta)

	# 2) 주자 연출 + 카메라 (모든 페이즈에서 항상 부드럽게)
	for r in racers:
		(r as RacerVisual).update_visual(delta)
	cam.update_camera(delta)

	# 3) 관중 들뜸 · 오디오 믹스 · HUD · 전광판
	var sim: RaceSimulation = engine.simulation
	if sim == null:
		return
	var t: float = engine.race_time
	var rank_count: int = engine.fill_rank_order(_rank_buffer)
	var leader: int = int(_rank_buffer[0]) if rank_count > 0 else 0
	var leader_pos: float = sim.position_at(leader, t)
	var progress: float = clampf(leader_pos / RaceSimulation.TRACK, 0.0, 1.0)
	var tension: float = clampf((progress - 0.50) / 0.45, 0.0, 1.0)

	# 관중 들뜸: 경기 내내 흥분 → 결승선에 가까울수록 점프 폭·속도 2배
	var excite: float
	if phase == Phase.RESULT:
		excite = 0.15
	else:
		excite = clampf(0.30 + 0.70 * pow(tension, 0.8), 0.0, 1.0)
	track.set_crowd_excitement(excite)

	var leader_speed: float = 0.0
	if t > 0.12:
		leader_speed = (leader_pos - sim.position_at(leader, t - 0.12)) / 0.12
	var running: bool = phase == Phase.RACING or phase == Phase.CUTSCENE
	audio.update_mix(leader_speed if running else 0.0, tension, running, delta)
	_update_smart_commentary(delta)

	# HUD (0.1초마다)
	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = 0.1
		hud.update_top(t, maxf(0.0, RaceSimulation.TRACK - leader_pos), "")
		hud.set_ranks(_rank_buffer)

	# 전광판 (0.2초마다)
	_scoreboard_timer -= delta
	if _scoreboard_timer <= 0.0:
		_scoreboard_timer = 0.2
		var lr: Dictionary = sim.racers[leader]
		track.update_scoreboard("1위  %d번 %s" % [int(lr.number), str(lr.display_name)], maxf(0.0, RaceSimulation.TRACK - leader_pos), phase != Phase.RESULT)
