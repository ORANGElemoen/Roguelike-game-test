extends "res://tests/test_case.gd"
## The mountain map, generated encounters and the expedition's carry-over
## rules. Uses the real content in resources/expedition.

const CONFIG := "res://resources/expedition/expedition_config.tres"


func _config() -> ExpeditionConfig:
	return load(CONFIG)


func test_same_seed_gives_the_same_mountain() -> void:
	var a := MountainMapGenerator.generate(_config(), 42)
	var b := MountainMapGenerator.generate(_config(), 42)
	assert_eq(a.describe(), b.describe())
	var c := MountainMapGenerator.generate(_config(), 43)
	assert_true(a.describe() != c.describe(), "a different seed should change the mountain")


func test_every_point_is_reachable_and_leads_to_the_summit() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var map := MountainMapGenerator.generate(_config(), seed)
		var seen := {}
		var queue: Array[int] = []
		for n in map.start_nodes():
			queue.append(n.id)
		while not queue.is_empty():
			var id: int = queue.pop_front()
			if seen.has(id):
				continue
			seen[id] = true
			for nid in map.node(id).next:
				queue.append(nid)
		assert_eq(seen.size(), map.nodes.size(), "seed %d: every point reachable" % seed)
		for n in map.nodes:
			if n.id != map.summit().id:
				assert_false(n.next.is_empty(), "seed %d: point %d leads on" % [seed, n.id])
		assert_true(map.summit().next.is_empty(), "the summit is the end")


func test_trails_climb_one_row_and_never_cross() -> void:
	var map := MountainMapGenerator.generate(_config(), 9)
	for n in map.nodes:
		for nid in n.next:
			var m := map.node(nid)
			assert_eq(map.global_row(m), map.global_row(n) + 1, "a trail climbs exactly one row")
	for a in map.act_count():
		for r in map.act(a).rows - 1:
			var steps: Array = []
			for n in map.row_nodes(a, r):
				for nid in n.next:
					steps.append([n.lane, map.node(nid).lane])
			for s in steps:
				for t in steps:
					assert_false(s[0] < t[0] and s[1] > t[1], "act %d row %d: trails cross" % [a, r])


func test_kind_rules() -> void:
	var traders := 0
	for seed in [11, 12, 13]:
		var map := MountainMapGenerator.generate(_config(), seed)
		for n in map.nodes:
			var rows := map.act(n.act).rows
			if n.row == 0:
				assert_eq(n.kind, MapNode.Kind.CLIMB, "first row is climbs")
			elif n.row == rows - 1:
				assert_eq(n.kind, MapNode.Kind.REST_CAMP, "the row before the crux is rest camps")
			elif n.row == rows:
				assert_eq(n.kind, MapNode.Kind.CRUX)
			if n.row < 2:
				assert_true(n.kind != MapNode.Kind.TECHNICAL and n.kind != MapNode.Kind.REST_CAMP and n.kind != MapNode.Kind.SHOP, "no technical climb, camp or trader on the first two rows")
			if n.kind == MapNode.Kind.SHOP:
				traders += 1
				for pid in n.prev:
					assert_true(map.node(pid).kind != MapNode.Kind.SHOP, "never a trader straight after a trader")
		assert_eq(map.crux_ids.size(), 3)
	assert_true(traders >= 3, "traders appear on the mountain (%d)" % traders)


func test_every_climb_has_a_survivable_section() -> void:
	var cfg := _config()
	for seed in [21, 22, 23]:
		var map := MountainMapGenerator.generate(cfg, seed)
		var gen := EncounterGenerator.new(cfg)
		for n in map.nodes:
			if not n.is_climb():
				assert_true(n.route == null, "camps have no section")
				continue
			assert_true(n.route != null, "climb %d has a section" % n.id)
			var beats := n.route.beat_count()
			assert_true(beats >= 4 and beats <= 10, "4 to 10 beats (got %d)" % beats)
			if not n.is_set_piece:
				assert_true(gen.passes_test_climb(n.route, map.act(n.act), n.kind), "%s passes its test climb" % n.route.display_name)


