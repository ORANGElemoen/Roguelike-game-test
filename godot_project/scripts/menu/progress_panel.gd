class_name ProgressPanel
extends MenuPanel
## Progress (main menu): what carries between runs. Your totals, every
## milestone with what it unlocks (ticked once reached), and which grades
## are open. Read only; Start run is where grades and kits are picked.
##
## Keys: Enter or Esc go back.

var profile: PlayerProfile
var back_button: MenuPlaque
var _list: Control
var _grades: Label
## [goal, reward, reached] for each milestone, in Unlocks order.
var rows: Array = []
## [label, value] chips across the top.
var chips: Array = []

const W := 720.0
const H := 640.0
const ROW_H := 36.0


func _build() -> void:
	kicker = "BETWEEN RUNS"
	title = "PROGRESS"
	panel_size = Vector2(W, H)
	_list = Control.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.draw.connect(_draw_list)
	body.add_child(_list)
	_grades = UIStyle.label(body, "", 14, UIStyle.CREAM, UIStyle.body_bold(), 0, W - 60)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.subtitle = "Esc"
	back_button.primary = true
	back_button.focused = true
	back_button.pressed.connect(func() -> void:
		MenuSounds.play(&"click")
		close())
	body.add_child(back_button)


func open_for(p: PlayerProfile) -> void:
	profile = p
	chips = [
		["RUNS", str(p.runs_finished)],
		["SUMMITS", str(p.summits)],
		["BEST SCORE", UIStyle.thousands(p.best_score)],
		["GRADES OPEN", "0-%d" % p.highest_grade if p.highest_grade > 0 else "0"],
	]
	rows = []
	for m in Unlocks.MILESTONES:
		rows.append([String(m.goal), Unlocks.reward_text(m), p.has_unlocked(m.id)])
	var g := p.highest_grade
	var line := "Grades: %d of %d open." % [g, DifficultyGrades.MAX]
	if g < DifficultyGrades.MAX:
		line += " Reach the summit at Grade %d to open Grade %d (%s)." % [g, g + 1, DifficultyGrades.NAMES[g + 1]]
	else:
		line += " Every grade is open."
	if p.best_summit_grade >= 0:
		line += " Highest summit: Grade %d." % p.best_summit_grade
	_grades.text = line
	open()


func reached_count() -> int:
	var n := 0
	for r in rows:
		if r[2]:
			n += 1
	return n


var _chips_y: float = 0.0


func _layout_body() -> void:
	if _list == null:
		return
	var y := content_top() + 4.0
	_chips_y = y
	y += 74.0
	_list.position = Vector2(24, y)
	_list.size = Vector2(W - 48, 22 + rows.size() * ROW_H)
	y += _list.size.y + 10.0
	_grades.position = Vector2(30, y)
	_grades.size = Vector2(W - 60, 40)
	back_button.size = Vector2(250, 54)
	back_button.position = Vector2(W * 0.5 - 125, panel_size.y - 76.0)
	_list.queue_redraw()


func _draw() -> void:
	super._draw()
	var r := panel_rect()
	var cw := (r.size.x - 48) / maxf(chips.size(), 1)
	for i in chips.size():
		var cell := Rect2(r.position.x + 24 + cw * i + 4, r.position.y + _chips_y, cw - 8, 62)
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0.28), 8, Color(UIStyle.SANDSTONE, 0.25), 1), cell)
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(cell.get_center().x, cell.position.y + 16), chips[i][0], 12, UIStyle.CREAM_DIM)
		UIStyle.draw_text_centered(self, UIStyle.display_font(800), Vector2(cell.get_center().x, cell.position.y + 41), chips[i][1], 24, UIStyle.GOLD, 4)


func _draw_list() -> void:
	var w := _list.size.x
	var head := "MILESTONES  %d / %d" % [reached_count(), rows.size()]
	_list.draw_string(UIStyle.body_heavy(), Vector2(6, 14), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.SANDSTONE_LIGHT)
	var tw := UIStyle.body_heavy().get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_list.draw_line(Vector2(tw + 16, 9), Vector2(w - 6, 9), Color(UIStyle.SANDSTONE, 0.35), 1.0)
	for i in rows.size():
		var cy := 22.0 + i * ROW_H + ROW_H * 0.5
		var done: bool = rows[i][2]
		if i % 2 == 0:
			_list.draw_rect(Rect2(0, cy - ROW_H * 0.5, w, ROW_H), Color(1, 1, 1, 0.03))
		# A filled gem once reached, an empty ring before.
		if done:
			UIStyle.draw_diamond(_list, Vector2(16, cy), 7, UIStyle.GOLD)
		else:
			_list.draw_arc(Vector2(16, cy), 6, 0, TAU, 20, Color(UIStyle.CREAM_DIM, 0.6), 1.5)
		var reward: String = rows[i][1]
		reward = reward.substr(0, 1).to_upper() + reward.substr(1)
		var rw := UIStyle.body_heavy().get_string_size(reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_list.draw_string(UIStyle.body_bold(), Vector2(34, cy + 5), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, w - rw - 58, 14, UIStyle.CREAM if done else UIStyle.CREAM_DIM)
		_list.draw_string(UIStyle.body_heavy(), Vector2(w - 8 - rw, cy + 5), reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.GOLD if done else UIStyle.SANDSTONE)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			back_button.press()
