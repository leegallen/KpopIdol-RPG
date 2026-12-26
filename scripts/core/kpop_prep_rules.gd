class_name KpopPrepRules
extends RefCounted

## KpopIdol-RPG 空白期(2天养人/经营) + 制作期(3天开罗式灌分做新歌) 规则引擎

static func start_new_run(db: KpopDataLoader, state: KpopRunState, group_name: String, ascension_lvl: int = 0) -> void:
	state.load_meta()
	state.group_name = group_name.strip_edges() if group_name.strip_edges() != "" else "NOVA-4"
	state.ascension = clampi(ascension_lvl, 0, 10)
	state.current_week = 1
	state.season = 1
	state.phase = "prep"
	state.prep_stage = "offseason"
	state.prep_days_left = 0
	state.weeks_since_release = 0
	state.songs_released = 0
	state.best_song_score = 0
	state.best_rank = 99
	state.funds = 25000
	state.fans = 1000
	state.controversy = 0
	state.underdog = false
	state.wins_count = 0
	state.transport_tier = 0
	state.expansions.clear()
	state.expansions_built_this_season = 0
	state.last_expansion_season = 0
	state.course_progress = {"vocal": 0, "stage": 0, "charm": 0}
	state.npc_ranks.clear()
	state.hand.clear()
	state.season_history.clear()
	state.song_project.clear()
	state.comeback.clear()
	state.final_ending.clear()
	state.last_genre_id = ""
	state.last_concept_id = ""
	state.last_npc_bubble_id = ""
	state.mina_anxiety = false
	state.b_poach_active = false
	state.recent_event_banner = "第 1 / 52 周开启！自由安排特训、营业与扩建，准备好随时在办公室立项发歌，目标年末演艺大赏！"

	state.members.clear()
	for mb in db.members:
		state.members.append(mb.duplicate(true))
	for npc in db.npcs:
		state.npc_ranks[str(npc.get("id", ""))] = 0

	state.unlocked_genres.clear()
	for g in db.genres:
		if bool(g.get("starter", false)):
			state.unlocked_genres.append(str(g.get("id", "")))
	state.unlocked_concepts.clear()
	for c in db.concepts:
		if bool(c.get("starter", false)):
			state.unlocked_concepts.append(str(c.get("id", "")))

	grant_card(state, "kpop_base:card_viral_dance")
	grant_card(state, "kpop_base:card_tease_charge")

	roll_season_trends(db, state, 1)
	state.ap = state.get_ap_max(db)
	state.ap_recovered_this_turn = 0
	state.commute_nap_used_today = false
	refresh_phone_bubbles(db, state)
	refresh_gig_offers(state)


static func roll_season_trends(db: KpopDataLoader, state: KpopRunState, season_num: int) -> void:
	if state.next_trend_id != "" and season_num > 1:
		state.current_trend_id = state.next_trend_id
	else:
		var scfg: Dictionary = db.get_season_cfg(season_num)
		var pool: Array = scfg.get("trend_pool", [])
		state.current_trend_id = str(pool[0]) if not pool.is_empty() else ""
	var next_cfg: Dictionary = db.get_season_cfg(season_num + 1)
	if not next_cfg.is_empty() and season_num < 4:
		var npool: Array = next_cfg.get("trend_pool", [])
		state.next_trend_id = str(npool[season_num % maxi(1, npool.size())]) if not npool.is_empty() else ""
	else:
		state.next_trend_id = ""


static func add_member_fatigue(state: KpopRunState, m: Dictionary, delta: int) -> void:
	var nf: int = clampi(int(m.get("fatigue", 10)) + delta, 0, 100)
	m["fatigue"] = nf
	var mid: String = str(m.get("id", ""))
	if mid == "kpop_base:m3_visual":
		var lim: int = 90 if state.is_member_awakened(mid) else 70
		if nf >= lim and not state.mina_anxiety:
			state.mina_anxiety = true
			state.recent_event_banner = "⚠ 宫崎南进入疲惫线（疲劳 ≥ %d），触发【舞台镜头焦虑】！" % lim
		elif nf < 70 and state.mina_anxiety:
			state.mina_anxiety = false


static func add_all_fatigue(state: KpopRunState, delta: int) -> void:
	for m in state.members:
		add_member_fatigue(state, m, delta)


static func add_member_trust(m: Dictionary, delta: int) -> void:
	if bool(m.get("is_player", false)):
		return
	m["trust"] = clampi(int(m.get("trust", 65)) + delta, 0, 100)


static func grant_card(state: KpopRunState, card_id: String) -> bool:
	if card_id == "":
		return false
	if state.hand.size() >= KpopRunState.HAND_LIMIT:
		state.funds += 10000
		return false
	state.hand.append(card_id)
	return true