func test_generated_sections_are_deterministic_and_scaled() -> void:
	var cfg := _config()
	var gen := EncounterGenerator.new(cfg)
	var calm := WeatherDefinition.new()
	var a := gen.generate(1, 3, MapNode.Kind.CLIMB, calm, 777)
	var b := gen.generate(1, 3, MapNode.Kind.CLIMB, calm, 777)
	assert_eq("\n".join(a.preview_lines()), "\n".join(b.preview_lines()))
	var cold := WeatherDefinition.new()
	cold.hazard_severity_add = 10
	var c := gen.generate(1, 3, MapNode.Kind.CLIMB, cold, 777)
	var hazard_a := 0
	var hazard_c := 0
	for beat in a.beats:
		hazard_a += beat.hazard_severity
	for beat in c.beats:
		hazard_c += beat.hazard_severity
	assert_true(hazard_c > hazard_a, "weather makes hazards hit harder")


func test_generation_never_changes_the_templates() -> void:
	var cfg := _config()
	var before := {}
	for p in cfg.pieces:
		before[p] = [p.beat.stamina_cost, p.beat.grip_cost, p.beat.hazard_severity, p.beat.base_points]
	MountainMapGenerator.generate(cfg, 5)
	for p in cfg.pieces:
		assert_eq([p.beat.stamina_cost, p.beat.grip_cost, p.beat.hazard_severity, p.beat.base_points], before[p], "%s unchanged" % p.beat.id)


func test_broken_ridge_set_piece_is_the_hand_made_one() -> void:
	var ridge: RouteDefinition = load("res://resources/encounters/broken_ridge.tres")
	var found := false
	for seed in range(1, 12):
		var map := MountainMapGenerator.generate(_config(), seed)
		for n in map.nodes:
			if n.is_set_piece:
				found = true
				assert_true(n.route == ridge, "the set piece is the authored resource")
				assert_eq(n.act, 0)
	assert_true(found, "The Broken Ridge appears on some mountains")


func test_carry_over_rules() -> void:
	var e := ExpeditionState.create(_config(), 3)
	assert_eq(e.reachable().size(), e.map.start_nodes().size(), "base camp reaches Act I's first row")
	var first := e.reachable()[0]
	assert_true(e.enter(first.id) != null)
	assert_eq(e.last_trail_stamina, 0, "no walk from base camp")
	var s := e.make_run_state()
	s.change_grip(-30)
	s.change_stamina(-40)
	s.change_momentum(25)
	s.set_score_multiplier(2.5)
	s.add_score(500)
	var r := EncounterResult.new()
	r.completed = true
	e.finish_section(first, r, s)
	assert_eq(e.grip, 70)
	assert_eq(e.stamina, 60)
	assert_eq(e.score, 500)
	var s2 := e.make_run_state()
	assert_eq(s2.grip, 70, "Grip carries over")
	assert_eq(s2.momentum, 0, "Momentum resets between sections")
	assert_eq(s2.score_multiplier, ExpeditionState.STREAK_FACTOR, "a clean section starts the next at the streak's multiplier")
	assert_eq(e.streak, 1)
	assert_eq(s2.score, 500, "the score is the expedition's total")
	var next := e.reachable()[0]
	e.enter(next.id)
	assert_eq(e.last_trail_stamina, e.config.trail_stamina, "the walk restores Stamina")
	assert_false(e.enter(first.id) != null, "can't go back down")


func test_camps_cap_at_the_maximum() -> void:
	var e := ExpeditionState.create(_config(), 3)
	var camp := MapNode.new()
	camp.kind = MapNode.Kind.REST_CAMP
	e.grip = 90
	e.stamina = 20
	var gain := e.use_camp(camp)
	assert_eq(int(gain.grip), 10)
	assert_eq(e.grip, 100)
	assert_eq(e.stamina, 20 + e.config.rest_camp_stamina)
	var cache := MapNode.new()
	cache.kind = MapNode.Kind.SUPPLY_CACHE
	var before := e.deck.supplies
	e.use_camp(cache)
	assert_eq(e.deck.supplies, before + e.config.supply_cache_supplies, "a cache gives Supplies")


