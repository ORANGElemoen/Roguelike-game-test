extends "res://tests/test_case.gd"
## The v0.3 climb's rules (scripts/pitch).


func _pitch(h: float = 30.0, act: int = 0, seed: int = 5) -> PitchDefinition:
	var p := PitchDefinition.make(h, act, seed)
	p.bands = [&"crimp", &"jug", &"dyno"] as Array[StringName]
	return p


func _runner(deck: Array, gear: Array = [], h: float = 30.0, grip: int = 60) -> PitchRunner:
	var r := PitchRunner.new()
	r.setup(_pitch(h), deck, gear, grip, 60)
	r.start()
	return r


func test_every_card_builds_and_has_text() -> void:
	for id in PitchCardLibrary.rows():
		var c := PitchCardLibrary.make(id)
		assert_true(c != null, String(id))
		assert_false(c.text().contains("{"), "%s text has a hole: %s" % [id, c.text()])
		var plus := PitchCardLibrary.make(id, true)
		assert_false(plus.text().contains("{"), "%s+ text" % id)


func test_upgrades_raise_numbers() -> void:
	assert_eq(int(PitchCardLibrary.make(&"reach", true).fx.m), 6)
	assert_eq(int(PitchCardLibrary.make(&"clip_in", true).fx.brace), 13)
	assert_eq(PitchCardLibrary.make(&"lock_off", true).cost, 0)


func test_a_turn_draws_five_and_gives_three_stamina() -> void:
	var r := _runner(PitchCardLibrary.starter_deck())
	assert_eq(r.hand.size(), 5)
	assert_eq(r.stamina, 3)
	assert_eq(r.turn, 1)


func test_moves_climb_with_flow_and_terrain() -> void:
	var r := _runner(["reach", "reach", "reach", "reach", "reach"])
	# First Reach on the crimpy slab (bottom band): 4 x Flow 1 x 1.5 terrain.
	var rec := r.play(0)
	assert_eq(rec.metres, 6.0)
	# Second: Flow is now 1.25.
	rec = r.play(0)
	assert_eq(rec.metres, 4.0 * 1.25 * 1.5)


func test_brace_blocks_the_hit_and_clears() -> void:
	var r := _runner(["chalk_up", "chalk_up", "chalk_up", "chalk_up", "chalk_up"])
	var hit := int(r.intent().damage)
	r.play(0)
	var pe := r.preview_end_turn()
	assert_eq(int(pe.damage), maxi(0, hit - 5))
	var rec := r.end_turn()
	assert_eq(r.grip, 60 - maxi(0, hit - 5))
	assert_eq(int(rec.damage), maxi(0, hit - 5))
	assert_eq(r.brace, 0, "Brace clears between turns")


func test_topping_out_ends_the_pitch_with_overshoot() -> void:
	var r := _runner(["dyno", "dyno", "dyno", "dyno", "dyno"], [], 5.0)
	r.stamina = 2
	r.play(0)
	assert_true(r.topped)
	assert_true(r.overshoot() > 0.0)
	assert_true(r.result().topped)


func test_a_fall_at_zero_grip_and_fingertips_once() -> void:
	var r := PitchRunner.new()
	r.setup(_pitch(), ["reach", "reach", "reach", "reach", "reach"], [], 1, 60, true)
	r.start()
	var rec := r.end_turn()
	assert_true(rec.fingertips, "fingertips catches the first fall")
	assert_eq(r.grip, PitchRunner.FINGERTIPS_GRIP)
	assert_false(r.fell)
	while not r.is_over():
		r.end_turn()
	assert_true(r.fell, "the next zero is a fall")


func test_preview_is_exact_and_changes_nothing() -> void:
	var r := _runner(PitchCardLibrary.starter_deck(&"hum"), [&"chalk_bag", &"ice_axe"])
	for i in r.hand.size():
		if not r.can_play(i):
			continue
		var h0 := r.height
		var pv := r.preview_play(i)
		assert_eq(r.height, h0, "preview leaves the runner alone")
		var f := r.fork()
		var rec := f.play(i)
		assert_eq(pv.metres, rec.metres)


