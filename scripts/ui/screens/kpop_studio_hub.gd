class_name KpopStudioHub
extends Control

## 2.5D 空间分室筹备主屏（独立 Node2D 世界舞台 + Camera2D 导演调度 + 悬浮极简顶标与无框拟物底栏）

signal action_executed(cutscene_payload: Dictionary)
signal turn_ended
signal toast_requested(msg: String)

var _db: KpopDataLoader
var _state: KpopRunState
var _tooltip: KpopHoverTooltip
var _phone: KpopPhoneOverlay
var _headless: bool = false

var current_room: String = "office"   # office(默认) | practice | city
var room_stage: KpopRoomStage
var dock_bar: KpopDockBar
var modals: KpopRoomModals

var _room_lbl: Label
var _news_lbl: Label
var _city_overlay: Control


func setup(db: KpopDataLoader, state: KpopRunState, tooltip: KpopHoverTooltip, phone: KpopPhoneOverlay, headless: bool = false) -> void:
	_db = db
	_state = state
	_tooltip = tooltip
	_phone = phone
	_headless = headless
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	refresh()


func _build_shell() -> void:
	# 1. 全屏独立 2.5D 世界舞台（1280×720 逻辑世界坐标 + Camera2D，绝不被顶底 UI 挤压！）
	room_stage = KpopRoomStage.new()
	room_stage.setup(_db, _state, _tooltip, _headless)
	room_stage.member_clicked.connect(func(midx: int, _wpos: Vector2) -> void:
		modals.open_member_profile(_db, _state, midx)
	)
	room_stage.npc_clicked.connect(func(nid: String, _wpos: Vector2) -> void:
		if nid == "kpop_base:npc_landlord":
			modals.open_office_blueprint(_db, _state)
	)
	room_stage.pin_clicked.connect(_on_room_pin_clicked)
	add_child(room_stage)

	# 2. 外出目的地浮层（仅在 city 模式显示）
	_city_overlay = Control.new()
	_city_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_city_overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	_city_overlay.visible = false
	add_child(_city_overlay)

	# 3. 悬浮 UI 壳（顶部轻盈场景标 + 底部无框自由剪影导览栏，中间透明穿透鼠标给世界层！）
	var hud_vb := VBoxContainer.new()
	hud_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_vb.offset_left = 14.0
	hud_vb.offset_right = -14.0
	hud_vb.offset_top = 8.0
	hud_vb.offset_bottom = -6.0
	hud_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_vb)

	var top_strip := HBoxContainer.new()
	top_strip.add_theme_constant_override("separation", 10)
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_vb.add_child(top_strip)

	var rp := PanelContainer.new()
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.08, 0.07, 0.16, 0.84), KpopUiStyle.COL_CYAN, 14, 4))
	top_strip.add_child(rp)
	_room_lbl = KpopUiStyle.make_label("办公室", 12, KpopUiStyle.COL_CYAN)
	rp.add_child(_room_lbl)

	var np := PanelContainer.new()
	np.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	np.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.07, 0.06, 0.14, 0.72), Color(0.45, 0.40, 0.65, 0.45), 14, 4))
	top_strip.add_child(np)
	_news_lbl = KpopUiStyle.make_label("", 12, KpopUiStyle.COL_GOLD)
	np.add_child(_news_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_vb.add_child(spacer)

	dock_bar = KpopDockBar.new()
	dock_bar.setup(_tooltip)
	dock_bar.room_selected.connect(func(rid: String) -> void:
		current_room = rid
		_tooltip.hide_hint()
		refresh()
	)
	dock_bar.expansion_clicked.connect(_on_expansion_room_clicked)
	dock_bar.next_day_clicked.connect(func() -> void:
		_tooltip.hide_hint()
		turn_ended.emit()
	)
	dock_bar.phone_clicked.connect(func() -> void:
		_tooltip.hide_hint()
		_phone.open_phone(_db, _state)
	)
	hud_vb.add_child(dock_bar)

	modals = KpopRoomModals.new()
	modals.gig_dispatched.connect(_on_gig_dispatched)
	modals.modal_closed.connect(func() -> void: room_stage.reset_camera())
	add_child(modals)


func switch_room(room_id: String) -> void:
	current_room = room_id
	refresh()


func refresh() -> void:
	var scfg: Dictionary = _db.get_season_cfg(_state.season)
	_news_lbl.text = "%s · 风口【%s】  |  %s" % [
		str(scfg.get("code", "Q1")), _db.lookup_trend_name(_state.current_trend_id), _state.recent_event_banner
	]
	dock_bar.refresh(_db, _state, current_room)
	for ch in _city_overlay.get_children():
		ch.queue_free()
	_city_overlay.visible = (current_room == "city")

	match current_room:
		"office": _setup_office_world()
		"practice": _setup_practice_world()
		"city": _setup_city_world()


func _setup_office_world() -> void:
	_room_lbl.text = "📋 队长办公室（点击场景物件或房东大叔 · F3 调试地板区）"
	var poly := PackedVector2Array([
		Vector2(215, 578), Vector2(330, 578), Vector2(330, 612), Vector2(205, 612)
	])
	room_stage.configure_room("office", poly, {})
	# 像素标定后的真实地板空位：队长站办公桌左侧空地，房东朴大叔站右侧书柜与落地灯前（零穿模桌腿！）
	if not _state.members.is_empty():
		room_stage.add_member_actor(0, Vector2(285, 606), false)
	room_stage.add_npc_actor("kpop_base:npc_landlord", Vector2(925, 608), "扩建随时找大叔!")

	room_stage.add_room_pin("office_intel", "情报", "", Vector2(465, 295), KpopUiStyle.COL_CYAN,
		"宿敌与流行风口情报", "查看本季宿敌真实立绘、三项得分线与下季风口预告")
	room_stage.add_room_pin("office_gig", "商演", "2 AP", Vector2(565, 455), KpopUiStyle.COL_GOLD,
		"派遣单人商业通告", "赚取经费 ₩72k~100k + 粉丝 +600 · 仅累本人 (+20 疲劳)")
	room_stage.add_room_pin("office_binder", "卡册", "%d/6" % _state.hand.size(), Vector2(820, 445), KpopUiStyle.COL_PINK,
		"实体小卡与曲库档案", "翻看打歌策略小卡、永久解锁曲风/概念与绝妙组合图鉴")
	room_stage.add_room_pin("office_blueprint", "蓝图", "%d/2" % _state.expansions.size(), Vector2(785, 290), KpopUiStyle.COL_GREEN,
		"工作室扩建与座驾蓝图", "与房东朴大叔商议功能间扩建与保姆车升级路线")


func _setup_practice_world() -> void:
	_room_lbl.text = "🎤 成员练习室（点击设施上课 · 点击小人镜头特写 · F3 调试地板区）"
	# 严格按 practice.jpg 1280×720 标定的 1 点透视木地板 6 边形（精准避开电钢、麦架、环形灯、沙发与底栏！）
	var poly := PackedVector2Array([
		Vector2(425, 504), Vector2(890, 504), Vector2(880, 558),
		Vector2(935, 610), Vector2(285, 610), Vector2(365, 558)
	])
	# 四大课程的 4 人预设防重叠站位槽（均严格落在可行走木地板多边形内）
	var stations: Dictionary = {
		"vocal":   [Vector2(435, 522), Vector2(495, 552), Vector2(395, 578), Vector2(545, 525)],
		"stage":   [Vector2(495, 545), Vector2(595, 565), Vector2(695, 565), Vector2(795, 545)],
		"charm":   [Vector2(855, 525), Vector2(780, 558), Vector2(860, 588), Vector2(705, 530)],
		"concept": [Vector2(760, 518), Vector2(845, 535), Vector2(680, 548), Vector2(815, 585)]
	}
	room_stage.configure_room("practice", poly, stations, _state.group_name)

	var pins: Array = [
		["vocal", "声乐", Vector2(235, 425), KpopUiStyle.COL_CYAN, "声乐唱作课 (1 AP)", "🎤 全团 Vocal +5（特长 +7）· 疲劳 +10 · 进度 +25%"],
		["stage", "舞台", Vector2(640, 395), KpopUiStyle.COL_PINK, "刀群舞舞台课 (1 AP)", "💃 全团 Stage +5（特长 +7）· 疲劳 +10 · 进度 +25%"],
		["charm", "魅力", Vector2(965, 345), KpopUiStyle.COL_GOLD, "魅力网感课 (1 AP)", "✨ 全团 Charm +5（特长 +7）· 疲劳 +10 · 进度 +25%"],
		["concept", "概念", Vector2(1130, 365), KpopUiStyle.COL_VIOLET, "概念美学课 (1 AP)", "🖤 全团 Charm +5（特长 +7）· 疲劳 +10 · 进度 +25%"]
	]
	for pd in pins:
		var ck: String = str(pd[0])
		room_stage.add_room_pin("course:" + ck, str(pd[1]), "%d%%" % int(_state.course_progress.get(ck, 0)), pd[2], pd[3], str(pd[4]), str(pd[5]))

	var init_feet: Array[Vector2] = [
		Vector2(455, 534), Vector2(590, 576), Vector2(725, 594),
		Vector2(855, 544) if _state.mina_anxiety else Vector2(820, 536)
	]
	for i in range(_state.members.size()):
		room_stage.add_member_actor(i, init_feet[mini(i, init_feet.size() - 1)], true, i == 3 and _state.mina_anxiety)


func _setup_city_world() -> void:
	var tcfg: Dictionary = _db.get_transport_cfg(_state.transport_tier)
	var nap_r: int = int(tcfg.get("commute_nap_recovery", 0))
	var nap_s: String = (" · 首次通勤打盹 -%d 疲劳" % nap_r) if nap_r > 0 else ""
	_room_lbl.text = "🚐 首尔外出目的地（座驾：%s · %d AP/日%s）" % [str(tcfg.get("name", "")), int(tcfg.get("ap_max", 4)), nap_s]
	room_stage.configure_room("hongdae_street", PackedVector2Array(), {})

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.04, 0.11, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_city_overlay.add_child(dim)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 48.0; vb.offset_bottom = -114.0
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	_city_overlay.add_child(vb)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	vb.add_child(row)

	row.add_child(_make_city_card("hongdae_street", "", "弘大街头广场", "拍摄短视频营业", "1 AP", KpopUiStyle.COL_PINK,
		"♥ 粉丝 +1,200（魅力≥60 再 +400）· 疲劳 +10 · 触发交通通勤过场", _state.ap >= 1,
		func() -> void: _emit_action(KpopPrepRules.do_short_video(_state))
	))
	row.add_child(_make_city_card("bbq_shop", "kpop_base:npc_bbq_owner", "弘大深夜烤肉店", "顺伊姨母烤肉团建", "1 AP · ₩15k", KpopUiStyle.COL_GREEN,
		"💤 全员疲劳 -30 · ♥ 全员信任 +10 · ✨ 当日首次额外 +1 AP", _state.ap >= 1 and _state.funds >= 15000,
		func() -> void: _emit_action(KpopPrepRules.do_bbq_rest(_state))
	))
	row.add_child(_make_city_card("hongdae_street", "kpop_base:npc_cafe_barista", "深夜手冲咖啡馆", "陆哥护嗓解压特调", "1 AP · ₩6k", KpopUiStyle.COL_GOLD,
		"☕ 全员疲劳 -20 · ♥ 信任 +5 · 🎤 最低 Vocal 成员 +4（防安可车祸）", _state.ap >= 1 and _state.funds >= 6000,
		func() -> void: _emit_action(KpopPrepRules.do_cafe_relax(_state))
	))

	var urow := HBoxContainer.new()
	urow.alignment = BoxContainer.ALIGNMENT_CENTER
	urow.add_theme_constant_override("separation", 14)
	vb.add_child(urow)
	for td in [[1, "📺 汝矣岛三大电视台（崔PD · D社情报网）"], [2, "💎 清潭洞高奢摄影棚（时尚主编 · 静谧高奢）"]]:
		var open_f: bool = _state.transport_tier >= int(td[0])
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(
			Color(0.09, 0.16, 0.24, 0.92) if open_f else Color(0.08, 0.08, 0.14, 0.80),
			KpopUiStyle.COL_CYAN if open_f else Color(0.35, 0.35, 0.45, 0.5), 14, 6
		))
		pill.add_child(KpopUiStyle.make_label(("%s %s" % ["✓ 已通车 ·" if open_f else "🔒 升级保姆车解锁 ·", str(td[1])]), 12, KpopUiStyle.COL_CYAN if open_f else KpopUiStyle.COL_SUB))
		urow.add_child(pill)


