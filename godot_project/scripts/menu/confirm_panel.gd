class_name ConfirmPanel
extends MenuPanel
## A yes / no question, such as starting a new run over a saved one.
## Enter or the left button confirms; Esc or the right one cancels.

signal answered(yes: bool)

var sentence: String = ""
var yes_text: String = "YES"
var no_text: String = "CANCEL"
var _label: Label
var _yes: MenuPlaque
var _no: MenuPlaque
var _focus: int = 1


func _build() -> void:
	panel_size = Vector2(560, 250)
	_label = UIStyle.label(body, "", 17, UIStyle.CREAM, UIStyle.body_bold(), 0, 500)
	_yes = MenuPlaque.new()
	_yes.primary = true
	_yes.pressed.connect(func() -> void: _answer(true))
	body.add_child(_yes)
	_no = MenuPlaque.new()
	_no.pressed.connect(func() -> void: _answer(false))
	body.add_child(_no)
	_yes.hovered.connect(func() -> void: _set_focus(0))
	_no.hovered.connect(func() -> void: _set_focus(1))


func ask(p_kicker: String, p_title: String, p_sentence: String, p_yes: String, p_no: String) -> void:
	kicker = p_kicker
	title = p_title
	sentence = p_sentence
	_label.text = sentence
	_yes.text = p_yes
	_no.text = p_no
	open()
	_set_focus(1)


func _layout_body() -> void:
	if _label == null:
		return
	_label.position = Vector2(30, content_top() + 4)
	_label.size = Vector2(panel_size.x - 60, 60)
	for b in [_yes, _no]:
		b.size = Vector2(240, 50)
	_yes.position = Vector2(panel_size.x * 0.5 - 250, panel_size.y - 74)
	_no.position = Vector2(panel_size.x * 0.5 + 10, panel_size.y - 74)


func _set_focus(i: int) -> void:
	_focus = i
	_yes.focused = i == 0
	_no.focused = i == 1


func _answer(yes: bool) -> void:
	close()
	answered.emit(yes)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE:
			_answer(false)
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_TAB:
			_set_focus(1 - _focus)
			MenuSounds.play(&"hover")
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			(_yes if _focus == 0 else _no).press()
