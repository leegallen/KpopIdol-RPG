extends Node

## KpopIdol-RPG v0.3 Headless 全链路自动化烟雾验证

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var fails: Array[String] = []
	var main: KpopMain = get_parent() as KpopMain
	var db: KpopDataLoader = main.db
	var st: KpopRunState = main.state

	var meta_backup: String = ""
	var had_meta: bool = FileAccess.file_exists(KpopRunState.META_PATH)
	if had_meta:
		meta_backup = FileAccess.get_file_as_string(KpopRunState.META_PATH)

	# 1. 纯声明式工坊数据包 + 立绘 + 2.5D 房间背景 + Q 版小人加载校验
	print("[1] kpop_base loaded: members=%d genres=%d concepts=%d combos=%d cards=%d" % [
		db.members.size(), db.genres.size(), db.concepts.size(), db.combos.size(), db.strategy_cards.size()
	])
	if db.members.size() != 4 or db.genres.size() != 6 or db.concepts.size() != 6 or db.combos.size() != 9 or db.strategy_cards.size() != 15:
		fails.append("kpop_base data counts mismatch")
	for m in db.members:
		if db.load_member_portrait(m) == null:
			fails.append("Portrait load failed: " + str(m.get("portrait", "")))
		if db.load_member_chibi(m) == null:
			fails.append("Chibi/fallback load failed: " + str(m.get("id", "")))
	if db.load_bg_texture("office") == null or db.load_bg_texture("practice") == null:
		fails.append("2.5D room backgrounds (office/practice) failed to load")
	for bgk in ["stage", "transport_subway", "transport_used_van", "transport_luxury_van", "bbq_shop", "hongdae_street", "broadcast_hall", "cheongdam_lounge"]:
		if db.load_bg_texture(bgk) == null:
			fails.append("Missing v0.4 2.5D background: " + bgk)
	if db.npcs.size() != 8:
		fails.append("Expected 8 declarative NPCs (5 industry + 3 life), got %d" % db.npcs.size())
	for npc in db.npcs:
		if db.load_npc_portrait(npc) == null or db.load_npc_chibi(npc) == null:
			fails.append("Missing NPC portrait/chibi for: " + str(npc.get("id", "")))
	for s_cfg in db.seasons:
		if db.load_asset_texture(str(s_cfg.get("rival_portrait", ""))) == null:
			fails.append("Missing seasonal rival portrait for Q" + str(s_cfg.get("season", 0)))

	# 2. 开场剧情 -> 队长办公室默认首屏 + 无框底栏布局防重叠校验 + 练习室 4 只 Q 版小人切换
	st.phase = "prologue"
	main._render_phase()
	KpopPrepRules.start_new_run(db, st, "VERIFY-4", 0)
	main._render_phase()
	await get_tree().process_frame
	var hub: KpopStudioHub = main._active_screen as KpopStudioHub
	if hub == null or hub.current_room != "office" or hub.room_stage.get_actor_count() != 0 or hub.size.y < 550.0 or hub.dock_bar.global_position.y < 500.0:
		fails.append("Office Workbench layout / zero-actor check failed! actors=%d size=%s dock.y=%.1f" % [
			hub.room_stage.get_actor_count() if hub != null else -1,
			str(hub.size) if hub != null else "null",
			hub.dock_bar.global_position.y if (hub != null and hub.dock_bar != null) else -1.0
		])
	hub.switch_room("practice")
	await get_tree().process_frame
	if hub.room_stage.get_actor_count() != 4:
		fails.append("Practice room expected 4 living chibi actors, got %d" % hub.room_stage.get_actor_count())
	for rec in hub.room_stage._actors:
		var fp: Vector2 = (rec["node"] as Node2D).position
		if not Geometry2D.is_point_in_polygon(fp, hub.room_stage.walk_poly):
			fails.append("Practice chibi foot position %s fell outside walk_poly!" % str(fp))
	hub.room_stage.focus_world_point(Vector2(640, 550), 1.24)
	hub.room_stage.toggle_debug_draw()
	hub.room_stage.toggle_debug_draw()
	hub.room_stage.reset_camera(true)
	hub.modals.open_member_profile(db, st, 3)
	hub.modals.close_modal()
	hub.switch_room("city")
	hub.modals.open_property_office(db, st)
	hub.modals.close_modal()
	hub.switch_room("office")

	# 3. 粉丝门槛驱动的品牌主动邀约 + 个人疲劳/信任校验 + 宫崎南焦虑阈值 + 团魂共鸣触发态
	if not st.gig_offers.is_empty():
		fails.append("At fans=1000 (<2000), gig_offers should be empty!")
	st.fans = 6500
	KpopPrepRules.refresh_gig_offers(st)
	if st.gig_offers.size() != 2:
		fails.append("At fans=6500 (>=6000), expected 2 gig offers (open + named), got %d" % st.gig_offers.size())
	var m0_fat_before: int = int(st.members[0].get("fatigue", 0))
	var m3_fat_before: int = int(st.members[3].get("fatigue", 0))
	var gig_res: Dictionary = KpopPrepRules.accept_gig_offer(st, 0, 3)
	if not bool(gig_res.get("ok", false)) or st.gig_offers.size() != 1 or int(st.members[0].get("fatigue", 0)) != m0_fat_before or int(st.members[3].get("fatigue", 0)) != m3_fat_before + 20:
		fails.append("Accepting brand gig offer failed or violated single-member fatigue/offer-consumption! res=%s" % str(gig_res))
	KpopPrepRules.add_member_fatigue(st, st.members[3], 50)
	if not st.mina_anxiety:
		fails.append("Mina anxiety did not trigger when her personal fatigue >= 70!")
	st.fans = 1000
	KpopPrepRules.refresh_gig_offers(st)
	# 测试团魂共鸣触发态（全员信任 >= 80 且无毒唯失衡）
	for m in st.members:
		m["solo_pop"] = 25
		if not bool(m.get("is_player", false)):
			m["trust"] = 85
	if not st.is_team_spirit_active():
		fails.append("is_team_spirit_active() should be true when all teammates have trust >= 80!")

	# 4. P5 回归周历弹窗 + 拟物手机弹窗 + 烤肉回 AP 硬上限 +1
	main._calendar.open_calendar(db, st)
	main._calendar.close_calendar()
	main._phone.open_phone(db, st)
	main._phone.close_phone()
	st.funds = 200000
	st.ap = 4
	# 陆哥手冲咖啡馆 + P5 交通通勤打盹微回血验证（地铁=0 / 二手保姆车=-3 / 顶配保姆车=-6，每日限 1 次）
	var cafe_res: Dictionary = KpopPrepRules.do_cafe_relax(st)
	if not bool(cafe_res.get("ok", false)) or not bool(cafe_res.get("use_commute", false)):
		fails.append("do_cafe_relax failed or missing use_commute flag")
	var sub_nap: Dictionary = KpopPrepRules.apply_commute_nap(db, st)
	if bool(sub_nap.get("napped", false)) or int(sub_nap.get("recovery", 0)) != 0:
		fails.append("Subway tier 0 should not grant commute nap recovery")
	st.transport_tier = 1
	st.commute_nap_used_today = false
	var van_nap1: Dictionary = KpopPrepRules.apply_commute_nap(db, st)
	var van_nap2: Dictionary = KpopPrepRules.apply_commute_nap(db, st)
	if not bool(van_nap1.get("napped", false)) or int(van_nap1.get("recovery", 0)) != 3 or bool(van_nap2.get("napped", false)):
		fails.append("Used van commute nap should trigger once per day for -3 fatigue")
	st.transport_tier = 0
	st.commute_nap_used_today = false
	st.ap = 4
	KpopPrepRules.do_bbq_rest(st)
	KpopPrepRules.do_bbq_rest(st)
	if st.ap_recovered_this_turn != 1:
		fails.append("BBQ +1 AP/turn hard cap violated")

	# 5. 完整 Q1 -> Q4 闭环（2天空白期 -> 立项页 -> 3天开罗式灌分制作期 -> D-DAY仪式 -> 后台 -> 安可 -> 下季空白期）
	for s_idx in range(4):
		# A. 2天空白期养人（验证去学院化：声乐私教带通勤、办公室拉片采风不通勤、弘大短视频推进魅力灵感）
		if s_idx == 0:
			var crs_res: Dictionary = KpopPrepRules.do_course(db, st, "vocal")
			if not bool(crs_res.get("ok", false)) or not bool(crs_res.get("use_commute", false)):
				fails.append("External vocal teacher should succeed and trigger use_commute!")
			var con_res: Dictionary = KpopPrepRules.do_course(db, st, "concept")
			if not bool(con_res.get("ok", false)) or bool(con_res.get("use_commute", true)):
				fails.append("Office concept research should succeed without commute!")
			var sv_res: Dictionary = KpopPrepRules.do_short_video(db, st)
			if not bool(sv_res.get("ok", false)) or int(st.course_progress.get("charm", 0)) < 50:
				fails.append("Off-season short video should advance charm inspiration progress!")
		while st.phase == "prep" and st.prep_stage == "offseason":
			if st.ap >= 1 and not st.phone_bubbles.is_empty():
				KpopPrepRules.do_phone_bubble(db, st, 0)
			KpopPrepRules.end_prep_turn(db, st)
		main._render_phase()
		if st.phase != "project_setup":
			fails.append("Q%d offseason failed to enter project_setup!" % (s_idx + 1))
			break
		# B. 立项并进入 3 天开罗式制作期，验证往新歌存钱罐灌分
		KpopPrepRules.start_song_project(db, st, st.unlocked_genres[0], st.unlocked_concepts[0], 0)
		main._render_phase()
		var before_m: int = int(st.song_project.get("music", 0))
		var prod_res: Dictionary = KpopPrepRules.do_practice_station(db, st, "vocal")
		if not bool(prod_res.get("ok", false)) or int(st.song_project.get("music", 0)) <= before_m:
			fails.append("Q%d production vocal session did not pour music points into song_project!" % (s_idx + 1))
		while st.phase == "prep" and st.prep_stage == "production":
			KpopPrepRules.end_prep_turn(db, st)
		main._render_phase()
		if st.phase != "ceremony" or not (main._active_screen is KpopCeremonyOverlay):
			fails.append("Q%d failed to enter D-DAY ceremony phase!" % (s_idx + 1))
			break
		st.phase = "act1"
		main._render_phase()
		if s_idx == 2 and int(st.comeback.get("slots_left", 0)) != 3:
			fails.append("Q3 did not auto-upgrade card slots to 3")
		var live_cut: Dictionary = KpopComebackRules.launch_act1_stage(db, st)
		if not bool(live_cut.get("ok", false)):
			fails.append("Act 1 launch cutscene invalid")
		main._render_phase()
		if s_idx == 0:
			var ch_i: int = st.hand.find("kpop_base:card_tease_charge")
			if ch_i >= 0:
				var before_sl: int = int(st.comeback.get("slots_left", 0))
				if KpopComebackRules.play_strategy_card(db, st, ch_i) != "" or int(st.comeback.get("slots_left", 0)) != before_sl + 1:
					fails.append("Act 1 charge card failed net +1 slot")
		KpopComebackRules.advance_comeback_act(st)
		main._render_phase()
		KpopComebackRules.choose_act2_boost(st, "fansign")
		KpopComebackRules.advance_comeback_act(st)
		main._render_phase()
		if s_idx == 0:
			st.hand.append("kpop_base:card_tease_charge")
			if KpopComebackRules.play_strategy_card(db, st, st.hand.size() - 1) == "":
				fails.append("Act 3 should forbid charge card!")
			st.hand.pop_back()
			var m1_trust_before: int = int(st.get_member_by_id("kpop_base:m1_vocal").get("trust", 65))
			st.hand.append("kpop_base:card_backing_track")
			st.comeback["slots_left"] = maxi(1, int(st.comeback.get("slots_left", 0)))
			var play_err: String = KpopComebackRules.play_strategy_card(db, st, st.hand.size() - 1)
			var m1_trust_after: int = int(st.get_member_by_id("kpop_base:m1_vocal").get("trust", 65))
			if play_err != "" or m1_trust_after >= m1_trust_before:
				fails.append("M1 bottom-line trust penalty on backing_track did not trigger! err=%s" % play_err)
		var res_rec: Dictionary = KpopComebackRules.resolve_act3_and_encore(db, st)
		var crk: Array = res_rec.get("chart_ranking", [])
		var p_rk: int = int(res_rec.get("rank", 0))
		if crk.size() != 15 or p_rk < 1 or p_rk > 15:
			fails.append("Q%d chart_ranking expected 15 acts and valid rank 1..15, got size=%d rank=%d" % [s_idx + 1, crk.size(), p_rk])
		main._render_phase()

		if s_idx == 0 and st.phase == "season_end":
			# 验证进入 Q2 空白期后找朴大叔换车 & 扩建的锁档机制
			KpopComebackRules.advance_to_next_season(db, st)
			main._render_phase()
			st.funds = 500000
			if KpopComebackRules.buy_transport_upgrade(db, st) != "" or st.transport_tier != 1:
				fails.append("Q2 offseason failed to buy used_van at Uncle Park")
			if KpopComebackRules.buy_transport_upgrade(db, st) == "" or st.transport_tier != 1:
				fails.append("Q2 offseason illegally allowed jumping straight to luxury_van!")
			if KpopComebackRules.buy_expansion(db, st, "recording_booth") != "":
				fails.append("Q2 offseason failed to build 1st expansion")
			if KpopComebackRules.buy_expansion(db, st, "dance_studio") == "" or st.expansions.size() != 1:
				fails.append("Q2 offseason illegally allowed building 2 expansions in one season!")
			var exp_res: Dictionary = KpopPrepRules.do_expansion_room_action(st, "recording_booth")
			if not bool(exp_res.get("ok", false)):
				fails.append("Expansion room action failed for recording_booth")
		elif st.phase == "season_end":
			KpopComebackRules.advance_to_next_season(db, st)
			main._render_phase()

	if st.phase != "ending" or str(st.final_ending.get("title", "")) == "":
		fails.append("Q4 ending evaluation failed")
	print("[2] Full v0.5 Off-Season + Kairosoft Production + Office Workbench Q1-Q4 loop verified: %s" % str(st.final_ending.get("title", "")))

	if had_meta:
		var mf: FileAccess = FileAccess.open(KpopRunState.META_PATH, FileAccess.WRITE)
		if mf != null:
			mf.store_string(meta_backup)
			mf.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(KpopRunState.META_PATH))

	if fails.is_empty():
		print("ALL SMOKE CHECKS PASSED")
		get_tree().quit(0)
	else:
		for f in fails:
			printerr("FAIL: ", f)
		get_tree().quit(1)
