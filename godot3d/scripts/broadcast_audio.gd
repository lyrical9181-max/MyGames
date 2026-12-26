class_name BroadcastAudio
extends Node
## 5채널 독립 방송 오디오 — 컷신 중에도 폭주 해설이 절대 안 끊기게!
##   채널 1  Commentary  폭주 캐스터 + 무덤덤 해설 mp3 (vol 1.0, 최우선 — 절대 덕킹하지 않는다)
##   채널 2  Cutscene    필살기 컷신 오디오 (vol 0.28)
##   채널 3  HoofLoop    발굽 소리 루프 (선두 속도에 따라 피치·볼륨)
##   채널 4  CrowdLoop   관중 함성 루프 (결승선에 가까울수록 상승)
##   채널 5  SFX         출발벨 · 쾅 · 팡파르 (원샷)

const COMMENTARY_VOL := 1.0
const CUTSCENE_VOL := 0.28

var commentary_player: AudioStreamPlayer = null
var cutscene_player: AudioStreamPlayer = null
var hoof_player: AudioStreamPlayer = null
var crowd_player: AudioStreamPlayer = null
var sfx_player: AudioStreamPlayer = null

var muted: bool = false
var _ready_done: bool = false

var _commentary: Dictionary = {}
var _hoof_stream: AudioStream = null
var _crowd_stream: AudioStream = null
var _bell_stream: AudioStream = null
var _boom_stream: AudioStream = null
var _fanfare_stream: AudioStream = null

# ── v4.0 스마트 중계 큐 (우선순위 큐로 빈 구간을 줄인다) ──────────────
var commentary_clock: float = 0.0
var _queue: Array = []              # {key, priority, volume, seq, stamp}
var _queue_seq: int = 0
var _key_last_clock: Dictionary = {}  # key → 마지막 재생 시각(쿨다운)
var _commentary_started_clock: float = -999.0
var _commentary_started_len: float = 0.0
var commentary_play_count: int = 0
var commentary_keys_log: Array = []
var commentary_queue_count: int = 0


func setup() -> void:
	if _ready_done:
		return
	_ready_done = true

	# --- 클립 로드 ---
	for key in RacerCatalog.commentary_keys():
		var path: String = "res://assets/audio/commentary/%s.mp3" % key
		if ResourceLoader.exists(path):
			_commentary[key] = load(path)
		else:
			push_warning("[BroadcastAudio] 해설 클립을 찾을 수 없음: " + path)

	_hoof_stream = _load_loop("res://assets/audio/sfx/hoof_loop.wav")
	_crowd_stream = _load_loop("res://assets/audio/sfx/crowd_loop.wav")
	_bell_stream = _load_stream("res://assets/audio/sfx/start_bell.wav")
	_boom_stream = _load_stream("res://assets/audio/sfx/ult_boom.wav")
	_fanfare_stream = _load_stream("res://assets/audio/sfx/finish_fanfare.wav")

	# --- 5채널 독립 AudioStreamPlayer ---
	commentary_player = _make_player("CommentaryChannel", COMMENTARY_VOL, false)
	cutscene_player = _make_player("CutsceneChannel", CUTSCENE_VOL, false)
	hoof_player = _make_player("HoofLoopChannel", 0.0, true)
	crowd_player = _make_player("CrowdLoopChannel", 0.0, true)
	sfx_player = _make_player("SfxChannel", 1.0, false)

	hoof_player.stream = _hoof_stream
	crowd_player.stream = _crowd_stream
	cutscene_player.volume_db = _db(CUTSCENE_VOL)
	commentary_player.volume_db = _db(COMMENTARY_VOL)


