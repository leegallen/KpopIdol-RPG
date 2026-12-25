class_name KpopComebackView
extends VBoxContainer

## 三幕式打歌剧场（打歌后台待机室 D-1 -> ON AIR 登台 -> 五维亮牌 + 竖版实体小卡 -> 季末升级 -> Q4 结局）

signal stage_cutscene_requested(payload: Dictionary)
signal state_changed(toast_msg: String)
signal restart_requested

var _db: KpopDataLoader
var _state: KpopRunState
var _tooltip: KpopHoverTooltip

var _sel_genre: String = ""
var _sel_concept: String = ""
var _sel_center: int = 0

var _header_lbl: Label
var _body_box: VBoxContainer
var _hand_tray: HBoxContainer


func setup(db: KpopDataLoader, state: KpopRunState, tooltip: KpopHoverTooltip) -> void:
	_db = db
	_state = state
	_tooltip = tooltip
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 18.0
	offset_right = -18.0
	offset_top = 8.0
	offset_bottom = -8.0
	add_theme_constant_override("separation", 10)

	var head_p := PanelContainer.new()
	head_p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.13, 0.08, 0.22, 0.98), KpopUiStyle.COL_PINK, 12, 10, 2))
	add_child(head_p)
	_header_lbl = KpopUiStyle.make_label("", 15, KpopUiStyle.COL_GOLD, true)
	head_p.add_child(_header_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_body_box)

	_hand_tray = HBoxContainer.new()
	_hand_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_tray.add_theme_constant_override("separation", 14)
	_hand_tray.custom_minimum_size = Vector2(0, 206)
	add_child(_hand_tray)
	refresh()


func refresh() -> void:
	if _sel_genre == "" or not _state.unlocked_genres.has(_sel_genre):
		_sel_genre = _state.unlocked_genres[0] if not _state.unlocked_genres.is_empty() else ""
	if _sel_concept == "" or not _state.unlocked_concepts.has(_sel_concept):
		_sel_concept = _state.unlocked_concepts[0] if not _state.unlocked_concepts.is_empty() else ""

	for ch in _body_box.get_children():
		ch.queue_free()
	for ch in _hand_tray.get_children():
		ch.queue_free()

	var cb: Dictionary = _state.comeback
	var scfg: Dictionary = _db.get_season_cfg(_state.season)
	var show_hand: bool = (_state.phase == "act1" and bool(cb.get("launched", false))) or _state.phase == "act2" or _state.phase == "act3"
	_hand_tray.visible = show_hand

	match _state.phase:
		"project_setup":
			_header_lbl.text = "📀 %s 新专企划立项（锁定本季主打曲风、概念与 C 位 ➔ 开启 3 周制作冲刺！）" % str(scfg.get("code", ""))
			_build_project_setup()
		"act1":
			if not bool(cb.get("launched", false)):
				_header_lbl.text = "💄 %s 回归打歌 · 第 1 周后台待机（核验主打歌，准备首秀！）  |  策略卡额度：%d 张" % [str(scfg.get("code", "")), int(cb.get("slots_left", 0))]
			else:
				_header_lbl.text = "📺 %s 打歌第 1 周【初舞台首周直播】  |  剩余策略卡额度：%d 张" % [str(scfg.get("code", "")), int(cb.get("slots_left", 0))]
			_build_act1()
			if show_hand:
				_populate_hand_cards(1)
		"act2":
			_header_lbl.text = "🔥 %s 打歌第 2 周【中场宣发冲刺】  |  剩余额度：%d 张%s" % [
				str(scfg.get("code", "")), int(cb.get("slots_left", 0)),
				" · 🔥初舞台直拍出圈！" if int(cb.get("act2_bonus", 0)) > 0 else ""
			]
			_build_act2()
			_populate_hand_cards(2)
		"act3":
			_header_lbl.text = "🏆 %s 打歌第 3 周【末放冲刺 & TOP 10 榜单揭晓】  |  剩余额度：%d 张%s" % [
				str(scfg.get("code", "")), int(cb.get("slots_left", 0)),
				" · ⚡下张卡翻倍 ×2" if bool(cb.get("active_double", false)) else ""
			]
			_build_act3()
			_populate_hand_cards(3)
		"season_end":
			_header_lbl.text = "✨ %s 季末休整（座驾按季解锁 · 工作室每季限施工 1 间）" % str(scfg.get("code", ""))
			_build_season_end()
		"ending":
			_header_lbl.text = "👑 年度终章 · 结局结算"
			_build_ending()