func test_a_fall_ends_the_expedition_and_the_summit_wins_it() -> void:
	var e := ExpeditionState.create(_config(), 3)
	var n := e.reachable()[0]
	e.enter(n.id)
	var fall := EncounterResult.new()
	fall.completed = false
	var s := e.make_run_state()
	s.change_grip(-100)
	e.finish_section(n, fall, s)
	# Stage 4: the first fall hangs on by the fingertips; the second ends it.
	assert_eq(e.status, ExpeditionState.Status.CLIMBING)
	assert_true(e.fingertips_used, "Fingertips used up")
	assert_eq(e.grip, ExpeditionState.FINGERTIPS_GRIP)
	var n2 := e.reachable()[0]
	e.enter(n2.id)
	var s2 := e.make_run_state()
	s2.change_grip(-100)
	e.finish_section(n2, fall, s2)
	assert_eq(e.status, ExpeditionState.Status.LOST)
	assert_true(e.reachable().is_empty(), "no moves after a fall")

	var w := ExpeditionState.create(_config(), 3)
	var summit := w.map.summit()
	var done := EncounterResult.new()
	done.completed = true
	w.finish_section(summit, done, w.make_run_state())
	assert_eq(w.status, ExpeditionState.Status.WON)


func test_completing_an_act_makes_camp() -> void:
	var e := ExpeditionState.create(_config(), 3)
	var crux := e.map.node(e.map.crux_ids[0])
	e.grip = 40
	e.stamina = 10
	var done := EncounterResult.new()
	done.completed = true
	e.finish_section(crux, done, e.make_run_state())
	assert_eq(e.grip, 40 + e.config.rest_camp_grip)
	assert_eq(e.stamina, e.max_stamina)
	assert_eq(e.status, ExpeditionState.Status.CLIMBING)


func test_autopilot_finishes_whole_expeditions() -> void:
	var cfg := _config()
	for seed in [100, 101, 102]:
		var e := ExpeditionAutopilot.play(cfg, seed)
		assert_true(e.status != ExpeditionState.Status.CLIMBING, "seed %d ends" % seed)
		assert_true(e.sections_climbed > 0)


func test_expedition_starts_from_the_starter_deck_and_rewards_grow_it() -> void:
	var e := ExpeditionAutopilot.play(_config(), 100, ExpeditionAutopilot.Policy.CAREFUL, true)
	var starter: DeckPreset = load(ExpeditionState.STARTER_DECK)
	assert_true(e.deck.owned.size() > starter.build.size() + starter.actives.size(), "rewards added cards")
	assert_true(e.deck.validate().is_empty(), "the deck stays valid: %s" % ", ".join(e.deck.validate()))


## The map's "with no choices" line is the real climb: forecast a section,
## then climb it with no choices and compare (trail Stamina included).
func test_map_no_choice_forecast_matches_the_climb() -> void:
	var compared := 0
	for seed in range(5, 25):
		if compared >= 3:
			break
		var e := ExpeditionState.create(_config(), seed)
		var first: MapNode = null
		for n in e.reachable():
			if n.is_climb():
				first = n
		e.enter(first.id)
		ExpeditionAutopilot.climb(e, first, ExpeditionAutopilot.Policy.CAREFUL)
		if e.status != ExpeditionState.Status.CLIMBING:
			continue
		var next: MapNode = null
		for n in e.reachable():
			if n.is_climb():
				next = n
		if next == null:
			continue
		var forecast := MapScreen.no_choice_forecast(e, next)
		e.enter(next.id)
		var result := ExpeditionAutopilot.climb(e, next, ExpeditionAutopilot.Policy.PASSIVE)
		compared += 1
		assert_eq(forecast.completed, result.completed, "seed %d: forecast and climb agree on the outcome" % seed)
		if result.completed:
			assert_eq(forecast.grip, e.grip, "seed %d: forecast Grip" % seed)
			assert_eq(forecast.stamina, e.stamina, "seed %d: forecast Stamina" % seed)
	assert_true(compared >= 2, "compared at least two climbs (%d)" % compared)


