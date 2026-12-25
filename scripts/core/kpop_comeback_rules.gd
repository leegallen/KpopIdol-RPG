class_name KpopComebackRules
extends RefCounted

## 三幕打歌剧 · 纯整数加法计分（音乐实力 + 舞台表现 + 粉丝宣发 + 明牌加减项）

static func launch_act1_stage(db: KpopDataLoader, state: KpopRunState, genre_id: String, concept_id: String, center_idx: int) -> Dictionary:
	var cb: Dictionary = state.comeback
	cb["genre_id"] = genre_id
	cb["concept_id"] = concept_id
	cb["center_idx"] = clampi(center_idx, 0, state.members.size() - 1)
	cb["launched"] = true

	for i in range(state.members.size()):
		var m: Dictionary = state.members[i]
		if i == int(cb["center_idx"]):
			m["solo_pop"] = int(m.get("solo_pop", 25)) + 12
			KpopPrepRules.add_member_trust(m, 5)
		elif not bool(m.get("is_player", false)):
			KpopPrepRules.add_member_trust(m, -5)

	var g: Dictionary = db.genres_by_id.get(genre_id, {})
	var c: Dictionary = db.concepts_by_id.get(concept_id, {})
	state.controversy = clampi(state.controversy + int(g.get("controversy_add", 0)) + int(c.get("controversy_add", 0)), 0, 100)
	KpopPrepRules.add_all_fatigue(state, int(c.get("fatigue_delta", 0)))

	var floats: Array[String] = ["主打曲：%s × %s" % [str(g.get("name", "")), str(c.get("name", ""))]]
	var unlock_b: String = ""
	var combo: Dictionary = db.find_combo(genre_id, concept_id)
	cb["combo"] = combo
	if not combo.is_empty():
		var is_new: bool = state.mark_combo_discovered(str(combo.get("id", "")))
		unlock_b = "★ 绝妙组合【%s】+%d 分%s！" % [str(combo.get("title", "")), int(combo.get("flat_bonus", 400)), "（新图鉴点亮）" if is_new else ""]
		var eop: String = str(combo.get("extra_op", ""))
		var eval_i: int = int(combo.get("extra_val", 0))
		match eop:
			"add_music", "encore_relax": cb["bonus_music"] = int(cb["bonus_music"]) + eval_i
			"add_stage": cb["bonus_stage"] = int(cb["bonus_stage"]) + eval_i
			"add_promo": cb["bonus_promo"] = int(cb["bonus_promo"]) + eval_i
			"add_all":
				cb["bonus_music"] = int(cb["bonus_music"]) + eval_i
				cb["bonus_stage"] = int(cb["bonus_stage"]) + eval_i
				cb["bonus_promo"] = int(cb["bonus_promo"]) + eval_i

	cb["trend_hit"] = (state.current_trend_id != "" and (genre_id == state.current_trend_id or concept_id == state.current_trend_id))
	if bool(cb["trend_hit"]): floats.append("🔥 踩中当季风口 (+300)")
	cb["fatigue_hit"] = (state.last_genre_id != "" and genre_id == state.last_genre_id and concept_id == state.last_concept_id)
	if bool(cb["fatigue_hit"]): floats.append("⚠ 连季复读审美疲劳 (-300)")

	var ts: Dictionary = state.get_team_stats(int(cb["center_idx"]))
	var stage_req: float = 60.0 if state.season <= 2 else 72.0
	if state.is_member_awakened("kpop_base:m2_dancer"):
		stage_req -= 8.0
	if float(ts.get("team_stage", 0.0)) >= stage_req:
		cb["act2_bonus"] = int(cb.get("act2_bonus", 0)) + 200
		floats.append("🔥 传奇刀群舞直拍出圈！（第2幕冲刺额外 +200）")
	if state.is_team_spirit_active():
		floats.append("★ 团魂共鸣激活 (+400 分)")

	var cname: String = str(state.members[int(cb["center_idx"])].get("name", ""))
	return {
		"ok": true, "scene_kind": "stage_live",
		"bg_key": "stage", "use_commute": false,
		"title": "ON AIR · 回归初舞台 LIVE（Ending Fairy：%s）" % cname,
		"subtitle": "3… 2… 1… 霓虹聚光灯全开！全场应援海沸腾，新歌震撼首秀！",
		"emoji": "★", "member_indices": [0, 1, 2, 3],
		"floats": floats, "unlock_banner": unlock_b
	}


