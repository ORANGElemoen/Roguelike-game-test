extends "res://tests/test_case.gd"
## The shared button look and motion (FeelButton, UIFeel; UI and game feel
## pass, 26 Dec 2026).


func test_a_feel_button_is_a_real_button() -> void:
	var b := FeelButton.make("Skip", FeelButton.Tone.SECONDARY, "S", Vector2(280, 54))
	assert_eq(b.text, "Skip", "its text stays the button's text")
	assert_eq(b.size, Vector2(280, 54))
	assert_eq(b.focus_mode, Control.FOCUS_NONE, "it never steals the keyboard")
	var hits := [0]
	b.pressed.connect(func() -> void: hits[0] += 1)
	b.press_by_key()
	assert_eq(hits[0], 1, "a key press presses it")
	b.disabled = true
	b.press_by_key()
	assert_eq(hits[0], 1, "a disabled button ignores keys")
	b.free()


func test_each_tone_has_its_own_colour() -> void:
	var seen := {}
	for t in [FeelButton.Tone.PRIMARY, FeelButton.Tone.SECONDARY, FeelButton.Tone.GOOD, FeelButton.Tone.DANGER]:
		var b := FeelButton.make("x", t)
		seen[b.base_colour().to_html()] = true
		b.free()
	assert_eq(seen.size(), 4, "four tones, four colours")
	var c := FeelButton.make("x", FeelButton.Tone.CUSTOM)
	c.accent = Color.RED
	assert_eq(c.base_colour(), Color.RED, "a custom tone uses its accent")
	c.free()


func test_the_ribbon_outline_matches_the_drawn_ribbon() -> void:
	var pts := UIFeel.ribbon_points(Rect2(0, 0, 200, 50), 10.0)
	assert_eq(pts.size(), 6, "two notched ends, six corners")
	assert_eq(pts[2], Vector2(190, 25), "the right notch is cut in by its depth at mid height")
	assert_eq(pts[5], Vector2(10, 25), "and the left one too")


func test_the_inspector_explains_a_card_s_words() -> void:
	var chalk := PitchCardLibrary.from_key("chalk_up")
	var lines := CardInspector.explain(chalk)
	assert_true(String(lines[0]).begins_with("SKILL"), "it starts with the card's kind")
	assert_true(lines.any(func(l) -> bool: return String(l).begins_with("BRACE:")), "Brace on the card is explained: %s" % [lines])
	var reach := PitchCardLibrary.from_key("reach")
	var rl := CardInspector.explain(reach)
	assert_true(String(rl[0]).begins_with("MOVE"), "a move says it's a move")
	assert_true(rl.any(func(l) -> bool: return String(l).begins_with("CRIMP:")), "and what its hold means: %s" % [rl])


func test_a_small_card_zooms_to_full_size() -> void:
	var v := PitchCardView.new().setup(PitchCardLibrary.from_key("reach"))
	v.base_scale = 0.5
	v.zoom = 1.0
	v.lift = 1.0
	assert_eq(v.scale, Vector2.ONE, "a deck card at half size grows to full size when lifted")
	v.lift = 0.0
	assert_eq(v.scale, Vector2.ONE * 0.5, "and back")
	v.free()
