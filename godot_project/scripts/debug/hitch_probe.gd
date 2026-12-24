extends Node
## Frame-time probe for the first seconds of a climb (polish fixes, 24 Dec
## 2026). Development tool only:
##
##   godot --headless -- --seed=5 --probe-hitch
##   xvfb-run -a godot --rendering-driver opengl3 -- --seed=5 --probe-hitch
##
## Opens the first climb on the map, climbs on from its first pause with
## Enter, and prints every frame slower than SLOW_MS from the moment the
## climb is added, split into: the nodes' process, what runs after it
## (tweens, deletions), and drawing.

const SLOW_MS := 30.0
const WATCH_SECONDS := 7.0

@onready var game: ExpeditionGame = get_parent()
var _t0 := 0
var _watching := false
var _frames := 0
var _slow: Array = []
var _start := 0   # first node process this frame
var _late := 0    # last node process this frame
var _pre := 0     # frame_pre_draw
var _post := 0    # frame_post_draw
var _prev_start := 0
var _tail: Node


class Tail extends Node:
	var probe
	func _process(_d: float) -> void:
		probe._late = Time.get_ticks_usec()


func _ready() -> void:
	process_priority = -1000
	_tail = Tail.new()
	_tail.probe = self
	_tail.process_priority = 1000
	add_child(_tail)
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _post = Time.get_ticks_usec())
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	var first: MapNode = game.expedition.reachable()[0]
	game.map_screen._on_click(first.id)
	game.map_screen._confirm_selected()
	while game.encounter == null:
		await get_tree().process_frame
	_t0 = Time.get_ticks_usec()
	_prev_start = _t0
	_watching = true
	var entered := false
	while (Time.get_ticks_usec() - _t0) / 1e6 < WATCH_SECONDS:
		await get_tree().process_frame
		var enc = game.encounter
		if enc != null and enc.is_inside_tree() and enc.hud.window_open() and not entered and (Time.get_ticks_usec() - _t0) / 1e6 > 2.5:
			entered = true
			print("  [%.2fs] Enter: climb on" % ((Time.get_ticks_usec() - _t0) / 1e6))
			enc.handle_key(KEY_ENTER)
	_watching = false
	_slow.sort()
	print("HITCH frames=%d slow=%d worst=%.0f ms" % [_frames, _slow.size(), _slow.back() if not _slow.is_empty() else 0.0])
	get_tree().quit(0)


func _process(_d: float) -> void:
	if not _watching:
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _prev_start) / 1000.0
	_frames += 1
	if ms > SLOW_MS:
		# Last frame: [_prev_start, _late] nodes, [_late, _pre] after them,
		# [_pre, _post] drawing, [_post, now] until this frame's nodes.
		var enc = game.encounter
		var what := "loading" if game.loading.visible else ""
		if enc != null and enc.is_inside_tree() and enc.hud.window_open():
			what += " pause"
		_slow.append(ms)
		print("  [%.2fs] frame %d took %.0f ms %s: nodes %.1f, after %.1f, draw %.1f, to next %.1f" % [
			(now - _t0) / 1e6, _frames, ms, what,
			(_late - _prev_start) / 1000.0, (_pre - _late) / 1000.0, (_post - _pre) / 1000.0, (now - _post) / 1000.0])
	_prev_start = now