static func start_song_project(db: KpopDataLoader, state: KpopRunState, genre_id: String, concept_id: String, center_idx: int) -> Dictionary:
	# 开罗式立项：选曲风×概念+C位 -> 初始化「本季新歌存钱罐」-> 进入 3 天制作冲刺期！
	var g: Dictionary = db.genres_by_id.get(genre_id, {})
	var c: Dictionary = db.concepts_by_id.get(concept_id, {})
	var c_idx: int = clampi(center_idx, 0, state.members.size() - 1)
	for i in range(state.members.size()):
		var m: Dictionary = state.members[i]
		if i == c_idx:
			m["solo_pop"] = int(m.get("solo_pop", 25)) + 12
			add_member_trust(m, 5)
		elif not bool(m.get("is_player", false)):
			add_member_trust(m, -5)

	state.controversy = clampi(state.controversy + int(g.get("controversy_add", 0)) + int(c.get("controversy_add", 0)), 0, 100)
	add_all_fatigue(state, int(c.get("fatigue_delta", 0)))

	var combo: Dictionary = db.find_combo(genre_id, concept_id)
	var is_new_combo: bool = false
	if not combo.is_empty():
		is_new_combo = state.mark_combo_discovered(str(combo.get("id", "")))

	var ts: Dictionary = state.get_team_stats(c_idx)
	var init_music: int = int(g.get("music_bonus", 200)) + (200 if state.has_expansion("recording_booth") else 0)
	if int(g.get("require_combo_penalty", 0)) > 0 and combo.is_empty():
		init_music = maxi(0, init_music - int(g.get("require_combo_penalty", 200)))
	var init_stage: int = int(g.get("stage_bonus", 0)) + int(c.get("stage_bonus", 100)) + (200 if state.has_expansion("dance_studio") else 0)
	if int(c.get("stage_req", 0)) > 0 and float(ts["team_stage"]) >= float(c.get("stage_req", 65)):
		init_stage += int(c.get("stage_req_bonus", 300))
	var init_promo: int = int(g.get("promo_bonus", 0)) + int(c.get("promo_bonus", 0))
	if not combo.is_empty():
		var eop: String = str(combo.get("extra_op", ""))
		var ev: int = int(combo.get("extra_val", 0))
		match eop:
			"add_music", "encore_relax": init_music += ev
			"add_stage": init_stage += ev
			"add_promo": init_promo += ev
			"add_all": init_music += ev; init_stage += ev; init_promo += ev

	var trend_hit: bool = (state.current_trend_id != "" and (genre_id == state.current_trend_id or concept_id == state.current_trend_id))
	var fatigue_hit: bool = (state.last_genre_id != "" and genre_id == state.last_genre_id and concept_id == state.last_concept_id)

	state.song_project = {
		"genre_id": genre_id, "concept_id": concept_id, "center_idx": c_idx,
		"genre_name": str(g.get("name", "")), "concept_name": str(c.get("name", "")),
		"music": init_music, "stage": init_stage, "promo": init_promo,
		"combo": combo, "trend_hit": trend_hit, "fatigue_hit": fatigue_hit,
		"sessions": 0
	}
	state.phase = "prep"
	state.prep_stage = "production"
	state.prep_days_left = 3
	# 防白嫖 AP 漏洞：若本周已消耗过 AP，则顺延至下一周正式开工并刷新周 AP；若本周尚未行动则直接在本周开工，绝不白送额外 AP！
	if state.ap < state.get_ap_max(db):
		state.current_week = mini(state.current_week + 1, KpopRunState.MAX_WEEKS)
		state.weeks_since_release += 1
		if state.sync_season_from_week():
			roll_season_trends(db, state, state.season)
		state.ap = state.get_ap_max(db)
		state.ap_recovered_this_turn = 0
		state.commute_nap_used_today = false
		refresh_phone_bubbles(db, state)
		refresh_gig_offers(state)

	var banner_parts: Array[String] = ["📀 新专立项成功【%s × %s】！进入 3 周制作冲刺" % [str(g.get("name", "")), str(c.get("name", ""))]]
	if not combo.is_empty():
		banner_parts.append("★ 绝妙组合【%s】+%d%s" % [str(combo.get("title", "")), int(combo.get("flat_bonus", 400)), "(新)" if is_new_combo else ""])
	if trend_hit: banner_parts.append("🔥 踩中风口 +300")
	if fatigue_hit: banner_parts.append("⚠ 复读 -300")
	state.recent_event_banner = "  |  ".join(banner_parts)
	return state.song_project


static func _roll_crit(state: KpopRunState, bonus_member_id: String) -> bool:
	var chance: float = 0.25
	if not (state.song_project.get("combo", {}) as Dictionary).is_empty():
		chance += 0.20
	if bonus_member_id != "" and state.is_member_awakened(bonus_member_id):
		chance += 0.15
	return randf() < chance


static func do_practice_station(db: KpopDataLoader, state: KpopRunState, station_key: String) -> Dictionary:
	# 练习室 4 处设施按阶段自动切换：空白期 = 基础课养人；制作期 = 开罗式往新歌存钱罐灌分！
	if state.is_production():
		return _do_song_production(state, station_key)
	return do_course(db, state, station_key)


static func _do_song_production(state: KpopRunState, station_key: String) -> Dictionary:
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "本周 AP 已耗尽，请翻页推进至下一周。"}
	state.ap -= 1
	var sp: Dictionary = state.song_project
	var ts: Dictionary = state.get_team_stats(int(sp.get("center_idx", 0)))
	var crit: bool = false
	var floats: Array[String] = []
	var unlock_b: String = ""
	var title_s: String = ""
	var sub_s: String = ""
	var emoji_s: String = "♪"

	match station_key:
		"vocal":
			var pts: int = int(round(float(ts["team_vocal"]) * 3.5)) + (50 if state.has_expansion("recording_booth") else 0)
			crit = _roll_crit(state, "kpop_base:m1_vocal")
			if crit: pts += 100
			sp["music"] = int(sp.get("music", 0)) + pts
			for m in state.members: m["vocal"] = mini(100, int(m.get("vocal", 45)) + 1)
			title_s = "棚内录唱制作"; sub_s = "反复打磨主打副歌和声，新歌音乐质感飙升！"; emoji_s = "♪"
			floats = ["新歌 🎵 音乐 +%d" % pts, "全团 唱功 +1", "全员疲劳 +10"]
			if crit: unlock_b = "★ 灵光一闪暴击！棚内录唱额外 +100 音乐分！"
		"stage":
			var pts2: int = int(round(float(ts["team_stage"]) * 3.5)) + (50 if state.has_expansion("dance_studio") else 0)
			crit = _roll_crit(state, "kpop_base:m2_dancer")
			if crit: pts2 += 100
			sp["stage"] = int(sp.get("stage", 0)) + pts2
			for m in state.members: m["stage"] = mini(100, int(m.get("stage", 45)) + 1)
			title_s = "主打编舞抠拍"; sub_s = "逐帧校准队形与 Killing Part，舞台张力拉满！"; emoji_s = "✦"
			floats = ["新歌 🔥 舞台 +%d" % pts2, "全团 舞台 +1", "全员疲劳 +10"]
			if crit: unlock_b = "★ 刀群舞大成功暴击！编舞额外 +100 舞台分！"
		"charm":
			var pts3: int = int(round(float(ts["team_charm"]) * 3.5)) + (50 if state.has_expansion("styling_room") else 0)
			crit = _roll_crit(state, "kpop_base:m3_visual")
			if crit: pts3 += 100
			sp["promo"] = int(sp.get("promo", 0)) + pts3
			state.fans += 400
			for m in state.members: m["charm"] = mini(100, int(m.get("charm", 45)) + 1)
			title_s = "预告片与定妆拍摄"; sub_s = "概念预告图一发，粉丝瞬间炸锅转发！"; emoji_s = "✧"
			floats = ["新歌 📣 宣发 +%d" % pts3, "粉丝 +400", "全员疲劳 +10"]
			if crit: unlock_b = "★ 出圈神图暴击！预告拍摄额外 +100 宣发分！"
		_:
			var each_p: int = int(round((float(ts["team_vocal"]) + float(ts["team_stage"]) + float(ts["team_charm"])) / 2.6))
			crit = _roll_crit(state, "")
			if crit: each_p += 40
			sp["music"] = int(sp.get("music", 0)) + each_p
			sp["stage"] = int(sp.get("stage", 0)) + each_p
			sp["promo"] = int(sp.get("promo", 0)) + each_p
			for m in state.members: m["charm"] = mini(100, int(m.get("charm", 45)) + 1)
			title_s = "办公室 · 全案视觉企划打磨"; sub_s = "围着企划板统一音舞视听细节，三项全线提升！"; emoji_s = "★"
			floats = ["新歌 三项各 +%d" % each_p, "全员疲劳 +10"]
			if crit: unlock_b = "★ 概念神来之笔暴击！三项各额外 +40 分！"

	sp["sessions"] = int(sp.get("sessions", 0)) + 1
	add_all_fatigue(state, 10)
	return {
		"ok": true, "scene_kind": "course_" + station_key,
		"bg_key": "office" if station_key == "concept" else "practice", "use_commute": false,
		"title": title_s, "subtitle": sub_s, "emoji": emoji_s,
		"member_indices": [0, 1, 2, 3], "floats": floats, "unlock_banner": unlock_b
	}


