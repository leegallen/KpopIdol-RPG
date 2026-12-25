class_name KpopPhoneOverlay
extends Control

## 拟物智能手机弹出层（参考《命运石之门》×《P5》）：点击右下角手机图标或按 Tab/P 滑出

signal invite_accepted(bubble_index: int)
signal phone_closed

var _db: KpopDataLoader
var _state: KpopRunState
var _phone_shell: PanelContainer
var _content_box: VBoxContainer
var _selected_idx: int = -1
var _active_tab: String = "chat"   # chat | contacts


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 60
	visible = false
	_build_shell()


func _build_shell() -> void:
	# 半透明点击外部关闭层
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.06, 0.45)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			close_phone()
	)
	add_child(dim)

	# 拟物手机机身（右下角竖屏，360×580）
	_phone_shell = PanelContainer.new()
	_phone_shell.anchor_left = 1.0
	_phone_shell.anchor_right = 1.0
	_phone_shell.anchor_top = 1.0
	_phone_shell.anchor_bottom = 1.0
	_phone_shell.offset_left = -390.0
	_phone_shell.offset_right = -24.0
	_phone_shell.offset_top = -608.0
	_phone_shell.offset_bottom = -20.0
	var bezel := StyleBoxFlat.new()
	bezel.bg_color = Color(0.07, 0.07, 0.13, 0.99)
	bezel.border_color = Color(0.76, 0.78, 0.92, 0.85)
	bezel.set_border_width_all(4)
	bezel.set_corner_radius_all(30)
	bezel.set_content_margin_all(14)
	bezel.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	bezel.shadow_size = 24
	_phone_shell.add_theme_stylebox_override("panel", bezel)
	add_child(_phone_shell)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_phone_shell.add_child(vb)

	# 手机刘海与状态栏
	var status_row := HBoxContainer.new()
	vb.add_child(status_row)
	var clk := KpopUiStyle.make_label("21:18", 11, KpopUiStyle.COL_TEXT)
	clk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(clk)
	var notch := PanelContainer.new()
	notch.custom_minimum_size = Vector2(96, 12)
	notch.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.02, 0.02, 0.04, 1.0), Color(0.2, 0.2, 0.28, 0.8), 6, 0, 1))
	status_row.add_child(notch)
	var sig := KpopUiStyle.make_label("5G  🔋88%", 11, KpopUiStyle.COL_CYAN)
	sig.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sig.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_row.add_child(sig)

	# App 顶栏 + 切换页签 + 收起手机
	var app_row := HBoxContainer.new()
	app_row.add_theme_constant_override("separation", 6)
	vb.add_child(app_row)

	var chat_tab := Button.new()
	chat_tab.text = "💬 消息"
	chat_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	KpopUiStyle.style_button(chat_tab, KpopUiStyle.COL_PINK, true, 14)
	chat_tab.pressed.connect(func() -> void:
		_active_tab = "chat"
		_selected_idx = -1
		_refresh_body()
	)
	app_row.add_child(chat_tab)

	var npc_tab := Button.new()
	npc_tab.text = "📒 人脉"
	npc_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	KpopUiStyle.style_button(npc_tab, KpopUiStyle.COL_CYAN, false, 14)
	npc_tab.pressed.connect(func() -> void:
		_active_tab = "contacts"
		_refresh_body()
	)
	app_row.add_child(npc_tab)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(36, 32)
	KpopUiStyle.style_button(close_btn, KpopUiStyle.COL_SUB, false, 14)
	close_btn.pressed.connect(close_phone)
	app_row.add_child(close_btn)

	# 手机屏幕主体
	var screen := PanelContainer.new()
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.11, 0.10, 0.19, 0.98), Color(0.28, 0.26, 0.44, 0.7), 16, 10, 1))
	vb.add_child(screen)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_content_box)

	# 底部 Home 指示条
	var home_bar := ColorRect.new()
	home_bar.custom_minimum_size = Vector2(110, 4)
	home_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	home_bar.color = Color(0.75, 0.78, 0.92, 0.55)
	vb.add_child(home_bar)


func open_phone(db: KpopDataLoader, state: KpopRunState) -> void:
	_db = db
	_state = state
	_selected_idx = -1
	_active_tab = "chat"
	_refresh_body()
	visible = true
	_phone_shell.offset_top = 40.0
	_phone_shell.offset_bottom = 628.0
	var tw: Tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel(true)
	tw.tween_property(_phone_shell, "offset_top", -608.0, 0.22)
	tw.tween_property(_phone_shell, "offset_bottom", -20.0, 0.22)


func close_phone() -> void:
	if not visible:
		return
	visible = false
	phone_closed.emit()


