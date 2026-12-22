class_name ArtScreen
extends Control
## Base for the full-screen menu scenes that sit on the painted mountain
## (Progress, the run setup): its own MenuArt with the parallax, a fade in
## and out, and the open / close / closed protocol of MenuPanel. The
## painting only animates while the screen is open.

signal closed

var art: MenuArt
var _open: bool = false
var _time: float = 0.0
## Fades in from 0 to 1 when the screen opens (drives intro animations).
var intro: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	art = MenuArt.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(art)
	_build()
	resized.connect(_layout)
	_layout()
	add_to_group(&"input_device_listeners")
	_update_hints()


## Called when the player switches between keyboard and controller.
func on_input_device_changed() -> void:
	_update_hints()


## Subclasses word their key hints for the device in use (InputMode).
func _update_hints() -> void:
	pass


## Subclasses create their controls here (art exists, behind them).
func _build() -> void:
	pass


## Subclasses place their controls here.
func _layout() -> void:
	pass


func open() -> void:
	_open = true
	visible = true
	art.process_mode = Node.PROCESS_MODE_INHERIT
	_time = 0.0
	intro = 0.0
	_update_hints()
	_layout()
	modulate.a = 0.0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.22)
	var i := create_tween()
	i.tween_property(self, "intro", 1.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	art.process_mode = Node.PROCESS_MODE_DISABLED
	closed.emit()


func is_open() -> bool:
	return _open


func _gui_input(event: InputEvent) -> void:
	# Nothing under the screen reacts to the mouse.
	if event is InputEventMouseButton:
		accept_event()


## A sound through the Audio autoload (SFX bus), if it's there.
func sfx(name: String, volume_db: float = 0.0) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var audio := tree.root.get_node_or_null(^"Audio")
	if audio != null and audio.has_method("sfx"):
		audio.call("sfx", "sfx/" + name, 1.0, volume_db, 0.04)


## The darker left band behind a column of text, like the main menu's.
static func draw_left_shade(ci: CanvasItem, size: Vector2, reach: float = 0.55, strength: float = 0.72) -> void:
	var steps := 16
	for i in steps:
		var x0 := size.x * reach * i / steps
		var x1 := size.x * reach * (i + 1) / steps
		var a0 := strength * pow(1.0 - float(i) / steps, 1.4)
		var a1 := strength * pow(1.0 - float(i + 1) / steps, 1.4)
		var c0 := Color(0.07, 0.04, 0.04, a0)
		var c1 := Color(0.07, 0.04, 0.04, a1)
		ci.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, size.y), Vector2(x0, size.y)]), PackedColorArray([c0, c1, c1, c0]))
