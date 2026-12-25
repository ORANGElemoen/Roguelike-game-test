class_name PitchDeckView
extends Control
## The v0.3 deck and gear rack, opened with D on the map. Read-only for
## now: every card you carry (hover one to read it) and the rack in order.

signal closed

var _open: bool = false
var _nodes: Array[Node] = []
var _e: ExpeditionState


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return _open


func open(e: ExpeditionState) -> void:
	_e = e
	for n in _nodes:
		n.queue_free()
	_nodes.clear()
	size = get_viewport_rect().size
	var keys := e.climb_deck.duplicate()
	keys.sort()
	var per_row := 10
	var sc := 0.62
	var cw := PitchCardView.SIZE.x * sc
	var ch := PitchCardView.SIZE.y * sc
	var gap := 10.0
	var x0 := (size.x - (per_row * cw + (per_row - 1) * gap)) * 0.5
	for i in keys.size():
		var v := PitchCardView.new().setup(PitchCardLibrary.from_key(keys[i])).with_chalk()
		v.scale = Vector2(sc, sc)
		v.home = Vector2(x0 + (i % per_row) * (cw + gap), 96 + (i / per_row) * (ch + 14))
		v.position = v.home
		add_child(v)
		_nodes.append(v)
	visible = true
	_open = true
	PitchAudio.sfx("card_shuffle", 1.0, -8.0)
	queue_redraw()


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	closed.emit()


func _unhandled_input(e: InputEvent) -> void:
	if _open and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_D, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		close()
		get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if _open and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		close()


func _draw() -> void:
	if not _open or _e == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.05, 0.9))
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), Vector2(size.x * 0.5, 42), "YOUR DECK  ·  %d CARDS" % _e.climb_deck.size(), 30, UIStyle.GOLD, 5)
	var names: PackedStringArray = []
	for g in _e.gear:
		names.append(PitchGear.get_gear(g).title)
	var rack := "Gear rack, left to right: " + (", ".join(names) if not names.is_empty() else "empty")
	UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(size.x * 0.5, 72), rack, 16, UIStyle.CREAM)
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(size.x * 0.5, size.y - 22), "D or Esc to close", 14, UIStyle.CREAM_DIM)
