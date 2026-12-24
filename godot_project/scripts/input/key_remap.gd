extends Node
## Autoload "KeyRemap": plays a rebound key back as the standard key every
## screen reads (KeyBindings), before any screen sees it. It keeps itself
## the last child of the root, which Godot asks about input first.
##
## Keys typed into a text field, controller presses (already standard keys)
## and keys while Settings → Controls is waiting for a new key pass through
## untouched.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.child_entered_tree.connect(func(_n: Node) -> void: _stay_last.call_deferred())
	_stay_last.call_deferred()


func _stay_last() -> void:
	var root := get_tree().root
	if get_parent() == root and get_index() != root.get_child_count() - 1:
		root.move_child(self, -1)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or KeyBindings.listening or not KeyBindings.has_custom():
		return
	if event.has_meta(&"from_pad") or event.has_meta(&"from_remap"):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var k: Key = event.keycode
	var to := KeyBindings.translate(k)
	if to == k:
		return
	get_viewport().set_input_as_handled()
	if to == KEY_NONE:
		return
	var ev := event.duplicate() as InputEventKey
	ev.keycode = to
	ev.physical_keycode = to
	ev.key_label = to
	ev.unicode = 0
	ev.set_meta(&"from_remap", true)
	Input.parse_input_event(ev)