func _build_project_setup() -> void:
	_add_backstage_banner()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel())
	_body_box.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)

	vb.add_child(KpopUiStyle.make_label("① 锁定本季主打曲风（立刻赋予新歌初始底分）", 14, KpopUiStyle.COL_CYAN))
	var gr := HBoxContainer.new()
	gr.add_theme_constant_override("separation", 10)
	vb.add_child(gr)
	for gid in _state.unlocked_genres:
		var g: Dictionary = _db.genres_by_id.get(gid, {})
		var is_t: bool = (gid == _state.current_trend_id)
		var b := Button.new()
		b.text = "%s%s" % [str(g.get("name", gid)), " 🔥风口" if is_t else ""]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		KpopUiStyle.style_button(b, KpopUiStyle.COL_GOLD if _sel_genre == gid else KpopUiStyle.COL_CYAN, _sel_genre == gid)
		_tooltip.bind_control(b, str(g.get("name", "")), "音乐 +%d · 舞台 +%d · 宣发 +%d" % [int(g.get("music_bonus", 0)), int(g.get("stage_bonus", 0)), int(g.get("promo_bonus", 0))], str(g.get("desc", "")), KpopUiStyle.COL_CYAN)
		var gc: String = gid
		b.pressed.connect(func() -> void: _sel_genre = gc; refresh())
		gr.add_child(b)

	vb.add_child(KpopUiStyle.make_label("② 锁定舞台视觉概念", 14, KpopUiStyle.COL_PINK))
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 10)
	vb.add_child(cr)
	for cid in _state.unlocked_concepts:
		var c: Dictionary = _db.concepts_by_id.get(cid, {})
		var is_t2: bool = (cid == _state.current_trend_id)
		var b2 := Button.new()
		b2.text = "%s%s" % [str(c.get("name", cid)), " 🔥风口" if is_t2 else ""]
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.custom_minimum_size = Vector2(0, 44)
		KpopUiStyle.style_button(b2, KpopUiStyle.COL_GOLD if _sel_concept == cid else KpopUiStyle.COL_PINK, _sel_concept == cid)
		_tooltip.bind_control(b2, str(c.get("name", "")), str(c.get("desc", "")), "", KpopUiStyle.COL_PINK)
		var cc: String = cid
		b2.pressed.connect(func() -> void: _sel_concept = cc; refresh())
		cr.add_child(b2)

	var hint: String = ""
	var combo: Dictionary = _db.find_combo(_sel_genre, _sel_concept)
	if not combo.is_empty() and _state.is_combo_discovered(str(combo.get("id", ""))):
		hint = "★ 已点亮绝妙组合【%s】！" % str(combo.get("title", ""))
	if _state.last_genre_id != "" and _sel_genre == _state.last_genre_id and _sel_concept == _state.last_concept_id:
		hint += "  ⚠ 与上季风格完全重复，观众容易审美疲劳。"
	if hint != "":
		vb.add_child(KpopUiStyle.make_label(hint, 13, KpopUiStyle.COL_GOLD))

	vb.add_child(KpopUiStyle.make_label("③ 指定主打歌 C 位（承担结尾妖精焦点与队内重心）", 14, KpopUiStyle.COL_GOLD))
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 12)
	vb.add_child(mr)
	for i in range(_state.members.size()):
		var mb: Dictionary = _state.members[i]
		var mb_b := Button.new()
		mb_b.text = "%s（疲劳 %d）" % [str(mb.get("name", "")), int(mb.get("fatigue", 10))]
		mb_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb_b.custom_minimum_size = Vector2(0, 42)
		KpopUiStyle.style_button(mb_b, KpopUiStyle.COL_GOLD if _sel_center == i else KpopUiStyle.COL_SUB, _sel_center == i)
		_tooltip.bind_control(mb_b, str(mb.get("name", "")), "💃 舞台 %d  ·  ✨ 魅力 %d  ·  个人疲劳 %d" % [int(mb.get("stage", 0)), int(mb.get("charm", 0)), int(mb.get("fatigue", 10))], str(mb.get("trait_desc", "")), KpopUiStyle.COL_GOLD)
		var ic: int = i
		mb_b.pressed.connect(func() -> void: _sel_center = ic; refresh())
		mr.add_child(mb_b)

	var go := Button.new()
	go.text = "📀  确认立项 · 开启 3 周新歌制作冲刺！"
	go.custom_minimum_size = Vector2(0, 50)
	go.add_theme_font_size_override("font_size", 16)
	KpopUiStyle.style_button(go, KpopUiStyle.COL_PINK, true, 14)
	go.pressed.connect(func() -> void:
		_tooltip.hide_hint()
		KpopPrepRules.start_song_project(_db, _state, _sel_genre, _sel_concept, _sel_center)
		state_changed.emit("")
	)
	vb.add_child(go)


