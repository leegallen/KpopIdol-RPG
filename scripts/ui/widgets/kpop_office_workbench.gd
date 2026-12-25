class_name KpopOfficeWorkbench
extends Control

## 队长办公室 · 老板工作台界面（无 Q 版小人、无房东、零二次弹窗：企划立项/新歌进度/宿敌情报/商演直派/卡册）

signal kickoff_requested
signal concept_research_requested
signal concept_polish_requested
signal gig_dispatched(member_idx: int)
signal binder_requested


func rebuild(db: KpopDataLoader, state: KpopRunState, _tooltip: KpopHoverTooltip) -> void:
	for ch in get_children():
		ch.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.04, 0.11, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 46)
	margin.add_theme_constant_override("margin_bottom", 112)
	add_child(margin)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	margin.add_child(grid)

	grid.add_child(_build_project_card(db, state))
	grid.add_child(_build_rival_card(db, state))
	grid.add_child(_build_gig_card(db, state))
	grid.add_child(_build_binder_card(db, state))


func _make_card_shell(accent: Color) -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.09, 0.08, 0.17, 0.92), accent, 14, 14, 2))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	return [p, vb]


func _build_project_card(db: KpopDataLoader, state: KpopRunState) -> PanelContainer:
	var pair: Array = _make_card_shell(KpopUiStyle.COL_PINK if state.is_production() else KpopUiStyle.COL_GOLD)
	var p: PanelContainer = pair[0] as PanelContainer
	var vb: VBoxContainer = pair[1] as VBoxContainer

	if state.is_offseason():
		vb.add_child(KpopUiStyle.make_label("📅 空白期休整与经营（余 %d 天）" % state.prep_days_left, 16, KpopUiStyle.COL_GOLD))
		vb.add_child(KpopUiStyle.make_label(
			"空白期适合：去【首尔外出】找声乐老师/去舞蹈教室/弘大拍短视频/找朴大叔扩建换车，或在办公室拉片采风、接商演攒钱。",
			12, KpopUiStyle.COL_TEXT, true
		))
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(sp)
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 10)
		vb.add_child(btn_row)
		var res_b := Button.new()
		res_b.text = "🎬 企划拉片采风 (1 AP · %d%%)" % int(state.course_progress.get("concept", 0))
		res_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		res_b.custom_minimum_size = Vector2(0, 42)
		res_b.disabled = (state.ap < 1)
		KpopUiStyle.style_button(res_b, KpopUiStyle.COL_VIOLET, true, 10)
		res_b.pressed.connect(func() -> void: concept_research_requested.emit())
		btn_row.add_child(res_b)
		var go := Button.new()
		go.text = "🚀 立项 Q%d 本季新歌 ➔" % state.season
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go.custom_minimum_size = Vector2(0, 42)
		KpopUiStyle.style_button(go, KpopUiStyle.COL_PINK, true, 10)
		go.pressed.connect(func() -> void: kickoff_requested.emit())
		btn_row.add_child(go)
	else:
		var spj: Dictionary = state.song_project
		var calc: Dictionary = KpopComebackRules.compute_score_breakdown(db, state)
		var bars: Dictionary = calc["bars"]
		vb.add_child(KpopUiStyle.make_label(
			"📀 本季新歌制作中 · %s × %s（D-%d）" % [str(spj.get("genre_name", "")), str(spj.get("concept_name", "")), state.prep_days_left],
			15, KpopUiStyle.COL_PINK
		))
		var combo: Dictionary = spj.get("combo", {})
		var tags: Array[String] = ["已灌分 %d 次" % int(spj.get("sessions", 0))]
		if not combo.is_empty(): tags.append("★ " + str(combo.get("title", "")))
		if bool(spj.get("trend_hit", false)): tags.append("🔥 风口 +300")
		if state.is_team_spirit_active(): tags.append("★ 团魂 +400")
		vb.add_child(KpopUiStyle.make_label("  |  ".join(tags), 12, KpopUiStyle.COL_GOLD, true))

		for row_d in [
			["🎵 音乐实力", int(spj.get("music", 0)), int(bars.get("music", 0)), KpopUiStyle.COL_CYAN],
			["🔥 舞台表现", int(spj.get("stage", 0)), int(bars.get("stage", 0)), KpopUiStyle.COL_PINK],
			["📣 粉丝宣发", int(spj.get("promo", 0)), int(bars.get("promo", 0)), KpopUiStyle.COL_GOLD]
		]:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 8)
			vb.add_child(h)
			var l := KpopUiStyle.make_label(str(row_d[0]), 12, row_d[3])
			l.custom_minimum_size = Vector2(92, 0)
			h.add_child(l)
			var pb := ProgressBar.new()
			pb.max_value = 3500.0
			pb.value = float(row_d[2])
			pb.show_percentage = false
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pb.custom_minimum_size = Vector2(0, 16)
			h.add_child(pb)
			h.add_child(KpopUiStyle.make_label("歌+%d ➔ %d" % [int(row_d[1]), int(row_d[2])], 12, row_d[3]))
		vb.add_child(KpopUiStyle.make_label(
			"当前预估总分：%d  vs  宿敌 %d（练习室录唱编舞 / 弘大拍预热 / 办公室打磨企划）" % [int(calc["total"]), int(calc["rival_total"])],
			12, KpopUiStyle.COL_GREEN if int(calc["total"]) >= int(calc["rival_total"]) else KpopUiStyle.COL_GOLD, true
		))
		var pol := Button.new()
		pol.text = "🎨 办公室全案视觉打磨 (1 AP · 三项均衡灌分)"
		pol.custom_minimum_size = Vector2(0, 34)
		pol.disabled = (state.ap < 1)
		KpopUiStyle.style_button(pol, KpopUiStyle.COL_VIOLET, true, 10)
		pol.pressed.connect(func() -> void: concept_polish_requested.emit())
		vb.add_child(pol)
	return p


