extends Node
## Renders preview screenshots of the route map and generated climbs.
## Development tool only; the game loads it only when asked:
##
##   godot --path godot_project --resolution 1280x720 -- --seed=7 --capture-map=/tmp/map
##   (on a headless machine: xvfb-run -a ... --rendering-driver opengl3)
##
## It jumps the expedition between acts to show each one; a real
## expedition only gets there by climbing.

var out_dir: String = "user://previews/map"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var ms := game.map_screen
	await _wait(1.6)
	await _shot("01_map_base_camp")
	var first := _first_reachable(MapNode.Kind.CLIMB)
	ms._on_hover(first.id)
	ms.markers.hovered_id = first.id
	await _wait(0.4)
	await _shot("02_map_hover_route")
	ms._on_hover(-2)
	ms.markers.hovered_id = -2
	ms._on_click(first.id)
	await _wait(0.4)
	await _shot("03_map_route_selected")
	ms._confirm_selected()
	await _climb_and_capture("04_climb_act1", true)
	await _wait(1.0)
	await _shot("05_map_after_first_climb")
	var camp := _any_node(MapNode.Kind.REST_CAMP, 0)
	ms._on_hover(camp.id)
	ms.markers.hovered_id = camp.id
	await _wait(0.4)
	await _shot("06_map_rest_camp_info")
	ms._on_hover(-2)
	ms.markers.hovered_id = -2
	ms.handle_key(KEY_D)
	await _wait(0.6)
	await _shot("06b_map_deck_editor")
	game.deck_editor.close()
	await _wait(0.3)
	await _capture_trader()

	for act in [1, 2]:
		_jump_to_act(act)
		await _wait(1.2)
		var crux := game.expedition.map.node(game.expedition.map.crux_ids[act])
		await _shot("%02d_map_act%d" % [5 + act * 2, act + 1])
		var n := _first_reachable(MapNode.Kind.CLIMB)
		ms._on_click(n.id)
		ms._confirm_selected()
		await _climb_and_capture("%02d_climb_act%d" % [6 + act * 2, act + 1], false)
	_jump_to_act(2)
	var summit := game.expedition.map.summit()
	ms._on_hover(summit.id)
	ms.markers.hovered_id = summit.id
	ms.view.set_focus(ms.view.node_world(summit.id).y - 2.0, false)
	await _wait(0.8)
	await _shot("11_map_summit")
	game.expedition.status = ExpeditionState.Status.WON
	game.expedition.score = 48210
	game.expedition.sections_climbed = 15
	game.expedition.current_id = summit.id
	game.expedition.end_reason = "You reached the summit."
	ms.refresh(false)
	await _wait(0.6)
	await _shot("12_summit_reached")
	get_tree().quit(0)


## A trader (see "Traders" in DESIGN_DECISIONS.md): the map panel, the stall, a pick.
func _capture_trader() -> void:
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and n.act == 0 and not n.prev.is_empty():
			trader = n
			break
	if trader == null:
		return
	var back := e.current_id
	e.current_id = trader.prev[0]
	e.deck.add_supplies(130)
	var ms := game.map_screen
	ms.refresh(false)
	ms.view.focus_on_current(false)
	ms._on_hover(trader.id)
	ms.markers.hovered_id = trader.id
	await _wait(0.6)
	await _shot("06c_map_trader_info")
	ms._on_hover(-2)
	ms.markers.hovered_id = -2
	ms._on_click(trader.id)
	ms._confirm_selected()
	await _until(func() -> bool: return game.trader_screen.is_open())
	await _wait(0.8)
	await _shot("06d_trader_stall")
	game.trader_screen.debug_select(0)
	await _wait(0.4)
	await _shot("06e_trader_card_selected")
	game.trader_screen.close()
	await _wait(0.4)
	e.current_id = back


## Climbs the section that was just confirmed: a shot at the first
## decision window, one mid-climb, then plays it out and returns to the map.
func _climb_and_capture(prefix: String, mid: bool) -> void:
	await _until(func() -> bool: return game.encounter != null and game.encounter.is_inside_tree())
	var enc: Node = game.encounter
	var enc_id := enc.get_instance_id()
	var still_here := func() -> bool: return game.encounter != null and game.encounter.get_instance_id() == enc_id
	var hud: ExpeditionHUD = enc.hud
	var reward_shot := mid
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.0)
	await _shot(prefix + "_window")
	enc.handle_key(KEY_ENTER)
	if mid:
		await _until(func() -> bool: return enc.runner.resolutions.size() >= 2)
		await enc.beat_presented
		await _wait(0.3)
		await _shot(prefix + "_climbing")
	enc.presenter.playback_speed = 8.0
	while still_here.call():
		await _wait(0.1)
		if not still_here.call():
			break
		if game.reward_screen.is_open():
			await _wait(0.6)
			if reward_shot:
				await _shot(prefix + "_reward")
				game.reward_screen.debug_select(0)
				await _wait(0.4)
				await _shot(prefix + "_reward_selected")
				reward_shot = false
			game.reward_screen.debug_select(0)
			game.reward_screen._confirm_selected()
			await _until(func() -> bool: return not still_here.call())
			break
		if hud.window_open():
			enc.handle_key(KEY_ENTER)
		elif enc.is_section_over() and not enc.overlay_open():
			await _wait(0.6)
			if not mid:
				await _shot(prefix + "_result")
				mid = true
			enc.handle_key(KEY_ENTER)
			await _until(func() -> bool: return game.reward_screen.is_open() or not still_here.call())


func _jump_to_act(act: int) -> void:
	var e := game.expedition
	e.current_id = e.map.crux_ids[act - 1]
	if not e.visited.has(e.current_id):
		e.visited.append(e.current_id)
	e.status = ExpeditionState.Status.CLIMBING
	e.grip = 82
	e.stamina = 90
	game.map_screen.refresh(false)
	game.map_screen.view.focus_on_current(false)


func _first_reachable(kind: MapNode.Kind) -> MapNode:
	var reach := game.expedition.reachable()
	for n in reach:
		if n.kind == kind and not n.is_set_piece:
			return n
	return reach[0]


func _any_node(kind: MapNode.Kind, act: int) -> MapNode:
	for n in game.expedition.map.nodes:
		if n.kind == kind and n.act == act:
			return n
	return game.expedition.map.nodes[0]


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
