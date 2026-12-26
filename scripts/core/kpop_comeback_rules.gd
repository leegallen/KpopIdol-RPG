class_name KpopComebackRules
extends RefCounted

## 三幕打歌剧 · 开罗式新歌存钱罐 + 纯整数加法计分

static func launch_act1_stage(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	# 曲目/概念/C位已在制作期立项锁定，登台直接检验刀群舞直拍出圈并开演！
	var cb: Dictionary = state.comeback
	cb["launched"] = true
	var sp: Dictionary = state.song_project
	var g: Dictionary = db.genres_by_id.get(str(cb.get("genre_id", "")), {})
	var c: Dictionary = db.concepts_by_id.get(str(cb.get("concept_id", "")), {})

	var floats: Array[String] = ["主打曲：%s × %s" % [str(g.get("name", "")), str(c.get("name", ""))]]
	floats.append("制作期攒分：音乐 %d · 舞台 %d · 宣发 %d" % [int(sp.get("music", 0)), int(sp.get("stage", 0)), int(sp.get("promo", 0))])
	var unlock_b: String = ""
	var combo: Dictionary = cb.get("combo", {})
	if not combo.is_empty():
		unlock_b = "★ 绝妙组合【%s】+%d 分！" % [str(combo.get("title", "")), int(combo.get("flat_bonus", 400))]

	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))
	var stage_req: float = 60.0 if state.season <= 2 else 72.0
	if state.is_member_awakened("kpop_base:m2_dancer"):
		stage_req -= 8.0
	if float(ts.get("team_stage", 0.0)) >= stage_req:
		cb["act2_bonus"] = int(cb.get("act2_bonus", 0)) + 200
		floats.append("🔥 传奇刀群舞直拍出圈！（第2幕冲刺额外 +200）")
	if state.is_team_spirit_active():
		floats.append("★ 团魂共鸣激活 (+400 分)")

	var cname: String = str(state.members[clampi(int(cb.get("center_idx", 0)), 0, state.members.size() - 1)].get("name", ""))
	return {
		"ok": true, "scene_kind": "stage_live",
		"bg_key": "stage", "use_commute": false,
		"title": "ON AIR · 回归初舞台 LIVE（结尾妖精：%s）" % cname,
		"subtitle": "3… 2… 1… 霓虹聚光灯全开！带着 3 周打磨的主打歌震撼首秀！",
		"emoji": "★", "member_indices": [0, 1, 2, 3],
		"floats": floats, "unlock_banner": unlock_b
	}


static func play_strategy_card(db: KpopDataLoader, state: KpopRunState, hand_idx: int) -> String:
	if hand_idx < 0 or hand_idx >= state.hand.size(): return "无效卡牌。"
	var cb: Dictionary = state.comeback
	var cur_act: int = int(cb.get("act", 0))
	if cur_act == 1 and not bool(cb.get("launched", false)):
		return "请先点「ON AIR · 登台开唱」完成初舞台。"
	var cid: String = state.hand[hand_idx]
	var card: Dictionary = db.strategy_cards_by_id.get(cid, {})
	if card.is_empty(): return "未知卡牌配置。"
	var ok_win: bool = false
	for w in (card.get("act_windows", []) as Array):
		if int(w) == cur_act: ok_win = true
	if not ok_win:
		return "【%s】仅限打歌第 %s 周使用，第 %d 周不可打出。" % [str(card.get("name", "")), str(card.get("act_windows", [])), cur_act]
	var cost_slots: int = int(card.get("cost_slots", 1))
	if int(cb.get("slots_left", 0)) < cost_slots: return "本场剩余策略卡额度不足！"
	var cost_funds: int = int(card.get("cost_funds", 0))
	if state.funds < cost_funds: return "资金不足 ₩%d。" % cost_funds

	state.funds -= cost_funds
	cb["slots_left"] = int(cb["slots_left"]) - cost_slots
	var mult: int = 2 if bool(cb.get("active_double", false)) else 1
	cb["active_double"] = false
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))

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


