class_name KpopStudioHub
extends Control

## 筹备主屏（办公室=老板工作台界面 | 练习室=唯一活态2.5D舞台 | 首尔外出=4张据点卡片含房东物业）

signal action_executed(cutscene_payload: Dictionary)
signal kickoff_requested
signal state_mutated(toast_msg: String)
signal turn_ended
signal toast_requested(msg: String)

var _db: KpopDataLoader
var _state: KpopRunState
var _tooltip: KpopHoverTooltip
var _phone: KpopPhoneOverlay
var _headless: bool = false

var current_room: String = "office"   # office(工作台) | practice(2.5D舞台) | city(外出卡片)
var room_stage: KpopRoomStage
var dock_bar: KpopDockBar
var modals: KpopRoomModals

var _room_lbl: Label
var _news_lbl: Label
var _song_strip: PanelContainer
var _song_strip_lbl: Label
var _office_workbench: KpopOfficeWorkbench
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
	# 1. 全屏底层 2.5D 世界舞台（练习室为活态漫步舞台；办公室与外出仅复用其16:9实景背景）
	room_stage = KpopRoomStage.new()
	room_stage.setup(_db, _state, _tooltip, _headless)
	room_stage.member_clicked.connect(func(midx: int, _wpos: Vector2) -> void:
		modals.open_member_profile(_db, _state, midx)
	)
	room_stage.pin_clicked.connect(_on_room_pin_clicked)
	add_child(room_stage)

	# 2. 队长办公室工作台界面（无 Q 版小人、无房东、零二次弹窗）
	_office_workbench = KpopOfficeWorkbench.new()
	_office_workbench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_office_workbench.kickoff_requested.connect(func() -> void: kickoff_requested.emit())
	_office_workbench.gig_dispatched.connect(_on_gig_dispatched)
	_office_workbench.binder_requested.connect(func() -> void: modals.open_office_binder(_db, _state, _tooltip))
	_office_workbench.visible = false
	add_child(_office_workbench)

	# 3. 首尔外出据点卡片浮层
	_city_overlay = Control.new()
	_city_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_city_overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	_city_overlay.visible = false
	add_child(_city_overlay)

	# 4. 悬浮顶标 + 制作期新歌存钱罐条 + 无框拟物底栏
	var hud_vb := VBoxContainer.new()
	hud_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_vb.offset_left = 14.0; hud_vb.offset_right = -14.0
	hud_vb.offset_top = 8.0; hud_vb.offset_bottom = -6.0
	hud_vb.add_theme_constant_override("separation", 6)
	hud_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_vb)

	var top_strip := HBoxContainer.new()
	top_strip.add_theme_constant_override("separation", 10)
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_vb.add_child(top_strip)

	var rp := PanelContainer.new()
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.08, 0.07, 0.16, 0.86), KpopUiStyle.COL_CYAN, 14, 4))
	top_strip.add_child(rp)
	_room_lbl = KpopUiStyle.make_label("办公室", 12, KpopUiStyle.COL_CYAN)
	rp.add_child(_room_lbl)

	var np := PanelContainer.new()
	np.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	np.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.07, 0.06, 0.14, 0.78), Color(0.45, 0.40, 0.65, 0.45), 14, 4))
	top_strip.add_child(np)
	_news_lbl = KpopUiStyle.make_label("", 12, KpopUiStyle.COL_GOLD)
	np.add_child(_news_lbl)

	# 开罗式实时新歌存钱罐浮条（仅在练习室制作期显示）
	_song_strip = PanelContainer.new()
	_song_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_song_strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_song_strip.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.14, 0.07, 0.22, 0.90), KpopUiStyle.COL_PINK, 16, 5))
	_song_strip.visible = false
	hud_vb.add_child(_song_strip)
	_song_strip_lbl = KpopUiStyle.make_label("", 12, KpopUiStyle.COL_GOLD)
	_song_strip.add_child(_song_strip_lbl)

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
	modals.property_changed.connect(func(msg: String) -> void: state_mutated.emit(msg))
	modals.modal_closed.connect(func() -> void: room_stage.reset_camera())
	add_child(modals)


func switch_room(room_id: String) -> void:
	current_room = room_id
	refresh()


func refresh() -> void:
	var scfg: Dictionary = _db.get_season_cfg(_state.season)
	var stage_tag: String = "空白期" if _state.is_offseason() else "制作期 D-%d" % _state.prep_days_left
	_news_lbl.text = "%s %s · 风口【%s】  |  %s" % [
		str(scfg.get("code", "Q1")), stage_tag, _db.lookup_trend_name(_state.current_trend_id), _state.recent_event_banner
	]
	dock_bar.refresh(_db, _state, current_room)
	for ch in _city_overlay.get_children():
		ch.queue_free()
	_office_workbench.visible = (current_room == "office")
	_city_overlay.visible = (current_room == "city")
	_song_strip.visible = (current_room == "practice" and _state.is_production())

	match current_room:
		"office": _setup_office_workbench()
		"practice": _setup_practice_world()
		"city": _setup_city_world()


