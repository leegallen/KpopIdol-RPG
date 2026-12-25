class_name KpopActionCutscene
extends Control

## P5 式交通通勤轻过场（地铁/保姆车摇晃打瞌睡） + 《明星志愿》式真实 2.5D 场景行动过场（点击任意处秒跳过）

signal finished

var _db: KpopDataLoader
var _state: KpopRunState
var _payload: Dictionary = {}
var _stage_phase: String = "idle"   # idle | commute | main
var _active_tween: Tween = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 80
	visible = false


func play_action(db: KpopDataLoader, state: KpopRunState, payload: Dictionary, instant_headless: bool = false) -> void:
	_db = db
	_state = state
	_payload = payload
	if bool(payload.get("use_commute", false)):
		var nap: Dictionary = KpopPrepRules.apply_commute_nap(db, state)
		_payload["_commute_info"] = nap
	if instant_headless:
		finished.emit()
		return
	visible = true
	if bool(payload.get("use_commute", false)):
		_play_commute_vignette()
	else:
		_play_main_scene()


func _play_commute_vignette() -> void:
	_stage_phase = "commute"
	_clear_children()
	var cinfo: Dictionary = _payload.get("_commute_info", {})
	var bg_key: String = str(cinfo.get("bg_key", "transport_subway"))
	var t_name: String = str(cinfo.get("transport_name", "首尔 2 号线地铁"))
	var napped: bool = bool(cinfo.get("napped", false))
	var rec: int = int(cinfo.get("recovery", 0))

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.78)
	dim.gui_input.connect(_on_click_skip)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(840, 470)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.08, 0.07, 0.16, 0.98), KpopUiStyle.COL_CYAN, 18, 0, 2))
	center.add_child(frame)

	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(clip)

	# 车厢背景轻度上下颠簸模拟行车感
	var bg_tex := TextureRect.new()
	bg_tex.anchor_left = 0.0
	bg_tex.anchor_right = 1.0
	bg_tex.anchor_top = 0.0
	bg_tex.anchor_bottom = 1.0
	bg_tex.offset_top = -6.0
	bg_tex.offset_bottom = 6.0
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.texture = _db.load_bg_texture(bg_key)
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(bg_tex)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.03, 0.10, 0.25)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(shade)

	# 顶部通勤路线标签
	var top_p := PanelContainer.new()
	top_p.position = Vector2(18, 16)
	top_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_p.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.07, 0.06, 0.15, 0.88), KpopUiStyle.COL_GOLD, 16, 6))
	top_p.add_child(KpopUiStyle.make_label("🚐 前往外勤中 · %s" % t_name, 14, KpopUiStyle.COL_GOLD))
	clip.add_child(top_p)

	# 参与成员 2.8 头身 Q 版在车厢里摇晃 / 打瞌睡
	var idxs: Array = _payload.get("member_indices", [0, 1, 2, 3])
	var chibis: Array[TextureRect] = []
	var start_x: float = 420.0 - float(idxs.size()) * 78.0
	for i in range(idxs.size()):
		var midx: int = clampi(int(idxs[i]), 0, _state.members.size() - 1)
		var ch := TextureRect.new()
		ch.position = Vector2(start_x + float(i) * 156.0, 238.0)
		ch.size = Vector2(132, 166)
		ch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ch.texture = _db.load_member_chibi(_state.members[midx])
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(ch)
		chibis.append(ch)

		if napped or (i == idxs.size() - 1):
			var zzz := KpopUiStyle.make_label("Zzz…" if napped else "晃呀晃~", 14, KpopUiStyle.COL_GOLD if napped else KpopUiStyle.COL_CYAN)
			zzz.position = Vector2(ch.position.x + 74.0, 214.0)
			zzz.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.12, 0.96))
			zzz.add_theme_constant_override("outline_size", 4)
			zzz.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.add_child(zzz)

	# 底部打瞌睡回血横条（若触发了保姆车补觉！）
	var foot_txt: String = "💤 趁着行车在座椅上打个盹！（今日首次保姆车通勤：全员疲劳 -%d）" % rec if napped else "挤在首尔夜班车里赶通告，点击任意处快进 ▸"
	var foot_p := PanelContainer.new()
	foot_p.anchor_left = 0.0
	foot_p.anchor_right = 1.0
	foot_p.anchor_top = 1.0
	foot_p.anchor_bottom = 1.0
	foot_p.offset_top = -48.0
	foot_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot_p.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(Color(0.06, 0.05, 0.12, 0.88), KpopUiStyle.COL_GREEN if napped else KpopUiStyle.COL_CYAN, 0, 10, 1))
	var fl := KpopUiStyle.make_label(foot_txt, 14, KpopUiStyle.COL_GREEN if napped else KpopUiStyle.COL_TEXT)
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot_p.add_child(fl)
	clip.add_child(foot_p)

	if _active_tween != null:
		_active_tween.kill()
	_active_tween = create_tween()
	var bump: Tween = create_tween().set_loops(3)
	bump.tween_property(bg_tex, "offset_top", -2.0, 0.18).set_trans(Tween.TRANS_SINE)
	bump.tween_property(bg_tex, "offset_top", -8.0, 0.18).set_trans(Tween.TRANS_SINE)
	for i in range(chibis.size()):
		var ct: Tween = create_tween().set_loops(2)
		ct.tween_interval(float(i) * 0.05)
		ct.tween_property(chibis[i], "position:y", 244.0, 0.22).set_trans(Tween.TRANS_SINE)
		ct.tween_property(chibis[i], "position:y", 236.0, 0.22).set_trans(Tween.TRANS_SINE)
	_active_tween.tween_interval(1.10 if napped else 0.90)
	_active_tween.tween_callback(_play_main_scene)


