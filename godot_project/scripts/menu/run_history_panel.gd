class_name RunHistoryPanel
extends MenuPanel
## Progress → Past runs (v0.3, 27 Dec 2026): every finished run of the
## profile (RunHistory), newest first. The list down the left is carved
## plaques, one per run; the page on the right is the chosen run in full:
## how it ended, its height, its biggest move, pitches topped, its best
## pitch, the cards it climbed with (most played first, with how often each
## was played) and its gear. Totals over the whole log run along the top.
##
## Keys: ↑ ↓ choose a run, Page Up / Page Down jump, Home / End the newest
## and the oldest, Esc, Enter or H back. The mouse wheel scrolls the list
## and a click chooses a run.

var profile: PlayerProfile
var runs: Array = []
## The chosen run (index into runs, newest first; -1 = none).
var selected: int = -1
var back_button: MenuPlaque
var rows: Array[RunHistoryRow] = []
var _list: Control
var _totals: Control
var _page: Control
var _hint: Label
## The first run shown at the top of the list.
var _first: int = 0
var _totals_data: Dictionary = {}

const LIST_W := 430.0
const ROW_H := 58.0
const ROW_GAP := 6.0
const CHIP_W := 168.0
const CHIP_H := 30.0
const CHIP_COLS := 4
const CHIP_ROWS := 5


