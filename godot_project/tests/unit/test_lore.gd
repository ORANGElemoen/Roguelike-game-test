extends "res://tests/test_case.gd"
## The story's words (LoreText): every line points at something that exists,
## and the screens that show the lore pick it up.


func test_every_card_line_names_a_real_card() -> void:
	var pool := CardPool.load_all()
	for id in LoreText.CARD_FLAVOUR:
		assert_true(pool.get_card(id) != null, "%s is a card" % id)


func test_upgrades_and_copies_share_their_card_line() -> void:
	assert_eq(LoreText.base_card_id(&"brace_plus"), &"brace")
	assert_eq(LoreText.base_card_id(&"brace_plus@2"), &"brace")
	assert_eq(LoreText.base_card_id(&"brace@3"), &"brace")
	var pool := CardPool.load_all()
	var watch := pool.get_card(&"summiteers_watch")
	assert_true(LoreText.card_flavour(watch).contains("Nana"), "the watch is Nana's")


func test_every_grade_has_a_page() -> void:
	assert_eq(LoreText.PAGE_YEARS.size(), DifficultyGrades.MAX + 1)
	assert_eq(LoreText.page_label(0), "June's page, 1966")
	assert_eq(LoreText.page_label(8), "June's page, 1990")


func test_every_kit_and_milestone_has_its_giver() -> void:
	for id in Unlocks.KITS:
		assert_true(LoreText.kit_origin(id) != "", "%s has an origin" % id)
	for m in Unlocks.MILESTONES:
		assert_true(LoreText.milestone_gift(m.id) != "", "%s has a giver" % m.id)


func test_mags_has_a_line_for_every_act() -> void:
	for act in 3:
		for seed in [0, 1, 2, 7]:
			assert_true(LoreText.mags_fall_line(act, seed).begins_with("Mags"), "act %d" % act)
	assert_eq(LoreText.end_line(true, 2, 0), LoreText.SUMMIT_LINE)


func test_every_act_has_an_intro() -> void:
	for act in 3:
		assert_true(LoreText.act_intro(act) != "", "act %d" % act)
	assert_eq(LoreText.act_intro(3), "")


func test_a_fall_is_sent_down() -> void:
	assert_eq(LoreText.FALL_TITLE, "SENT DOWN")
	assert_true((LoreText.FALL_REASON % ["The Old Buttress", "Grip ran out."]).begins_with("Sent down from The Old Buttress."), "the reason says where")
