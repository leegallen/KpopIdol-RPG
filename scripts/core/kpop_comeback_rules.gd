class_name KpopComebackRules
extends RefCounted

## 三幕打歌剧、五维计分、性格底线信任联动、团魂共鸣光环与季末锁档升级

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
			KpopPrepRules.add_member_trust(m, 6)
		elif not bool(m.get("is_player", false)):
			KpopPrepRules.add_member_trust(m, -4)

	var g: Dictionary = db.genres_by_id.get(genre_id, {})
	var c: Dictionary = db.concepts_by_id.get(concept_id, {})
	state.controversy = clampi(state.controversy + int(g.get("controversy_add", 0)) + int(c.get("controversy_add", 0)), 0, 100)
	KpopPrepRules.add_all_fatigue(state, int(c.get("stress_delta", 0)))
	if int(c.get("hype_bonus", 0)) > 0:
		state.hype_streak = mini(4, state.hype_streak + int(c.get("hype_bonus", 0)))

	var floats: Array[String] = ["主打曲：%s × %s" % [str(g.get("name", "")), str(c.get("name", ""))]]
	var unlock_b: String = ""
	var combo: Dictionary = db.find_combo(genre_id, concept_id)
	cb["combo"] = combo
	if not combo.is_empty():
		var is_new: bool = state.mark_combo_discovered(str(combo.get("id", "")))
		unlock_b = "★ 绝妙组合【%s】%s！" % [str(combo.get("title", "")), "（新图鉴点亮）" if is_new else ""]
		var eop: String = str(combo.get("extra_op", ""))
		var eval_f: float = float(combo.get("extra_val", 0.0))
		match eop:
			"add_broadcast": cb["bonus_broadcast"] = float(cb["bonus_broadcast"]) + eval_f
			"add_hype": state.hype_streak = mini(4, state.hype_streak + int(eval_f))
			"mul_sns": cb["mul_sns"] = float(cb["mul_sns"]) * eval_f
			"add_sns": cb["bonus_sns"] = float(cb["bonus_sns"]) + eval_f
			"add_digital": cb["bonus_digital"] = float(cb["bonus_digital"]) + eval_f
			"add_physical": cb["bonus_physical"] = float(cb["bonus_physical"]) + eval_f
			"mul_physical": cb["mul_physical"] = float(cb["mul_physical"]) * eval_f
			"encore_relax": cb["bonus_digital"] = float(cb["bonus_digital"]) + 180.0
			"add_all":
				for bk in ["bonus_digital", "bonus_sns", "bonus_physical", "bonus_broadcast", "bonus_vote"]:
					cb[bk] = float(cb[bk]) + eval_f

	cb["trend_hit"] = (state.current_trend_id != "" and (genre_id == state.current_trend_id or concept_id == state.current_trend_id))
	if bool(cb["trend_hit"]): floats.append("🔥 踩中当季风口 (+15%)")
	cb["fatigue_hit"] = (state.last_genre_id != "" and genre_id == state.last_genre_id and concept_id == state.last_concept_id)
	if bool(cb["fatigue_hit"]): floats.append("⚠ 连季复读审美疲劳 (×0.85)")

	var ts: Dictionary = state.get_team_stats(int(cb["center_idx"]))
	var stage_req: float = 62.0 if state.season <= 2 else 74.0
	if state.is_member_awakened("kpop_base:m2_dancer"):
		stage_req -= 8.0
	if float(ts.get("team_stage", 0.0)) >= stage_req:
		cb["act2_boost"] = maxf(float(cb["act2_boost"]), 1.25)
		state.hype_streak = mini(4, state.hype_streak + 1)
		floats.append("🔥 传奇刀群舞直拍出圈！")
	if state.is_team_spirit_active():
		floats.append("★ 团魂共鸣激活 (+6% 总分)")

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
	var mult: float = float(cb.get("active_first_mult", 1.0))
	cb["active_first_mult"] = 1.0
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))

	# 性格底线精准联动（《大侠立志传》味！）：韩知夏痛恨垫音假唱与黑红炒作
	if cid == "kpop_base:card_dark_hype" or cid == "kpop_base:card_backing_track":
		var m1_check: Dictionary = state.get_member_by_id("kpop_base:m1_vocal")
		if not m1_check.is_empty():
			KpopPrepRules.add_member_trust(m1_check, -10)

	for ef_var in (card.get("effects", []) as Array):
		if not (ef_var is Dictionary): continue
		var ef: Dictionary = ef_var
		var op: String = str(ef.get("op", ""))
		var val: float = float(ef.get("value", 0.0))
		match op:
			"mul_sns": cb["mul_sns"] = float(cb["mul_sns"]) * (1.0 + (val - 1.0) * mult)
			"add_sns": cb["bonus_sns"] = float(cb["bonus_sns"]) + val * mult
			"add_physical": cb["bonus_physical"] = float(cb["bonus_physical"]) + val * mult
			"add_digital": cb["bonus_digital"] = float(cb["bonus_digital"]) + val * mult
			"add_broadcast": cb["bonus_broadcast"] = float(cb["bonus_broadcast"]) + val * mult
			"add_vote": cb["bonus_vote"] = float(cb["bonus_vote"]) + val * mult
			"add_vote_scaled":
				var tw_scale: float = 1.25 if state.is_team_spirit_active() else (0.8 + 0.3 * (state.get_avg_trust() / 100.0))
				cb["bonus_vote"] = float(cb["bonus_vote"]) + val * tw_scale * mult
			"add_hype": state.hype_streak = mini(4, state.hype_streak + int(val))
			"add_funds": state.funds += int(val)
			"add_stress": KpopPrepRules.add_all_fatigue(state, int(val))
			"add_controversy": state.controversy = clampi(state.controversy + int(val), 0, 100)
			"add_all_morale":
				for m in state.members: KpopPrepRules.add_member_trust(m, int(val))
			"add_member_morale":
				var tm: Dictionary = state.get_member_by_id(str(ef.get("member_id", "")))
				if not tm.is_empty(): KpopPrepRules.add_member_trust(tm, int(val))
			"set_act2_boost": cb["act2_boost"] = maxf(float(cb["act2_boost"]), val)
			"nerf_rival_pct": cb["rival_nerf_pct"] = minf(0.25, float(cb["rival_nerf_pct"]) + val)
			"add_slots_once":
				if not bool(cb.get("slots_expanded", false)):
					cb["slots_expanded"] = true
					cb["slots_left"] = int(cb["slots_left"]) + int(val)
			"set_next_act_first_mult": cb["next_act_first_mult"] = maxf(float(cb["next_act_first_mult"]), val)
			"grant_encore_shield": cb["encore_shield"] = true
			"encore_safe_pad": cb["encore_pad"] = maxi(int(cb["encore_pad"]), int(val))
			"cond_vocal_digital":
				var gv: float = float(ef.get("high", 550.0)) if float(ts.get("team_vocal", 0.0)) >= float(ef.get("threshold", 58.0)) else float(ef.get("low", 280.0))
				cb["bonus_digital"] = float(cb["bonus_digital"]) + gv * mult
			"cond_stage_sns":
				var gs: float = float(ef.get("high", 850.0)) if float(ts.get("team_stage", 0.0)) >= float(ef.get("threshold", 56.0)) else float(ef.get("low", 220.0))
				cb["bonus_sns"] = float(cb["bonus_sns"]) + gs * mult

	state.hand.remove_at(hand_idx)
	(cb["cards_played"] as Array).append(cid)
	return ""