func _build_act1() -> void:
	var cb: Dictionary = _state.comeback
	if not bool(cb.get("launched", false)):
		_add_backstage_banner()
		_add_bars_panel("本季新歌已完成制作（制作期攒分 + 团队底盘），核验后点击登台！")
		var spj: Dictionary = _state.song_project
		var cname: String = str(_state.members[clampi(int(cb.get("center_idx", 0)), 0, _state.members.size() - 1)].get("name", ""))
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel())
		_body_box.add_child(p)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		p.add_child(vb)
		vb.add_child(KpopUiStyle.make_label(
			"📀 本季主打曲：【%s × %s】  |  结尾妖精 C位：%s  |  制作期共打磨 %d 次" % [
				str(spj.get("genre_name", "")), str(spj.get("concept_name", "")), cname, int(spj.get("sessions", 0))
			], 14, KpopUiStyle.COL_GOLD, true
		))
		var go := Button.new()
		go.text = "📺  ON AIR · 登台开唱！（带着攒好的新歌引爆初舞台！）"
		go.custom_minimum_size = Vector2(0, 50)
		go.add_theme_font_size_override("font_size", 16)
		KpopUiStyle.style_button(go, KpopUiStyle.COL_PINK, true, 14)
		go.pressed.connect(func() -> void:
			_tooltip.hide_hint()
			var cut: Dictionary = KpopComebackRules.launch_act1_stage(_db, _state)
			stage_cutscene_requested.emit(cut)
		)
		vb.add_child(go)
		return

	_add_stage_banner()
	_add_bars_panel("打歌第 1 周首秀实时分（可打出下方第 1 周策略小卡）")
	var nx := Button.new()
	nx.text = "进入打歌第 2 周【中场宣发冲刺】 ➔"
	nx.custom_minimum_size = Vector2(0, 44)
	KpopUiStyle.style_button(nx, KpopUiStyle.COL_CYAN, true, 12)
	nx.pressed.connect(func() -> void:
		KpopComebackRules.advance_comeback_act(_state)
		state_changed.emit("")
	)
	_body_box.add_child(nx)


