class_name CutsceneOverlay
extends CanvasLayer
## 필살기 컷신 오버레이 — Ogg Theora(.ogv) VideoStreamPlayer + 스킬 타이틀 + 건너뛰기 버튼.
## 컷신 오디오는 5채널 방송 오디오의 CutsceneChannel(AudioStreamPlayer, vol 0.28)에서 재생되어
## 컷신 중에도 해설 채널(CommentaryChannel)이 절대 끊기지 않는다.

signal cutscene_finished

const VIDEO_W := 956.0
const VIDEO_H := 538.0

var root: Control = null
var dimmer: ColorRect = null
var panel: Panel = null
var video_player: VideoStreamPlayer = null
var fallback_box: TextureRect = null
var fallback_label: Label = null
var title_label: Label = null
var skip_btn: Button = null
var audio: BroadcastAudio = null

var _font: Font = null
var _playing: bool = false
var _elapsed: float = 0.0
var _duration: float = 3.0
var _current_key: String = ""
var _video_started: bool = false


func setup(audio_ref: BroadcastAudio = null) -> void:
	audio = audio_ref
	layer = 20
	_load_font()
	root = Control.new()
	root.name = "CutsceneRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	add_child(root)
	if _font != null:
		var theme := Theme.new()
		theme.default_font = _font
		root.theme = theme

	dimmer = ColorRect.new()
	dimmer.color = Color(0.0, 0.0, 0.0, 0.72)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dimmer)

	panel = Panel.new()
	panel.name = "CutscenePanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -490.0
	panel.offset_right = 490.0
	panel.offset_top = -300.0
	panel.offset_bottom = 300.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.08, 0.98)
	sb.border_color = Color(1.0, 0.84, 0.30, 1.0)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)

	video_player = VideoStreamPlayer.new()
	video_player.name = "CutsceneVideo"
	video_player.position = Vector2(12, 12)
	video_player.size = Vector2(VIDEO_W, VIDEO_H)
	video_player.expand = true
	video_player.volume_db = -80.0   # 오디오는 CutsceneChannel 에서 별도 재생
	video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video_player.finished.connect(_on_video_finished)
	panel.add_child(video_player)

	fallback_box = TextureRect.new()
	fallback_box.name = "FallbackTexture"
	fallback_box.position = Vector2(12, 12)
	fallback_box.size = Vector2(VIDEO_W, VIDEO_H)
	fallback_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fallback_box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fallback_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_box.visible = false
	panel.add_child(fallback_box)

	fallback_label = Label.new()
	fallback_label.name = "FallbackLabel"
	fallback_label.position = Vector2(12, 180)
	fallback_label.size = Vector2(VIDEO_W, 180)
	fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fallback_label.add_theme_font_size_override("font_size", 64)
	fallback_label.add_theme_color_override("font_color", Color(1, 0.92, 0.55))
	fallback_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	fallback_label.add_theme_constant_override("outline_size", 14)
	fallback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_label.visible = false
	panel.add_child(fallback_label)

	title_label = Label.new()
	title_label.name = "CutsceneTitle"
	title_label.position = Vector2(16, 552)
	title_label.size = Vector2(VIDEO_W, 42)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.60))
	title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title_label.add_theme_constant_override("outline_size", 8)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(title_label)

	skip_btn = Button.new()
	skip_btn.name = "SkipButton"
	skip_btn.text = "건너뛰기 >>"
	skip_btn.position = Vector2(812, 18)
	skip_btn.size = Vector2(160, 44)
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.add_theme_font_size_override("font_size", 20)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.08, 0.10, 0.22, 0.85)
	bsb.border_color = Color(1, 1, 1, 0.7)
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(10)
	skip_btn.add_theme_stylebox_override("normal", bsb)
	skip_btn.add_theme_stylebox_override("hover", bsb)
	skip_btn.add_theme_stylebox_override("pressed", bsb)
	skip_btn.add_theme_stylebox_override("focus", bsb)
	skip_btn.pressed.connect(_on_skip_pressed)
	panel.add_child(skip_btn)


func _load_font() -> void:
	var path := "res://assets/fonts/NotoSansKR-Bold.ttf"
	if ResourceLoader.exists(path):
		_font = load(path)


## cutscene_key: 'nyangmurabi' … / racer_label: "2번 냥무라비" / skill_name: "일섬!!"
func play(cutscene_key: String, skill_name: String, racer_label: String, fallback_tex: Texture2D, accent: Color) -> void:
	_current_key = cutscene_key
	_playing = true
	_elapsed = 0.0
	_duration = 2.9
	_video_started = false
	root.visible = true
	title_label.text = "%s — %s 필살기!!" % [racer_label, skill_name]
	title_label.add_theme_color_override("font_color", accent.lightened(0.45))

	video_player.stop()
	video_player.visible = false
	fallback_box.visible = false
	fallback_label.visible = false

	var vpath: String = "res://assets/cutscenes/%s.ogv" % cutscene_key
	var video_ok: bool = false
	if ResourceLoader.exists(vpath):
		var vs = load(vpath)
		if vs is VideoStream:
			var vstream: VideoStream = vs
			video_player.stream = vstream
			video_player.volume_db = -80.0
			video_player.play()
			video_player.visible = true
			video_ok = true
			_video_started = true
			# 모든 컷신은 960x540 · 24fps · 3.0초 (VideoStreamTheora 는 길이 조회 API 가 없어 고정값 사용)
			_duration = 2.95

	if not video_ok:
		# 영상 재생 실패 → 캐릭터 누끼 + 스킬명 대체 카드
		_duration = 2.6
		fallback_label.text = skill_name
		fallback_label.add_theme_color_override("font_color", accent.lightened(0.4))
		if fallback_tex != null:
			fallback_box.texture = fallback_tex
			fallback_box.visible = true
		else:
			fallback_label.visible = true

	if audio != null:
		audio.play_cutscene_audio(cutscene_key)


func _on_video_finished() -> void:
	if _playing:
		# 영상이 끝났으면 (최소 0.4초는 보여준 뒤) 종료
		if _elapsed >= 0.4:
			finish()
		else:
			_elapsed = maxf(_elapsed, _duration)


func _on_skip_pressed() -> void:
	finish()


func _unhandled_input(event: InputEvent) -> void:
	if not _playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_ESCAPE:
			finish()


func _process(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	if _elapsed >= _duration:
		finish()


func finish() -> void:
	if not _playing:
		return
	_playing = false
	root.visible = false
	if video_player != null:
		video_player.stop()
		video_player.stream = null
	if audio != null:
		audio.stop_cutscene_audio()
	cutscene_finished.emit()


## 재시작 시 즉시 정리 (시그널 없음)
func hide_immediate() -> void:
	_playing = false
	if root != null:
		root.visible = false
	if video_player != null:
		video_player.stop()
		video_player.stream = null
	if audio != null:
		audio.stop_cutscene_audio()


func is_playing() -> bool:
	return _playing
