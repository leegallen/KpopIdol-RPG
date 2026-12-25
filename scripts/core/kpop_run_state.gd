class_name KpopRunState
extends RefCounted

## KpopIdol-RPG 单局状态（全年 52 周自由模拟经营 · 只卡年末大赏节点 · 期间自由立项发歌）

const META_PATH := "user://kpop_meta_profile.json"
const HAND_LIMIT := 6
const EXPANSION_SLOT_LIMIT := 2
const MAX_WEEKS := 52
const RENT_PER_MONTH := 15000

var group_name: String = "NOVA-4"
var ascension: int = 0

var current_week: int = 1          # 1..52（全年 52 周；春 1~13 / 夏 14~26 / 秋 27~39 / 冬 40~52）
var season: int = 1                # 1..4，随 current_week 自动推导
# phase: title | prologue | prep | project_setup | ceremony | act1 | act2 | act3 | season_end | ending
var phase: String = "title"
# prep_stage: offseason (自由空白期，无强制发歌死线) | production (立项后 3 周制作冲刺)
var prep_stage: String = "offseason"
var prep_days_left: int = 0        # 制作期剩余周数 (3->1)；空白期为 0（不限周数）
var weeks_since_release: int = 0   # 距上次发歌已过周数（超过 6 周开始温和掉粉催回归）
var songs_released: int = 0        # 本年已发行主打歌首数（随发歌数自然领悟新概念/高阶曲风）
var best_song_score: int = 0       # 本年最高单曲打歌总分（年末大赏结算参考）
var best_rank: int = 99            # 本年历史最好榜单名次

var ap: int = 4
var ap_recovered_this_turn: int = 0
var commute_nap_used_today: bool = false

# 极简公司盘面：AP(每周刷新) / 资金 / 粉丝 + 争议开关
var funds: int = 25000
var fans: int = 1000
var controversy: int = 0
var underdog: bool = false
var wins_count: int = 0

var transport_tier: int = 0        # 0=地铁(4AP/周) | 1=二手保姆车(5AP/周) | 2=顶配保姆车(6AP/周)
var expansions: Array[String] = [] # 整局限 2 间，每季最多施工 1 间
var expansions_built_this_season: int = 0
var last_expansion_season: int = 0

# 开罗式「本季新歌存钱罐」
var song_project: Dictionary = {}

# 每位成员独立持有：vocal/stage/charm/solo_pop/fatigue/trust
var members: Array[Dictionary] = []
var npc_ranks: Dictionary = {}
var course_progress: Dictionary = {"vocal": 0, "stage": 0, "charm": 0}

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
var gig_offers: Array[Dictionary] = []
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


func record_hall_of_fame(ending_id: String, ending_title: String, best_sc: int) -> void:
	meta_profile["runs_completed"] = int(meta_profile.get("runs_completed", 0)) + 1
	var ends: Array = meta_profile.get("unlocked_endings", [])
	if not ends.has(ending_id):
		ends.append(ending_id)
		meta_profile["unlocked_endings"] = ends
	var hof: Array = meta_profile.get("hall_of_fame", [])
	hof.append({"group_name": group_name, "ending_id": ending_id, "ending_title": ending_title, "wins": wins_count, "songs": songs_released, "q4_score": best_sc})
	if hof.size() > 8:
		hof = hof.slice(hof.size() - 8, hof.size())
	meta_profile["hall_of_fame"] = hof
	save_meta()


func sync_season_from_week() -> bool:
	var new_s: int = clampi(1 + int((maxi(1, current_week) - 1) / 13), 1, 4)
	if new_s != season:
		season = new_s
		expansions_built_this_season = 0
		return true
	return false


func get_weeks_to_daesang() -> int:
	return maxi(0, MAX_WEEKS - current_week + 1)


func is_offseason() -> bool:
	return phase == "prep" and prep_stage == "offseason"


func is_production() -> bool:
	return phase == "prep" and prep_stage == "production"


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
	return int(m.get("trust", 0)) >= 80


func is_team_spirit_active() -> bool:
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
	# 真实 52 周历法：1 月 ~ 12 月，春(1~13) / 夏(14~26) / 秋(27~39) / 冬(40~52)，第 52 周末年末大赏！
	var season_meta: Array = [
		{"season_cn": "春", "weather": "晴"},
		{"season_cn": "夏", "weather": "晴"},
		{"season_cn": "秋", "weather": "微风"},
		{"season_cn": "冬", "weather": "小雪"}
	]
	var w_clamped: int = clampi(current_week, 1, MAX_WEEKS)
	var s_idx: int = clampi(int((w_clamped - 1) / 13), 0, 3)
	var sm: Dictionary = season_meta[s_idx]
	var month_num: int = clampi(1 + int((w_clamped - 1) * 12 / MAX_WEEKS), 1, 12)
	var week_in_m: int = ((w_clamped - 1) % 4) + 1
	var rem_w: int = get_weeks_to_daesang()

	var deadline_txt: String = ""
	if phase == "prep" and prep_stage == "offseason":
		deadline_txt = "距大赏 %d 周" % rem_w
	elif phase == "project_setup":
		deadline_txt = "新专企划立项"
	elif phase == "prep" and prep_stage == "production":
		deadline_txt = "制作余 %d 周 · 大赏 %d 周" % [prep_days_left, rem_w]
	elif phase == "ceremony" or phase == "act1":
		deadline_txt = "打歌第 1 周"
	elif phase == "act2":
		deadline_txt = "打歌第 2 周"
	elif phase == "act3":
		deadline_txt = "打歌第 3 周（决选）"
	elif phase == "season_end":
		deadline_txt = "榜单结算"
	else:
		deadline_txt = "年末演艺大赏"

	return {
		"week": w_clamped,
		"season_code": "Q%d" % (s_idx + 1),
		"season_cn": str(sm["season_cn"]),
		"weather": str(sm["weather"]),
		"month": month_num,
		"week_in_month": week_in_m,
		"weekday": "第%d周" % w_clamped,
		"date_short": "第%d周 (%d月)" % [w_clamped, month_num],
		"deadline_txt": deadline_txt,
		"weeks_to_daesang": rem_w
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
