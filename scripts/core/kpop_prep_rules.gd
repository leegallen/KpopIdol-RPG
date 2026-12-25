class_name KpopPrepRules
extends RefCounted

## KpopIdol-RPG 筹备期规则（《大侠立志传》式个人疲劳/个人信任 + 扩建功能间互动）

static func start_new_run(db: KpopDataLoader, state: KpopRunState, group_name: String, ascension_lvl: int = 0) -> void:
	state.load_meta()
	state.group_name = group_name.strip_edges() if group_name.strip_edges() != "" else "NOVA-4"
	state.ascension = clampi(ascension_lvl, 0, 10)
	state.season = 1
	state.phase = "prep"
	state.prep_days_left = 5
	state.funds = 15000
	state.fandom = 1200
	state.public_pop = 1500
	state.controversy = 0
	state.hype_streak = 0
	state.underdog = false
	state.wins_count = 0
	state.transport_tier = 0
	state.expansions.clear()
	state.expansions_built_this_season = 0
	state.course_progress = {"vocal": 0, "stage": 0, "charm": 0, "concept": 0}
	state.npc_ranks.clear()
	state.hand.clear()
	state.season_history.clear()
	state.comeback.clear()
	state.final_ending.clear()
	state.last_genre_id = ""
	state.last_concept_id = ""
	state.last_npc_bubble_id = ""
	state.mina_anxiety = false
	state.b_poach_active = false
	state.recent_event_banner = "地下室办公室与练习室就绪，距离 Q1 出道回归还有 5 天！"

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
		var lim: int = 90 if state.is_member_awakened(mid) else 75
		if nf >= lim and not state.mina_anxiety:
			state.mina_anxiety = true
			state.recent_event_banner = "⚠ 宫崎南个人疲劳超过 %d，触发【舞台镜头焦虑】！" % lim
		elif nf < 55 and state.mina_anxiety:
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
		state.funds += 8000
		return false
	state.hand.append(card_id)
	return true


