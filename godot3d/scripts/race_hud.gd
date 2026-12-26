class_name RaceHUD
extends CanvasLayer
## TV 중계 HUD — 상단 ● LIVE · 제1회 헤이루저 월드컵 · 타이머 · 남은 거리 · 소리/다시하기 버튼
## 하단 실시간 순위 배지(1~8 미끄럼) · 필살기/패널티 배너 · 카운트다운 · 결과 화면(HEY LOSER!)

signal restart_requested
signal mute_toggle_requested

const GOLD := Color(1.0, 0.85, 0.28)
const RED := Color(1.0, 0.27, 0.24)
const WHITE := Color(1, 1, 1)
const DARK_BG := Color(0.03, 0.05, 0.13, 0.86)

var root: Control = null
var top_bar: ColorRect = null
var live_label: Label = null
var title_label: Label = null
var timer_label: Label = null
var remain_label: Label = null
var mute_btn: Button = null
var restart_btn: Button = null

var rank_root: Control = null
var _badges: Array = []          # [{ "panel": Panel, "rank": Label, "name": Label, "target_x": float }]
var _racer_rank: Array = [1, 2, 3, 4, 5, 6, 7, 8]

var ult_banner: Panel = null
var ult_label: Label = null
var ult_sub: Label = null
var penalty_banner: Panel = null
var penalty_label: Label = null

var countdown_label: Label = null
var _countdown_left: float = 0.0
var _countdown_total: float = 0.0

var result_overlay: ColorRect = null
var result_panel: PanelContainer = null
var result_title: Label = null
var result_winner: Label = null
var result_loser: Label = null
var _result_rows: Array = []
var _result_restart_btn: Button = null

var _ult_banner_time: float = 0.0
var _pen_banner_time: float = 0.0
var _muted: bool = false
var _ui_font: Font = null


func setup() -> void:
	layer = 10
	_load_font()
	root = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	if _ui_font != null:
		theme.default_font = _ui_font
	theme.default_font_size = 22
	root.theme = theme
	add_child(root)

	_build_top_bar()
	_build_rank_bar()
	_build_banners()
	_build_countdown()
	_build_result()


func _load_font() -> void:
	var path := "res://assets/fonts/NotoSansKR-Bold.ttf"
	if not ResourceLoader.exists(path):
		return
	var base: Font = load(path)
	if base is FontFile:
		var fv := FontVariation.new()
		fv.base_font = base
		var ts: TextServer = TextServerManager.get_primary_interface()
		if ts != null:
			var wght_tag: int = ts.name_to_tag("wght")
			fv.variation_opentype = { wght_tag: 700 }
		_ui_font = fv
	else:
		_ui_font = base


func _mk_label(parent: Node, text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _style_button(b: Button, bg: Color) -> void:
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var sb_hover: StyleBoxFlat = sb.duplicate()
	sb_hover.bg_color = bg.lightened(0.18)
	var sb_press: StyleBoxFlat = sb.duplicate()
	sb_press.bg_color = bg.darkened(0.2)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_press)
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))


# ── 상단 바 ──────────────────────────────────────────────────