func _build() -> void:
	kicker = "THE SENT-DOWN INN  ·  EVERY CLIMB, ADDED UP"
	title = "PAST RUNS"
	panel_size = Vector2(1200, 690)
	_totals = Control.new()
	_totals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_totals.draw.connect(_draw_totals)
	body.add_child(_totals)
	_list = Control.new()
	_list.clip_contents = false
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.gui_input.connect(_list_input)
	_list.draw.connect(_draw_list)
	body.add_child(_list)
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.draw.connect(_draw_page)
	body.add_child(_page)
	_hint = UIStyle.label(body, "↑ ↓ choose a run   ·   Esc back", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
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
	if _page == null:
		return
	var top := content_top()
	_totals.position = Vector2(22, top - 4)
	_totals.size = Vector2(panel_size.x - 44, 46)
	var y := top + 52.0
	var bottom := panel_size.y - 78.0
	_list.position = Vector2(22, y)
	_list.size = Vector2(LIST_W, bottom - y)
	_page.position = Vector2(22 + LIST_W + 18, y)
	_page.size = Vector2(panel_size.x - 44 - LIST_W - 18, bottom - y)
	back_button.size = Vector2(220, 46)
	back_button.position = Vector2((panel_size.x - 220) * 0.5, panel_size.y - 60)
	_hint.position = Vector2(26, panel_size.y - 46)
	_build_rows()
	_place_rows()
	_totals.queue_redraw()
	_page.queue_redraw()


## Opens on [param p]'s past runs (the active profile's history file).
func open_for(p: PlayerProfile) -> void:
	profile = p
	runs = RunHistory.entries(0, p)
	_totals_data = RunHistory.totals(runs)
	_first = 0
	selected = 0 if not runs.is_empty() else -1
	open()
	_build_rows()
	_select(selected, false)
	_update_hint()


func _update_hint() -> void:
	if _hint == null:
		return
	if InputMode.using_pad():
		_hint.text = "%s choose a run   ·   %s back" % [InputMode.pad_name("dpad"), InputMode.pad_name("back")]
		back_button.subtitle = InputMode.pad_name("back")
	else:
		_hint.text = "↑ ↓ choose a run   ·   Page Up / Down jump   ·   Esc back"
		back_button.subtitle = "Esc"


# ---- The list --------------------------------------------------------------------------

## How many rows fit down the list.
func visible_rows() -> int:
	return maxi(1, int((_list.size.y + ROW_GAP) / (ROW_H + ROW_GAP)))


func _build_rows() -> void:
	if _list == null:
		return
	var want := mini(visible_rows(), runs.size())
	while rows.size() > want:
		var r: RunHistoryRow = rows.pop_back()
		r.queue_free()
	while rows.size() < want:
		var r := RunHistoryRow.new()
		var slot := rows.size()
		r.picked.connect(func() -> void:
			MenuSounds.play(&"click")
			_select(_first + slot))
		_list.add_child(r)
		rows.append(r)
	_place_rows()


func _place_rows() -> void:
	for i in rows.size():
		var r := rows[i]
		var idx := _first + i
		r.size = Vector2(LIST_W - 18, ROW_H)
		r.position = Vector2(4, i * (ROW_H + ROW_GAP))
		r.visible = idx < runs.size()
		if r.visible:
			r.line = runs[idx]
			r.number = run_number(idx)
			r.selected = idx == selected
	_list.queue_redraw()


## Run [param idx]'s number (newest first): the profile's finished runs
## count down, so the newest is the profile's latest run number.
func run_number(idx: int) -> int:
	var total := runs.size()
	if profile != null and profile.runs_finished >= total:
		total = profile.runs_finished
	return total - idx


func _select(i: int, sound: bool = true) -> void:
	if runs.is_empty():
		selected = -1
		_place_rows()
		_page.queue_redraw()
		return
	i = clampi(i, 0, runs.size() - 1)
	if sound and i != selected:
		MenuSounds.play(&"hover")
	selected = i
	var n := visible_rows()
	if selected < _first:
		_first = selected
	elif selected >= _first + n:
		_first = selected - n + 1
	_first = clampi(_first, 0, maxi(0, runs.size() - n))
	_place_rows()
	_page.queue_redraw()


func _scroll(d: int) -> void:
	var n := visible_rows()
	_first = clampi(_first + d, 0, maxi(0, runs.size() - n))
	_place_rows()


func _list_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll(1)


func _draw_list() -> void:
	if runs.is_empty():
		var r := Rect2(Vector2.ZERO, _list.size)
		_list.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.25), 10), r)
		UIStyle.draw_text_centered(_list, UIStyle.body_heavy(), r.get_center() + Vector2(0, -8), "NO FINISHED RUNS YET", 16, UIStyle.CREAM_DIM)
		UIStyle.draw_text_centered(_list, UIStyle.body_bold(), r.get_center() + Vector2(0, 16), "A summit or a fall goes in the log.", 13, UIStyle.CREAM_DIM)
		return
	# A thin scroll bar when the log is longer than the list.
	var n := visible_rows()
	if runs.size() > n:
		var track := Rect2(Vector2(LIST_W - 8, 0), Vector2(4, _list.size.y))
		_list.draw_rect(track, Color(1, 1, 1, 0.08))
		var h := track.size.y * float(n) / runs.size()
		var y := (track.size.y - h) * float(_first) / maxf(1.0, runs.size() - n)
		_list.draw_rect(Rect2(track.position + Vector2(0, y), Vector2(4, h)), Color(UIStyle.SANDSTONE, 0.8))


# ---- Totals ----------------------------------------------------------------------------

func _draw_totals() -> void:
	var t := _totals_data
	var items := [
		["RUNS IN THE LOG", str(int(t.get("runs", 0)))],
		["SUMMITS", str(int(t.get("summits", 0)))],
		["HIGHEST RUN", "%s m" % UIStyle.thousands(int(t.get("best_metres", 0)))],
		["BIGGEST MOVE", ("%s m" % PitchFormat.metres(float(t.get("best_move", 0.0)))) if float(t.get("best_move", 0.0)) > 0.0 else "-"],
		["MOST PLAYED CARD", ("%s ×%d" % [String(t.favourite), int(t.favourite_plays)]) if String(t.get("favourite", "")) != "" else "-"],
	]
	var w := _totals.size.x / items.size()
	for i in items.size():
		var x := i * w
		var r := Rect2(Vector2(x + 3, 0), Vector2(w - 6, _totals.size.y))
		_totals.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.28), 8, Color(UIStyle.SANDSTONE, 0.25), 1), r)
		_totals.draw_string(UIStyle.body_heavy(), r.position + Vector2(12, 17), items[i][0], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 11, UIStyle.CREAM_DIM)
		_totals.draw_string(UIStyle.display_font(800), r.position + Vector2(12, 39), items[i][1], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 18, UIStyle.SANDSTONE_LIGHT if i != 1 else UIStyle.GOLD)