func _build_act2() -> void:
	_add_stage_banner()
	_add_bars_panel("打歌第 2 周实时分（选定本周中场活动，再决定是否打出小卡）")
	var chosen: String = str(_state.comeback.get("act2_choice", ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_body_box.add_child(row)
	var opts: Array = [
		["fansign", "💿 加开签售会", "全力冲刺实体销量与粉丝宣发", "与站姐关系越深效果越出色"],
		["variety", "📺 上打歌综艺", "扩大路人曝光与粉丝人气", "稳步拉升打歌宣发表现"],
		["marketing", "📣 社媒话题营销", "助推舞台直拍出圈与话题热度", "进一步拔高舞台表现分"]
	]
	for o in opts:
		var k: String = str(o[0])
		var b := Button.new()
		b.text = str(o[1])
		b.custom_minimum_size = Vector2(0, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = (chosen != "")
		KpopUiStyle.style_button(b, KpopUiStyle.COL_GOLD if chosen == k else KpopUiStyle.COL_PINK, chosen == k, 12)
		_tooltip.bind_control(b, str(o[1]), str(o[2]), str(o[3]), KpopUiStyle.COL_PINK)
		b.pressed.connect(func() -> void:
			_tooltip.hide_hint()
			KpopComebackRules.choose_act2_boost(_state, k)
			state_changed.emit("")
		)
		row.add_child(b)

	var nx := Button.new()
	nx.text = "进入打歌第 3 周【末放决选 & 榜单揭晓】 ➔"
	nx.custom_minimum_size = Vector2(0, 44)
	nx.disabled = (chosen == "")
	KpopUiStyle.style_button(nx, KpopUiStyle.COL_PINK, true, 12)
	nx.pressed.connect(func() -> void:
		KpopComebackRules.advance_comeback_act(_state)
		state_changed.emit("")
	)
	_body_box.add_child(nx)


func _build_act3() -> void:
	_add_stage_banner()
	_add_bars_panel("打歌第 3 周决选前最终读数（可打出下方第 3 周绝杀 / 护盾小卡）")
	var fin := Button.new()
	fin.text = "🏆 揭晓本期打歌 TOP 10 榜单 & 安可舞台！"
	fin.custom_minimum_size = Vector2(0, 48)
	fin.add_theme_font_size_override("font_size", 16)
	KpopUiStyle.style_button(fin, KpopUiStyle.COL_GOLD, true, 12)
	fin.pressed.connect(func() -> void:
		KpopComebackRules.resolve_act3_and_encore(_db, _state)
		state_changed.emit("")
	)
	_body_box.add_child(fin)


func _add_backstage_banner() -> void:
	var strip := PanelContainer.new()
	strip.custom_minimum_size = Vector2(0, 86)
	strip.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.11, 0.08, 0.20, 0.96), KpopUiStyle.COL_CYAN, 12, 0, 1))
	_body_box.add_child(strip)
	var clip := Control.new()
	clip.clip_contents = true
	strip.add_child(clip)
	var bgt := TextureRect.new()
	bgt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bgt.texture = _db.load_bg_texture("broadcast_hall")
	clip.add_child(bgt)
	var mask := ColorRect.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.color = Color(0.06, 0.05, 0.14, 0.56)
	clip.add_child(mask)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12.0; h.offset_right = -12.0
	h.add_theme_constant_override("separation", 12)
	clip.add_child(h)
	for m in _state.members:
		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(54, 72)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = _db.load_member_chibi(m)
		h.add_child(av)
	var scfg: Dictionary = _db.get_season_cfg(_state.season)
	var info := KpopUiStyle.make_label("汝矣岛电视台后台待机室  ·  %s（15 组艺人同场打歌）" % str(scfg.get("title", "")), 13, KpopUiStyle.COL_GOLD, true)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)


func _add_stage_banner() -> void:
	var strip := PanelContainer.new()
	strip.custom_minimum_size = Vector2(0, 92)
	strip.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.11, 0.06, 0.20, 0.96), KpopUiStyle.COL_PINK, 12, 0, 2))
	_body_box.add_child(strip)
	var clip := Control.new()
	clip.clip_contents = true
	strip.add_child(clip)
	var bgt := TextureRect.new()
	bgt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bgt.texture = _db.load_bg_texture("stage")
	clip.add_child(bgt)
	var mask := ColorRect.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.color = Color(0.06, 0.03, 0.14, 0.50)
	clip.add_child(mask)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12.0; h.offset_right = -12.0
	h.add_theme_constant_override("separation", 12)
	clip.add_child(h)
	for m in _state.members:
		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(54, 76)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = _db.load_member_chibi(m)
		h.add_child(av)
	var cb: Dictionary = _state.comeback
	var tags: Array[String] = ["🔴 ON AIR 直播打歌中"]
	if not (cb.get("combo", {}) as Dictionary).is_empty():
		tags.append("★ " + str((cb["combo"] as Dictionary).get("title", "")))
	if bool(cb.get("trend_hit", false)): tags.append("🔥 踩中当季风口")
	if _state.is_team_spirit_active(): tags.append("★ 团魂共鸣")
	var info := KpopUiStyle.make_label("   |   ".join(tags), 13, KpopUiStyle.COL_GOLD, true)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)


