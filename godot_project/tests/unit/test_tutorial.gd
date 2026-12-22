extends "res://tests/test_case.gd"
## The tutorial's words and memory: How to play covers every system with
## numbers that match the game, every guided lesson has tips, and progress
## survives a save and load. Uses a test file in user://.

const PROGRESS := "user://test_tutorial_unit.cfg"


func test_guide_covers_every_system() -> void:
	var ids: Array[StringName] = []
	for p in TutorialPages.guide():
		ids.append(p.id)
		assert_true(String(p.title) != "" and String(p.lead) != "", "page %s has a title and a lead" % p.id)
		assert_true(p.points.size() >= 3, "page %s has at least three points" % p.id)
		for point in p.points:
			assert_false(point.contains("%"), "page %s has no unfilled number: %s" % [p.id, point])
	for want in [&"goal", &"map", &"climb", &"resources", &"score", &"windows", &"hazards", &"build", &"targets", &"rewards", &"deck", &"stops", &"saving", &"keys"]:
		assert_true(want in ids, "the guide has a %s page" % want)


func test_guide_numbers_come_from_the_game() -> void:
	var config: ExpeditionConfig = load("res://resources/expedition/expedition_config.tres")
	var text := ""
	for p in TutorialPages.guide(config):
		text += " ".join(p.points) + " "
	assert_true(text.contains("deals %d cards" % PlayerDeck.HAND_SIZE), "the hand size")
	assert_true(text.contains("Up to %d cards per pause" % DecisionWindow.MAX_PLAYS), "plays per pause")
	assert_true(text.contains("+%d Grip and +%d Stamina" % [config.rest_camp_grip, config.rest_camp_stamina]), "the rest camp")
	assert_true(text.contains("gives back %d Stamina" % config.trail_stamina), "the walk")
	assert_true(text.contains("Act I %d" % config.acts[0].slip_grip), "the slip in Act I")
	assert_true(text.contains("hot meal for %d" % TraderStock.MEAL_PRICE), "the meal price")
	for a in config.acts:
		assert_true(text.contains(a.display_name), "names %s" % a.display_name)


func test_every_lesson_has_tips() -> void:
	var lessons := TutorialPages.lessons()
	for id in TutorialPages.LESSON_ORDER:
		assert_true(lessons.has(id), "lesson %s exists" % id)
		var tips: Array = lessons.get(id, [])
		assert_true(tips.size() >= 1, "lesson %s has a tip" % id)
		for t in tips:
			assert_true(String(t.title) != "" and String(t.text) != "", "%s: every tip has words" % id)
			assert_false(String(t.text).contains("%"), "%s: no unfilled number" % id)
			assert_true(String(t.text).length() <= 260, "%s: '%s' is short enough to read in a glance" % [id, t.title])
	assert_eq(lessons.size(), TutorialPages.LESSON_ORDER.size(), "no lesson outside the order")
	assert_true(TutorialPages.tip_count() >= 20, "the guided climb has its tips (%d)" % TutorialPages.tip_count())
	assert_true(TutorialPages.CORE_DONE_LESSON in TutorialPages.LESSON_ORDER, "the core lesson is one of them")


func test_progress_saves_and_loads() -> void:
	TutorialProgress.path = PROGRESS
	TutorialProgress.delete()
	TutorialProgress.load_progress()
	assert_eq(TutorialProgress.guided_seed, -1, "no guided run yet")
	TutorialProgress.start_guided(28)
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