static func advance_comeback_act(state: KpopRunState) -> void:
	var cb: Dictionary = state.comeback
	var cur_act: int = int(cb.get("act", 1))
	cb["active_first_mult"] = float(cb.get("next_act_first_mult", 1.0))
	cb["next_act_first_mult"] = 1.0
	if cur_act == 1:
		cb["act"] = 2; state.phase = "act2"
	elif cur_act == 2:
		cb["act"] = 3; state.phase = "act3"


static func choose_act2_boost(state: KpopRunState, choice_key: String) -> void:
	var cb: Dictionary = state.comeback
	if str(cb.get("act2_choice", "")) != "": return
	cb["act2_choice"] = choice_key
	var boost: float = float(cb.get("act2_boost", 1.0))
	var fansite_rk: int = int(state.npc_ranks.get("kpop_base:npc_fansite", 0))
	match choice_key:
		"fansign":
			cb["mul_physical"] = float(cb["mul_physical"]) * (1.28 + 0.08 * float(fansite_rk)) * boost
			state.fandom += int(round(900.0 * boost))
		"variety":
			cb["bonus_broadcast"] = float(cb["bonus_broadcast"]) + 280.0 * boost
			state.public_pop += int(round(1600.0 * boost))
		"marketing":
			cb["bonus_sns"] = float(cb["bonus_sns"]) + 280.0 * boost
			state.hype_streak = mini(4, state.hype_streak + 1)


