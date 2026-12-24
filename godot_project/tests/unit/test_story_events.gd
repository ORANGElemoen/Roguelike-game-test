extends "res://tests/test_case.gd"
## v0.2's five new story events (polish item 21): each is a proper map
## event with a lore character, its own spoken line in the voice script,
## and a painting to show until its own is painted.

const NEW_EVENTS: Array[StringName] = [&"gerald_revenge", &"biscuit_runs_off", &"apex_drone", &"letter_in_tin", &"mags_old_route"]


func test_the_five_events_are_in_the_library() -> void:
	for id in NEW_EVENTS:
		var e := MapEventLibrary.get_event(id)
		assert_true(e != null, "%s is an event" % id)
		if e == null:
			continue
		assert_true(e.choices.size() == 3, "%s has three choices" % id)
		assert_true(LoreText.CHARACTERS.has(LoreText.event_character(id)), "%s has a character with a portrait" % id)


func test_each_has_its_own_spoken_line() -> void:
	for id in NEW_EVENTS:
		var shown := LoreText.event_line(id, 3)
		assert_eq(shown, String(LoreText.EVENT_LINES[id][1]), "%s shows its own line, not a random greeting" % id)
		var ids := VoiceLines.ids_for_text(shown)
		assert_eq(ids.size(), 1, "%s's line is in the voice script once" % id)
		if ids.is_empty():
			continue
		var l := VoiceLines.line(ids[0])
		assert_eq(String(ids[0]), "%s_event_%s" % [LoreText.EVENT_LINES[id][0], id], "%s's voice id" % id)
		assert_eq(String(l.speaker), String(LoreText.EVENT_LINES[id][0]), "%s's speaker" % id)
		assert_false(String(l.text).contains("\""), "%s's spoken text is just the words" % id)


func test_older_events_keep_their_greetings() -> void:
	assert_eq(LoreText.event_line(&"stranded_climber", 0), LoreText.event_greeting(&"dez", 0), "Dez still says hello")
	assert_eq(LoreText.event_line(&"storm", 0), "", "no one at the storm")


func test_each_has_a_picture_until_its_own_is_painted() -> void:
	for id in NEW_EVENTS:
		var art := EventArt.new()
		art.event_id = id
		art.art = MapEventLibrary.get_event(id).art
		assert_true(art.painted() != null, "%s shows a painting" % id)
		art.free()


func test_choices_stay_in_the_usual_range() -> void:
	# The new events stay as gentle as the first twelve: no choice takes
	# more than 25 Grip or 35 Stamina, gives more than 500 points or 45
	# Supplies, and every event has a choice that costs nothing to take.
	for id in NEW_EVENTS:
		var e := MapEventLibrary.get_event(id)
		var free_choice := false
		for c in e.choices:
			for o in [c.outcome, c.fail_outcome]:
				if o == null:
					continue
				assert_true(o.grip >= -25 and o.stamina >= -35, "%s: %s hurts no more than the others" % [id, c.label])
				assert_true(o.score <= 500 and o.supplies <= 45, "%s: %s pays no more than the others" % [id, c.label])
			if c.needs_supplies == 0 and not c.is_gamble() and c.outcome.grip >= 0 and c.outcome.stamina >= 0:
				free_choice = true
		assert_true(free_choice, "%s has a choice that costs nothing" % id)