static func refresh_phone_bubbles(db: KpopDataLoader, state: KpopRunState) -> void:
	state.phone_bubbles.clear()
	# 1) 队友槽：按个人疲劳/信任最需要照顾的成员强优先（完全符合直觉！）
	var chosen_tm: Dictionary = {}
	var is_urgent: bool = false
	var m3: Dictionary = state.get_member_by_id("kpop_base:m3_visual")
	if not m3.is_empty() and (state.mina_anxiety or int(m3.get("fatigue", 0)) >= 60):
		chosen_tm = m3
		is_urgent = state.mina_anxiety
	if chosen_tm.is_empty():
		var low_t: int = 999
		for m in state.members:
			if bool(m.get("is_player", false)):
				continue
			var tv: int = int(m.get("trust", 65))
			if tv < low_t:
				low_t = tv
				chosen_tm = m
		is_urgent = (low_t <= 35)
	if not chosen_tm.is_empty():
		var tmid: String = str(chosen_tm.get("id", ""))
		var tm_name: String = str(chosen_tm.get("name", ""))
		var msg: String = "队长，今晚练完能一起聊聊天、放松一下吗？"
		var reward_hint: String = "♥ %s 信任 ↑↑ · 个人疲劳 ↓↓ · 补短板" % tm_name
		if tmid == "kpop_base:m3_visual" and state.mina_anxiety:
			msg = "队长…最近连轴转我手一直在抖，今晚能陪我打会游戏缓一缓吗？"
			reward_hint = "✨ 解除镜头焦虑 · 宫崎南疲劳 ↓↓↓ · 信任 ↑↑"
		elif tmid == "kpop_base:m2_dancer" and int(chosen_tm.get("trust", 65)) <= 35:
			msg = "家里催债电话又打来了…今天 B 社星探还在门口塞了名片给我。"
			reward_hint = "🛡 化解挖角危机 · 姜世莉信任 ↑↑↑ · Vocal ↑"
		elif tmid == "kpop_base:m1_vocal":
			msg = "我帮大家标好了气息和垫音分段，队长一起留下来开个嗓？"
			reward_hint = "🎤 短板队友 Vocal ↑↑ · 韩知夏信任 ↑↑ · 疲劳 ↓"
		state.phone_bubbles.append({
			"kind": "teammate", "target_id": tmid, "sender": tm_name,
			"time": "21:15", "urgent": is_urgent, "ap_cost": 1,
			"text": msg, "reward_hint": reward_hint
		})

	# 2) 行业 NPC 槽（仅筛选 category == industry 的 5 位合作方）
	var avail_npcs: Array[Dictionary] = []
	for npc in db.npcs:
		if str(npc.get("category", "industry")) != "industry":
			continue
		if int(npc.get("min_transport", 0)) <= state.transport_tier:
			avail_npcs.append(npc)
	if not avail_npcs.is_empty():
		var picked_npc: Dictionary = avail_npcs[0]
		for cand in avail_npcs:
			if str(cand.get("id", "")) != state.last_npc_bubble_id:
				picked_npc = cand
				break
		var nid: String = str(picked_npc.get("id", ""))
		state.last_npc_bubble_id = nid
		var drops: Array = picked_npc.get("drop_cards", [])
		var drop_id: String = str(drops[(state.season + state.prep_days_left) % maxi(1, drops.size())]) if not drops.is_empty() else ""
		var drop_name: String = str(db.strategy_cards_by_id.get(drop_id, {}).get("name", "策略卡"))
		state.phone_bubbles.append({
			"kind": "npc", "target_id": nid, "sender": str(picked_npc.get("name", "")),
			"time": "19:40", "urgent": false, "ap_cost": 1, "drop_card": drop_id,
			"text": "正好空出一小时，过来聊聊新专？顺手带张行业资源小卡给你。",
			"reward_hint": "★ 好感 Rank +1 · 🃏 必得【%s】" % drop_name
		})

	# 3) 突发限时 / 逆风机会槽
	if state.underdog or (state.prep_days_left % 2 == 0):
		if state.underdog:
			var ud_cards: Array[String] = ["kpop_base:card_rain_fancam", "kpop_base:card_midnight_letter", "kpop_base:card_rival_scandal"]
			var pick_ud: String = ud_cards[(state.season + state.prep_days_left) % ud_cards.size()]
			var ud_name: String = str(db.strategy_cards_by_id.get(pick_ud, {}).get("name", "逆风卡"))
			state.phone_bubbles.append({
				"kind": "flash_underdog", "target_id": "underdog_gig", "sender": "⚡ 逆风急电",
				"time": "刚刚", "urgent": true, "ap_cost": 1, "drop_card": pick_ud,
				"text": "上季惜败激起了全网怜爱热帖！趁现在接下这场搏命通告反杀？",
				"reward_hint": "♥ 死忠 ↑↑ · 🃏 必得逆风底牌【%s】" % ud_name
			})
		else:
			state.phone_bubbles.append({
				"kind": "flash_gig", "target_id": "hot_challenge", "sender": "📱 热点挑战邀请",
				"time": "18:20", "urgent": false, "ap_cost": 1,
				"text": "全网百万点赞手势舞正在风口，现在合拍冲一波热搜？",
				"reward_hint": "📣 国民度 ↑↑ · 🔥 话题势头 +1"
			})
	state.phone_unread = state.phone_bubbles.size()


