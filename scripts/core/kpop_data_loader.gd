class_name KpopDataLoader
extends RefCounted

## 纯声明式 K-Pop Mod 数据加载器（扫描 res://mods 与 user://mods）

var members: Array[Dictionary] = []
var members_by_id: Dictionary = {}
var npcs: Array[Dictionary] = []
var npcs_by_id: Dictionary = {}

var genres: Array[Dictionary] = []
var genres_by_id: Dictionary = {}
var concepts: Array[Dictionary] = []
var concepts_by_id: Dictionary = {}
var combos: Array[Dictionary] = []
var combos_by_pair: Dictionary = {}

var strategy_cards: Array[Dictionary] = []
var strategy_cards_by_id: Dictionary = {}

var seasons: Array[Dictionary] = []
var transports: Array[Dictionary] = []
var expansions: Array[Dictionary] = []
var expansions_by_id: Dictionary = {}


static func load_from_mods() -> KpopDataLoader:
	var db := KpopDataLoader.new()
	db.reload()
	return db


func reload() -> void:
	members.clear()
	members_by_id.clear()
	npcs.clear()
	npcs_by_id.clear()
	genres.clear()
	genres_by_id.clear()
	concepts.clear()
	concepts_by_id.clear()
	combos.clear()
	combos_by_pair.clear()
	strategy_cards.clear()
	strategy_cards_by_id.clear()
	seasons.clear()
	transports.clear()
	expansions.clear()
	expansions_by_id.clear()

	for mod_meta in ModManager.mods:
		var mod_id: String = str(mod_meta.get("id", ""))
		var mod_dir: String = str(mod_meta.get("_dir", ""))
		if mod_dir == "":
			continue
		_load_folder(mod_dir.path_join("members"), mod_id, "_ingest_members")
		_load_folder(mod_dir.path_join("cards"), mod_id, "_ingest_cards")
		_load_folder(mod_dir.path_join("combos"), mod_id, "_ingest_combos")
		_load_folder(mod_dir.path_join("rivals"), mod_id, "_ingest_rivals")
	_rebuild_arrays()


func _load_folder(folder_path: String, mod_id: String, handler: String) -> void:
	var dir: DirAccess = DirAccess.open(folder_path)
	if dir == null:
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fn: String = dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.ends_with(".json"):
			files.append(fn)
		fn = dir.get_next()
	dir.list_dir_end()
	files.sort()
	for f in files:
		var full_path: String = folder_path.path_join(f)
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(full_path))
		if parsed is Dictionary:
			call(handler, parsed as Dictionary, mod_id)


func _ingest_members(doc: Dictionary, mod_id: String) -> void:
	for mb_var in (doc.get("members", []) as Array):
		if mb_var is Dictionary:
			var mb: Dictionary = (mb_var as Dictionary).duplicate(true)
			var mid: String = _ns(str(mb.get("id", "")), mod_id)
			if mid != "":
				mb["id"] = mid
				mb["_mod_id"] = mod_id
				members_by_id[mid] = mb
	for npc_var in (doc.get("npcs", []) as Array):
		if npc_var is Dictionary:
			var npc: Dictionary = (npc_var as Dictionary).duplicate(true)
			var nid: String = _ns(str(npc.get("id", "")), mod_id)
			if nid != "":
				npc["id"] = nid
				npc["_mod_id"] = mod_id
				npcs_by_id[nid] = npc


func _ingest_cards(doc: Dictionary, mod_id: String) -> void:
	for g_var in (doc.get("genres", []) as Array):
		if g_var is Dictionary:
			var g: Dictionary = (g_var as Dictionary).duplicate(true)
			var gid: String = _ns(str(g.get("id", "")), mod_id)
			if gid != "":
				g["id"] = gid
				g["_mod_id"] = mod_id
				genres_by_id[gid] = g
	for c_var in (doc.get("concepts", []) as Array):
		if c_var is Dictionary:
			var c: Dictionary = (c_var as Dictionary).duplicate(true)
			var cid: String = _ns(str(c.get("id", "")), mod_id)
			if cid != "":
				c["id"] = cid
				c["_mod_id"] = mod_id
				concepts_by_id[cid] = c
	for sc_var in (doc.get("cards", []) as Array):
		if sc_var is Dictionary:
			var sc: Dictionary = (sc_var as Dictionary).duplicate(true)
			var sid: String = _ns(str(sc.get("id", "")), mod_id)
			if sid != "":
				sc["id"] = sid
				sc["_mod_id"] = mod_id
				strategy_cards_by_id[sid] = sc


func _ingest_combos(doc: Dictionary, mod_id: String) -> void:
	for cb_var in (doc.get("combos", []) as Array):
		if cb_var is Dictionary:
			var cb: Dictionary = (cb_var as Dictionary).duplicate(true)
			var gid: String = _ns(str(cb.get("genre_id", "")), mod_id)
			var cid: String = _ns(str(cb.get("concept_id", "")), mod_id)
			if gid != "" and cid != "":
				cb["genre_id"] = gid
				cb["concept_id"] = cid
				cb["_mod_id"] = mod_id
				combos_by_pair["%s|%s" % [gid, cid]] = cb


