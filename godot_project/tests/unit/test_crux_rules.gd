extends "res://tests/test_case.gd"
## Major challenges: each act's crux and its special rules (CruxRule), see
## "Major challenges" in DESIGN_DECISIONS.md.

const CONFIG := "res://resources/expedition/expedition_config.tres"


func _hazard(id: String, severity: int, stamina: int = 5, grip: int = 2) -> BeatDefinition:
	var b := make_beat(id, stamina, grip)
	b.hazard_name = "Loose Rock"
	b.hazard_severity = severity
	return b


func _rest(id: String, stamina: int = 20, grip: int = 10) -> BeatDefinition:
	var b := BeatDefinition.new()
	b.id = StringName(id)
	b.display_name = id.capitalize()
	b.kind = BeatDefinition.Kind.REST
	b.stamina_restore = stamina
	b.grip_restore = grip
	return b


func _rule(setup: Callable) -> CruxRule:
	var r := CruxRule.new()
	r.display_name = "Test Rule"
	setup.call(r)
	return r


func test_every_act_has_two_crux_rules() -> void:
	var cfg: ExpeditionConfig = load(CONFIG)
	for act in cfg.acts:
		assert_eq(act.crux_rules.size(), 2, act.display_name)
		for rule in act.crux_rules:
			assert_true(rule != null and rule.display_name != "" and rule.description != "" and rule.short_text != "", act.display_name)


func test_grip_ramp_grows_each_move_and_resets_on_a_rest() -> void:
	var beats: Array[BeatDefinition] = [make_beat("a", 5, 2), make_beat("b", 5, 2), make_beat("c", 5, 2), _rest("ledge"), make_beat("d", 5, 2), make_beat("e", 5, 2)]
	_rule(func(r: CruxRule) -> void: r.grip_ramp_per_move = 1).apply_to_beats(beats)
	var grips: Array = beats.map(func(b: BeatDefinition) -> int: return b.grip_cost)
	assert_eq(grips, [2, 3, 4, 0, 2, 3])


func test_stamina_and_rest_factors() -> void:
	var beats: Array[BeatDefinition] = [make_beat("a", 9, 2), _rest("ledge", 21, 10)]
	_rule(func(r: CruxRule) -> void:
		r.stamina_cost_factor = 1.5
		r.rest_stamina_factor = 0.5
		r.rest_grip_factor = 0.0).apply_to_beats(beats)
	assert_eq(beats[0].stamina_cost, 14, "9 x 1.5 rounded up")
	assert_eq(beats[1].stamina_restore, 10, "21 x 0.5 rounded down")
	assert_eq(beats[1].grip_restore, 0)


func test_final_pitch_changes_only_the_last_movements() -> void:
	var beats: Array[BeatDefinition] = [_hazard("a", 10), _hazard("b", 10), _rest("ledge"), make_beat("c", 5, 2, 20), _hazard("d", 10)]
	_rule(func(r: CruxRule) -> void:
		r.final_moves = 2
		r.final_hazard_factor = 1.5
		r.final_points_factor = 2.0).apply_to_beats(beats)
	assert_eq(beats[0].hazard_severity, 10, "outside the final pitch")
	assert_eq(beats[1].hazard_severity, 10, "the rest doesn't count, so b is third from the end")
	assert_eq(beats[3].base_points, 40)
	assert_eq(beats[4].hazard_severity, 15)
	assert_eq(beats[4].base_points, 20)


func test_one_way_up_blocks_the_safer_route() -> void:
	var route := make_route([make_beat("a"), _hazard("b", 10)])
	route.rules = [_rule(func(r: CruxRule) -> void: r.no_safer_route = true)]
	var runner := EncounterRunner.new(RunState.new(), route)
	runner.start()
	runner.continue_climb()
	runner.step()
	assert_true(runner.has_open_window() and runner.window.kind == DecisionWindow.Kind.HAZARD)
	assert_true(runner.safer_route_blocked())
	assert_false(runner.take_safer_route())
	assert_true(runner.why_no_safer_route().contains("no way round"))
	var f := EncounterForecast.make(runner, EncounterForecast.Choice.SAFER_ROUTE)
	assert_true(f.why_not.contains("no way round"), f.why_not)


func test_safer_route_still_works_without_the_rule() -> void:
	var route := make_route([make_beat("a"), _hazard("b", 10)])
	var runner := EncounterRunner.new(RunState.new(), route)
	runner.start()
	runner.continue_climb()
	runner.step()
	assert_false(runner.safer_route_blocked())
	assert_true(runner.take_safer_route())


func test_shifting_seracs_makes_later_hazards_hit_harder() -> void:
	var route := make_route([_hazard("a", 10), _hazard("b", 10), _hazard("c", 10)])
	route.rules = [_rule(func(r: CruxRule) -> void: r.hazard_hit_escalation = 6)]
	var s := RunState.new()
	var runner := EncounterRunner.new(s, route)
	runner.start()
	var first := runner.step()
	assert_eq(first.grip_delta, -12, "10 hazard + 2 move")
	assert_eq(s.hazard_bonus, 6)
	assert_eq(runner.hazard_damage_at(1), 16)
	var second := runner.step()
	assert_eq(second.grip_delta, -18)
	assert_eq(s.hazard_bonus, 12)
	assert_eq(runner.hazard_damage_at(2), 22)