func _make_city_card(bg_key: String, npc_id: String, loc: String, act_lbl: String, badge: String, col: Color, tip: String, enabled: bool, cb: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(286, 276)
	p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.11, 0.09, 0.20, 0.94), col, 16, 12, 2))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)

	var thumb := Control.new()
	thumb.custom_minimum_size = Vector2(256, 124)
	thumb.clip_contents = true
	vb.add_child(thumb)
	var bgt := TextureRect.new()
	bgt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bgt.texture = _db.load_bg_texture(bg_key)
	thumb.add_child(bgt)
	if npc_id != "" and _db.npcs_by_id.has(npc_id):
		var nch := TextureRect.new()
		nch.anchor_left = 0.58; nch.anchor_right = 0.98; nch.anchor_top = 0.08; nch.anchor_bottom = 0.98
		nch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		nch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		nch.texture = _db.load_npc_chibi(_db.npcs_by_id[npc_id])
		thumb.add_child(nch)

	var ll := KpopUiStyle.make_label(loc, 16, KpopUiStyle.COL_TEXT)
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ll)
	var bp := PanelContainer.new()
	bp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bp.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.08, 0.08, 0.16, 0.9), col, 12, 2))
	bp.add_child(KpopUiStyle.make_label(badge, 11, col))
	vb.add_child(bp)
	var btn := Button.new()
	btn.text = act_lbl
	btn.custom_minimum_size = Vector2(0, 38)
	btn.disabled = not enabled
	KpopUiStyle.style_button(btn, col, true, 12)
	_tooltip.bind_control(btn, "%s · %s" % [loc, act_lbl], tip, "", col)
	btn.pressed.connect(func() -> void: _tooltip.hide_hint(); cb.call())
	vb.add_child(btn)
	return p


