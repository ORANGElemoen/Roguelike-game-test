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
## The picked point. A new pick pops its badge and sends a ripple out.
var selected_id: int = -2:
	set(v):
		if v != selected_id and v >= 0:
			_pops[v] = 0.0
		selected_id = v
var hovered_id: int = -2:
	set(v):
		if v != hovered_id and v >= 0:
			_glints[v] = 0.0
		hovered_id = v
var _time: float = 0.0
## Map and event screen feel pass (27 Dec 2026): every badge leans in under
## the pointer (0..1 per point, eased), a pick pops it, a go sends a burst
## out, and a point out of reach shakes its head.
var _hover_t := {}
## Seconds since a point was picked (the pop and ripple), since the pointer
## came onto it (a glint running round its rim), since it was refused (the
## shake) and since it was chosen (the burst).
var _pops := {}
var _glints := {}
var _shakes := {}
var _bursts := {}
const POP_TIME := 0.38
const GLINT_TIME := 0.5
const SHAKE_TIME := 0.36
const BURST_TIME := 0.7
const HOVER_GROW := 0.18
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
	for id in _hover_t.keys():
		var to := 1.0 if id == hovered_id else 0.0
		_hover_t[id] = move_toward(float(_hover_t[id]), to, delta / UIFeel.HOVER_TIME)
		if to == 0.0 and float(_hover_t[id]) <= 0.0:
			_hover_t.erase(id)
	if hovered_id >= 0 and not _hover_t.has(hovered_id):
		_hover_t[hovered_id] = move_toward(0.0, 1.0, delta / UIFeel.HOVER_TIME)
	_age(_pops, delta, POP_TIME)
	_age(_glints, delta, GLINT_TIME)
	_age(_shakes, delta, SHAKE_TIME)
	_age(_bursts, delta, BURST_TIME)
	queue_redraw()


static func _age(d: Dictionary, delta: float, life: float) -> void:
	for id in d.keys():
		d[id] = float(d[id]) + delta
		if float(d[id]) >= life:
			d.erase(id)


## Shakes point [param id]'s badge: it's out of reach.
func deny(id: int) -> void:
	if id >= 0:
		_shakes[id] = 0.0


## The point you're going to: a ring of light bursts out of it and sparks fly.
func burst(id: int) -> void:
	if id >= -1:
		_bursts[id] = 0.0
		_pops[id] = 0.0


## How far point [param id] leans in under the pointer, eased (0..1).
func hover_amount(id: int) -> float:
	var t := float(_hover_t.get(id, 0.0))
	return t * t * (3.0 - 2.0 * t)


## The pop's extra size for [param id]: a quick swell that settles.
func pop_amount(id: int) -> float:
	if not _pops.has(id):
		return 0.0
	var p := clampf(float(_pops[id]) / POP_TIME, 0.0, 1.0)
	return sin(p * PI) * (1.0 - p * 0.5) * 0.45


## The shake's sideways offset for [param id] in pixels.
func shake_offset(id: int) -> float:
	if not _shakes.has(id):
		return 0.0
	var t := float(_shakes[id])
	return sin(t * 48.0) * 7.0 * (1.0 - t / SHAKE_TIME)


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
		var p := view.screen_pos(n.id) + Vector2(shake_offset(n.id), 0)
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
		var h := hover_amount(n.id) if (reach or n.id == hovered_id) else 0.0
		r *= 1.0 + HOVER_GROW * h * (1.0 if reach else 0.4) + pop_amount(n.id)
		if not reach and not is_visited and cur_row >= 0 and map.global_row(n) <= cur_row:
			alpha = 0.35  # behind you: no longer reachable
		_badge(p, n.kind, r, col, alpha, is_current, reach, is_visited, n.id == selected_id, n.id == hovered_id, h)
		_ripple(n.id, p, r)
		_glint(n.id, p, r, alpha)
		var label_a := maxf(h, 1.0 if (n.id == selected_id or n.kind == MapNode.Kind.CRUX) else 0.0)
		if label_a > 0.01:
			var text := n.title().to_upper() if n.is_climb() else n.kind_name().to_upper()
			# The name rises into place as the badge leans in.
			_label(p + Vector2(0, r + 13 + 6.0 * (1.0 - label_a)), text, UIStyle.CREAM if reach else UIStyle.CREAM_DIM, 12 if not reach else 13, alpha * label_a)
	if _bursts.has(-1):
		_burst_at(-1, bp, 15.0)