func test_answered_hazards_dont_shift_the_seracs() -> void:
	var route := make_route([_hazard("a", 10), _hazard("b", 10)])
	route.rules = [_rule(func(r: CruxRule) -> void: r.hazard_hit_escalation = 6)]
	var s := RunState.new()
	s.hazard_wards = 1
	var runner := EncounterRunner.new(s, route)
	runner.start()
	runner.step()
	assert_eq(s.hazard_bonus, 0)
	assert_eq(runner.hazard_damage_at(1), 10)


func test_forecast_sees_the_escalation() -> void:
	var route := make_route([_hazard("a", 10), _hazard("b", 10)])
	route.rules = [_rule(func(r: CruxRule) -> void: r.hazard_hit_escalation = 6)]
	var runner := EncounterRunner.new(RunState.new(), route)
	runner.start()
	var f := EncounterForecast.make(runner, EncounterForecast.Choice.CONTINUE)
	runner.run_to_end()
	assert_eq(runner.state.grip, 100 - 12 - 18)
	assert_eq(int(f.section_end.grip), runner.state.grip, "the forecast plays the escalation too")


func test_generated_cruxes_carry_their_acts_rules() -> void:
	var cfg: ExpeditionConfig = load(CONFIG)
	var map := MountainMapGenerator.generate(cfg, 4242)
	for a in map.act_count():
		var crux := map.node(map.crux_ids[a])
		assert_true(crux.route.is_major_challenge(), "act %d" % a)
		assert_eq(crux.route.rules, cfg.acts[a].crux_rules, "act %d" % a)
	for n in map.nodes:
		if n.is_climb() and n.kind != MapNode.Kind.CRUX:
			assert_false(n.route.is_major_challenge(), n.route.display_name)


func test_crux_passes_only_the_answered_hazards_gate() -> void:
	var cfg: ExpeditionConfig = load(CONFIG)
	var gen := EncounterGenerator.new(cfg)
	for a in cfg.acts.size():
		var act := cfg.acts[a]
		var route := gen.generate(a, act.rows, MapNode.Kind.CRUX, act.weathers[0], 77 + a)
		assert_true(gen.passes_test_climb(route, act, MapNode.Kind.CRUX), act.display_name)
		var s := RunState.new(cfg.start_grip, cfg.start_stamina)
		s.grip = mini(act.test_start_grip + cfg.crux_test_bonus, s.max_grip)
		s.stamina = mini(act.test_start_stamina + cfg.crux_test_bonus, s.max_stamina)
		s.hazard_wards = 99
		assert_true(EncounterRunner.new(s, route).run_to_end().completed, act.display_name)


func test_old_buttress_has_no_way_round_and_is_long() -> void:
	var cfg: ExpeditionConfig = load(CONFIG)
	var gen := EncounterGenerator.new(cfg)
	var act := cfg.acts[0]
	var route := gen.generate(0, act.rows, MapNode.Kind.CRUX, act.weathers[0], 99)
	assert_true(CruxRule.blocking_safer_route(route.rules) != null, "One Way Up")
	# Two moves in a row before any rest: the second costs at least 1 more
	# Grip than its template (the ramp), so no crux move list starts flat.
	var first := route.beats[0]
	var second := route.beats[1]
	assert_false(first.is_rest() or second.is_rest())
	var plain := gen.generate(0, act.rows, MapNode.Kind.CLIMB, act.weathers[0], 99)
	assert_true(route.beats.size() >= 9 and plain.beats.size() <= 7)


func test_major_challenge_reward_is_a_tier_better() -> void:
	var r := EncounterResult.new()
	r.completed = true
	r.target_points = 1000
	r.target_score = 500
	assert_eq(RewardGenerator.tier_for_result(r), RewardOffer.Tier.STEADY)
	r.major_challenge = true
	assert_eq(RewardGenerator.tier_for_result(r), RewardOffer.Tier.STRONG)
	r.target_score = 1000
	assert_eq(RewardGenerator.tier_for_result(r), RewardOffer.Tier.OUTSTANDING)
	r.target_score = 2000
	assert_eq(RewardGenerator.tier_for_result(r), RewardOffer.Tier.OUTSTANDING)


func test_runner_marks_a_major_challenge_result() -> void:
	var route := make_route([make_beat("a")])
	route.rules = [_rule(func(r: CruxRule) -> void: r.grip_ramp_per_move = 1)]
	assert_true(EncounterRunner.new(RunState.new(), route).run_to_end().major_challenge)
	assert_false(EncounterRunner.new(RunState.new(), make_route([make_beat("a")])).run_to_end().major_challenge)