static func advance_comeback_act(state: KpopRunState, db: KpopDataLoader = null) -> void:
	var cb: Dictionary = state.comeback
	var cur_act: int = int(cb.get("act", 1))
	cb["active_double"] = bool(cb.get("next_act_double", false))
	cb["next_act_double"] = false
	if cur_act == 1 or cur_act == 2:
		state.current_week = mini(state.current_week + 1, KpopRunState.MAX_WEEKS)
		if state.sync_season_from_week() and db != null:
			KpopPrepRules.roll_season_trends(db, state, state.season)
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
	# 开罗式存钱罐 + 纯整数加法：每项 = 制作期攒出来的歌曲分 + 团队底盘 + 临场策略卡
	var cb: Dictionary = state.comeback
	var sp: Dictionary = state.song_project
	var g: Dictionary = db.genres_by_id.get(str(cb.get("genre_id", sp.get("genre_id", ""))), {})
	var c: Dictionary = db.concepts_by_id.get(str(cb.get("concept_id", sp.get("concept_id", ""))), {})
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", sp.get("center_idx", 0))))

	var music: int = int(sp.get("music", 0)) + int(round(float(ts["team_vocal"]) * 10.0)) + int(cb.get("bonus_music", 0))
	music = clampi(music, 0, 3500)

	var stage: int = int(sp.get("stage", 0)) + int(round(float(ts["team_stage"]) * 10.0)) + int(cb.get("bonus_stage", 0))
	stage = clampi(stage, 0, 3500)

	var pd_rk: int = int(state.npc_ranks.get("kpop_base:npc_tv_pd", 0))
	var fan_pts: int = mini(2500, int(state.fans / 10))
	var promo: int = int(sp.get("promo", 0)) + fan_pts + pd_rk * 150 + int(cb.get("bonus_promo", 0))
	promo = clampi(promo, 0, 3500)

	var extras: Array[Dictionary] = []
	var extra_total: int = 0
	var combo: Dictionary = cb.get("combo", sp.get("combo", {}))
	if not combo.is_empty():
		var cb_pts: int = int(combo.get("flat_bonus", 400))
		extras.append({"label": "★ 绝妙组合【%s】" % str(combo.get("title", "")), "val": cb_pts})
		extra_total += cb_pts
	if bool(cb.get("trend_hit", sp.get("trend_hit", false))):
		extras.append({"label": "🔥 踩中当季风口", "val": 300})
		extra_total += 300
	if bool(cb.get("fatigue_hit", sp.get("fatigue_hit", false))):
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

	var chart_s: int = int(cb.get("chart_season", state.season))
	var scfg: Dictionary = db.get_season_cfg(chart_s)
	var rbars_raw: Dictionary = scfg.get("rival_bars", {})
	var asc_add: int = state.ascension * 100
	var r_music: int = int(rbars_raw.get("music", 1000)) + asc_add
	var r_stage: int = int(rbars_raw.get("stage", 1000)) + asc_add
	var r_promo: int = int(rbars_raw.get("promo", 1000)) + asc_add
	var r_nerf: int = int(cb.get("rival_nerf", 0))
	var r_total: int = maxi(500, r_music + r_stage + r_promo - r_nerf)

	return {
		"bars": {"music": music, "stage": stage, "promo": promo},
		"extras": extras, "extra_total": extra_total, "total": total,
		"rival_bars": {"music": r_music, "stage": r_stage, "promo": r_promo},
		"rival_nerf": r_nerf, "rival_total": r_total
	}


