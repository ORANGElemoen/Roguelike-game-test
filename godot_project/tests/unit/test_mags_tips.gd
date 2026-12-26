extends "res://tests/test_case.gd"
## Mags's first-time tips (MagsTips, polish item 17): a line for each
## moment, each in the voice script, and what showed is kept per profile.

const FILE := "user://test_mags_tips.cfg"


func test_every_moment_has_a_line_title_and_voice() -> void:
	for m in MagsTips.ORDER:
		assert_true(MagsTips.line(m).length() > 20, "%s has a line" % m)
		assert_true(String(MagsTips.TITLES.get(m, "")) != "", "%s has a title" % m)
		var l := VoiceLines.line(MagsTips.voice_id(m))
		assert_eq(String(l.get("speaker", "")), "mags", "%s is Mags's line in the voice script" % m)
		assert_eq(String(l.get("text", "")), MagsTips.line(m), "%s says what the screen shows" % m)
		assert_true(MagsTips.caption(m).begins_with("Mags: \""), "%s shows as Mags's words" % m)


func test_the_four_moments() -> void:
	assert_eq(MagsTips.ORDER.size(), 4, "hazard, slip, trader, major challenge")
	for m in [&"hazard", &"slip", &"trader", &"major"]:
		assert_true(m in MagsTips.ORDER, "a tip for %s" % m)


func test_seen_tips_are_saved_and_read_back() -> void:
	MagsTips.path = FILE
	MagsTips.reset()
	assert_false(MagsTips.has_seen(&"hazard"), "nothing seen at first")
	MagsTips.mark_seen(&"hazard")
	assert_true(MagsTips.has_seen(&"hazard"), "marked")
	assert_false(MagsTips.has_seen(&"trader"), "only the one")
	# A fresh read of the file.
	MagsTips.path = "user://test_mags_tips_other.cfg"
	assert_false(MagsTips.has_seen(&"hazard"), "another profile's file starts empty")
	MagsTips.path = FILE
	assert_true(MagsTips.has_seen(&"hazard"), "read back from the file")
	# The file going away (the profile deleted) forgets them.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	assert_false(MagsTips.has_seen(&"hazard"), "a deleted profile hears them again")
	MagsTips.reset()
	MagsTips.path = ""


func test_mags_has_a_portrait() -> void:
	assert_true(LoreText.CHARACTERS.has(&"mags"), "Mags has a portrait entry")
	assert_true(ArtSlots.texture(LorePortrait.ART_FOLDER, [&"mags"]) != null, "her painted portrait is in assets/ui/portraits")


func test_the_note_stays_up_while_mags_speaks() -> void:
	var before := GameSettings.voices
	GameSettings.voices = 1
	for m in MagsTips.ORDER:
		if VoiceDirector.has_recording(MagsTips.voice_id(m)):
			assert_true(MagsTipToast.voice_seconds(m) > 1.0, "%s's recording has a length" % m)
	GameSettings.voices = 0
	assert_eq(MagsTipToast.voice_seconds(&"hazard"), 0.0, "with voices off, reading time only")
	GameSettings.voices = before


func test_v03_has_its_own_tips() -> void:
	var old := ExpeditionGame.use_pitch
	ExpeditionGame.use_pitch = true
	assert_eq(MagsTips.order(), MagsTips.PITCH_ORDER, "a v0.3 game uses v0.3's moments")
	for m in MagsTips.PITCH_ORDER:
		assert_true(MagsTips.line(m) != "" and MagsTips.TITLES.has(m) and MagsTips.WHEN.has(m), "%s has a line, a title and a when" % m)
		for word in ["hazard", "slip", "safer", "target"]:
			assert_false(MagsTips.line(m).to_lower().contains(word), "%s says nothing from v0.2 (%s)" % [m, word])
	ExpeditionGame.use_pitch = false
	assert_eq(MagsTips.order(), MagsTips.ORDER, "v0.2 keeps its own")
	ExpeditionGame.use_pitch = old