# ---- The chosen run --------------------------------------------------------------------

## The chosen run's page as plain lines (tests, and a read-out).
func page_lines() -> PackedStringArray:
	var out: PackedStringArray = []
	if selected < 0 or selected >= runs.size():
		out.append("No finished runs yet.")
		return out
	var line: Dictionary = runs[selected]
	var legacy := bool(line.get("legacy", false))
	out.append("Run %d: %s" % [run_number(selected), "Summit" if String(line.get("result", "")) == "summit" else "Sent down"])
	out.append("How it ended: %s" % String(line.get("ending", "")))
	out.append(("Tally: %s" % UIStyle.thousands(int(line.get("metres", 0)))) if legacy else ("Height: %s m" % UIStyle.thousands(int(line.get("metres", 0)))))
	if not legacy:
		out.append("Biggest move: %s" % _best_move_text(line))
		out.append("Pitches topped: %s" % _pitches_text(line))
		var cards := PackedStringArray()
		for c in RunHistory.cards_of(line):
			cards.append(("%s ×%d" % [c.title, int(c.plays)]) if int(c.plays) > 0 else String(c.title))
		out.append("Cards: %s" % ", ".join(cards))
		out.append("Gear: %s" % (", ".join(RunHistory.gear_names(line)) if not (line.get("gear", []) as Array).is_empty() else "none"))
	return out


static func _best_move_text(line: Dictionary) -> String:
	var v := float(line.get("best_move", 0.0))
	return ("%s m" % PitchFormat.metres(v)) if v > 0.0 else "-"


static func _pitches_text(line: Dictionary) -> String:
	var n := int(line.get("pitches", 0))
	var t := int(line.get("pitches_topped", 0))
	return ("%d of %d" % [t, n]) if n > 0 else str(t)


## "26 Dec, 21:14" from "2026-12-26 21:14".
static func short_date(when: String) -> String:
	const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var parts := when.split(" ")
	var d := parts[0].split("-")
	if d.size() != 3:
		return when
	var out := "%d %s" % [int(d[2]), MONTHS[clampi(int(d[1]) - 1, 0, 11)]]
	if parts.size() > 1:
		out += ", " + parts[1]
	return out


