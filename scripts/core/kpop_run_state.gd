class_name KpopRunState
extends RefCounted

## KpopIdol-RPG 单局状态（2天空白期 + 立项 + 3天开罗式灌分制作期 + 纯加法计分）

const META_PATH := "user://kpop_meta_profile.json"
const HAND_LIMIT := 6
const EXPANSION_SLOT_LIMIT := 2

var group_name: String = "NOVA-4"
var ascension: int = 0

var season: int = 1                # 1..4 (Q1春/Q2夏/Q3秋/Q4冬)
# phase: title | prologue | prep | project_setup | ceremony | act1 | act2 | act3 | season_end | ending
var phase: String = "title"
# prep_stage: offseason (2周空白期养人/经营) | production (3周制作期给新歌灌分)
var prep_stage: String = "offseason"
var prep_days_left: int = 2        # 按周计数：空白期 2->1周；制作期 3->1周
var songs_released: int = 0        # 已发行主打歌首数（随发歌数量自动解锁新概念/高阶曲风）
var ap: int = 4
var ap_recovered_this_turn: int = 0
var commute_nap_used_today: bool = false

# 极简公司盘面：AP / 资金 / 粉丝（统一粉丝指标）+ 黑红争议开关
var funds: int = 15000
var fans: int = 1000
var controversy: int = 0           # >=50 黑红状态：常规曲 -300 / 暗黑曲 +400
var underdog: bool = false
var wins_count: int = 0

var transport_tier: int = 0        # 0=地铁(4AP) | 1=二手保姆车(5AP) | 2=顶配保姆车(6AP)
var expansions: Array[String] = [] # 整局限 2 间，每季最多施工 1 间
var expansions_built_this_season: int = 0

# 开罗式「本季新歌存钱罐」：立项后建立，制作期 3 天每次制作实时往里灌分
var song_project: Dictionary = {}

# 每位成员独立持有：vocal/stage/charm/solo_pop/fatigue(个人疲劳)/trust(个人信任)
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
var gig_offers: Array[Dictionary] = []  # 品牌主动上门邀约箱（需粉丝数/人脉达标才刷出，接完或婉拒即消）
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
	# 按周推进的真实季度程表（每季 8 周：W1~W2 空白休整 -> W3~W5 新专制作 -> W6~W8 打歌 3 周）
	var season_meta: Array = [
		{"start_month": 3, "season_cn": "春", "weather": "晴"},
		{"start_month": 6, "season_cn": "夏", "weather": "晴"},
		{"start_month": 9, "season_cn": "秋", "weather": "微风"},
		{"start_month": 11, "season_cn": "冬", "weather": "小雪"}
	]
	var sm: Dictionary = season_meta[clampi(season - 1, 0, 3)]
	var week_idx: int = 0  # 0..7
	var deadline_txt: String = ""
	if phase == "prep" and prep_stage == "offseason":
		week_idx = clampi(2 - prep_days_left, 0, 1)
		deadline_txt = "空白期 · 余 %d 周" % prep_days_left
	elif phase == "project_setup":
		week_idx = 2
		deadline_txt = "新专企划立项！"
	elif phase == "prep" and prep_stage == "production":
		week_idx = 2 + clampi(3 - prep_days_left, 0, 2)
		deadline_txt = "制作冲刺 · 距回归 %d 周" % prep_days_left
	elif phase == "ceremony" or phase == "act1":
		week_idx = 5
		deadline_txt = "回归打歌 · 第 1 周"
	elif phase == "act2":
		week_idx = 6
		deadline_txt = "回归打歌 · 第 2 周"
	elif phase == "act3":
		week_idx = 7
		deadline_txt = "回归打歌 · 第 3 周（决选）"
	else:
		week_idx = 7
		deadline_txt = "本季榜单结算"
	var m_num: int = int(sm["start_month"]) + int(week_idx / 4)
	var w_in_m: int = (week_idx % 4) + 1
	return {
		"season_code": "Q%d" % season,
		"season_cn": str(sm["season_cn"]),
		"weather": str(sm["weather"]),
		"month": m_num,
		"week_in_month": w_in_m,
		"weekday": "第%d周" % w_in_m,
		"date_short": "%d月 第%d周" % [m_num, w_in_m],
		"deadline_txt": deadline_txt,
		"day_offset": week_idx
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
