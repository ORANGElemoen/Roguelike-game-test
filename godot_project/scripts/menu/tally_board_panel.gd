class_name TallyBoardPanel
extends MenuPanel
## Progress → The tally board (v0.2): the chalkboard above the Sent-Down
## Inn's bar, with the profile's line on it. Every TallyBoard line is
## there: the ones earned in bright chalk with a word under them, the rest
## smudged, with what it takes. B or the plaque opens it; Esc or Enter
## closes it.

var profile: PlayerProfile
var board: Control
var back_button: MenuPlaque

const COLS := 2
const ROW_H := 60.0


func _build() -> void:
	kicker = "THE SENT-DOWN INN"
	title = "THE TALLY BOARD"
	panel_size = Vector2(1080, 680)
	board = Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(_draw_board)
	body.add_child(board)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.subtitle = "Esc"
	back_button.primary = true
	back_button.focused = true
	back_button.pressed.connect(func() -> void:
		MenuSounds.play(&"back")
		close())
	body.add_child(back_button)


func _layout_body() -> void:
	if board == null:
		return
	var top := content_top() + 2.0
	board.position = Vector2(26, top)
	board.size = Vector2(panel_size.x - 52, panel_size.y - top - 86)
	back_button.size = Vector2(220, 46)
	back_button.position = Vector2((panel_size.x - 220) * 0.5, panel_size.y - 64)
	board.queue_redraw()


func open_for(p: PlayerProfile) -> void:
	profile = p
	open()


## How many lines are chalked up.
func earned_count() -> int:
	if profile == null:
		return 0
	var n := 0
	for l in TallyBoard.LINES:
		if profile.board.has(String(l[0])):
			n += 1
	return n


func _draw_board() -> void:
	var r := Rect2(Vector2.ZERO, board.size)
	# The wooden frame and the slate.
	board.draw_style_box(UIStyle.box(Color("5a3a22"), 8, Color("2c1a0f"), 3), r)
	var slate := r.grow(-12)
	board.draw_rect(slate, Color("1f2b24"))
	board.draw_circle(slate.position + slate.size * Vector2(0.7, 0.3), slate.size.y * 0.45, Color(1, 1, 1, 0.025))
	var chalk := Color(0.93, 0.92, 0.86)
	var hand := UIStyle.hand_font()
	var name := "J. MORROW"
	if profile != null and profile.display_name != "":
		name = profile.display_name.to_upper()
	board.draw_string(hand, slate.position + Vector2(26, 42), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, chalk)
	var n := earned_count()
	var count := "%d of %d lines" % [n, TallyBoard.LINES.size()]
	var cw := hand.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	board.draw_string(hand, Vector2(slate.end.x - 26 - cw, slate.position.y + 40), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(chalk, 0.75))
	board.draw_line(slate.position + Vector2(24, 54), Vector2(slate.end.x - 24, slate.position.y + 52), Color(chalk, 0.35), 1.5)
	var per_col := ceili(TallyBoard.LINES.size() / float(COLS))
	var col_w := (slate.size.x - 48) / COLS
	# Rows shrink a little to fit the board as lines are added (Stage 7).
	var row_h := minf(ROW_H, (slate.size.y - 70.0) / per_col)
	var big := int(clampf(row_h * 0.45, 20.0, 27.0))
	for i in TallyBoard.LINES.size():
		var l: Array = TallyBoard.line(TallyBoard.LINES[i][0])
		var got := profile != null and profile.board.has(String(l[0]))
		var col := i / per_col
		var row := i % per_col
		var p := slate.position + Vector2(24 + col * col_w, 66 + row * row_h)
		var a := 1.0 if got else 0.3
		# A chalk tick for an earned line, a faint dash for the rest.
		if got:
			StoryArt.draw_tally(board, p + Vector2(10, 18), 22, 0.6, 1)
		else:
			board.draw_line(p + Vector2(2, 18), p + Vector2(18, 18), Color(chalk, 0.25), 2.0)
		board.draw_string(hand, p + Vector2(32, row_h * 0.43), l[1], HORIZONTAL_ALIGNMENT_LEFT, col_w - 40, big, Color(chalk, a))
		var under: String = l[2] if got else l[3]
		board.draw_string(UIStyle.body_bold(), p + Vector2(34, row_h * 0.8), under, HORIZONTAL_ALIGNMENT_LEFT, col_w - 44, 13 if row_h < ROW_H else 14, Color(UIStyle.GOLD, 0.85) if got else Color(chalk, 0.4))


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_B:
			back_button.press()