static func refresh_phone_bubbles(db: KpopDataLoader, state: KpopRunState) -> void:
	state.phone_bubbles.clear()
	var chosen_tm: Dictionary = {}
	var is_urgent: bool = false
	var m3: Dictionary = state.get_member_by_id("kpop_base:m3_visual")
	if not m3.is_empty() and (state.mina_anxiety or int(m3.get("fatigue", 0)) >= 60):
		chosen_tm = m3
		is_urgent = state.mina_anxiety
	if chosen_tm.is_empty():
		var low_t: int = 999
		for m in state.members:
			if bool(m.get("is_player", false)): continue
			var tv: int = int(m.get("trust", 65))
			if tv < low_t: low_t = tv; chosen_tm = m
		is_urgent = (low_t <= 30)
	if not chosen_tm.is_empty():
		var tmid: String = str(chosen_tm.get("id", ""))
		var tm_name: String = str(chosen_tm.get("name", ""))
		var msg: String = "队长，今晚练完能一起聊聊天、放松一下吗？"
		var reward_hint: String = "♥ %s 信任 +15 · 个人疲劳 -25 · 补短板" % tm_name
		if tmid == "kpop_base:m3_visual" and state.mina_anxiety:
			msg = "队长…最近连轴转我手一直在抖，今晚能陪我打会游戏缓一缓吗？"
			reward_hint = "✨ 解除镜头焦虑 · 宫崎南疲劳 -25 · 信任 +15"
		elif tmid == "kpop_base:m2_dancer" and int(chosen_tm.get("trust", 65)) <= 30:
			msg = "家里催债电话又打来了…今天 B 社星探还在门口塞了名片给我。"
			reward_hint = "🛡 化解挖角危机 · 姜世莉信任 +15 · 唱功 +5"
		elif tmid == "kpop_base:m1_vocal":
			msg = "我帮大家标好了气息和垫音分段，队长一起留下来开个嗓？"
			reward_hint = "🎤 最弱队友唱功 +5 · 韩知夏信任 +15 · 疲劳 -25"
		state.phone_bubbles.append({
			"kind": "teammate", "target_id": tmid, "sender": tm_name,
			"time": "21:15", "urgent": is_urgent, "ap_cost": 1,
			"text": msg, "reward_hint": reward_hint
		})

	var avail_npcs: Array[Dictionary] = []
	for npc in db.npcs:
		if str(npc.get("category", "industry")) != "industry": continue
		if int(npc.get("min_transport", 0)) <= state.transport_tier: avail_npcs.append(npc)
	if not avail_npcs.is_empty():
		var picked_npc: Dictionary = avail_npcs[0]
		for cand in avail_npcs:
			if str(cand.get("id", "")) != state.last_npc_bubble_id:
				picked_npc = cand; break
		var nid: String = str(picked_npc.get("id", ""))
		state.last_npc_bubble_id = nid
		var drops: Array = picked_npc.get("drop_cards", [])
		var drop_id: String = str(drops[(state.season + state.prep_days_left) % maxi(1, drops.size())]) if not drops.is_empty() else ""
		var drop_name: String = str(db.strategy_cards_by_id.get(drop_id, {}).get("name", "策略卡"))
		state.phone_bubbles.append({
			"kind": "npc", "target_id": nid, "sender": str(picked_npc.get("name", "")),
			"time": "19:40", "urgent": false, "ap_cost": 1, "drop_card": drop_id,
			"text": "正好空出一小时，过来聊聊新专？顺手带张行业资源小卡给你。",
			"reward_hint": "★ 好感 +1 级 · 🃏 必得【%s】" % drop_name
		})

	if state.underdog or (state.prep_days_left % 2 == 0):
		if state.underdog:
			var ud_cards: Array[String] = ["kpop_base:card_rain_fancam", "kpop_base:card_midnight_letter", "kpop_base:card_rival_scandal"]
			var pick_ud: String = ud_cards[(state.season + state.prep_days_left) % ud_cards.size()]
			var ud_name: String = str(db.strategy_cards_by_id.get(pick_ud, {}).get("name", "逆风卡"))
			state.phone_bubbles.append({
				"kind": "flash_underdog", "target_id": "underdog_gig", "sender": "⚡ 逆风急电",
				"time": "刚刚", "urgent": true, "ap_cost": 1, "drop_card": pick_ud,
				"text": "上季惜败激起了全网怜爱热帖！趁现在接下这场搏命通告反杀？",
				"reward_hint": "♥ 粉丝 +1,200 · 🃏 必得逆风底牌【%s】" % ud_name
			})
		else:
			state.phone_bubbles.append({
				"kind": "flash_gig", "target_id": "hot_challenge", "sender": "📱 热点挑战邀请",
				"time": "18:20", "urgent": false, "ap_cost": 1,
				"text": "全网百万点赞手势舞正在风口，现在合拍冲一波涨粉？",
				"reward_hint": "♥ 粉丝 +1,800 · 全员疲劳 +10"
			})
	state.phone_unread = state.phone_bubbles.size()


