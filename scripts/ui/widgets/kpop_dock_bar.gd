class_name KpopDockBar
extends Control

## 无框自由剪影拟物底栏 + 右下角迷你锁屏手机（零矩形外框，只留 2~3 字纯地名，随扩建动态长出新物件，外出直接画当前交通工具！）

signal room_selected(room_id: String)
signal expansion_clicked(exp_id: String)
signal next_day_clicked
signal phone_clicked

var _center_row: HBoxContainer
var _phone_icon: _DiegeticIcon
var _tooltip: KpopHoverTooltip


func setup(tooltip: KpopHoverTooltip) -> void:
	_tooltip = tooltip
	custom_minimum_size = Vector2(0, 106)
	mouse_filter = Control.MOUSE_FILTER_PASS

	_center_row = HBoxContainer.new()
	_center_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_row.offset_right = -126.0
	_center_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_row.add_theme_constant_override("separation", 26)
	_center_row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_center_row)

	_phone_icon = _DiegeticIcon.new()
	_phone_icon.anchor_left = 1.0
	_phone_icon.anchor_right = 1.0
	_phone_icon.anchor_top = 1.0
	_phone_icon.anchor_bottom = 1.0
	_phone_icon.offset_left = -104.0
	_phone_icon.offset_right = -16.0
	_phone_icon.offset_top = -108.0
	_phone_icon.offset_bottom = -2.0
	_phone_icon.clicked.connect(func() -> void: phone_clicked.emit())
	add_child(_phone_icon)


func refresh(db: KpopDataLoader, state: KpopRunState, active_room: String) -> void:
	for ch in _center_row.get_children():
		ch.queue_free()

	# 1. 办公室（企划板自由剪影）
	_add_icon("office", "办公室", active_room == "office", 0, 0, "队长办公室", "查看乐坛风向、立项新歌、处理品牌邀约与实体卡册", func() -> void:
		room_selected.emit("office")
	)
	# 2. 练习室（圆环唱片钥匙牌）
	_add_icon("practice", "练习室", active_room == "practice", 0, 0, "成员练习室", "看 4 位 Q 版成员自由互动，制作期进行录唱与编舞合练", func() -> void:
		room_selected.emit("practice")
	)
	# 3. 外出（直接画当前交通工具：地铁 -> 二手保姆车 -> 顶配黑金保姆车！）
	var tcfg: Dictionary = db.get_transport_cfg(state.transport_tier)
	_add_icon("vehicle", "外出", active_room == "city", state.transport_tier, 0, "首尔外出 · %s" % str(tcfg.get("name", "")), "声乐/舞蹈特训、弘大短视频、烤肉咖啡与房东物业车行", func() -> void:
		room_selected.emit("city")
	)
	# 4. 工作室已扩建房间（动态长出的自由剪影物件，最多 +2 件！）
	for exp_id in state.expansions:
		var ecfg: Dictionary = db.expansions_by_id.get(exp_id, {})
		var short_nm: String = _short_exp_name(exp_id)
		var eid_c: String = exp_id
		_add_icon("exp_" + exp_id, short_nm, false, 0, 0, str(ecfg.get("name", short_nm)) + " (1 AP)", str(ecfg.get("desc", "")) + " · 点击立刻使用该扩建功能间！", func() -> void:
			expansion_clicked.emit(eid_c)
		)
	# 5. 下一周（红顶铁环撕页周历：空白期显示当前周 W1..W52，制作期显示倒计时 W-3..W-1）
	var cal_arg: int = -state.prep_days_left if state.is_production() else state.current_week
	_add_icon("calendar", "下一周", false, cal_arg, 0, "翻页进入下一周", "推进一周日程（当前第 %d / 52 周，距年末大赏余 %d 周）" % [state.current_week, state.get_weeks_to_daesang()], func() -> void:
		next_day_clicked.emit()
	)

	# 右下角自由剪影迷你智能手机
	_phone_icon.configure("phone", "手机", false, 0, state.phone_bubbles.size())
	_tooltip.bind_control(_phone_icon, "智能手机 [Tab]", "随时掏出查看队友与行业大佬的未读消息 (%d 条)" % state.phone_bubbles.size(), "", KpopUiStyle.COL_GOLD)


func _add_icon(kind: String, label_txt: String, active: bool, arg1: int, arg2: int, tip_title: String, tip_desc: String, cb: Callable) -> void:
	var ic := _DiegeticIcon.new()
	ic.configure(kind, label_txt, active, arg1, arg2)
	ic.clicked.connect(cb)
	_tooltip.bind_control(ic, tip_title, tip_desc, "", KpopUiStyle.COL_GOLD if active else KpopUiStyle.COL_CYAN)
	_center_row.add_child(ic)


