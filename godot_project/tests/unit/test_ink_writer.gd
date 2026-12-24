extends "res://tests/test_case.gd"
## June's handwriting (InkWriter): lines wrap to the page, blank lines stay,
## and the pen writes one line after another.


func _writer(text: String, width: float = 400.0) -> InkWriter:
	var w := InkWriter.new(UIStyle.hand_font(), 22)
	w.set_text(text, width)
	return w


func test_hand_font_loads() -> void:
	assert_true(UIStyle.hand_font() != null, "Caveat loads")
	assert_true(FileAccess.file_exists("res://assets/ui/fonts/OFL-Caveat.txt"), "its licence ships beside it")


func test_lines_fit_the_width() -> void:
	var page := String(LoreText.page_panel(8).get("text", ""))
	var w := _writer(page, 400.0)
	assert_true(w.lines.size() > 4, "a long page wraps")
	for line in w.lines:
		var lw := w.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		assert_true(lw <= 400.0 or not " " in line, "line fits: %s" % line)
	var words := 0
	for para in page.split("\n"):
		words += para.split(" ", false).size()
	assert_eq(" ".join(w.lines).split(" ", false).size(), words, "no words lost")


func test_blank_lines_stay() -> void:
	var w := _writer("Jeffrey.\n\nMind the marmots.")
	assert_eq(w.lines, PackedStringArray(["Jeffrey.", "", "Mind the marmots."]))


func test_lines_start_one_after_another() -> void:
	var w := _writer("One line here.\nAnother line after it.\nAnd a third.")
	assert_eq(w.lines_started(0.0), 1, "the first line starts at once")
	assert_eq(w.lines_started(0.2), 1, "the second waits for the first")
	var first := "One line here.".length() / InkWriter.CPS
	assert_eq(w.lines_started(first + InkWriter.LINE_PAUSE + 0.01), 2, "then the second starts")
	assert_eq(w.lines_started(w.total_time() + 1.0), 3)
	assert_true(w.total_time() > ("One line here.Another line after it.And a third.".length() / InkWriter.CPS), "pauses between lines add time")


func test_page_reveal_finishes_on_press() -> void:
	var story := StoryScene.new()
	story.size = Vector2(1280, 720)
	story._ready()
	story.panels = [LoreText.page_panel(8)]
	story.index = 0
	story._open = true
	story._show_panel()
	assert_true(story._ink != null and story._ink.lines.size() > 0, "the page is written in ink")
	assert_true(story._ink_total() > 5.0, "a long page takes a while to write")
	story._set_reveal(1.0)
	assert_true(story._ink_time >= story._ink_total() + InkWriter.DRY_TIME, "a press puts all the ink down, dry")
	story.free()