func _build_season_end() -> void:
	var rec: Dictionary = _state.comeback.get("result", {})
	var won: bool = bool(rec.get("won", false))
	var rank: int = int(rec.get("rank", 10))
	var scfg: Dictionary = _db.get_season_cfg(_state.season)

	var res_p := PanelContainer.new()
	res_p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(
		Color(0.10, 0.20, 0.16, 0.96) if rank <= 3 else Color(0.20, 0.11, 0.16, 0.96),
		KpopUiStyle.COL_GOLD if won else (KpopUiStyle.COL_CYAN if rank <= 3 else KpopUiStyle.COL_PINK), 12, 12, 2
	))
	_body_box.add_child(res_p)
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 14)
	res_p.add_child(top_h)

	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 5)
	top_h.add_child(rvb)
	var rank_badge: String = "🏆 夺下一位！" if won else ("🥈 一位候补同台惜败！" if rank == 2 else ("✨ 挺进上位圈！" if rank <= 3 else ("🎵 稳居中游！" if rank <= 6 else "⚡ 激活逆风翻盘热度！")))
	rvb.add_child(KpopUiStyle.make_label(
		"%s【%s】最终排名：第 %d 位 / 15 组（得分 %d） —— %s" % [
			str(rec.get("code", "")), str(scfg.get("title", "")), rank, int(rec.get("total", 0)), rank_badge
		], 16, KpopUiStyle.COL_GOLD if won else KpopUiStyle.COL_CYAN
	))
	rvb.add_child(KpopUiStyle.make_label(
		"本期榜单奖励：资金 +₩%d  ·  粉丝 +%d  |  %s" % [
			int(rec.get("prize_paid", 0)), int(rec.get("fans_gained", 0)), str(rec.get("encore_note", ""))
		], 13, KpopUiStyle.COL_TEXT, true
	))

	# 当我方冲入前 2 名（一位候补）时，右侧亮出榜首强敌立绘呈现「一位候补最终同台」演出！
	if rank <= 2:
		var rtex: Texture2D = _db.load_asset_texture(str(scfg.get("rival_portrait", "")))
		if rtex != null:
			var rav := TextureRect.new()
			rav.custom_minimum_size = Vector2(68, 92)
			rav.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rav.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rav.texture = rtex
			top_h.add_child(rav)

	# 本期打歌节目 TOP 10 排行榜（2 列紧凑 5+5；若我方在第 11~15 名则底部高亮追加）
	var chart_p := PanelContainer.new()
	chart_p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.09, 0.08, 0.17, 0.96), KpopUiStyle.COL_CYAN, 12, 12, 1))
	_body_box.add_child(chart_p)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 6)
	chart_p.add_child(cvb)
	cvb.add_child(KpopUiStyle.make_label("📊 本期打歌节目 TOP 10 排行榜（15 组艺人同场计分）", 14, KpopUiStyle.COL_GOLD))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	cvb.add_child(grid)
	var ranking: Array = rec.get("chart_ranking", [])
	var show_n: int = mini(10, ranking.size())
	for i in range(show_n):
		var ent: Dictionary = ranking[i]
		var is_p: bool = bool(ent.get("is_player", false))
		var is_hl: bool = bool(ent.get("is_headliner", false))
		var rk_num: int = int(ent.get("rank", i + 1))
		var medal: String = "🥇" if rk_num == 1 else ("🥈" if rk_num == 2 else ("🥉" if rk_num == 3 else "%2d." % rk_num))
		var col: Color = KpopUiStyle.COL_GOLD if is_p else (KpopUiStyle.COL_PINK if is_hl else KpopUiStyle.COL_TEXT)
		var l := KpopUiStyle.make_label("%s  %s  ——  %d 分" % [medal, str(ent.get("name", "")), int(ent.get("score", 0))], 12, col)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
	if rank > 10 and rank <= ranking.size():
		var me: Dictionary = ranking[rank - 1]
		cvb.add_child(KpopUiStyle.make_label("…… 第 %d 位：%s —— %d 分" % [rank, str(me.get("name", "")), int(me.get("score", 0))], 13, KpopUiStyle.COL_GOLD))

	var up_p := PanelContainer.new()
	up_p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel())
	_body_box.add_child(up_p)
	var uvb := VBoxContainer.new()
	uvb.add_theme_constant_override("separation", 10)
	up_p.add_child(uvb)

	uvb.add_child(KpopUiStyle.make_label("🚐 座驾升级（提升每周 AP + 解锁新地图区域 + 底栏外出图标同步进化！）", 14, KpopUiStyle.COL_CYAN))
	var tst: Dictionary = KpopComebackRules.get_next_transport_status(_db, _state)
	if bool(tst.get("maxed", false)):
		uvb.add_child(KpopUiStyle.make_label("✓ 已配备定制顶配保姆车（6 AP 满配）", 13, KpopUiStyle.COL_GOLD))
	else:
		var tcfg: Dictionary = tst.get("cfg", {})
		var can_t: bool = bool(tst.get("can_buy", false))
		var tbtn := Button.new()
		tbtn.text = "升级【%s】 (₩%d · AP 升至 %d)%s" % [str(tcfg.get("name", "")), int(tst.get("cost", 0)), int(tcfg.get("ap_max", 5)), "" if can_t else " — " + str(tst.get("reason", ""))]
		tbtn.custom_minimum_size = Vector2(0, 42)
		tbtn.disabled = not can_t
		KpopUiStyle.style_button(tbtn, KpopUiStyle.COL_CYAN, can_t, 10)
		_tooltip.bind_control(tbtn, str(tcfg.get("name", "")), str(tcfg.get("desc", "")), "", KpopUiStyle.COL_CYAN)
		tbtn.pressed.connect(func() -> void: state_changed.emit(KpopComebackRules.buy_transport_upgrade(_db, _state)))
		uvb.add_child(tbtn)

	var built_s: int = _state.expansions_built_this_season
	uvb.add_child(KpopUiStyle.make_label("🏠 工作室扩建（整局限 %d/2 间 · 本季额度 %d/1 · 完工后自动长出底栏图标！）" % [_state.expansions.size(), built_s], 14, KpopUiStyle.COL_PINK))
	var erow := HBoxContainer.new()
	erow.add_theme_constant_override("separation", 10)
	uvb.add_child(erow)
	for ex in _db.expansions:
		var eid: String = str(ex.get("id", ""))
		var owned: bool = _state.has_expansion(eid)
		var cost: int = int(ex.get("cost", 65000))
		var can_b: bool = (not owned) and (built_s < 1) and (_state.expansions.size() < KpopRunState.EXPANSION_SLOT_LIMIT) and (_state.funds >= cost)
		var ebtn := Button.new()
		ebtn.text = "%s %s\n%s" % [str(ex.get("icon", "🏠")), str(ex.get("name", "")), "✓ 已完工" if owned else "₩%d" % cost]
		ebtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ebtn.custom_minimum_size = Vector2(0, 56)
		ebtn.disabled = not can_b
		KpopUiStyle.style_button(ebtn, KpopUiStyle.COL_GOLD if owned else KpopUiStyle.COL_PINK, owned or can_b, 10)
		_tooltip.bind_control(ebtn, str(ex.get("name", "")), str(ex.get("desc", "")), "每季最多施工 1 间，完工后底栏长出专属功能间图标", KpopUiStyle.COL_PINK)
		ebtn.pressed.connect(func() -> void:
			_tooltip.hide_hint()
			state_changed.emit(KpopComebackRules.buy_expansion(_db, _state, eid))
		)
		erow.add_child(ebtn)

	var next_s := Button.new()
	var to_daesang: bool = (_state.current_week + 3 > KpopRunState.MAX_WEEKS)
	next_s.text = "👑 前往第 52 周 · 年末演艺大赏颁奖典礼！ ➔" if to_daesang else "打歌收官 · 回到自由空白期（进入第 %d / 52 周） ➔" % (_state.current_week + 3)
	next_s.custom_minimum_size = Vector2(0, 48)
	KpopUiStyle.style_button(next_s, KpopUiStyle.COL_GOLD, true, 12)
	next_s.pressed.connect(func() -> void:
		KpopComebackRules.advance_to_next_season(_db, _state)
		state_changed.emit("")
	)
	_body_box.add_child(next_s)