static func do_course(db: KpopDataLoader, state: KpopRunState, course_key: String) -> Dictionary:
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "今日 AP 已耗尽，请翻页进入下一天。"}
	state.ap -= 1
	var old_prog: int = int(state.course_progress.get(course_key, 0))
	var new_prog: int = old_prog + 25
	var spec_attr: String = course_key if course_key != "concept" else "charm"
	var extra_fac: int = 0
	if course_key == "vocal" and state.has_expansion("recording_booth"): extra_fac = 2
	elif course_key == "stage" and state.has_expansion("dance_studio"): extra_fac = 2
	elif course_key == "charm" and state.has_expansion("styling_room"): extra_fac = 2

	var max_gain: int = 0
	for m in state.members:
		var base_gain: float = 6.0 if str(m.get("specialty", "")) == spec_attr else 4.0
		if course_key == "stage": base_gain *= 1.2
		if int(m.get("trust", 65)) <= 25 or int(m.get("fatigue", 10)) >= 95:
			base_gain *= 0.5
		var g_int: int = maxi(1, int(round(base_gain)) + extra_fac)
		max_gain = maxi(max_gain, g_int)
		m[spec_attr] = mini(100, int(m.get(spec_attr, 45)) + g_int)
		add_member_fatigue(state, m, 11)

	var unlock_banner: String = ""
	var display_to: int = new_prog
	if new_prog >= 100:
		new_prog = 0
		unlock_banner = _unlock_by_course(db, state, course_key)
	state.course_progress[course_key] = new_prog

	var titles: Dictionary = {
		"vocal": ["声乐唱作课", "麦架与电子琴旁一遍遍打磨高音与和声…", "♪"],
		"stage": ["刀群舞舞台课", "落地镜前踩着节拍校准每一帧齐舞角度…", "✦"],
		"charm": ["魅力网感课", "环形补光灯下打磨特写眼神与表情管理…", "✧"],
		"concept": ["概念美学课", "灵感软木板前碰撞出独一无二的舞台视觉…", "★"]
	}
	var td: Array = titles.get(course_key, ["训练课", "正在认真练习…", "♪"])
	return {
		"ok": true, "scene_kind": "course_" + course_key,
		"bg_key": "practice", "use_commute": false,
		"title": str(td[0]), "subtitle": str(td[1]), "emoji": str(td[2]),
		"member_indices": [0, 1, 2, 3],
		"floats": ["全团 %s +%d" % [spec_attr.capitalize(), max_gain], "全员个人疲劳 +11"],
		"progress_label": "%s进度" % str(td[0]),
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
	state.fandom += 1500
	return "★ 课程深造毕业！死忠粉 +1,500"


static func do_short_video(state: KpopRunState) -> Dictionary:
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "今日 AP 不足。"}
	state.ap -= 1
	var st: Dictionary = state.get_team_stats(0)
	var charm_f: float = float(st.get("team_charm", 50.0))
	var pop_gain: int = int(round(1400.0 + charm_f * 26.0))
	if state.has_expansion("dance_studio"):
		pop_gain = int(round(float(pop_gain) * 1.15))
	var fan_gain: int = int(round(float(pop_gain) * 0.35))
	state.public_pop += pop_gain
	state.fandom += fan_gain
	add_all_fatigue(state, 8)
	var unlock_b: String = ""
	if state.hype_streak < 4 and charm_f >= 55.0:
		state.hype_streak = mini(4, state.hype_streak + 1)
		unlock_b = "🔥 短视频冲上热门！话题势头 +1"
	return {
		"ok": true, "scene_kind": "short_video",
		"bg_key": "hongdae_street", "use_commute": true,
		"title": "弘大街头 · 短视频营业", "subtitle": "REC ● 竖屏运镜拉满，弹幕正在狂刷！",
		"emoji": "♥", "member_indices": [0, 2, 3],
		"floats": ["国民度 +%d" % pop_gain, "死忠 +%d" % fan_gain, "全员疲劳 +8"],
		"unlock_banner": unlock_b
	}