func test_gear_fires_left_to_right() -> void:
	var a := _runner(["pull_up", "pull_up", "pull_up", "pull_up", "pull_up"], [&"chalk_bag", &"ice_axe"])
	var b := _runner(["pull_up", "pull_up", "pull_up", "pull_up", "pull_up"], [&"ice_axe", &"chalk_bag"])
	var ma: float = a.play(0).metres
	var mb: float = b.play(0).metres
	# Pull Up on the crimpy slab, no terrain: (4 + 2) x 1.3 against 4 x 1.3 + 2.
	assert_eq(ma, 6.0 * 1.3)
	assert_eq(mb, 4.0 * 1.3 + 2.0)
	var labels := func(r: PitchRunner) -> Array:
		return (r.score_move(PitchCardLibrary.make(&"pull_up")).steps as Array).map(func(s): return s.label)
	var la: Array = labels.call(a)
	var lb: Array = labels.call(b)
	assert_true(la.find("Chalk Bag") < la.find("Ice Axe"), str(la))
	assert_true(lb.find("Ice Axe") < lb.find("Chalk Bag"), str(lb))


func test_powers_last_the_pitch() -> void:
	var r := _runner(["belay", "reach", "reach", "reach", "reach"])
	var i := -1
	for j in r.hand.size():
		if r.hand[j].id == &"belay":
			i = j
	r.play(i)
	r.end_turn()
	assert_eq(r.brace, 4, "Belay braces at the start of each turn")


func test_haul_pace_adds_to_every_move() -> void:
	var r := _runner(["warm_up", "pull_up", "pull_up", "pull_up", "pull_up"])
	var w := -1
	for j in r.hand.size():
		if r.hand[j].id == &"warm_up":
			w = j
	r.play(w)
	assert_eq(r.pace, 3)
	var rec := r.play(0)
	# Pull Up on the crimpy slab: no terrain bonus. (4 + 3) x Flow 1.
	assert_eq(rec.metres, 7.0)


func test_status_cards_cannot_be_played() -> void:
	var r := _runner(["pumped", "pumped", "pumped", "pumped", "pumped"])
	assert_false(r.can_play(0))
	assert_true(r.why_not(0).contains("can't be played"))


func test_same_seed_same_pitch() -> void:
	var a := PitchDefinition.make(60.0, 1, 42)
	var b := PitchDefinition.make(60.0, 1, 42)
	assert_eq(a.bands, b.bands)
	for t in range(1, 6):
		assert_eq(a.intent(t).damage, b.intent(t).damage)


func test_the_storm_grows() -> void:
	var p := PitchDefinition.make(60.0, 0, 3)
	p.dmg_lo = 6
	p.dmg_hi = 6
	p._intents.clear()
	assert_true(int(p.intent(5).damage) > int(p.intent(1).damage) or p.intent(5).kind != PitchDefinition.IntentKind.ROCKFALL)


func test_skilled_bot_tops_an_act_one_pitch() -> void:
	var r := PitchRunner.new()
	r.setup(PitchDefinition.make(30.0, 0, 11), PitchCardLibrary.starter_deck(), [], 60, 60)
	var res := PitchBot.new(PitchBot.Style.SKILLED, 3).play_pitch(r)
	assert_true(res.topped)
	assert_true(res.turns <= 4, "took %d turns" % res.turns)


func test_crux_hits_start_at_the_acts_top_damage() -> void:
	for act in 3:
		var p := PitchDefinition.make(100.0, act, 9, true)
		var hi: int = PitchDefinition.HIT_RANGES[act][1]
		var first: Dictionary = p.intent(1)
		# Turn 1 is the act's top damage, shaped by the move's kind.
		assert_true(int(first.damage) <= int(round(hi * 1.8)), "act %d crux first hit %d" % [act, int(first.damage)])
		assert_true(int(first.damage) >= int(round(hi * 0.6)) - 1, "act %d crux first hit %d" % [act, int(first.damage)])


func test_the_camp_above_a_crux_gives_back_most_of_the_missing_grip() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e := RunSetup.make(config, 4, 0, &"starter")
	e.begin_pitch_run()
	var crux: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.CRUX and n.act == 0:
			crux = n
	var r := PitchResult.new()
	r.topped = true
	r.grip_after = 20
	r.height = 70.0
	r.metres = 70.0
	e.finish_pitch(crux, r)
	assert_eq(int(e.last_act_camp.grip), int(round(40 * ExpeditionState.PITCH_ACT_CAMP_SHARE)))
	assert_eq(e.grip, 20 + int(round(40 * ExpeditionState.PITCH_ACT_CAMP_SHARE)))


