extends "res://tests/test_case.gd"
## Stage 3 of the builds plan (24 Dec 2026): the four builds' cards, Grip
## as a card cost, rewards that lean toward your build, and lightening your
## pack at Prue's stall.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const NEW_IDS := [&"iron_grip", &"white_knuckles", &"death_grip", &"shake_out", &"long_haul", &"second_lungs",
	&"grind", &"big_push", &"ride_it_out", &"hanging_on", &"let_go"]


func _pool() -> CardPool:
	return CardPool.load_all()


func _fire(card: CardDefinition, state: RunState, event_type: int) -> void:
	var event := ClimbEvent.new(event_type, 0, {})
	var res := BeatResolution.new(0, make_beat("test"))
	var m := CardManager.new()
	m.add_card(card)
	m.handle_event(event, state, res if event_type == ClimbEvent.Type.MOVEMENT_SUCCEEDED else null, TriggerLog.new())


func test_the_eleven_cards_are_in_the_pool_and_in_their_builds() -> void:
	var pool := _pool()
	for id in NEW_IDS:
		var c := pool.get_card(id)
		assert_true(c != null, "%s is in the pool" % id)
		if c == null:
			continue
		assert_true(CardBuilds.build_of(c) != &"", "%s belongs to a build" % id)
		assert_true(c.description != "", "%s has words" % id)
	assert_eq(CardBuilds.build_of(pool.get_card(&"iron_grip")), CardBuilds.IRON_GRIP)
	assert_eq(CardBuilds.build_of(pool.get_card(&"grind")), CardBuilds.LONG_HAUL)
	assert_eq(CardBuilds.build_of(pool.get_card(&"ride_it_out")), CardBuilds.THE_HUM)
	assert_eq(CardBuilds.build_of(pool.get_card(&"let_go")), CardBuilds.ON_THE_EDGE)
	assert_eq(CardBuilds.build_of(CardUpgrades.upgraded(pool.get_card(&"iron_grip"))), CardBuilds.IRON_GRIP, "the + version too")
	for b in CardBuilds.BUILDS:
		for id in CardBuilds.BUILDS[b].cards:
			assert_true(pool.get_card(id) != null, "%s's card %s exists" % [b, id])


func test_iron_grip_pays_only_high_on_grip() -> void:
	var card := _pool().get_card(&"iron_grip")
	var s := RunState.new()
	s.grip = 78
	_fire(card, s, ClimbEvent.Type.MOVEMENT_SUCCEEDED)
	assert_true(absf(s.score_multiplier - 1.4) < 0.001, "78 Grip: +0.4")
	var low := RunState.new()
	low.grip = 70
	_fire(card, low, ClimbEvent.Type.MOVEMENT_SUCCEEDED)
	assert_true(absf(low.score_multiplier - 1.0) < 0.001, "70 Grip: nothing")


func test_hanging_on_pays_only_low_on_grip() -> void:
	var card := _pool().get_card(&"hanging_on")
	var s := RunState.new()
	s.grip = 30
	_fire(card, s, ClimbEvent.Type.MOVEMENT_SUCCEEDED)
	assert_true(absf(s.score_multiplier - 2.0) < 0.001, "30 Grip: +1")
	var high := RunState.new()
	high.grip = 60
	_fire(card, high, ClimbEvent.Type.MOVEMENT_SUCCEEDED)
	assert_true(absf(high.score_multiplier - 1.0) < 0.001, "60 Grip: nothing")


func test_long_haul_reads_stamina() -> void:
	var card := _pool().get_card(&"long_haul")
	var s := RunState.new()
	s.stamina = 70
	_fire(card, s, ClimbEvent.Type.MOVEMENT_SUCCEEDED)
	assert_true(absf(s.score_multiplier - 1.75) < 0.001, "70 Stamina: +0.75")


func test_ride_it_out_turns_spare_momentum_into_grip() -> void:
	var card := _pool().get_card(&"ride_it_out")
	var s := RunState.new()
	s.grip = 40
	s.momentum = 35
	_fire(card, s, ClimbEvent.Type.SECTION_COMPLETED)
	assert_eq(s.grip, 62, "35 Momentum is eleven steps of 3: +22 Grip")
	assert_eq(s.momentum, 35, "the Momentum isn't spent")


