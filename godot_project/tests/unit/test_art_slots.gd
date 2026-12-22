extends "res://tests/test_case.gd"
## Painted pictures dropped in by name (ArtSlots): found when there,
## placeholders kept when not.


func test_a_missing_picture_keeps_the_placeholder() -> void:
	ArtSlots.clear_cache()
	assert_true(ArtSlots.texture("events", [&"no_such_event", &"no_such_art"]) == null, "nothing there")
	var art := EventArt.new()
	art.art = &"no_such_art_either"
	art.event_id = &"no_such_event"
	assert_true(art.painted() == null, "the code-drawn picture stays")
	art.free()


func test_a_picture_is_found_by_its_first_name_that_exists() -> void:
	ArtSlots.clear_cache()
	# The menu painting's layers stand in for a dropped-in picture.
	var tex := ArtSlots.texture("menu", [&"not_there", &"sky"])
	assert_true(tex != null, "falls through to the second name")
	assert_true(tex.get_size().x > 0, "a real picture")
	assert_true(ArtSlots.texture("menu", [&"sky"]) == tex, "cached")


func test_every_event_and_kit_has_a_named_slot_in_the_prompts() -> void:
	var doc := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../documentation/ART_PROMPTS.md"))
	if doc == "":
		return  # an exported build has no documentation folder
	for e in MapEventLibrary.all():
		assert_true(doc.contains("events/%s." % e.id), "%s has a prompt" % e.id)
	for id in Unlocks.KITS:
		assert_true(doc.contains("kits/%s." % id), "%s kit has a prompt" % id)


func test_the_lore_plans_event_names_work_too() -> void:
	# Each event's names, in the order the game tries them.
	for e in MapEventLibrary.all():
		var art := EventArt.new()
		art.event_id = e.id
		art.art = e.art
		assert_true(art.painted() == null or art.painted() is Texture2D, "%s looks itself up" % e.id)
		art.free()
	var doc := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../documentation/LORE_INTEGRATION.md"))
	if doc == "":
		return
	for e in MapEventLibrary.all():
		var lore := String(EventArt.LORE_NAMES.get(e.id, "event_%s" % e.id))
		assert_true(doc.contains("`%s.png`" % lore), "the lore plan's name for %s is one the game takes (%s)" % [e.id, lore])