func test_v03_grades_change_the_pitch_run() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e0 := RunSetup.make(config, 5, 0, &"starter")
	e0.begin_pitch_run()
	var e8 := RunSetup.make(config, 5, 8, &"starter")
	e8.begin_pitch_run()
	assert_eq(e8.max_grip, ExpeditionState.PITCH_MAX_GRIP - DifficultyGrades.PITCH_GRIP_LOSS)
	assert_eq(e8.grip, e8.max_grip)
	var node: MapNode = null
	for n in e0.map.nodes:
		if n.is_climb() and n.kind != MapNode.Kind.CRUX:
			node = n
			break
	var p0 := e0.make_pitch(node)
	var p8 := e8.make_pitch(node)
	assert_true(p8.height > p0.height, "Grade 4+ pitches are taller")
	assert_true(int(p8.intent(1).damage) >= int(p0.intent(1).damage) + DifficultyGrades.PITCH_HIT_ADD, "Grade 7+ hits are bigger")
	assert_true(e8.pitch_camp_share(MapNode.Kind.REST_CAMP) < e0.pitch_camp_share(MapNode.Kind.REST_CAMP))
	assert_eq(e8.pitch_camp_share(MapNode.Kind.SUPPLY_CACHE), 0.0)
	var old := ExpeditionGame.use_pitch
	ExpeditionGame.use_pitch = true
	assert_true(DifficultyGrades.rule_text(2, config).contains("%d Grip" % (ExpeditionState.PITCH_MAX_GRIP - DifficultyGrades.PITCH_GRIP_LOSS)))
	assert_eq(DifficultyGrades.label(3), "Grade 3 · Short rests")
	ExpeditionGame.use_pitch = old


func _special_run(special: StringName, date: String = "") -> ExpeditionState:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e := SpecialRuns.make(config, special, date)
	e.begin_pitch_run()
	return e


## A date whose Daily Climb has twist [param id].
func _date_with(id: StringName) -> String:
	for d in 400:
		var t := Time.get_datetime_dict_from_unix_time(1798761600 + d * 86400)
		var date := DailyClimb.date_key(int(t.year), int(t.month), int(t.day))
		if DailyClimb.twist_ids(date).has(id):
			return date
	return ""


func test_daily_twists_work_in_a_pitch_run() -> void:
	var gift := _special_run(SpecialRuns.DAILY, _date_with(&"gift"))
	assert_true(gift.climb_deck.has(String(DailyClimb.pitch_gift_card(gift.daily_date))), "the gift card is in the climbing deck")
	var cold := _special_run(SpecialRuns.DAILY, _date_with(&"cold_snap"))
	assert_eq(cold.grip, cold.max_grip - DailyClimb.PITCH_COLD_GRIP)
	var warm := _special_run(SpecialRuns.DAILY, _date_with(&"warm_camps"))
	assert_true(absf(warm.pitch_camp_share(MapNode.Kind.REST_CAMP) - (ExpeditionState.PITCH_CAMP_HEAL + DailyClimb.PITCH_CAMP_ADD)) < 0.001)
	var light := _special_run(SpecialRuns.DAILY, _date_with(&"long_light"))
	light.grip = 30
	for n in light.reachable():
		light.enter(n.id)
		break
	var next := light.reachable()
	if not next.is_empty():
		light.enter(next[0].id)
		assert_eq(light.last_trail_grip, DailyClimb.PITCH_TRAIL_GRIP, "Long Light gives Grip on the walk")


func test_challenge_routes_work_in_a_pitch_run() -> void:
	assert_eq(_special_run(&"glass_grip").max_grip, ChallengeRoutes.PITCH_GLASS_GRIP)
	var solo := _special_run(&"free_solo")
	assert_eq(solo.max_grip, ExpeditionState.PITCH_MAX_GRIP + ChallengeRoutes.PITCH_FREE_SOLO_GRIP)
	var crux: MapNode = null
	for n in solo.map.nodes:
		if n.kind == MapNode.Kind.CRUX:
			crux = n
	assert_true(solo.pitch_gear_offer(crux).is_empty(), "Free Solo offers no gear")
	var haul := _special_run(&"long_haul")
	assert_eq(float(haul.pitch_rules().act_camp), 0.0)
	var storm := _special_run(&"storm_front")
	assert_eq(storm.make_pitch(crux).hit_add, ChallengeRoutes.PITCH_STORM_ADD)


