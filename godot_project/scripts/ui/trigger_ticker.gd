class_name TriggerTicker
extends VBoxContainer
## The resolution chain, in order: "1  Dynamic Climber  Momentum +10 (8 → 18)".
## Each line carries its card's colour and fades after a few seconds. The
## numbers make left-to-right resolution visible while climbing.

const MAX_LINES := 5


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	custom_minimum_size = Vector2(320, 0)


func clear() -> void:
	for child in get_children():
		child.queue_free()


func add_records(records: Array[TriggerRecord], delay_step: float = 0.18) -> void:
	var n := 0
	for record in records:
		var line := _Line.new()
		line.number = n + 1
		line.record = record
		line.custom_minimum_size = Vector2(320, 30)
		line.modulate.a = 0.0
		add_child(line)
		var t := line.create_tween()
		t.tween_interval(delay_step * n)
		t.tween_property(line, "modulate:a", 1.0, 0.12)
		t.tween_interval(3.6)
		t.tween_property(line, "modulate:a", 0.0, 0.6)
		t.tween_callback(line.queue_free)
		n += 1
	while get_child_count() > MAX_LINES:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()


class _Line:
	extends Control
	var number: int = 1
	var record: TriggerRecord

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var accent := UIStyle.card_accent(record.card_id) if not record.is_limit_note else UIStyle.BAD
		draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.92), 6, UIStyle.EDGE, 1), r)
		draw_rect(Rect2(0, 3, 4, size.y - 6), accent)
		var c := Vector2(18, size.y * 0.5)
		draw_circle(c, 10, UIStyle.INK)
		draw_circle(c, 9, accent.darkened(0.2))
		UIStyle.draw_text_centered(self, UIStyle.display_font(900), c + Vector2(0, -1), str(number), 11, UIStyle.CREAM)
		var name := "Chain stopped" if record.is_limit_note else record.card_name
		draw_string(UIStyle.body_heavy(), Vector2(34, 20), name, HORIZONTAL_ALIGNMENT_LEFT, 120, 14, accent.lightened(0.45))
		var nw := minf(UIStyle.body_heavy().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, 120)
		draw_string(UIStyle.body_bold(), Vector2(42 + nw, 20), record.effect_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 50 - nw, 13, UIStyle.CREAM)