func _build_ending() -> void:
	var end: Dictionary = _state.final_ending
	var ep := PanelContainer.new()
	ep.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.14, 0.10, 0.24, 0.98), KpopUiStyle.COL_GOLD, 14, 18, 2))
	_body_box.add_child(ep)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	ep.add_child(vb)
	vb.add_child(KpopUiStyle.make_label(str(end.get("tier", "")), 14, KpopUiStyle.COL_PINK))
	vb.add_child(KpopUiStyle.make_label("★ 【%s】%s ★" % [_state.group_name, str(end.get("title", ""))], 24, KpopUiStyle.COL_GOLD))
	vb.add_child(KpopUiStyle.make_label(str(end.get("summary", "")), 14, KpopUiStyle.COL_TEXT, true))
	for line in (end.get("epilogues", []) as Array):
		vb.add_child(KpopUiStyle.make_label(str(line), 12, KpopUiStyle.COL_SUB, true))
	var re_btn := Button.new()
	re_btn.text = "🔄 开启新周目（保留绝妙组合图鉴与荣誉墙！）"
	re_btn.custom_minimum_size = Vector2(0, 48)
	KpopUiStyle.style_button(re_btn, KpopUiStyle.COL_PINK, true, 12)
	re_btn.pressed.connect(func() -> void: restart_requested.emit())
	_body_box.add_child(re_btn)


