class_name MapMarkerLayer
extends Control
## Route point badges drawn over the 3D mountain at the positions
## MountainView projects. Handles hover and clicks:
## hover any point to inspect it; click a point you can reach to select it,
## click it again (or press Enter) to go.

signal hovered(id: int)
signal clicked(id: int)

var view: MountainView
var expedition: ExpeditionState
var selected_id: int = -2
var hovered_id: int = -2
var _time: float = 0.0
var _reachable := {}
## Panels drawn over the map. The mouse over one of them points at the
## panel, not at a route point hidden underneath it.
var blockers: Array[Control] = []

const PICK_R := 22.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS


func setup(p_view: MountainView, p_expedition: ExpeditionState) -> void:
	view = p_view
	expedition = p_expedition
	refresh()


func refresh() -> void:
	_reachable.clear()
	for n in expedition.reachable():
		_reachable[n.id] = true
	queue_redraw()


func is_reachable(id: int) -> bool:
	return _reachable.has(id)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if view == null:
		return
	if event is InputEventMouseMotion:
		var id := pick(event.position)
		if id != hovered_id:
			hovered_id = id
			hovered.emit(id)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_reachable(id) else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := pick(event.position)
		if id >= 0:
			clicked.emit(id)
			accept_event()


## The route point under [param pos] (-2 = none). Reachable points win.
func pick(pos: Vector2) -> int:
	if is_blocked(pos):
		return -2
	var best := -2
	var best_d := PICK_R
	for n in expedition.map.nodes:
		var p := view.screen_pos(n.id)
		var d := p.distance_to(pos) - (6.0 if is_reachable(n.id) else 0.0)
		if d < best_d:
			best_d = d
			best = n.id
	return best


## True when [param pos] (local) is over one of the [member blockers].
func is_blocked(pos: Vector2) -> bool:
	var global := get_global_transform() * pos
	for c in blockers:
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(global):
			return true
	return false


func _draw() -> void:
	if view == null:
		return
	var map := expedition.map
	var visited := {}
	for id in expedition.visited:
		visited[id] = true
	var cur_row := -1
	if expedition.current() != null:
		cur_row = map.global_row(expedition.current())
	# Base camp.
	var bp := view.screen_pos(-1)
	_badge(bp, MapIcon.BASE, 15.0, UIStyle.BURNT, 1.0, expedition.current_id == -1, false)
	if expedition.current_id == -1:
		_label(bp + Vector2(0, 26), "BASE CAMP", UIStyle.CREAM, 13)
	var order: Array[MapNode] = map.nodes.duplicate()
	order.sort_custom(func(a: MapNode, b: MapNode) -> bool: return map.global_row(a) > map.global_row(b))
	var size_rect := Rect2(Vector2(-40, -40), size + Vector2(80, 80))
	for n in order:
		var p := view.screen_pos(n.id)
		if not size_rect.has_point(p):
			continue
		var reach := is_reachable(n.id)
		var is_visited := visited.has(n.id)
		var is_current := n.id == expedition.current_id
		var col := MapIcon.colour(n.kind)
		var r := 12.0
		var alpha := 1.0
		if n.kind == MapNode.Kind.CRUX:
			r = 17.0
		if reach:
			r += 5.0
		if n.id == selected_id:
			r += 3.0
		if not reach and not is_visited and cur_row >= 0 and map.global_row(n) <= cur_row:
			alpha = 0.35  # behind you: no longer reachable
		_badge(p, n.kind, r, col, alpha, is_current, reach, is_visited, n.id == selected_id, n.id == hovered_id)
		if n.id == hovered_id or n.id == selected_id or n.kind == MapNode.Kind.CRUX:
			var text := n.title().to_upper() if n.is_climb() else n.kind_name().to_upper()
			_label(p + Vector2(0, r + 13), text, UIStyle.CREAM if reach else UIStyle.CREAM_DIM, 12 if not reach else 13, alpha)


func _badge(p: Vector2, kind: int, r: float, col: Color, alpha: float, current: bool, reach: bool, visited := false, selected := false, hover := false) -> void:
	var a := alpha
	if reach:
		var pulse := 0.5 + 0.5 * sin(_time * 3.2)
		draw_circle(p, r + 7 + 3 * pulse, Color(UIStyle.GOLD, 0.18 + 0.12 * pulse))
	draw_circle(p + Vector2(0, 2.5), r + 3, Color(0, 0, 0, 0.45 * a))
	draw_circle(p, r + 2.5, Color(UIStyle.INK, a))
	var fill := col.darkened(0.25) if (reach or current or selected) else UIStyle.CHARCOAL_2
	if visited and not current:
		fill = UIStyle.BURNT_DEEP
	draw_circle(p, r, Color(fill, a))
	draw_arc(p, r - 1.0, 0, TAU, 32, Color(col.lightened(0.2) if not visited else UIStyle.BURNT, a), 2.0, true)
	var icon_col := UIStyle.CREAM if (reach or visited or current) else col.lightened(0.15)
	MapIcon.paint(self, kind, p, r * 1.25, Color(icon_col, a))
	if selected or hover:
		draw_arc(p, r + 5, 0, TAU, 40, Color(UIStyle.GOLD, a), 2.5 if selected else 1.5, true)
	if current:
		draw_arc(p, r + 6, 0, TAU, 40, Color(UIStyle.BURNT, a), 3.0, true)
	if visited and not current:
		# Small tick: climbed.
		var c := p + Vector2(r * 0.75, -r * 0.75)
		draw_circle(c, 6, UIStyle.INK)
		draw_circle(c, 5, UIStyle.GOOD)
		draw_polyline(PackedVector2Array([c + Vector2(-2.5, 0), c + Vector2(-0.5, 2), c + Vector2(2.8, -2)]), UIStyle.INK, 1.6, true)


func _label(p: Vector2, text: String, col: Color, size: int, alpha := 1.0) -> void:
	var f := UIStyle.body_heavy()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(p.x - w * 0.5, p.y + size * 0.35)
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.08, 0.05, 0.04, 0.9 * alpha))
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, alpha))