static func play_strategy_card(db: KpopDataLoader, state: KpopRunState, hand_idx: int) -> String:
	if hand_idx < 0 or hand_idx >= state.hand.size(): return "无效卡牌。"
	var cb: Dictionary = state.comeback
	var cur_act: int = int(cb.get("act", 0))
	if cur_act == 1 and not bool(cb.get("launched", false)):
		return "请先在后台定好曲目与 C 位登台初舞台。"
	var cid: String = state.hand[hand_idx]
	var card: Dictionary = db.strategy_cards_by_id.get(cid, {})
	if card.is_empty(): return "未知卡牌配置。"
	var ok_win: bool = false
	for w in (card.get("act_windows", []) as Array):
		if int(w) == cur_act: ok_win = true
	if not ok_win:
		return "【%s】仅限第 %s 幕使用，第 %d 幕自动禁用。" % [str(card.get("name", "")), str(card.get("act_windows", [])), cur_act]
	var cost_slots: int = int(card.get("cost_slots", 1))
	if int(cb.get("slots_left", 0)) < cost_slots: return "本场剩余策略卡额度不足！"
	var cost_funds: int = int(card.get("cost_funds", 0))
	if state.funds < cost_funds: return "资金不足 ₩%d。" % cost_funds

	state.funds -= cost_funds
	cb["slots_left"] = int(cb["slots_left"]) - cost_slots
	var mult: int = 2 if bool(cb.get("active_double", false)) else 1
	cb["active_double"] = false
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))

	# 性格底线联动：韩知夏痛恨假唱垫音与黑红炒作
	if cid == "kpop_base:card_dark_hype" or cid == "kpop_base:card_backing_track":
		var m1_check: Dictionary = state.get_member_by_id("kpop_base:m1_vocal")
		if not m1_check.is_empty():
			KpopPrepRules.add_member_trust(m1_check, -10)

	for ef_var in (card.get("effects", []) as Array):
		if not (ef_var is Dictionary): continue
		var ef: Dictionary = ef_var
		var op: String = str(ef.get("op", ""))
		var val: int = int(ef.get("value", 0))
		match op:
			"add_music": cb["bonus_music"] = int(cb["bonus_music"]) + val * mult
			"add_stage": cb["bonus_stage"] = int(cb["bonus_stage"]) + val * mult
			"add_promo": cb["bonus_promo"] = int(cb["bonus_promo"]) + val * mult
			"add_promo_spirit":
				var pv: int = int(ef.get("spirit", 700)) if state.is_team_spirit_active() else int(ef.get("base", 500))
				cb["bonus_promo"] = int(cb["bonus_promo"]) + pv * mult
			"add_act2_bonus": cb["act2_bonus"] = int(cb.get("act2_bonus", 0)) + val
			"add_fans": state.fans += val
			"add_funds": state.funds += val
			"add_fatigue": KpopPrepRules.add_all_fatigue(state, val)
			"add_controversy": state.controversy = clampi(state.controversy + val, 0, 100)
			"add_all_trust":
				for m in state.members: KpopPrepRules.add_member_trust(m, val)
			"add_member_trust":
				var tm: Dictionary = state.get_member_by_id(str(ef.get("member_id", "")))
				if not tm.is_empty(): KpopPrepRules.add_member_trust(tm, val)
			"nerf_rival": cb["rival_nerf"] = int(cb.get("rival_nerf", 0)) + val * mult
			"add_slots_once":
				if not bool(cb.get("slots_expanded", false)):
					cb["slots_expanded"] = true
					cb["slots_left"] = int(cb["slots_left"]) + val
			"set_next_act_double": cb["next_act_double"] = true
			"grant_encore_shield": cb["encore_shield"] = true
			"encore_safe_pad": cb["encore_pad"] = maxi(int(cb["encore_pad"]), val)
			"cond_vocal_music":
				var gv: int = int(ef.get("high", 600)) if float(ts.get("team_vocal", 0.0)) >= float(ef.get("threshold", 60)) else int(ef.get("low", 300))
				cb["bonus_music"] = int(cb["bonus_music"]) + gv * mult
			"cond_stage_bonus":
				var gs: int = int(ef.get("high", 900)) if float(ts.get("team_stage", 0.0)) >= float(ef.get("threshold", 55)) else int(ef.get("low", 300))
				cb["bonus_stage"] = int(cb["bonus_stage"]) + gs * mult

	state.hand.remove_at(hand_idx)
	(cb["cards_played"] as Array).append(cid)
	return ""


