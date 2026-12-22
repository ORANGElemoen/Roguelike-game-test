extends "res://tests/test_case.gd"
## The card pool: every card file loads, is well formed and works in a
## real climb.

const ROUTE := "res://resources/encounters/broken_ridge.tres"
const STARTER := "res://resources/decks/starter_deck.tres"


func test_pool_loads_every_card_with_unique_ids() -> void:
	var pool := CardPool.load_all()
	assert_true(pool.size() >= 35, "pool has %d cards" % pool.size())
	var seen := {}
	for card in pool.cards:
		assert_false(String(card.id).is_empty(), card.resource_path)
		assert_false(seen.has(card.id), "duplicate id %s" % card.id)
		seen[card.id] = true
		assert_false(card.display_name.is_empty(), String(card.id))
		assert_false(card.description.is_empty(), String(card.id))


func test_cards_are_well_formed_by_kind() -> void:
	for card in CardPool.load_all().cards:
		var id := String(card.id)
		if card.is_active():
			assert_true(card.play_windows != 0, id + " has no play windows")
			assert_false(card.play_effects.is_empty(), id + " has no play effects")
			assert_eq(card.equipment_slot, CardDefinition.EquipmentSlot.NONE, id)
		elif card.is_equipment():
			assert_true(card.equipment_slot != CardDefinition.EquipmentSlot.NONE, id + " has no slot")
			assert_false(card.triggers.is_empty(), id)
		else:
			assert_true(not card.triggers.is_empty() or card.copies_left, id + " has no triggers")
			assert_eq(card.equipment_slot, CardDefinition.EquipmentSlot.NONE, id)


func test_every_slot_has_at_least_two_items() -> void:
	var counts := {}
	for card in CardPool.load_all().cards:
		if card.is_equipment():
			counts[card.equipment_slot] = int(counts.get(card.equipment_slot, 0)) + 1
	for slot in PlayerDeck.SLOTS:
		assert_true(int(counts.get(slot, 0)) >= 2, CardDefinition.equipment_slot_name(slot))


## Each passive card added to the starter build still plays The Broken
## Ridge to the end, and each active card can be played somewhere.
func test_every_card_plays_in_a_real_climb() -> void:
	var pool := CardPool.load_all()
	var route: RouteDefinition = load(ROUTE)
	var starter: DeckPreset = load(STARTER)
	for card in pool.cards:
		var m := CardManager.new()
		for c in starter.build:
			m.add_card(c)
		var actives: Array[CardDefinition] = []
		if card.is_active():
			actives.append(card)
		elif not m.has_card(card.id):
			m.add_card(card)
		var state := RunState.new()
		state.momentum = 40  # so Momentum-cost cards are affordable at the start
		var runner := EncounterRunner.new(state, route, m, actives)
		runner.start()
		var played := false
		while runner.has_next_beat() or runner.has_open_window():
			if runner.has_open_window() and card.is_active() and not played:
				played = runner.play_active(card) == ""
			if not runner.has_next_beat():
				break
			runner.step()
		assert_true(runner.is_finished(), String(card.id))
		if card.is_active():
			assert_true(played, String(card.id) + " was never playable")


func test_chalk_up_and_steady_breathing_fire_on_the_ledge() -> void:
	var pool := CardPool.load_all()
	var m := CardManager.new()
	m.add_card(pool.get_card(&"chalk_up"))
	m.add_card(pool.get_card(&"steady_breathing"))
	var runner := EncounterRunner.new(RunState.new(), load(ROUTE), m)
	runner.run_to_end()
	var fired := {}
	for rec in runner.trigger_log.records:
		fired[rec.card_id] = true
	assert_true(fired.has(&"chalk_up"))
	assert_true(fired.has(&"steady_breathing"))


func test_hazard_reader_fires_after_a_cancelled_hazard() -> void:
	var pool := CardPool.load_all()
	var m := CardManager.new()
	m.add_card(pool.get_card(&"hazard_reader"))
	var state := RunState.new()
	state.hazard_wards = 1
	var runner := EncounterRunner.new(state, load(ROUTE), m)
	runner.run_to_end()
	var fired := false
	for rec in runner.trigger_log.records:
		fired = fired or rec.card_id == &"hazard_reader"
	assert_true(fired)


func test_sticky_gloves_give_grip_back_after_a_slip() -> void:
	var pool := CardPool.load_all()
	var route: RouteDefinition = load(ROUTE)
	var plain := EncounterRunner.new(RunState.new(), route)
	plain.run_to_end()
	var m := CardManager.new()
	m.add_card(pool.get_card(&"sticky_gloves"))
	var gloved := EncounterRunner.new(RunState.new(), route, m)
	gloved.run_to_end()
	assert_true(gloved.result.final_state.grip > plain.result.final_state.grip,
			"%d vs %d" % [gloved.result.final_state.grip, plain.result.final_state.grip])


func test_guide_rope_pays_momentum_for_the_safer_route() -> void:
	var pool := CardPool.load_all()
	var m := CardManager.new()
	m.add_card(pool.get_card(&"guide_rope"))
	var runner := EncounterRunner.new(RunState.new(), load(ROUTE), m)
	runner.start()
	while runner.window == null or runner.window.kind != DecisionWindow.Kind.HAZARD:
		runner.step()
	var before := runner.state.momentum
	assert_true(runner.take_safer_route())
	assert_eq(runner.state.momentum, before + 10)
