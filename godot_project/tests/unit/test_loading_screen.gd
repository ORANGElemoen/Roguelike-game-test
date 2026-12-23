extends "res://tests/test_case.gd"
## The loading screen's bar (real progress: files, then setup steps), when
## it shows, and the full-screen paintings it and the other screens use
## (ScreenArt), found by file name with nothing drawn when missing.

const DIR := "user://test_screen_art/"


func test_quick_loads_with_nothing_to_read_do_not_show() -> void:
	var l := LoadingScreen.new()
	LoadingScreen._times.erase("test_quick")
	l.begin(&"test_quick", "", "", "", null, [], 2)
	assert_false(l.is_showing(), "nothing to read, never slow before")
	assert_eq(l.progress, 0.0)
	l.run_step("one", func() -> void: pass)
	assert_eq(l.progress, 0.5, "half after one of two steps")
	l.frame_step("two")
	assert_eq(l.progress, 1.0, "full after both")
	l.finish()
	assert_true(LoadingScreen._times.has("test_quick"), "timed")
	assert_false(l.is_busy())
	LoadingScreen._times.erase("test_quick")
	LoadingScreen._save_times()
	l.free()


func test_files_to_read_show_the_screen_and_fill_the_first_part() -> void:
	var l := LoadingScreen.new()
	var path := "res://scenes/debug/encounter_debug.tscn"
	if ResourceLoader.has_cached(path):
		l.free()
		return  # already in memory in this run: nothing to read
	l.begin(&"test_files", "KICKER", "Title", "A line", null, [path], 2)
	assert_true(l.is_showing(), "files to read: the screen shows")
	assert_eq(l.stage_text, "Loading files")
	l._file_progress = 0.5
	l._update()
	assert_true(absf(l.progress - LoadingScreen.FILES_WEIGHT * 0.5) < 0.001, "files fill their share of the bar")
	l._file_progress = 1.0
	l._steps_done = 1
	l._update()
	assert_true(absf(l.progress - (LoadingScreen.FILES_WEIGHT + (1.0 - LoadingScreen.FILES_WEIGHT) * 0.5)) < 0.001, "then the steps")
	l._active = false
	l.free()


func test_a_slow_load_last_time_shows_and_says_about_how_long_is_left() -> void:
	var l := LoadingScreen.new()
	LoadingScreen._load_times()
	LoadingScreen._times["test_slow"] = 4000
	l.begin(&"test_slow", "", "", "", null, [], 1)
	assert_true(l.is_showing(), "slow last time: it shows")
	assert_true(l.expected_left() > 3.0 and l.expected_left() <= 4.0, "about 4 s left at the start")
	LoadingScreen._times.erase("test_slow")
	l._active = false
	l.free()


func test_forced_loads_show_even_when_quick() -> void:
	var l := LoadingScreen.new()
	LoadingScreen._times.erase("test_forced")
	l.begin(&"test_forced", "", "", "", null, [], 1, true)
	assert_true(l.is_showing())
	l._active = false
	l.free()


func test_lines_take_turns() -> void:
	var a := LoadingScreen.next_line()
	var b := LoadingScreen.next_line()
	assert_true(a != "" and b != "" and a != b)


func test_screen_paintings_are_found_by_name() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "screens")
	DirAccess.make_dir_recursive_absolute(DIR + "panels")
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(Color.ORANGE)
	img.save_png(DIR + "screens/act2_backdrop.png")
	img.save_png(DIR + "panels/loading_canyon.png")
	img.save_png(DIR + "screens/loading_2.png")
	img.save_png(DIR + "screens/key_art.png")
	var before := ArtSlots.root
	ArtSlots.root = DIR
	ArtSlots.clear_cache()
	assert_true(ScreenArt.act_backdrop(1) != null, "act 2 backdrop in screens/")
	assert_true(ScreenArt.act_backdrop(0) == null, "act 1 has none: the screen keeps its old look")
	assert_true(ScreenArt.act_backdrop(-1) == null)
	assert_eq(ScreenArt.loading_pictures().size(), 2, "loading pictures in either folder")
	assert_true(ScreenArt.key_art() != null)
	assert_true(ScreenArt.end_picture(true) == null, "no end picture in the test folder")
	ArtSlots.root = before
	ArtSlots.clear_cache()
	for f in ["screens/act2_backdrop.png", "panels/loading_canyon.png", "screens/loading_2.png", "screens/key_art.png"]:
		DirAccess.remove_absolute(DIR + f)


func test_the_real_end_paintings_load() -> void:
	ArtSlots.clear_cache()
	assert_true(ScreenArt.end_picture(true) != null, "end_summit in assets/ui/panels")
	assert_true(ScreenArt.end_picture(false) != null, "end_fall in assets/ui/panels")
	assert_eq(ScreenArt.menu_layers().size(), 4, "the menu painting, the loading screen's fallback")


func test_orange_s_screen_paintings_load() -> void:
	ArtSlots.clear_cache()
	for act in 3:
		assert_true(ScreenArt.act_backdrop(act) != null, "act %d backdrop in assets/ui/screens" % (act + 1))
	assert_true(ScreenArt.act_backdrop(0) != ScreenArt.act_backdrop(1), "each act has its own")
	assert_eq(ScreenArt.loading_pictures().size(), 3, "loading_canyon, loading_1, loading_2")
	assert_true(ScreenArt.key_art() != null, "key_art")