static func _log_scale(x: int) -> float:
	return clampf(log(maxf(1000.0, float(x)) / 1000.0) / log(10.0), 0.0, 3.5)


static func compute_five_bars(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	var cb: Dictionary = state.comeback
	var g: Dictionary = db.genres_by_id.get(str(cb.get("genre_id", "")), {})
	var c: Dictionary = db.concepts_by_id.get(str(cb.get("concept_id", "")), {})
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))

	var b_tier: float = float(g.get("base_coef", 1.02)) + (0.08 if state.has_expansion("recording_booth") else 0.0)
	var b_combo: float = float((cb.get("combo", {}) as Dictionary).get("coef_bonus", 0.0))
	var b_trend: float = 0.15 if bool(cb.get("trend_hit", false)) else 0.0
	var m_fatigue: float = 0.85 if bool(cb.get("fatigue_hit", false)) else 1.0
	var q_song: float = (b_tier + b_combo + b_trend) * 1.12 * m_fatigue

	var bias: Dictionary = g.get("bias", {})
	var is_dark: bool = str(cb.get("concept_id", "")) == "kpop_base:concept_dark_fairy" or str(cb.get("genre_id", "")) == "kpop_base:genre_dark_trap"
	var m_cont: float = 1.0 if (is_dark or state.controversy <= 40) else maxf(0.75, 1.0 - float(state.controversy - 40) * 0.0045)

	var dig_cur: float = minf(1625.0, 12.5 * float(ts["team_vocal"]) * q_song * float(bias.get("digital", 1.0))) * m_cont
	if bool(g.get("require_combo_for_digital", false)) and (cb.get("combo", {}) as Dictionary).is_empty(): dig_cur *= 0.90
	var dig_cap: float = 2650.0 if state.is_member_awakened("kpop_base:m1_vocal") else 2500.0
	var digital: int = int(round(minf(dig_cap, dig_cur + minf(875.0, 270.0 * _log_scale(state.public_pop)) + float(cb.get("bonus_digital", 0.0)))))

	var sns_mult: float = float(cb.get("mul_sns", 1.0)) * (1.10 if state.has_expansion("dance_studio") else 1.0)
	if int(c.get("stage_req", 0)) > 0 and float(ts["team_stage"]) >= float(c.get("stage_req", 65)): sns_mult *= float(c.get("sns_req_bonus", 1.25))
	var sns_cur: float = minf(1680.0, 12.5 * (0.55 * float(ts["team_stage"]) + 0.45 * float(ts["team_charm"])) * q_song * float(bias.get("sns", 1.0)) * (1.0 + 0.12 * float(state.hype_streak))) * sns_mult
	var sns: int = int(round(minf(2400.0, sns_cur + minf(720.0, 220.0 * _log_scale(state.public_pop + state.fandom)) + float(cb.get("bonus_sns", 0.0)))))

	var phy_mult: float = float(cb.get("mul_physical", 1.0)) * float(c.get("physical_bonus", 1.0))
	if is_dark and state.controversy > 0: phy_mult *= (1.0 + float(state.controversy) * 0.003)
	var physical: int = int(round(minf(2100.0, minf(1260.0, 620.0 * q_song * float(bias.get("physical", 1.0)) * phy_mult) + minf(840.0, 270.0 * _log_scale(state.fandom)) + float(cb.get("bonus_physical", 0.0)))))

	var pd_rk: int = int(state.npc_ranks.get("kpop_base:npc_tv_pd", 0))
	var broadcast: int = int(round(minf(1500.0, minf(975.0, 325.0 * _log_scale(state.public_pop)) * float(bias.get("broadcast", 1.0)) + 105.0 * float(pd_rk) + float(cb.get("bonus_broadcast", 0.0)))))

	var trust_scale: float = 1.15 if state.is_team_spirit_active() else (0.75 + 0.30 * (state.get_avg_trust() / 100.0))
	var vote: int = int(round(minf(1500.0, 420.0 * _log_scale(state.fandom) * trust_scale + float(cb.get("bonus_vote", 0.0)))))

	var total: int = digital + sns + physical + broadcast + vote
	if state.is_team_spirit_active():
		total = int(round(float(total) * 1.06))

	var scfg: Dictionary = db.get_season_cfg(state.season)
	var mult_r: float = (1.0 + float(state.ascension) * 0.04) * (1.0 - float(cb.get("rival_nerf_pct", 0.0)))
	var rbars_raw: Dictionary = scfg.get("rival_bars", {})
	var rbars: Dictionary = {}
	var r_total: int = 0
	for k in ["digital", "sns", "physical", "broadcast", "vote"]:
		var rv: int = int(round(float(rbars_raw.get(k, 500)) * mult_r))
		rbars[k] = rv
		r_total += rv
	return {"bars": {"digital": digital, "sns": sns, "physical": physical, "broadcast": broadcast, "vote": vote}, "total": total, "rival_bars": rbars, "rival_total": r_total, "q_song": q_song}


