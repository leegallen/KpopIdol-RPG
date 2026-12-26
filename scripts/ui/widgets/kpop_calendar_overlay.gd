class_name KpopCalendarOverlay
extends Control

## P5 × 《动物迷城》式红笔圈注回归倒计时周历弹窗（点击左上角日期牌展开）

signal closed

var _sheet_box: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 70
	visible = false


func open_calendar(db: KpopDataLoader, state: KpopRunState) -> void:
	for ch in get_children():
		ch.queue_free()
	visible = true

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.07, 0.65)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			close_calendar()
	)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var sheet := PanelContainer.new()
	sheet.custom_minimum_size = Vector2(960, 420)
	sheet.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.98, 0.96, 0.92, 1.0), Color(0.18, 0.14, 0.24, 1.0), 16, 0, 3))
	center.add_child(sheet)
	_sheet_box = sheet

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	sheet.add_child(vb)

	# 顶部红底装订横幅
	var scfg: Dictionary = db.get_season_cfg(state.season)
	var cal: Dictionary = state.get_calendar_info()
	var head := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.82, 0.15, 0.32, 1.0)
	hsb.corner_radius_top_left = 13
	hsb.corner_radius_top_right = 13
	hsb.set_content_margin_all(14)
	head.add_theme_stylebox_override("panel", hsb)
	vb.add_child(head)

	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	var ttl := KpopUiStyle.make_label("全年 52 周演艺日程表  ·  当前 %s %s" % [str(cal["season_code"]), str(cal["date_short"])], 18, Color(1, 0.98, 0.99))
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(ttl)
	hrow.add_child(KpopUiStyle.make_label("本季风口：" + db.lookup_trend_name(state.current_trend_id) + "   ", 13, Color(1.0, 0.91, 0.65)))
	var cls_b := Button.new()
	cls_b.text = "✕"
	cls_b.custom_minimum_size = Vector2(34, 30)
	KpopUiStyle.style_button(cls_b, Color(1, 0.9, 0.95), false, 12)
	cls_b.pressed.connect(close_calendar)
	hrow.add_child(cls_b)

	# 7 天回归冲刺格子
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_bottom", 16)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(pad)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 10)
	pad.add_child(pvb)

	# 四季总览条（春 W1~13 / 夏 W14~26 / 秋 W27~39 / 冬 W40~52 年末大赏）
	var s_bar := HBoxContainer.new()
	s_bar.add_theme_constant_override("separation", 8)
	pvb.add_child(s_bar)
	for sd in [[1, "🌸 春季 W1~13"], [2, "☀ 夏季 W14~26"], [3, "🍁 秋季 W27~39"], [4, "❄ 冬季 W40~52 · 👑年末大赏"]]:
		var cur_s: bool = (state.season == int(sd[0]))
		var sp_p := PanelContainer.new()
		sp_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_p.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(
			Color(0.82, 0.15, 0.32) if cur_s else Color(0.88, 0.85, 0.80),
			Color(0.82, 0.15, 0.32) if cur_s else Color(0.7, 0.66, 0.62), 10, 4
		))
		var sl := KpopUiStyle.make_label(str(sd[1]), 12, Color(1, 1, 1) if cur_s else Color(0.32, 0.28, 0.40))
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sp_p.add_child(sl)
		s_bar.add_child(sp_p)

	var grid := HBoxContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 8)
	pvb.add_child(grid)

	# 滚动展示当前前后共 7 周行程格子
	var cur_w: int = clampi(state.current_week, 1, KpopRunState.MAX_WEEKS)
	var start_w: int = clampi(cur_w - 1, 1, KpopRunState.MAX_WEEKS - 6)
	for wi in range(start_w, start_w + 7):
		var m_num: int = clampi(1 + int((wi - 1) * 12 / KpopRunState.MAX_WEEKS), 1, 12)
		var is_past: bool = wi < cur_w
		var is_today: bool = wi == cur_w
		var is_daesang: bool = (wi == KpopRunState.MAX_WEEKS)
		var is_season_flip: bool = (wi == 14 or wi == 27 or wi == 40)
		var tag_s: String = "👑 大赏" if is_daesang else ("🌸 换季" if is_season_flip else "W%d" % wi)
		var t1: String = "年末演艺大赏!" if is_daesang else ("新专制作中" if (is_today and state.is_production()) else ("回归打歌周!" if (is_today and state.phase != "prep") else ("进入新季度" if is_season_flip else "自由安排周")))
		var t2: String = "年度总决选颁奖" if is_daesang else ("乐坛风口刷新" if is_season_flip else "随时立项 / 外训营业")
		var card := _CalendarDayCell.new()
		card.setup_cell("第%d周 · %d月" % [wi, m_num], tag_s, t1, t2, is_past, is_today, is_daesang)
		grid.add_child(card)

	var rival_note: String = "本年战绩：已发歌 %d 首 · 拿一位 %d 次 · 距年末演艺大赏余 %d 周  |  %s" % [
		state.songs_released, state.wins_count, state.get_weeks_to_daesang(), str(scfg.get("news_headline", ""))
	]
	if state.next_trend_id != "":
		rival_note += "  ·  下季风口预告：【%s】" % db.lookup_trend_name(state.next_trend_id)
	pvb.add_child(KpopUiStyle.make_label(rival_note, 13, Color(0.32, 0.28, 0.42)))


