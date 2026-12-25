class_name KpopRoomModals
extends Control

## 房间内轻盈浮窗合集：成员档案（独立疲劳/信任/底线）、办公室情报/通告/卡册/蓝图

signal gig_dispatched(member_idx: int)
signal property_changed(toast_msg: String)
signal modal_closed

var _card_holder: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 65
	visible = false


func close_modal() -> void:
	if not visible:
		return
	visible = false
	for ch in get_children():
		ch.queue_free()
	modal_closed.emit()


func _prepare_shell(title_txt: String, accent: Color, min_sz: Vector2) -> VBoxContainer:
	for ch in get_children():
		ch.queue_free()
	visible = true

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.07, 0.62)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			close_modal()
	)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_sz
	panel.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.10, 0.09, 0.19, 0.98), accent, 16, 16, 2))
	center.add_child(panel)
	_card_holder = panel

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hrow := HBoxContainer.new()
	vb.add_child(hrow)
	var tl := KpopUiStyle.make_label(title_txt, 18, accent)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(tl)
	var cb := Button.new()
	cb.text = "✕"
	cb.custom_minimum_size = Vector2(34, 30)
	KpopUiStyle.style_button(cb, KpopUiStyle.COL_SUB, false, 12)
	cb.pressed.connect(close_modal)
	hrow.add_child(cb)
	return vb


func open_member_profile(db: KpopDataLoader, state: KpopRunState, member_idx: int) -> void:
	var idx: int = clampi(member_idx, 0, state.members.size() - 1)
	var m: Dictionary = state.members[idx]
	var mid: String = str(m.get("id", ""))
	var is_p: bool = bool(m.get("is_player", false))
	var vb: VBoxContainer = _prepare_shell(
		"★ 成员档案 · %s（%s）" % [str(m.get("name", "")), str(m.get("role_cn", ""))],
		KpopUiStyle.COL_GOLD if is_p else KpopUiStyle.COL_PINK,
		Vector2(680, 380)
	)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	vb.add_child(body)

	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(190, 286)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = db.load_member_portrait(m)
	body.add_child(tr)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	body.add_child(info)

	var share_pct: int = int(round(state.get_solo_pop_share(idx) * 100.0))
	var fat: int = int(m.get("fatigue", 10))
	var fat_lim: int = 90 if (mid == "kpop_base:m3_visual" and state.is_member_awakened(mid)) else int(m.get("fatigue_limit", 100))
	var trust: int = int(m.get("trust", 70))

	info.add_child(KpopUiStyle.make_label(
		"🎤 Vocal %d   |   💃 Stage %d   |   ✨ Charm %d   |   人气占比 %d%%" % [
			int(m.get("vocal", 45)), int(m.get("stage", 45)), int(m.get("charm", 45)), share_pct
		], 14, KpopUiStyle.COL_CYAN
	))

	# 个人疲劳条（《大侠立志传》式个人直觉，不再混淆为全团压力）
	info.add_child(_make_meter_row(
		"个人疲劳 %d / %d%s" % [fat, fat_lim, "  ⚠ 镜头焦虑!" if (mid == "kpop_base:m3_visual" and state.mina_anxiety) else ""],
		fat, 100, KpopUiStyle.COL_DANGER if fat >= fat_lim - 15 else KpopUiStyle.COL_GOLD
	))
	if not is_p:
		var t_tag: String = " ★金羁绊觉醒" if state.is_member_awakened(mid) else (" ⚠动摇" if trust <= 30 else " (≥80金羁绊)")
		info.add_child(_make_meter_row("个人信任 %d / 100%s" % [trust, t_tag], trust, 100, KpopUiStyle.COL_GOLD if trust >= 80 else (KpopUiStyle.COL_DANGER if trust <= 30 else KpopUiStyle.COL_CYAN)))
	else:
		info.add_child(KpopUiStyle.make_label("★ 队长本人：3 位队友信任均 ≥80 且无毒唯失衡时自动点亮【团魂共鸣 +400 分】！", 12, KpopUiStyle.COL_GOLD, true))

	var trait_box := PanelContainer.new()
	trait_box.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.14, 0.12, 0.25, 0.92), KpopUiStyle.COL_VIOLET, 10, 10, 1))
	info.add_child(trait_box)
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 4)
	trait_box.add_child(tvb)
	tvb.add_child(KpopUiStyle.make_label("特性与性格底线 · 【%s】" % str(m.get("trait_name", "")), 13, KpopUiStyle.COL_GOLD))
	tvb.add_child(KpopUiStyle.make_label(str(m.get("trait_desc", "")), 12, KpopUiStyle.COL_TEXT, true))
	if state.is_member_awakened(mid):
		tvb.add_child(KpopUiStyle.make_label("★ 觉醒称号已激活：【%s】" % str(m.get("awakened_name", "")), 12, KpopUiStyle.COL_PINK))