static func do_commercial_gig(state: KpopRunState, member_idx: int) -> Dictionary:
	# 单人通告：完全符合直觉——只增加该成员本人的个人疲劳！绝不连累其他人！
	if state.phase != "prep" or state.ap < 2:
		return {"ok": false, "err": "单人商业通告需要 2 AP。"}
	var idx: int = clampi(member_idx, 0, state.members.size() - 1)
	state.ap -= 2
	var m: Dictionary = state.members[idx]
	var mid: String = str(m.get("id", ""))
	var cur_fat: int = int(m.get("fatigue", 10))
	var base_pay: float = 42000.0 + float(m.get("charm", 45.0)) * 340.0
	if mid == "kpop_base:m3_visual" and cur_fat < 65 and not state.mina_anxiety:
		base_pay *= 1.35
	if state.has_expansion("styling_room"):
		base_pay *= 1.25
	var pay: int = int(round(base_pay))
	state.funds += pay
	m["solo_pop"] = int(m.get("solo_pop", 25)) + 16
	state.public_pop += 1800
	var trust_note: String = ""
	if mid == "kpop_base:m3_visual" and cur_fat >= 60:
		add_member_trust(m, -8)
		trust_note = "（高疲劳强派通告，宫崎南信任 -8）"
	add_member_fatigue(state, m, 22)
	return {
		"ok": true, "scene_kind": "commercial",
		"bg_key": "cheongdam_lounge" if state.transport_tier >= 2 else "hongdae_street", "use_commute": true,
		"title": "单人商业通告 · %s" % str(m.get("name", "")),
		"subtitle": "闪光灯咔嚓不断，完美拿下品牌拍摄通告！" + trust_note,
		"emoji": "₩", "member_indices": [idx],
		"floats": ["资金 +₩%d" % pay, "%s 疲劳 +22（其他队友不累）" % str(m.get("name", ""))],
		"unlock_banner": ""
	}


static func do_bbq_rest(state: KpopRunState) -> Dictionary:
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "今日 AP 不足。"}
	if state.funds < 15000:
		return {"ok": false, "err": "资金不足 ₩15,000，暂时请不起烤肉。"}
	state.ap -= 1
	state.funds -= 15000
	var mul: int = 2 if state.has_expansion("lounge_bar") else 1
	for m in state.members:
		add_member_fatigue(state, m, -30)
		add_member_trust(m, 7 * mul)
	var unlock_b: String = ""
	if state.ap_recovered_this_turn < 1:
		state.ap += 1
		state.ap_recovered_this_turn += 1
		unlock_b = "✨ 全员吃饱精力回满！本回合额外 +1 AP"
	return {
		"ok": true, "scene_kind": "bbq",
		"bg_key": "bbq_shop", "use_commute": true, "npc_id": "kpop_base:npc_bbq_owner",
		"title": "弘大深夜烤肉团建 · 顺伊姨母招待", "subtitle": "炭火滋滋作响，顺伊姨母又多送了两盘五花肉，四个人碰杯约定冲上大舞台！",
		"emoji": "★", "member_indices": [0, 1, 2, 3],
		"floats": ["全员个人疲劳 -30", "全员信任 +%d" % (7 * mul), "资金 -₩15,000"],
		"unlock_banner": unlock_b
	}