func _build_rival_card(db: KpopDataLoader, state: KpopRunState) -> PanelContainer:
	var pair: Array = _make_card_shell(KpopUiStyle.COL_CYAN)
	var p: PanelContainer = pair[0] as PanelContainer
	var vb: VBoxContainer = pair[1] as VBoxContainer
	var scfg: Dictionary = db.get_season_cfg(state.season)
	var rbars: Dictionary = scfg.get("rival_bars", {})

	vb.add_child(KpopUiStyle.make_label("📋 %s 宿敌与当季流行风口" % str(scfg.get("code", "Q1")), 16, KpopUiStyle.COL_CYAN))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	vb.add_child(body)

	var rtex: Texture2D = db.load_asset_texture(str(scfg.get("rival_portrait", "")))
	if rtex != null:
		var rtr := TextureRect.new()
		rtr.custom_minimum_size = Vector2(104, 150)
		rtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rtr.texture = rtex
		body.add_child(rtr)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	body.add_child(info)
	info.add_child(KpopUiStyle.make_label("%s · %s" % [str(scfg.get("rival_ace_name", "")), str(scfg.get("album_scale", ""))], 13, KpopUiStyle.COL_GOLD, true))
	info.add_child(KpopUiStyle.make_label(
		"目标 %d 分（音乐 %d + 舞台 %d + 宣发 %d）" % [
			int(scfg.get("target_total", 3200)), int(rbars.get("music", 0)), int(rbars.get("stage", 0)), int(rbars.get("promo", 0))
		], 12, KpopUiStyle.COL_CYAN, true
	))
	info.add_child(KpopUiStyle.make_label(
		"🎤 安可底线：全员 Vocal ≥ %d（封神均分 ≥ %d）" % [int(scfg.get("encore_min_vocal", 42)), int(scfg.get("encore_god_vocal", 62))],
		12, KpopUiStyle.COL_TEXT
	))
	info.add_child(KpopUiStyle.make_label(
		"🔥 当季风口：【%s】\n⏭ 下季预告：【%s】" % [
			db.lookup_trend_name(state.current_trend_id),
			db.lookup_trend_name(state.next_trend_id) if state.next_trend_id != "" else "Q4 年末最终决战"
		], 12, KpopUiStyle.COL_PINK, true
	))
	return p


