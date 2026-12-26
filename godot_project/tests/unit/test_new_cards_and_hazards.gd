extends "res://tests/test_case.gd"
## Hazard kinds (Draining, Rattling, Numbing) and card batch 3 (22 Dec 2026).


func _init() -> void:
	v02_only = true  # the v0.2 game's progression; v0.3's is in test_v03_progression.gd

const HK := BeatDefinition.HazardKind


func _hazard(kind: int, severity: int = 18) -> BeatDefinition:
	var b := make_beat("hazard", 10, 5, 20, 5)
	b.hazard_name = "Test Hazard"
	b.hazard_severity = severity
	b.hazard_kind = kind
	return b


func _card(id: String) -> CardDefinition:
	var pool := CardPool.load_all()
	var c := pool.get_card(StringName(id))
	assert_true(c != null, "card %s exists" % id)
	return c


func _run(beats: Array[BeatDefinition], build: Array = [], state: RunState = null) -> EncounterRunner:
	var m := CardManager.new()
	for c in build:
		m.add_card(c)
	var s := state if state != null else RunState.new()
	var runner := EncounterRunner.new(s, make_route(beats), m)
	runner.run_to_end()
	return runner


# ---- Hazard kinds -------------------------------------------------------------

func test_grip_hazard_is_unchanged() -> void:
	var r := _run([_hazard(HK.GRIP)] as Array[BeatDefinition])
	var res := r.resolutions[0]
	assert_eq(res.outcome, BeatResolution.Outcome.SLIP)
	assert_eq(r.state.grip, 100 - 5 - 18)
	assert_eq(r.state.stamina, 90)


func test_draining_hazard_costs_stamina_not_grip() -> void:
	var r := _run([_hazard(HK.DRAINING, 20)] as Array[BeatDefinition])
	assert_eq(r.resolutions[0].outcome, BeatResolution.Outcome.SLIP)
	assert_eq(r.state.stamina, 100 - 10 - 20)
	assert_eq(r.state.grip, 95, "only the move's own Grip")


func test_draining_shortfall_is_paid_in_grip() -> void:
	var s := RunState.new()
	s.stamina = 15
	var r := _run([_hazard(HK.DRAINING, 20)] as Array[BeatDefinition], [], s)
	assert_eq(r.state.stamina, 0)
	assert_eq(r.state.grip, 100 - 5 - 15, "30 Stamina owed, 15 paid in Grip")


func test_rattling_hazard_takes_half_grip_and_all_momentum() -> void:
	var s := RunState.new()
	s.momentum = 40
	var r := _run([_hazard(HK.RATTLING, 18)] as Array[BeatDefinition], [], s)
	assert_eq(r.state.grip, 100 - 5 - 9)
	assert_eq(r.state.momentum, 0)
	assert_eq(r.resolutions[0].outcome, BeatResolution.Outcome.SLIP)


func test_numbing_hazard_makes_the_next_two_moves_cost_grip() -> void:
	var beats: Array[BeatDefinition] = [_hazard(HK.NUMBING, 18), make_beat("a"), make_beat("b"), make_beat("c")]
	var r := _run(beats)
	# Hit: 5 + 9. Numb: +5 (18 / 4) on each of the next two moves, none on
	# the third.
	assert_eq(r.resolutions[0].grip_delta, -14)
	assert_eq(r.resolutions[1].grip_delta, -10)
	assert_eq(r.resolutions[2].grip_delta, -10)
	assert_eq(r.resolutions[3].grip_delta, -5)
	assert_eq(r.resolutions[1].numb_grip_paid, 5)
	assert_false(r.state.is_numb())


func test_resting_ledge_clears_numb() -> void:
	var rest := make_beat("ledge")
	rest.kind = BeatDefinition.Kind.REST
	var beats: Array[BeatDefinition] = [_hazard(HK.NUMBING, 18), rest, make_beat("a")]
	var r := _run(beats)
	assert_eq(r.resolutions[2].grip_delta, -5)
	assert_true(r.resolutions[1].reason.contains("Numb"))


