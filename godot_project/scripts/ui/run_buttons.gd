class_name RunButtons
extends Control
## The Map and Deck buttons at the top of the screen during a run (Orange's
## playtest, 27 Dec 2026): look at the route ahead or at every card you
## carry without leaving what you're doing. A pitch has its own pair; the
## game shows another over rewards, camps, Prue's stall and events.

signal map_pressed
signal deck_pressed

const BUTTON := Vector2(118, 44)
const GAP := 8.0
const WIDTH := BUTTON.x * 2.0 + GAP

var map_btn: FeelButton
var deck_btn: FeelButton


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(WIDTH, BUTTON.y)
	map_btn = _button("Map", KEY_M)
	map_btn.pressed.connect(func() -> void: map_pressed.emit())
	deck_btn = _button("Deck", KEY_D)
	deck_btn.position.x = BUTTON.x + GAP
	deck_btn.pressed.connect(func() -> void: deck_pressed.emit())


func _button(text: String, key: Key) -> FeelButton:
	var b := FeelButton.make(text, FeelButton.Tone.SECONDARY, KeyBindings.label(key), BUTTON)
	b.font_px = 16
	add_child(b)
	return b


## Puts the pair with its right end at [param right]. Without the Map
## button (nothing lies ahead above the summit) Deck keeps its place.
func place(right: float, y: float = 12.0) -> void:
	position = Vector2(right - WIDTH, y)