static func resolve_act3_and_encore(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	var res: Dictionary = compute_five_bars(db, state)
	var player_total: int = int(res["total"])
	var rival_total: int = int(res["rival_total"])
	var won: bool = player_total >= rival_total
	var scfg: Dictionary = db.get_season_cfg(state.season)
	var cb: Dictionary = state.comeback
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))

	var encore_status: String = "skipped"
	var encore_note: String = "惜败宿敌，未触发安可（点亮逆风 underdog 翻盘状态！）。"
	if won:
		state.wins_count += 1; state.underdog = false
		state.funds += int(scfg.get("prize_win", 55000))
		state.fandom += int(round(float(player_total) * 1.6))
		state.public_pop += int(round(float(player_total) * 2.2))
		state.hype_streak = mini(4, state.hype_streak + 1)

		var min_req: float = float(scfg.get("encore_min_vocal", 42)) - float(cb.get("encore_pad", 0))
		var low_count: int = 0
		for m in state.members:
			if float(m.get("vocal", 45)) < min_req: low_count += 1
		var m1: Dictionary = state.get_member_by_id("kpop_base:m1_vocal")
		var m1_ready: bool = not m1.is_empty() and int(m1.get("trust", 65)) > 25

		if low_count == 0 or (low_count == 1 and m1_ready):
			var god_req: float = float(scfg.get("encore_god_vocal", 62)) - (5.0 if str((cb.get("combo", {}) as Dictionary).get("extra_op", "")) == "encore_relax" else 0.0)
			if int(cb.get("encore_pad", 0)) == 0 and float(ts["team_vocal"]) >= god_req:
				encore_status = "god"
				state.public_pop = int(round(float(state.public_pop) * 1.25))
				state.hype_streak = mini(4, state.hype_streak + 1)
				KpopPrepRules.add_member_trust(m1, 10)
				encore_note = "★★★ 全开麦吞 CD 封神直拍！国民度 +25%，韩知夏信任 +10！"
			elif low_count == 1 and m1_ready:
				encore_status = "saved_by_m1"
				encore_note = "大主唱韩知夏触发【铁肺救场】稳稳垫音，惊险过关零车祸！"
			else:
				encore_status = "pass"
				encore_note = "全员稳健全开麦完成一位安可，口碑持续上涨！"
		elif bool(cb.get("encore_shield", false)):
			encore_status = "shielded"
			encore_note = "安可出现破音险情，但【一键公关撤热搜】瞬间压下，全身而退！"
		else:
			encore_status = "crash"
			state.public_pop = int(round(float(state.public_pop) * 0.85))
			state.controversy = mini(100, state.controversy + 20)
			state.hype_streak = 0
			encore_note = "💥 全开麦安可破音车祸热搜！国民度 -15%，争议 +20，势头清零。"
	else:
		state.underdog = true
		state.funds += int(scfg.get("prize_lose", 25000))
		state.fandom += int(round(float(player_total) * 0.9))
		state.public_pop += int(round(float(player_total) * 1.0))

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
	KpopPrepRules.add_all_fatigue(state, -24)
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
	var summary: String = "虽未在年末大赏压倒三大社巨头，但四名成员携手续约，在稳固口碑陪伴下继续发光。"
	if state.funds < -30000 and not won_q4:
		eid = "bad_bankrupt"; tier = "P0 · 崩盘坏结局"; title = "工作室破产解散"; summary = "连年高负债压垮了小工作室，四位女孩在告别舞台后各奔东西。"
	elif state.get_avg_trust() < 30.0 or any_collapsed:
		eid = "bad_disband"; tier = "P0 · 崩盘坏结局"; title = "人心涣散 · 退团解约"; summary = "信任崩塌与挖角风暴撕裂了团队，女团在舆论漩涡中遗憾解约。"
	elif state.controversy >= 90 and encore_crash:
		eid = "bad_cancelled"; tier = "P0 · 崩盘坏结局"; title = "全网封杀 · 塌房退圈"; summary = "极高争议叠加年末安可破音车祸引发全网抵制，演艺生涯被迫按下暂停键。"
	elif won_q4 and state.get_avg_trust() >= 70.0:
		eid = "t0_daesang_empress"; tier = "P1 · T0 殿堂真结局"; title = "年度总大赏 · 时代女帝"; summary = "草根小团从地下室一路杀穿三大传统巨头，四人在年末颁奖礼相拥捧起年度大赏！"
	elif int(bars.get("digital", 0)) >= 2100 and float(ts["team_vocal"]) >= 76.0:
		eid = "t0_vocal_legend"; tier = "P1 · T0 殿堂真结局"; title = "国民音源传奇 · 艺术家女团"; summary = "凭借教科书级全开麦唱功与屠榜金曲，成为全年龄段传唱的国民音源神话！"
	elif int(bars.get("sns", 0)) >= 2000 and float(ts["team_stage"]) >= 76.0:
		eid = "t0_coachella_world"; tier = "P1 · T0 殿堂真结局"; title = "科切拉封神 · 世界巡演霸主"; summary = "刀群舞直拍与海外 MV 刷新历史，受邀压轴科切拉开启全球体育场巡演！"
	elif int(bars.get("physical", 0)) >= 1800 and state.fandom >= 30000:
		eid = "t0_million_dark"; tier = "P1 · T0 殿堂真结局"; title = "百万初动 · 暗黑概念女帝"; summary = "死忠帝国无人能撼动，百万初动实体销量写进韩娱史册！"
	elif int(bars.get("broadcast", 0)) >= 1200 and float(ts["team_charm"]) >= 76.0:
		eid = "t0_national_icon"; tier = "P1 · T0 殿堂真结局"; title = "全民顶流 · 时代 Icon"; summary = "从综艺名场面到高奢全球代言，成为当之无愧的国民第一女团！"
	elif state.fandom >= 20000 and state.public_pop < 25000:
		eid = "p2_cult_tour"; tier = "P2 · 温情常规结局"; title = "小众口碑神团 · 铁粉巡演"; summary = "独特审美支撑你们场场售罄，活成了最自由的女团。"
	elif state.has_solo_imbalance():
		eid = "p2_peaceful_solo"; tier = "P2 · 温情常规结局"; title = "各自璀璨 · 和平单飞转型"; summary = "成员间人气差距拉大后，你们选择在顶峰体面单飞不解散，各自绽放。"

	var epilogues: Array[String] = []
	for m in state.members:
		if bool(m.get("is_player", false)): continue
		var mid: String = str(m.get("id", ""))
		var aw: bool = state.is_member_awakened(mid)
		epilogues.append("• %s（信任 %d · %s）：%s" % [
			str(m.get("name", "")), int(m.get("trust", 65)),
			"★ 结缘觉醒「%s」" % str(m.get("awakened_name", "")) if aw else "携手同行",
			"在队长陪伴下跨越心魔，成为彼此最可靠的舞台后背。" if aw else "结束了这一年的磨砺，期待下一季继续并肩。"
		])
	state.record_hall_of_fame(eid, title, int(q4_rec.get("total", 0)))
	return {"id": eid, "tier": tier, "title": title, "summary": summary, "epilogues": epilogues}
