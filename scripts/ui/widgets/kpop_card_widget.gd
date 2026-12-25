class_name KpopCardWidget
extends Control

## 真正竖版实体专辑小卡 UI (Photocard, 134x192)：色带分区 + 卡面徽章 + 悬停弹升高亮 + 点击出牌

signal card_clicked(hand_index: int)
signal card_hovered(card_data: Dictionary, playable: bool, reason: String)
signal card_unhovered

const CARD_SIZE := Vector2(138, 194)

var _hand_idx: int = -1
var _card_data: Dictionary = {}
var _playable: bool = true
var _block_reason: String = ""
var _frame: PanelContainer
var _accent: Color = KpopUiStyle.COL_PINK
var _tween: Tween = null


func setup(card_data: Dictionary, hand_idx: int = -1, playable: bool = true, block_reason: String = "") -> void:
	_card_data = card_data
	_hand_idx = hand_idx
	_playable = playable
	_block_reason = block_reason
	_accent = KpopUiStyle.act_color_for_card(card_data)
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (hand_idx >= 0 and playable) else Control.CURSOR_ARROW
	_build()


func _build() -> void:
	for ch in get_children():
		ch.queue_free()

	_frame = PanelContainer.new()
	_frame.position = Vector2.ZERO
	_frame.size = CARD_SIZE
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_col: Color = Color(0.14, 0.12, 0.25, 0.98) if _playable else Color(0.10, 0.10, 0.15, 0.65)
	var bd_col: Color = _accent if _playable else Color(0.35, 0.35, 0.45, 0.55)
	var sb: StyleBoxFlat = KpopUiStyle.make_panel(bg_col, bd_col, 12, 0, 2)
	sb.shadow_color = Color(_accent.r, _accent.g, _accent.b, 0.28 if _playable else 0.0)
	sb.shadow_size = 8 if _playable else 0
	_frame.add_theme_stylebox_override("panel", sb)
	add_child(_frame)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	_frame.add_child(vb)

	# 顶部幕次/稀有度色带
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r_sb := StyleBoxFlat.new()
	r_sb.bg_color = Color(_accent.r * 0.68, _accent.g * 0.68, _accent.b * 0.68, 0.95) if _playable else Color(0.22, 0.22, 0.28, 0.9)
	r_sb.corner_radius_top_left = 10
	r_sb.corner_radius_top_right = 10
	r_sb.content_margin_left = 6
	r_sb.content_margin_right = 6
	r_sb.content_margin_top = 4
	r_sb.content_margin_bottom = 4
	ribbon.add_theme_stylebox_override("panel", r_sb)
	vb.add_child(ribbon)

	var tag_txt: String = str(_card_data.get("tag", "CARD")) if _playable else (_block_reason if _block_reason != "" else "不可用")
	var tag_l := KpopUiStyle.make_label(tag_txt, 10, Color(1.0, 0.98, 1.0))
	tag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_child(tag_l)

	# 中央卡面视觉框（实体小卡镀膜光泽感）
	var art_margin := MarginContainer.new()
	art_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_margin.add_theme_constant_override("margin_left", 8)
	art_margin.add_theme_constant_override("margin_right", 8)
	art_margin.add_theme_constant_override("margin_top", 8)
	art_margin.add_theme_constant_override("margin_bottom", 6)
	vb.add_child(art_margin)

	var art_box := PanelContainer.new()
	art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a_sb := StyleBoxFlat.new()
	a_sb.bg_color = Color(_accent.r * 0.22, _accent.g * 0.20, _accent.b * 0.30, 0.92) if _playable else Color(0.13, 0.13, 0.18, 0.85)
	a_sb.border_color = Color(_accent.r, _accent.g, _accent.b, 0.45)
	a_sb.set_border_width_all(1)
	a_sb.set_corner_radius_all(8)
	art_box.add_theme_stylebox_override("panel", a_sb)
	art_margin.add_child(art_box)

	var avb := VBoxContainer.new()
	avb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avb.alignment = BoxContainer.ALIGNMENT_CENTER
	avb.add_theme_constant_override("separation", 4)
	art_box.add_child(avb)

	var ico := KpopUiStyle.make_label(str(_card_data.get("icon", "✦")), 34, _accent if _playable else KpopUiStyle.COL_SUB)
	ico.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avb.add_child(ico)

	var cost_f: int = int(_card_data.get("cost_funds", 0))
	if cost_f > 0:
		var cf := KpopUiStyle.make_label("₩%d" % cost_f, 10, KpopUiStyle.COL_GOLD)
		cf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		avb.add_child(cf)

	# 底部卡名与极简核心标签
	var foot := VBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 2)
	var fpad := MarginContainer.new()
	fpad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fpad.add_theme_constant_override("margin_left", 6)
	fpad.add_theme_constant_override("margin_right", 6)
	fpad.add_theme_constant_override("margin_bottom", 8)
	fpad.add_child(foot)
	vb.add_child(fpad)

	var nm := KpopUiStyle.make_label(str(_card_data.get("name", "")), 13, KpopUiStyle.COL_TEXT if _playable else KpopUiStyle.COL_SUB)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(nm)

	var stat_l := KpopUiStyle.make_label(str(_card_data.get("short_stat", "")), 10, KpopUiStyle.COL_GOLD if _playable else Color(0.5, 0.5, 0.58))
	stat_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(stat_l)

	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)


func _on_enter() -> void:
	card_hovered.emit(_card_data, _playable, _block_reason)
	if not _playable:
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_frame, "position:y", -14.0, 0.16)


func _on_exit() -> void:
	card_unhovered.emit()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_frame, "position:y", 0.0, 0.14)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _hand_idx >= 0 and _playable:
			card_clicked.emit(_hand_idx)