func _on_room_pin_clicked(pin_id: String, wpos: Vector2) -> void:
	if pin_id == "office_intel":
		room_stage.focus_world_point(wpos, 1.18, Vector2(-120, 0))
		modals.open_office_intel(_db, _state)
	elif pin_id == "office_gig":
		room_stage.focus_world_point(wpos, 1.18, Vector2(0, -40))
		modals.open_office_gig(_db, _state)
	elif pin_id == "office_binder":
		room_stage.focus_world_point(wpos, 1.18, Vector2(120, 0))
		modals.open_office_binder(_db, _state, _tooltip)
	elif pin_id == "office_blueprint":
		room_stage.focus_world_point(wpos, 1.18, Vector2(120, 0))
		modals.open_office_blueprint(_db, _state)
	elif pin_id.begins_with("course:"):
		var ck: String = pin_id.substr(7)
		var res: Dictionary = KpopPrepRules.do_course(_db, _state, ck)
		if not bool(res.get("ok", false)):
			toast_requested.emit(str(res.get("err", "")))
			return
		room_stage.scurry_to_station(ck, func() -> void: action_executed.emit(res))


func _emit_action(res: Dictionary) -> void:
	if bool(res.get("ok", false)): action_executed.emit(res)
	else: toast_requested.emit(str(res.get("err", "")))


func _on_gig_dispatched(member_idx: int) -> void:
	_emit_action(KpopPrepRules.do_commercial_gig(_state, member_idx))


func _on_expansion_room_clicked(exp_id: String) -> void:
	_emit_action(KpopPrepRules.do_expansion_room_action(_state, exp_id))