func test_ward_and_safer_route_answer_every_kind() -> void:
	for kind in [HK.DRAINING, HK.RATTLING, HK.NUMBING]:
		var s := RunState.new()
		s.hazard_wards = 1
		s.momentum = 20
		var r := _run([_hazard(kind), make_beat("after")] as Array[BeatDefinition], [], s)
		assert_true(r.resolutions[0].is_success(), "ward answers kind %d" % kind)
		assert_eq(r.state.grip, 90)
		assert_false(r.state.is_numb())
		var safe := EncounterRunner.new(RunState.new(), make_route([make_beat("x"), _hazard(kind)] as Array[BeatDefinition]))
		safe.start()
		safe.continue_climb()
		safe.step()
		assert_true(safe.take_safer_route(), "safer route offered")
		safe.step()
		assert_eq(safe.resolutions[1].outcome, BeatResolution.Outcome.SAFE)
		assert_eq(safe.state.grip, 90)


func test_hazard_texts_name_the_kind() -> void:
	assert_eq(_hazard(HK.GRIP).hit_short(), "-18 Grip")
	assert_eq(_hazard(HK.DRAINING).hit_short(), "-18 Stamina")
	assert_eq(_hazard(HK.RATTLING).hit_short(), "-9 Grip, Momentum")
	assert_eq(_hazard(HK.NUMBING).hit_short(), "-9 Grip, Numb")
	assert_true(_hazard(HK.NUMBING).hit_text().contains("next 2 moves"))
	assert_eq(_hazard(HK.DRAINING).hazard_keyword(), "Draining")
	assert_eq(_hazard(HK.GRIP).hazard_keyword(), "")


func test_numb_and_paced_survive_a_forecast_fork() -> void:
	var s := RunState.new()
	s.make_numb(2, 6)
	s.paced_moves = 3
	s.paced_stamina = 4
	var c := s.copy()
	assert_eq(c.numb_moves, 2)
	assert_eq(c.numb_grip, 6)
	assert_eq(c.paced_moves, 3)
	assert_eq(c.paced_stamina, 4)
	assert_eq(int(s.snapshot().numb_moves), 2)


func test_generated_mountains_use_the_new_hazards() -> void:
	var cfg: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var kinds := {}
	var terrains := {}
	for p in cfg.pieces:
		if p.beat.has_hazard():
			kinds[p.beat.hazard_kind] = true
			if p.beat.hazard_kind != HK.GRIP:
				terrains[p.terrain] = int(terrains.get(p.terrain, 0)) + 1
	assert_eq(kinds.size(), 4, "every hazard kind is in the beat library")
	for t in [&"rock", &"ice", &"ridge"]:
		assert_eq(int(terrains.get(t, 0)), 2, "two new hazards on %s" % t)


# ---- Card batch 3 ------------------------------------------------------------

func test_pool_has_the_new_cards() -> void:
	var pool := CardPool.load_all()
	for id in ["mirror_move", "ice_in_the_veins", "pitch_by_pitch", "grit", "patient_line",
			"climbing_helmet", "down_mittens", "insulated_boots", "locking_carabiner",
			"dig_deep", "send_it", "warm_hands", "pace_yourself"]:
		assert_true(pool.has(StringName(id)), id)
	assert_true(pool.size() >= 48, "pool has %d cards" % pool.size())


func test_mirror_move_copies_the_card_to_its_left() -> void:
	var dynamic: CardDefinition = load("res://resources/cards/dynamic_climber.tres")
	var mirror := _card("mirror_move")
	var hard := make_beat("hard", 10, 5, 10, 5)
	hard.is_difficult = true
	var r := _run([hard] as Array[BeatDefinition], [dynamic, mirror])
	assert_eq(r.resolutions[0].momentum_gained, 25, "5 + 10 + 10 (copied)")
	assert_eq(r.resolutions[0].trigger_chain(), "Dynamic Climber → Mirror Move")
	# Far left: nothing to copy.
	var r2 := _run([hard.duplicate()] as Array[BeatDefinition], [mirror, dynamic])
	assert_eq(r2.resolutions[0].momentum_gained, 15)
	# Two mirrors copy the same real card.
	var r3 := _run([hard.duplicate()] as Array[BeatDefinition], [dynamic, mirror, CardUpgrades.copy_of(mirror, 2)])
	assert_eq(r3.resolutions[0].momentum_gained, 35)