static func do_course(db: KpopDataLoader, state: KpopRunState, course_key: String) -> Dictionary:
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "本周 AP 已耗尽，请翻页进入下一周。"}
	state.ap -= 1
	var old_prog: int = int(state.course_progress.get(course_key, 0))
	var new_prog: int = old_prog + 25  # 52 周长线成长节奏：4 节解锁新曲风/概念！
	var spec_attr: String = course_key if course_key != "concept" else "charm"
	var extra_fac: int = 0
	if course_key == "vocal" and state.has_expansion("recording_booth"): extra_fac = 1
	elif course_key == "stage" and state.has_expansion("dance_studio"): extra_fac = 1
	elif course_key == "charm" and state.has_expansion("styling_room"): extra_fac = 1

	var max_gain: int = 0
	for m in state.members:
		var g_int: int = (4 if str(m.get("specialty", "")) == spec_attr else 3) + extra_fac
		if int(m.get("trust", 65)) <= 30 or int(m.get("fatigue", 10)) >= 100:
			g_int = maxi(1, int(g_int / 2))
		max_gain = maxi(max_gain, g_int)
		m[spec_attr] = mini(100, int(m.get(spec_attr, 45)) + g_int)
		add_member_fatigue(state, m, 10)

	var unlock_banner: String = ""
	var display_to: int = new_prog
	if new_prog >= 100:
		new_prog = 0
		unlock_banner = _unlock_by_course(db, state, course_key)
	state.course_progress[course_key] = new_prog

	var titles: Dictionary = {
		"vocal": ["声乐私教老师 · 1对1练声", "资深声乐老师逐句纠正气息、混声与高音稳定度…", "♪"],
		"stage": ["弘大舞蹈教室 · 跟编舞师抠舞", "租下专业排练厅，跟随编舞老师强化爆发力与刀群舞精度…", "✦"],
		"charm": ["弘大街头实战 · 镜头网感磨炼", "在真实街景镜头前反复拿捏微表情与眼神管理…", "✧"]
	}
	var td: Array = titles.get(course_key, ["专项特训", "正在认真准备…", "♪"])
	var attr_cn_map: Dictionary = {"vocal": "唱功", "stage": "舞台", "charm": "魅力"}
	var attr_cn: String = str(attr_cn_map.get(spec_attr, "实力"))
	return {
		"ok": true, "scene_kind": "course_" + course_key,
		"bg_key": "hongdae_street", "use_commute": true,
		"title": str(td[0]), "subtitle": str(td[1]), "emoji": str(td[2]),
		"member_indices": [0, 1, 2, 3],
		"floats": ["全团 %s +%d" % [attr_cn, max_gain], "全员疲劳 +10"],
		"progress_label": "%s灵感进度" % str(td[0]).split(" · ")[0],
		"progress_from": old_prog, "progress_to": display_to,
		"unlock_banner": unlock_banner
	}


static func _unlock_by_course(db: KpopDataLoader, state: KpopRunState, course_key: String) -> String:
	var targets: Array[String] = []
	if course_key == "vocal": targets = ["kpop_base:genre_rnb_ballad"]
	elif course_key == "stage": targets = ["kpop_base:concept_cyber", "kpop_base:genre_dark_trap"]
	elif course_key == "charm": targets = ["kpop_base:genre_synth_pop", "kpop_base:concept_y2k"]
	else: targets = ["kpop_base:concept_dark_fairy", "kpop_base:concept_quiet_luxury"]
	for tid in targets:
		if db.genres_by_id.has(tid) and not state.unlocked_genres.has(tid):
			state.unlocked_genres.append(tid)
			return "★ 课程毕业！永久解锁曲风【%s】" % str(db.genres_by_id[tid].get("name", tid))
		if db.concepts_by_id.has(tid) and not state.unlocked_concepts.has(tid):
			state.unlocked_concepts.append(tid)
			return "★ 课程毕业！永久解锁概念【%s】" % str(db.concepts_by_id[tid].get("name", tid))
	state.fans += 1500
	return "★ 课程深造毕业！粉丝 +1,500"


static func do_short_video(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "本周 AP 不足。"}
	state.ap -= 1
	var st: Dictionary = state.get_team_stats(0)
	var fan_gain: int = 1200 + (400 if float(st.get("team_charm", 50.0)) >= 60.0 else 0) + (300 if state.has_expansion("dance_studio") else 0)
	state.fans += fan_gain
	if state.gig_offers.is_empty() and state.fans >= 2000:
		refresh_gig_offers(state)
	add_all_fatigue(state, 10)
	var fl: Array[String] = ["粉丝 +%d" % fan_gain, "全员疲劳 +10"]
	var t_str: String = "弘大街头 · 短视频实战营业"
	var unlock_b: String = ""
	var prog_from: int = -1
	var prog_to: int = -1
	if state.is_production():
		var p_add: int = 150 + (100 if float(st.get("team_charm", 50.0)) >= 60.0 else 0)
		state.song_project["promo"] = int(state.song_project.get("promo", 0)) + p_add
		fl.insert(0, "新歌 📣 宣发 +%d" % p_add)
		t_str = "弘大街头 · 新歌挑战舞预热"
		unlock_b = "🔥 新歌预热舞刷屏！新歌宣发直接 +%d" % p_add
	else:
		# 空白期实战拍短视频：自然磨炼全团镜头感魅力 +2，每拍 4 次悟出复古/Y2K！
		for m in state.members:
			m["charm"] = mini(100, int(m.get("charm", 45)) + 2)
		fl.insert(1, "全团 魅力 +2（镜头实战）")
		prog_from = int(state.course_progress.get("charm", 0))
		prog_to = prog_from + 25
		if prog_to >= 100:
			state.course_progress["charm"] = 0
			unlock_b = _unlock_by_course(db, state, "charm")
		else:
			state.course_progress["charm"] = prog_to
	var res: Dictionary = {
		"ok": true, "scene_kind": "short_video",
		"bg_key": "hongdae_street", "use_commute": true,
		"title": t_str, "subtitle": "REC ● 竖屏运镜拉满，弹幕和粉丝数一起飙升！",
		"emoji": "♥", "member_indices": [0, 2, 3], "floats": fl, "unlock_banner": unlock_b
	}
	if prog_from >= 0:
		res["progress_label"] = "镜头网感灵感进度"
		res["progress_from"] = prog_from
		res["progress_to"] = prog_to
	return res


