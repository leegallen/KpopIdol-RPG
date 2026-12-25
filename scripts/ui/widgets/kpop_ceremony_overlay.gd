class_name KpopCeremonyOverlay
extends Control

## P5 风格 D-DAY 回归出征仪式（直播舞台实景 + 我方 4 人 Cut-in VS 宿敌真实全身立绘 -> 步入后台待机室）

signal ceremony_finished

var _db: KpopDataLoader
var _state: KpopRunState


func setup(db: KpopDataLoader, state: KpopRunState) -> void:
	_db = db
	_state = state
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.texture = _db.load_bg_texture("stage")
	add_child(bg_tex)

	var bg_dim := ColorRect.new()
	bg_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_dim.color = Color(0.05, 0.03, 0.11, 0.72)
	add_child(bg_dim)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	add_child(vb)

	var scfg: Dictionary = _db.get_season_cfg(_state.season)
	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.84, 0.14, 0.34, 0.98), KpopUiStyle.COL_GOLD, 22, 6))
	badge.add_child(KpopUiStyle.make_label("★  D-DAY · COMEBACK SHOWTIME PASS  ★", 16, KpopUiStyle.COL_GOLD))
	vb.add_child(badge)

	var vs_lbl := KpopUiStyle.make_label("【%s】   VS   %s" % [_state.group_name, str(scfg.get("rival_name", ""))], 26, Color(1, 0.98, 1.0))
	vs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(vs_lbl)

	var sub_l := KpopUiStyle.make_label("%s · %s  |  %s" % [str(scfg.get("code", "")), str(scfg.get("album_scale", "")), str(scfg.get("rival_desc", ""))], 13, KpopUiStyle.COL_CYAN)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub_l)

	# 左侧我方 4 人 Cut-in  VS  右侧本季宿敌王牌/CEO 真实透明立绘！
	var faceoff := HBoxContainer.new()
	faceoff.alignment = BoxContainer.ALIGNMENT_CENTER
	faceoff.add_theme_constant_override("separation", 14)
	vb.add_child(faceoff)

	for i in range(_state.members.size()):
		var m: Dictionary = _state.members[i]
		var card := _make_cutin_card(_db.load_member_portrait(m), str(m.get("name", "")), str(m.get("role_cn", "")), KpopUiStyle.COL_CYAN, Vector2(158, 276))
		card.modulate = Color(1, 1, 1, 0)
		faceoff.add_child(card)
		var tw: Tween = create_tween()
		tw.tween_interval(float(i) * 0.10)
		tw.tween_property(card, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_BACK)

	var vs_badge := KpopUiStyle.make_label("VS", 34, KpopUiStyle.COL_GOLD)
	vs_badge.add_theme_color_override("font_outline_color", Color(0.84, 0.14, 0.34, 0.98))
	vs_badge.add_theme_constant_override("outline_size", 6)
	faceoff.add_child(vs_badge)

	var rtex: Texture2D = _db.load_asset_texture(str(scfg.get("rival_portrait", "")))
	var rcard := _make_cutin_card(
		rtex, str(scfg.get("rival_ace_name", scfg.get("rival_company", "宿敌"))),
		"目标约 %d 分" % int(scfg.get("target_total", 2600)), KpopUiStyle.COL_DANGER, Vector2(210, 294)
	)
	faceoff.add_child(rcard)

	var go_btn := Button.new()
	go_btn.text = "🎬 步入打歌后台待机室（确认曲目单与 C 位） ➔"
	go_btn.custom_minimum_size = Vector2(430, 52)
	go_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go_btn.add_theme_font_size_override("font_size", 16)
	KpopUiStyle.style_button(go_btn, KpopUiStyle.COL_GOLD, true, 24)
	go_btn.pressed.connect(func() -> void: ceremony_finished.emit())
	vb.add_child(go_btn)


func _make_cutin_card(tex: Texture2D, nm: String, sub: String, accent: Color, sz: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = sz
	card.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.11, 0.08, 0.20, 0.90), accent, 14, 8, 2))
	var cvb := VBoxContainer.new()
	cvb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(cvb)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(sz.x - 20.0, sz.y - 54.0)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = tex
	cvb.add_child(tr)
	var nl := KpopUiStyle.make_label(nm, 12, KpopUiStyle.COL_GOLD)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cvb.add_child(nl)
	var sl := KpopUiStyle.make_label(sub, 10, accent)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cvb.add_child(sl)
	return card