func test_mirror_move_plus_copies_the_upgraded_card() -> void:
	var dynamic: CardDefinition = load("res://resources/cards/dynamic_climber.tres")
	var mirror_plus := CardUpgrades.upgraded(_card("mirror_move"))
	assert_eq(mirror_plus.description, CardUpgrades.COPIER_PLUS_TEXT)
	var hard := make_beat("hard", 10, 5, 10, 5)
	hard.is_difficult = true
	var r := _run([hard] as Array[BeatDefinition], [dynamic, mirror_plus])
	assert_eq(r.resolutions[0].momentum_gained, 5 + 10 + 15)


func test_mirror_move_order_matters() -> void:
	# Flow State doubles Momentum so far: copying it after Dynamic Climber
	# doubles twice.
	var dynamic: CardDefinition = load("res://resources/cards/dynamic_climber.tres")
	var flow: CardDefinition = load("res://resources/cards/flow_state.tres")
	var mirror := _card("mirror_move")
	var a := _run(difficult_route(3, 5, 20).beats, [dynamic, flow, mirror])
	var b := _run(difficult_route(3, 5, 20).beats, [flow, mirror, dynamic])
	assert_eq(a.resolutions[2].momentum_gained, (5 + 10) * 4)
	assert_eq(b.resolutions[2].momentum_gained, 5 * 4 + 10)


func test_ice_in_the_veins_scores_missing_grip() -> void:
	var s := RunState.new()
	s.grip = 60
	var r := _run([make_beat("m", 10, 5, 10)] as Array[BeatDefinition], [_card("ice_in_the_veins")], s)
	# Grip after the move's cost: 55, missing 45 -> 9 steps x 2.
	assert_eq(r.resolutions[0].points_awarded, 10 + 18)


func test_pitch_by_pitch_scores_the_chain() -> void:
	var r := _run([make_beat("a"), make_beat("b"), make_beat("c")] as Array[BeatDefinition], [_card("pitch_by_pitch")])
	assert_eq(r.resolutions[0].points_awarded, 10 + 5)
	assert_eq(r.resolutions[2].points_awarded, 10 + 15)


func test_grit_gives_momentum_after_a_slip_even_after_rattling() -> void:
	var s := RunState.new()
	s.momentum = 30
	var r := _run([_hazard(HK.RATTLING)] as Array[BeatDefinition], [_card("grit")], s)
	assert_eq(r.state.momentum, 12)


func test_patient_line_doubles_the_safer_route() -> void:
	var m := CardManager.new()
	m.add_card(_card("patient_line"))
	var runner := EncounterRunner.new(RunState.new(), make_route([make_beat("x"), _hazard(HK.GRIP)] as Array[BeatDefinition]), m)
	runner.start()
	runner.continue_climb()
	runner.step()
	runner.take_safer_route()
	runner.step()
	assert_eq(runner.resolutions[1].points_awarded, 20, "half of 20, doubled")
	assert_eq(runner.resolutions[1].triggers.size(), 1, "fires once, on the move")


func test_climbing_helmet_lowers_any_hazard() -> void:
	var r := _run([_hazard(HK.GRIP, 18)] as Array[BeatDefinition], [_card("climbing_helmet")])
	assert_eq(r.state.grip, 100 - 5 - 12)
	var d := _run([_hazard(HK.DRAINING, 18)] as Array[BeatDefinition], [_card("climbing_helmet")])
	assert_eq(d.state.stamina, 100 - 10 - 12)