func _add_bars_panel(title_txt: String) -> void:
	var calc: Dictionary = KpopComebackRules.compute_score_breakdown(_db, _state)
	var bars: Dictionary = calc["bars"]
	var extras: Array = calc.get("extras", [])
	var r_nerf: int = int(calc.get("rival_nerf", 0))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel())
	_body_box.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	vb.add_child(KpopUiStyle.make_label("%s  |  我方实时总分 %d%s" % [
		title_txt, int(calc["total"]),
		"（已压制榜首劲敌热度）" if r_nerf > 0 else ""
	], 13, KpopUiStyle.COL_GOLD))
	var defs: Array = [
		["music", "🎵 音乐实力", 3500, KpopUiStyle.COL_CYAN],
		["stage", "🔥 舞台表现", 3500, KpopUiStyle.COL_PINK],
		["promo", "📣 粉丝宣发", 3500, KpopUiStyle.COL_GOLD]
	]
	for d in defs:
		var k: String = str(d[0])
		var pv: int = int(bars.get(k, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)
		var lbl := KpopUiStyle.make_label(str(d[1]), 12, d[3])
		lbl.custom_minimum_size = Vector2(108, 0)
		row.add_child(lbl)
		var pb := ProgressBar.new()
		pb.max_value = float(d[2])
		pb.value = float(pv)
		pb.show_percentage = false
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 20)
		row.add_child(pb)
		var num := KpopUiStyle.make_label("我方 %d" % pv, 12, d[3])
		num.custom_minimum_size = Vector2(88, 0)
		row.add_child(num)
	if not extras.is_empty():
		var parts: Array[String] = []
		for ex in extras:
			var v: int = int((ex as Dictionary).get("val", 0))
			parts.append("%s %s%d" % [str((ex as Dictionary).get("label", "")), "+" if v >= 0 else "", v])
		vb.add_child(KpopUiStyle.make_label("额外加减项：" + "   |   ".join(parts), 12, KpopUiStyle.COL_GREEN, true))
	vb.add_child(KpopUiStyle.make_label("📺 本期 15 组艺人同场打歌，TOP 10 最终榜单与「一位候补」将于终幕现场揭晓！", 11, KpopUiStyle.COL_SUB, true))


func _populate_hand_cards(act_num: int) -> void:
	if _state.hand.is_empty():
		_hand_tray.add_child(KpopUiStyle.make_label("当前手牌已打空。", 13, KpopUiStyle.COL_SUB))
		return
	var slots: int = int(_state.comeback.get("slots_left", 0))
	for i in range(_state.hand.size()):
		var cid: String = _state.hand[i]
		var c: Dictionary = _db.strategy_cards_by_id.get(cid, {})
		var wins: Array = c.get("act_windows", [])
		var allowed: bool = false
		for w in wins:
			if int(w) == act_num: allowed = true
		var reason: String = ""
		if not allowed: reason = "第%d周不可用" % act_num
		elif slots < int(c.get("cost_slots", 1)): reason = "额度已用完"
		elif _state.funds < int(c.get("cost_funds", 0)): reason = "资金不足"
		var cw := KpopCardWidget.new()
		cw.setup(c, i, reason == "", reason)
		cw.card_hovered.connect(func(cd: Dictionary, ok: bool, rsn: String) -> void:
			_tooltip.show_hint(
				"【%s】%s" % [str(cd.get("name", "")), str(cd.get("tag", ""))],
				str(cd.get("desc", "")),
				"点击卡片立刻打出！" if ok else "当前不可打出：" + rsn,
				KpopUiStyle.act_color_for_card(cd)
			)
		)
		cw.card_unhovered.connect(func() -> void: _tooltip.hide_hint())
		cw.card_clicked.connect(func(hidx: int) -> void:
			_tooltip.hide_hint()
			state_changed.emit(KpopComebackRules.play_strategy_card(_db, _state, hidx))
		)
		_hand_tray.add_child(cw)
