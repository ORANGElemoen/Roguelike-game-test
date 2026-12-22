class_name InputMode
extends RefCounted
## Which device the player used last (mouse, keyboard or controller), and the
## controller-to-key table the PadBridge autoload plays back.
##
## Every screen in the game already runs on the keyboard, so a controller is
## translated into the same keys: the D-pad and left stick are the arrow
## keys, A is Enter, B is Esc, and so on (see [constant BUTTON_KEYS]). That
## keeps one set of rules per screen, and anything a key can do the pad can.
##
## Screens that word their hints for the device listen for changes: nodes in
## the "input_device_listeners" group get on_input_device_changed().

enum Device { MOUSE, KEYBOARD, PAD }

## Controller button to [key, shift held]. Xbox names; other pads map to the
## same positions (A is the bottom face button).
const BUTTON_KEYS := {
	JOY_BUTTON_A: [KEY_ENTER, false],
	JOY_BUTTON_B: [KEY_ESCAPE, false],
	JOY_BUTTON_X: [KEY_SPACE, false],
	JOY_BUTTON_Y: [KEY_D, false],
	JOY_BUTTON_START: [KEY_ESCAPE, false],
	JOY_BUTTON_BACK: [KEY_HOME, false],
	JOY_BUTTON_LEFT_STICK: [KEY_H, false],
	JOY_BUTTON_RIGHT_STICK: [KEY_P, false],
	JOY_BUTTON_LEFT_SHOULDER: [KEY_TAB, true],
	JOY_BUTTON_RIGHT_SHOULDER: [KEY_TAB, false],
	JOY_BUTTON_DPAD_UP: [KEY_UP, false],
	JOY_BUTTON_DPAD_DOWN: [KEY_DOWN, false],
	JOY_BUTTON_DPAD_LEFT: [KEY_LEFT, false],
	JOY_BUTTON_DPAD_RIGHT: [KEY_RIGHT, false],
}
## Triggers, pressed past half way: LT takes the safer route (S), RT skips
## to the next choice (F).
const TRIGGER_KEYS := {
	JOY_AXIS_TRIGGER_LEFT: KEY_S,
	JOY_AXIS_TRIGGER_RIGHT: KEY_F,
}
## Buttons that repeat while held (like a held arrow key).
const REPEATING: Array[Key] = [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
const STICK_PRESS := 0.55
const STICK_RELEASE := 0.35
const TRIGGER_PRESS := 0.5
const TRIGGER_RELEASE := 0.3
## Held direction: first repeat after this, then every REPEAT_EVERY (s).
const REPEAT_DELAY := 0.38
const REPEAT_EVERY := 0.11

static var device: int = Device.MOUSE
## Pad naming: "xbox" (A B X Y) or "playstation" (Cross Circle Square
## Triangle), from the last controller's name.
static var pad_style: String = "xbox"


static func using_pad() -> bool:
	return device == Device.PAD


static func using_mouse() -> bool:
	return device == Device.MOUSE


## Records the device; tells listeners when it changed. Returns true if so.
static func set_device(d: int) -> bool:
	if d == device:
		return false
	device = d
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group(&"input_device_listeners", &"on_input_device_changed")
	return true


static func style_for_name(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for word in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if n.contains(word):
			return "playstation"
	return "xbox"


## A button's name for hints, in the current pad's style.
## [param what]: accept, back, x, y, lb, rb, lt, rt, start, select, dpad.
static func pad_name(what: String) -> String:
	var ps := pad_style == "playstation"
	match what:
		"accept":
			return "Cross" if ps else "A"
		"back":
			return "Circle" if ps else "B"
		"x":
			return "Square" if ps else "X"
		"y":
			return "Triangle" if ps else "Y"
		"lb":
			return "L1" if ps else "LB"
		"rb":
			return "R1" if ps else "RB"
		"lt":
			return "L2" if ps else "LT"
		"rt":
			return "R2" if ps else "RT"
		"start":
			return "Options" if ps else "Start"
		"select":
			return "Share" if ps else "View"
		"dpad":
			return "D-pad"
		"ls":
			return "L3" if ps else "LS"
		"rs":
			return "R3" if ps else "RS"
	return what


## A key event as if the keyboard sent it, marked as coming from the pad.
static func make_key(keycode: Key, pressed: bool, shift: bool = false, echo: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	ev.echo = echo
	ev.shift_pressed = shift
	ev.set_meta(&"from_pad", true)
	return ev


static func is_from_pad(event: InputEvent) -> bool:
	return event.has_meta(&"from_pad")
