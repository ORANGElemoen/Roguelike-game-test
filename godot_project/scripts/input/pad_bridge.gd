extends Node
## Autoload: plays a controller back as key presses (InputMode has the
## table), keeps InputMode.device up to date, hides the mouse pointer while
## the controller is in use, and handles F11 (fullscreen on and off).
##
## Held directions repeat like a held key: the repeats arrive as echo
## presses, so screens that ignore echoes (map points) move one step per
## push, and sliders keep moving.

## Held direction keys from the D-pad: key -> true.
var _dpad_held: Dictionary = {}
## Directions the left stick holds now: key -> true.
var _stick_held: Dictionary = {}
var _triggers_held: Dictionary = {}
## key -> seconds until its next repeat.
var _repeat_in: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_on_button(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		_on_motion(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		if InputMode.is_from_pad(event):
			return
		if event.pressed and InputMode.set_device(InputMode.Device.KEYBOARD) and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion:
		if event.relative.length() > 2.0:
			_use_mouse()
	elif event is InputEventMouseButton and event.pressed:
		_use_mouse()


## F11 comes to _unhandled_input so a text field could still take it.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		GameSettings.toggle_fullscreen()
		get_viewport().set_input_as_handled()


func _on_button(event: InputEventJoypadButton) -> void:
	_use_pad(event.device)
	if not InputMode.BUTTON_KEYS.has(event.button_index):
		return
	var entry: Array = InputMode.BUTTON_KEYS[event.button_index]
	var key: Key = entry[0]
	if event.pressed:
		if key in InputMode.REPEATING:
			if _dpad_held.has(key):
				return
			_dpad_held[key] = true
		_send(key, true, entry[1])
	else:
		if key in InputMode.REPEATING:
			_dpad_held.erase(key)
		_send(key, false, entry[1])


func _on_motion(event: InputEventJoypadMotion) -> void:
	match event.axis:
		JOY_AXIS_LEFT_X:
			_stick_axis(event.axis_value, KEY_LEFT, KEY_RIGHT, event.device)
		JOY_AXIS_LEFT_Y:
			_stick_axis(event.axis_value, KEY_UP, KEY_DOWN, event.device)
		JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT:
			var key: Key = InputMode.TRIGGER_KEYS[event.axis]
			var held: bool = _triggers_held.has(key)
			if not held and event.axis_value > InputMode.TRIGGER_PRESS:
				_use_pad(event.device)
				_triggers_held[key] = true
				_send(key, true)
			elif held and event.axis_value < InputMode.TRIGGER_RELEASE:
				_triggers_held.erase(key)
				_send(key, false)


func _stick_axis(value: float, neg: Key, pos: Key, device: int) -> void:
	for pair in [[neg, -value], [pos, value]]:
		var key: Key = pair[0]
		var amount: float = pair[1]
		var held := _stick_held.has(key)
		if not held and amount > InputMode.STICK_PRESS:
			_use_pad(device)
			_stick_held[key] = true
			if not _dpad_held.has(key):
				_send(key, true)
		elif held and amount < InputMode.STICK_RELEASE:
			_stick_held.erase(key)
			if not _dpad_held.has(key):
				_send(key, false)


func _process(delta: float) -> void:
	for key in InputMode.REPEATING:
		if not (_dpad_held.has(key) or _stick_held.has(key)):
			_repeat_in.erase(key)
			continue
		var t: float = float(_repeat_in.get(key, InputMode.REPEAT_DELAY)) - delta
		if t <= 0.0:
			_send(key, true, false, true)
			t = InputMode.REPEAT_EVERY
		_repeat_in[key] = t


## Starts a key's repeat clock when it is first pressed.
func _send(key: Key, pressed: bool, shift: bool = false, echo: bool = false) -> void:
	if pressed and not echo and key in InputMode.REPEATING:
		_repeat_in[key] = InputMode.REPEAT_DELAY
	# Deferred: a key pushed from inside _input would run before this
	# controller event finished.
	Input.parse_input_event.call_deferred(InputMode.make_key(key, pressed, shift, echo))


func _use_pad(device: int) -> void:
	InputMode.pad_style = InputMode.style_for_name(Input.get_joy_name(device))
	if InputMode.set_device(InputMode.Device.PAD) and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _use_mouse() -> void:
	if InputMode.set_device(InputMode.Device.MOUSE) and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_joy_connection(_device: int, connected: bool) -> void:
	if not connected and Input.get_connected_joypads().is_empty():
		_dpad_held.clear()
		_stick_held.clear()
		_triggers_held.clear()
		_use_mouse()