static func advance_comeback_act(state: KpopRunState) -> void:
	var cb: Dictionary = state.comeback
	var cur_act: int = int(cb.get("act", 1))
	cb["active_double"] = bool(cb.get("next_act_double", false))
	cb["next_act_double"] = false
	if cur_act == 1:
		cb["act"] = 2; state.phase = "act2"
	elif cur_act == 2:
		cb["act"] = 3; state.phase = "act3"


static func choose_act2_boost(state: KpopRunState, choice_key: String) -> void:
	var cb: Dictionary = state.comeback
	if str(cb.get("act2_choice", "")) != "": return
	cb["act2_choice"] = choice_key
	var extra_act2: int = int(cb.get("act2_bonus", 0))
	var fansite_rk: int = int(state.npc_ranks.get("kpop_base:npc_fansite", 0))
	match choice_key:
		"fansign":
			cb["bonus_promo"] = int(cb["bonus_promo"]) + 400 + fansite_rk * 100 + extra_act2
			state.fans += 1000
		"variety":
			cb["bonus_promo"] = int(cb["bonus_promo"]) + 500 + extra_act2
			state.fans += 1500
		"marketing":
			cb["bonus_stage"] = int(cb["bonus_stage"]) + 500 + extra_act2
			state.fans += 1200


static func compute_score_breakdown(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	# 100% 纯整数加法计分，零对数、零连乘黑盒！
	var cb: Dictionary = state.comeback
	var g: Dictionary = db.genres_by_id.get(str(cb.get("genre_id", "")), {})
	var c: Dictionary = db.concepts_by_id.get(str(cb.get("concept_id", "")), {})
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))

	# 1) 音乐实力 = 全团均Vocal × 20 + 曲风固定分 + 录音棚(+200) + 卡牌加分
	var music: int = int(round(float(ts["team_vocal"]) * 20.0)) + int(g.get("music_bonus", 200))
	if state.has_expansion("recording_booth"): music += 200
	if int(g.get("require_combo_penalty", 0)) > 0 and (cb.get("combo", {}) as Dictionary).is_empty():
		music -= int(g.get("require_combo_penalty", 200))
	music += int(cb.get("bonus_music", 0))
	music = clampi(music, 0, 3500)

	# 2) 舞台表现 = (全团Stage + 全团Charm) × 10 + 曲风/概念分 + 直拍厅(+200) + 卡牌加分
	var stage: int = int(round((float(ts["team_stage"]) + float(ts["team_charm"])) * 10.0))
	stage += int(g.get("stage_bonus", 0)) + int(c.get("stage_bonus", 100))
	if int(c.get("stage_req", 0)) > 0 and float(ts["team_stage"]) >= float(c.get("stage_req", 65)):
		stage += int(c.get("stage_req_bonus", 300))
	if state.has_expansion("dance_studio"): stage += 200
	stage += int(cb.get("bonus_stage", 0))
	stage = clampi(stage, 0, 3500)

	# 3) 粉丝宣发 = 粉丝 ÷ 10 (每100粉=+10分，封顶2500) + PD好感×150 + 曲风/概念分 + 中场与卡牌加分
	var pd_rk: int = int(state.npc_ranks.get("kpop_base:npc_tv_pd", 0))
	var fan_pts: int = mini(2500, int(state.fans / 10))
	var promo: int = fan_pts + pd_rk * 150 + int(g.get("promo_bonus", 0)) + int(c.get("promo_bonus", 0))
	promo += int(cb.get("bonus_promo", 0))
	promo = clampi(promo, 0, 3500)

	# 4) 明牌企划/状态加减项（全部直接相加，UI 逐条列给玩家看）
	var extras: Array[Dictionary] = []
	var extra_total: int = 0
	var combo: Dictionary = cb.get("combo", {})
	if not combo.is_empty():
		var cb_pts: int = int(combo.get("flat_bonus", 400))
		extras.append({"label": "★ 绝妙组合【%s】" % str(combo.get("title", "")), "val": cb_pts})
		extra_total += cb_pts
	if bool(cb.get("trend_hit", false)):
		extras.append({"label": "🔥 踩中当季风口", "val": 300})
		extra_total += 300
	if bool(cb.get("fatigue_hit", false)):
		extras.append({"label": "⚠ 连季复读审美疲劳", "val": -300})
		extra_total -= 300
	if state.is_team_spirit_active():
		extras.append({"label": "★ 团魂共鸣（全员金羁绊）", "val": 400})
		extra_total += 400
	var is_dark: bool = bool(g.get("is_dark", false)) or bool(c.get("is_dark", false))
	if state.controversy >= 50:
		var c_pts: int = 400 if is_dark else -300
		extras.append({"label": "🔥 黑红暗黑红利" if is_dark else "⚠ 黑红争议反噬", "val": c_pts})
		extra_total += c_pts

	var total: int = maxi(0, music + stage + promo + extra_total)

	# 宿敌三项与压制减分
	var scfg: Dictionary = db.get_season_cfg(state.season)
	var rbars_raw: Dictionary = scfg.get("rival_bars", {})
	var asc_add: int = state.ascension * 100
	var r_music: int = int(rbars_raw.get("music", 1000)) + asc_add
	var r_stage: int = int(rbars_raw.get("stage", 1000)) + asc_add
	var r_promo: int = int(rbars_raw.get("promo", 1000)) + asc_add
	var r_nerf: int = int(cb.get("rival_nerf", 0))
	var r_total: int = maxi(500, r_music + r_stage + r_promo - r_nerf)

	return {
		"bars": {"music": music, "stage": stage, "promo": promo},
		"extras": extras,
		"extra_total": extra_total,
		"total": total,
		"rival_bars": {"music": r_music, "stage": r_stage, "promo": r_promo},
		"rival_nerf": r_nerf,
		"rival_total": r_total
	}


