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


func test_a_summit_brings_back_that_grades_page() -> void:
	var panels := LoreText.summit_panels(3, true, false)
	assert_eq(panels.size(), 4)
	assert_eq(String(panels[1].kind), "page")
	assert_true(String(panels[1].text).begins_with("1974"), "the Grade 3 page")
	assert_eq(String(panels[3].text), LoreText.JUNE_REPLIES[3])
	assert_eq(String(LoreText.summit_panels(0, true, true)[0].text), LoreText.REGISTER_FIRST)
	assert_eq(LoreText.summit_panels(3, false, false).size(), 1, "no new page: one short note")


func test_every_page_has_a_reply_and_a_year() -> void:
	assert_eq(LoreText.PAGES.size(), LoreText.PAGE_YEARS.size())
	assert_eq(LoreText.JUNE_REPLIES.size(), LoreText.PAGES.size())
	for g in LoreText.PAGES.size():
		assert_true(String(LoreText.PAGES[g]).begins_with(str(LoreText.PAGE_YEARS[g])), "page %d starts with its year" % g)


func test_the_profile_remembers_the_story() -> void:
	var old_path := PlayerProfile.path
	PlayerProfile.path = "user://test_lore_profile.json"
	var p := PlayerProfile.new()
	assert_true(p.read_page(2), "a new page")
	assert_false(p.read_page(2), "the same page again")
	p.opening_seen = true
	var q := PlayerProfile.new()
	q.from_dict(p.to_dict())
	assert_true(q.opening_seen and q.has_read_page(2) and not q.has_read_page(1), "saved and loaded")
	PlayerProfile.delete()
	PlayerProfile.path = old_path


func test_every_event_character_is_a_real_event_and_character() -> void:
	for id in LoreText.EVENT_CHARACTERS:
		assert_true(MapEventLibrary.get_event(id) != null, "%s is an event" % id)
		assert_true(LoreText.CHARACTERS.has(LoreText.event_character(id)), "%s has a character" % id)
	assert_eq(LoreText.event_character(&"storm"), &"", "the storm is the mountain's own")


func test_jeff_has_a_line_for_every_moment() -> void:
	for moment in [&"perfect", &"slip", &"rest", &"safe", &"top", &"summit"]:
		assert_true(LoreText.jeff_line(moment, 3) != "", "%s" % moment)
	assert_eq(LoreText.jeff_line(&"summit", 7), "Hello, Nana.")
	assert_eq(LoreText.JEFF_CRUX_LINES.size(), 3)
	assert_eq(LoreText.jeff_line(&"nothing", 1), "")


func test_a_portrait_shows_only_for_someone_jeff_meets() -> void:
	var p := LorePortrait.new()
	p.character = &"prue"
	assert_true(p.visible, "Prue shows")
	p.character = &""
	assert_false(p.visible, "no one, no portrait")
	p.free()


func test_the_game_is_called_summit_tally() -> void:
	assert_eq(LoreText.GAME_TITLE, "SUMMIT TALLY")
	assert_eq(String(ProjectSettings.get_setting("application/config/name")), LoreText.TITLE)
	assert_eq(MainMenu.GAME_TITLE, LoreText.GAME_TITLE)


func test_june_reply_has_its_own_painting_slot() -> void:
	var panels := LoreText.summit_panels(3, true, false)
	assert_eq(panels[2].art, &"juniper_house_reading", "Juniper House: Reading to Nana")
	assert_eq(panels[3].art, &"juniper_house_reply", "June's reply: its own painting")
	assert_eq(panels[3].art_fallback, &"juniper_house_reading", "borrows Reading to Nana until painted")
	assert_eq(LoreText.reply_panel(3), panels[3], "the register book uses the same panel")
	assert_true(ArtSlots.texture(StoryScene.ART_FOLDER, StoryScene.art_names(panels[3])) != null, "a picture always shows")


func test_the_last_page_ends_on_jeffs_own_page() -> void:
	var panels := LoreText.summit_panels(8, true, false)
	assert_eq(panels.size(), 5, "register, page, reading, reply, then the ending")
	assert_eq(StringName(panels[4].art), &"ending_jeff_page")
	assert_true(ArtSlots.texture("story", ["ending_jeff_page"]) != null, "Jeff's end page painting is saved")
	assert_eq(VoiceLines.ids_for_panel(panels[4], 5), ["narr_ending"])
	assert_eq(LoreText.summit_panels(7, true, false).size(), 4, "earlier grades stop at June's reply")
