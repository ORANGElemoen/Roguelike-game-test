extends "res://tests/test_case.gd"
## The tutorial's words and memory: How to play covers every system with
## numbers that match the game, every guided lesson has tips, and progress
## survives a save and load. Uses a test file in user://.

const PROGRESS := "user://test_tutorial_unit.cfg"


## A page point with a number the format left unfilled ("%d", "%s").
func _unfilled(text: String) -> bool:
	var re := RegEx.create_from_string("%[0-9.]*[dsf]")
	return re.search(text) != null


func _check_pages(pages: Array[Dictionary], wanted: Array, label: String) -> void:
	var ids: Array[StringName] = []
	for p in pages:
		ids.append(p.id)
		assert_true(String(p.title) != "" and String(p.lead) != "", "%s page %s has a title and a lead" % [label, p.id])
		assert_true(p.points.size() >= 3, "%s page %s has at least three points" % [label, p.id])
		for point in p.points:
			assert_false(_unfilled(point), "%s page %s has no unfilled number: %s" % [label, p.id, point])
	for want in wanted:
		assert_true(want in ids, "the %s guide has a %s page" % [label, want])


func test_v02_guide_covers_every_system() -> void:
	_check_pages(TutorialPages.v02_guide(), [&"goal", &"map", &"climb", &"resources", &"score", &"windows", &"hazards", &"build", &"targets", &"rewards", &"deck", &"stops", &"saving", &"keys"], "v0.2")


func test_v03_guide_covers_every_system() -> void:
	_check_pages(TutorialPages.pitch_guide(), [&"goal", &"map", &"turn", &"mountain", &"grip", &"metres", &"cards", &"gear", &"topout", &"deck", &"stops", &"above", &"saving", &"keys"], "v0.3")


func test_the_guide_follows_the_game_being_played() -> void:
	var old := ExpeditionGame.use_pitch
	ExpeditionGame.use_pitch = true
	assert_eq(TutorialPages.guide()[2].id, &"turn", "a v0.3 game shows the turn-based pages")
	assert_eq(TutorialPages.lesson_order(), TutorialPages.PITCH_LESSON_ORDER, "and v0.3's lessons")
	ExpeditionGame.use_pitch = false
	assert_eq(TutorialPages.guide()[2].id, &"climb", "a v0.2 game keeps the v0.2 pages")
	assert_eq(TutorialPages.lesson_order(), TutorialPages.LESSON_ORDER, "and v0.2's lessons")
	ExpeditionGame.use_pitch = old


func test_v03_pages_quote_no_v02_rules() -> void:
	var text := ""
	for p in TutorialPages.pitch_guide():
		text += String(p.lead) + " " + " ".join(p.points) + " "
	for l in TutorialPages.pitch_lessons().values():
		for t in l:
			text += String(t.text) + " "
	for old in ["points target", "Momentum", "hot meal", "slip", "passive row", "safer route", "resting ledge", "Perfect", "streak"]:
		assert_false(text.to_lower().contains(old.to_lower()), "the v0.3 tutorial never mentions %s" % old)


func test_v02_guide_numbers_come_from_the_game() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var text := ""
	for p in TutorialPages.v02_guide(config):
		text += " ".join(p.points) + " "
	assert_true(text.contains("deals %d cards" % PlayerDeck.HAND_SIZE), "the hand size")
	assert_true(text.contains("Up to %d cards per pause" % DecisionWindow.MAX_PLAYS), "plays per pause")
	assert_true(text.contains("+%d Grip and +%d Stamina" % [config.rest_camp_grip, config.rest_camp_stamina]), "the rest camp")
	assert_true(text.contains("gives back %d Stamina" % config.trail_stamina), "the walk")
	assert_true(text.contains("Act I %d" % config.acts[0].slip_grip), "the slip in Act I")
	assert_true(text.contains("hot meal for %d" % TraderStock.MEAL_PRICE), "the meal price")
	for a in config.acts:
		assert_true(text.contains(a.display_name), "names %s" % a.display_name)


func test_v03_guide_numbers_come_from_the_game() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var text := ""
	for p in TutorialPages.pitch_guide(config):
		text += " ".join(p.points) + " "
	assert_true(text.contains("draw %d cards and get %d Stamina" % [PitchRunner.HAND_SIZE, PitchRunner.STAMINA]), "the hand and Stamina")
	assert_true(text.contains("Up to %d pieces" % PitchGear.RACK_SIZE), "the rack")
	assert_true(text.contains("at %d Grip" % PitchRunner.FINGERTIPS_GRIP), "Fingertips")
	assert_true(text.contains("starts at %d" % ExpeditionState.PITCH_MAX_GRIP), "starting Grip")
	assert_true(text.contains("get back %d%% of your most Grip" % roundi(ExpeditionState.PITCH_CAMP_HEAL * 100)), "the rest camp")
	assert_true(text.contains("%d%% of the Grip you're missing" % roundi(ExpeditionState.PITCH_ACT_CAMP_SHARE * 100)), "the camp above a crux")
	assert_true(text.contains("x%s" % UIStyle.mult_text(PitchDefinition.BAND_MULT)), "the terrain bonus")
	assert_true(text.contains("%d Supplies" % PitchCardLibrary.PRUE_PRICES.rare) or text.contains("or %d Supplies" % PitchCardLibrary.PRUE_PRICES.rare), "Prue's card prices")
	for a in config.acts:
		assert_true(text.contains(a.display_name), "names %s" % a.display_name)


