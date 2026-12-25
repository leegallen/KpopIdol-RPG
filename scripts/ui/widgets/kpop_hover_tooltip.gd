class_name KpopHoverTooltip
extends PanelContainer

## 优雅悬停提示条：鼠标移到干净的行动按钮或小卡上时浮现图标化趋势预览，告别按钮下方塞满公式文字

var _title_lbl: Label
var _trends_lbl: Label
var _note_lbl: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 90
	custom_minimum_size = Vector2(360, 0)
	add_theme_stylebox_override("panel", KpopUiStyle.make_panel(
		Color(0.08, 0.07, 0.16, 0.96), KpopUiStyle.COL_CYAN, 12, 12, 2
	))

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	add_child(vb)

	_title_lbl = KpopUiStyle.make_label("", 14, KpopUiStyle.COL_GOLD)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_title_lbl)

	_trends_lbl = KpopUiStyle.make_label("", 13, KpopUiStyle.COL_CYAN, true)
	_trends_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_trends_lbl)

	_note_lbl = KpopUiStyle.make_label("", 11, KpopUiStyle.COL_SUB, true)
	_note_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_note_lbl)


func show_hint(title_txt: String, trends_txt: String, note_txt: String = "", accent: Color = KpopUiStyle.COL_CYAN) -> void:
	_title_lbl.text = title_txt
	_trends_lbl.text = trends_txt
	_note_lbl.text = note_txt
	_note_lbl.visible = (note_txt != "")
	add_theme_stylebox_override("panel", KpopUiStyle.make_panel(
		Color(0.08, 0.07, 0.16, 0.96), accent, 12, 12, 2
	))
	visible = true


func hide_hint() -> void:
	visible = false


func bind_control(ctrl: Control, title_txt: String, trends_txt: String, note_txt: String = "", accent: Color = KpopUiStyle.COL_CYAN) -> void:
	ctrl.mouse_entered.connect(func() -> void:
		show_hint(title_txt, trends_txt, note_txt, accent)
	)
	ctrl.mouse_exited.connect(func() -> void:
		hide_hint()
	)
