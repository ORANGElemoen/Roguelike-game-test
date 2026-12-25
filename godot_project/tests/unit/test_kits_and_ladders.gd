extends "res://tests/test_case.gd"
## Kits and ladders (Stage 8): each starting kit climbs its own grade
## ladder, profiles from before keep their open grades on every kit, and
## every card in the deck at a summit keeps that grade as a chalk mark.

const CONFIG := "res://resources/expedition/expedition_config.tres"
const PROFILE := "user://test_ladders_profile.json"


func _config() -> ExpeditionConfig:
	return load(CONFIG)


func _fresh_profile() -> PlayerProfile:
	PlayerProfile.path = PROFILE
	PlayerProfile.delete()
	return PlayerProfile.current()


## A finished run with [param kit] at [param grade]: a summit, or a fall in
## Act I.
func _run(grade: int, kit: StringName, won: bool, seed: int = 3) -> ExpeditionState:
	var e := RunSetup.make(_config(), seed, grade, kit)
	if won:
		for id in e.map.crux_ids:
			e.visited.append(id)
		e.status = ExpeditionState.Status.WON
	else:
		for n in e.map.nodes:
			if n.kind == MapNode.Kind.CLIMB and n.act == 0:
				e.visited.append(n.id)
				break
		e.status = ExpeditionState.Status.LOST
	e.sections_climbed = 6
	e.score = 1000
	return e


# ---- Per-kit ladders --------------------------------------------------------------------------

func test_a_summit_opens_the_next_grade_for_that_kit_only() -> void:
	var p := _fresh_profile()
	for kit in Unlocks.KITS:
		assert_eq(p.kit_top_grade(kit), 0, "%s starts at the standard grade" % kit)
	var news := p.record_run(_run(0, &"alpinist", true))
	assert_eq(p.kit_top_grade(&"alpinist"), 1, "the Alpinist's summit opens Grade 1 for the Alpinist")
	assert_eq(p.kit_top_grade(&"starter"), 0, "the starter's ladder is untouched")
	assert_eq(p.kit_top_grade(&"big_wall"), 0, "and so is the Big Wall's")
	assert_eq(p.highest_grade, 1, "highest_grade is the highest open on any kit")
	var g: Array = news.filter(func(u: Dictionary) -> bool: return u.kind == "grade")
	assert_eq(g.size(), 1, "one grade opened")
	assert_eq(String(g[0].kit), "alpinist", "the news names the kit")
	assert_true(String(g[0].text).contains("Alpinist"), "and says so: %s" % g[0].text)
	assert_true(p.kit_summited(&"alpinist", 0), "a tick for the Alpinist at grade 0")
	assert_false(p.kit_summited(&"starter", 0), "none for the starter")
	assert_true(p.grade_open(1, &"alpinist") and not p.grade_open(1, &"starter"), "grade_open asks the kit's own ladder")
	PlayerProfile.delete()


func test_each_ladder_climbs_one_grade_at_a_time() -> void:
	var p := _fresh_profile()
	p.record_run(_run(0, &"starter", true))
	p.record_run(_run(0, &"starter", true))
	assert_eq(p.kit_top_grade(&"starter"), 1, "a second summit at grade 0 opens nothing more")
	p.record_run(_run(1, &"starter", true))
	assert_eq(p.kit_top_grade(&"starter"), 2, "a summit at the kit's top grade opens the next")
	p.record_run(_run(0, &"starter", true))
	assert_eq(p.kit_top_grade(&"starter"), 2, "a summit below the top opens nothing")
	p.record_run(_run(2, &"starter", false))
	assert_eq(p.kit_top_grade(&"starter"), 2, "a fall opens nothing")
	assert_eq(p.kit_summit_grades(&"starter"), [0, 1] as Array[int], "ticks at grades 0 and 1")
	assert_eq(p.kit_best_grade(&"starter"), 1)
	assert_eq(p.kit_best_grade(&"alpinist"), -1, "no summit with the Alpinist")
	for g in range(2, DifficultyGrades.MAX + 2):
		p.record_run(_run(mini(g, DifficultyGrades.MAX), &"starter", true))
	assert_eq(p.kit_top_grade(&"starter"), DifficultyGrades.MAX, "no grade above the last")
	assert_eq(LadderPanel.ticked_count(p), DifficultyGrades.MAX + 1, "every grade ticked on one row")
	PlayerProfile.delete()


func test_ladders_save_and_load_back() -> void:
	var p := _fresh_profile()
	p.record_run(_run(0, &"traders_purse", true))
	p.record_run(_run(1, &"traders_purse", true))
	PlayerProfile.reset_cache()
	var l := PlayerProfile.current()
	assert_eq(l.to_dict(), p.to_dict(), "the same profile from disk")
	assert_eq(l.kit_top_grade(&"traders_purse"), 2)
	assert_eq(l.kit_top_grade(&"starter"), 0)
	assert_eq(l.kit_summit_grades(&"traders_purse"), [0, 1] as Array[int])
	PlayerProfile.delete()