func _short_exp_name(exp_id: String) -> String:
	match exp_id:
		"recording_booth": return "录音棚"
		"dance_studio": return "直拍厅"
		"styling_room": return "妆造间"
		"lounge_bar": return "解压吧"
		_: return "功能间"


class _DiegeticIcon extends Control:
	signal clicked

	var _kind: String = "office"
	var _label: String = ""
	var _active: bool = false
	var _arg1: int = 0
	var _arg2: int = 0
	var _hovered: bool = false
	var _lbl_node: Label
	var _lift_y: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(92, 102)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_lbl_node = Label.new()
		_lbl_node.anchor_left = 0.0
		_lbl_node.anchor_right = 1.0
		_lbl_node.anchor_top = 1.0
		_lbl_node.anchor_bottom = 1.0
		_lbl_node.offset_top = -24.0
		_lbl_node.offset_bottom = 0.0
		_lbl_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl_node.add_theme_font_size_override("font_size", 13)
		_lbl_node.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.11, 0.96))
		_lbl_node.add_theme_constant_override("outline_size", 5)
		add_child(_lbl_node)
		mouse_entered.connect(func() -> void:
			_hovered = true; _lift_y = -6.0; queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false; _lift_y = 0.0; queue_redraw()
		)

	func configure(kind: String, lbl: String, active: bool, arg1: int, arg2: int) -> void:
		_kind = kind; _label = lbl; _active = active; _arg1 = arg1; _arg2 = arg2
		_lbl_node.text = lbl
		_lbl_node.add_theme_color_override("font_color", KpopUiStyle.COL_GOLD if (active or kind == "phone") else Color(0.98, 0.97, 1.0))
		queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = 42.0 + _lift_y
		var ink := Color(0.14, 0.11, 0.20, 1.0)
		if _active or _hovered:
			draw_circle(Vector2(cx, cy), 38.0, Color(0.99, 0.82, 0.36, 0.18 if _active else 0.12))
			if _active:
				draw_arc(Vector2(cx, cy), 38.0, 0.0, TAU, 36, KpopUiStyle.COL_GOLD, 2.0, true)

		if _kind == "office":
			draw_rect(Rect2(cx - 26, cy - 28, 52, 58), Color(0.58, 0.38, 0.26), true)
			draw_rect(Rect2(cx - 26, cy - 28, 52, 58), ink, false, 2.5)
			draw_rect(Rect2(cx - 20, cy - 20, 40, 44), Color(0.97, 0.95, 0.90), true)
			draw_line(Vector2(cx - 13, cy - 8), Vector2(cx + 10, cy - 8), Color(0.30, 0.32, 0.46), 3.0)
			draw_line(Vector2(cx - 13, cy + 2), Vector2(cx + 14, cy + 2), Color(0.62, 0.60, 0.68), 2.0)
			draw_line(Vector2(cx - 13, cy + 12), Vector2(cx + 8, cy + 12), KpopUiStyle.COL_PINK, 3.0)
			draw_rect(Rect2(cx - 13, cy - 35, 26, 15), Color(0.82, 0.85, 0.92), true)
			draw_rect(Rect2(cx - 13, cy - 35, 26, 15), ink, false, 2.0)
		elif _kind == "practice":
			draw_arc(Vector2(cx - 18, cy - 22), 9.0, 0.0, TAU, 20, KpopUiStyle.COL_GOLD, 3.5, true)
			draw_circle(Vector2(cx + 2, cy + 2), 27.0, Color(0.14, 0.12, 0.24))
			draw_arc(Vector2(cx + 2, cy + 2), 27.0, 0.0, TAU, 32, KpopUiStyle.COL_GOLD, 2.5, true)
			draw_circle(Vector2(cx + 2, cy + 2), 18.0, KpopUiStyle.COL_PINK)
			draw_circle(Vector2(cx + 2, cy + 2), 6.0, Color(0.12, 0.10, 0.20))
		elif _kind == "vehicle":
			if _arg1 == 0:
				# 首尔 2 号线绿条地铁车头自由剪影
				draw_rect(Rect2(cx - 26, cy - 24, 52, 48), Color(0.90, 0.92, 0.97), true)
				draw_rect(Rect2(cx - 26, cy - 24, 52, 48), ink, false, 2.5)
				draw_rect(Rect2(cx - 24, cy - 22, 48, 11), Color(0.20, 0.75, 0.46), true)
				draw_rect(Rect2(cx - 19, cy - 8, 38, 15), Color(0.14, 0.20, 0.34), true)
				draw_circle(Vector2(cx - 14, cy + 15), 4.5, KpopUiStyle.COL_GOLD)
				draw_circle(Vector2(cx + 14, cy + 15), 4.5, KpopUiStyle.COL_GOLD)
			elif _arg1 == 1:
				# 二手九座白色保姆车侧面自由剪影
				draw_rect(Rect2(cx - 32, cy - 16, 64, 34), Color(0.94, 0.95, 0.98), true)
				draw_rect(Rect2(cx - 32, cy - 16, 64, 34), ink, false, 2.5)
				draw_rect(Rect2(cx - 26, cy - 11, 22, 13), Color(0.18, 0.26, 0.42), true)
				draw_rect(Rect2(cx + 2, cy - 11, 22, 13), Color(0.18, 0.26, 0.42), true)
				draw_circle(Vector2(cx - 18, cy + 20), 7.5, Color(0.16, 0.16, 0.22))
				draw_circle(Vector2(cx + 18, cy + 20), 7.5, Color(0.16, 0.16, 0.22))
			else:
				# 顶配黑金豪华保姆车自由剪影
				draw_rect(Rect2(cx - 34, cy - 18, 68, 36), Color(0.12, 0.11, 0.18), true)
				draw_rect(Rect2(cx - 34, cy - 18, 68, 36), KpopUiStyle.COL_GOLD, false, 2.5)
				draw_rect(Rect2(cx - 26, cy - 12, 52, 13), Color(0.24, 0.36, 0.56), true)
				draw_line(Vector2(cx - 32, cy + 6), Vector2(cx + 32, cy + 6), KpopUiStyle.COL_GOLD, 2.0)
				draw_circle(Vector2(cx - 18, cy + 20), 8.0, KpopUiStyle.COL_GOLD)
				draw_circle(Vector2(cx + 18, cy + 20), 8.0, KpopUiStyle.COL_GOLD)
		elif _kind == "calendar":
			draw_rect(Rect2(cx - 26, cy - 22, 52, 50), Color(0.98, 0.96, 0.93), true)
			draw_rect(Rect2(cx - 26, cy - 22, 52, 50), ink, false, 2.5)
			draw_rect(Rect2(cx - 25, cy - 21, 50, 14), Color(0.86, 0.18, 0.36), true)
			for rx in [-15.0, 0.0, 15.0]:
				draw_rect(Rect2(cx + rx - 3, cy - 29, 6, 12), Color(0.86, 0.88, 0.94), true)
				draw_rect(Rect2(cx + rx - 3, cy - 29, 6, 12), ink, false, 1.5)
			var cal_txt: String = "W-%d" % (-_arg1) if _arg1 < 0 else "W%d" % _arg1
			draw_string(ThemeDB.fallback_font, Vector2(cx - 17, cy + 16), cal_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.84, 0.16, 0.34))
		elif _kind == "phone":
			var pcx: float = size.x * 0.5
			var pcy: float = 40.0 + _lift_y
			draw_rect(Rect2(pcx - 24, pcy - 36, 48, 72), Color(0.11, 0.10, 0.18), true)
			draw_rect(Rect2(pcx - 24, pcy - 36, 48, 72), Color(0.86, 0.88, 0.96), false, 3.0)
			draw_rect(Rect2(pcx - 19, pcy - 30, 38, 60), Color(0.24, 0.15, 0.40), true)
			draw_rect(Rect2(pcx - 12, pcy + 2, 24, 15), KpopUiStyle.COL_PINK, true)
			draw_string(ThemeDB.fallback_font, Vector2(pcx - 15, pcy - 8), "21:18", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1))
			if _arg2 > 0:
				draw_circle(Vector2(pcx + 22, pcy - 34), 12.0, KpopUiStyle.COL_DANGER)
				draw_arc(Vector2(pcx + 22, pcy - 34), 12.0, 0.0, TAU, 20, Color(1, 1, 1), 2.0, true)
				draw_string(ThemeDB.fallback_font, Vector2(pcx + 18, pcy - 29), str(_arg2), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1))
		else:
			# 扩建动态长出的房间自由剪影物件（录音棚/直拍厅/妆造间/解压吧）
			var col: Color = KpopUiStyle.COL_CYAN
			var sym: String = "★"
			if _kind.contains("recording"): col = KpopUiStyle.COL_CYAN; sym = "🎙"
			elif _kind.contains("dance"): col = KpopUiStyle.COL_PINK; sym = "🎬"
			elif _kind.contains("styling"): col = KpopUiStyle.COL_GOLD; sym = "💄"
			elif _kind.contains("lounge"): col = KpopUiStyle.COL_GREEN; sym = "☕"
			draw_circle(Vector2(cx, cy + 2), 26.0, Color(col.r * 0.28, col.g * 0.28, col.b * 0.34, 0.95))
			draw_arc(Vector2(cx, cy + 2), 26.0, 0.0, TAU, 28, col, 2.8, true)
			draw_string(ThemeDB.fallback_font, Vector2(cx - 11, cy + 11), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