func _ingest_rivals(doc: Dictionary, mod_id: String) -> void:
	if doc.has("seasons") and doc["seasons"] is Array:
		seasons.clear()
		for s_var in (doc["seasons"] as Array):
			if s_var is Dictionary:
				var s: Dictionary = (s_var as Dictionary).duplicate(true)
				s["_mod_id"] = mod_id
				seasons.append(s)
	if doc.has("transports") and doc["transports"] is Array:
		transports.clear()
		for t_var in (doc["transports"] as Array):
			if t_var is Dictionary:
				transports.append((t_var as Dictionary).duplicate(true))
	if doc.has("expansions") and doc["expansions"] is Array:
		for e_var in (doc["expansions"] as Array):
			if e_var is Dictionary:
				var ex: Dictionary = (e_var as Dictionary).duplicate(true)
				var eid: String = str(ex.get("id", ""))
				if eid != "":
					expansions_by_id[eid] = ex


func _rebuild_arrays() -> void:
	for k in members_by_id.keys():
		members.append(members_by_id[k])
	members.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	for k in npcs_by_id.keys():
		npcs.append(npcs_by_id[k])
	for k in genres_by_id.keys():
		genres.append(genres_by_id[k])
	genres.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: int = int(a.get("tier", 1))
		var tb: int = int(b.get("tier", 1))
		if ta == tb:
			return str(a.get("id", "")) < str(b.get("id", ""))
		return ta < tb
	)
	for k in concepts_by_id.keys():
		concepts.append(concepts_by_id[k])
	for k in combos_by_pair.keys():
		combos.append(combos_by_pair[k])
	for k in strategy_cards_by_id.keys():
		strategy_cards.append(strategy_cards_by_id[k])
	for k in expansions_by_id.keys():
		expansions.append(expansions_by_id[k])


func find_combo(genre_id: String, concept_id: String) -> Dictionary:
	var key: String = "%s|%s" % [genre_id, concept_id]
	if combos_by_pair.has(key):
		return combos_by_pair[key]
	return {}


func get_season_cfg(season_num: int) -> Dictionary:
	for s in seasons:
		if int(s.get("season", 0)) == season_num:
			return s
	return seasons[0] if not seasons.is_empty() else {}


func get_transport_cfg(tier: int) -> Dictionary:
	for t in transports:
		if int(t.get("tier", -1)) == tier:
			return t
	return transports[0] if not transports.is_empty() else {}


func lookup_trend_name(tid: String) -> String:
	if tid == "":
		return "无"
	if genres_by_id.has(tid):
		return str(genres_by_id[tid].get("name", tid))
	if concepts_by_id.has(tid):
		return str(concepts_by_id[tid].get("name", tid))
	return tid


func load_member_portrait(member_dict: Dictionary) -> Texture2D:
	var p: String = str(member_dict.get("portrait", ""))
	var mid: String = str(member_dict.get("_mod_id", "kpop_base"))
	return ModManager.load_texture_any(p, mid)


func load_member_chibi(member_dict: Dictionary) -> Texture2D:
	var p: String = str(member_dict.get("chibi", ""))
	var mid: String = str(member_dict.get("_mod_id", "kpop_base"))
	var tex: Texture2D = ModManager.load_texture_any(p, mid)
	if tex != null:
		return tex
	return load_member_portrait(member_dict)


func load_bg_texture(bg_key: String) -> Texture2D:
	for ext in ["jpg", "png"]:
		var tex: Texture2D = ModManager.load_texture_any("assets/bg/%s.%s" % [bg_key, ext], "kpop_base")
		if tex != null:
			return tex
	return null


func load_npc_portrait(npc_dict: Dictionary) -> Texture2D:
	var p: String = str(npc_dict.get("portrait", ""))
	if p == "":
		return null
	return ModManager.load_texture_any(p, str(npc_dict.get("_mod_id", "kpop_base")))


func load_npc_chibi(npc_dict: Dictionary) -> Texture2D:
	var p: String = str(npc_dict.get("chibi", ""))
	var mid: String = str(npc_dict.get("_mod_id", "kpop_base"))
	var tex: Texture2D = ModManager.load_texture_any(p, mid) if p != "" else null
	if tex != null:
		return tex
	return load_npc_portrait(npc_dict)


func load_asset_texture(rel_path: String, mod_id: String = "kpop_base") -> Texture2D:
	if rel_path == "":
		return null
	return ModManager.load_texture_any(rel_path, mod_id)


func _ns(raw_id: String, mod_id: String) -> String:
	var s: String = raw_id.strip_edges()
	if s == "":
		return ""
	if s.contains(":"):
		return s
	return "%s:%s" % [mod_id, s]
