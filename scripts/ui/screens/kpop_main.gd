class_name KpopMain
extends Control

## KpopIdol-RPG v0.3 主控制器（P5日历牌 + 4维极简顶栏 + D-DAY回归仪式 + 空间分室）

var db: KpopDataLoader
var state: KpopRunState
var headless_mode: bool = false

var _top_hud: PanelContainer
var _date_btn: Button
var _hud_pills_row: HBoxContainer
var _toast_lbl: Label
var _screen_host: Control
var _active_screen: Control = null
var _active_kind: String = ""

var _tooltip: KpopHoverTooltip
var _calendar: KpopCalendarOverlay
var _phone: KpopPhoneOverlay
var _cutscene: KpopActionCutscene


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	db = KpopDataLoader.load_from_mods()
	state = KpopRunState.new()
	state.load_meta()
	_build_root_shell()

	if OS.get_environment("KPOP_VERIFY") == "1" or OS.get_cmdline_user_args().has("--kpop-verify"):
		headless_mode = true
		var runner_script: Script = load("res://tools/verify_smoke.gd")
		var runner: Node = runner_script.new()
		add_child(runner)
	else:
		_render_phase()


func _unhandled_input(event: InputEvent) -> void:
	if state.phase == "prep" and event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_TAB or k.keycode == KEY_P:
				if _phone.visible: _phone.close_phone()
				else: _phone.open_phone(db, state)
			elif k.keycode == KEY_C:
				if _calendar.visible: _calendar.close_calendar()
				else: _calendar.open_calendar(db, state)
			elif k.keycode == KEY_F3 and _active_screen is KpopStudioHub:
				var on_dbg: bool = (_active_screen as KpopStudioHub).room_stage.toggle_debug_draw()
				_show_toast("F3 地板可行走多边形与脚底锚点调试：%s" % ("开启" if on_dbg else "关闭"))


func _build_root_shell() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = KpopUiStyle.COL_BG
	add_child(bg)

	var main_vb := VBoxContainer.new()
	main_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_vb.add_theme_constant_override("separation", 0)
	add_child(main_vb)

	# 极简顶部栏：左上角 P5 × 动物迷城可点击日期牌 + 4 维核心公司资源 + 条件状态标签
	_top_hud = PanelContainer.new()
	_top_hud.visible = false
	_top_hud.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.06, 0.05, 0.12, 0.94), Color(0.28, 0.26, 0.46, 0.72), 0, 6, 1))
	main_vb.add_child(_top_hud)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	_top_hud.add_child(hrow)

	_date_btn = Button.new()
	_date_btn.custom_minimum_size = Vector2(216, 40)
	_date_btn.add_theme_font_size_override("font_size", 13)
	KpopUiStyle.style_button(_date_btn, Color(0.88, 0.18, 0.36), true, 12)
	_date_btn.pressed.connect(func() -> void:
		_tooltip.hide_hint()
		_calendar.open_calendar(db, state)
	)
	hrow.add_child(_date_btn)

	_hud_pills_row = HBoxContainer.new()
	_hud_pills_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_pills_row.add_theme_constant_override("separation", 8)
	hrow.add_child(_hud_pills_row)

	var menu_btn := Button.new()
	menu_btn.text = "主菜单"
	menu_btn.custom_minimum_size = Vector2(74, 32)
	KpopUiStyle.style_button(menu_btn, KpopUiStyle.COL_SUB, false, 14)
	menu_btn.pressed.connect(func() -> void:
		state.phase = "title"
		_render_phase()
	)
	hrow.add_child(menu_btn)

	_screen_host = Control.new()
	_screen_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_screen_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vb.add_child(_screen_host)

	_tooltip = KpopHoverTooltip.new()
	_tooltip.anchor_left = 0.5
	_tooltip.anchor_right = 0.5
	_tooltip.anchor_top = 0.0
	_tooltip.anchor_bottom = 0.0
	_tooltip.offset_left = -240.0
	_tooltip.offset_right = 240.0
	_tooltip.offset_top = 56.0
	add_child(_tooltip)
	_tooltip.bind_control(_date_btn, "📅 展开回归倒计时周历 [C]", "查看红笔圈注的 7 天回归倒计时、热点挑战日与宿敌预告", "", KpopUiStyle.COL_PINK)

	_toast_lbl = KpopUiStyle.make_label("", 13, KpopUiStyle.COL_DANGER)
	_toast_lbl.anchor_left = 0.5
	_toast_lbl.anchor_right = 0.5
	_toast_lbl.offset_left = -260.0
	_toast_lbl.offset_right = 260.0
	_toast_lbl.offset_top = 56.0
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.visible = false
	add_child(_toast_lbl)

	_calendar = KpopCalendarOverlay.new()
	add_child(_calendar)

	_phone = KpopPhoneOverlay.new()
	_phone.invite_accepted.connect(_on_phone_invite_accepted)
	add_child(_phone)

	_cutscene = KpopActionCutscene.new()
	_cutscene.finished.connect(_on_cutscene_finished)
	add_child(_cutscene)