static func resolve_act3_and_encore(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	var res: Dictionary = compute_score_breakdown(db, state)
	var player_total: int = int(res["total"])
	var cb: Dictionary = state.comeback
	var chart_s: int = int(cb.get("chart_season", state.season))
	var scfg: Dictionary = db.get_season_cfg(chart_s)
	var ts: Dictionary = state.get_team_stats(int(cb.get("center_idx", 0)))
	var asc_add: int = state.ascension * 300
	var r_nerf: int = int(cb.get("rival_nerf", 0))

	# 构造本期打歌节目完整 TOP 6 排行榜（5 组同档期活跃艺人 + 我方女团，按总分降序排列）
	var entries: Array[Dictionary] = []
	var headliner_score: int = int(res["rival_total"])
	for raw in (scfg.get("chart_entries", []) as Array):
		if not (raw is Dictionary): continue
		var d: Dictionary = raw
		var is_hl: bool = bool(d.get("is_headliner", false))
		var sc_v: int = int(d.get("score", 2000)) + asc_add - (r_nerf if is_hl else 0)
		if is_hl: headliner_score = maxi(500, sc_v)
		entries.append({"name": str(d.get("name", "")), "score": maxi(500, sc_v), "is_player": false, "is_headliner": is_hl})
	entries.append({"name": "★ %s（我方）" % state.group_name, "score": player_total, "is_player": true, "is_headliner": false})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) == int(b["score"]): return bool(a["is_player"])
		return int(a["score"]) > int(b["score"])
	)

	var player_rank: int = entries.size()
	for i in range(entries.size()):
		entries[i]["rank"] = i + 1
		if bool(entries[i]["is_player"]):
			player_rank = i + 1

	var won: bool = (player_rank == 1)
	var prize_paid: int = 0
	var fans_gained: int = 0
	var encore_status: String = "skipped"
	var encore_note: String = ""

	if player_rank == 1:
		state.wins_count += 1; state.underdog = false
		prize_paid = int(scfg.get("prize_win", 65000))
		fans_gained = 2500 + state.season * 1000
		state.funds += prize_paid; state.fans += fans_gained

		var min_req: float = float(scfg.get("encore_min_vocal", 42)) - float(cb.get("encore_pad", 0))
		var low_count: int = 0
		for m in state.members:
			if float(m.get("vocal", 45)) < min_req: low_count += 1
		var m1: Dictionary = state.get_member_by_id("kpop_base:m1_vocal")
		var m1_ready: bool = not m1.is_empty() and int(m1.get("trust", 65)) > 30
		if low_count == 0 or (low_count == 1 and m1_ready):
			var god_req: float = float(scfg.get("encore_god_vocal", 62)) - (5.0 if str((cb.get("combo", {}) as Dictionary).get("extra_op", "")) == "encore_relax" else 0.0)
			if int(cb.get("encore_pad", 0)) == 0 and float(ts["team_vocal"]) >= god_req:
				encore_status = "god"; state.fans += 2500; fans_gained += 2500; KpopPrepRules.add_member_trust(m1, 10)
				encore_note = "★★★ 夺冠全开麦吞 CD 封神直拍！额外吸粉 +2,500，韩知夏信任 +10！"
			elif low_count == 1 and m1_ready:
				encore_status = "saved_by_m1"; encore_note = "夺冠安可关键时刻，韩知夏稳稳垫音救场，惊险零车祸！"
			else:
				encore_status = "pass"; encore_note = "全员稳健全开麦完成一位安可舞台，口碑持续攀升！"
		elif bool(cb.get("encore_shield", false)):
			encore_status = "shielded"; encore_note = "安可险些破音，但【一键撤热搜】瞬间压下舆论，全身而退！"
		else:
			encore_status = "crash"; state.fans = maxi(500, state.fans - 1500); state.controversy = mini(100, state.controversy + 20)
			encore_note = "💥 一位安可破音引发热议！粉丝 -1,500，舆论争议上升。"
	elif player_rank <= 3:
		state.underdog = false
		prize_paid = int(scfg.get("prize_top3", 50000))
		fans_gained = 1800 + state.season * 600
		state.funds += prize_paid; state.fans += fans_gained
		encore_note = "挺进榜单第 %d 位（%s）！收获奖金 ₩%d 与 +%d 新粉！" % [
			player_rank, "🏆 一位候补同台惜败" if player_rank == 2 else "上位圈突破", prize_paid, fans_gained
		]
	elif player_rank <= 6:
		state.underdog = false
		prize_paid = int(scfg.get("prize_top6", 38000))
		fans_gained = 1200 + state.season * 400
		state.funds += prize_paid; state.fans += fans_gained
		encore_note = "稳居榜单第 %d 位（中坚上位），收获奖金 ₩%d 与 +%d 新粉！" % [player_rank, prize_paid, fans_gained]
	else:
		state.underdog = true
		prize_paid = int(scfg.get("prize_lose", 28000))
		fans_gained = 800 + state.season * 250
		state.funds += prize_paid; state.fans += fans_gained
		encore_note = "本期位列 15 组榜单第 %d 位，已激活「逆风翻盘」励志热度，下季将解锁逆风底牌！" % player_rank

	state.last_genre_id = str(cb.get("genre_id", ""))
	state.last_concept_id = str(cb.get("concept_id", ""))
	# 随发歌数量自然解锁剩余概念与高阶曲风（彻底取消硬凑的“概念课/采风”按钮）
	state.songs_released += 1
	state.weeks_since_release = 0
	state.best_song_score = maxi(state.best_song_score, player_total)
	state.best_rank = mini(state.best_rank, player_rank)
	var song_unlock_note: String = ""
	if state.songs_released >= 1 and not state.unlocked_concepts.has("kpop_base:concept_dark_fairy"):
		state.unlocked_concepts.append("kpop_base:concept_dark_fairy")
		song_unlock_note = "✨ 发行第 1 首主打歌积淀经验，自然领悟新概念【暗黑童话 / 恶女】！"
	elif state.songs_released >= 2 and not state.unlocked_concepts.has("kpop_base:concept_quiet_luxury"):
		state.unlocked_concepts.append("kpop_base:concept_quiet_luxury")
		song_unlock_note = "✨ 发行第 2 首主打歌迈向成熟，自然领悟新概念【静谧高奢 / 芭蕾优雅】！"
	elif state.songs_released >= 3 and not state.unlocked_genres.has("kpop_base:genre_hyperpop"):
		state.unlocked_genres.append("kpop_base:genre_hyperpop")
		song_unlock_note = "✨ 发行第 3 首主打歌突破边界，自然领悟传说曲风【电子 Hyperpop】！"
	if song_unlock_note != "":
		encore_note += "\n" + song_unlock_note

	var rec: Dictionary = {
		"week": state.current_week, "season": state.season, "code": str(scfg.get("code", "")), "won": won,
		"rank": player_rank, "chart_ranking": entries, "prize_paid": prize_paid, "fans_gained": fans_gained,
		"total": player_total, "rival_total": headliner_score,
		"bars": res["bars"], "rival_bars": res["rival_bars"],
		"encore_status": encore_status, "encore_note": encore_note
	}
	state.season_history.append(rec)
	cb["result"] = rec
	# 始终先展示本期打歌 TOP 10 榜单结算页；点击继续后才推进 3 周打歌时间并判定是否到达年末大赏！
	state.phase = "season_end"
	return rec


