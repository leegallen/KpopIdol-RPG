class_name KpopRunState
extends RefCounted

## KpopIdol-RPG 单局状态（《大侠立志传》式个人疲劳/个人信任 + 团魂共鸣触发态 + P5日历）

const META_PATH := "user://kpop_meta_profile.json"
const HAND_LIMIT := 6
const EXPANSION_SLOT_LIMIT := 2

var group_name: String = "NOVA-4"
var ascension: int = 0

var season: int = 1                # 1..4 (Q1春/Q2夏/Q3秋/Q4冬)
var phase: String = "title"        # title | prologue | prep | ceremony | act1 | act2 | act3 | season_end | ending
var prep_days_left: int = 5        # D-5 -> D-2 (4 个筹备日)
var ap: int = 4
var ap_recovered_this_turn: int = 0
var commute_nap_used_today: bool = false

# 公司 / 对外盘面（极简顶栏，绝不塞全团压力与独立团魂数）
var funds: int = 15000
var fandom: int = 1200
var public_pop: int = 1500
var controversy: int = 0
var hype_streak: int = 0
var underdog: bool = false
var wins_count: int = 0

var transport_tier: int = 0        # 0=地铁(4AP) | 1=二手保姆车(5AP) | 2=顶配保姆车(6AP)
var expansions: Array[String] = [] # 整局限 2 间，每季最多施工 1 间
var expansions_built_this_season: int = 0

# 每位成员独立持有：vocal/stage/charm/solo_pop/fatigue(个人疲劳)/trust(个人信任)
var members: Array[Dictionary] = []
var npc_ranks: Dictionary = {}
var course_progress: Dictionary = {"vocal": 0, "stage": 0, "charm": 0, "concept": 0}

var unlocked_genres: Array[String] = []
var unlocked_concepts: Array[String] = []
var hand: Array[String] = []

var current_trend_id: String = ""
var next_trend_id: String = ""
var last_genre_id: String = ""
var last_concept_id: String = ""
var last_npc_bubble_id: String = ""
var mina_anxiety: bool = false
var b_poach_active: bool = false

var phone_bubbles: Array[Dictionary] = []
var phone_unread: int = 0
var recent_event_banner: String = ""
var comeback: Dictionary = {}
var season_history: Array[Dictionary] = []
var final_ending: Dictionary = {}
var meta_profile: Dictionary = {}