func test_a_profile_from_before_stage_8_keeps_its_grades_on_every_kit() -> void:
	var p := PlayerProfile.new()
	p.from_dict({"version": 1, "summits": 4, "highest_grade": 3, "unlocked": ["climb_25_sections"], "best_summit_grade": 2, "summits_by_grade": {"0": 2, "1": 1, "2": 1},
		"recent": [
			{"result": "summit", "grade": 2, "kit": "alpinist", "score": 30000},
			{"result": "fall", "grade": 2, "kit": "starter", "score": 9000},
			{"result": "summit", "grade": 1, "kit": "starter", "score": 31000},
		]})
	for kit in Unlocks.KITS:
		assert_eq(p.kit_top_grade(kit), 3, "%s keeps grades 0 to 3 open" % kit)
	assert_eq(p.highest_grade, 3)
	assert_true(p.kit_summited(&"alpinist", 2), "the recent Alpinist summit at grade 2 is ticked")
	assert_true(p.kit_summited(&"starter", 1), "and the starter's at grade 1")
	assert_false(p.kit_summited(&"starter", 2), "a fall is no tick")
	assert_false(p.kit_summited(&"starter", 0), "older summits didn't keep their kit, so no tick is made up")
	assert_eq(LadderPanel.cell_state(p, &"big_wall", 3), "next", "the next cell is each kit's top grade")
	assert_eq(LadderPanel.cell_state(p, &"big_wall", 1), "open", "grades below it are open, not ticked")
	assert_eq(LadderPanel.cell_state(p, &"big_wall", 4), "shut")
	# Saving writes the ladders; loading them doesn't migrate again.
	var d := p.to_dict()
	assert_true(d.has("kit_grades") and d.has("kit_summits") and d.has("card_grades"), "the new fields are saved")
	assert_eq(int(d.highest_grade), 3, "highest_grade is still written for older builds")
	var again := PlayerProfile.new()
	again.from_dict(d)
	assert_eq(again.to_dict(), d, "a saved Stage 8 profile loads back the same")
	# A summit after the move raises only that kit.
	p.record_run(_run(3, &"big_wall", true))
	assert_eq(p.kit_top_grade(&"big_wall"), 4)
	assert_eq(p.kit_top_grade(&"alpinist"), 3)


func test_a_fresh_profile_from_disk_has_no_ladders() -> void:
	var p := PlayerProfile.new()
	p.from_dict({"version": 1})
	assert_eq(p.highest_grade, 0)
	assert_eq(LadderPanel.ticked_count(p), 0)
	assert_eq(p.cards_marked(), 0)
	assert_eq(LadderPanel.cell_state(p, &"starter", 0), "next", "the starter's next is the standard grade")
	assert_eq(LadderPanel.cell_state(p, &"alpinist", 0), "kit_locked", "a locked kit's row is locked")


func test_run_setup_still_makes_the_grade_and_kit() -> void:
	var e := RunSetup.make(_config(), 5, 2, &"big_wall")
	assert_eq(e.grade, 2)
	assert_eq(e.kit, &"big_wall")


# ---- Card marks -------------------------------------------------------------------------------

func test_a_summit_chalks_every_card_in_the_deck_with_its_grade() -> void:
	var p := _fresh_profile()
	var e := _run(2, &"big_wall", true)
	var families := {}
	for c in e.deck.owned:
		families[String(c.family_id())] = true
	assert_true(families.size() > 0, "the kit has cards")
	p.record_run(e)
	for f in families:
		assert_eq(p.card_grade(StringName(f)), 2, "%s carries Grade 2" % f)
	var old := ExpeditionGame.use_pitch
	ExpeditionGame.use_pitch = false
	assert_eq(p.cards_marked(), families.size(), "one mark per v0.2 card family")
	ExpeditionGame.use_pitch = old
	# A lower summit doesn't lower a mark; a higher one raises it.
	p.record_run(_run(0, &"big_wall", true))
	var some := StringName(families.keys()[0])
	assert_eq(p.card_grade(some), 2, "a lower summit keeps the higher mark")
	p.record_run(_run(4, &"big_wall", true))
	assert_eq(p.card_grade(some), 4, "a higher summit raises it")
	PlayerProfile.delete()


func test_a_fall_chalks_no_card() -> void:
	var p := _fresh_profile()
	p.record_run(_run(3, &"alpinist", false))
	assert_eq(p.cards_marked(), 0, "a fall leaves no mark")
	assert_eq(p.card_grade(&"brace"), -1)
	PlayerProfile.delete()


func test_a_sharpened_card_marks_its_family() -> void:
	var p := _fresh_profile()
	var e := _run(1, &"starter", true)
	var first := e.deck.actives[0]
	var fam := first.family_id()
	e.deck.upgrade_card(first)
	p.record_run(e)
	assert_eq(p.card_grade(fam), 1, "the \"+\" card's family is marked")
	var plus: CardDefinition = null
	for c in e.deck.owned:
		if c.is_plus:
			plus = c
	assert_true(plus != null and p.card_grade(plus.id) == 1, "looking it up by the \"+\" id finds the family's mark")
	PlayerProfile.delete()


func test_card_views_show_the_mark_only_when_asked_and_there_is_one() -> void:
	var p := _fresh_profile()
	p.record_run(_run(3, &"starter", true))
	var card: CardDefinition = Unlocks.kit_preset(&"starter").build[0]
	var v := CardView.new()
	v.show_chalk = true
	v.setup(card, CardView.Layout.COMPACT, 0)
	assert_eq(v.chalk_grade, 3, "a card from the summit deck shows Grade 3")
	assert_true(v._mark.visible, "and its mark is shown")
	var plain := CardView.new()
	plain.setup(card, CardView.Layout.COMPACT, 0)
	assert_eq(plain.chalk_grade, -1, "the climbing HUD's cards don't ask, so show none")
	assert_false(plain._mark.visible)
	var other: CardDefinition = null
	for c in CardPool.load_all().cards:
		if p.card_grade(c.id) < 0:
			other = c
			break
	var none := CardView.new()
	none.show_chalk = true
	none.setup(other, CardView.Layout.FULL, 0)
	assert_eq(none.chalk_grade, -1, "a card never at the summit has no mark")
	assert_false(none._mark.visible)
	assert_true(LadderPanel.cards_text(p).begins_with("Cards summited with: %d of " % p.cards_marked()), LadderPanel.cards_text(p))
	for view in [v, plain, none]:
		view.free()
	PlayerProfile.delete()