func _play_main_scene() -> void:
	_stage_phase = "main"
	_clear_children()

	var kind: String = str(_payload.get("scene_kind", "course_vocal"))
	var bg_key: String = str(_payload.get("bg_key", ""))
	var npc_id: String = str(_payload.get("npc_id", ""))
	var accent: Color = _scene_accent(kind)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.74)
	dim.gui_input.connect(_on_click_skip)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var stage := PanelContainer.new()
	stage.custom_minimum_size = Vector2(840, 470)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_theme_stylebox_override("panel", KpopUiStyle.make_panel(_scene_color(kind), accent, 18, 0, 2))
	center.add_child(stage)

	var inner := Control.new()
	inner.clip_contents = true
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(inner)

	# 真实 2.5D 场景背景（舞台/烤肉店/弘大街头/电视台后台/清潭洞沙龙/练习室）
	if bg_key != "":
		var sbg := TextureRect.new()
		sbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sbg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sbg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sbg.texture = _db.load_bg_texture(bg_key)
		sbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(sbg)
		var mask := ColorRect.new()
		mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mask.color = Color(0.05, 0.04, 0.12, 0.52)
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(mask)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 20.0
	vb.offset_right = -20.0
	vb.offset_top = 18.0
	vb.offset_bottom = -14.0
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	inner.add_child(vb)

	var top_txt: String = str(_payload.get("title", "行动进行中"))
	if kind == "short_video":
		top_txt = "🔴 REC  ·  " + top_txt
	var title_l := KpopUiStyle.make_label(top_txt, 22, KpopUiStyle.COL_GOLD)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.96))
	title_l.add_theme_constant_override("outline_size", 5)
	vb.add_child(title_l)

	var sub_l := KpopUiStyle.make_label(str(_payload.get("subtitle", "")), 14, Color(0.98, 0.97, 1.0), true)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 0.94))
	sub_l.add_theme_constant_override("outline_size", 4)
	vb.add_child(sub_l)

	# 成员 + 交互 NPC 真实透明立绘同框踩拍演出
	var actor_row := HBoxContainer.new()
	actor_row.alignment = BoxContainer.ALIGNMENT_CENTER
	actor_row.add_theme_constant_override("separation", 14)
	actor_row.custom_minimum_size = Vector2(0, 214)
	vb.add_child(actor_row)

	var indices: Array = _payload.get("member_indices", [0, 1, 2, 3])
	var actors: Array[TextureRect] = []
	for idx_v in indices:
		var idx: int = clampi(int(idx_v), 0, _state.members.size() - 1)
		actors.append(_add_actor_slot(actor_row, _db.load_member_portrait(_state.members[idx]), str(_payload.get("emoji", "♪")), accent))

	if npc_id != "" and _db.npcs_by_id.has(npc_id):
		var npc_tex: Texture2D = _db.load_npc_portrait(_db.npcs_by_id[npc_id])
		if npc_tex != null:
			actors.append(_add_actor_slot(actor_row, npc_tex, "★", KpopUiStyle.COL_GOLD))

	var pb: ProgressBar = null
	if _payload.has("progress_to"):
		var p_row := HBoxContainer.new()
		p_row.alignment = BoxContainer.ALIGNMENT_CENTER
		p_row.add_theme_constant_override("separation", 10)
		vb.add_child(p_row)
		p_row.add_child(KpopUiStyle.make_label(str(_payload.get("progress_label", "进度")), 13, KpopUiStyle.COL_CYAN))
		pb = ProgressBar.new()
		pb.custom_minimum_size = Vector2(360, 20)
		pb.max_value = 100.0
		pb.value = float(_payload.get("progress_from", 0))
		p_row.add_child(pb)

	var float_row := HBoxContainer.new()
	float_row.alignment = BoxContainer.ALIGNMENT_CENTER
	float_row.add_theme_constant_override("separation", 10)
	float_row.modulate = Color(1, 1, 1, 0)
	vb.add_child(float_row)
	for ft in (_payload.get("floats", []) as Array):
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(Color(0.08, 0.08, 0.16, 0.94), accent, 12, 5))
		pill.add_child(KpopUiStyle.make_label(str(ft), 13, KpopUiStyle.COL_GOLD))
		float_row.add_child(pill)

	var unlock_b: String = str(_payload.get("unlock_banner", ""))
	if unlock_b != "":
		var ul := KpopUiStyle.make_label(unlock_b, 15, KpopUiStyle.COL_PINK)
		ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(ul)

	var tip := KpopUiStyle.make_label("（点击任意处继续）", 11, KpopUiStyle.COL_SUB)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tip)

	if _active_tween != null:
		_active_tween.kill()
	_active_tween = create_tween()
	for i in range(actors.size()):
		var a: TextureRect = actors[i]
		var tw_a: Tween = create_tween()
		tw_a.tween_interval(float(i) * 0.06)
		tw_a.tween_property(a, "position:y", -14.0, 0.18).set_trans(Tween.TRANS_SINE)
		tw_a.tween_property(a, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_SINE)
		tw_a.tween_property(a, "position:y", -10.0, 0.18).set_trans(Tween.TRANS_SINE)
		tw_a.tween_property(a, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_SINE)
	if pb != null:
		_active_tween.parallel().tween_property(pb, "value", float(_payload.get("progress_to", 100)), 0.55)
	_active_tween.tween_property(float_row, "modulate:a", 1.0, 0.25)
	_active_tween.tween_interval(1.10 if unlock_b == "" else 1.55)
	_active_tween.tween_callback(_finish_cutscene)