func test_choose_your_climb_lists_each_kits_v03_deck() -> void:
	for kit in [&"starter", &"alpinist", &"big_wall", &"traders_purse"]:
		var counts := PitchCardLibrary.starter_counts(kit)
		var total := 0
		for pair in counts:
			total += int(pair[1])
		assert_eq(total, PitchCardLibrary.starter_deck(ExpeditionState.KIT_BUILDS.get(kit, &"")).size(), "%s's counts add up to its deck" % kit)
		assert_true(PitchCardLibrary.KIT_TEXT.has(kit), "%s has v0.3 words" % kit)
	assert_eq(PitchCardLibrary.starter_counts(&"alpinist")[0], [&"flash", 1], "the kit card comes first")


func test_pitches_above_the_summit_get_harder_and_end_on_a_fall() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e := RunSetup.make(config, 5, 0, &"starter")
	e.begin_pitch_run()
	e.status = ExpeditionState.Status.WON
	e.grip = 20
	var g := e.begin_above()
	assert_eq(g, int(round(40 * float(e.pitch_rules().act_camp))), "a rest at the summit register")
	var n0 := e.above_node(0)
	var n4 := e.above_node(4)
	assert_true(e.is_above(n0) and n0.title() != "", "pitches above have their own names")
	assert_eq(e.above_node(2).kind, MapNode.Kind.TECHNICAL, "every third is a storm pitch")
	assert_eq(n4.kind, MapNode.Kind.CRUX, "every fifth is crux-hard")
	var p0 := e.make_pitch(e.above_node(0))
	var p5 := e.make_pitch(e.above_node(5))
	assert_true(p5.grade_dmg > p0.grade_dmg and p5.height > p0.height, "each pitch above is harder")
	var r := PitchResult.new()
	r.topped = true
	r.grip_after = 30
	r.metres = 50.0
	r.height = 50.0
	var m := e.metres
	e.finish_pitch(n0, r)
	assert_eq(e.above, 1)
	assert_eq(e.metres, m + 50.0, "metres above add to the score")
	assert_eq(e.status, ExpeditionState.Status.WON, "the summit still counts")
	var f := PitchResult.new()
	f.topped = false
	f.grip_after = 0
	e.finish_pitch(e.above_node(1), f)
	assert_true(e.above_fell, "a fall ends the climb above")
	assert_eq(e.status, ExpeditionState.Status.WON, "and the run is still a summit")


func test_a_run_saved_above_the_summit_loads_back_above_it() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e := RunSetup.make(config, 5, 0, &"starter")
	e.begin_pitch_run()
	e.status = ExpeditionState.Status.WON
	e.begin_above()
	var r := PitchResult.new()
	r.topped = true
	r.grip_after = 33
	r.metres = 60.0
	r.height = 60.0
	e.finish_pitch(e.above_node(0), r)
	var data := RunSave.from_dict(JSON.parse_string(JSON.stringify(RunSave.to_dict(e, null))), config)
	var back: ExpeditionState = data.expedition
	assert_true(back.climbing_above, "the save knows it's above the summit")
	assert_eq(back.above, 1)
	assert_eq(back.status, ExpeditionState.Status.WON)
	assert_eq(back.grip, 33)
	assert_eq(back.above_node(back.above).id, ExpeditionState.ABOVE_BASE + 1, "it carries on with the next pitch")


func test_a_whole_run_plays_headless_on_the_real_mountain() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var sim := PitchExpeditionSim.play(config, 12, PitchExpeditionSim.Pick.SMART)
	assert_true(sim.e.status != ExpeditionState.Status.CLIMBING, "the run ends")
	assert_true(sim.pitches.size() >= 4, "it climbs several pitches, got %d" % sim.pitches.size())
	var sm := sim.summary()
	assert_true(sm.metres > 0.0)
	assert_eq(int(sm.grip_at_act[0]), ExpeditionState.PITCH_MAX_GRIP)



func test_flash_climbs_and_braces() -> void:
	var r := _runner(["flash", "reach", "reach", "reach", "reach"], [], 30.0, 60)
	for i in r.hand.size():
		if r.hand[i].id == &"flash":
			r.play(i)
			break
	assert_eq(r.brace, 5, "Brace 5 since step 21 (was 3)")
	assert_true(r.height > 0.0)


func test_hang_tough_braces_at_least_three() -> void:
	var r := _runner(["hang_tough", "reach", "reach", "reach", "reach"], [], 30.0, 60)
	for i in r.hand.size():
		if r.hand[i].id == &"hang_tough":
			r.play(i)
			break
	assert_eq(r.brace, 3)


