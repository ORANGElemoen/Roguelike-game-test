class_name ControlsPanel
extends MenuPanel
## Settings → Controls (v0.2): rebind the game's letter keys, and check a
## controller.
##
## Left, the keys: every action KeyBindings lists, with the key that does it
## now. Enter (or a click) on a row waits for a new key; Esc cancels the
## wait. A key that another action has swaps with it. Backspace puts the
## row back on its standard key; Reset all puts every row back. Arrows,
## Enter, Esc, Tab, Home, numbers and F keys stay as they are.
##
## Right, the controller check (PadTester): which controller is connected,
## and its buttons, triggers and sticks lighting up as they're used, with
## what each one does in the game.
##
## Keys: ↑ ↓ choose, Enter change, Backspace standard key, Esc back.

const ROW_H := 30.0
const LIST_W := 560.0

var list: Control
var tester: PadTester
var reset_button: MenuPlaque
var back_button: MenuPlaque
var _hint: Label
var _message: Label
var _focus: int = 0
## The row waiting for a new key (-1 = none).
var waiting: int = -1


func _build() -> void:
	kicker = "SETTINGS"
	title = "CONTROLS"
	panel_size = Vector2(1120, 690)
	list = Control.new()
	list.mouse_filter = Control.MOUSE_FILTER_STOP
	list.draw.connect(_draw_list)
	list.gui_input.connect(_list_input)
	body.add_child(list)
	tester = PadTester.new()
	body.add_child(tester)
	_message = UIStyle.label(body, "", 14, UIStyle.GOLD, UIStyle.body_bold(), 0, LIST_W)
	_hint = UIStyle.label(body, "↑ ↓ choose   ·   Enter change   ·   Backspace standard key   ·   Esc back", 14, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0)
	reset_button = MenuPlaque.new()
	reset_button.text = "RESET ALL"
	reset_button.pressed.connect(_reset_all)
	body.add_child(reset_button)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.primary = true
	back_button.pressed.connect(close)
	body.add_child(back_button)


func _layout_body() -> void:
	if list == null:
		return
	var top := content_top() + 4.0
	list.position = Vector2(30, top + 22)
	list.size = Vector2(LIST_W, ROW_H * KeyBindings.listed().size())
	tester.position = Vector2(panel_size.x - 30 - 470, top)
	tester.size = Vector2(470, 440)
	_message.position = Vector2(30, list.position.y + list.size.y + 8)
	_message.size = Vector2(LIST_W, 20)
	var by := panel_size.y - 62.0
	reset_button.size = Vector2(220, 46)
	back_button.size = Vector2(220, 46)
	reset_button.position = Vector2(panel_size.x * 0.5 - 230, by)
	back_button.position = Vector2(panel_size.x * 0.5 + 10, by)
	_hint.position = Vector2(30, by - 30)
	_hint.size = Vector2(panel_size.x - 60, 20)
	list.queue_redraw()


func open() -> void:
	waiting = -1
	_focus = 0
	_message.text = ""
	super.open()


func close() -> void:
	if not is_open():
		return
	_stop_waiting()
	GameSettings.save_settings()
	super.close()


func _draw_list() -> void:
	var f := UIStyle.body_bold()
	UIStyle.draw_text_centered(list, UIStyle.body_heavy(), Vector2(70, -12), "KEYS", 13, UIStyle.GOLD)
	for i in KeyBindings.listed().size():
		var a: Array = KeyBindings.listed()[i]
		var r := Rect2(0, i * ROW_H, LIST_W, ROW_H - 3)
		if i == _focus:
			list.draw_style_box(UIStyle.box(Color(1, 1, 1, 0.07), 6), r)
			UIStyle.draw_diamond(list, Vector2(8, r.get_center().y), 4, UIStyle.GOLD)
		list.draw_string(f, Vector2(20, r.position.y + 20), a[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.CREAM)
		var text := "Press a key…" if i == waiting else KeyBindings.key_name(KeyBindings.key_for(a[0]))
		if i == waiting:
			list.draw_string(UIStyle.body_heavy(), Vector2(LIST_W - 160, r.position.y + 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.GOLD)
			continue
		var kw := maxf(UIStyle.keycap_width(text, 14), 34.0)
		UIStyle.draw_keycap(list, Rect2(LIST_W - 70 - kw * 0.5, r.position.y + 3, kw, ROW_H - 9), text, 14)
		if KeyBindings.key_for(a[0]) != a[2]:
			list.draw_string(f, Vector2(LIST_W - 160 - 70, r.position.y + 20), "was %s" % KeyBindings.key_name(a[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)


func _list_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var i := int(event.position.y / ROW_H)
		if i >= 0 and i < KeyBindings.listed().size() and i != _focus and waiting < 0:
			_focus = i
			list.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := int(event.position.y / ROW_H)
		if i >= 0 and i < KeyBindings.listed().size():
			_focus = i
			_start_waiting()
		accept_event()


func _start_waiting() -> void:
	waiting = _focus
	KeyBindings.listening = true
	_message.text = "Press the new key for %s. Esc cancels." % KeyBindings.listed()[_focus][1]
	MenuSounds.play(&"click")
	list.queue_redraw()


func _stop_waiting() -> void:
	waiting = -1
	KeyBindings.listening = false
	list.queue_redraw()


## A key pressed while a row waits: bind it, or say why not.
func take_key(k: Key) -> void:
	var a: Array = KeyBindings.listed()[waiting]
	if k == KEY_ESCAPE:
		_message.text = ""
		_stop_waiting()
		return
	var before := {}
	for b in KeyBindings.listed():
		before[b[0]] = KeyBindings.key_for(b[0])
	if not KeyBindings.bind(a[0], k):
		_message.text = "%s stays for the menus. Pick another key, or Esc." % KeyBindings.key_name(k)
		return
	_message.text = "%s is now %s." % [a[1], KeyBindings.key_name(k)]
	for b in KeyBindings.listed():
		if b[0] != a[0] and before[b[0]] != KeyBindings.key_for(b[0]):
			_message.text += " %s moved to %s." % [b[1], KeyBindings.key_name(KeyBindings.key_for(b[0]))]
	MenuSounds.play(&"click")
	_stop_waiting()
	_refresh_hints()


func _reset_all() -> void:
	KeyBindings.reset_all()
	_message.text = "Every key is back on its standard key."
	_refresh_hints()
	list.queue_redraw()


## Screens that show keys in their hints word them again.
func _refresh_hints() -> void:
	get_tree().call_group(&"input_device_listeners", &"on_input_device_changed")


func _input(event: InputEvent) -> void:
	# While a row waits, the next key is the new binding, whatever it is.
	if not is_open() or waiting < 0:
		return
	if event is InputEventKey and event.pressed and not event.echo and not event.has_meta(&"from_pad"):
		take_key(event.keycode)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	if waiting >= 0:
		take_key(keycode)
		return
	var n := KeyBindings.listed().size()
	match keycode:
		KEY_ESCAPE:
			MenuSounds.play(&"click")
			close()
		KEY_UP:
			_focus = posmod(_focus - 1, n)
			MenuSounds.play(&"hover")
		KEY_DOWN:
			_focus = posmod(_focus + 1, n)
			MenuSounds.play(&"hover")
		KEY_ENTER, KEY_KP_ENTER:
			_start_waiting()
		KEY_BACKSPACE, KEY_DELETE:
			KeyBindings.reset(KeyBindings.listed()[_focus][0])
			_message.text = "%s is back on %s." % [KeyBindings.listed()[_focus][1], KeyBindings.key_name(KeyBindings.listed()[_focus][2])]
			_refresh_hints()
	list.queue_redraw()