func test_kind_equipment_answers_its_own_kind_only() -> void:
	var mittens := _card("down_mittens")
	var beats: Array[BeatDefinition] = [_hazard(HK.NUMBING, 18), make_beat("a")]
	var r := _run(beats, [mittens])
	assert_eq(r.resolutions[0].grip_delta, -(5 + 7), "14 damage, half is 7")
	assert_eq(r.resolutions[1].grip_delta, -5, "not Numb")
	var other := _run([_hazard(HK.GRIP, 18)] as Array[BeatDefinition], [mittens])
	assert_eq(other.state.grip, 100 - 5 - 18)
	var boots := _run([_hazard(HK.DRAINING, 18)] as Array[BeatDefinition], [_card("insulated_boots")])
	assert_eq(boots.state.stamina, 100 - 10 - 8)
	var s := RunState.new()
	s.momentum = 30
	var clip := _run([_hazard(HK.RATTLING, 18)] as Array[BeatDefinition], [_card("locking_carabiner")], s)
	assert_eq(clip.state.momentum, 30)
	assert_eq(clip.state.grip, 100 - 5 - 9 + 5)


func _play(card: CardDefinition, state: RunState, beats: Array[BeatDefinition] = []) -> EncounterRunner:
	if beats.is_empty():
		beats = [make_beat("a"), make_beat("b"), make_beat("c"), make_beat("d")]
	var runner := EncounterRunner.new(state, make_route(beats), CardManager.new(), [card] as Array[CardDefinition])
	runner.start()
	assert_eq(runner.play_active(card), "", "%s plays" % card.display_name)
	return runner


func test_dig_deep_turns_momentum_into_grip() -> void:
	var s := RunState.new()
	s.grip = 50
	s.momentum = 31
	_play(_card("dig_deep"), s)
	assert_eq(s.momentum, 1, "30 spent, 1 kept")
	assert_eq(s.grip, 70)


func test_send_it_turns_momentum_into_multiplier() -> void:
	var s := RunState.new()
	s.momentum = 45
	var beats: Array[BeatDefinition] = [make_beat("a"), make_beat("ledge"), make_beat("b")]
	beats[1].kind = BeatDefinition.Kind.REST
	var card := _card("send_it")
	var runner := EncounterRunner.new(s, make_route(beats), CardManager.new(), [card] as Array[CardDefinition])
	runner.start()
	runner.continue_climb()
	runner.step()
	runner.step()
	assert_true(runner.has_open_window(), "rest window")
	assert_eq(runner.play_active(card), "")
	# 45 + 5 from the first move = 50 Momentum: all spent, +0.5 x 5
	# (raised from +0.2 in the v0.2 balance pass, for The Hum).
	assert_eq(s.momentum, 0)
	assert_true(is_equal_approx(s.score_multiplier, 3.5), "x%s" % s.score_multiplier)


func test_warm_hands_clears_numb() -> void:
	var s := RunState.new()
	s.momentum = 10
	s.grip = 50
	s.make_numb(2, 6)
	_play(_card("warm_hands"), s)
	assert_false(s.is_numb())
	assert_eq(s.grip, 60)


func test_pace_yourself_cuts_the_next_three_moves() -> void:
	var s := RunState.new()
	var runner := _play(_card("pace_yourself"), s)
	runner.continue_climb()
	runner.run_to_end()
	assert_eq(runner.resolutions[0].stamina_delta, -6)
	assert_eq(runner.resolutions[2].stamina_delta, -6)
	assert_eq(runner.resolutions[3].stamina_delta, -10)


func test_new_cards_upgrade_with_new_numbers() -> void:
	for id in ["ice_in_the_veins", "pitch_by_pitch", "grit", "patient_line", "climbing_helmet",
			"down_mittens", "insulated_boots", "locking_carabiner", "dig_deep", "send_it",
			"warm_hands", "pace_yourself"]:
		var c := _card(id)
		var up := CardUpgrades.upgraded(c)
		assert_true(up.description != c.description, "%s+ reads differently: %s" % [id, up.description])
		assert_eq(int(up.get_meta(&"description_misses", 0)), 0, "%s+ text matches its numbers" % id)