static func resolve_act3_and_encore(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	var res: Dictionary = compute_score_breakdown(db, state)
	var player_total: int = int(res["total"])
	var rival_total: int = int(res["rival_total"])
	var won: bool = player_total >= rival_total
	var scfg: Dictionary = db.get_season_cfg(state.season)
	var cb: Dictionary = state.comeback
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))

	var encore_status: String = "skipped"
	var encore_note: String = "惜败宿敌，未触发安可（点亮逆风 underdog 翻盘状态，下季解锁逆风底牌！）。"
	if won:
		state.wins_count += 1; state.underdog = false
		state.funds += int(scfg.get("prize_win", 60000))
		state.fans += 2500 + state.season * 1000

		var min_req: float = float(scfg.get("encore_min_vocal", 42)) - float(cb.get("encore_pad", 0))
		var low_count: int = 0
		for m in state.members:
			if float(m.get("vocal", 45)) < min_req: low_count += 1
		var m1: Dictionary = state.get_member_by_id("kpop_base:m1_vocal")
		var m1_ready: bool = not m1.is_empty() and int(m1.get("trust", 65)) > 30

		if low_count == 0 or (low_count == 1 and m1_ready):
			var god_req: float = float(scfg.get("encore_god_vocal", 62)) - (5.0 if str((cb.get("combo", {}) as Dictionary).get("extra_op", "")) == "encore_relax" else 0.0)
			if int(cb.get("encore_pad", 0)) == 0 and float(ts["team_vocal"]) >= god_req:
				encore_status = "god"
				state.fans += 2500
				KpopPrepRules.add_member_trust(m1, 10)
				encore_note = "★★★ 全开麦吞 CD 封神直拍！额外吸粉 +2,500，韩知夏信任 +10！"
			elif low_count == 1 and m1_ready:
				encore_status = "saved_by_m1"
				encore_note = "大主唱韩知夏触发【铁肺救场】稳稳垫音，惊险过关零车祸！"
			else:
				encore_status = "pass"
				encore_note = "全员稳健全开麦完成一位安可，口碑持续上涨！"
		elif bool(cb.get("encore_shield", false)):
			encore_status = "shielded"
			encore_note = "安可出现破音险情，但【一键撤热搜】瞬间压下，全身而退！"
		else:
			encore_status = "crash"
			state.fans = maxi(500, state.fans - 1500)
			state.controversy = mini(100, state.controversy + 20)
			encore_note = "💥 全开麦安可破音车祸热搜！粉丝 -1,500，争议 +20。"
	else:
		state.underdog = true
		state.funds += int(scfg.get("prize_lose", 30000))
		state.fans += 1500

	state.last_genre_id = str(cb.get("genre_id", ""))
	state.last_concept_id = str(cb.get("concept_id", ""))
	var rec: Dictionary = {"season": state.season, "code": str(scfg.get("code", "")), "won": won, "total": player_total, "rival_total": rival_total, "bars": res["bars"], "rival_bars": res["rival_bars"], "encore_status": encore_status, "encore_note": encore_note}
	state.season_history.append(rec)
	cb["result"] = rec
	state.expansions_built_this_season = 0
	if state.season >= 4:
		state.final_ending = evaluate_q4_ending(state, rec)
		state.phase = "ending"
	else:
		state.phase = "season_end"
	return rec