func test_the_wall_has_painted_rock_and_jeff_for_every_band_and_pose() -> void:
	for tag in [&"jug", &"crimp", &"dyno", &"overhang"]:
		for v in [1, 2]:
			assert_true(PitchWall.art("%s_%d.webp" % [tag, v]) != null, "%s painting %d" % [tag, v])
	for pose in ["reach_l", "reach_r", "top", "fall"]:
		assert_true(PitchWall.art("jeff_%s.png" % pose) != null, "Jeff %s" % pose)
	# Two bands of the same rock next to each other use different paintings.
	var w := PitchWall.new()
	for seed in 40:
		var p := PitchDefinition.make(30.0, 0, seed)
		p.bands = [&"crimp", &"crimp", &"crimp"] as Array[StringName]
		w.pitch = p
		assert_true(w.band_variant(0) != w.band_variant(1) and w.band_variant(1) != w.band_variant(2), "seed %d alternates" % seed)
	w.free()


func test_camps_train_a_card_and_prue_lightens_the_pack() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var e := RunSetup.make(config, 5, 0, &"alpinist")
	e.begin_pitch_run()
	var opts := e.train_options()
	assert_eq(opts[0], "flash", "the build's own card is offered first")
	assert_true("reach" in opts and opts.size() <= ExpeditionState.TRAIN_CHOICES, "starter cards can be trained too")
	var size := e.climb_deck.size()
	assert_eq(e.train_card("reach"), "Reach+")
	assert_eq(e.climb_deck.size(), size, "training changes a card, not the count")
	assert_true("reach+" in e.climb_deck and e.climb_deck.count("reach") == 2, "one copy is upgraded")
	assert_eq(e.train_card("reach+"), "", "an upgraded card can't train again")
	var rem := e.remove_options()
	assert_eq(PitchCardLibrary.rows()[StringName(rem[0].trim_suffix("+"))].rarity, &"basic", "starter cards are offered for removal first")
	assert_true(e.remove_card("chalk_up") and e.climb_deck.size() == size - 1)
	while e.climb_deck.size() > ExpeditionState.MIN_DECK:
		e.climb_deck.pop_back()
	assert_true(e.remove_options().is_empty() and not e.remove_card(e.climb_deck[0]), "Prue won't thin the deck below six")


func test_same_rock_bands_join_into_one_stretch() -> void:
	var p := PitchDefinition.make(60.0, 0, 3)
	p.bands = [&"crimp", &"crimp", &"dyno"] as Array[StringName]
	assert_eq(p.stretches(), [[0, 1], [2, 2]])
	assert_eq(p.stretch_where([0, 1]), "lower two thirds")
	assert_eq(p.stretch_where([2, 2]), "")
	p.bands = [&"jug", &"dyno", &"dyno"] as Array[StringName]
	assert_eq(p.stretch_where(p.stretches()[1]), "upper two thirds")
	p.bands = [&"jug", &"jug", &"jug"] as Array[StringName]
	assert_eq(p.stretches(), [[0, 2]])
	assert_eq(p.stretch_where([0, 2]), "whole pitch")
	# The wall paints a stretch as one band: one rect from its bottom band to its top.
	var w := PitchWall.new()
	w.size = Vector2(300, 380)
	p.bands = [&"crimp", &"crimp", &"dyno"] as Array[StringName]
	w.set_pitch(p)
	assert_true(w.run_rect(0).is_equal_approx(w.run_rect(1)), "bands 1 and 2 share a stretch")
	assert_true(w.run_rect(0).is_equal_approx(w.band_rect(0).merge(w.band_rect(1))), "the stretch covers both bands")
	assert_true(w.run_rect(2).is_equal_approx(w.band_rect(2)), "the dyno band stands alone")
	w.free()


