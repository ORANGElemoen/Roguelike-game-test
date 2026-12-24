extends "res://tests/test_case.gd"
## v0.2: each act's major challenge on the map's act panel from the act's
## first stop, and Prue sharpening a card (TraderStock.SHARPEN_PRICE). See
## "Traders" and "Major challenges" in DESIGN_DECISIONS.md.

const CONFIG := "res://resources/expedition/expedition_config.tres"


func _labels(rows: Array) -> String:
	var out: PackedStringArray = []
	for r in rows:
		out.append(String(r[1]))
		out.append(String(r[2]))
	return " | ".join(out)


func test_act_panel_names_each_acts_major_challenge_and_rules() -> void:
	var e := ExpeditionState.create(load(CONFIG), 5)
	assert_eq(e.map.act_count(), 3, "three acts")
	for a in e.map.act_count():
		var act := e.map.act(a)
		var text := _labels(MapScreen.crux_rows(act))
		assert_true(act.crux_name != "", "act %d has a major challenge" % a)
		assert_true(text.contains(act.crux_name.to_upper()), "act %d's panel names %s: %s" % [a, act.crux_name, text])
		for rule in act.crux_rules:
			assert_true(text.contains(rule.display_name), "act %d's panel lists %s" % [a, rule.display_name])
			assert_true(text.contains(rule.short_text), "act %d's panel says what %s does" % [a, rule.display_name])
	assert_true(_labels(MapScreen.crux_rows(e.map.act(0))).contains("THE OLD BUTTRESS"), "Act I: The Old Buttress")
	assert_eq(MapScreen.crux_rows(null), [], "no act, no rows")


func test_sharpen_costs_sixty_and_gives_the_plus_version_in_place() -> void:
	assert_eq(TraderStock.SHARPEN_PRICE, 60, "the price")
	var e := ExpeditionState.create(load(CONFIG), 5)
	e.deck.add_supplies(200)
	var stock := TraderStock.make(e.deck, CardPool.load_all(), 1)
	var card: CardDefinition = e.deck.build[0]
	assert_false(card.is_plus, "the starter card is plain")
	var supplies := e.deck.supplies
	assert_eq(stock.why_not_sharpen_card(e, card), "", "Prue can sharpen it")
	assert_eq(stock.sharpen_card(e, card), "")
	assert_eq(e.deck.supplies, supplies - TraderStock.SHARPEN_PRICE, "60 Supplies taken")
	var up := CardUpgrades.upgraded(card)
	assert_false(e.deck.owns(card), "the plain card is gone")
	assert_true(e.deck.owns(up), "the deck holds the + version")
	assert_eq(e.deck.build[0], up, "in the same place in the passive row")
	assert_eq(up.id, StringName(String(card.id) + CardUpgrades.PLUS_SUFFIX), "exactly the card's normal + version")


func test_sharpen_is_once_per_visit() -> void:
	var e := ExpeditionState.create(load(CONFIG), 5)
	e.deck.add_supplies(500)
	var pool := CardPool.load_all()
	var stock := TraderStock.make(e.deck, pool, 1)
	assert_eq(stock.sharpen_card(e, e.deck.actives[0]), "")
	assert_eq(stock.why_not_sharpen(e), "Prue sharpens one card a visit.")
	var supplies := e.deck.supplies
	assert_eq(stock.sharpen_card(e, e.deck.actives[1]), "Prue sharpens one card a visit.", "not twice at one stall")
	assert_eq(e.deck.supplies, supplies, "nothing taken the second time")
	assert_false(e.deck.actives[1].is_plus, "the second card stays plain")
	var next := TraderStock.make(e.deck, pool, 2)
	assert_eq(next.why_not_sharpen(e), "", "the next stall sharpens again")


func test_cant_sharpen_a_plus_card_or_without_supplies() -> void:
	var e := ExpeditionState.create(load(CONFIG), 5)
	var stock := TraderStock.make(e.deck, CardPool.load_all(), 1)
	var card: CardDefinition = e.deck.actives[0]
	assert_eq(stock.why_not_sharpen(e), "Needs 60 Supplies (you have %d)." % e.deck.supplies, "Prue says what it costs")
	assert_true(stock.sharpen_card(e, card) != "", "no Supplies, no sharpening")
	assert_false(e.deck.actives[0].is_plus)
	e.deck.add_supplies(200)
	var up := e.deck.upgrade_card(card)
	var supplies := e.deck.supplies
	assert_eq(stock.why_not_sharpen_card(e, up), "%s is already sharpened." % up.display_name, "a + card says why")
	assert_eq(stock.sharpen_card(e, up), "%s is already sharpened." % up.display_name)
	assert_eq(e.deck.supplies, supplies, "nothing taken")
	assert_false(stock.card_sharpened, "the visit's sharpening is still there")


func test_the_picker_lists_plus_cards_but_wont_take_them() -> void:
	var e := ExpeditionState.create(load(CONFIG), 5)
	e.deck.add_supplies(200)
	var up := e.deck.upgrade_card(e.deck.actives[0])
	var stock := TraderStock.make(e.deck, CardPool.load_all(), 1)
	var cards := PackPicker.cards_of(e.deck)
	assert_true(cards.has(up), "the + card is listed")
	var takeable := 0
	for c in cards:
		if stock.why_not_sharpen_card(e, c) == "":
			takeable += 1
	assert_eq(takeable, cards.size() - 1, "every other card can be sharpened")


func test_autopilot_sharpens_its_best_card_with_supplies_to_spare() -> void:
	var e := ExpeditionState.create(load(CONFIG), 5)
	var stock := TraderStock.make(e.deck, CardPool.load_all(), 1)
	assert_eq(ExpeditionAutopilot.best_to_sharpen(e, stock), null, "no Supplies: nothing")
	e.deck.add_supplies(TraderStock.SHARPEN_PRICE)
	var best := ExpeditionAutopilot.best_to_sharpen(e, stock)
	assert_true(best != null and not best.is_active(), "a passive-row card first (%s)" % (best.display_name if best != null else "none"))
	e.deck.add_supplies(500)
	var said := ExpeditionAutopilot.shop(e, stock)
	assert_true(said.contains("sharpened"), "the autopilot sharpens at the stall: %s" % said)
	assert_true(stock.card_sharpened)
