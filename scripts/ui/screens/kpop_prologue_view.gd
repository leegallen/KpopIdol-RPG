class_name KpopPrologueView
extends Control

## 精炼开场剧情铺垫（支持右上角随时跳过；后续待做：扩写为完整交互开场剧本）

signal prologue_completed(group_name: String)

var _db: KpopDataLoader
var _step: int = 0
var _speaker_lbl: Label
var _text_lbl: Label
var _portrait_row: HBoxContainer
var _name_panel: PanelContainer
var _name_edit: LineEdit
var _next_btn: Button

var _beats: Array[Dictionary] = [
	{
		"speaker": "林叙允（队长）",
		"focus": 0,
		"text": "凌晨两点的弘大地下室练习室。前经纪公司一夜跑路，桌上只剩下房东退回的最后 ₩15,000 押金和一张被扯碎的出道企划书……"
	},
	{
		"speaker": "韩知夏（大主唱）",
		"focus": 1,
		"text": "「就这么灰溜溜解散我不甘心！三大社垄断又怎么样？哪怕没有大公司包装，我们靠全开麦唱上去！」"
	},
	{
		"speaker": "姜世莉（主舞 / Rap）",
		"focus": 2,
		"text": "「镜子还在、伴奏带还在！只要让我们站上一次打歌初舞台，刀群舞直拍一定能杀出一条血路！」"
	},
	{
		"speaker": "宫崎南（门面）",
		"focus": 3,
		"text": "「虽然面对直播特写镜头还是会紧张得发抖……但如果是和大家一起，我想再勇敢试最后一次。」"
	},
	{
		"speaker": "全员",
		"focus": -1,
		"text": "四只手紧紧叠在一起。没有巨头撑腰，那就用自己的名字杀进韩娱修罗场——给我们的 4 人女团定下名字吧！"
	}
]


func setup(db: KpopDataLoader) -> void:
	_db = db
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh_beat()


func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.05, 0.12, 1.0)
	add_child(bg)

	# 顶部氛围横条 + 右上角「跳过开场」按钮
	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_left = 24.0
	top_bar.offset_right = -24.0
	top_bar.offset_top = 18.0
	top_bar.offset_bottom = 54.0
	add_child(top_bar)

	var loc_l := KpopUiStyle.make_label("📍 首尔 · 弘大地下室练习室（出道前夜）", 14, KpopUiStyle.COL_CYAN)
	loc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(loc_l)

	var skip_btn := Button.new()
	skip_btn.text = "跳过开场 ⏭"
	skip_btn.custom_minimum_size = Vector2(124, 34)
	KpopUiStyle.style_button(skip_btn, KpopUiStyle.COL_SUB, false, 16)
	skip_btn.pressed.connect(func() -> void:
		_step = _beats.size() - 1
		_refresh_beat()
	)
	top_bar.add_child(skip_btn)

	# 中景 4 人立绘站位（随当前发言人高亮聚焦）
	_portrait_row = HBoxContainer.new()
	_portrait_row.anchor_left = 0.0
	_portrait_row.anchor_right = 1.0
	_portrait_row.anchor_top = 0.10
	_portrait_row.anchor_bottom = 0.68
	_portrait_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_portrait_row.add_theme_constant_override("separation", 20)
	add_child(_portrait_row)

	for m in _db.members:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(220, 360)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = _db.load_member_portrait(m)
		_portrait_row.add_child(tr)

	# 底部经典视觉小说对话框
	var dlg := PanelContainer.new()
	dlg.anchor_left = 0.06
	dlg.anchor_right = 0.94
	dlg.anchor_top = 0.69
	dlg.anchor_bottom = 0.95
	dlg.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.08, 0.07, 0.16, 0.95), KpopUiStyle.COL_PINK, 16, 18, 2))
	add_child(dlg)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 10)
	dlg.add_child(dvb)

	_speaker_lbl = KpopUiStyle.make_label("", 16, KpopUiStyle.COL_GOLD)
	dvb.add_child(_speaker_lbl)

	_text_lbl = KpopUiStyle.make_label("", 16, KpopUiStyle.COL_TEXT, true)
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvb.add_child(_text_lbl)

	# 最后一拍出现的起名栏
	_name_panel = PanelContainer.new()
	_name_panel.visible = false
	_name_panel.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.14, 0.12, 0.25, 0.96), KpopUiStyle.COL_GOLD, 10, 8, 1))
	dvb.add_child(_name_panel)
	var nrow := HBoxContainer.new()
	nrow.add_theme_constant_override("separation", 12)
	_name_panel.add_child(nrow)
	nrow.add_child(KpopUiStyle.make_label("★ 女团正式团名：", 14, KpopUiStyle.COL_GOLD))
	_name_edit = LineEdit.new()
	_name_edit.text = "NOVA-4"
	_name_edit.custom_minimum_size = Vector2(240, 34)
	nrow.add_child(_name_edit)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	dvb.add_child(foot)
	_next_btn = Button.new()
	_next_btn.custom_minimum_size = Vector2(180, 38)
	KpopUiStyle.style_button(_next_btn, KpopUiStyle.COL_PINK, true, 18)
	_next_btn.pressed.connect(_on_next)
	foot.add_child(_next_btn)


func _refresh_beat() -> void:
	var b: Dictionary = _beats[clampi(_step, 0, _beats.size() - 1)]
	_speaker_lbl.text = str(b.get("speaker", ""))
	_text_lbl.text = str(b.get("text", ""))
	var focus_idx: int = int(b.get("focus", -1))
	var children: Array = _portrait_row.get_children()
	for i in range(children.size()):
		var tr: Control = children[i] as Control
		if focus_idx == -1 or focus_idx == i:
			tr.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			tr.modulate = Color(0.42, 0.42, 0.52, 0.85)
	var is_last: bool = (_step >= _beats.size() - 1)
	_name_panel.visible = is_last
	_next_btn.text = "★ 正式出道 · 启动 D-5！" if is_last else "继续 ▸"


func _on_next() -> void:
	if _step < _beats.size() - 1:
		_step += 1
		_refresh_beat()
	else:
		prologue_completed.emit(_name_edit.text)
