extends Node

## 轻量纯声明式创意工坊 Mod 加载器（支持 res://mods/ 与 user://mods/）

signal mods_reloaded

var mods: Array[Dictionary] = []
var mods_by_id: Dictionary = {}
var _tex_cache: Dictionary = {}


func _ready() -> void:
	reload_all_mods()


func reload_all_mods() -> void:
	mods.clear()
	mods_by_id.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://mods"))

	var discovered: Array[Dictionary] = []
	discovered.append_array(_scan_root("res://mods"))
	discovered.append_array(_scan_root("user://mods"))
	discovered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var oa: int = int(a.get("load_order", 100))
		var ob: int = int(b.get("load_order", 100))
		if oa == ob:
			return str(a.get("id", "")) < str(b.get("id", ""))
		return oa < ob
	)
	for m in discovered:
		var mid: String = str(m.get("id", ""))
		if mid == "":
			continue
		mods.append(m)
		mods_by_id[mid] = m
	mods_reloaded.emit()


func _scan_root(root_path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(root_path)
	if dir == null:
		return result
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			var mod_dir: String = root_path.path_join(entry)
			var mf: String = mod_dir.path_join("mod.json")
			if FileAccess.file_exists(mf):
				var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(mf))
				if parsed is Dictionary and not (parsed as Dictionary).is_empty():
					var meta: Dictionary = (parsed as Dictionary).duplicate(true)
					if str(meta.get("id", "")) == "":
						meta["id"] = entry
					meta["_dir"] = mod_dir
					result.append(meta)
		entry = dir.get_next()
	dir.list_dir_end()
	return result


func load_texture_any(path: String, mod_id: String = "") -> Texture2D:
	if path == "":
		return null
	var resolved: String = path
	if not resolved.begins_with("res://") and not resolved.begins_with("user://") and mod_id != "" and mods_by_id.has(mod_id):
		resolved = str(mods_by_id[mod_id].get("_dir", "")).path_join(path)
	if _tex_cache.has(resolved):
		return _tex_cache[resolved]
	var tex: Texture2D = null
	if resolved.begins_with("res://") and ResourceLoader.exists(resolved):
		var loaded: Resource = ResourceLoader.load(resolved)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[resolved] = tex
	return tex