func _make_player(node_name: String, linear_vol: float, loop: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.volume_db = _db(linear_vol)
	if loop:
		p.play()
		p.stream_paused = true
	add_child(p)
	return p


func _load_stream(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	push_warning("[BroadcastAudio] 클립 없음: " + path)
	return null


func _load_loop(path: String) -> AudioStream:
	var s: AudioStream = _load_stream(path)
	if s is AudioStreamWAV:
		var w: AudioStreamWAV = s
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * float(w.mix_rate))
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	return s


func _db(linear: float) -> float:
	return linear_to_db(maxf(linear, 0.0001))


# ── 채널 1: 해설 (최우선) ────────────────────────────────────

func get_commentary_clip(key: String) -> AudioStream:
	return _commentary.get(key, null)


func play_commentary(key: String, volume_scale: float = 1.0) -> void:
	if commentary_player == null:
		return
	var clip: AudioStream = get_commentary_clip(key)
	if clip == null:
		return
	commentary_player.stream = clip
	commentary_player.volume_db = _db(clampf(COMMENTARY_VOL * volume_scale, 0.0, 1.0))
	commentary_player.play()
	_key_last_clock[key] = commentary_clock
	_commentary_started_clock = commentary_clock
	_commentary_started_len = clip.get_length()
	commentary_play_count += 1
	commentary_keys_log.append(key)


## 채널 1 이 지금 말하고 있는 중인지
func is_commentary_playing() -> bool:
	return commentary_player != null and commentary_player.playing


## 현재 해설 클립이 끝나기까지 남은 시간(초)
## (더미 오디오 드라이버(헤드리스)에서는 playback_position 이 멈춰 있을 수 있어 경과 시간도 함께 본다)
func commentary_remaining() -> float:
	if commentary_player == null or not commentary_player.playing:
		return 0.0
	var st: AudioStream = commentary_player.stream
	if st == null:
		return 0.0
	var length: float = maxf(_commentary_started_len, st.get_length())
	var pos: float = maxf(commentary_player.get_playback_position(), commentary_clock - _commentary_started_clock)
	return maxf(0.0, length - pos)


func queue_size() -> int:
	return _queue.size()


func clear_commentary_queue() -> void:
	_queue.clear()


## 우선순위 큐에 해설을 넣는다. (높은 priority 가 먼저, 같은 우선순위는 먼저 넣은 순)
## 반환 = 실제로 큐에 들어갔는지 (쿨다운/중복/없는 클립이면 false)
func queue_commentary(key: String, priority: int = 10, volume_scale: float = 1.0, cooldown: float = 3.0) -> bool:
	if key == "" or not _commentary.has(key):
		return false
	if commentary_clock - float(_key_last_clock.get(key, -999.0)) < cooldown:
		return false
	for q in _queue:
		if str(q.key) == key:
			if int(q.priority) >= priority:
				return false
			q.priority = priority
			q.volume = maxf(float(q.volume), volume_scale)
			return true
	_queue.append({"key": key, "priority": priority, "volume": volume_scale, "seq": _queue_seq, "stamp": commentary_clock})
	_queue_seq += 1
	commentary_queue_count += 1
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.priority) != int(b.priority):
			return int(a.priority) > int(b.priority)
		return int(a.seq) < int(b.seq))
	return true


## 즉시 재생(필살기·패널티 음성 등 최우선) — 낮은 우선순위 대기 항목은 버린다
func play_commentary_priority(key: String, volume_scale: float = 1.0) -> void:
	_drop_queue_below(50)
	play_commentary(key, volume_scale)


func _drop_queue_below(min_priority: int) -> void:
	var keep: Array = []
	for q in _queue:
		if int(q.priority) >= min_priority:
			keep.append(q)
	_queue = keep


## 매 프레임 호출: 해설이 비었으면 큐에서 다음 클립을 이어서 재생
func update_commentary(dt: float) -> void:
	commentary_clock += dt
	if commentary_player == null:
		return
	if commentary_player.playing and commentary_remaining() > 0.015:
		return
	while _queue.size() > 0:
		var item: Dictionary = _queue.pop_front()
		var key: String = str(item.key)
		var prio: int = int(item.priority)
		# 오래된 선두권 변동 해설은 지금은 묵어서 건너뛴다 (필살기·패널티 반응은 유지)
		if prio < 50 and commentary_clock - float(item.stamp) > 2.2:
			continue
		play_commentary(key, float(item.volume))
		return


func stop_commentary() -> void:
	if commentary_player != null:
		commentary_player.stop()


func play_opening() -> void:
	play_commentary("opening")


func play_ultimate_commentary(racer: Dictionary) -> void:
	play_commentary_priority(str(racer.commentary_key), 1.0)


func play_penalty_commentary(racer: Dictionary) -> void:
	var key: String = str(racer.penalty_voice_key)
	if key != "":
		play_commentary_priority(key, 0.95)


func play_finish_loser() -> void:
	play_commentary("finish_loser")


# ── 채널 2: 컷신 오디오 ──────────────────────────────────────

func play_cutscene_audio(cutscene_key: String) -> void:
	if cutscene_player == null:
		return
	var path: String = "res://assets/cutscenes/audio/%s.ogg" % cutscene_key
	if ResourceLoader.exists(path):
		cutscene_player.stream = load(path)
		cutscene_player.volume_db = _db(CUTSCENE_VOL)
		cutscene_player.play()


