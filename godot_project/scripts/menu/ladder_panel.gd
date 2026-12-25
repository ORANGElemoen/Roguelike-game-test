class_name LadderPanel
extends MenuPanel
## Progress → Kit ladders (Stage 8, 24 December 2026): a chalkboard grid of
## the four starting kits by the nine grades. Each kit climbs its own
## ladder (PlayerProfile.kit_grades): a chalk tick where that kit has
## reached the summit at that grade, a dashed box round the kit's next open
## grade, faint boxes for grades open but not yet topped out (a profile
## from before Stage 8 keeps its grades open on every kit), and nothing
## past that. Below the grid, the card marks: how many cards have been to
## the summit with you, and at what grade their chalk mark says.
##
## L, the mini grid on the Summit Log or its plaque opens it; Esc, Enter or
## L closes it.

var profile: PlayerProfile
var board: Control
var back_button: MenuPlaque

const ROMAN := ["0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const CHALK := Color(0.93, 0.92, 0.86)
const NAME_W := 236.0


func _build() -> void:
	kicker = "THE SENT-DOWN INN  ·  EACH KIT ITS OWN LADDER"
	title = "KIT LADDERS"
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


## Cells with a chalk tick: every kit's summits, one per grade.
static func ticked_count(p: PlayerProfile) -> int:
	if p == null:
		return 0
	var n := 0
	for kit in Unlocks.KITS:
		n += p.kit_summit_grades(kit).size()
	return n


static func cell_count() -> int:
	return Unlocks.KITS.size() * (DifficultyGrades.MAX + 1)


## How many card families are in the game (what the card marks count to).
static func card_total() -> int:
	if ExpeditionGame.use_pitch:
		var n := 0
		for id in PitchCardLibrary.rows():
			if PitchCardLibrary.rows()[id].kind != PitchCard.Kind.STATUS:
				n += 1
		return n
	var fams := {}
	for c in Unlocks._full_pool().cards:
		fams[c.family_id()] = true
	return fams.size()


## "Cards summited with: 23 of 59".
static func cards_text(p: PlayerProfile) -> String:
	return "Cards summited with: %d of %d" % [p.cards_marked() if p != null else 0, card_total()]


## A cell's state for the grid and the tests: "tick" (summited), "next"
## (the kit's next grade to top out), "open" (open, no summit yet),
## "shut" (not open yet) or "kit_locked".
static func cell_state(p: PlayerProfile, kit: StringName, grade: int) -> String:
	if not Unlocks.kit_unlocked(kit, p):
		return "kit_locked"
	if p.kit_summited(kit, grade):
		return "tick"
	var top := p.kit_top_grade(kit)
	if grade == top:
		return "next"
	if grade < top:
		return "open"
	return "shut"


func _draw_board() -> void:
	var r := Rect2(Vector2.ZERO, board.size)
	board.draw_style_box(UIStyle.box(Color("5a3a22"), 8, Color("2c1a0f"), 3), r)
	var slate := r.grow(-12)
	board.draw_rect(slate, Color("1f2b24"))
	board.draw_circle(slate.position + slate.size * Vector2(0.3, 0.35), slate.size.y * 0.5, Color(1, 1, 1, 0.025))
	var hand := UIStyle.hand_font()
	board.draw_string(hand, slate.position + Vector2(26, 40), "Top out at a kit's highest grade and the next one opens for that kit.", HORIZONTAL_ALIGNMENT_LEFT, slate.size.x - 260, 23, CHALK)
	var count := "%d of %d" % [ticked_count(profile), cell_count()]
	var cw := hand.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	board.draw_string(hand, Vector2(slate.end.x - 26 - cw, slate.position.y + 40), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(CHALK, 0.8))
	board.draw_line(slate.position + Vector2(24, 54), Vector2(slate.end.x - 24, slate.position.y + 52), Color(CHALK, 0.35), 1.5)
	if profile == null:
		return
	# Column heads: the grades.
	var gx := slate.position.x + 24 + NAME_W
	var cols := DifficultyGrades.MAX + 1
	var col_w := (slate.end.x - 24 - gx) / cols
	var head_y := slate.position.y + 84
	for g in cols:
		var cx := gx + col_w * (g + 0.5)
		UIStyle.draw_text_centered(board, UIStyle.display_font(800), Vector2(cx, head_y - 6), ROMAN[g], 17, CHALK)
		UIStyle.draw_text_centered(board, UIStyle.body_bold(), Vector2(cx, head_y + 12), DifficultyGrades.name_of(g), 11, Color(CHALK, 0.55))
	# One row per kit.
	var row_h := 66.0
	var y0 := head_y + 30
	var ids: Array = Unlocks.KITS.keys()
	for i in ids.size():
		var kit := StringName(ids[i])
		var y := y0 + i * row_h
		_draw_kit_name(kit, Vector2(slate.position.x + 24, y), row_h)
		if not Unlocks.kit_unlocked(kit, profile):
			var m := Unlocks.milestone_for_kit(kit)
			var band := Rect2(gx + 4, y + 10, col_w * cols - 8, row_h - 20)
			board.draw_rect(band, Color(CHALK, 0.04))
			HudIcon.paint(board, HudIcon.Kind.LOCK, band.position + Vector2(22, band.size.y * 0.5), 18, Color(CHALK, 0.45))
			board.draw_string(UIStyle.body_bold(), band.position + Vector2(44, band.size.y * 0.5 + 5), "Locked: %s." % String(m.get("goal", "")).to_lower(), HORIZONTAL_ALIGNMENT_LEFT, band.size.x - 60, 14, Color(CHALK, 0.5))
			continue
		for g in cols:
			var cell := Rect2(gx + col_w * g + 5, y + 8, col_w - 10, row_h - 16)
			_draw_cell(cell, cell_state(profile, kit, g))
	# The card marks.
	var by := y0 + ids.size() * row_h + 18
	board.draw_line(Vector2(slate.position.x + 24, by), Vector2(slate.end.x - 24, by), Color(CHALK, 0.25), 1.0)
	CardView.draw_chalk_mark(board, Rect2(slate.position.x + 26, by + 18, 34, 20), maxi(profile.best_summit_grade, 0))
	board.draw_string(hand, Vector2(slate.position.x + 74, by + 36), cards_text(profile), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, CHALK)
	board.draw_string(UIStyle.body_bold(), Vector2(slate.position.x + 26, by + 64), "Every card in your deck at the summit keeps the highest grade it has been up, as a chalk mark on its face in your deck, the rewards and Prue's stall.", HORIZONTAL_ALIGNMENT_LEFT, slate.size.x - 52, 14, Color(CHALK, 0.6))


func _draw_kit_name(kit: StringName, p: Vector2, row_h: float) -> void:
	var open := Unlocks.kit_unlocked(kit, profile)
	var c := p + Vector2(22, row_h * 0.5)
	var emblem := ArtSlots.texture("kits", [kit])
	if emblem != null:
		ArtSlots.draw_circle_texture(board, emblem, c, 20, Color.WHITE if open else Color(0.35, 0.33, 0.33))
	else:
		board.draw_circle(c, 20, UIStyle.EARTH if open else Color(0.16, 0.13, 0.12))
	board.draw_arc(c, 20, 0, TAU, 32, Color(CHALK, 0.6 if open else 0.25), 1.5, true)
	var name := Unlocks.kit_preset(kit).display_name
	board.draw_string(UIStyle.display_font(800), p + Vector2(52, row_h * 0.5 - 2), name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, NAME_W - 56, 17, CHALK if open else Color(CHALK, 0.4))
	var sub := ""
	if open:
		var best := profile.kit_best_grade(kit)
		sub = "No summit yet" if best < 0 else ("Best: Standard" if best == 0 else "Best: Grade %s" % ROMAN[best])
	board.draw_string(UIStyle.body_bold(), p + Vector2(53, row_h * 0.5 + 16), sub, HORIZONTAL_ALIGNMENT_LEFT, NAME_W - 56, 13, Color(UIStyle.GOLD, 0.85))


func _draw_cell(cell: Rect2, state: String) -> void:
	match state:
		"tick":
			board.draw_rect(cell, Color(CHALK, 0.08))
			board.draw_rect(cell, Color(CHALK, 0.45), false, 1.5)
			var c := cell.get_center()
			var s := minf(cell.size.x, cell.size.y) * 0.32
			var tick := PackedVector2Array([c + Vector2(-1.1, 0.05) * s, c + Vector2(-0.35, 0.8) * s, c + Vector2(1.25, -0.9) * s])
			board.draw_polyline(tick, Color(0, 0, 0, 0.35), 7.0, true)
			board.draw_polyline(tick, CHALK, 4.0, true)
		"next":
			ProgressPanel.dashed(board, PackedVector2Array([cell.position, Vector2(cell.end.x, cell.position.y), cell.end, Vector2(cell.position.x, cell.end.y), cell.position]), Color(UIStyle.GOLD, 0.9), 2.0, 6.0, 4.0, 0.0)
			UIStyle.draw_text_centered(board, UIStyle.body_heavy(), cell.get_center(), "NEXT", 12, Color(UIStyle.GOLD, 0.95))
		"open":
			board.draw_rect(cell, Color(CHALK, 0.3), false, 1.2)
		"shut":
			board.draw_circle(cell.get_center(), 2.0, Color(CHALK, 0.2))


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_L:
			back_button.press()