func test_the_rack_moves_and_swaps_in_place() -> void:
	var e := ExpeditionState.new()
	e.gear = [&"ice_axe", &"chalk_bag"] as Array[StringName]
	var x1 := float(PitchDeckView.rack_example(e).metres)
	assert_true(e.move_gear(1, 0))
	assert_eq(e.gear, [&"chalk_bag", &"ice_axe"] as Array[StringName])
	var x2 := float(PitchDeckView.rack_example(e).metres)
	assert_true(x2 > x1, "an add before the multiplier climbs further (%.2f vs %.2f)" % [x2, x1])
	assert_true(absf(x2 - (4.0 + 2.0) * 1.3) < 0.01, "Reach 4 + Chalk Bag 2, x1.3 = 7.8 (got %.2f)" % x2)
	assert_false(e.move_gear(0, 5), "no slot 5 in a rack of two")
	assert_false(e.rack_full())
	e.gear = [&"chalk_bag", &"old_cams", &"crimp_tape", &"jug_gloves", &"ice_axe"] as Array[StringName]
	assert_true(e.rack_full())
	assert_false(e.add_gear(&"headlamp"), "a full rack takes no more")
	assert_true(e.replace_gear(2, &"headlamp"))
	assert_eq(e.gear[2], &"headlamp")
	assert_false(e.replace_gear(0, &"ice_axe"), "a piece already on the rack can't go on twice")


func test_each_major_challenge_has_its_own_moves() -> void:
	var K := PitchDefinition.IntentKind
	var a1 := PitchDefinition.make(96.0, 0, 3, true)
	assert_eq(int(a1.intent(3).kind), K.BLOCK, "the Old Buttress drops a loose block on turn 3")
	assert_true(PitchDefinition.is_big(a1.intent(3)), "a loose block is warned like a serac")
	assert_eq(int(a1.intent(2).pump), 2, "pumped forearms add two Pumped cards")
	var a2 := PitchDefinition.make(191.0, 1, 3, true)
	assert_eq(int(a2.intent(3).kind), K.SERAC, "the Great Icefall drops a serac every third turn")
	assert_true(int(a2.intent(6).damage) > int(a2.intent(3).damage), "each serac is bigger than the last")
	assert_eq(int(a2.intent(5).stamina_down), 1, "bitter cold takes Stamina")
	var a3 := PitchDefinition.make(383.0, 2, 3, true)
	assert_eq(int(a3.intent(4).kind), K.SERAC, "a cornice breaks on turn 4")
	assert_eq(int(a3.intent(2).draw_down), 1, "a whiteout hides a card")
	# The whiteout really draws one fewer card the next turn.
	var r := PitchRunner.new()
	r.setup(a3, PitchCardLibrary.starter_deck(), [], 60, 60)
	r.start()
	assert_eq(r.hand.size(), 5)
	r.end_turn()
	r.end_turn()
	assert_eq(r.turn, 3)
	assert_eq(r.hand.size(), 4, "after the whiteout the hand has 4 cards")
	# Plain pitches keep the old pattern.
	var plain := PitchDefinition.make(60.0, 0, 3)
	for t in range(1, 9):
		assert_false(plain.intent(t).has("crux"), "a plain pitch has no major-challenge moves")


func test_prue_puts_one_card_on_sale() -> void:
	assert_eq(ExpeditionState.sale_price(50), 25)
	assert_eq(ExpeditionState.sale_price(75), 40)
	assert_eq(ExpeditionState.sale_price(110), 55)
	var e := ExpeditionState.create(load("res://resources/expedition/expedition_config.tres"), 5)
	e.begin_pitch_run()
	var stalls := 0
	for node in e.map.nodes:
		if node.kind != MapNode.Kind.SHOP:
			continue
		stalls += 1
		var stock := e.prue_stock(node)
		var sales := stock.filter(func(it: Dictionary) -> bool: return it.get("sale", false))
		assert_eq(sales.size(), 1, "one card on sale at each stall")
		var it: Dictionary = sales[0]
		assert_eq(it.kind, "card")
		assert_eq(int(it.price), ExpeditionState.sale_price(int(it.full)))
		assert_eq(int(it.full), int(PitchCardLibrary.PRUE_PRICES[PitchCardLibrary.rows()[it.id].rarity]))
	assert_true(stalls > 0, "the mountain has a stall")


func test_act_one_has_an_overhang_not_an_ice_corner() -> void:
	var p1 := PitchDefinition.make(60.0, 0, 3)
	p1.bands = [&"dyno", &"jug", &"crimp"] as Array[StringName]
	assert_eq(p1.band_name(0), "Overhang")
	var p2 := PitchDefinition.make(120.0, 1, 3)
	p2.bands = [&"dyno", &"jug", &"crimp"] as Array[StringName]
	assert_eq(p2.band_name(0), "Ice corner")
	var w := PitchWall.new()
	w.pitch = p1
	assert_eq(w.art_name(&"dyno"), "overhang")
	assert_eq(w.art_name(&"jug"), "jug")
	w.pitch = p2
	assert_eq(w.art_name(&"dyno"), "dyno")
	w.free()