func stop_cutscene_audio() -> void:
	if cutscene_player != null:
		cutscene_player.stop()


## 컷신 시작: 컷신 채널만 0.28 로, 해설 채널은 1.0 그대로 유지(끊김 0%)
func on_cutscene_started() -> void:
	if cutscene_player != null:
		cutscene_player.volume_db = _db(CUTSCENE_VOL)
	if commentary_player != null:
		commentary_player.volume_db = _db(COMMENTARY_VOL)


func on_cutscene_ended() -> void:
	stop_cutscene_audio()
	if commentary_player != null:
		commentary_player.volume_db = _db(COMMENTARY_VOL)


# ── 채널 5: SFX ──────────────────────────────────────────────

func _play_sfx(stream: AudioStream, volume_scale: float = 1.0, pitch: float = 1.0) -> void:
	if sfx_player == null or stream == null:
		return
	sfx_player.stream = stream
	sfx_player.volume_db = _db(volume_scale)
	sfx_player.pitch_scale = pitch
	sfx_player.play()


func play_start_bell() -> void:
	_play_sfx(_bell_stream, 1.0)


func play_ult_boom() -> void:
	_play_sfx(_boom_stream, 1.0)


func play_finish_fanfare() -> void:
	_play_sfx(_fanfare_stream, 1.0)


func play_penalty_buzz() -> void:
	_play_sfx(_bell_stream, 0.35, 0.8)


func play_countdown_tick() -> void:
	_play_sfx(_bell_stream, 0.45, 1.25)


# ── 채널 3/4: 루프 ───────────────────────────────────────────

func start_loops() -> void:
	if hoof_player != null:
		hoof_player.stream_paused = false
		hoof_player.volume_db = _db(0.0)
		if not hoof_player.playing:
			hoof_player.play()
	if crowd_player != null:
		crowd_player.stream_paused = false
		crowd_player.volume_db = _db(0.0)
		if not crowd_player.playing:
			crowd_player.play()


func stop_loops() -> void:
	if hoof_player != null:
		hoof_player.stream_paused = true
		hoof_player.volume_db = _db(0.0)
		hoof_player.stop()
	if crowd_player != null:
		crowd_player.stream_paused = true
		crowd_player.volume_db = _db(0.0)
		crowd_player.stop()


## 매 프레임 오디오 믹스 (발굽 피치/볼륨 + 관중 함성)
func update_mix(leader_speed_mps: float, tension01: float, running: bool, udt: float) -> void:
	if hoof_player != null and hoof_player.stream != null:
		var cur_hoof: float = db_to_linear(hoof_player.volume_db) if hoof_player.volume_db > -70.0 else 0.0
		var target_hoof: float = 0.0
		if running:
			target_hoof = lerpf(0.10, 0.42, clampf(leader_speed_mps / 90.0, 0.0, 1.0))
			hoof_player.pitch_scale = clampf(0.85 + leader_speed_mps / 80.0, 0.75, 1.9)
		cur_hoof = move_toward(cur_hoof, target_hoof, udt * 0.9)
		hoof_player.volume_db = _db(cur_hoof) if cur_hoof > 0.0005 else -80.0
	if crowd_player != null and crowd_player.stream != null:
		var cur_crowd: float = db_to_linear(crowd_player.volume_db) if crowd_player.volume_db > -70.0 else 0.0
		var target_crowd: float = 0.0
		if running:
			target_crowd = lerpf(0.10, 0.52, pow(clampf(tension01, 0.0, 1.0), 1.3))
		cur_crowd = move_toward(cur_crowd, target_crowd, udt * 0.45)
		crowd_player.volume_db = _db(cur_crowd) if cur_crowd > 0.0005 else -80.0


# ── 음소거 / 리셋 ────────────────────────────────────────────

func set_muted(value: bool) -> void:
	muted = value
	AudioServer.set_bus_mute(0, muted)


func toggle_mute() -> bool:
	set_muted(not muted)
	return muted


func reset_for_new_race() -> void:
	stop_commentary()
	stop_cutscene_audio()
	if sfx_player != null:
		sfx_player.stop()
	stop_loops()
	if hoof_player != null:
		hoof_player.pitch_scale = 1.0
	# 스마트 중계 큐/쿨다운 초기화
	_queue.clear()
	_key_last_clock.clear()
	commentary_clock = 0.0
	commentary_play_count = 0
	commentary_keys_log.clear()
	commentary_queue_count = 0