func _build_top_bar() -> void:
	top_bar = ColorRect.new()
	top_bar.name = "TopBar"
	top_bar.color = DARK_BG
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = 0.0
	top_bar.offset_right = 0.0
	top_bar.offset_top = 0.0
	top_bar.offset_bottom = 66.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)

	live_label = _mk_label(top_bar, "● LIVE", 30, RED)
	live_label.position = Vector2(18, 8)
	live_label.size = Vector2(150, 50)

	title_label = _mk_label(top_bar, "제1회 헤이루저 월드컵", 26, Color(1.0, 0.95, 0.70), HORIZONTAL_ALIGNMENT_CENTER)
	title_label.anchor_left = 0.5
	title_label.anchor_right = 0.5
	title_label.anchor_top = 0.0
	title_label.anchor_bottom = 0.0
	title_label.offset_left = -280.0
	title_label.offset_right = 280.0
	title_label.offset_top = 8.0
	title_label.offset_bottom = 58.0

	timer_label = _mk_label(top_bar, "00.0초", 24, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	timer_label.anchor_left = 1.0
	timer_label.anchor_right = 1.0
	timer_label.anchor_top = 0.0
	timer_label.anchor_bottom = 0.0
	timer_label.offset_left = -590.0
	timer_label.offset_right = -420.0
	timer_label.offset_top = 10.0
	timer_label.offset_bottom = 56.0

	remain_label = _mk_label(top_bar, "남은 1000m", 22, Color(0.75, 0.92, 1.0), HORIZONTAL_ALIGNMENT_RIGHT)
	remain_label.anchor_left = 1.0
	remain_label.anchor_right = 1.0
	remain_label.anchor_top = 0.0
	remain_label.anchor_bottom = 0.0
	remain_label.offset_left = -415.0
	remain_label.offset_right = -250.0
	remain_label.offset_top = 10.0
	remain_label.offset_bottom = 56.0

	mute_btn = Button.new()
	mute_btn.name = "MuteButton"
	mute_btn.text = "소리 ON"
	mute_btn.anchor_left = 1.0
	mute_btn.anchor_right = 1.0
	mute_btn.anchor_top = 0.0
	mute_btn.anchor_bottom = 0.0
	mute_btn.offset_left = -240.0
	mute_btn.offset_right = -130.0
	mute_btn.offset_top = 12.0
	mute_btn.offset_bottom = 54.0
	mute_btn.add_theme_font_size_override("font_size", 20)
	_style_button(mute_btn, Color(0.15, 0.32, 0.62, 0.95))
	mute_btn.pressed.connect(func() -> void: mute_toggle_requested.emit())
	top_bar.add_child(mute_btn)

	restart_btn = Button.new()
	restart_btn.name = "RestartButton"
	restart_btn.text = "다시하기"
	restart_btn.anchor_left = 1.0
	restart_btn.anchor_right = 1.0
	restart_btn.anchor_top = 0.0
	restart_btn.anchor_bottom = 0.0
	restart_btn.offset_left = -120.0
	restart_btn.offset_right = -10.0
	restart_btn.offset_top = 12.0
	restart_btn.offset_bottom = 54.0
	restart_btn.add_theme_font_size_override("font_size", 20)
	_style_button(restart_btn, Color(0.72, 0.22, 0.20, 0.95))
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	top_bar.add_child(restart_btn)


# ── 하단 실시간 순위 배지 (1~8 미끄럼) ───────────────────────

func _build_rank_bar() -> void:
	rank_root = Control.new()
	rank_root.name = "RankBar"
	rank_root.anchor_left = 0.0
	rank_root.anchor_right = 1.0
	rank_root.anchor_top = 1.0
	rank_root.anchor_bottom = 1.0
	rank_root.offset_left = 0.0
	rank_root.offset_right = 0.0
	rank_root.offset_top = -92.0
	rank_root.offset_bottom = 0.0
	rank_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rank_root)

	var bg := ColorRect.new()
	bg.color = DARK_BG
	bg.anchor_left = 0.0
	bg.anchor_right = 1.0
	bg.anchor_top = 0.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_root.add_child(bg)

	for i in RacerCatalog.count():
		var rc: Dictionary = RacerCatalog.by_index(i)
		var badge := Panel.new()
		badge.name = "RankBadge_%d" % (i + 1)
		badge.size = Vector2(140, 68)
		badge.position = Vector2(40.0 + float(i) * 150.0, 12.0)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		var c: Color = rc.color
		sb.bg_color = c.darkened(0.18)
		sb.border_color = Color(1, 1, 1, 0.85)
		sb.border_width_left = 3
		sb.border_width_right = 3
		sb.border_width_top = 3
		sb.border_width_bottom = 3
		sb.corner_radius_top_left = 12
		sb.corner_radius_top_right = 12
		sb.corner_radius_bottom_left = 12
		sb.corner_radius_bottom_right = 12
		badge.add_theme_stylebox_override("panel", sb)
		rank_root.add_child(badge)

		var rank_l := _mk_label(badge, str(i + 1), 30, WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		rank_l.position = Vector2(4, 4)
		rank_l.size = Vector2(40, 60)
		var name_l := _mk_label(badge, "%d %s" % [int(rc.number), str(rc.display_name)], 19, WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		name_l.position = Vector2(44, 4)
		name_l.size = Vector2(94, 60)
		name_l.clip_text = true
		_badges.append({"panel": badge, "rank": rank_l, "name": name_l, "target_x": badge.position.x, "sb": sb})

	# 초기 순서 (1~8번 레인 순)
	var order: Array = []
	for i in RacerCatalog.count():
		order.append(i)
	set_ranks(order)


## order[0] = 1등 racerIndex …
func set_ranks(order: Array) -> void:
	for rank in order.size():
		var ri: int = int(order[rank])
		if ri < 0 or ri >= _racer_rank.size():
			continue
		_racer_rank[ri] = rank + 1
	for ri in _badges.size():
		var b: Dictionary = _badges[ri]
		var r: int = int(_racer_rank[ri])
		(b.rank as Label).text = str(r)
		var sb: StyleBoxFlat = b.sb
		var base_color: Color = RacerCatalog.by_index(ri).color
		if r == 1:
			sb.border_color = Color(1.0, 0.88, 0.3, 1.0)
			sb.set_border_width_all(5)
			sb.bg_color = base_color.lightened(0.05)
		else:
			sb.border_color = Color(1, 1, 1, 0.8)
			sb.set_border_width_all(3)
			sb.bg_color = base_color.darkened(0.18)
		(b.panel as Panel).add_theme_stylebox_override("panel", sb)


func _layout_rank_badges(dt: float) -> void:
	var n: int = _badges.size()
	var total_w: float = float(n) * 140.0 + float(n - 1) * 10.0
	var start_x: float = (rank_root.size.x - total_w) * 0.5
	var k: float = 1.0 - exp(-11.0 * dt)
	for ri in n:
		var b: Dictionary = _badges[ri]
		var r: int = int(_racer_rank[ri])
		var target_x: float = start_x + float(r - 1) * 150.0
		var p: Panel = b.panel
		p.position.x = lerpf(p.position.x, target_x, k)
		p.position.y = 12.0


func _tick_ranks(delta: float) -> void:
	if rank_root != null:
		_layout_rank_badges(delta)


# ── 필살기 · 패널티 배너 ─────────────────────────────────────

func _build_banners() -> void:
	ult_banner = Panel.new()
	ult_banner.name = "UltimateBanner"
	ult_banner.anchor_left = 0.5
	ult_banner.anchor_right = 0.5
	ult_banner.anchor_top = 0.0
	ult_banner.anchor_bottom = 0.0
	ult_banner.offset_left = -340.0
	ult_banner.offset_right = 340.0
	ult_banner.offset_top = 86.0
	ult_banner.offset_bottom = 168.0
	ult_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.66, 0.08, 0.95)
	sb.border_color = Color(1, 1, 1, 0.95)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(16)
	ult_banner.add_theme_stylebox_override("panel", sb)
	ult_banner.visible = false
	root.add_child(ult_banner)

	ult_label = _mk_label(ult_banner, "★ 필살기 폭주!", 34, Color(0.10, 0.05, 0.0), HORIZONTAL_ALIGNMENT_CENTER)
	ult_label.position = Vector2(10, 2)
	ult_label.size = Vector2(660, 48)
	ult_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.55))
	ult_sub = _mk_label(ult_banner, "", 22, Color(0.16, 0.08, 0.0), HORIZONTAL_ALIGNMENT_CENTER)
	ult_sub.position = Vector2(10, 46)
	ult_sub.size = Vector2(660, 30)
	ult_sub.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.4))
	ult_sub.add_theme_constant_override("outline_size", 3)

	penalty_banner = Panel.new()
	penalty_banner.name = "PenaltyBanner"
	penalty_banner.anchor_left = 0.5
	penalty_banner.anchor_right = 0.5
	penalty_banner.anchor_top = 0.0
	penalty_banner.anchor_bottom = 0.0
	penalty_banner.offset_left = -300.0
	penalty_banner.offset_right = 300.0
	penalty_banner.offset_top = 92.0
	penalty_banner.offset_bottom = 150.0
	penalty_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.80, 0.16, 0.16, 0.94)
	psb.border_color = Color(1, 1, 1, 0.9)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(14)
	penalty_banner.add_theme_stylebox_override("panel", psb)
	penalty_banner.visible = false
	root.add_child(penalty_banner)

	penalty_label = _mk_label(penalty_banner, "단점 발동!", 28, WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	penalty_label.position = Vector2(10, 4)
	penalty_label.size = Vector2(580, 46)


func show_ultimate_banner(racer: Dictionary, ev: RaceEventData) -> void:
	if ult_banner == null:
		return
	ult_banner.visible = true
	ult_label.text = "★ 필살기 폭주!  %d번 %s — %s" % [int(racer.number), str(racer.display_name), str(ev.title)]
	ult_sub.text = "폭풍 가속 x%.1f · 라이벌 %d명 돌파!!" % [float(ev.speed_multiplier), int(ev.target_passes)]
	_ult_banner_time = 2.0
	penalty_banner.visible = false
	_pen_banner_time = 0.0


func show_penalty_banner(racer: Dictionary, ev: RaceEventData) -> void:
	if penalty_banner == null:
		return
	penalty_banner.visible = true
	penalty_label.text = "%d번 %s — %s" % [int(racer.number), str(racer.display_name), str(ev.title)]
	_pen_banner_time = 1.6
	if not ult_banner.visible:
		penalty_banner.offset_top = 92.0
		penalty_banner.offset_bottom = 150.0


# ── 카운트다운 ───────────────────────────────────────────────

func _build_countdown() -> void:
	countdown_label = Label.new()
	countdown_label.name = "Countdown"
	countdown_label.text = "3"
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_label.add_theme_font_size_override("font_size", 170)
	countdown_label.add_theme_color_override("font_color", Color(1, 1, 1))
	countdown_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	countdown_label.add_theme_constant_override("outline_size", 22)
	countdown_label.anchor_left = 0.5
	countdown_label.anchor_right = 0.5
	countdown_label.anchor_top = 0.5
	countdown_label.anchor_bottom = 0.5
	countdown_label.offset_left = -260.0
	countdown_label.offset_right = 260.0
	countdown_label.offset_top = -150.0
	countdown_label.offset_bottom = 110.0
	countdown_label.pivot_offset = Vector2(260, 130)
	countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_label.visible = false
	root.add_child(countdown_label)


func show_countdown(text: String, color: Color, seconds: float) -> void:
	if countdown_label == null:
		return
	countdown_label.text = text
	countdown_label.add_theme_color_override("font_color", color)
	countdown_label.visible = true
	_countdown_left = seconds
	_countdown_total = maxf(seconds, 0.01)
	countdown_label.scale = Vector2(1.35, 1.35)
	countdown_label.modulate = Color(1, 1, 1, 1)


func hide_countdown() -> void:
	if countdown_label != null:
		countdown_label.visible = false
	_countdown_left = 0.0


# ── 결과 화면 ────────────────────────────────────────────────

func _build_result() -> void:
	result_overlay = ColorRect.new()
	result_overlay.name = "ResultOverlay"
	result_overlay.color = Color(0.0, 0.0, 0.0, 0.45)
	result_overlay.anchor_left = 0.0
	result_overlay.anchor_right = 1.0
	result_overlay.anchor_top = 0.0
	result_overlay.anchor_bottom = 1.0
	result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	result_overlay.visible = false
	root.add_child(result_overlay)

	result_panel = PanelContainer.new()
	result_panel.name = "ResultPanel"
	result_panel.anchor_left = 0.5
	result_panel.anchor_right = 0.5
	result_panel.anchor_top = 0.5
	result_panel.anchor_bottom = 0.5
	result_panel.offset_left = -310.0
	result_panel.offset_right = 310.0
	result_panel.offset_top = -285.0
	result_panel.offset_bottom = 285.0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.08, 0.20, 0.96)
	psb.border_color = Color(1.0, 0.82, 0.28, 1.0)
	psb.set_border_width_all(4)
	psb.set_corner_radius_all(20)
	psb.content_margin_left = 26
	psb.content_margin_right = 26
	psb.content_margin_top = 18
	psb.content_margin_bottom = 18
	result_panel.add_theme_stylebox_override("panel", psb)
	result_overlay.add_child(result_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	result_panel.add_child(vb)

	result_title = Label.new()
	result_title.text = "HEY LOSER!"
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_title.add_theme_font_size_override("font_size", 62)
	result_title.add_theme_color_override("font_color", GOLD)
	result_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	result_title.add_theme_constant_override("outline_size", 12)
	vb.add_child(result_title)

	result_winner = Label.new()
	result_winner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_winner.add_theme_font_size_override("font_size", 27)
	result_winner.add_theme_color_override("font_color", Color(1.0, 0.93, 0.55))
	vb.add_child(result_winner)

	for k in RacerCatalog.count():
		var row := Label.new()
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", 23)
		row.add_theme_color_override("font_color", WHITE)
		vb.add_child(row)
		_result_rows.append(row)

	result_loser = Label.new()
	result_loser.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_loser.add_theme_font_size_override("font_size", 22)
	result_loser.add_theme_color_override("font_color", Color(1.0, 0.62, 0.55))
	vb.add_child(result_loser)

	_result_restart_btn = Button.new()
	_result_restart_btn.name = "ResultRestartButton"
	_result_restart_btn.text = "다시하기"
	_result_restart_btn.custom_minimum_size = Vector2(0, 58)
	_result_restart_btn.add_theme_font_size_override("font_size", 28)
	_style_button(_result_restart_btn, Color(0.80, 0.24, 0.20, 0.98))
	_result_restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	vb.add_child(_result_restart_btn)


func show_result(sim: RaceSimulation) -> void:
	if result_overlay == null or sim == null:
		return
	result_overlay.visible = true
	var n: int = sim.finish_order.size()
	if n > 0:
		var w: Dictionary = sim.racers[int(sim.finish_order[0])]
		result_winner.text = "★ 1위 — %d번 %s" % [int(w.number), str(w.display_name)]
		var l: Dictionary = sim.racers[int(sim.finish_order[n - 1])]
		result_loser.text = "오늘의 영예의 꼴찌  ·  %d번 %s" % [int(l.number), str(l.display_name)]
	for k in _result_rows.size():
		var row: Label = _result_rows[k]
		if k < n:
			var ri: int = int(sim.finish_order[k])
			var rc: Dictionary = sim.racers[ri]
			row.text = "%d위    %d번  %s   —   %.2f초" % [k + 1, int(rc.number), str(rc.display_name), float(sim.finish_times[ri])]
			row.add_theme_color_override("font_color", GOLD if k == 0 else WHITE)
			row.visible = true
		else:
			row.visible = false
	result_overlay.modulate = Color(1, 1, 1, 0)
	create_tween().tween_property(result_overlay, "modulate", Color(1, 1, 1, 1), 0.35)


func hide_result() -> void:
	if result_overlay != null:
		result_overlay.visible = false


# ── 상단 정보 갱신 ───────────────────────────────────────────

func update_top(race_time: float, remaining_meters: float, leader_name: String) -> void:
	if timer_label != null:
		timer_label.text = "%05.1f초" % race_time
	if remain_label != null:
		remain_label.text = "남은 %dm" % int(ceil(maxf(0.0, remaining_meters)))


func set_muted(muted: bool) -> void:
	_muted = muted
	if mute_btn != null:
		mute_btn.text = "소리 OFF" if muted else "소리 ON"


func _process(delta: float) -> void:
	_tick_ranks(delta)

	if _ult_banner_time > 0.0:
		_ult_banner_time -= delta
		if _ult_banner_time <= 0.0 and ult_banner != null:
			ult_banner.visible = false
	if _pen_banner_time > 0.0:
		_pen_banner_time -= delta
		if _pen_banner_time <= 0.0 and penalty_banner != null:
			penalty_banner.visible = false

	if _countdown_left > 0.0 and countdown_label != null:
		_countdown_left -= delta
		var k: float = clampf(_countdown_left / _countdown_total, 0.0, 1.0)
		countdown_label.scale = Vector2(1.0 + 0.35 * k, 1.0 + 0.35 * k)
		countdown_label.modulate.a = clampf(k * 1.8, 0.0, 1.0)
		if _countdown_left <= 0.0:
			countdown_label.visible = false