static func refresh_gig_offers(state: KpopRunState) -> void:
	# 品牌商业通告严格由「粉丝数 / 主编人脉」触发上门邀约，不再随时无限接单！
	state.gig_offers.clear()
	var ed_rk: int = int(state.npc_ranks.get("kpop_base:npc_editor", 0))
	if state.fans < 2000 and ed_rk < 1:
		return

	var seed_v: int = state.current_week * 13 + state.season * 7 + (1 if state.is_production() else 0)
	var style_bonus: int = 20000 if state.has_expansion("styling_room") else 0

	var open_pool: Array = [
		{"brand": "弘大独立潮牌 · 街拍快闪", "req_attr": "charm", "req_cn": "魅力", "req_val": 50, "pay": 55000 + style_bonus, "fans": 600, "bg": "hongdae_street"},
		{"brand": "校园音乐节 · 饮品推广", "req_attr": "stage", "req_cn": "舞台", "req_val": 50, "pay": 60000 + style_bonus, "fans": 700, "bg": "hongdae_street"},
		{"brand": "首尔电台 · 午夜清唱嘉宾", "req_attr": "vocal", "req_cn": "唱功", "req_val": 50, "pay": 60000 + style_bonus, "fans": 700, "bg": "broadcast_hall"}
	]
	var pick1: Dictionary = (open_pool[seed_v % open_pool.size()] as Dictionary).duplicate(true)
	pick1["kind"] = "open"
	pick1["target_idx"] = -1
	pick1["ap_cost"] = 2
	state.gig_offers.append(pick1)

	if state.fans >= 6000 or ed_rk >= 2:
		var is_lux: bool = (state.fans >= 15000 or ed_rk >= 2)
		var target_idx: int = 3 if is_lux else (1 + (seed_v % 3))
		target_idx = clampi(target_idx, 0, state.members.size() - 1)
		var tm: Dictionary = state.members[target_idx]
		var offer2: Dictionary = {
			"kind": "named",
			"target_idx": target_idx,
			"target_name": str(tm.get("name", "")),
			"brand": "清潭洞高奢美妆 · 全球封面" if is_lux else "江南人气服饰 · 单人画报",
			"req_attr": "charm" if is_lux else "stage",
			"req_cn": "指名",
			"req_val": 0,
			"pay": (120000 if is_lux else 85000) + style_bonus,
			"fans": 1200 if is_lux else 900,
			"bg": "cheongdam_lounge" if is_lux else "hongdae_street",
			"ap_cost": 2
		}
		state.gig_offers.append(offer2)


static func accept_gig_offer(state: KpopRunState, offer_idx: int, member_idx: int) -> Dictionary:
	if state.phase != "prep" or offer_idx < 0 or offer_idx >= state.gig_offers.size():
		return {"ok": false, "err": "该品牌邀约已过期。"}
	var offer: Dictionary = state.gig_offers[offer_idx]
	var cost_ap: int = int(offer.get("ap_cost", 2))
	if state.ap < cost_ap:
		return {"ok": false, "err": "接下商业通告需要 %d AP。" % cost_ap}
	var idx: int = int(offer.get("target_idx", -1))
	if idx < 0:
		idx = clampi(member_idx, 0, state.members.size() - 1)
	var m: Dictionary = state.members[idx]
	var req_attr: String = str(offer.get("req_attr", ""))
	var req_val: int = int(offer.get("req_val", 0))
	if str(offer.get("kind", "")) == "open" and req_val > 0 and int(m.get(req_attr, 0)) < req_val:
		return {"ok": false, "err": "%s 的%s未达到 %d 门槛，请换其他达标成员！" % [str(m.get("name", "")), str(offer.get("req_cn", "")), req_val]}

	state.ap -= cost_ap
	var mid: String = str(m.get("id", ""))
	var cur_fat: int = int(m.get("fatigue", 10))
	var pay: int = int(offer.get("pay", 60000))
	if mid == "kpop_base:m3_visual" and cur_fat < 70 and not state.mina_anxiety:
		pay += 20000
	var fan_add: int = int(offer.get("fans", 600))
	state.funds += pay
	state.fans += fan_add
	m["solo_pop"] = int(m.get("solo_pop", 25)) + 15
	var trust_note: String = ""
	if mid == "kpop_base:m3_visual" and cur_fat >= 70:
		add_member_trust(m, -10)
		trust_note = "（疲惫强接通告，宫崎南信任 -10）"
	add_member_fatigue(state, m, 20)
	state.gig_offers.remove_at(offer_idx)
	return {
		"ok": true, "scene_kind": "commercial",
		"bg_key": str(offer.get("bg", "hongdae_street")), "use_commute": true,
		"title": "%s · %s 出镜" % [str(offer.get("brand", "商业通告")), str(m.get("name", ""))],
		"subtitle": "品牌方非常满意成片表现，顺利结清通告费！" + trust_note,
		"emoji": "₩", "member_indices": [idx],
		"floats": ["资金 +₩%d" % pay, "粉丝 +%d" % fan_add, "%s 疲劳 +20（队友不累）" % str(m.get("name", ""))],
		"unlock_banner": ""
	}


