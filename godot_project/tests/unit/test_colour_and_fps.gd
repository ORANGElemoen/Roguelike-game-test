extends "res://tests/test_case.gd"
## Colour-blind help (ColourMarks, GameSettings.colour_blind) and the F3
## frame-rate counter (FpsCounter, GameSettings.show_fps).

const SETTINGS := "user://test_colour_fps_settings.cfg"


func test_every_outcome_has_its_own_shape() -> void:
	var seen := {}
	for o in BeatResolution.Outcome.values():
		var m := ColourMarks.for_outcome(o)
		assert_true(m != ColourMarks.Mark.NONE, "outcome %d has a shape" % o)
		assert_false(seen.has(m), "outcome %d's shape is its own" % o)
		seen[m] = true
	assert_eq(ColourMarks.for_outcome(BeatResolution.Outcome.FALL), ColourMarks.Mark.CROSS)
	assert_eq(ColourMarks.for_outcome(BeatResolution.Outcome.SLIP), ColourMarks.Mark.DOWN)
	assert_eq(ColourMarks.for_outcome(BeatResolution.Outcome.PERFECT), ColourMarks.Mark.STAR)


func test_settings_are_off_by_default_and_kept() -> void:
	var old := GameSettings.path
	GameSettings.path = SETTINGS
	GameSettings.reset_to_defaults()
	assert_false(GameSettings.colour_blind, "colour-blind help starts off")
	assert_false(GameSettings.show_fps, "the counter starts hidden")
	GameSettings.set_colour_blind(true)
	GameSettings.set_show_fps(true)
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	GameSettings.load_settings()
	assert_true(GameSettings.colour_blind, "colour-blind help is kept")
	assert_true(GameSettings.show_fps, "the counter is kept")
	GameSettings.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	GameSettings.path = old


func test_settings_panel_has_both_rows() -> void:
	var p := SettingsPanel.new()
	p._ready()
	assert_true(p.colour_blind in p._rows, "Colour-blind help row")
	assert_true(p.fps in p._rows, "Frame-rate counter row")
	p.free()


func test_f3_toggles_the_counter() -> void:
	var old := GameSettings.path
	GameSettings.path = SETTINGS
	GameSettings.reset_to_defaults()
	var c: CanvasLayer = load("res://scripts/ui/fps_counter.gd").new()
	c._ready()
	var label: Label = c.get("label")
	assert_false(label.visible, "hidden at first")
	c.call("toggle")
	assert_true(label.visible and GameSettings.show_fps, "F3 shows it")
	assert_true(String(label.text).contains("FPS"), "it reads frames a second")
	c.call("toggle")
	assert_false(label.visible or GameSettings.show_fps, "F3 again hides it")
	c.free()
	GameSettings.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	GameSettings.path = old
