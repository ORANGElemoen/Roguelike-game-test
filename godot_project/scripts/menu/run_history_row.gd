class_name RunHistoryRow
extends Control
## One past run in the Past runs list (RunHistoryPanel): a carved plaque
## (FeelButton.paint_plaque) with the run's number, when it was, how it
## was set up and how high it got. A summit carries a gold flag, a fall a
## red arrow down. The chosen row is lit burnt orange and leans in; a click
## chooses it.

signal picked

var line: Dictionary = {}:
	set(v):
		line = v
		queue_redraw()
var number: int = 0:
	set(v):
		number = v
		queue_redraw()
var selected: bool = false:
	set(v):
		if v == selected:
			return
		selected = v
		create_tween().tween_property(self, "_lit", 1.0 if v else 0.0, 0.12)
		if is_inside_tree():
			UIFeel.hover(self, v)
			if v:
				_shine = 0.0
				create_tween().tween_property(self, "_shine", 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
var _lit: float = 0.0:
	set(v):
		_lit = v
		queue_redraw()
var _hover: float = 0.0:
	set(v):
		_hover = v
		queue_redraw()
var _shine: float = 0.0:
	set(v):
		_shine = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5
	mouse_entered.connect(func() -> void: create_tween().tween_property(self, "_hover", 1.0, 0.1))
	mouse_exited.connect(func() -> void: create_tween().tween_property(self, "_hover", 0.0, 0.12))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		picked.emit()


func _draw() -> void:
	var summit := String(line.get("result", "")) == "summit"
	var base := UIStyle.CHARCOAL_2.lerp(UIStyle.BURNT_DEEP, _lit)
	var face := FeelButton.paint_plaque(self, size, base, maxf(_lit, _hover * 0.6), _shine, 0.0, false)
	var pad := 20.0
	# The flag (summit) or the arrow down (fall).
	var ic := Vector2(face.position.x + pad + 8, face.get_center().y)
	if summit:
		HudIcon.paint(self, HudIcon.Kind.FLAG, ic, 22, UIStyle.GOLD)
	else:
		_arrow_down(ic, 9.0, UIStyle.BAD)
	var x := face.position.x + pad + 26
	var top := face.position.y + face.size.y * 0.42
	var bot := face.position.y + face.size.y * 0.8
	var heavy := UIStyle.body_heavy()
	var bold := UIStyle.body_bold()
	var head := "RUN %d" % number if number > 0 else "RUN"
	draw_string(heavy, Vector2(x, top), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.CREAM)
	var hw := heavy.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var when := String(line.get("when", ""))
	var res := "SUMMIT" if summit else "SENT DOWN"
	draw_string(heavy, Vector2(x + hw + 10, top), res, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, (UIStyle.GOLD if summit else UIStyle.BAD.lightened(0.2)).lerp(UIStyle.CREAM, _lit * 0.7))
	var sub := RunHistory.setup_text(line)
	if when != "":
		sub = "%s  ·  %s" % [RunHistoryPanel.short_date(when), sub]
	# The height, big on the right.
	var legacy := bool(line.get("legacy", false))
	var big := UIStyle.thousands(int(line.get("metres", 0))) + ("" if legacy else " m")
	var df := UIStyle.display_font(800)
	var bw := df.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var right := face.end.x - pad - 4
	draw_string(df, Vector2(right - bw, face.get_center().y + 8), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UIStyle.GOLD if summit else UIStyle.SANDSTONE_LIGHT)
	draw_string(bold, Vector2(x, bot), sub, HORIZONTAL_ALIGNMENT_LEFT, maxf(40.0, right - bw - x - 12), 12, UIStyle.CREAM_DIM.lerp(UIStyle.CREAM, _lit))


func _arrow_down(c: Vector2, r: float, col: Color) -> void:
	draw_line(c + Vector2(0, -r), c + Vector2(0, r * 0.6), col, 3.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.75, r * 0.05), c + Vector2(r * 0.75, r * 0.05), c + Vector2(0, r * 1.05)]), col)