static func decline_gig_offer(state: KpopRunState, offer_idx: int) -> String:
	if offer_idx < 0 or offer_idx >= state.gig_offers.size():
		return ""
	var bname: String = str(state.gig_offers[offer_idx].get("brand", "品牌邀约"))
	state.gig_offers.remove_at(offer_idx)
	return "已礼貌婉拒【%s】邀约（不扣 AP 与好感）。" % bname


static func do_commercial_gig(state: KpopRunState, member_idx: int) -> Dictionary:
	if not state.gig_offers.is_empty():
		return accept_gig_offer(state, 0, member_idx)
	return {"ok": false, "err": "当前暂无品牌上门邀约（需粉丝 ≥ 2,000 或提升主编好感）。"}


static func do_bbq_rest(state: KpopRunState) -> Dictionary:
	if state.phase != "prep" or state.ap < 1: return {"ok": false, "err": "本周 AP 不足。"}
	if state.funds < 15000: return {"ok": false, "err": "资金不足 ₩15,000，暂时请不起烤肉。"}
	state.ap -= 1
	state.funds -= 15000
	var trust_add: int = 15 if state.has_expansion("lounge_bar") else 10
	for m in state.members:
		add_member_fatigue(state, m, -30)
		add_member_trust(m, trust_add)
	var unlock_b: String = ""
	if state.ap_recovered_this_turn < 1:
		state.ap += 1; state.ap_recovered_this_turn += 1
		unlock_b = "✨ 全员吃饱精力回满！本周额外 +1 AP"
	return {
		"ok": true, "scene_kind": "bbq", "bg_key": "bbq_shop", "use_commute": true, "npc_id": "kpop_base:npc_bbq_owner",
		"title": "弘大深夜烤肉团建 · 顺伊姨母招待", "subtitle": "炭火滋滋作响，顺伊姨母多送了两盘五花肉，四个人碰杯加油！",
		"emoji": "★", "member_indices": [0, 1, 2, 3],
		"floats": ["全员疲劳 -30", "全员信任 +%d" % trust_add, "资金 -₩15,000"], "unlock_banner": unlock_b
	}


static func do_cafe_relax(state: KpopRunState) -> Dictionary:
	if state.phase != "prep" or state.ap < 1: return {"ok": false, "err": "本周 AP 不足。"}
	if state.funds < 6000: return {"ok": false, "err": "资金不足 ₩6,000。"}
	state.ap -= 1; state.funds -= 6000
	for m in state.members: add_member_fatigue(state, m, -20); add_member_trust(m, 5)
	var low_m: Dictionary = state.get_member_by_id(str(state.get_team_stats(0).get("min_vocal_id", "")))
	var fl: Array[String] = ["全员疲劳 -20", "全员信任 +5", "资金 -₩6,000"]
	if not low_m.is_empty():
		low_m["vocal"] = mini(100, int(low_m.get("vocal", 40)) + 4)
		fl.append("%s 唱功 +4" % str(low_m.get("name", "")))
	return {
		"ok": true, "scene_kind": "cafe", "bg_key": "hongdae_street", "use_commute": true, "npc_id": "kpop_base:npc_cafe_barista",
		"title": "弘大手冲咖啡馆 · 陆哥护嗓特调", "subtitle": "爵士黑胶轻轻转动，一杯温热蜂蜜手冲让嗓子和心情瞬间舒缓。",
		"emoji": "☕", "member_indices": [0, 1, 2, 3], "floats": fl, "unlock_banner": ""
	}


