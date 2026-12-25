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
	var ttl := KpopUiStyle.make_label("%s %s · %s 季度周程表" % [str(cal["season_code"]), str(cal["season_cn"]), str(scfg.get("title", ""))], 18, Color(1, 0.98, 0.99))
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

	var grid := HBoxContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 8)
	pvb.add_child(grid)

	var start_m: int = [3, 6, 9, 11][clampi(state.season - 1, 0, 3)]
	var today_idx: int = int(cal["day_offset"])  # 0..1=空白期(2周), 2..4=制作(3周), 5..7=打歌(3周)
	var defs: Array = [
		["%d月 W1" % start_m, "空白 W1", "空白休整周", "外训 · 找朴大叔扩建"],
		["%d月 W2" % start_m, "空白 W2", "空白休整周", "短视频 · 可提前立项"],
		["%d月 W3" % start_m, "制作 W-3", "新专立项周", "定曲风概念 · 录唱编舞"],
		["%d月 W4" % start_m, "制作 W-2", "制作冲刺周", "新歌持续打磨 · 急邀"],
		["%d月 W1" % (start_m + 1), "制作 W-1", "最终彩排周", "收尾准备登台打歌"],
		["%d月 W2" % (start_m + 1), "打歌 W1", "回归首周!", "初舞台首秀直播"],
		["%d月 W3" % (start_m + 1), "打歌 W2", "打歌第2周", "签售 / 综艺 / 营销"],
		["%d月 W4" % (start_m + 1), "打歌 W3", "榜单决选!", "TOP 10 揭晓 & 安可"]
	]
	for i in range(defs.size()):
		var d: Array = defs[i]
		var is_past: bool = i < today_idx
		var is_today: bool = i == today_idx
		var is_show: bool = (i >= 5)
		var card := _CalendarDayCell.new()
		card.setup_cell(str(d[0]), str(d[1]), str(d[2]), str(d[3]), is_past, is_today, is_show)
		grid.add_child(card)

	var rival_note: String = str(scfg.get("news_headline", "本期 15 组艺人同场打歌！"))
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