func open_office_intel(db: KpopDataLoader, state: KpopRunState) -> void:
	var scfg: Dictionary = db.get_season_cfg(state.season)
	var vb: VBoxContainer = _prepare_shell("📋 办公室白板 · 宿敌与当季风口情报", KpopUiStyle.COL_CYAN, Vector2(740, 410))

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 16)
	vb.add_child(top_h)

	var rtex: Texture2D = db.load_asset_texture(str(scfg.get("rival_portrait", "")))
	if rtex != null:
		var rtr := TextureRect.new()
		rtr.custom_minimum_size = Vector2(140, 210)
		rtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rtr.texture = rtex
		top_h.add_child(rtr)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 8)
	top_h.add_child(rv)
	rv.add_child(KpopUiStyle.make_label(
		"%s【%s】  ·  发行规模：%s" % [str(scfg.get("code", "")), str(scfg.get("title", "")), str(scfg.get("album_scale", ""))],
		15, KpopUiStyle.COL_GOLD
	))
	rv.add_child(KpopUiStyle.make_label(
		"本季宿敌：%s（代表：%s）\n%s" % [str(scfg.get("rival_name", "")), str(scfg.get("rival_ace_name", "")), str(scfg.get("rival_desc", ""))],
		13, KpopUiStyle.COL_TEXT, true
	))

	var rbars: Dictionary = scfg.get("rival_bars", {})
	var bar_p := PanelContainer.new()
	bar_p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.14, 0.12, 0.24, 0.94), KpopUiStyle.COL_PINK, 10, 10, 1))
	rv.add_child(bar_p)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 4)
	bar_p.add_child(bvb)
	bvb.add_child(KpopUiStyle.make_label(
		"宿敌三项得分线（目标 %d）：音乐实力 %d  +  舞台表现 %d  +  粉丝宣发 %d" % [
			int(scfg.get("target_total", 3200)), int(rbars.get("music", 0)), int(rbars.get("stage", 0)), int(rbars.get("promo", 0))
		], 12, KpopUiStyle.COL_CYAN, true
	))
	bvb.add_child(KpopUiStyle.make_label(
		"全开麦安可底线：全员 Vocal ≥ %d（封神均分 ≥ %d）" % [int(scfg.get("encore_min_vocal", 42)), int(scfg.get("encore_god_vocal", 62))],
		12, KpopUiStyle.COL_GOLD
	))

	vb.add_child(KpopUiStyle.make_label("🔥 当季流行风口：【%s】  |  下季预告：【%s】" % [
		db.lookup_trend_name(state.current_trend_id),
		db.lookup_trend_name(state.next_trend_id) if state.next_trend_id != "" else "Q4 年末最终决战"
	], 13, KpopUiStyle.COL_PINK))
	vb.add_child(KpopUiStyle.make_label("📌 近期简报：" + state.recent_event_banner, 12, KpopUiStyle.COL_SUB, true))


func open_office_gig(db: KpopDataLoader, state: KpopRunState) -> void:
	var vb: VBoxContainer = _prepare_shell("💼 商业通告派遣（2 AP · 只增加被派遣成员个人疲劳！）", KpopUiStyle.COL_GOLD, Vector2(760, 420))
	vb.add_child(KpopUiStyle.make_label("选派 1 名成员单人出外务赚取经费；注意避免单人人气占比超过 45% 引发毒唯失衡。", 12, KpopUiStyle.COL_SUB, true))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	for i in range(state.members.size()):
		var m: Dictionary = state.members[i]
		var mid: String = str(m.get("id", ""))
		var fat: int = int(m.get("fatigue", 10))
		var share_pct: int = int(round(state.get_solo_pop_share(i) * 100.0))
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(166, 278)
		card.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.13, 0.11, 0.23, 0.96), KpopUiStyle.COL_GOLD if fat < 60 else KpopUiStyle.COL_DANGER, 12, 8, 1))
		row.add_child(card)
		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 5)
		card.add_child(cvb)

		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(106, 134)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = db.load_member_portrait(m)
		cvb.add_child(tr)

		cvb.add_child(KpopUiStyle.make_label(str(m.get("name", "")), 13, KpopUiStyle.COL_GOLD))
		cvb.add_child(KpopUiStyle.make_label("魅力 %d · 人气 %d%%" % [int(m.get("charm", 45)), share_pct], 11, KpopUiStyle.COL_CYAN))
		var f_txt: String = "个人疲劳 %d" % fat
		if mid == "kpop_base:m3_visual" and fat < 70 and not state.mina_anxiety:
			f_txt += " (+₩20k)"
		cvb.add_child(KpopUiStyle.make_label(f_txt, 11, KpopUiStyle.COL_DANGER if fat >= 70 else KpopUiStyle.COL_GREEN))

		var btn := Button.new()
		btn.text = "派遣出发"
		btn.disabled = (state.ap < 2)
		KpopUiStyle.style_button(btn, KpopUiStyle.COL_GOLD, true, 10)
		var ic: int = i
		btn.pressed.connect(func() -> void:
			close_modal()
			gig_dispatched.emit(ic)
		)
		cvb.add_child(btn)