func _badge(p: Vector2, kind: int, r: float, col: Color, alpha: float, current: bool, reach: bool, visited := false, selected := false, hover := false, lean := 0.0) -> void:
	var a := alpha
	if reach:
		var pulse := 0.5 + 0.5 * sin(_time * 3.2)
		draw_circle(p, r + 7 + 3 * pulse + 3.0 * lean, Color(UIStyle.GOLD, 0.18 + 0.12 * pulse + 0.14 * lean))
	# The shadow drops further as the badge lifts towards you.
	draw_circle(p + Vector2(0, 2.5 + 2.5 * lean), r + 3, Color(0, 0, 0, (0.45 + 0.1 * lean) * a))
	draw_circle(p, r + 2.5, Color(UIStyle.INK, a))
	var fill := col.darkened(0.25) if (reach or current or selected) else UIStyle.CHARCOAL_2
	if visited and not current:
		fill = UIStyle.BURNT_DEEP
	draw_circle(p, r, Color(fill.lightened(0.14 * lean), a))
	# A gloss on the top of the badge, like the plaques' top half.
	draw_arc(p, r * 0.62, PI * 1.15, PI * 1.85, 16, Color(1, 1, 1, (0.1 + 0.12 * lean) * a), r * 0.45, true)
	draw_arc(p, r - 1.0, 0, TAU, 32, Color(col.lightened(0.2) if not visited else UIStyle.BURNT, a), 2.0, true)
	var icon_col := UIStyle.CREAM if (reach or visited or current) else col.lightened(0.15)
	MapIcon.paint(self, kind, p, r * 1.25, Color(icon_col, a))
	if selected or hover or lean > 0.01:
		var ring := 1.0 if selected else maxf(lean, 0.6 if hover else 0.0)
		draw_arc(p, r + 5, 0, TAU, 40, Color(UIStyle.GOLD, a * ring), 2.5 if selected else 1.5 + lean, true)
	if current:
		draw_arc(p, r + 6, 0, TAU, 40, Color(UIStyle.BURNT, a), 3.0, true)
	if visited and not current:
		# Small tick: climbed.
		var c := p + Vector2(r * 0.75, -r * 0.75)
		draw_circle(c, 6, UIStyle.INK)
		draw_circle(c, 5, UIStyle.GOOD)
		draw_polyline(PackedVector2Array([c + Vector2(-2.5, 0), c + Vector2(-0.5, 2), c + Vector2(2.8, -2)]), UIStyle.INK, 1.6, true)


## The ripple a pick sends out: a gold ring growing and fading.
func _ripple(id: int, p: Vector2, r: float) -> void:
	if not _pops.has(id):
		return
	var k := clampf(float(_pops[id]) / POP_TIME, 0.0, 1.0)
	draw_arc(p, r + 6.0 + 22.0 * k, 0, TAU, 48, Color(UIStyle.GOLD, 0.7 * (1.0 - k)), 3.0 * (1.0 - k) + 0.5, true)
	if _bursts.has(id):
		_burst_at(id, p, r)


## The burst when you set off for a point: a bright ring and eight sparks.
func _burst_at(id: int, p: Vector2, r: float) -> void:
	var k := clampf(float(_bursts[id]) / BURST_TIME, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	draw_circle(p, r + 4.0, Color(1, 0.95, 0.8, 0.5 * (1.0 - k) * (1.0 - k)))
	draw_arc(p, r + 8.0 + 46.0 * e, 0, TAU, 56, Color(UIStyle.GOLD.lightened(0.2), 0.85 * (1.0 - k)), 4.0 * (1.0 - k) + 0.5, true)
	for i in 8:
		var ang := TAU * float(i) / 8.0 + 0.3
		var d := Vector2(cos(ang), sin(ang))
		var a0 := p + d * (r + 6.0 + 30.0 * e)
		var a1 := p + d * (r + 14.0 + 44.0 * e)
		draw_line(a0, a1, Color(UIStyle.GOLD, 0.9 * (1.0 - k)), 2.5 * (1.0 - k) + 0.5, true)


## A glint running round the rim when the pointer comes onto a badge.
func _glint(id: int, p: Vector2, r: float, alpha: float) -> void:
	if not _glints.has(id):
		return
	var k := clampf(float(_glints[id]) / GLINT_TIME, 0.0, 1.0)
	var start := -PI * 0.9 + k * PI * 1.3
	draw_arc(p, r - 1.0, start, start + 0.8, 12, Color(1, 1, 1, 0.75 * sin(k * PI) * alpha), 2.5, true)


func _label(p: Vector2, text: String, col: Color, size: int, alpha := 1.0) -> void:
	var f := UIStyle.body_heavy()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(p.x - w * 0.5, p.y + size * 0.35)
	draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.08, 0.05, 0.04, 0.9 * alpha))
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, alpha))