func _refresh_hud() -> void:
	_top_hud.visible = (state.phase != "title" and state.phase != "prologue" and state.phase != "ceremony")
	if not _top_hud.visible:
		return
	var cal: Dictionary = state.get_calendar_info()
	_date_btn.text = "📅 %s %s %s %s · %s" % [
		str(cal["season_code"]), str(cal["date_short"]), str(cal["weekday"]), str(cal["weather"]), str(cal["deadline_txt"])
	]
	for ch in _hud_pills_row.get_children():
		ch.queue_free()
	# 极简 3 项公司盘面（统一粉丝指标；个人疲劳与个人信任全部归属各成员自身）
	_add_pill("⚡ AP %d/%d" % [state.ap, state.get_ap_max(db)], KpopUiStyle.COL_GOLD)
	_add_pill("₩ %d" % state.funds, KpopUiStyle.COL_GREEN)
	_add_pill("♥ 粉丝 %d (+%d分)" % [state.fans, mini(2500, int(state.fans / 10))], KpopUiStyle.COL_PINK)
	# 纯条件触发型动态徽章（达成/报警才出现）
	if state.is_team_spirit_active():
		_add_pill("★ 团魂共鸣 (+400)", KpopUiStyle.COL_GOLD)
	if state.controversy >= 50:
		_add_pill("⚠ 黑红争议 %d" % state.controversy, KpopUiStyle.COL_DANGER)
	if state.underdog:
		_add_pill("⚡ 逆风翻盘", KpopUiStyle.COL_DANGER)


func _add_pill(txt: String, col: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.11, 0.10, 0.20, 0.92), col, 11, 4))
	p.add_child(KpopUiStyle.make_label(txt, 12, col))
	_hud_pills_row.add_child(p)


func _render_phase() -> void:
	_tooltip.hide_hint()
	_refresh_hud()
	var kind: String = "title"
	if state.phase == "prologue": kind = "prologue"
	elif state.phase == "prep": kind = "prep"
	elif state.phase == "ceremony": kind = "ceremony"
	elif state.phase != "title": kind = "comeback"

	if _active_kind != kind or _active_screen == null:
		if _active_screen != null:
			_active_screen.queue_free()
			_active_screen = null
		_active_kind = kind
		if kind == "title":
			_active_screen = _build_title_screen()
			_screen_host.add_child(_active_screen)
		elif kind == "prologue":
			var pv := KpopPrologueView.new()
			pv.prologue_completed.connect(func(gname: String) -> void:
				KpopPrepRules.start_new_run(db, state, gname, 0)
				_render_phase()
			)
			_screen_host.add_child(pv)
			pv.setup(db)
			_active_screen = pv
		elif kind == "prep":
			var hub := KpopStudioHub.new()
			hub.action_executed.connect(_play_cutscene)
			hub.kickoff_requested.connect(func() -> void:
				state.phase = "project_setup"
				_render_phase()
			)
			hub.state_mutated.connect(func(msg: String) -> void:
				if msg != "": _show_toast(msg)
				_render_phase()
			)
			hub.turn_ended.connect(func() -> void:
				KpopPrepRules.end_prep_turn(db, state)
				_render_phase()
			)
			hub.toast_requested.connect(_show_toast)
			_screen_host.add_child(hub)
			hub.setup(db, state, _tooltip, _phone, headless_mode)
			_active_screen = hub
		elif kind == "ceremony":
			var cer := KpopCeremonyOverlay.new()
			cer.ceremony_finished.connect(func() -> void:
				state.phase = "act1"
				_render_phase()
			)
			_screen_host.add_child(cer)
			cer.setup(db, state)
			_active_screen = cer
		else:
			var cv := KpopComebackView.new()
			cv.stage_cutscene_requested.connect(_play_cutscene)
			cv.state_changed.connect(func(msg: String) -> void:
				if msg != "": _show_toast(msg)
				_render_phase()
			)
			cv.restart_requested.connect(func() -> void:
				state.phase = "prologue"
				state.load_meta()
				_render_phase()
			)
			_screen_host.add_child(cv)
			cv.setup(db, state, _tooltip)
			_active_screen = cv
	else:
		if _active_screen.has_method("refresh"):
			_active_screen.call("refresh")