func _setup_office_workbench() -> void:
	_room_lbl.text = "📋 队长办公室 · 老板工作台（%s）" % ("空白期经营与立项" if _state.is_offseason() else "新歌制作看板")
	room_stage.configure_room("office", PackedVector2Array(), {})
	_office_workbench.rebuild(_db, _state, _tooltip)


func _setup_practice_world() -> void:
	var prod: bool = _state.is_production()
	_room_lbl.text = "🎤 成员练习室（%s · 点击小人查档案 · F3 调试）" % ("制作期：点工位给新歌灌分！" if prod else "空白期：点设施练课解锁曲风")
	if prod:
		var spj: Dictionary = _state.song_project
		var calc: Dictionary = KpopComebackRules.compute_score_breakdown(_db, _state)
		_song_strip_lbl.text = "📀 新歌【%s × %s】  🎵 音乐 +%d  |  🔥 舞台 +%d  |  📣 宣发 +%d   ➔  预估总分 %d vs 宿敌 %d" % [
			str(spj.get("genre_name", "")), str(spj.get("concept_name", "")),
			int(spj.get("music", 0)), int(spj.get("stage", 0)), int(spj.get("promo", 0)),
			int(calc["total"]), int(calc["rival_total"])
		]

	var poly := PackedVector2Array([
		Vector2(425, 504), Vector2(890, 504), Vector2(880, 558),
		Vector2(935, 610), Vector2(285, 610), Vector2(365, 558)
	])
	var stations: Dictionary = {
		"vocal":   [Vector2(435, 522), Vector2(495, 552), Vector2(395, 578), Vector2(545, 525)],
		"stage":   [Vector2(495, 545), Vector2(595, 565), Vector2(695, 565), Vector2(795, 545)],
		"charm":   [Vector2(855, 525), Vector2(780, 558), Vector2(860, 588), Vector2(705, 530)],
		"concept": [Vector2(760, 518), Vector2(845, 535), Vector2(680, 548), Vector2(815, 585)]
	}
	room_stage.configure_room("practice", poly, stations, _state.group_name)

	var ts: Dictionary = _state.get_team_stats(int(_state.song_project.get("center_idx", 0)))
	var pins: Array = []
	if prod:
		pins = [
			["vocal", "录唱", "+%d" % int(round(float(ts["team_vocal"]) * 3.0)), Vector2(235, 425), KpopUiStyle.COL_CYAN, "棚内录唱制作 (1 AP)", "🎵 往新歌灌入音乐实力分（吃全团 Vocal，触发灵光暴击再 +100！）"],
			["stage", "编舞", "+%d" % int(round(float(ts["team_stage"]) * 3.0)), Vector2(640, 395), KpopUiStyle.COL_PINK, "主打编舞抠拍 (1 AP)", "🔥 往新歌灌入舞台表现分（吃全团 Stage，暴击再 +100！）"],
			["charm", "预告", "+%d" % int(round(float(ts["team_charm"]) * 3.0)), Vector2(965, 345), KpopUiStyle.COL_GOLD, "预告定妆拍摄 (1 AP)", "📣 往新歌灌入粉丝宣发分 + 粉丝 +400（吃全团 Charm，暴击 +100！）"],
			["concept", "企划", "全项+", Vector2(1130, 365), KpopUiStyle.COL_VIOLET, "全案视觉打磨 (1 AP)", "★ 均衡往新歌三项同时灌分，适合全面补强！"]
		]
	else:
		pins = [
			["vocal", "声乐", "%d%%" % int(_state.course_progress.get("vocal", 0)), Vector2(235, 425), KpopUiStyle.COL_CYAN, "声乐基本功课 (1 AP)", "🎤 全团 Vocal +5（特长 +7）· 疲劳 +10 · 进度 +50%（2次解锁新曲风）"],
			["stage", "舞台", "%d%%" % int(_state.course_progress.get("stage", 0)), Vector2(640, 395), KpopUiStyle.COL_PINK, "刀群舞基本功课 (1 AP)", "💃 全团 Stage +5（特长 +7）· 疲劳 +10 · 进度 +50%（2次解锁新概念/曲风）"],
			["charm", "魅力", "%d%%" % int(_state.course_progress.get("charm", 0)), Vector2(965, 345), KpopUiStyle.COL_GOLD, "魅力镜头课 (1 AP)", "✨ 全团 Charm +5（特长 +7）· 疲劳 +10 · 进度 +50%"],
			["concept", "概念", "%d%%" % int(_state.course_progress.get("concept", 0)), Vector2(1130, 365), KpopUiStyle.COL_VIOLET, "概念美学课 (1 AP)", "🖤 全团 Charm +5（特长 +7）· 疲劳 +10 · 进度 +50%"]
		]
	for pd in pins:
		room_stage.add_room_pin("station:" + str(pd[0]), str(pd[1]), str(pd[2]), pd[3], pd[4], str(pd[5]), str(pd[6]))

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
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)

	var prod: bool = _state.is_production()
	row.add_child(_make_city_card(
		"hongdae_street", "", "弘大街头广场",
		"新歌 Challenge 预热" if prod else "拍摄短视频营业", "1 AP", KpopUiStyle.COL_PINK,
		"📣 新歌宣发 +150~250 · ♥ 粉丝 +1,200 · 触发通勤过场" if prod else "♥ 粉丝 +1,200（魅力≥60 再 +400）· 疲劳 +10 · 触发通勤过场",
		_state.ap >= 1, func() -> void: _emit_action(KpopPrepRules.do_short_video(_state))
	))
	row.add_child(_make_city_card(
		"bbq_shop", "kpop_base:npc_bbq_owner", "弘大深夜烤肉店", "顺伊姨母烤肉团建", "1 AP · ₩15k", KpopUiStyle.COL_GREEN,
		"💤 全员疲劳 -30 · ♥ 全员信任 +10 · ✨ 当日首次额外 +1 AP",
		_state.ap >= 1 and _state.funds >= 15000, func() -> void: _emit_action(KpopPrepRules.do_bbq_rest(_state))
	))
	row.add_child(_make_city_card(
		"hongdae_street", "kpop_base:npc_cafe_barista", "深夜手冲咖啡馆", "陆哥护嗓解压特调", "1 AP · ₩6k", KpopUiStyle.COL_GOLD,
		"☕ 全员疲劳 -20 · ♥ 信任 +5 · 🎤 最低 Vocal 成员 +4",
		_state.ap >= 1 and _state.funds >= 6000, func() -> void: _emit_action(KpopPrepRules.do_cafe_relax(_state))
	))
	row.add_child(_make_city_card(
		"office", "kpop_base:npc_landlord", "大楼物业与车行", "找朴大叔扩建 / 换车",
		"0 AP · 空白期办理" if _state.is_offseason() else "0 AP · 仅阅览", KpopUiStyle.COL_CYAN,
		"🔑 房东朴大叔在这儿！空白期可 0 AP 办理工作室扩建（每季限 1 间）与升级保姆车。",
		true, func() -> void: modals.open_property_office(_db, _state)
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
	p.custom_minimum_size = Vector2(268, 272)
	p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.11, 0.09, 0.20, 0.94), col, 16, 10, 2))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 7)
	p.add_child(vb)

	var thumb := Control.new()
	thumb.custom_minimum_size = Vector2(240, 120)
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
		nch.anchor_left = 0.56; nch.anchor_right = 0.98; nch.anchor_top = 0.06; nch.anchor_bottom = 0.98
		nch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		nch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		nch.texture = _db.load_npc_chibi(_db.npcs_by_id[npc_id])
		thumb.add_child(nch)

	var ll := KpopUiStyle.make_label(loc, 15, KpopUiStyle.COL_TEXT)
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ll)
	var bp := PanelContainer.new()
	bp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bp.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.08, 0.08, 0.16, 0.9), col, 10, 2))
	bp.add_child(KpopUiStyle.make_label(badge, 11, col))
	vb.add_child(bp)
	var btn := Button.new()
	btn.text = act_lbl
	btn.custom_minimum_size = Vector2(0, 36)
	btn.disabled = not enabled
	KpopUiStyle.style_button(btn, col, true, 12)
	_tooltip.bind_control(btn, "%s · %s" % [loc, act_lbl], tip, "", col)
	btn.pressed.connect(func() -> void: _tooltip.hide_hint(); cb.call())
	vb.add_child(btn)
	return p


func _on_room_pin_clicked(pin_id: String, _wpos: Vector2) -> void:
	if pin_id.begins_with("station:"):
		var sk: String = pin_id.substr(8)
		var res: Dictionary = KpopPrepRules.do_practice_station(_db, _state, sk)
		if not bool(res.get("ok", false)):
			toast_requested.emit(str(res.get("err", "")))
			return
		room_stage.scurry_to_station(sk, func() -> void: action_executed.emit(res))


func _emit_action(res: Dictionary) -> void:
	if bool(res.get("ok", false)): action_executed.emit(res)
	else: toast_requested.emit(str(res.get("err", "")))


func _on_gig_dispatched(member_idx: int) -> void:
	_emit_action(KpopPrepRules.do_commercial_gig(_state, member_idx))


func _on_expansion_room_clicked(exp_id: String) -> void:
	_emit_action(KpopPrepRules.do_expansion_room_action(_state, exp_id))
