class_name KpopRoomStage
extends Control

## 2.5D 独立世界空间舞台（Node2D + Camera2D 导演调度 + 像素级梯形 WalkPoly + 近大远小景深缩放 + Y-Sort + F3 调试线框）

signal member_clicked(member_idx: int, world_pos: Vector2)
signal npc_clicked(npc_id: String, world_pos: Vector2)
signal pin_clicked(pin_id: String, world_pos: Vector2)

const WORLD_W: float = 1280.0
const WORLD_H: float = 720.0
const WORLD_CENTER := Vector2(640.0, 360.0)

var _db: KpopDataLoader
var _state: KpopRunState
var _tooltip: KpopHoverTooltip
var _headless: bool = false

var _vp_container: SubViewportContainer
var _viewport: SubViewport
var _world: Node2D
var _camera: Camera2D
var _bg_sprite: Sprite2D
var _wall_sign_layer: Node2D
var _actors_root: Node2D
var _pins_root: Node2D
var _debug_node: _WalkDebugDraw

var walk_poly: PackedVector2Array = PackedVector2Array()
var _y_min: float = 500.0
var _y_max: float = 612.0
var _station_slots: Dictionary = {}
var _actors: Array[Dictionary] = []
var _pins: Array[Dictionary] = []

var _cam_target_pos: Vector2 = WORLD_CENTER
var _cam_target_zoom: float = 1.0
var _cam_cur_pos: Vector2 = WORLD_CENTER
var _cam_cur_zoom: float = 1.0
var _cam_focused: bool = false
var _hovered_id: String = ""
var _scurry_busy: bool = false
var _wander_timer: Timer
var debug_draw_enabled: bool = false


func setup(db: KpopDataLoader, state: KpopRunState, tooltip: KpopHoverTooltip, headless: bool = false) -> void:
	_db = db
	_state = state
	_tooltip = tooltip
	_headless = headless
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_vp_container = SubViewportContainer.new()
	_vp_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vp_container.stretch = true
	_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vp_container)

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1280, 668)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp_container.add_child(_viewport)

	_world = Node2D.new()
	_viewport.add_child(_world)

	_camera = Camera2D.new()
	_camera.position = WORLD_CENTER
	_camera.enabled = true
	_world.add_child(_camera)

	_bg_sprite = Sprite2D.new()
	_bg_sprite.centered = false
	_bg_sprite.z_index = -10
	_world.add_child(_bg_sprite)

	_wall_sign_layer = Node2D.new()
	_wall_sign_layer.z_index = -5
	_world.add_child(_wall_sign_layer)

	_actors_root = Node2D.new()
	_actors_root.y_sort_enabled = true
	_actors_root.z_index = 0
	_world.add_child(_actors_root)

	_pins_root = Node2D.new()
	_pins_root.z_index = 10
	_world.add_child(_pins_root)

	_debug_node = _WalkDebugDraw.new()
	_debug_node.z_index = 20
	_debug_node.visible = false
	_world.add_child(_debug_node)

	_wander_timer = Timer.new()
	_wander_timer.wait_time = 2.8
	_wander_timer.autostart = true
	_wander_timer.timeout.connect(_tick_wander)
	add_child(_wander_timer)


func get_actor_count() -> int:
	return _actors.size()


func toggle_debug_draw() -> bool:
	debug_draw_enabled = not debug_draw_enabled
	_debug_node.visible = debug_draw_enabled
	_debug_node.queue_redraw()
	return debug_draw_enabled


func configure_room(bg_key: String, poly: PackedVector2Array, station_slots: Dictionary, wall_group_name: String = "") -> void:
	_clear_world_items()
	_scurry_busy = false
	_hovered_id = ""
	walk_poly = poly
	_station_slots = station_slots
	_y_min = 9999.0
	_y_max = 0.0
	for p in walk_poly:
		_y_min = minf(_y_min, p.y)
		_y_max = maxf(_y_max, p.y)
	if _y_max <= _y_min:
		_y_min = 500.0; _y_max = 612.0

	var tex: Texture2D = _db.load_bg_texture(bg_key)
	_bg_sprite.texture = tex
	if tex != null:
		var tsz: Vector2 = tex.get_size()
		if tsz.x > 0.0 and tsz.y > 0.0:
			_bg_sprite.scale = Vector2(WORLD_W / tsz.x, WORLD_H / tsz.y)

	if wall_group_name != "":
		_build_wall_sign(wall_group_name)
	reset_camera(true)
	_sync_debug()


