class_name GuidePicture
extends Control
## A How to play page's in-game picture with numbered marks on it, and a
## key under it that says what each number is. Point at a number, a mark
## or a line of the key and that part of the picture lights up; click the
## picture to see it bigger (HowToPlayPanel opens the big view).
##
## The picture is a 16:9 screenshot of the game; the marks are rects in
## fractions of the picture (TutorialPages.picture).

signal enlarge_requested

const ASPECT := 16.0 / 9.0
const KEY_ROW_H := 24.0
const KEY_GAP := 10.0

var texture: Texture2D
## Each: {rect: Rect2 in fractions of the picture, label: String}.
var marks: Array[Dictionary] = []
## The big view: larger badges and type, the key in two columns.
var big: bool = false
## The mark that is lit up (-1 = none).
var hovered: int = -1
## Whether a click on the picture asks for the big view.
var clickable: bool = true
var _over_picture: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void:
		_over_picture = false
		_set_hovered(-1))
	resized.connect(queue_redraw)


func set_picture(p_texture: Texture2D, p_marks: Array[Dictionary]) -> void:
	texture = p_texture
	marks = p_marks
	hovered = -1
	queue_redraw()


func has_picture() -> bool:
	return texture != null


## Where the picture sits in this control: as wide as it can be while the
## key still fits under it.
func picture_rect() -> Rect2:
	var key_h := key_height(size.x)
	var w := size.x
	var h := w / ASPECT
	if h + key_h > size.y:
		h = maxf(size.y - key_h, 40.0)
		w = h * ASPECT
	return Rect2(Vector2(floorf((size.x - w) * 0.5), 0), Vector2(floorf(w), floorf(h)))


## Height of the key for [param width].
func key_height(width: float) -> float:
	if marks.is_empty():
		return 0.0
	var rows := ceili(marks.size() / float(_key_columns(width)))
	return KEY_GAP + rows * _row_h()


## Height this picture needs at [param width] (picture and key).
func height_for(width: float) -> float:
	return floorf(width / ASPECT) + key_height(width)


func _key_columns(width: float) -> int:
	return 2 if big and width >= 700.0 else 1


func _row_h() -> float:
	return KEY_ROW_H + (6.0 if big else 0.0)


func _badge_r() -> float:
	return 15.0 if big else 10.0


func _font_size() -> int:
	return 18 if big else 14


## A mark's rect on screen (in this control).
func mark_rect(i: int) -> Rect2:
	var p := picture_rect()
	var r: Rect2 = marks[i].rect
	return Rect2(p.position + r.position * p.size, r.size * p.size)


## Where mark [param i]'s numbered badge sits: on its top-left corner,
## kept inside the picture; if an earlier badge is already there, on
## another corner of the mark instead.
func badge_center(i: int) -> Vector2:
	return _badge_centers()[i]


func _badge_centers() -> Array[Vector2]:
	var p := picture_rect()
	var b := _badge_r() + 2.0
	var out: Array[Vector2] = []
	for i in marks.size():
		var r := mark_rect(i)
		var spots: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]
		var pick := Vector2.ZERO
		for k in spots.size():
			var c := Vector2(clampf(spots[k].x, p.position.x + b, p.end.x - b), clampf(spots[k].y, p.position.y + b, p.end.y - b))
			if k == 0:
				pick = c
			var free := true
			for other in out:
				if other.distance_to(c) < b * 2.0:
					free = false
					break
			if free:
				pick = c
				break
		out.append(pick)
	return out


## The rect of line [param i] of the key.
func key_row_rect(i: int) -> Rect2:
	var p := picture_rect()
	var cols := _key_columns(size.x)
	var col_w := p.size.x / cols
	var row := i / cols
	var col := i % cols
	return Rect2(p.position.x + col * col_w, p.end.y + KEY_GAP + row * _row_h(), col_w, _row_h())


func _draw() -> void:
	if texture == null:
		return
	var p := picture_rect()
	draw_rect(p.grow(3), UIStyle.INK)
	draw_texture_rect(texture, p, false)
	if hovered >= 0 and hovered < marks.size():
		# Dim all but the lit-up mark.
		var f := mark_rect(hovered).intersection(p)
		var dim := Color(0.04, 0.025, 0.02, 0.55)
		draw_rect(Rect2(p.position.x, p.position.y, p.size.x, f.position.y - p.position.y), dim)
		draw_rect(Rect2(p.position.x, f.end.y, p.size.x, p.end.y - f.end.y), dim)
		draw_rect(Rect2(p.position.x, f.position.y, f.position.x - p.position.x, f.size.y), dim)
		draw_rect(Rect2(f.end.x, f.position.y, p.end.x - f.end.x, f.size.y), dim)
	for i in marks.size():
		var r := mark_rect(i).intersection(p)
		var on := i == hovered
		var line := UIStyle.GOLD if on else Color(UIStyle.GOLD, 0.75)
		draw_style_box(UIStyle.box(Color.TRANSPARENT, 5, line, 3 if on else 2), r)
	var centers := _badge_centers()
	for i in marks.size():
		_draw_badge(centers[i], i, i == hovered)
	draw_style_box(UIStyle.box(Color.TRANSPARENT, 4, UIStyle.EDGE, 2), p.grow(3))
	if clickable and _over_picture and not big:
		var hint := "Click to see it bigger"
		var fs := 13
		var tw := UIStyle.body_heavy().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var hr := Rect2(p.end.x - tw - 22, p.end.y - 28, tw + 14, 22)
		draw_style_box(UIStyle.box(Color(UIStyle.INK, 0.85), 5), hr)
		draw_string(UIStyle.body_heavy(), Vector2(hr.position.x + 7, hr.position.y + 16), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.CREAM)
	# The key.
	var fs := _font_size()
	for i in marks.size():
		var kr := key_row_rect(i)
		var on := i == hovered
		if on:
			draw_rect(kr.grow_individual(2, 0, -4, 0), Color(1, 0.9, 0.75, 0.07))
		var c := Vector2(kr.position.x + _badge_r() + 2, kr.get_center().y)
		_draw_badge(c, i, on)
		draw_string(UIStyle.body_heavy(), Vector2(c.x + _badge_r() + 10, kr.get_center().y + fs * 0.36), String(marks[i].label), HORIZONTAL_ALIGNMENT_LEFT, kr.size.x - _badge_r() * 2 - 16, fs, UIStyle.CREAM if on else UIStyle.CREAM_DIM)


func _draw_badge(c: Vector2, i: int, on: bool) -> void:
	var r := _badge_r()
	draw_circle(c, r + 2, UIStyle.INK)
	draw_circle(c, r, UIStyle.GOLD if on else UIStyle.BURNT)
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), c + Vector2(0, 1), str(i + 1), 14 if big else 12, UIStyle.INK if on else UIStyle.CREAM)


## Which mark the point [param at] is over: a key line, a badge, then the
## smallest mark rect under it (-1 = none).
func mark_at(at: Vector2) -> int:
	for i in marks.size():
		if key_row_rect(i).has_point(at) or at.distance_to(badge_center(i)) <= _badge_r() + 3:
			return i
	var best := -1
	var best_area := INF
	for i in marks.size():
		var r := mark_rect(i)
		if r.has_point(at) and r.get_area() < best_area:
			best = i
			best_area = r.get_area()
	return best


func _set_hovered(i: int) -> void:
	if i != hovered:
		hovered = i
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if texture == null:
		return
	if event is InputEventMouseMotion:
		_over_picture = picture_rect().has_point(event.position)
		_set_hovered(mark_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if clickable and picture_rect().has_point(event.position):
			accept_event()
			enlarge_requested.emit()
