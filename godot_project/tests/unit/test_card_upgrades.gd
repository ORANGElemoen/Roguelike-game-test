extends "res://tests/test_case.gd"
## Card upgrades and copies (CardUpgrades, PlayerDeck.gain_card): duplicates
## from rewards and traders merge into a "+" card or are kept as a copy.

const STARTER := "res://resources/decks/starter_deck.tres"


func _starter() -> PlayerDeck:
	return PlayerDeck.from_preset(load(STARTER))


func test_stronger_numbers() -> void:
	assert_eq(CardUpgrades.stronger_int(10), 15)
	assert_eq(CardUpgrades.stronger_int(8), 12)
	assert_eq(CardUpgrades.stronger_int(15), 25)
	assert_eq(CardUpgrades.stronger_int(20), 30)
	assert_eq(CardUpgrades.stronger_int(2), 3)
	assert_eq(CardUpgrades.stronger_factor(2.0), 2.5)
	assert_eq(CardUpgrades.stronger_factor(1.5), 1.75)


func test_every_card_has_a_plus_version_with_matching_text() -> void:
	var pool := CardPool.load_all()
	for card in pool.cards:
		var up := CardUpgrades.upgraded(card)
		assert_true(up != card and up.is_plus, "%s upgrades" % card.id)
		assert_eq(String(up.id), String(card.id) + "_plus")
		assert_eq(up.display_name, card.display_name + "+")
		assert_eq(int(up.get_meta(&"description_misses", -1)), 0, "%s: every changed number is in the text (%s)" % [card.id, up.description])
		assert_true(up.description != card.description or up.cost_momentum + up.cost_stamina < card.cost_momentum + card.cost_stamina, "%s+ is better: %s" % [card.id, up.description])
		assert_true(CardUpgrades.upgraded(card) == up, "the same object every time")
		assert_true(pool.get_card(up.id) == up, "the pool finds %s" % up.id)
		assert_eq(up.family_id(), card.family_id())


func test_plus_text_examples() -> void:
	var pool := CardPool.load_all()
	assert_eq(CardUpgrades.upgraded(pool.get_card(&"dynamic_climber")).description, "+15 Momentum on a successful difficult movement.")
	assert_eq(CardUpgrades.upgraded(pool.get_card(&"dyno")).description, "+15 Momentum, and your next movement scores x2.5 points.")
	assert_eq(CardUpgrades.upgraded(pool.get_card(&"nerves_of_steel")).description, "A success with Grip below 40: x2.5 its points so far.")
	assert_eq(CardUpgrades.upgraded(pool.get_card(&"chalk_pause")).description, "+12 Grip and +12 Stamina now.")
	var brace := CardUpgrades.upgraded(pool.get_card(&"brace"))
	assert_eq(brace.cost_stamina, 8, "a ward card costs less instead")


func test_plus_card_really_is_stronger_in_play() -> void:
	var pool := CardPool.load_all()
	var base := pool.get_card(&"emergency_supplies")
	var up := CardUpgrades.upgraded(base)
	assert_eq((base.play_effects[0] as ChangeGripEffect).amount, 20, "the original is untouched")
	assert_eq((up.play_effects[0] as ChangeGripEffect).amount, 30)


func test_duplicate_merges_in_place() -> void:
	var pool := CardPool.load_all()
	var d := _starter()
	var tech := d.build[0]
	assert_true(d.owns_family(tech))
	assert_true(d.can_merge(tech))
	assert_true(d.add_preview(tech).contains("merge into %s+" % tech.display_name), d.add_preview(tech))
	var up := d.gain_card(tech, true)
	assert_true(up.is_plus)
	assert_true(d.build[0] == up, "the + card takes the same place in the build")
	assert_false(d.owns(tech), "the original merged away")
	assert_eq(d.owned.size(), 11, "no extra card")
	assert_false(d.can_merge(tech), "one upgrade per card")
	assert_true(d.add_preview(tech).contains("second copy"), d.add_preview(tech))
	assert_true(d.validate().is_empty(), str(d.validate()))


func test_keep_both_adds_a_copy() -> void:
	var d := _starter()
	var act := d.actives[0]
	var copy := d.gain_card(act, false)
	assert_eq(String(copy.id), String(act.id) + "@2")
	assert_eq(copy.display_name, act.display_name)
	assert_true(d.owns(act) and d.owns(copy))
	assert_eq(d.family_of(act).size(), 2)
	assert_true(d.actives.has(copy), "a second active card joins the climbing deck")
	var third := d.gain_card(act, false)
	assert_eq(String(third.id), String(act.id) + "@3")
	# Merging later upgrades one of them.
	var up := d.gain_card(act, true)
	assert_true(up.is_plus)
	assert_eq(d.family_of(act).size(), 3)


func test_upgrades_and_copies_survive_a_save() -> void:
	var pool := CardPool.load_all()
	var d := _starter()
	d.gain_card(d.build[0], true)
	d.gain_card(d.actives[0], false)
	d.gain_card(d.actives[1], true)
	var loaded := PlayerDeck.from_dict(d.to_dict(), pool)
	assert_eq(loaded.to_dict(), d.to_dict())
	assert_true(loaded.build[0].is_plus)
	assert_true(loaded.build[0] == d.build[0], "the same card objects")


func test_a_copy_plays_separately_in_an_encounter() -> void:
	var pool := CardPool.load_all()
	var card := pool.get_card(&"emergency_supplies")
	var copy := CardUpgrades.copy_of(card, 2)
	assert_true(copy != card and copy.id != card.id, "its own id, so the runner counts it as its own card")
	assert_eq(copy.family_id(), &"emergency_supplies")
	assert_true(pool.get_card(&"emergency_supplies@2") == copy)
	assert_true(pool.get_card(&"emergency_supplies_plus@2") == CardUpgrades.copy_of(CardUpgrades.upgraded(card), 2))
	assert_true(pool.get_card(&"nothing_plus") == null)