func add_member_actor(member_idx: int, foot_pos: Vector2, can_wander: bool, anxiety_zone: bool = false) -> void:
	if member_idx < 0 or member_idx >= _state.members.size():
		return
	var m: Dictionary = _state.members[member_idx]
	var mid: String = str(m.get("id", ""))
	var warn: bool = (mid == "kpop_base:m3_visual" and _state.mina_anxiety) or int(m.get("fatigue", 10)) >= 75
	var fat: int = int(m.get("fatigue", 10))
	var trust: int = int(m.get("trust", 70))
	var tip_d: String = "个人疲劳 %d  ·  %s  ·  点击聚焦并查看个人档案" % [fat, "队长核心" if bool(m.get("is_player", false)) else "个人信任 %d" % trust]
	var rec: Dictionary = _spawn_actor_node(
		"member:%d" % member_idx, "member", member_idx, "",
		_db.load_member_chibi(m), str(m.get("name", "")),
		KpopUiStyle.COL_GOLD if member_idx == 0 else Color(1, 1, 1),
		_pick_member_chatter(m), warn, foot_pos, can_wander, anxiety_zone,
		"%s（%s）" % [str(m.get("name", "")), str(m.get("role_cn", ""))], tip_d
	)
	_actors.append(rec)
	_sync_debug()


func add_npc_actor(npc_id: String, foot_pos: Vector2, chatter_txt: String) -> void:
	if not _db.npcs_by_id.has(npc_id):
		return
	var npc: Dictionary = _db.npcs_by_id[npc_id]
	var short_nm: String = str(npc.get("name", "")).split("·")[-1].strip_edges()
	var rec: Dictionary = _spawn_actor_node(
		"npc:" + npc_id, "npc", -1, npc_id,
		_db.load_npc_chibi(npc), short_nm, KpopUiStyle.COL_GREEN,
		chatter_txt, false, foot_pos, false, false,
		str(npc.get("name", "")), str(npc.get("unlock_desc", ""))
	)
	_actors.append(rec)
	_sync_debug()


func add_room_pin(pin_id: String, short_txt: String, sub_badge: String, world_pos: Vector2, accent: Color, tip_title: String, tip_desc: String) -> void:
	var n := _WorldPinNode.new()
	n.position = world_pos
	n.setup_pin(short_txt, sub_badge, accent)
	_pins_root.add_child(n)
	_pins.append({"id": pin_id, "node": n, "pos": world_pos, "accent": accent, "tip_title": tip_title, "tip_desc": tip_desc})


func focus_world_point(world_pos: Vector2, target_zoom: float = 1.24, screen_bias: Vector2 = Vector2(-120.0, -30.0)) -> void:
	_cam_focused = true
	_cam_target_zoom = clampf(target_zoom, 1.0, 1.38)
	var desired: Vector2 = world_pos - screen_bias / _cam_target_zoom
	_cam_target_pos = _clamp_camera_pos(desired, _cam_target_zoom)


func reset_camera(instant: bool = false) -> void:
	_cam_focused = false
	_cam_target_pos = WORLD_CENTER
	_cam_target_zoom = 1.0
	if instant:
		_cam_cur_pos = WORLD_CENTER
		_cam_cur_zoom = 1.0
		_apply_camera_transform()


func scurry_to_station(station_key: String, on_arrived: Callable) -> void:
	if _scurry_busy:
		return
	if _headless or _actors.is_empty():
		on_arrived.call()
		return
	_scurry_busy = true
	var slots: Array = _station_slots.get(station_key, [])
	var avg := Vector2.ZERO
	for i in range(_actors.size()):
		var rec: Dictionary = _actors[i]
		if str(rec["kind"]) != "member":
			continue
		var tgt: Vector2 = slots[i % maxi(1, slots.size())] if not slots.is_empty() else Vector2(640.0, 560.0)
		avg += tgt
		_move_actor_to(rec, tgt, 0.34)
	if not slots.is_empty():
		focus_world_point(avg / float(maxi(1, _actors.size())) + Vector2(0, -60), 1.15, Vector2.ZERO)
	var tw: Tween = create_tween()
	tw.tween_interval(0.38)
	tw.tween_callback(func() -> void:
		_scurry_busy = false
		reset_camera()
		on_arrived.call()
	)