func load_meta() -> void:
	meta_profile = {"runs_completed": 0, "discovered_combos": [], "unlocked_endings": [], "hall_of_fame": []}
	if FileAccess.file_exists(META_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
		if parsed is Dictionary:
			for k in (parsed as Dictionary).keys():
				meta_profile[k] = (parsed as Dictionary)[k]


func save_meta() -> void:
	var f: FileAccess = FileAccess.open(META_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(meta_profile, "\t", false))
		f.close()


func mark_combo_discovered(combo_id: String) -> bool:
	var arr: Array = meta_profile.get("discovered_combos", [])
	if not arr.has(combo_id):
		arr.append(combo_id)
		meta_profile["discovered_combos"] = arr
		save_meta()
		return true
	return false


func is_combo_discovered(combo_id: String) -> bool:
	var arr: Array = meta_profile.get("discovered_combos", [])
	return arr.has(combo_id)


func record_hall_of_fame(ending_id: String, ending_title: String, q4_score: int) -> void:
	meta_profile["runs_completed"] = int(meta_profile.get("runs_completed", 0)) + 1
	var ends: Array = meta_profile.get("unlocked_endings", [])
	if not ends.has(ending_id):
		ends.append(ending_id)
		meta_profile["unlocked_endings"] = ends
	var hof: Array = meta_profile.get("hall_of_fame", [])
	hof.append({"group_name": group_name, "ending_id": ending_id, "ending_title": ending_title, "wins": wins_count, "q4_score": q4_score})
	if hof.size() > 8:
		hof = hof.slice(hof.size() - 8, hof.size())
	meta_profile["hall_of_fame"] = hof
	save_meta()


func get_ap_max(db: KpopDataLoader) -> int:
	return int(db.get_transport_cfg(transport_tier).get("ap_max", 4))


func has_expansion(exp_id: String) -> bool:
	return expansions.has(exp_id)


func get_member_by_id(mid: String) -> Dictionary:
	for m in members:
		if str(m.get("id", "")) == mid:
			return m
	return {}


func is_member_awakened(mid: String) -> bool:
	var m: Dictionary = get_member_by_id(mid)
	if m.is_empty():
		return false
	return int(m.get("trust", 0)) >= 85


func is_team_spirit_active() -> bool:
	# 「团魂共鸣」不再是独立加减数值，而是全员信任均达 >=80 且无人失衡时自动触发的状态光环！
	if has_solo_imbalance():
		return false
	for m in members:
		if bool(m.get("is_player", false)):
			continue
		if int(m.get("trust", 0)) < 80:
			return false
	return true


func get_avg_trust() -> float:
	var s: float = 0.0
	var cnt: int = 0
	for m in members:
		if not bool(m.get("is_player", false)):
			s += float(m.get("trust", 65))
			cnt += 1
	return (s / float(cnt)) if cnt > 0 else 75.0


func get_solo_pop_share(member_idx: int) -> float:
	if member_idx < 0 or member_idx >= members.size():
		return 0.0
	var total: float = 0.0
	for m in members:
		total += maxf(1.0, float(m.get("solo_pop", 25.0)))
	return (maxf(1.0, float(members[member_idx].get("solo_pop", 25.0))) / total) if total > 0.0 else 0.0


func get_solo_imbalance_threshold() -> float:
	return (1.0 / float(maxi(1, members.size()))) + 0.20


func has_solo_imbalance() -> bool:
	var th: float = get_solo_imbalance_threshold()
	for i in range(members.size()):
		if get_solo_pop_share(i) > th:
			return true
	return false


func get_calendar_info() -> Dictionary:
	# 真实感 P5 x 动物迷城日期映射：每季 7 天回归冲刺周历
	var season_meta: Array = [
		{"month": 4, "season_cn": "春", "weather": "晴"},
		{"month": 7, "season_cn": "夏", "weather": "晴"},
		{"month": 10, "season_cn": "秋", "weather": "微风"},
		{"month": 12, "season_cn": "冬", "weather": "小雪"}
	]
	var sm: Dictionary = season_meta[clampi(season - 1, 0, 3)]
	var month_num: int = int(sm["month"])
	# D-5 -> 12日(周三), D-4 -> 13日(周四), D-3 -> 14日(周五), D-2 -> 15日(周六), D-1/Act1 -> 16日(周日), Act2-3 -> 17日(周一)
	var day_offset: int = 0
	if phase == "prep":
		day_offset = clampi(5 - prep_days_left, 0, 3)
	elif phase == "ceremony" or phase == "act1":
		day_offset = 4
	else:
		day_offset = 5
	var wdays: Array[String] = ["周二", "周三", "周四", "周五", "周六", "周日", "周一"]
	var day_num: int = 12 + day_offset
	var wd: String = wdays[clampi(1 + day_offset, 0, 6)]
	var deadline_txt: String = "距回归 %d 天" % prep_days_left if phase == "prep" else ("D-DAY · 回归舞台！" if phase != "season_end" else "本季结算休整")
	return {
		"season_code": "Q%d" % season,
		"season_cn": str(sm["season_cn"]),
		"weather": str(sm["weather"]),
		"month": month_num,
		"day": day_num,
		"weekday": wd,
		"date_short": "%d / %d" % [month_num, day_num],
		"deadline_txt": deadline_txt,
		"day_offset": day_offset
	}


func get_team_stats(center_idx: int = 0) -> Dictionary:
	var n: int = maxi(1, members.size())
	var c_idx: int = clampi(center_idx, 0, n - 1)
	var sum_v: float = 0.0
	var min_v: float = 999.0
	var min_v_id: String = ""
	var sum_s: float = 0.0
	var sum_c: float = 0.0
	for i in range(n):
		var m: Dictionary = members[i]
		var v: float = float(m.get("vocal", 45.0))
		sum_v += v
		if v < min_v:
			min_v = v
			min_v_id = str(m.get("id", ""))
		var w: float = 1.5 if i == c_idx else 1.0
		sum_s += float(m.get("stage", 45.0)) * w
		sum_c += float(m.get("charm", 45.0)) * w
	return {
		"team_vocal": sum_v / float(n),
		"min_vocal": min_v,
		"min_vocal_id": min_v_id,
		"team_stage": sum_s / (float(n) + 0.5),
		"team_charm": sum_c / (float(n) + 0.5),
		"avg_trust": get_avg_trust()
	}