func _refresh_body() -> void:
	for ch in _content_box.get_children():
		ch.queue_free()
	if _db == null or _state == null:
		return

	if _active_tab == "contacts":
		_content_box.add_child(KpopUiStyle.make_label("行业人脉与好感阶梯（随座驾解锁新区域）", 12, KpopUiStyle.COL_CYAN, true))
		for npc in _db.npcs:
			if str(npc.get("category", "industry")) != "industry":
				continue
			var nid: String = str(npc.get("id", ""))
			var req_t: int = int(npc.get("min_transport", 0))
			var locked: bool = req_t > _state.transport_tier
			var rk: int = int(_state.npc_ranks.get(nid, 0))
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(
				Color(0.14, 0.13, 0.24, 0.95) if not locked else Color(0.09, 0.09, 0.14, 0.7),
				KpopUiStyle.COL_CYAN if not locked else Color(0.3, 0.3, 0.38, 0.5), 10, 8, 1
			))
			_content_box.add_child(card)
			var crow := HBoxContainer.new()
			crow.add_theme_constant_override("separation", 8)
			card.add_child(crow)
			var ntex: Texture2D = _db.load_npc_portrait(npc)
			if ntex != null:
				var av_n := TextureRect.new()
				av_n.custom_minimum_size = Vector2(46, 62)
				av_n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				av_n.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				av_n.texture = ntex
				av_n.modulate = Color(1, 1, 1, 1) if not locked else Color(0.35, 0.35, 0.42, 0.7)
				crow.add_child(av_n)
			var cvb := VBoxContainer.new()
			cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cvb.add_theme_constant_override("separation", 3)
			crow.add_child(cvb)
			var status_s: String = ("🔒 需%s解锁" % str(_db.get_transport_cfg(req_t).get("name", "升级座驾"))) if locked else ("Rank %d / 5" % rk)
			cvb.add_child(KpopUiStyle.make_label("%s  ·  %s" % [str(npc.get("name", "")), status_s], 12, KpopUiStyle.COL_GOLD if not locked else KpopUiStyle.COL_SUB))
			cvb.add_child(KpopUiStyle.make_label(str(npc.get("unlock_desc", "")), 11, KpopUiStyle.COL_SUB, true))
		return

	# 聊天消息页：列表或单条聊天详情
	if _state.phone_bubbles.is_empty():
		var empty_l := KpopUiStyle.make_label("今天暂时没有未读消息。\n明天会收到队友和行业伙伴的新动态！", 13, KpopUiStyle.COL_SUB, true)
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_content_box.add_child(empty_l)
		return

	if _selected_idx >= 0 and _selected_idx < _state.phone_bubbles.size():
		_build_chat_detail(_selected_idx)
		return

	_content_box.add_child(KpopUiStyle.make_label("IdolTalk · 今日未读 (%d)" % _state.phone_bubbles.size(), 12, KpopUiStyle.COL_PINK))
	for i in range(_state.phone_bubbles.size()):
		var b: Dictionary = _state.phone_bubbles[i]
		var urg: bool = bool(b.get("urgent", false))
		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.custom_minimum_size = Vector2(0, 74)
		row_btn.text = "%s%s  (%s)\n%s" % [
			"🔴 " if urg else "● ", str(b.get("sender", "")), str(b.get("time", "刚刚")),
			str(b.get("text", "")).substr(0, 26) + "…"
		]
		row_btn.add_theme_font_size_override("font_size", 12)
		KpopUiStyle.style_button(row_btn, KpopUiStyle.COL_DANGER if urg else KpopUiStyle.COL_CYAN, urg, 12)
		var idx_c: int = i
		row_btn.pressed.connect(func() -> void:
			_selected_idx = idx_c
			_refresh_body()
		)
		_content_box.add_child(row_btn)


func _build_chat_detail(idx: int) -> void:
	var b: Dictionary = _state.phone_bubbles[idx]
	var back := Button.new()
	back.text = "← 返回消息列表"
	KpopUiStyle.style_button(back, KpopUiStyle.COL_SUB, false, 8)
	back.pressed.connect(func() -> void:
		_selected_idx = -1
		_refresh_body()
	)
	_content_box.add_child(back)

	# 对方头像与聊天气泡
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	_content_box.add_child(head_row)
	var tid: String = str(b.get("target_id", ""))
	var tm: Dictionary = _state.get_member_by_id(tid)
	var sender_tex: Texture2D = null
	if not tm.is_empty():
		sender_tex = _db.load_member_portrait(tm)
	elif _db.npcs_by_id.has(tid):
		sender_tex = _db.load_npc_portrait(_db.npcs_by_id[tid])
	if sender_tex != null:
		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(54, 72)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = sender_tex
		head_row.add_child(av)
	var who_vb := VBoxContainer.new()
	who_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	head_row.add_child(who_vb)
	who_vb.add_child(KpopUiStyle.make_label(str(b.get("sender", "")), 14, KpopUiStyle.COL_GOLD))
	who_vb.add_child(KpopUiStyle.make_label("发送于 " + str(b.get("time", "刚刚")), 10, KpopUiStyle.COL_SUB))

	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.20, 0.17, 0.34, 0.98), KpopUiStyle.COL_PINK, 14, 12, 1))
	_content_box.add_child(bubble)
	bubble.add_child(KpopUiStyle.make_label(str(b.get("text", "")), 13, KpopUiStyle.COL_TEXT, true))

	var rew := PanelContainer.new()
	rew.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.10, 0.16, 0.24, 0.94), KpopUiStyle.COL_CYAN, 10, 8, 1))
	_content_box.add_child(rew)
	rew.add_child(KpopUiStyle.make_label("预期收获：" + str(b.get("reward_hint", "")), 12, KpopUiStyle.COL_CYAN, true))

	var ap_cost: int = int(b.get("ap_cost", 1))
	var reply_btn := Button.new()
	reply_btn.text = "✓ 回复并立刻赴约  (%d AP)" % ap_cost
	reply_btn.custom_minimum_size = Vector2(0, 44)
	reply_btn.disabled = (_state.ap < ap_cost)
	KpopUiStyle.style_button(reply_btn, KpopUiStyle.COL_PINK, true, 12)
	reply_btn.pressed.connect(func() -> void:
		close_phone()
		invite_accepted.emit(idx)
	)
	_content_box.add_child(reply_btn)