func _process(delta: float) -> void:
	if _camera == null or size.x < 10.0 or size.y < 10.0:
		return
	# 空闲态极轻鼠标微视差（±10px 呼吸感）；聚焦态丝滑推拉镜头
	var desired_pos: Vector2 = _cam_target_pos
	if not _cam_focused and not _headless:
		var m_norm: Vector2 = (get_local_mouse_position() / size) - Vector2(0.5, 0.5)
		desired_pos = WORLD_CENTER + Vector2(clampf(m_norm.x, -0.5, 0.5) * 20.0, clampf(m_norm.y, -0.5, 0.5) * 10.0)
	var k: float = clampf(delta * 6.5, 0.0, 1.0)
	_cam_cur_pos = _cam_cur_pos.lerp(desired_pos, k)
	_cam_cur_zoom = lerpf(_cam_cur_zoom, _cam_target_zoom, k)
	_apply_camera_transform()

	# 实时更新每个角色的透视景深缩放 + 脚步蹦跶律动
	for rec in _actors:
		var root: Node2D = rec["node"] as Node2D
		if not is_instance_valid(root):
			continue
		var sc: float = _depth_scale(root.position.y)
		root.scale = Vector2(sc, sc)
		var spr: Sprite2D = rec["sprite"] as Sprite2D
		var walk_t: float = float(rec.get("walk_phase", 0.0))
		if bool(rec.get("walking", false)):
			walk_t += delta * 14.0
			rec["walk_phase"] = walk_t
			spr.position.y = -74.0 - absf(sin(walk_t)) * 7.5
		else:
			spr.position.y = lerpf(spr.position.y, -74.0, clampf(delta * 12.0, 0.0, 1.0))
	if debug_draw_enabled:
		_sync_debug()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_update_hover(_screen_to_world((ev as InputEventMouseMotion).position))
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var wpos: Vector2 = _screen_to_world(mb.position)
			_handle_world_click(wpos)


func _apply_camera_transform() -> void:
	var base_sc: float = maxf(size.x / WORLD_W, size.y / WORLD_H)
	var z: float = base_sc * _cam_cur_zoom
	_camera.zoom = Vector2(z, z)
	_camera.position = _clamp_camera_pos(_cam_cur_pos, _cam_cur_zoom)


func _clamp_camera_pos(pos: Vector2, zoom_lvl: float) -> Vector2:
	var base_sc: float = maxf(size.x / WORLD_W, size.y / WORLD_H)
	var half_vis: Vector2 = (size * 0.5) / maxf(0.1, base_sc * zoom_lvl)
	var cx: float = clampf(pos.x, half_vis.x, maxf(half_vis.x, WORLD_W - half_vis.x))
	var cy: float = clampf(pos.y, half_vis.y, maxf(half_vis.y, WORLD_H - half_vis.y))
	return Vector2(cx, cy)


func _screen_to_world(local_pt: Vector2) -> Vector2:
	return _camera.position + (local_pt - size * 0.5) / _camera.zoom


func _depth_scale(foot_y: float) -> float:
	var t: float = clampf((foot_y - _y_min) / maxf(1.0, _y_max - _y_min), 0.0, 1.0)
	return lerpf(0.86, 1.10, t)


func _spawn_actor_node(uid: String, kind: String, midx: int, npc_id: String, tex: Texture2D, nm: String, nm_col: Color, chatter: String, warn: bool, foot_pos: Vector2, can_wander: bool, anx_zone: bool, tip_t: String, tip_d: String) -> Dictionary:
	var root := Node2D.new()
	root.position = foot_pos
	var sc: float = _depth_scale(foot_pos.y)
	root.scale = Vector2(sc, sc)
	_actors_root.add_child(root)

	var shadow := _FloorShadow.new()
	root.add_child(shadow)

	var spr := Sprite2D.new()
	spr.texture = tex
	if tex != null and tex.get_size().y > 0.0:
		var s: float = 158.0 / tex.get_size().y
		spr.scale = Vector2(s, s)
	spr.position = Vector2(0.0, -74.0)
	root.add_child(spr)

	var nm_l := KpopUiStyle.make_label(nm, 11, nm_col)
	nm_l.position = Vector2(-56.0, 6.0)
	nm_l.size = Vector2(112.0, 18.0)
	nm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm_l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.10, 0.96))
	nm_l.add_theme_constant_override("outline_size", 4)
	root.add_child(nm_l)

	var b_panel := PanelContainer.new()
	b_panel.position = Vector2(-72.0, -182.0)
	b_panel.custom_minimum_size = Vector2(144.0, 24.0)
	b_panel.add_theme_stylebox_override("panel", KpopUiStyle.make_pill(
		Color(0.98, 0.92, 0.94, 0.95) if warn else Color(0.99, 0.98, 1.0, 0.92),
		KpopUiStyle.COL_DANGER if warn else KpopUiStyle.COL_PINK, 8, 2
	))
	var b_lbl := KpopUiStyle.make_label(chatter, 10, KpopUiStyle.COL_DANGER if warn else Color(0.18, 0.14, 0.28))
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_panel.add_child(b_lbl)
	root.add_child(b_panel)

	return {
		"uid": uid, "kind": kind, "member_idx": midx, "npc_id": npc_id,
		"node": root, "sprite": spr, "bubble_lbl": b_lbl,
		"can_wander": can_wander, "anxiety_zone": anx_zone,
		"target_pos": foot_pos, "walking": false, "walk_phase": 0.0,
		"tip_title": tip_t, "tip_desc": tip_d, "accent": KpopUiStyle.COL_DANGER if warn else KpopUiStyle.COL_GOLD
	}