func _draw_page() -> void:
	var r := Rect2(Vector2.ZERO, _page.size)
	_page.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.3), 10), r.grow(4))
	UIStyle.draw_parchment(_page, r, 8)
	var ink := UIStyle.INK
	var soft := UIStyle.INK_SOFT
	var hand := UIStyle.hand_font()
	var heavy := UIStyle.body_heavy()
	var bold := UIStyle.body_bold()
	var df := UIStyle.display_font(800)
	if selected < 0 or selected >= runs.size():
		_page.draw_string(hand, Vector2(28, 60), "Nothing in the log yet, love. Go and climb something. - Mags", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 56, 24, soft)
		return
	var line: Dictionary = runs[selected]
	var summit := String(line.get("result", "")) == "summit"
	var legacy := bool(line.get("legacy", false))
	var x := 26.0
	var w := r.size.x - 52.0
	# The ribbon: SUMMIT in gold, SENT DOWN in burnt red.
	var tag := "SUMMIT" if summit else "SENT DOWN"
	var tw := heavy.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	UIStyle.draw_ribbon(_page, Rect2(Vector2(x - 6, 16), Vector2(tw + 34, 26)), Color("b8862f") if summit else UIStyle.BURNT_DEEP, 9)
	_page.draw_string(heavy, Vector2(x + 11, 34), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CREAM)
	var head := "Run %d" % run_number(selected)
	_page.draw_string(df, Vector2(x + tw + 44, 37), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
	var when := String(line.get("when", ""))
	var right := RunHistory.setup_text(line) + (("  ·  " + short_date(when)) if when != "" else "")
	var rw := bold.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_page.draw_string(bold, Vector2(r.size.x - 26 - rw, 34), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, soft)
	# How it ended, in Mags's hand.
	_page.draw_string(hand, Vector2(x, 76), String(line.get("ending", "")), HORIZONTAL_ALIGNMENT_LEFT, w, 26, UIStyle.BURNT_DEEP if not summit else ink)
	_page.draw_line(Vector2(20, 90), Vector2(r.size.x - 20, 90), Color(ink, 0.25), 1.5)
	# The three big numbers.
	var nums: Array = []
	if legacy:
		nums = [["TALLY", UIStyle.thousands(int(line.get("metres", 0)))], ["PITCHES TOPPED", str(int(line.get("pitches_topped", 0)))], ["BIGGEST MOVE", "-"]]
	else:
		nums = [["HEIGHT", "%s m" % UIStyle.thousands(int(line.get("metres", 0)))], ["BIGGEST MOVE", _best_move_text(line)], ["PITCHES TOPPED", _pitches_text(line)]]
	var cw := w / 3.0
	for i in nums.size():
		var cx := x + i * cw
		_page.draw_string(heavy, Vector2(cx, 116), nums[i][0], HORIZONTAL_ALIGNMENT_LEFT, cw - 10, 12, soft)
		_page.draw_string(df, Vector2(cx, 152), nums[i][1], HORIZONTAL_ALIGNMENT_LEFT, cw - 10, 32, UIStyle.BURNT_DEEP if i == 0 else ink)
	var y := 178.0
	if legacy:
		_page.draw_string(bold, Vector2(x, y + 4), "An older run, from before the log: only its result, grade, kit and tally were kept.", HORIZONTAL_ALIGNMENT_LEFT, w, 14, soft)
		return
	# Above the summit, best pitch and time, on one line.
	var notes: PackedStringArray = []
	if int(line.get("above", 0)) > 0:
		notes.append("%d above the summit (%s m)" % [int(line.above), UIStyle.thousands(int(line.get("above_metres", 0)))])
	var bp: Dictionary = line.get("best_pitch", {})
	if not bp.is_empty() and String(bp.get("title", "")) != "":
		notes.append("Best pitch: %s, %s m" % [String(bp.title), UIStyle.thousands(int(bp.get("metres", 0)))])
	if int(line.get("seconds", 0)) > 0:
		notes.append(RunStats.format_time(float(line.seconds)))
	if not notes.is_empty():
		_page.draw_string(bold, Vector2(x, y), "  ·  ".join(notes), HORIZONTAL_ALIGNMENT_LEFT, w, 14, ink)
	y += 30.0
	# The cards, most played first.
	var cards := RunHistory.cards_of(line)
	var deck_n: int = (line.get("deck", []) as Array).size()
	var played := int(line.get("cards_played", 0))
	var ch := "CARDS USED  ·  %d IN THE DECK" % deck_n + (("  ·  %d PLAYS" % played) if played > 0 else "")
	_page.draw_string(heavy, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, w, 13, ink)
	y += 10.0
	var cols := CHIP_COLS
	var chip_w := (w - (cols - 1) * 8.0) / cols
	var shown := mini(cards.size(), cols * CHIP_ROWS)
	var more := cards.size() - shown
	if more > 0:
		shown -= 1
		more += 1
	for i in shown:
		var c: Dictionary = cards[i]
		var cr := Rect2(Vector2(x + (i % cols) * (chip_w + 8.0), y + (i / cols) * (CHIP_H + 6.0)), Vector2(chip_w, CHIP_H))
		_chip(cr, c, i < RunHistory.TOP_PLAYED and int(c.plays) > 0)
	if more > 0:
		var i := shown
		var cr := Rect2(Vector2(x + (i % cols) * (chip_w + 8.0), y + (i / cols) * (CHIP_H + 6.0)), Vector2(chip_w, CHIP_H))
		_page.draw_style_box(UIStyle.box(Color(ink, 0.08), 6, Color(ink, 0.3), 1), cr)
		UIStyle.draw_text_centered(_page, bold, cr.get_center() + Vector2(0, 5), "+%d more" % more, 13, soft)
	if cards.is_empty():
		_page.draw_string(bold, Vector2(x, y + 22), "No cards kept for this run.", HORIZONTAL_ALIGNMENT_LEFT, w, 13, soft)
	var chip_rows := ceili((shown + (1 if more > 0 else 0)) / float(cols))
	y += maxi(chip_rows, 1) * (CHIP_H + 6.0) + 22.0
	# The rack.
	var gear := RunHistory.gear_names(line)
	_page.draw_string(heavy, Vector2(x, y), "GEAR", HORIZONTAL_ALIGNMENT_LEFT, w, 13, ink)
	var gw := heavy.get_string_size("GEAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_page.draw_string(bold, Vector2(x + gw + 14, y), "  ·  ".join(gear) if not gear.is_empty() else "No gear on the rack.", HORIZONTAL_ALIGNMENT_LEFT, w - gw - 14, 14, ink if not gear.is_empty() else soft)
	# The seed, small at the foot of the page.
	var foot := "Mountain seed %d" % int(line.get("seed", 0))
	if bool(line.get("fingertips", false)):
		foot = "Fingertips caught you once  ·  " + foot
	if String(line.get("version", "")) != "":
		foot += "  ·  " + String(line.version)
	_page.draw_string(bold, Vector2(x, r.size.y - 16), foot, HORIZONTAL_ALIGNMENT_LEFT, w, 12, soft)


## One card: its build's colour down the left, its name, and how often it
## was played. The most-played three are marked in gold.
func _chip(cr: Rect2, c: Dictionary, top: bool) -> void:
	var ink := UIStyle.INK
	var col: Color = PitchCardView.BUILD_COLOURS.get(StringName(c.build), UIStyle.SANDSTONE)
	var plays := int(c.plays)
	_page.draw_style_box(UIStyle.box(Color(1, 1, 1, 0.35) if plays > 0 else Color(ink, 0.05), 6, Color(UIStyle.GOLD.darkened(0.25), 0.9) if top else Color(ink, 0.25), 2 if top else 1), cr)
	_page.draw_rect(Rect2(cr.position + Vector2(3, 3), Vector2(5, cr.size.y - 6)), col)
	var bold := UIStyle.body_bold()
	var heavy := UIStyle.body_heavy()
	var label := String(c.title)
	if int(c.n) > 1:
		label = "%d× %s" % [int(c.n), label]
	var right := ("×%d" % plays) if plays > 0 else "unplayed"
	var rw := heavy.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	# A long name steps down until it fits beside its count.
	var ls := 13
	while ls > 10 and bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x > cr.size.x - rw - 26:
		ls -= 1
	_page.draw_string(bold, cr.position + Vector2(14, 20), label, HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - rw - 26, ls, ink if plays > 0 else Color(ink, 0.55))
	_page.draw_string(heavy, Vector2(cr.end.x - rw - 8, cr.position.y + 20), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.BURNT_DEEP if plays > 0 else Color(ink, 0.45))


# ---- Keys ------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_H, KEY_BACKSPACE:
			back_button.press()
		KEY_UP, KEY_W:
			_select(selected - 1)
		KEY_DOWN, KEY_S:
			_select(selected + 1)
		KEY_PAGEUP:
			_select(selected - visible_rows())
		KEY_PAGEDOWN:
			_select(selected + visible_rows())
		KEY_HOME:
			_select(0)
		KEY_END:
			_select(runs.size() - 1)