# ---- Points targets (DESIGN_DECISIONS.md) ----------------------------------------

func _target_route() -> RouteDefinition:
	var beats: Array[BeatDefinition] = [make_beat("a", 5, 5, 20), make_beat("b", 5, 5, 20)]
	return make_route(beats, 50)


func test_meeting_the_target_costs_nothing() -> void:
	var s := RunState.new()
	var runner := EncounterRunner.new(s, _target_route())
	runner.target_points = 60
	runner.target_slip_grip = 15
	var result := runner.run_to_end()
	assert_true(result.completed)
	assert_true(result.target_met, "90 points beat a 60 target")
	assert_eq(result.slip_grip_lost, 0)
	assert_eq(result.target_score, result.score_gained)


func test_missing_the_target_slips_and_costs_grip() -> void:
	var s := RunState.new()
	var runner := EncounterRunner.new(s, _target_route())
	runner.target_points = 500
	runner.target_slip_grip = 15
	var grip_before_finish := 100 - 10
	var result := runner.run_to_end()
	assert_true(result.completed, "missing the target still tops out")
	assert_false(result.target_met)
	var slip := EncounterRunner.slip_for(500, result.target_score, 15)
	assert_true(slip > 15, "a big miss costs more than the act's slip")
	assert_eq(result.slip_grip_lost, slip)
	assert_eq(s.grip, grip_before_finish - slip)
	assert_eq(int(result.final_state.grip), s.grip, "the result shows Grip after the slip")


func test_a_slip_that_takes_the_last_grip_is_a_fall() -> void:
	var s := RunState.new()
	s.grip = 18
	var runner := EncounterRunner.new(s, _target_route())
	runner.target_points = 500
	runner.target_slip_grip = 15
	var result := runner.run_to_end()
	assert_false(result.completed, "8 Grip at the top minus a 15 slip is a fall")
	assert_eq(runner.status, EncounterRunner.Status.FAILED)
	assert_true(result.failure_reason.contains("target"), "the reason names the target")


func test_no_target_means_no_slip() -> void:
	var s := RunState.new()
	var result := EncounterRunner.new(s, _target_route()).run_to_end()
	assert_true(result.target_met)
	assert_eq(result.target_points, 0)
	assert_eq(result.slip_grip_lost, 0)


func test_a_fork_keeps_the_target() -> void:
	var runner := EncounterRunner.new(RunState.new(), _target_route())
	runner.target_points = 500
	runner.target_slip_grip = 15
	runner.start()
	var f := runner.fork()
	assert_eq(f.target_points, 500)
	var r := f.run_to_end()
	assert_eq(r.slip_grip_lost, EncounterRunner.slip_for(500, r.target_score, 15), "previews include the slip")


func test_every_climb_on_the_map_has_a_target_above_a_clean_no_card_climb() -> void:
	var cfg := _config()
	var map := MountainMapGenerator.generate(cfg, 21)
	var gen := EncounterGenerator.new(cfg)
	for n in map.nodes:
		if not n.is_climb():
			assert_eq(n.target_points, 0, "camps have no target")
			continue
		assert_true(n.target_points > gen.target_for(n.route), "%s: target above a clean no-card climb" % n.title())
		assert_true(n.slip_grip > 0)
	var crux := map.node(map.crux_ids[0])
	assert_eq(crux.slip_grip, roundi(cfg.acts[0].slip_grip * 1.5), "a major challenge's slip is half as big again")