func _tick_wander() -> void:
	if _scurry_busy or _headless or _cam_focused or walk_poly.size() < 3:
		return
	for rec in _actors:
		if not bool(rec.get("can_wander", false)):
			continue
		var midx: int = int(rec["member_idx"])
		if midx >= 0 and midx < _state.members.size():
			(rec["bubble_lbl"] as Label).text = _pick_member_chatter(_state.members[midx])
		var tgt: Vector2 = _sample_safe_floor_point(bool(rec.get("anxiety_zone", false)), str(rec["uid"]))
		_move_actor_to(rec, tgt, randf_range(1.25, 1.85))


func _sample_safe_floor_point(near_sofa: bool, self_uid: String) -> Vector2:
	var min_x: float = 760.0 if near_sofa else 290.0
	var max_x: float = 915.0 if near_sofa else 925.0
	for _attempt in range(28):
		var cand := Vector2(randf_range(min_x, max_x), randf_range(_y_min + 6.0, _y_max - 6.0))
		if not Geometry2D.is_point_in_polygon(cand, walk_poly):
			continue
		var clear: bool = true
		for other in _actors:
			if str(other["uid"]) == self_uid:
				continue
			if cand.distance_to(other["target_pos"] as Vector2) < 86.0:
				clear = false; break
		if clear:
			return cand
	return Vector2(640.0, (_y_min + _y_max) * 0.5)


func _move_actor_to(rec: Dictionary, tgt: Vector2, dur: float) -> void:
	var root: Node2D = rec["node"] as Node2D
	var spr: Sprite2D = rec["sprite"] as Sprite2D
	if not is_instance_valid(root):
		return
	rec["target_pos"] = tgt
	rec["walking"] = true
	spr.flip_h = (tgt.x < root.position.x)
	var tw: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(root, "position", tgt, dur)
	tw.tween_callback(func() -> void: rec["walking"] = false)


func _update_hover(wpos: Vector2) -> void:
	var hit: Dictionary = _pick_target(wpos)
	var hid: String = str(hit.get("uid", ""))
	for p in _pins:
		(p["node"] as _WorldPinNode).set_hovered(str(p["id"]) == hid)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hid != "" else Control.CURSOR_ARROW
	if hid != _hovered_id:
		_hovered_id = hid
		if hid == "":
			_tooltip.hide_hint()
		else:
			_tooltip.show_hint(str(hit["tip_title"]), str(hit["tip_desc"]), "", hit["accent"])


func _handle_world_click(wpos: Vector2) -> void:
	var hit: Dictionary = _pick_target(wpos)
	if hit.is_empty():
		return
	_tooltip.hide_hint()
	var k: String = str(hit["kind"])
	if k == "pin":
		pin_clicked.emit(str(hit["id"]), hit["pos"] as Vector2)
	elif k == "member":
		var pos: Vector2 = (hit["node"] as Node2D).position
		focus_world_point(pos + Vector2(0, -68), 1.26, Vector2(-190.0, 0.0))
		member_clicked.emit(int(hit["member_idx"]), pos)
	elif k == "npc":
		var pos2: Vector2 = (hit["node"] as Node2D).position
		focus_world_point(pos2 + Vector2(0, -68), 1.24, Vector2(-190.0, 0.0))
		npc_clicked.emit(str(hit["npc_id"]), pos2)


