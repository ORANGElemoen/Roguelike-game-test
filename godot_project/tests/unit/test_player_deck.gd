extends "res://tests/test_case.gd"
## Deck and loadout rules (decisions 22, 26, 27, 32).

const STARTER := "res://resources/decks/starter_deck.tres"
const P := PlayerDeck.Place


func _pool() -> CardPool:
	return CardPool.load_all()


func _starter() -> PlayerDeck:
	return PlayerDeck.from_preset(load(STARTER))


func _technique(id: String) -> CardDefinition:
	var c := CardDefinition.new()
	c.id = StringName(id)
	c.display_name = id.capitalize()
	return c


func test_starter_is_four_techniques_one_equipment_two_actives() -> void:
	var d := _starter()
	assert_eq(d.technique_count(), 4)
	assert_eq(d.equipment_count(), 1)
	assert_eq(d.hand.size(), 2)
	assert_eq(d.owned.size(), 7)
	assert_true(d.bench().is_empty())
	assert_true(d.validate().is_empty(), ", ".join(d.validate()))
	assert_eq(d.equipped(CardDefinition.EquipmentSlot.PACK).id, &"summiteers_watch")


func test_starter_build_keeps_the_default_order() -> void:
	var ids: Array = _starter().build_cards().map(func(c: CardDefinition) -> StringName: return c.id)
	assert_eq(ids, [&"dynamic_climber", &"flow_state", &"summiteers_watch", &"precision_footwork", &"chalk_up"])


func test_new_cards_fill_free_room_then_go_to_the_bench() -> void:
	var d := PlayerDeck.new()
	for i in PlayerDeck.MAX_TECHNIQUES:
		assert_eq(d.add_card(_technique("t%d" % i)), P.BUILD)
	assert_eq(d.add_card(_technique("ninth")), P.BENCH)
	assert_eq(d.technique_count(), PlayerDeck.MAX_TECHNIQUES)
	assert_eq(d.bench().size(), 1)
	assert_true(d.take(d.bench()[0]).contains("full"))


func test_hand_holds_three_actives() -> void:
	var pool := _pool()
	var d := _starter()
	assert_eq(d.add_card(pool.get_card(&"last_push")), P.HAND)
	assert_eq(d.add_card(pool.get_card(&"dyno")), P.BENCH)
	assert_eq(d.active_cards().size(), 3)
	assert_true(d.bench_card(pool.get_card(&"last_push")))
	assert_eq(d.take(pool.get_card(&"dyno")), "")
	assert_eq(d.place_of(pool.get_card(&"dyno")), P.HAND)
	assert_eq(d.place_of(pool.get_card(&"last_push")), P.BENCH)


func test_equipment_one_per_slot_and_swaps_in_place() -> void:
	var pool := _pool()
	var d := _starter()
	var rope := pool.get_card(&"guide_rope")  # Pack, like the Watch
	assert_eq(d.add_card(rope), P.BENCH, "the Pack slot is taken")
	var gloves := pool.get_card(&"sticky_gloves")
	assert_eq(d.add_card(gloves), P.BUILD, "the Hands slot is free")
	var watch_index := d.build.find(pool.get_card(&"summiteers_watch"))
	assert_true(d.take_preview(rope).contains("Replaces Summiteer's Watch"))
	assert_eq(d.take(rope), "")
	assert_eq(d.build.find(rope), watch_index, "takes the swapped item's place in the order")
	assert_eq(d.place_of(pool.get_card(&"summiteers_watch")), P.BENCH)
	assert_true(d.validate().is_empty())


func test_equipment_does_not_count_as_a_technique() -> void:
	var pool := _pool()
	var d := PlayerDeck.new()
	for i in PlayerDeck.MAX_TECHNIQUES:
		d.add_card(_technique("t%d" % i))
	assert_eq(d.add_card(pool.get_card(&"approach_shoes")), P.BUILD)
	assert_eq(d.build.size(), PlayerDeck.MAX_TECHNIQUES + 1)


func test_no_duplicates() -> void:
	var pool := _pool()
	var d := _starter()
	var before := d.owned.size()
	d.add_card(pool.get_card(&"flow_state"))
	assert_eq(d.owned.size(), before)


func test_reorder_build_and_hand() -> void:
	var d := _starter()
	var first := d.build[0]
	d.move_in_build(0, 2)
	assert_eq(d.build[2], first)
	var a := d.hand[0]
	d.move_in_hand(0, 1)
	assert_eq(d.hand[1], a)


func test_deck_feeds_the_encounter_in_order() -> void:
	var d := _starter()
	d.move_in_build(1, 0)  # Flow State first
	var m := CardManager.new()
	for c in d.build_cards():
		m.add_card(c)
	var runner := EncounterRunner.new(RunState.new(), load("res://resources/encounters/broken_ridge.tres"), m, d.active_cards())
	assert_eq(m.cards[0].id, &"flow_state")
	assert_eq(runner.active_cards.size(), 2)


func test_round_trip_through_a_dictionary() -> void:
	var pool := _pool()
	var d := _starter()
	d.add_card(pool.get_card(&"guide_rope"))
	d.move_in_build(0, 3)
	d.add_supplies(42)
	var back := PlayerDeck.from_dict(d.to_dict(), pool)
	assert_eq(back.to_dict(), d.to_dict())


func test_remove_card() -> void:
	var d := _starter()
	var c := d.build[0]
	assert_true(d.remove_card(c))
	assert_false(d.owns(c))
	assert_eq(d.technique_count(), 3)