func test_forecast_matches_a_numbing_climb() -> void:
	var beats: Array[BeatDefinition] = [make_beat("a"), _hazard(HK.NUMBING, 18), make_beat("b"), make_beat("c")]
	var runner := EncounterRunner.new(RunState.new(), make_route(beats))
	runner.start()
	runner.continue_climb()
	runner.step()
	var f := runner.fork()
	f.continue_climb()
	var forecast := f.run_to_end()
	runner.continue_climb()
	var real := runner.run_to_end()
	assert_eq(forecast.final_state, real.final_state)


func test_painted_card_and_hazard_art_is_picked_up_by_name() -> void:
	var dir := "user://test_art_slots_cards"
	DirAccess.make_dir_recursive_absolute(dir.path_join("cards"))
	DirAccess.make_dir_recursive_absolute(dir.path_join("hazards"))
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color.ORANGE)
	img.save_png(dir.path_join("cards/grit.png"))
	img.save_png(dir.path_join("hazards/snagged_rope.png"))
	img.save_png(dir.path_join("cards/hazard_reader.png"))
	var old_root := ArtSlots.root
	ArtSlots.root = dir
	ArtSlots.clear_cache()
	assert_true(CardArt.image_for(&"grit") != null, "cards/grit.png is used")
	assert_true(CardArt.image_for(&"hazard_snagged_rope") != null, "hazards/snagged_rope.png is used")
	assert_true(CardArt.image_for(&"dig_deep") == null, "no file: the placeholder stays")
	assert_true(CardArt.image_for(&"hazard_reader") != null, "the Hazard Reader card isn't taken for a hazard")
	ArtSlots.root = old_root
	ArtSlots.clear_cache()
	DirAccess.remove_absolute(dir.path_join("cards/grit.png"))
	DirAccess.remove_absolute(dir.path_join("hazards/snagged_rope.png"))
	DirAccess.remove_absolute(dir.path_join("cards/hazard_reader.png"))


func test_new_keywords_explain_the_new_cards() -> void:
	CardKeywords.reload()
	var titles := func(id: String) -> Array:
		return CardKeywords.for_card(_card(id)).map(func(k: KeywordDefinition) -> String: return k.title)
	assert_true(titles.call("down_mittens").has("Numbing"), "Numbing")
	assert_true(titles.call("down_mittens").has("Numb"), "Numb")
	assert_true(titles.call("insulated_boots").has("Draining"), "Draining")
	assert_true(titles.call("locking_carabiner").has("Rattling"), "Rattling")
	assert_true(titles.call("mirror_move").has("Copies"), "Copies")
	assert_true(titles.call("dig_deep").has("Spend all Momentum"), "Spend all Momentum")


func test_four_new_cards_open_with_existing_milestones() -> void:
	var p := PlayerProfile.new()
	var locked := Unlocks.locked_cards(p)
	for id in [&"patient_line", &"ice_in_the_veins", &"send_it", &"mirror_move"]:
		assert_true(locked.has(id), "%s starts locked" % id)
	for id in [&"climbing_helmet", &"down_mittens", &"insulated_boots", &"locking_carabiner", &"grit", &"warm_hands", &"dig_deep", &"pace_yourself", &"pitch_by_pitch"]:
		assert_false(Unlocks.lockable_cards().has(id), "%s (a hazard answer or common) is open from the start" % id)
	assert_eq(Unlocks.milestone_for_card(&"mirror_move").id, &"summit")
	assert_eq(Unlocks.reward_text(Unlocks.milestone(&"summit")), "the Unstoppable Pace and Mirror Move cards")
	p.unlocked.append("finish_3_runs")
	var still := Unlocks.locked_cards(p)
	assert_false(still.has(&"patient_line"), "opens with Guide Rope")
	assert_false(still.has(&"guide_rope"))
	assert_true(still.has(&"mirror_move"))