func _pick_target(wpos: Vector2) -> Dictionary:
	# 1. 优先命中世界空间交互锚点
	for p in _pins:
		var pp: Vector2 = p["pos"] as Vector2
		if absf(wpos.x - pp.x) <= 52.0 and absf(wpos.y - pp.y) <= 24.0:
			return {"uid": str(p["id"]), "kind": "pin", "id": str(p["id"]), "pos": pp, "tip_title": p["tip_title"], "tip_desc": p["tip_desc"], "accent": p["accent"]}
	# 2. 按前排优先（y 大优先）命中 Q 版小人
	var best: Dictionary = {}
	var best_y: float = -9999.0
	for rec in _actors:
		var root: Node2D = rec["node"] as Node2D
		if not is_instance_valid(root):
			continue
		var sc: float = root.scale.x
		var rect := Rect2(root.position.x - 42.0 * sc, root.position.y - 156.0 * sc, 84.0 * sc, 164.0 * sc)
		if rect.has_point(wpos) and root.position.y > best_y:
			best_y = root.position.y
			best = rec
	return best


func _build_wall_sign(group_name: String) -> void:
	var spaced: String = ""
	var up: String = group_name.to_upper()
	for i in range(up.length()):
		spaced += up.substr(i, 1)
		if i < up.length() - 1: spaced += " "
	var box := VBoxContainer.new()
	box.position = Vector2(380.0, 238.0)
	box.size = Vector2(520.0, 100.0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	var t := KpopUiStyle.make_label(spaced, 36, Color(0.42, 0.37, 0.35, 0.78))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(210, 2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.color = Color(0.56, 0.50, 0.48, 0.48)
	box.add_child(line)
	var sub := KpopUiStyle.make_label("E N T E R T A I N M E N T", 11, Color(0.52, 0.47, 0.45, 0.68))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	_wall_sign_layer.add_child(box)


func _pick_member_chatter(m: Dictionary) -> String:
	if str(m.get("id", "")) == "kpop_base:m3_visual" and _state.mina_anxiety:
		return "有点紧张…想歇会儿"
	if int(m.get("fatigue", 10)) >= 75:
		return "呼…今天有点累了"
	var lines: Array = m.get("chatter", ["一起加油!"])
	return str(lines[randi() % maxi(1, lines.size())])


func _clear_world_items() -> void:
	_actors.clear()
	_pins.clear()
	for ch in _actors_root.get_children(): ch.queue_free()
	for ch in _pins_root.get_children(): ch.queue_free()
	for ch in _wall_sign_layer.get_children(): ch.queue_free()


func _sync_debug() -> void:
	var feet: Array[Vector2] = []
	for rec in _actors:
		var n: Node2D = rec["node"] as Node2D
		if is_instance_valid(n): feet.append(n.position)
	_debug_node.update_data(walk_poly, _station_slots, feet)


class _FloorShadow extends Node2D:
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 31.0, Color(0.07, 0.05, 0.14, 0.42))


class _WorldPinNode extends Node2D:
	var _accent: Color = KpopUiStyle.COL_CYAN
	var _hovered: bool = false
	var _lbl: Label
	func setup_pin(txt: String, sub: String, col: Color) -> void:
		_accent = col
		_lbl = KpopUiStyle.make_label("%s%s" % [txt, " " + sub if sub != "" else ""], 13, Color(1, 1, 1))
		_lbl.position = Vector2(-50, -14)
		_lbl.size = Vector2(100, 28)
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_lbl)
		queue_redraw()
	func set_hovered(h: bool) -> void:
		if _hovered != h:
			_hovered = h; scale = Vector2(1.08, 1.08) if h else Vector2.ONE; queue_redraw()
	func _draw() -> void:
		var r := Rect2(-48, -19, 96, 38)
		var bg := Color(_accent.r * 0.45, _accent.g * 0.45, _accent.b * 0.45, 0.94 if _hovered else 0.84)
		draw_rect(r, bg, true)
		draw_rect(r, KpopUiStyle.COL_GOLD if _hovered else _accent, false, 2.5 if _hovered else 2.0)


class _WalkDebugDraw extends Node2D:
	var _poly: PackedVector2Array = PackedVector2Array()
	var _slots: Dictionary = {}
	var _feet: Array[Vector2] = []
	func update_data(p: PackedVector2Array, s: Dictionary, f: Array[Vector2]) -> void:
		_poly = p; _slots = s; _feet = f; queue_redraw()
	func _draw() -> void:
		if _poly.size() >= 3:
			draw_colored_polygon(_poly, Color(0.24, 0.92, 0.55, 0.22))
			for i in range(_poly.size()):
				draw_line(_poly[i], _poly[(i + 1) % _poly.size()], Color(0.35, 1.0, 0.62, 0.95), 3.0)
		for k in _slots.keys():
			for pt in (_slots[k] as Array):
				draw_arc(pt as Vector2, 7.0, 0.0, TAU, 16, KpopUiStyle.COL_CYAN, 2.0)
		for fp in _feet:
			draw_circle(fp, 5.0, KpopUiStyle.COL_DANGER)
