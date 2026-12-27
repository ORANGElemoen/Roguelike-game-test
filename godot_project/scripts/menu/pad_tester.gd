class_name PadTester
extends Control
## The controller check in Settings → Controls (v0.2): the connected
## controller's name, and a drawing of its buttons, triggers and sticks
## that light up as they're used, each with what it does in the game
## (InputMode's table). B and Start still go back, as everywhere.

## [button, short name key for InputMode.pad_name, what it does, position (0-1)].
const BUTTONS: Array = [
	[JOY_BUTTON_A, "accept", "Select, play", Vector2(0.80, 0.50)],
	[JOY_BUTTON_B, "back", "Back", Vector2(0.88, 0.38)],
	[JOY_BUTTON_X, "x", "Speed", Vector2(0.71, 0.38)],
	[JOY_BUTTON_Y, "y", "Deck", Vector2(0.80, 0.26)],
	[JOY_BUTTON_LEFT_SHOULDER, "lb", "Passive card", Vector2(0.22, 0.10)],
	[JOY_BUTTON_RIGHT_SHOULDER, "rb", "Passive card", Vector2(0.78, 0.10)],
	[JOY_BUTTON_BACK, "select", "Back to you", Vector2(0.42, 0.30)],
	[JOY_BUTTON_START, "start", "Pause", Vector2(0.58, 0.30)],
	[JOY_BUTTON_DPAD_UP, "dpad", "", Vector2(0.20, 0.56)],
	[JOY_BUTTON_DPAD_DOWN, "dpad", "", Vector2(0.20, 0.74)],
	[JOY_BUTTON_DPAD_LEFT, "dpad", "", Vector2(0.12, 0.65)],
	[JOY_BUTTON_DPAD_RIGHT, "dpad", "", Vector2(0.28, 0.65)],
]

var _time: float = 0.0
## Buttons seen pressed since the panel opened (the check's tick list).
var seen: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var d := pad()
	if d >= 0:
		for b in BUTTONS:
			if Input.is_joy_button_pressed(d, b[0]):
				seen[b[0]] = true
	queue_redraw()


## The controller to show: the first connected one (-1 = none).
static func pad() -> int:
	var pads := Input.get_connected_joypads()
	return pads[0] if not pads.is_empty() else -1


## What a button does in v0.3, where a pitch is played in turns.
const PITCH_DOES := {"select": "Map", "x": "End turn", "lb": "Gear rack", "rb": "Gear rack", "lt": "Skip a reward", "rt": "", "ls": "Move · press: a good line", "rs": ""}


static func _does(id: String, v02: String) -> String:
	return String(PITCH_DOES.get(id, v02)) if ExpeditionGame.use_pitch else v02


func _draw() -> void:
	var w := size.x
	draw_style_box(UIStyle.box(Color(0, 0, 0, 0.22), 10, Color(UIStyle.SANDSTONE, 0.25), 1), Rect2(Vector2.ZERO, size))
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(w * 0.5, 22), "CONTROLLER CHECK", 13, UIStyle.GOLD)
	var d := pad()
	var f := UIStyle.body_bold()
	if d < 0:
		UIStyle.draw_text_centered(self, f, Vector2(w * 0.5, 50), "No controller connected. Plug one in or pair it, and it shows here.", 14, UIStyle.CREAM_DIM)
	else:
		var style := "PlayStation-style" if InputMode.style_for_name(Input.get_joy_name(d)) == "playstation" else "Xbox-style"
		UIStyle.draw_text_centered(self, f, Vector2(w * 0.5, 50), "%s  ·  %s" % [Input.get_joy_name(d), style], 14, UIStyle.CREAM)
		UIStyle.draw_text_centered(self, f, Vector2(w * 0.5, 70), "Press each button: it lights up here. %d of %d tried." % [seen.size(), BUTTONS.size()], 13, UIStyle.CREAM_DIM)
	var area := Rect2(16, 86, w - 32, size.y - 100)
	# The pad's outline.
	var body := Rect2(area.position + area.size * Vector2(0.04, 0.16), area.size * Vector2(0.92, 0.66))
	draw_style_box(UIStyle.box(Color(0.16, 0.12, 0.12), 60, Color(UIStyle.SANDSTONE, 0.35), 2), body)
	for b in BUTTONS:
		var c: Vector2 = area.position + area.size * (b[3] as Vector2)
		var down := d >= 0 and Input.is_joy_button_pressed(d, b[0])
		var r := 15.0
		var fill := UIStyle.GOLD if down else (Color(UIStyle.GOOD, 0.45) if seen.has(b[0]) else Color(0.3, 0.24, 0.22))
		if String(b[1]) in ["lb", "rb"]:
			draw_style_box(UIStyle.box(fill, 6, UIStyle.INK, 2), Rect2(c - Vector2(34, 11), Vector2(68, 22)))
		else:
			draw_circle(c, r + 2, UIStyle.INK)
			draw_circle(c, r, fill)
		var name := InputMode.pad_name(b[1]) if String(b[1]) != "dpad" else ""
		if name != "":
			var fs := 12 if name.length() <= 3 else 9
			UIStyle.draw_text_centered(self, UIStyle.body_heavy(), c + Vector2(0, 4), name, fs, UIStyle.INK if down else UIStyle.CREAM)
		if String(b[2]) != "":
			UIStyle.draw_text_centered(self, f, c + Vector2(0, 32), _does(b[1], b[2]), 12, UIStyle.CREAM_DIM)
	# Triggers, filling as they're pulled.
	for t in [[JOY_AXIS_TRIGGER_LEFT, "lt", "Safer route", 0.22], [JOY_AXIS_TRIGGER_RIGHT, "rt", "Skip", 0.78]]:
		var v := Input.get_joy_axis(d, t[0]) if d >= 0 else 0.0
		var r := Rect2(area.position + Vector2(area.size.x * t[3] - 34, 0), Vector2(68, 14))
		draw_style_box(UIStyle.box(Color(0.3, 0.24, 0.22), 5, UIStyle.INK, 2), r)
		if v > 0.02:
			draw_style_box(UIStyle.box(UIStyle.GOLD, 5), Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)))
		UIStyle.draw_text_centered(self, f, r.position + Vector2(34, -4), "%s  %s" % [InputMode.pad_name(t[1]), _does(t[1], t[2])], 12, UIStyle.CREAM_DIM)
	# Sticks: a dot where each one points; clicking it lights the ring.
	for s in [[JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_BUTTON_LEFT_STICK, "ls", "Move · press: panels", Vector2(0.44, 0.64)], [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_BUTTON_RIGHT_STICK, "rs", "Press: target", Vector2(0.63, 0.64)]]:
		var c: Vector2 = area.position + area.size * (s[5] as Vector2)
		var v := Vector2(Input.get_joy_axis(d, s[0]), Input.get_joy_axis(d, s[1])) if d >= 0 else Vector2.ZERO
		var clicked := d >= 0 and Input.is_joy_button_pressed(d, s[2])
		draw_circle(c, 26, UIStyle.INK)
		draw_circle(c, 24, Color(0.24, 0.19, 0.18))
		draw_arc(c, 24, 0, TAU, 32, UIStyle.GOLD if clicked else Color(UIStyle.SANDSTONE, 0.4), 2.0, true)
		draw_circle(c + v.limit_length(1.0) * 16.0, 8, UIStyle.GOLD if v.length() > 0.2 else UIStyle.CREAM_DIM)
		UIStyle.draw_text_centered(self, f, c + Vector2(0, 44), "%s  %s" % [InputMode.pad_name(s[3]), _does(s[3], s[4])], 12, UIStyle.CREAM_DIM)