func _check_pictures(pages: Array[Dictionary], pitch: bool) -> void:
	var marks_of: Dictionary = TutorialPages.PITCH_PICTURE_MARKS if pitch else TutorialPages.PICTURE_MARKS
	for p in pages:
		var pic := TutorialPages.picture(p.id, pitch)
		assert_false(pic.is_empty(), "page %s has a picture" % p.id)
		if pic.is_empty():
			continue
		var tex: Texture2D = pic.texture
		assert_true(tex != null and tex.get_width() >= 1280, "page %s: the picture is sharp enough (%d wide)" % [p.id, tex.get_width() if tex != null else 0])
		if tex != null:
			assert_true(absf(tex.get_width() / float(tex.get_height()) - 16.0 / 9.0) < 0.01, "page %s: the picture is 16:9" % p.id)
		var wanted: Array = marks_of.get(p.id, [])
		assert_true(wanted.size() >= 2, "page %s names at least two marks" % p.id)
		assert_eq(pic.marks.size(), wanted.size(), "page %s: every mark is placed on the picture" % p.id)
		for m in pic.marks:
			var r: Rect2 = m.rect
			assert_true(r.has_area() and r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= 1.0001 and r.end.y <= 1.0001, "page %s: mark %s sits inside the picture" % [p.id, m.key])
			assert_true(String(m.label).length() <= 34, "page %s: mark %s's label is short (%s)" % [p.id, m.key, m.label])


func test_every_v02_guide_page_has_a_picture_with_its_marks() -> void:
	_check_pictures(TutorialPages.v02_guide(), false)


func test_every_v03_guide_page_has_a_picture_with_its_marks() -> void:
	_check_pictures(TutorialPages.pitch_guide(), true)


func _check_lessons(lessons: Dictionary, order: Array[StringName], min_tips: int, label: String) -> void:
	var total := 0
	for id in order:
		assert_true(lessons.has(id), "%s lesson %s exists" % [label, id])
		var tips: Array = lessons.get(id, [])
		total += tips.size()
		assert_true(tips.size() >= 1, "%s lesson %s has a tip" % [label, id])
		for t in tips:
			assert_true(String(t.title) != "" and String(t.text) != "", "%s: every tip has words" % id)
			assert_false(_unfilled(String(t.text)), "%s: no unfilled number" % id)
			assert_true(String(t.text).length() <= 260, "%s: '%s' is short enough to read in a glance" % [id, t.title])
	assert_eq(lessons.size(), order.size(), "%s: no lesson outside the order" % label)
	assert_true(total >= min_tips, "%s: the guided climb has its tips (%d)" % [label, total])
	assert_true(TutorialPages.CORE_DONE_LESSON in order, "%s: the core lesson is one of them" % label)


func test_every_lesson_has_tips() -> void:
	_check_lessons(TutorialPages.v02_lessons(), TutorialPages.LESSON_ORDER, 20, "v0.2")
	_check_lessons(TutorialPages.pitch_lessons(), TutorialPages.PITCH_LESSON_ORDER, 12, "v0.3")


func test_progress_saves_and_loads() -> void:
	TutorialProgress.path = PROGRESS
	TutorialProgress.delete()
	TutorialProgress.load_progress()
	assert_eq(TutorialProgress.guided_seed, -1, "no guided run yet")
	assert_false(TutorialProgress.has_started_guided(), "a new profile hasn't had the guided climb")
	TutorialProgress.start_guided(28)
	assert_true(TutorialProgress.has_started_guided(), "so Start run won't begin it again")
	TutorialProgress.mark_seen(&"map_first")
	assert_true(TutorialProgress.is_guided(28), "seed 28 is the guided run")
	assert_false(TutorialProgress.is_guided(5), "another seed isn't")
	TutorialProgress.mark_seen(TutorialPages.CORE_DONE_LESSON)
	assert_true(TutorialProgress.core_done, "the core lesson marks the core done")
	TutorialProgress.reset_values()
	TutorialProgress.load_progress()
	assert_true(TutorialProgress.has_seen(&"map_first"), "seen lessons load")
	assert_false(TutorialProgress.has_seen(&"trader_first"), "unseen ones stay unseen")
	assert_true(TutorialProgress.core_done, "core done loads")
	assert_eq(TutorialProgress.guided_seed, 28, "the guided seed loads")
	TutorialProgress.turn_tips_off()
	TutorialProgress.load_progress()
	assert_true(TutorialProgress.tips_off, "tips off loads")
	assert_false(TutorialProgress.is_guided(28), "with tips off a guided run gets no tips")
	TutorialProgress.start_guided(28)
	assert_false(TutorialProgress.tips_off, "a new guided climb turns tips back on")
	assert_false(TutorialProgress.has_seen(&"map_first"), "and shows every lesson again")
	TutorialProgress.delete()
	TutorialProgress.path = TutorialProgress.PATH
