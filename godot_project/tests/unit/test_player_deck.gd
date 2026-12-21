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


func test_starter_has_fewer_passives_than_actives() -> void:
	var d := _starter()
	assert_eq(d.technique_count(), 3)
	assert_eq(d.equipment_count(), 1)
	assert_eq(d.actives.size(), 7)
	assert_eq(d.owned.size(), 11)
	assert_true(d.build.size() < d.draw_hand(1).size(), "the hand beats the passive row")
	assert_true(d.bench().is_empty())
	assert_true(d.validate().is_empty(), ", ".join(d.validate()))
	assert_eq(d.equipped(CardDefinition.EquipmentSlot.PACK).id, &"summiteers_watch")


func test_starter_build_keeps_the_default_order() -> void:
	var ids: Array = _starter().build_cards().map(func(c: CardDefinition) -> StringName: return c.id)
	assert_eq(ids, [&"dynamic_climber", &"flow_state", &"summiteers_watch", &"chalk_up"])


func test_new_cards_fill_free_room_then_go_to_the_bench() -> void:
	var d := PlayerDeck.new()
	for i in PlayerDeck.MAX_TECHNIQUES:
		assert_eq(d.add_card(_technique("t%d" % i)), P.BUILD)
	assert_eq(d.add_card(_technique("ninth")), P.BENCH)
	assert_eq(d.technique_count(), PlayerDeck.MAX_TECHNIQUES)
	assert_eq(d.bench().size(), 1)
	assert_true(d.take(d.bench()[0]).contains("full"))


func test_climbing_deck_holds_ten_actives() -> void:
	var pool := _pool()
	var d := _starter()
	var extra := [&"dyno", &"warm_up", &"bolt_anchor"]
	for id in extra:
		assert_eq(d.add_card(pool.get_card(id)), P.HAND, String(id))
	assert_eq(d.actives.size(), PlayerDeck.MAX_ACTIVES)
	assert_eq(d.add_card(pool.get_card(&"all_in")), P.BENCH, "the climbing deck is full")
	assert_true(d.bench_card(pool.get_card(&"dyno")))
	assert_eq(d.take(pool.get_card(&"all_in")), "")
	assert_eq(d.place_of(pool.get_card(&"all_in")), P.HAND)
	assert_eq(d.place_of(pool.get_card(&"dyno")), P.BENCH)


func test_draw_hand_is_seeded_and_in_deck_order() -> void:
	var pool := _pool()
	var d := _starter()
	for id in [&"dyno", &"warm_up", &"bolt_anchor"]:
		d.add_card(pool.get_card(id))
	var a := d.draw_hand(42)
	assert_eq(a.size(), PlayerDeck.HAND_SIZE)
	assert_eq(a, d.draw_hand(42), "same seed, same hand")
	var last := -1
	for c in a:
		var i := d.actives.find(c)
		assert_true(i > last, "kept in deck order")
		last = i
	var differs := false
	for seed in 20:
		differs = differs or d.draw_hand(seed) != a
	assert_true(differs, "other seeds deal other hands")


func test_small_climbing_deck_deals_every_card() -> void:
	var pool := _pool()
	var d := PlayerDeck.new()
	d.add_card(pool.get_card(&"brace"))
	d.add_card(pool.get_card(&"dyno"))
	assert_eq(d.draw_hand(5).size(), 2)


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
	var a := d.actives[0]
	d.move_in_hand(0, 1)
	assert_eq(d.actives[1], a)


func test_deck_feeds_the_encounter_in_order() -> void:
	var d := _starter()
	d.move_in_build(1, 0)  # Flow State first
	var m := CardManager.new()
	for c in d.build_cards():
		m.add_card(c)
	var runner := EncounterRunner.new(RunState.new(), load("res://resources/encounters/broken_ridge.tres"), m, d.draw_hand(7))
	assert_eq(m.cards[0].id, &"flow_state")
	assert_eq(runner.active_cards.size(), PlayerDeck.HAND_SIZE)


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
	assert_eq(d.technique_count(), 2)
