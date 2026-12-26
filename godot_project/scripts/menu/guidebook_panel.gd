class_name GuidebookPanel
extends MenuPanel
## Mags's guidebook (Stage 7, Guidebook): the short goals, a page of them
## in two columns, each with who wrote it in. Done ones carry a chalk tick
## and their writer's line; the rest say what to do. Opened from Progress
## (G or its plaque) and from the pause menu during a run, where the
## counted goals also say how this run stands ("4 of 10 this run").
##
## Keys: Esc, Enter or G closes it.

var profile: PlayerProfile
## The run under way when opened from the pause menu (null on the menu).
var expedition: ExpeditionState = null
var page: Control
var back_button: MenuPlaque

const COLS := 2


func _build() -> void:
	kicker = "THE SENT-DOWN INN  ·  THINGS WORTH TRYING ON OLD TALLY"
	title = "MAGS'S GUIDEBOOK"
	panel_size = Vector2(1100, 690)
	page = Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(_draw_page)
	body.add_child(page)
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
	if page == null:
		return
	var top := content_top() + 2.0
	page.position = Vector2(22, top)
	page.size = Vector2(panel_size.x - 44, panel_size.y - top - 78)
	back_button.size = Vector2(220, 46)
	back_button.position = Vector2((panel_size.x - 220) * 0.5, panel_size.y - 60)
	page.queue_redraw()


## Opens on [param p]'s guidebook; [param e] is the run under way, if any.
func open_for(p: PlayerProfile, e: ExpeditionState = null) -> void:
	profile = p
	expedition = e
	open()


func done_count() -> int:
	if profile == null:
		return 0
	var n := 0
	for g in Guidebook.goals():
		if profile.goals_done.has(String(g.id)):
			n += 1
	return n


## What the page says for goal [param i], as plain text (tests).
func row_text(i: int) -> String:
	var g: Dictionary = Guidebook.goals()[i]
	var got := profile != null and profile.goals_done.has(String(g.id))
	var under := "%s: \"%s\"" % [g.who, g.tick] if got else "%s  ·  from %s" % [g.goal, g.who]
	var prog := Guidebook.run_progress(g.id, expedition) if not got else ""
	return "%s %s %s%s" % ["[x]" if got else "[ ]", g.title, under, ("  ·  " + prog) if prog != "" else ""]


func _draw_page() -> void:
	var r := Rect2(Vector2.ZERO, page.size)
	page.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.3), 10), r.grow(4))
	UIStyle.draw_parchment(page, r, 8)
	var ink := UIStyle.INK
	var soft := UIStyle.INK_SOFT
	var hand := UIStyle.hand_font()
	var n := done_count()
	var count := "%d of %d ticked" % [n, Guidebook.goals().size()]
	page.draw_string(hand, Vector2(24, 34), "Have a go at these, love. I'll tick them off. - Mags", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 260, 22, soft)
	var cw := hand.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	page.draw_string(hand, Vector2(r.size.x - 24 - cw, 34), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
	page.draw_line(Vector2(20, 46), Vector2(r.size.x - 20, 46), Color(ink, 0.3), 1.5)
	var total := Guidebook.goals().size()
	var per_col := ceili(total / float(COLS))
	var col_w := (r.size.x - 40) / COLS
	var row_h := minf(52.0, (r.size.y - 60.0) / per_col)
	for i in total:
		var g: Dictionary = Guidebook.goals()[i]
		var got := profile != null and profile.goals_done.has(String(g.id))
		var col := i / per_col
		var row := i % per_col
		var p := Vector2(20 + col * col_w, 54 + row * row_h)
		# The box, and a chalk tick in it once it's done.
		var box := Rect2(p + Vector2(4, 6), Vector2(20, 20))
		page.draw_rect(box, Color(ink, 0.55), false, 1.5)
		if got:
			var a := box.position + Vector2(3, 10)
			var b := box.position + Vector2(9, 17)
			var c := box.position + Vector2(24, -3)
			var tick := PackedVector2Array([a, b, c])
			page.draw_polyline(tick, Color(UIStyle.INK, 0.6), 6.0, true)
			page.draw_polyline(tick, Color(0.97, 0.96, 0.9), 3.5, true)
		page.draw_string(UIStyle.body_heavy(), p + Vector2(34, 21), String(g.title), HORIZONTAL_ALIGNMENT_LEFT, col_w - 50, 17, ink if got else Color(ink, 0.85))
		var under := "%s: \"%s\"" % [g.who, g.tick] if got else "%s  ·  %s" % [g.goal, g.who]
		page.draw_string(UIStyle.body_bold(), p + Vector2(35, 39), under, HORIZONTAL_ALIGNMENT_LEFT, col_w - 50, 12, UIStyle.BURNT_DEEP if got else soft)
		if not got:
			var prog := Guidebook.run_progress(g.id, expedition)
			if prog != "":
				var tw := UIStyle.body_heavy().get_string_size(String(g.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
				page.draw_string(UIStyle.body_heavy(), p + Vector2(44 + tw, 21), prog, HORIZONTAL_ALIGNMENT_LEFT, col_w - 60 - tw, 12, UIStyle.BURNT)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_G:
			back_button.press()