func _build_title_screen() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	root.add_child(vb)

	var t_en := KpopUiStyle.make_label("★  S E O U L   I D O L   P R O J E C T  ★", 14, KpopUiStyle.COL_PINK)
	t_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t_en)
	var t_cn := KpopUiStyle.make_label("K-POP 女团演艺人生 RPG", 42, KpopUiStyle.COL_GOLD)
	t_cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t_cn)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	vb.add_child(row)
	for m in db.members:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(200, 300)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = db.load_member_portrait(m)
		row.add_child(tr)

	var runs_done: int = int(state.meta_profile.get("runs_completed", 0))
	var combos_found: int = (state.meta_profile.get("discovered_combos", []) as Array).size()
	var meta_l := KpopUiStyle.make_label("独立工程版 v0.4  ·  已通关 %d 周目  ·  绝妙组合图鉴 %d/9" % [runs_done, combos_found], 13, KpopUiStyle.COL_CYAN)
	meta_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(meta_l)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)

	var start_b := Button.new()
	start_b.text = "★  开始演艺生涯  ★"
	start_b.custom_minimum_size = Vector2(240, 50)
	start_b.add_theme_font_size_override("font_size", 17)
	KpopUiStyle.style_button(start_b, KpopUiStyle.COL_PINK, true, 24)
	start_b.pressed.connect(func() -> void:
		state.phase = "prologue"
		_render_phase()
	)
	btn_row.add_child(start_b)

	if runs_done > 0:
		var quick_b := Button.new()
		quick_b.text = "⚡ 二周目跳过开场直进"
		quick_b.custom_minimum_size = Vector2(210, 50)
		KpopUiStyle.style_button(quick_b, KpopUiStyle.COL_CYAN, false, 24)
		quick_b.pressed.connect(func() -> void:
			KpopPrepRules.start_new_run(db, state, "NOVA-4", 1)
			_render_phase()
		)
		btn_row.add_child(quick_b)

	var quit_b := Button.new()
	quit_b.text = "离开游戏"
	quit_b.custom_minimum_size = Vector2(120, 50)
	KpopUiStyle.style_button(quit_b, KpopUiStyle.COL_SUB, false, 24)
	quit_b.pressed.connect(func() -> void: get_tree().quit())
	btn_row.add_child(quit_b)
	return root


func _on_phone_invite_accepted(b_idx: int) -> void:
	var res: Dictionary = KpopPrepRules.do_phone_bubble(db, state, b_idx)
	if bool(res.get("ok", false)):
		_play_cutscene(res)
	else:
		_show_toast(str(res.get("err", "")))


func _play_cutscene(payload: Dictionary) -> void:
	_toast_lbl.visible = false
	_cutscene.play_action(db, state, payload, headless_mode)


func _on_cutscene_finished() -> void:
	_render_phase()


func _show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	var tw: Tween = create_tween()
	tw.tween_interval(2.4)
	tw.tween_callback(func() -> void: _toast_lbl.visible = false)
