extends Node
## Renders preview screenshots of map events: an event point on the map,
## the event screen before and after a choice, and every event's picture.
## Development tool only; the game loads it only when asked:
##
##   godot --path godot_project --resolution 1280x720 -- --seed=7 --capture-events=/tmp/events
##   (on a headless machine: xvfb-run -a ... --rendering-driver opengl3)

var out_dir: String = "user://previews/map_events"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var ms := game.map_screen
	var e := game.expedition
	await _wait(1.6)
	var ev: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.EVENT and n.act == 0 and not n.prev.is_empty():
			ev = n
			break
	if ev == null:
		printerr("no event on this mountain")
		get_tree().quit(1)
		return
	e.current_id = ev.prev[0]
	if not e.visited.has(e.current_id):
		e.visited.append(e.current_id)
	e.grip = 74
	e.stamina = 61
	e.deck.add_supplies(40)
	ms.refresh(false)
	ms.view.focus_on_current(false)
	await _wait(1.0)
	ms._on_hover(ev.id)
	ms.markers.hovered_id = ev.id
	await _wait(0.5)
	await _shot("01_map_event_point")
	ms._on_hover(-2)
	ms.markers.hovered_id = -2
	ms._on_click(ev.id)
	await _wait(0.4)
	await _shot("02_map_event_selected")
	ms._confirm_selected()
	await _until(func() -> bool: return game.event_screen.is_open())
	await _wait(0.8)
	await _shot("03_event_story")
	var es := game.event_screen
	es.debug_select(0)
	await _wait(0.5)
	await _shot("04_event_choice_picked")
	es.debug_take(0)
	await _wait(0.6)
	await _shot("05_event_result")
	es.close()
	await _until(func() -> bool: return ms.accepting_input)
	await _wait(0.6)
	await _shot("06_map_after_event")

	# Every event's screen, in an act it belongs to.
	var k := 0
	for def in MapEventLibrary.all():
		k += 1
		var node := MapNode.new()
		node.id = 5000 + k
		node.act = def.acts[0] if not def.acts.is_empty() else 0
		node.kind = MapNode.Kind.EVENT
		node.event_id = def.id
		var visit := MapEventVisit.make(e, node, CardPool.load_all())
		es.open(e, visit, game.config.acts[node.act])
		await _wait(0.6)
		await _shot("%02d_%s" % [10 + k, def.id])
		if def.id == &"stranded_climber" or def.id == &"abandoned_camp":
			es.debug_select(0)
			await _wait(0.5)
			await _shot("%02d_%s_card" % [10 + k, def.id])
		if def.id == &"snow_bridge":
			es.debug_take(0)
			await _wait(0.5)
			await _shot("%02d_%s_result" % [10 + k, def.id])
	# A choice you can't afford yet.
	e.deck.supplies = 10
	var hut := MapNode.new()
	hut.id = 6000
	hut.act = 1
	hut.kind = MapNode.Kind.EVENT
	hut.event_id = &"mountain_hut"
	es.open(e, MapEventVisit.make(e, hut, CardPool.load_all()), game.config.acts[1])
	es.debug_select(0)
	await _wait(0.6)
	await _shot("30_needs_supplies")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 20.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