func _build_gig_card(db: KpopDataLoader, state: KpopRunState) -> PanelContainer:
	var pair: Array = _make_card_shell(KpopUiStyle.COL_GOLD)
	var p: PanelContainer = pair[0] as PanelContainer
	var vb: VBoxContainer = pair[1] as VBoxContainer
	vb.add_child(KpopUiStyle.make_label("💼 单人商业通告直派（2 AP · 仅累本人 +20 疲劳 · 粉丝 +600）", 15, KpopUiStyle.COL_GOLD))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	for i in range(state.members.size()):
		var m: Dictionary = state.members[i]
		var mid: String = str(m.get("id", ""))
		var fat: int = int(m.get("fatigue", 10))
		var pay: int = 50000 + int(m.get("charm", 45)) * 500
		if mid == "kpop_base:m3_visual" and fat < 70 and not state.mina_anxiety: pay += 20000
		if state.has_expansion("styling_room"): pay += 20000

		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.13, 0.11, 0.22, 0.94), KpopUiStyle.COL_GOLD if fat < 70 else KpopUiStyle.COL_DANGER, 10, 6, 1))
		row.add_child(cell)

		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 3)
		cell.add_child(cvb)

		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(58, 72)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = db.load_member_chibi(m)
		cvb.add_child(av)

		var nm := KpopUiStyle.make_label(str(m.get("name", "")), 12, KpopUiStyle.COL_TEXT)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cvb.add_child(nm)
		var st_l := KpopUiStyle.make_label("₩%dk · 累%d" % [int(pay / 1000), fat], 11, KpopUiStyle.COL_GREEN if fat < 70 else KpopUiStyle.COL_DANGER)
		st_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cvb.add_child(st_l)

		var btn := Button.new()
		btn.text = "派遣"
		btn.custom_minimum_size = Vector2(0, 26)
		btn.disabled = (state.ap < 2)
		KpopUiStyle.style_button(btn, KpopUiStyle.COL_GOLD, true, 8)
		var ic: int = i
		btn.pressed.connect(func() -> void: gig_dispatched.emit(ic))
		cvb.add_child(btn)
	return p


func _build_binder_card(db: KpopDataLoader, state: KpopRunState) -> PanelContainer:
	var pair: Array = _make_card_shell(KpopUiStyle.COL_VIOLET)
	var p: PanelContainer = pair[0] as PanelContainer
	var vb: VBoxContainer = pair[1] as VBoxContainer
	var found_c: int = (state.meta_profile.get("discovered_combos", []) as Array).size()

	vb.add_child(KpopUiStyle.make_label("🃏 实体小卡与曲风图鉴", 15, KpopUiStyle.COL_VIOLET))
	vb.add_child(KpopUiStyle.make_label(
		"手牌策略小卡：%d / 6 张   ·   绝妙组合图鉴：%d / %d" % [state.hand.size(), found_c, db.combos.size()],
		13, KpopUiStyle.COL_GOLD
	))
	var g_names: Array[String] = []
	for gid in state.unlocked_genres: g_names.append(str(db.genres_by_id.get(gid, {}).get("name", gid)))
	var c_names: Array[String] = []
	for cid in state.unlocked_concepts: c_names.append(str(db.concepts_by_id.get(cid, {}).get("name", cid)))
	vb.add_child(KpopUiStyle.make_label("🎵 已解锁曲风（%d/6）：%s" % [g_names.size(), " / ".join(g_names)], 12, KpopUiStyle.COL_CYAN, true))
	vb.add_child(KpopUiStyle.make_label("🎨 已解锁概念（%d/6）：%s" % [c_names.size(), " / ".join(c_names)], 12, KpopUiStyle.COL_PINK, true))

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)
	var open_b := Button.new()
	open_b.text = "🃏 翻开实体策略小卡册（查看完整手牌）"
	open_b.custom_minimum_size = Vector2(0, 38)
	KpopUiStyle.style_button(open_b, KpopUiStyle.COL_VIOLET, true, 10)
	open_b.pressed.connect(func() -> void: binder_requested.emit())
	vb.add_child(open_b)
	return p