func open_office_binder(db: KpopDataLoader, state: KpopRunState, tooltip: KpopHoverTooltip) -> void:
	var vb: VBoxContainer = _prepare_shell("🃏 实体小卡与曲库档案（手牌 %d/6）" % state.hand.size(), KpopUiStyle.COL_PINK, Vector2(920, 440))

	var card_row := HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override("separation", 12)
	card_row.custom_minimum_size = Vector2(0, 206)
	vb.add_child(card_row)
	if state.hand.is_empty():
		card_row.add_child(KpopUiStyle.make_label("手牌空空如也——掏出手机赴约行业大佬即可免费入手策略小卡！", 14, KpopUiStyle.COL_SUB))
	else:
		for cid in state.hand:
			var cdata: Dictionary = db.strategy_cards_by_id.get(cid, {})
			var w := KpopCardWidget.new()
			w.setup(cdata, -1, true, "")
			w.card_hovered.connect(func(cd: Dictionary, _ok: bool, _rsn: String) -> void:
				tooltip.show_hint("【%s】%s" % [str(cd.get("name", "")), str(cd.get("tag", ""))], str(cd.get("desc", "")), "", KpopUiStyle.act_color_for_card(cd))
			)
			w.card_unhovered.connect(func() -> void: tooltip.hide_hint())
			card_row.add_child(w)

	var g_names: Array[String] = []
	for gid in state.unlocked_genres:
		g_names.append(str(db.genres_by_id.get(gid, {}).get("name", gid)))
	var c_names: Array[String] = []
	for cid in state.unlocked_concepts:
		c_names.append(str(db.concepts_by_id.get(cid, {}).get("name", cid)))
	vb.add_child(KpopUiStyle.make_label("🎵 已解锁曲风（%d/6）：%s" % [g_names.size(), " / ".join(g_names)], 12, KpopUiStyle.COL_CYAN, true))
	vb.add_child(KpopUiStyle.make_label("🎨 已解锁概念（%d/6）：%s" % [c_names.size(), " / ".join(c_names)], 12, KpopUiStyle.COL_PINK, true))
	var found_c: int = (state.meta_profile.get("discovered_combos", []) as Array).size()
	vb.add_child(KpopUiStyle.make_label("★ 跨周目「绝妙组合」图鉴已点亮：%d / %d" % [found_c, db.combos.size()], 13, KpopUiStyle.COL_GOLD))