func _add_actor_slot(parent: HBoxContainer, tex: Texture2D, sym: String, accent: Color) -> TextureRect:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(130, 206)
	parent.add_child(holder)
	var tr := TextureRect.new()
	tr.position = Vector2.ZERO
	tr.size = Vector2(130, 206)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = tex
	holder.add_child(tr)
	var deco := KpopUiStyle.make_label(sym, 22, accent)
	deco.position = Vector2(98, 6)
	holder.add_child(deco)
	return tr


func _clear_children() -> void:
	for ch in get_children():
		ch.queue_free()


func _on_click_skip(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		if _stage_phase == "commute":
			_play_main_scene()
		else:
			_finish_cutscene()


func _finish_cutscene() -> void:
	if _active_tween != null:
		_active_tween.kill()
		_active_tween = null
	_stage_phase = "idle"
	if visible:
		visible = false
		finished.emit()


func _scene_color(kind: String) -> Color:
	if kind == "bbq" or kind == "cafe": return Color(0.22, 0.12, 0.08, 0.97)
	if kind == "short_video" or kind == "stage_live": return Color(0.16, 0.08, 0.20, 0.97)
	if kind == "commercial": return Color(0.18, 0.15, 0.09, 0.97)
	return Color(0.09, 0.11, 0.22, 0.97)


func _scene_accent(kind: String) -> Color:
	if kind == "bbq" or kind == "cafe" or kind == "commercial": return KpopUiStyle.COL_GOLD
	if kind == "short_video" or kind == "stage_live": return KpopUiStyle.COL_PINK
	return KpopUiStyle.COL_CYAN