func test_every_gear_has_a_picture() -> void:
	for id in PitchGear.all():
		assert_true(PitchCardView.gear_art(id) != null, "%s has a picture" % id)


func _idx(r: PitchRunner, id: StringName) -> int:
	for j in r.hand.size():
		if r.hand[j].id == id:
			return j
	return -1


func _step(rec: Dictionary, label_start: String) -> Dictionary:
	for s in rec.steps:
		if String(s.label).begins_with(label_start):
			return s
	return {}


## Batch 2 (BALANCE_V0_3.md step 20).
func test_crescendo_climbs_more_for_each_quarter_of_flow() -> void:
	var r := _runner(["pull_up", "pull_up", "crescendo", "reach", "reach"])
	r.play(_idx(r, &"pull_up"))
	r.play(_idx(r, &"pull_up"))
	var expect := floori((r.flow - 1.0) / 0.25 + 0.001) * 3
	assert_true(expect > 0, "two moves raise Flow")
	var s := _step(r.play(_idx(r, &"crescendo")), "Flow x")
	assert_eq(float(s.value), float(expect))


func test_tick_marks_brace_for_each_move_this_turn() -> void:
	var r := _runner(["pull_up", "pull_up", "tick_marks", "reach", "reach"])
	r.play(_idx(r, &"pull_up"))
	r.play(_idx(r, &"pull_up"))
	r.play(_idx(r, &"tick_marks"))
	assert_eq(r.brace, 2 + 3 * 2)


func test_plant_your_feet_turns_brace_into_pace_and_keeps_it() -> void:
	var r := _runner(["plant_your_feet", "reach", "reach", "reach", "reach"])
	r.brace = 10
	r.play(_idx(r, &"plant_your_feet"))
	assert_eq(r.pace, 3)
	assert_eq(r.brace, 10, "the Brace stays")


func test_fixed_line_paces_before_it_climbs() -> void:
	var r := _runner(["fixed_line", "reach", "reach", "reach", "reach"])
	var rec := r.play(_idx(r, &"fixed_line"))
	assert_eq(r.pace, 2)
	assert_eq(float(_step(rec, "Pace").value), 2.0)


func test_dig_deep_gives_more_stamina_the_lower_your_grip() -> void:
	var full := _runner(["dig_deep", "reach", "reach", "reach", "reach"], [], 30.0, 60)
	var s0 := full.stamina
	full.play(_idx(full, &"dig_deep"))
	assert_eq(full.stamina, s0 + 1)
	var low := _runner(["dig_deep", "reach", "reach", "reach", "reach"], [], 30.0, 30)
	low.play(_idx(low, &"dig_deep"))
	assert_eq(low.stamina, s0 + 1 + 5, "30 Grip missing: 5 more")


func test_camp_stove_starts_the_pitch_with_pace() -> void:
	assert_eq(_runner(["reach", "reach", "reach", "reach", "reach"], [&"camp_stove"]).pace, 2)


func test_torn_mitts_only_below_half_grip() -> void:
	var high := _runner(["pull_up", "pull_up", "pull_up", "pull_up", "pull_up"], [&"torn_mitts"], 30.0, 60)
	assert_true(_step(high.play(0), "Torn Mitts").is_empty())
	var low := _runner(["pull_up", "pull_up", "pull_up", "pull_up", "pull_up"], [&"torn_mitts"], 30.0, 20)
	assert_eq(float(_step(low.play(0), "Torn Mitts").value), 4.0)


func test_worry_beads_add_for_each_move_already_played() -> void:
	var r := _runner(["pull_up", "pull_up", "pull_up", "pull_up", "pull_up"], [&"worry_beads"])
	assert_true(_step(r.play(0), "Worry Beads").is_empty(), "nothing on the first move")
	assert_eq(float(_step(r.play(0), "Worry Beads").value), 2.0)
	assert_eq(float(_step(r.play(0), "Worry Beads").value), 4.0)


func test_find_the_rhythm_is_free_and_its_upgrade_draws_three() -> void:
	assert_eq(PitchCardLibrary.make(&"find_the_rhythm").cost, 0)
	assert_eq(int(PitchCardLibrary.make(&"find_the_rhythm", true).fx.draw), 3)