func test_grip_is_a_card_cost_that_cant_take_your_last_grip() -> void:
	var let_go := _pool().get_card(&"let_go")
	assert_eq(let_go.cost_grip, 10)
	assert_true("10 Grip" in let_go.cost_text())
	var state := RunState.new()
	var actives: Array[CardDefinition] = [let_go]
	var r := EncounterRunner.new(state, load("res://resources/encounters/broken_ridge.tres"), CardManager.new(), actives)
	r.start()
	while not (r.has_open_window() and r.window.kind == DecisionWindow.Kind.HAZARD) and r.has_next_beat():
		r.step()
	state.grip = 10
	assert_true(r.why_not_playable(let_go).begins_with("Needs more than 10 Grip"), "10 Grip isn't enough")
	state.grip = 50
	var m := state.momentum
	var mult := state.score_multiplier
	assert_eq(r.play_active(let_go), "")
	assert_eq(state.grip, 40, "paid 10 Grip")
	assert_eq(state.momentum, m + 25, "+25 Momentum")
	assert_true(absf(state.score_multiplier - mult - 1.0) < 0.001, "+1 multiplier")
	var up := CardUpgrades.upgraded(let_go)
	assert_eq(up.cost_grip, 10, "the + version keeps the cost")
	assert_eq(up.description, "Pay 10 Grip: +40 Momentum and +1.5 score multiplier.", "and gives more")


func test_rewards_lean_toward_the_build_you_started() -> void:
	var pool := _pool()
	var deck := PlayerDeck.from_preset(load("res://resources/decks/starter_deck.tres"))
	assert_eq(CardBuilds.leading(deck), &"", "the starter deck leans nowhere")
	deck.gain_card(pool.get_card(&"hanging_on"))
	assert_eq(CardBuilds.leading(deck), CardBuilds.ON_THE_EDGE)
	for seed in 20:
		var cards := RewardGenerator.draw_cards(deck, pool, RewardOffer.Tier.STRONG, seed, CardBuilds.leading(deck))
		assert_eq(cards.size(), 3)
		assert_true(CardBuilds.in_build(cards[0], CardBuilds.ON_THE_EDGE), "seed %d: the first card is an On the Edge card (%s)" % [seed, cards[0].id])
	deck.gain_card(pool.get_card(&"iron_grip"))
	assert_eq(CardBuilds.leading(deck), &"", "one key card each: a tie leans nowhere")
	deck.gain_card(pool.get_card(&"death_grip"))
	assert_eq(CardBuilds.leading(deck), CardBuilds.IRON_GRIP, "two Iron Grip cards lead")


func test_prue_takes_one_card_a_visit_for_a_rising_price() -> void:
	var pool := _pool()
	var e := ExpeditionState.create(load(CONFIG), 5)
	e.deck.add_supplies(500)
	var stock := TraderStock.make(e.deck, pool, 1)
	assert_eq(TraderStock.remove_price(e), TraderStock.REMOVE_PRICE)
	var tech: CardDefinition = e.deck.build[0]
	var supplies := e.deck.supplies
	assert_eq(stock.remove_card(e, tech), "")
	assert_false(e.deck.owns(tech), "it's gone")
	assert_eq(e.deck.supplies, supplies - TraderStock.REMOVE_PRICE)
	assert_eq(e.cards_removed, 1)
	assert_eq(stock.why_not_remove(e), "Prue takes one card a visit.")
	var next := TraderStock.make(e.deck, pool, 2)
	assert_eq(TraderStock.remove_price(e), TraderStock.REMOVE_PRICE + TraderStock.REMOVE_STEP, "the next one costs more")
	# The climbing deck keeps a full hand.
	while e.deck.actives.size() > PlayerDeck.HAND_SIZE:
		e.deck.remove_card(e.deck.actives[0])
	assert_true(next.why_not_remove_card(e, e.deck.actives[0]).begins_with("Your climbing deck needs"))
	var back: Dictionary = RunSave.from_dict(JSON.parse_string(JSON.stringify(RunSave.to_dict(e, null))), load(CONFIG))
	assert_eq((back.expedition as ExpeditionState).cards_removed, 1, "saved with the run")


func test_the_pack_picker_lists_every_card_and_says_why_not() -> void:
	var e := ExpeditionState.create(load(CONFIG), 5)
	var cards := PackPicker.cards_of(e.deck)
	assert_eq(cards.size(), e.deck.owned.size(), "every card you own")
	assert_eq(cards[0], e.deck.build[0], "the passive row first")
	var stock := TraderStock.make(e.deck, _pool(), 1)
	assert_true(stock.why_not_remove(e).begins_with("Needs"), "with no Supplies Prue says so")