func test_reward_tier_follows_the_target() -> void:
	var r := EncounterResult.new()
	r.completed = true
	r.target_points = 1000
	r.target_score = 900
	r.target_met = false
	assert_eq(RewardGenerator.tier_for_result(r), RewardOffer.Tier.STEADY, "missed")
	r.target_score = 1100
	r.target_met = true
	assert_eq(RewardGenerator.tier_for_result(r), RewardOffer.Tier.STRONG, "met")
	r.target_score = 1300
	assert_eq(RewardGenerator.tier_for_result(r), RewardOffer.Tier.OUTSTANDING, "beaten by a quarter")


# ---- Traders (DESIGN_DECISIONS.md) ------------------------------------------------

func test_trader_sells_cards_and_a_meal_for_supplies() -> void:
	var e := ExpeditionState.create(_config(), 3)
	var pool := CardPool.load_all()
	var node := MapNode.new()
	node.id = 999
	node.kind = MapNode.Kind.SHOP
	var stock := e.trader_stock(node, pool)
	assert_eq(stock.cards.size(), 6)
	assert_true(stock == e.trader_stock(node, pool), "the same stock each time")
	assert_true(stock.why_not_card(e.deck, 0).begins_with("Needs"), "no Supplies, no sale")
	e.deck.add_supplies(200)
	var price := stock.price_at(0)
	assert_eq(stock.buy_card(e.deck, 0), "")
	assert_true(e.deck.owns(stock.cards[0]), "the card joins the deck")
	assert_eq(e.deck.supplies, 200 - price)
	assert_eq(stock.buy_card(e.deck, 0), "Already bought.")
	e.grip = 50
	e.stamina = 30
	assert_eq(stock.buy_meal(e), "")
	assert_eq(e.grip, 50 + TraderStock.MEAL_GRIP)
	assert_eq(e.stamina, 30 + TraderStock.MEAL_STAMINA)
	assert_eq(stock.buy_meal(e), "You've already eaten.")


func test_trader_stocks_every_kind_with_one_card_on_sale() -> void:
	var pool := CardPool.load_all()
	var deck := PlayerDeck.from_preset(load("res://resources/decks/starter_deck.tres"))
	for seed in [1, 2, 3, 4, 5, 6, 7, 8]:
		var stock := TraderStock.make(deck, pool, seed)
		var kinds := [0, 0, 0]
		for c in stock.cards:
			kinds[RewardGenerator._kind(c)] += 1
			assert_false(c.is_plus, "never sells a \"+\" card")
		assert_eq(kinds, [2, 2, 2], "seed %d: two techniques, two active cards, two equipment" % seed)
		assert_true(stock.sale_index >= 0 and stock.sale_index < stock.cards.size(), "one card on sale")
		assert_true(TraderStock.SALE_DISCOUNTS.has(stock.sale_percent))
		for i in stock.cards.size():
			var full := TraderStock.price_of(stock.cards[i])
			if i == stock.sale_index:
				assert_true(stock.price_at(i) < full, "the sale is cheaper")
				assert_eq(stock.price_at(i) % 5, 0, "sale prices are round")
			else:
				assert_eq(stock.price_at(i), full)


func test_every_act_has_a_trader() -> void:
	for seed in range(30, 70):
		var map := MountainMapGenerator.generate(_config(), seed)
		for a in map.act_count():
			var found := false
			for n in map.nodes:
				found = found or (n.act == a and n.kind == MapNode.Kind.SHOP)
			assert_true(found, "seed %d act %d has a trader" % [seed, a + 1])