static func apply_commute_nap(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	var tcfg: Dictionary = db.get_transport_cfg(state.transport_tier)
	var rec: int = int(tcfg.get("commute_nap_recovery", 0))
	if rec > 0 and not state.commute_nap_used_today:
		state.commute_nap_used_today = true
		add_all_fatigue(state, -rec)
		return {"napped": true, "recovery": rec, "bg_key": str(tcfg.get("bg_key", "transport_subway")), "transport_name": str(tcfg.get("name", ""))}
	return {"napped": false, "recovery": 0, "bg_key": str(tcfg.get("bg_key", "transport_subway")), "transport_name": str(tcfg.get("name", ""))}


static func do_expansion_room_action(state: KpopRunState, exp_id: String) -> Dictionary:
	if not state.has_expansion(exp_id): return {"ok": false, "err": "尚未扩建该功能间。"}
	if state.phase != "prep" or state.ap < 1: return {"ok": false, "err": "本周 AP 不足。"}
	state.ap -= 1
	var prod: bool = state.is_production()
	var ts: Dictionary = state.get_team_stats(int(state.song_project.get("center_idx", 0)))
	match exp_id:
		"lounge_bar":
			for m in state.members: add_member_fatigue(state, m, -30); add_member_trust(m, 5)
			return {"ok": true, "scene_kind": "bbq", "title": "休息解压吧 · 手冲冰美式时光", "subtitle": "免费冰美式配舒缓音乐，全团满血复活！", "emoji": "☕", "member_indices": [0, 1, 2, 3], "floats": ["全员疲劳 -30", "全员信任 +5"], "unlock_banner": ""}
		"recording_booth":
			add_all_fatigue(state, 10)
			if prod:
				var pts: int = int(round(float(ts["team_vocal"]) * 4.0)) + 80
				state.song_project["music"] = int(state.song_project.get("music", 0)) + pts
				return {"ok": true, "scene_kind": "course_vocal", "title": "隔音录音棚 · 母带精修", "subtitle": "顶级电容麦直接拉满主打歌人声质感！", "emoji": "♪", "member_indices": [0, 1, 2, 3], "floats": ["新歌 🎵 音乐 +%d" % pts, "全员疲劳 +10"], "unlock_banner": ""}
			for m in state.members: m["vocal"] = mini(100, int(m.get("vocal", 45)) + 5)
			return {"ok": true, "scene_kind": "course_vocal", "title": "隔音录音棚 · 专业声乐精修", "subtitle": "空白期集中抠唱功，全团唱功稳步精进！", "emoji": "♪", "member_indices": [0, 1, 2, 3], "floats": ["全团 唱功 +5", "全员疲劳 +10"], "unlock_banner": ""}
		"dance_studio":
			add_all_fatigue(state, 10)
			if prod:
				var pts2: int = int(round(float(ts["team_stage"]) * 4.0)) + 80
				state.song_project["stage"] = int(state.song_project.get("stage", 0)) + pts2; state.fans += 600
				return {"ok": true, "scene_kind": "course_stage", "title": "镜面直拍厅 · 4K 编舞彩排", "subtitle": "高帧率走位彩排，舞台完成度暴涨！", "emoji": "✦", "member_indices": [0, 1, 2, 3], "floats": ["新歌 🔥 舞台 +%d" % pts2, "粉丝 +600"], "unlock_banner": ""}
			for m in state.members: m["stage"] = mini(100, int(m.get("stage", 45)) + 5)
			state.fans += 800
			return {"ok": true, "scene_kind": "course_stage", "title": "镜面直拍厅 · 练习室直拍", "subtitle": "空白期放出练习室版直拍，实力和人气双收！", "emoji": "✦", "member_indices": [0, 1, 2, 3], "floats": ["全团 舞台 +5", "粉丝 +800"], "unlock_banner": ""}
		"styling_room":
			add_all_fatigue(state, 10)
			if prod:
				var pts3: int = int(round(float(ts["team_charm"]) * 4.0)) + 80
				state.song_project["promo"] = int(state.song_project.get("promo", 0)) + pts3; state.fans += 800
				return {"ok": true, "scene_kind": "course_charm", "title": "独立妆造间 · 回归海报大片", "subtitle": "高定概念海报释出，新歌宣发热度爆棚！", "emoji": "✧", "member_indices": [0, 1, 2, 3], "floats": ["新歌 📣 宣发 +%d" % pts3, "粉丝 +800"], "unlock_banner": ""}
			for m in state.members: m["charm"] = mini(100, int(m.get("charm", 45)) + 5)
			state.fans += 1000
			return {"ok": true, "scene_kind": "course_charm", "title": "独立妆造间 · 日常画报拍摄", "subtitle": "全新首尔潮牌定妆花絮放出，粉丝疯狂存图！", "emoji": "✧", "member_indices": [0, 1, 2, 3], "floats": ["全团 魅力 +5", "粉丝 +1,000"], "unlock_banner": ""}
	return {"ok": false, "err": "未知功能间。"}


static func do_phone_bubble(db: KpopDataLoader, state: KpopRunState, bubble_idx: int) -> Dictionary:
	if state.phase != "prep" or bubble_idx < 0 or bubble_idx >= state.phone_bubbles.size(): return {"ok": false, "err": "该条消息已过期。"}
	var b: Dictionary = state.phone_bubbles[bubble_idx]
	if state.ap < int(b.get("ap_cost", 1)): return {"ok": false, "err": "本周 AP 不足。"}
	state.ap -= int(b.get("ap_cost", 1))
	var kind: String = str(b.get("kind", ""))
	var floats: Array[String] = []; var unlock_b: String = ""; var m_idxs: Array[int] = [0]
	var sub: String = "短暂的相处让彼此的信任更进一步。"

	if kind == "teammate":
		var tid: String = str(b.get("target_id", ""))
		for idx in range(state.members.size()):
			if str(state.members[idx].get("id", "")) == tid: m_idxs = [0, idx]
		var tm: Dictionary = state.get_member_by_id(tid)
		if not tm.is_empty():
			var was_aw: bool = state.is_member_awakened(tid)
			add_member_trust(tm, 15); add_member_fatigue(state, tm, -25)
			floats = ["%s 信任 +15" % str(tm.get("name", "")), "%s 疲劳 -25" % str(tm.get("name", ""))]
			if tid == "kpop_base:m3_visual" and state.mina_anxiety:
				state.mina_anxiety = false; sub = "并肩打了一晚游戏，她终于重新展露微笑。"; unlock_b = "✨ 【舞台镜头焦虑】已解除！"
			elif tid == "kpop_base:m1_vocal":
				var low_m: Dictionary = state.get_member_by_id(str(state.get_team_stats(0).get("min_vocal_id", "")))
				if not low_m.is_empty(): low_m["vocal"] = mini(100, int(low_m.get("vocal", 40)) + 5); floats.append("%s 唱功 +5" % str(low_m.get("name", "")))
			elif tid == "kpop_base:m2_dancer":
				tm["vocal"] = mini(100, int(tm.get("vocal", 38)) + 5); state.b_poach_active = false; floats.append("姜世莉 唱功 +5")
			if not was_aw and state.is_member_awakened(tid):
				unlock_b = "★ 金羁绊觉醒！【%s】信任 ≥80，解锁「%s」！" % [str(tm.get("name", "")), str(tm.get("awakened_name", ""))]
	elif kind == "npc":
		var nid: String = str(b.get("target_id", ""))
		var rk: int = mini(5, int(state.npc_ranks.get(nid, 0)) + 1)
		state.npc_ranks[nid] = rk
		var dcard: String = str(b.get("drop_card", ""))
		var got_c: bool = grant_card(state, dcard)
		floats = ["好感 %d 级" % rk]
		if got_c: floats.append("获得小卡【%s】" % str(db.strategy_cards_by_id.get(dcard, {}).get("name", "策略卡")))
		sub = "推杯换盏间聊透了新专筹备，顺手拿下珍贵行业小卡。"
		if nid == "kpop_base:npc_composer" and rk == 2 and not state.unlocked_genres.has("kpop_base:genre_dark_trap"):
			state.unlocked_genres.append("kpop_base:genre_dark_trap"); unlock_b = "★ 永久解锁曲风【暗黑 Trap】！"
		elif nid == "kpop_base:npc_composer" and rk == 3 and not state.unlocked_genres.has("kpop_base:genre_hyperpop"):
			state.unlocked_genres.append("kpop_base:genre_hyperpop"); unlock_b = "★ 永久解锁曲风【电子 Hyperpop】！"
		elif nid == "kpop_base:npc_editor" and rk == 2 and not state.unlocked_concepts.has("kpop_base:concept_quiet_luxury"):
			state.unlocked_concepts.append("kpop_base:concept_quiet_luxury"); unlock_b = "★ 永久解锁概念【静谧高奢】！"
	elif kind == "flash_underdog":
		state.fans += 1200; add_all_fatigue(state, 10); grant_card(state, str(b.get("drop_card", "")))
		m_idxs = [0, 1, 2, 3]; sub = "逆风时刻孤注一掷，入手一张翻盘底牌！"; floats = ["粉丝 +1,200", "入手逆风底牌卡"]
	else:
		state.fans += 1800; add_all_fatigue(state, 10); m_idxs = [0, 2, 3]
		sub = "精准踩中全网热点挑战，粉丝数暴涨！"; floats = ["粉丝 +1,800", "全员疲劳 +10"]

	state.phone_bubbles.remove_at(bubble_idx); state.phone_unread = state.phone_bubbles.size()
	var out_bg: String = "practice"; var out_commute: bool = false; var out_npc_id: String = ""
	if kind == "npc":
		out_npc_id = str(b.get("target_id", ""))
		out_bg = str(db.npcs_by_id.get(out_npc_id, {}).get("scene_bg", "hongdae_street")); out_commute = true
	elif kind == "flash_underdog" or kind == "flash_gig":
		out_bg = "hongdae_street"; out_commute = true
	return {"ok": true, "scene_kind": "phone_" + kind, "bg_key": out_bg, "use_commute": out_commute, "npc_id": out_npc_id,
		"title": "赴约 · " + str(b.get("sender", "")), "subtitle": sub, "emoji": "✦", "member_indices": m_idxs, "floats": floats, "unlock_banner": unlock_b}


static func end_prep_turn(db: KpopDataLoader, state: KpopRunState) -> String:
	if state.phase != "prep": return ""
	var notes: Array[String] = []
	if state.has_solo_imbalance():
		state.controversy = mini(100, state.controversy + 10)
		for m in state.members:
			if not bool(m.get("is_player", false)): add_member_trust(m, -5)
		notes.append("⚠ 毒唯互撕热帖：单人人气失衡，队友信任下降")

	var next_ap_pen: int = 0
	for m in state.members:
		if int(m.get("fatigue", 0)) >= 100:
			m["fatigue"] = 70; next_ap_pen = 1
			notes.append("⚠ %s 过劳休息，下周行程受阻 (-1 AP)" % str(m.get("name", "")))
		if not bool(m.get("is_player", false)) and int(m.get("trust", 65)) <= 30:
			if str(m.get("id", "")) == "kpop_base:m2_dancer" and state.current_week >= 10:
				state.b_poach_active = true
				notes.append("⚠ 姜世莉状态动摇，B社星探频频接触")

	if state.has_expansion("lounge_bar"): add_all_fatigue(state, -10)

	# 推进 1 周真实时间（全年 52 周，无强制房租惩罚，资金纯正向驱动）
	state.current_week += 1
	if state.songs_released >= 1:
		state.weeks_since_release += 1

	# 出道后空白期超过 6 周未发新歌，温和掉粉催回归（未出道前不掉粉，绝不强迫暴毙）
	if state.prep_stage == "offseason" and state.songs_released >= 1 and state.weeks_since_release > 6 and state.fans > 800:
		var decay: int = mini(300, state.fans - 800)
		state.fans -= decay
		notes.append("📉 许久未发新歌，粉丝开始催回归 (-%d 粉)" % decay)

	# 换季自动切换当季流行风口与每季扩建额度
	if state.sync_season_from_week():
		roll_season_trends(db, state, state.season)
		notes.append("🌸 季节更替至 Q%d！乐坛流行风口刷新" % state.season)

	# 制作期倒计时：制作完 3 周即开启回归打歌周！
	if state.prep_stage == "production":
		state.prep_days_left -= 1
		if state.prep_days_left <= 0:
			state.phase = "ceremony"
			var scfg: Dictionary = db.get_season_cfg(state.season)
			var sp: Dictionary = state.song_project
			state.comeback = {
				"act": 1, "launched": false, "chart_season": state.season,
				"genre_id": str(sp.get("genre_id", "")), "concept_id": str(sp.get("concept_id", "")),
				"center_idx": int(sp.get("center_idx", 0)),
				"slots_left": int(scfg.get("base_card_slots", 2)),
				"slots_expanded": false, "next_act_double": false, "active_double": false,
				"act2_bonus": 0, "act2_choice": "", "encore_shield": false, "encore_pad": 0,
				"rival_nerf": 0, "bonus_music": 0, "bonus_stage": 0, "bonus_promo": 0,
				"combo": sp.get("combo", {}), "trend_hit": bool(sp.get("trend_hit", false)),
				"fatigue_hit": bool(sp.get("fatigue_hit", false)), "cards_played": []
			}
			state.recent_event_banner = "★★★ 新专制作完成！进入第 %d 周回归打歌期！★★★" % mini(state.current_week, KpopRunState.MAX_WEEKS)
			return state.recent_event_banner

	# 检查是否到达唯一硬节点：第 52 周末 -> 年末演艺大赏结算！
	if state.current_week > KpopRunState.MAX_WEEKS:
		state.current_week = KpopRunState.MAX_WEEKS
		KpopComebackRules.trigger_year_end_daesang(state)
		return state.recent_event_banner

	state.ap = maxi(1, state.get_ap_max(db) - next_ap_pen)
	state.ap_recovered_this_turn = 0; state.commute_nap_used_today = false
	refresh_phone_bubbles(db, state)
	refresh_gig_offers(state)
	if not notes.is_empty():
		state.recent_event_banner = "  |  ".join(notes)
	elif state.prep_stage == "production":
		state.recent_event_banner = "第 %d / 52 周 · 新专制作余 %d 周：去练习室/弘大继续打磨！" % [state.current_week, state.prep_days_left]
	else:
		state.recent_event_banner = "第 %d / 52 周 · 空白自由期（距年末大赏余 %d 周）：随时可在办公室立项发歌！" % [state.current_week, state.get_weeks_to_daesang()]
	return state.recent_event_banner