static func do_cafe_relax(state: KpopRunState) -> Dictionary:
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "今日 AP 不足。"}
	if state.funds < 6000:
		return {"ok": false, "err": "资金不足 ₩6,000。"}
	state.ap -= 1
	state.funds -= 6000
	for m in state.members:
		add_member_fatigue(state, m, -18)
		add_member_trust(m, 3)
	var st: Dictionary = state.get_team_stats(0)
	var low_m: Dictionary = state.get_member_by_id(str(st.get("min_vocal_id", "")))
	var v_note: String = ""
	if not low_m.is_empty():
		low_m["vocal"] = mini(100, int(low_m.get("vocal", 40)) + 3)
		v_note = "%s Vocal +3" % str(low_m.get("name", ""))
	var fl: Array[String] = ["全员疲劳 -18", "全员信任 +3", "资金 -₩6,000"]
	if v_note != "":
		fl.append(v_note)
	return {
		"ok": true, "scene_kind": "cafe",
		"bg_key": "hongdae_street", "use_commute": true, "npc_id": "kpop_base:npc_cafe_barista",
		"title": "弘大手冲咖啡馆 · 陆哥护嗓特调",
		"subtitle": "爵士黑胶轻轻转动，一杯温热蜂蜜手冲让绷紧的嗓子和心情瞬间舒缓下来。",
		"emoji": "☕", "member_indices": [0, 1, 2, 3],
		"floats": fl, "unlock_banner": ""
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
	if not state.has_expansion(exp_id):
		return {"ok": false, "err": "尚未扩建该功能间。"}
	if state.phase != "prep" or state.ap < 1:
		return {"ok": false, "err": "今日 AP 不足。"}
	state.ap -= 1
	match exp_id:
		"lounge_bar":
			for m in state.members:
				add_member_fatigue(state, m, -26)
				add_member_trust(m, 6)
			return {"ok": true, "scene_kind": "bbq", "title": "休息解压吧 · 手冲冰美式时光", "subtitle": "舒缓音乐配免费冰美式，全团瞬间满血复活！", "emoji": "☕", "member_indices": [0, 1, 2, 3], "floats": ["全员疲劳 -26", "全员信任 +6"], "unlock_banner": ""}
		"recording_booth":
			for m in state.members:
				m["vocal"] = mini(100, int(m.get("vocal", 45)) + 7)
				add_member_fatigue(state, m, 8)
			return {"ok": true, "scene_kind": "course_vocal", "title": "隔音录音棚 · 专业录唱精修", "subtitle": "顶级电容麦精抠每一句副歌，唱功突飞猛进！", "emoji": "♪", "member_indices": [0, 1, 2, 3], "floats": ["全团 Vocal +7", "全员疲劳 +8"], "unlock_banner": ""}
		"dance_studio":
			for m in state.members:
				m["stage"] = mini(100, int(m.get("stage", 45)) + 7)
				add_member_fatigue(state, m, 8)
			state.hype_streak = mini(4, state.hype_streak + 1)
			return {"ok": true, "scene_kind": "course_stage", "title": "镜面直拍厅 · 4K 练习室版直拍", "subtitle": "高帧率走位直拍瞬间刷爆海外饭圈！", "emoji": "✦", "member_indices": [0, 1, 2, 3], "floats": ["全团 Stage +7", "话题势头 +1"], "unlock_banner": ""}
		"styling_room":
			for m in state.members:
				m["charm"] = mini(100, int(m.get("charm", 45)) + 7)
				add_member_fatigue(state, m, 6)
			state.fandom += 1400
			return {"ok": true, "scene_kind": "course_charm", "title": "独立妆造间 · 回归概念定妆照", "subtitle": "全新首尔潮牌定妆花絮放出，死忠粉尖叫存图！", "emoji": "✧", "member_indices": [0, 1, 2, 3], "floats": ["全团 Charm +7", "死忠 +1,400"], "unlock_banner": ""}
	return {"ok": false, "err": "未知功能间。"}


static func do_phone_bubble(db: KpopDataLoader, state: KpopRunState, bubble_idx: int) -> Dictionary:
	if state.phase != "prep" or bubble_idx < 0 or bubble_idx >= state.phone_bubbles.size():
		return {"ok": false, "err": "该条消息已过期。"}
	var b: Dictionary = state.phone_bubbles[bubble_idx]
	var cost: int = int(b.get("ap_cost", 1))
	if state.ap < cost:
		return {"ok": false, "err": "今日 AP 不足。"}
	state.ap -= cost
	var kind: String = str(b.get("kind", ""))
	var floats: Array[String] = []
	var unlock_b: String = ""
	var m_idxs: Array[int] = [0]
	var sub: String = "短暂的相处让彼此的信任更进一步。"

	if kind == "teammate":
		var tid: String = str(b.get("target_id", ""))
		for idx in range(state.members.size()):
			if str(state.members[idx].get("id", "")) == tid:
				m_idxs = [0, idx]
		var tm: Dictionary = state.get_member_by_id(tid)
		if not tm.is_empty():
			var was_aw: bool = state.is_member_awakened(tid)
			add_member_trust(tm, 16)
			add_member_fatigue(state, tm, -24)
			floats = ["%s 信任 +16" % str(tm.get("name", "")), "%s 疲劳 -24" % str(tm.get("name", ""))]
			if tid == "kpop_base:m3_visual" and state.mina_anxiety:
				state.mina_anxiety = false
				sub = "微弱屏幕光下并肩打了一晚游戏，她终于重新展露微笑。"
				unlock_b = "✨ 【舞台镜头焦虑】已完全解除！"
			elif tid == "kpop_base:m1_vocal":
				var st: Dictionary = state.get_team_stats(0)
				var low_m: Dictionary = state.get_member_by_id(str(st.get("min_vocal_id", "")))
				if not low_m.is_empty():
					low_m["vocal"] = mini(100, int(low_m.get("vocal", 40)) + 5)
					floats.append("%s Vocal +5" % str(low_m.get("name", "")))
			elif tid == "kpop_base:m2_dancer":
				tm["vocal"] = mini(100, int(tm.get("vocal", 38)) + 4)
				state.b_poach_active = false
				floats.append("姜世莉 Vocal +4")
			if not was_aw and state.is_member_awakened(tid):
				unlock_b = "★ 结缘觉醒！【%s】信任达标，解锁「%s」！" % [str(tm.get("name", "")), str(tm.get("awakened_name", ""))]
	elif kind == "npc":
		var nid: String = str(b.get("target_id", ""))
		var rk: int = mini(5, int(state.npc_ranks.get(nid, 0)) + 1)
		state.npc_ranks[nid] = rk
		var dcard: String = str(b.get("drop_card", ""))
		var got_c: bool = grant_card(state, dcard)
		var cname: String = str(db.strategy_cards_by_id.get(dcard, {}).get("name", "策略卡"))
		floats = ["好感 Rank %d" % rk]
		if got_c: floats.append("获得小卡【%s】" % cname)
		sub = "推杯换盏间聊透了新专筹备，顺手拿下珍贵行业小卡。"
		if nid == "kpop_base:npc_composer" and rk == 2 and not state.unlocked_genres.has("kpop_base:genre_dark_trap"):
			state.unlocked_genres.append("kpop_base:genre_dark_trap")
			unlock_b = "★ 永久解锁曲风【暗黑 Trap】！"
		elif nid == "kpop_base:npc_composer" and rk == 3 and not state.unlocked_genres.has("kpop_base:genre_hyperpop"):
			state.unlocked_genres.append("kpop_base:genre_hyperpop")
			unlock_b = "★ 永久解锁曲风【电子 Hyperpop】！"
		elif nid == "kpop_base:npc_editor" and rk == 2 and not state.unlocked_concepts.has("kpop_base:concept_quiet_luxury"):
			state.unlocked_concepts.append("kpop_base:concept_quiet_luxury")
			unlock_b = "★ 永久解锁概念【静谧高奢】！"
	elif kind == "flash_underdog":
		state.fandom += 1200
		add_all_fatigue(state, 8)
		grant_card(state, str(b.get("drop_card", "")))
		m_idxs = [0, 1, 2, 3]
		sub = "逆风时刻孤注一掷，入手一张翻盘底牌！"
		floats = ["死忠 +1,200", "入手逆风底牌卡"]
	else:
		state.public_pop += 2200
		state.hype_streak = mini(4, state.hype_streak + 1)
		add_all_fatigue(state, 6)
		m_idxs = [0, 2, 3]
		sub = "精准踩中全网热点挑战，播放量起飞！"
		floats = ["国民度 +2,200", "话题势头 +1"]

	state.phone_bubbles.remove_at(bubble_idx)
	state.phone_unread = state.phone_bubbles.size()
	var out_bg: String = "practice"
	var out_commute: bool = false
	var out_npc_id: String = ""
	if kind == "npc":
		var nid2: String = str(b.get("target_id", ""))
		var npc_cfg: Dictionary = db.npcs_by_id.get(nid2, {})
		out_bg = str(npc_cfg.get("scene_bg", "hongdae_street"))
		out_commute = true
		out_npc_id = nid2
	elif kind == "flash_underdog" or kind == "flash_gig":
		out_bg = "hongdae_street"
		out_commute = true
	return {
		"ok": true, "scene_kind": "phone_" + kind,
		"bg_key": out_bg, "use_commute": out_commute, "npc_id": out_npc_id,
		"title": "赴约 · " + str(b.get("sender", "")),
		"subtitle": sub, "emoji": "✦", "member_indices": m_idxs,
		"floats": floats, "unlock_banner": unlock_b
	}


static func end_prep_turn(db: KpopDataLoader, state: KpopRunState) -> String:
	if state.phase != "prep":
		return ""
	var banner: String = ""
	if state.has_solo_imbalance():
		state.controversy = mini(100, state.controversy + 6)
		for m in state.members:
			if not bool(m.get("is_player", false)):
				add_member_trust(m, -4)
		banner = "⚠ 毒唯互撕热帖：单人人气失衡，其他队友信任 -4、争议 +6！"

	var next_ap_pen: int = 0
	for m in state.members:
		if int(m.get("fatigue", 0)) >= 100:
			m["fatigue"] = 70
			next_ap_pen = 1
			banner = "⚠ %s 个人过劳崩溃！明日行程受阻 (-1 AP)，已安排强制休息。" % str(m.get("name", ""))
		if not bool(m.get("is_player", false)) and int(m.get("trust", 65)) <= 25:
			if str(m.get("id", "")) == "kpop_base:m2_dancer" and state.season >= 2:
				state.b_poach_active = true
				banner = "⚠ 紧急危机：主舞姜世莉信任跌破红线，B 社发来挖角意向！"

	if state.has_expansion("lounge_bar"):
		add_all_fatigue(state, -8)

	state.prep_days_left -= 1
	if state.prep_days_left <= 1:
		# 触发 D-DAY 回归出征仪式（而非冷冰冰直接进表单！）
		state.phase = "ceremony"
		var scfg: Dictionary = db.get_season_cfg(state.season)
		state.comeback = {
			"act": 1, "launched": false,
			"genre_id": state.unlocked_genres[0] if not state.unlocked_genres.is_empty() else "",
			"concept_id": state.unlocked_concepts[0] if not state.unlocked_concepts.is_empty() else "",
			"center_idx": 0, "slots_left": int(scfg.get("base_card_slots", 2)),
			"slots_expanded": false, "next_act_first_mult": 1.0, "active_first_mult": 1.0,
			"act2_boost": 1.0, "act2_choice": "", "encore_shield": false, "encore_pad": 0,
			"rival_nerf_pct": 0.0, "bonus_digital": 0.0, "bonus_sns": 0.0, "bonus_physical": 0.0,
			"bonus_broadcast": 0.0, "bonus_vote": 0.0, "mul_sns": 1.0, "mul_physical": 1.0,
			"combo": {}, "trend_hit": false, "fatigue_hit": false, "cards_played": []
		}
		state.recent_event_banner = "★★★ D-DAY 通行证已签发！准备出征 %s 回归舞台！★★★" % str(scfg.get("code", "Q1"))
	else:
		state.ap = maxi(1, state.get_ap_max(db) - next_ap_pen)
		state.ap_recovered_this_turn = 0
		state.commute_nap_used_today = false
		refresh_phone_bubbles(db, state)
		state.recent_event_banner = banner if banner != "" else ("新的一天（距回归 %d 天），手机收到 %d 条新消息！" % [state.prep_days_left, state.phone_unread])
	return state.recent_event_banner