static func get_next_transport_status(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	var next_tier: int = state.transport_tier + 1
	if next_tier > 2: return {"can_buy": false, "maxed": true, "reason": "已达顶配保姆车（6 AP）"}
	var cfg: Dictionary = db.get_transport_cfg(next_tier)
	var min_s: int = int(cfg.get("min_season_end", 1))
	var cost: int = int(cfg.get("cost", 75000))
	if int(state.meta_profile.get("runs_completed", 0)) > 0 and next_tier == 1: cost = int(cost / 2)
	if state.season < min_s: return {"can_buy": false, "maxed": false, "cfg": cfg, "cost": cost, "reason": "需完成 Q%d 后才开放渠道" % min_s}
	if state.funds < cost: return {"can_buy": false, "maxed": false, "cfg": cfg, "cost": cost, "reason": "资金不足 ₩%d" % cost}
	return {"can_buy": true, "maxed": false, "cfg": cfg, "cost": cost, "reason": ""}


static func buy_transport_upgrade(db: KpopDataLoader, state: KpopRunState) -> String:
	var st: Dictionary = get_next_transport_status(db, state)
	if not bool(st.get("can_buy", false)): return str(st.get("reason", "当前不可升级。"))
	state.funds -= int(st["cost"])
	state.transport_tier += 1
	return ""


static func buy_expansion(db: KpopDataLoader, state: KpopRunState, exp_id: String) -> String:
	if state.expansions_built_this_season >= 1: return "本季已完成 1 间施工，请下季再继续扩建。"
	if state.expansions.size() >= KpopRunState.EXPANSION_SLOT_LIMIT: return "工作室扩建槽位已满（整局限 %d 间）。" % KpopRunState.EXPANSION_SLOT_LIMIT
	if state.has_expansion(exp_id): return "该功能间已扩建。"
	var cost: int = int(db.expansions_by_id.get(exp_id, {}).get("cost", 65000))
	if state.funds < cost: return "资金不足 ₩%d。" % cost
	state.funds -= cost
	state.expansions.append(exp_id)
	state.expansions_built_this_season += 1
	return ""


static func advance_to_next_season(db: KpopDataLoader, state: KpopRunState) -> void:
	state.season += 1
	state.phase = "prep"
	state.prep_days_left = 5
	state.expansions_built_this_season = 0
	state.ap = state.get_ap_max(db)
	state.ap_recovered_this_turn = 0
	state.commute_nap_used_today = false
	KpopPrepRules.add_all_fatigue(state, -30)
	KpopPrepRules.roll_season_trends(db, state, state.season)
	KpopPrepRules.refresh_phone_bubbles(db, state)
	var scfg: Dictionary = db.get_season_cfg(state.season)
	state.recent_event_banner = "进入 %s【%s】！本季宿敌：%s" % [str(scfg.get("code", "")), str(scfg.get("title", "")), str(scfg.get("rival_name", ""))]


static func evaluate_q4_ending(state: KpopRunState, q4_rec: Dictionary) -> Dictionary:
	var ts: Dictionary = state.get_team_stats(0)
	var bars: Dictionary = q4_rec.get("bars", {})
	var won_q4: bool = bool(q4_rec.get("won", false))
	var encore_crash: bool = str(q4_rec.get("encore_status", "")) == "crash"
	var any_collapsed: bool = false
	for m in state.members:
		if not bool(m.get("is_player", false)) and int(m.get("trust", 65)) <= 15: any_collapsed = true

	var eid: String = "steady_evergreen"; var tier: String = "P2 · 温情常规结局"; var title: String = "实力派常青女团"
	var summary: String = "虽未在年末大赏压倒三大社巨头，但四名成员携手续约，在粉丝陪伴下继续发光。"
	if state.funds < -30000 and not won_q4:
		eid = "bad_bankrupt"; tier = "P0 · 崩盘坏结局"; title = "工作室破产解散"; summary = "连年高负债压垮了小工作室，四位女孩在告别舞台后各奔东西。"
	elif state.get_avg_trust() < 30.0 or any_collapsed:
		eid = "bad_disband"; tier = "P0 · 崩盘坏结局"; title = "人心涣散 · 退团解约"; summary = "信任崩塌与挖角风暴撕裂了团队，女团在舆论漩涡中遗憾解约。"
	elif state.controversy >= 80 and encore_crash:
		eid = "bad_cancelled"; tier = "P0 · 崩盘坏结局"; title = "全网封杀 · 塌房退圈"; summary = "极高争议叠加年末安可破音车祸引发全网抵制，演艺生涯被迫按下暂停键。"
	elif won_q4 and state.get_avg_trust() >= 70.0:
		eid = "t0_daesang_empress"; tier = "P1 · T0 殿堂真结局"; title = "年度总大赏 · 时代女帝"; summary = "草根小团从地下室一路杀穿三大传统巨头，四人在年末颁奖礼相拥捧起年度大赏！"
	elif int(bars.get("music", 0)) >= 2400 and float(ts["team_vocal"]) >= 75.0:
		eid = "t0_vocal_legend"; tier = "P1 · T0 殿堂真结局"; title = "音源传奇 · 艺术家女团"; summary = "凭借教科书级全开麦唱功与屠榜金曲，成为全年龄段传唱的音源神话！"
	elif int(bars.get("stage", 0)) >= 2400 and float(ts["team_stage"]) >= 75.0:
		eid = "t0_coachella_world"; tier = "P1 · T0 殿堂真结局"; title = "科切拉封神 · 世界巡演霸主"; summary = "刀群舞直拍与海外舞台刷新历史，受邀压轴科切拉开启全球体育场巡演！"
	elif int(bars.get("promo", 0)) >= 2600 and state.controversy >= 50:
		eid = "t0_million_dark"; tier = "P1 · T0 殿堂真结局"; title = "百万初动 · 暗黑概念女帝"; summary = "在黑红风暴中铸就无可撼动的粉丝帝国，百万销量写进韩娱史册！"
	elif int(bars.get("promo", 0)) >= 2600 and float(ts["team_charm"]) >= 75.0:
		eid = "t0_national_icon"; tier = "P1 · T0 殿堂真结局"; title = "全民顶流 · 时代 Icon"; summary = "从综艺名场面到高奢全球代言，成为当之无愧的时代第一女团！"
	elif state.fans >= 18000:
		eid = "p2_cult_tour"; tier = "P2 · 温情常规结局"; title = "口碑神团 · 场场售罄巡演"; summary = "独特审美与庞大粉丝群支撑你们场场售罄，活成了最自由的女团。"
	elif state.has_solo_imbalance():
		eid = "p2_peaceful_solo"; tier = "P2 · 温情常规结局"; title = "各自璀璨 · 和平单飞转型"; summary = "成员间人气差距拉大后，你们选择在顶峰体面单飞不解散，各自绽放。"

	var epilogues: Array[String] = []
	for m in state.members:
		if bool(m.get("is_player", false)): continue
		var mid: String = str(m.get("id", ""))
		var aw: bool = state.is_member_awakened(mid)
		epilogues.append("• %s（信任 %d · %s）：%s" % [
			str(m.get("name", "")), int(m.get("trust", 65)),
			"★ 金羁绊觉醒「%s」" % str(m.get("awakened_name", "")) if aw else "携手同行",
			"在队长陪伴下跨越心魔，成为彼此最可靠的舞台后背。" if aw else "结束了这一年的磨砺，期待下一季继续并肩。"
		])
	state.record_hall_of_fame(eid, title, int(q4_rec.get("total", 0)))
	return {"id": eid, "tier": tier, "title": title, "summary": summary, "epilogues": epilogues}