func close_calendar() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


class _CalendarDayCell extends PanelContainer:
	var _is_past: bool = false
	var _is_today: bool = false

	func setup_cell(dt: String, tag: String, t1: String, t2: String, is_past: bool, is_today: bool, is_show: bool) -> void:
		_is_past = is_past
		_is_today = is_today
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var bg: Color = Color(0.95, 0.93, 0.89)
		var bd: Color = Color(0.72, 0.68, 0.64)
		var bw: int = 1
		if is_today:
			bg = Color(1.0, 0.97, 0.88)
			bd = Color(0.84, 0.15, 0.33)
			bw = 3
		elif is_show:
			bg = Color(0.16, 0.10, 0.26)
			bd = KpopUiStyle.COL_PINK
			bw = 3
		add_theme_stylebox_override("panel", KpopUiStyle.make_panel(bg, bd, 10, 8, bw))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		add_child(vb)
		var main_c: Color = Color(0.98, 0.96, 1.0) if is_show else Color(0.16, 0.14, 0.24)
		var sub_c: Color = Color(0.96, 0.82, 0.90) if is_show else Color(0.45, 0.40, 0.50)
		vb.add_child(KpopUiStyle.make_label(dt, 12, main_c))
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(
			Color(0.84, 0.15, 0.33) if (is_today or is_show) else Color(0.34, 0.31, 0.44),
			Color(1, 1, 1, 0.2), 8, 2
		))
		var tl := KpopUiStyle.make_label(tag, 11, Color(1, 1, 1))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tp.add_child(tl)
		vb.add_child(tp)
		vb.add_child(KpopUiStyle.make_label(t1, 13, Color(0.84, 0.15, 0.33) if is_today else main_c, true))
		vb.add_child(KpopUiStyle.make_label(t2, 11, sub_c, true))
		if is_today:
			var tod := KpopUiStyle.make_label("● 本周", 12, Color(0.84, 0.15, 0.33))
			tod.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(tod)
		elif is_show:
			var sh := KpopUiStyle.make_label("★ SHOWTIME", 12, KpopUiStyle.COL_GOLD)
			sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vb.add_child(sh)

	func _draw() -> void:
		if _is_past:
			var c := Color(0.84, 0.16, 0.26, 0.78)
			draw_line(Vector2(14, 68), Vector2(size.x - 14, size.y - 18), c, 4.0, true)
			draw_line(Vector2(size.x - 14, 68), Vector2(14, size.y - 18), c, 4.0, true)