func test_the_act_changes_only_once_its_major_challenge_is_climbed() -> void:
	# Full playtest, 23 Dec 2026: choosing the Old Buttress used to switch to
	# Act II (its music, ambience and act-change sound) before the climb.
	var e := ExpeditionState.create(_config(), 3)
	var crux_id: int = e.map.crux_ids[0]
	for i in 20:
		if e.current_id == crux_id:
			break
		var next: Array[MapNode] = e.reachable()
		var pick := next[0]
		for n in next:
			if n.id == crux_id:
				pick = n
		e.enter(pick.id)
	assert_eq(e.current_id, crux_id, "walked up to the act's major challenge")
	assert_eq(e.current_act(), 0, "still Act I on the way up the Buttress")
	var done := EncounterResult.new()
	done.completed = true
	e.finish_section(e.current(), done, e.make_run_state())
	assert_eq(e.current_act(), 1, "Act II once the Buttress is climbed")


# ---- Stages 1 and 2 of the builds plan (24 Dec 2026) -------------------------------------

func test_the_slip_grows_with_the_miss() -> void:
	assert_eq(EncounterRunner.slip_for(1000, 1000, 10), 0, "met: no slip")
	assert_eq(EncounterRunner.slip_for(1000, 990, 10), 10, "a near miss costs the act's slip")
	assert_eq(EncounterRunner.slip_for(1000, 500, 10), 20, "missing by half costs double")
	assert_eq(EncounterRunner.slip_for(1000, 0, 10), 30, "a total miss costs three times")
	assert_eq(EncounterRunner.slip_for(0, 0, 10), 0, "no target, no slip")


func test_meeting_the_target_gives_grip_back() -> void:
	assert_eq(EncounterRunner.grip_back_for(1000, 999), 0)
	assert_eq(EncounterRunner.grip_back_for(1000, 1000), EncounterRunner.TARGET_MET_GRIP)
	assert_eq(EncounterRunner.grip_back_for(1000, 1250), EncounterRunner.TARGET_BEATEN_GRIP, "beaten by a quarter")
	var s := RunState.new()
	s.grip = 50
	var runner := EncounterRunner.new(s, _target_route())
	runner.target_points = 10
	runner.target_slip_grip = 15
	var result := runner.run_to_end()
	assert_true(result.target_met)
	assert_eq(result.target_grip_back, EncounterRunner.TARGET_BEATEN_GRIP)
	assert_eq(s.grip, 50 - 10 + EncounterRunner.TARGET_BEATEN_GRIP, "the Grip back lands at the top")


func test_the_streak_grows_on_clean_climbs_and_breaks_on_a_miss_or_slip() -> void:
	var e := ExpeditionState.create(_config(), 3)
	var n := e.reachable()[0]
	e.enter(n.id)
	var clean := EncounterResult.new()
	clean.completed = true
	clean.target_points = 100
	clean.target_score = 120
	clean.target_met = true
	e.finish_section(n, clean, e.make_run_state())
	e.finish_section(n, clean, e.make_run_state())
	assert_eq(e.streak, 2)
	assert_true(absf(e.make_run_state().score_multiplier - 1.44) < 0.001, "1.2 x 1.2")
	var slipped := EncounterResult.new()
	slipped.completed = true
	slipped.slipped = true
	e.finish_section(n, slipped, e.make_run_state())
	assert_eq(e.streak, 0, "a slip ends the streak")
	assert_eq(e.streak_lost, 2)
	assert_eq(e.make_run_state().score_multiplier, 1.0)
	e.finish_section(n, clean, e.make_run_state())
	var missed := EncounterResult.new()
	missed.completed = true
	missed.target_points = 100
	missed.target_score = 50
	missed.target_met = false
	e.finish_section(n, missed, e.make_run_state())
	assert_eq(e.streak, 0, "a missed target ends the streak")
	assert_eq(e.best_streak, 2)


func test_the_streak_is_saved() -> void:
	var e := ExpeditionState.create(_config(), 5)
	e.streak = 3
	e.best_streak = 4
	var back: Dictionary = RunSave.from_dict(JSON.parse_string(JSON.stringify(RunSave.to_dict(e, null))), _config())
	var e2: ExpeditionState = back.expedition
	assert_eq(e2.streak, 3)
	assert_eq(e2.best_streak, 4)