func open_property_office(db: KpopDataLoader, state: KpopRunState) -> void:
	var can_shop: bool = state.is_offseason()
	var vb: VBoxContainer = _prepare_shell(
		"🔑 大楼物业与车行 · 房东朴大叔（%s）" % ("空白期 0 AP 随时办理！" if can_shop else "制作冲刺期暂不施工 · 仅阅览"),
		KpopUiStyle.COL_GREEN, Vector2(820, 480)
	)
	var tcfg: Dictionary = db.get_transport_cfg(state.transport_tier)
	var head_h := HBoxContainer.new()
	head_h.add_theme_constant_override("separation", 14)
	vb.add_child(head_h)
	var landlord: Dictionary = db.npcs_by_id.get("kpop_base:npc_landlord", {})
	var ltex: Texture2D = db.load_npc_portrait(landlord)
	if ltex != null:
		var ltr := TextureRect.new()
		ltr.custom_minimum_size = Vector2(96, 126)
		ltr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ltr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ltr.texture = ltex
		head_h.add_child(ltr)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", 6)
	head_h.add_child(lv)
	lv.add_child(KpopUiStyle.make_label("「房租大叔给你们缓着！趁着空白期手头宽裕，要换保姆车还是砸墙扩建功能间，大叔立马安排！」", 12, KpopUiStyle.COL_GOLD, true))
	lv.add_child(KpopUiStyle.make_label(
		"🚐 当前座驾：【%s】（每日 %d AP · 首次外出补觉 -%d 疲劳）" % [str(tcfg.get("name", "")), int(tcfg.get("ap_max", 4)), int(tcfg.get("commute_nap_recovery", 0))],
		12, KpopUiStyle.COL_CYAN, true
	))

	# 座驾升级直购按钮
	var tst: Dictionary = KpopComebackRules.get_next_transport_status(db, state)
	if bool(tst.get("maxed", false)):
		lv.add_child(KpopUiStyle.make_label("✓ 已配备顶配星空保姆车（6 AP 满配）", 12, KpopUiStyle.COL_GREEN))
	else:
		var ncfg: Dictionary = tst.get("cfg", {})
		var can_t: bool = can_shop and bool(tst.get("can_buy", false))
		var tbtn := Button.new()
		tbtn.text = "🚐 升级【%s】(₩%d · AP升至%d)%s" % [
			str(ncfg.get("name", "")), int(tst.get("cost", 0)), int(ncfg.get("ap_max", 5)),
			"" if can_t else (" — " + (str(tst.get("reason", "")) if can_shop else "仅空白期可换车"))
		]
		tbtn.custom_minimum_size = Vector2(0, 36)
		tbtn.disabled = not can_t
		KpopUiStyle.style_button(tbtn, KpopUiStyle.COL_CYAN, can_t, 10)
		tbtn.pressed.connect(func() -> void:
			var err: String = KpopComebackRules.buy_transport_upgrade(db, state)
			if err == "":
				state.ap = mini(state.get_ap_max(db), state.ap + 1)
				property_changed.emit("🚐 已提新车【%s】！每日 AP 上限升至 %d！" % [str(ncfg.get("name", "")), state.get_ap_max(db)])
				open_property_office(db, state)
			else:
				property_changed.emit(err)
		)
		lv.add_child(tbtn)

	vb.add_child(KpopUiStyle.make_label("🏠 工作室原址扩建（整局限 %d/2 间 · 本季额度 %d/1 · 完工立刻长出底栏专属图标！）" % [state.expansions.size(), state.expansions_built_this_season], 13, KpopUiStyle.COL_PINK))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	for ex in db.expansions:
		var eid: String = str(ex.get("id", ""))
		var owned: bool = state.has_expansion(eid)
		var cost: int = int(ex.get("cost", 65000))
		var can_b: bool = can_shop and (not owned) and (state.expansions_built_this_season < 1) and (state.expansions.size() < KpopRunState.EXPANSION_SLOT_LIMIT) and (state.funds >= cost)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(
			Color(0.12, 0.19, 0.16, 0.94) if owned else Color(0.13, 0.12, 0.22, 0.92),
			KpopUiStyle.COL_GREEN if owned else (KpopUiStyle.COL_PINK if can_b else Color(0.4, 0.38, 0.56, 0.6)), 10, 10, 1
		))
		grid.add_child(card)
		var evb := VBoxContainer.new()
		evb.add_theme_constant_override("separation", 4)
		card.add_child(evb)
		evb.add_child(KpopUiStyle.make_label("%s %s  ·  %s" % [str(ex.get("icon", "🏠")), str(ex.get("name", "")), "✓ 已完工" if owned else "₩%d" % cost], 13, KpopUiStyle.COL_GOLD if owned else KpopUiStyle.COL_TEXT))
		evb.add_child(KpopUiStyle.make_label(str(ex.get("desc", "")), 11, KpopUiStyle.COL_SUB, true))
		if not owned:
			var bbtn := Button.new()
			bbtn.text = "🔨 立即施工 (₩%d)" % cost if can_b else ("仅空白期施工" if not can_shop else ("本季已施工1间" if state.expansions_built_this_season >= 1 else ("槽位已满" if state.expansions.size() >= 2 else "资金不足")))
			bbtn.custom_minimum_size = Vector2(0, 28)
			bbtn.disabled = not can_b
			KpopUiStyle.style_button(bbtn, KpopUiStyle.COL_PINK, can_b, 8)
			var ec: String = eid
			var en: String = str(ex.get("name", ""))
			bbtn.pressed.connect(func() -> void:
				var err2: String = KpopComebackRules.buy_expansion(db, state, ec)
				if err2 == "":
					property_changed.emit("🏠 【%s】扩建完工！底栏已新增专属入口！" % en)
					open_property_office(db, state)
				else:
					property_changed.emit(err2)
			)
			evb.add_child(bbtn)


func _make_meter_row(lbl_txt: String, val: int, max_v: int, col: Color) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 2)
	b.add_child(KpopUiStyle.make_label(lbl_txt, 12, col))
	var pb := ProgressBar.new()
	pb.max_value = float(max_v)
	pb.value = float(val)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 14)
	b.add_child(pb)
	return b