static func get_next_transport_status(db: KpopDataLoader, state: KpopRunState) -> Dictionary:
	var next_tier: int = state.transport_tier + 1
	if next_tier > 2: return {"can_buy": false, "maxed": true, "reason": "已达顶配保姆车（4 AP/周）"}
	var cfg: Dictionary = db.get_transport_cfg(next_tier)
	var min_s: int = int(cfg.get("min_season_end", 1))
	var cost: int = int(cfg.get("cost", 75000))
	if int(state.meta_profile.get("runs_completed", 0)) > 0 and next_tier == 1: cost = int(cost / 2)
	var unlocked: bool = (state.songs_released >= min_s) or (state.season > min_s)
	if not unlocked:
		return {"can_buy": false, "maxed": false, "cfg": cfg, "cost": cost, "reason": "需发行 %d 首主打歌或进入第 %d 季后开放" % [min_s, min_s + 1]}
	if state.funds < cost:
		return {"can_buy": false, "maxed": false, "cfg": cfg, "cost": cost, "reason": "资金不足 ₩%d" % cost}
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
	# 打歌第 1/2 周已在 advance_comeback_act 逐周推进，此处收官推进第 3 周（+1 周）；若超过第 52 周则进入年末大赏！
	state.current_week += 1
	if state.current_week > KpopRunState.MAX_WEEKS:
		state.current_week = KpopRunState.MAX_WEEKS
		trigger_year_end_daesang(state)
		return
	var season_changed: bool = state.sync_season_from_week()
	state.phase = "prep"
	state.prep_stage = "offseason"
	state.prep_days_left = 0
	state.song_project.clear()
	state.ap = state.get_ap_max(db)
	state.ap_recovered_this_turn = 0
	state.commute_nap_used_today = false
	KpopPrepRules.add_all_fatigue(state, -30)
	if season_changed:
		KpopPrepRules.roll_season_trends(db, state, state.season)
	KpopPrepRules.refresh_phone_bubbles(db, state)
	KpopPrepRules.refresh_gig_offers(state)
	state.recent_event_banner = "第 %d / 52 周 · 回归圆满收官！回到自由空白期，距年末大赏还剩 %d 周。" % [state.current_week, state.get_weeks_to_daesang()]


static func trigger_year_end_daesang(state: KpopRunState) -> void:
	var last_rec: Dictionary = state.season_history[state.season_history.size() - 1] if not state.season_history.is_empty() else {"won": false, "total": 0, "bars": {}, "encore_status": "skipped"}
	state.final_ending = evaluate_q4_ending(state, last_rec)
	state.phase = "ending"
	state.recent_event_banner = "👑 第 52 周 · 年末演艺大赏颁奖典礼正式揭晓！"


static func evaluate_q4_ending(state: KpopRunState, last_rec: Dictionary) -> Dictionary:
	var ts: Dictionary = state.get_team_stats(0)
	var bars: Dictionary = last_rec.get("bars", {})
	var best_sc: int = maxi(state.best_song_score, int(last_rec.get("total", 0)))
	var encore_crash: bool = str(last_rec.get("encore_status", "")) == "crash"
	var any_collapsed: bool = false
	for m in state.members:
		if not bool(m.get("is_player", false)) and int(m.get("trust", 65)) <= 15: any_collapsed = true

	var eid: String = "steady_evergreen"; var tier: String = "P2 · 温情常规结局"; var title: String = "实力派常青女团"
	var summary: String = "全年发行 %d 首主打歌、拿下 %d 次打歌一位（历史最高第 %s 名），四名成员携手续约，在粉丝陪伴下继续发光。" % [
		state.songs_released, state.wins_count, str(state.best_rank) if state.best_rank < 99 else "—"
	]
	if state.funds < -30000 and state.wins_count == 0:
		eid = "bad_bankrupt"; tier = "P0 · 崩盘坏结局"; title = "工作室破产解散"; summary = "连年高负债压垮了小工作室，四位女孩在告别舞台后各奔东西。"
	elif state.get_avg_trust() < 30.0 or any_collapsed:
		eid = "bad_disband"; tier = "P0 · 崩盘坏结局"; title = "人心涣散 · 退团解约"; summary = "信任崩塌与挖角风暴撕裂了团队，女团在舆论漩涡中遗憾解约。"
	elif state.controversy >= 80 and encore_crash:
		eid = "bad_cancelled"; tier = "P0 · 崩盘坏结局"; title = "全网封杀 · 塌房退圈"; summary = "极高争议叠加安可破音引发舆论风波，演艺生涯被迫按下暂停键。"
	elif (state.wins_count >= 2 or best_sc >= 8200) and state.get_avg_trust() >= 70.0:
		eid = "t0_daesang_empress"; tier = "P1 · T0 殿堂真结局"; title = "年度总大赏 · 时代女帝"; summary = "从地下室一路逆袭登顶，全年豪取 %d 次一位、最高单曲 %d 分，四人在年末大赏相拥捧起年度大赏！" % [state.wins_count, best_sc]
	elif int(bars.get("music", 0)) >= 2400 and float(ts["team_vocal"]) >= 75.0:
		eid = "t0_vocal_legend"; tier = "P1 · T0 殿堂真结局"; title = "音源传奇 · 艺术家女团"; summary = "凭借教科书级全开麦唱功与屠榜金曲，成为全年龄段传唱的音源神话！"
	elif int(bars.get("stage", 0)) >= 2400 and float(ts["team_stage"]) >= 75.0:
		eid = "t0_coachella_world"; tier = "P1 · T0 殿堂真结局"; title = "科切拉封神 · 世界巡演霸主"; summary = "刀群舞直拍与海外舞台刷新历史，受邀压轴科切拉开启全球体育场巡演！"
	elif state.fans >= 22000 and state.controversy >= 50:
		eid = "t0_million_dark"; tier = "P1 · T0 殿堂真结局"; title = "百万初动 · 暗黑概念女帝"; summary = "在黑红风暴中铸就无可撼动的粉丝帝国，百万销量写进韩娱史册！"
	elif state.fans >= 22000 and float(ts["team_charm"]) >= 75.0:
		eid = "t0_national_icon"; tier = "P1 · T0 殿堂真结局"; title = "全民顶流 · 时代 Icon"; summary = "从综艺名场面到高奢全球代言，成为当之无愧的时代第一女团！"
	elif state.fans >= 15000:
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
			"在队长陪伴下跨越心魔，成为彼此最可靠的舞台后背。" if aw else "结束了这一年的磨砺，期待下一年继续并肩。"
		])
	state.record_hall_of_fame(eid, title, best_sc)
	return {"id": eid, "tier": tier, "title": title, "summary": summary, "epilogues": epilogues}
