extends Node
## Before and after pictures for the polish upgrades Orange picked on
## 23 Dec 2026 (documentation/POLISH_UPGRADES.md): a climb in Act I and
## Act III (hints, hand, Jeff, floating words, the miss warning), the
## reward, the trader, Settings and June's pages. Development tool only:
##
##   xvfb-run -a godot --path godot_project --rendering-driver opengl3 \
##       --resolution 1280x720 -- --seed=7 --capture-upgrades=/tmp/up
##
## Uses the running GameShell's own panels; nothing is saved to the
## player's profile.

var out_dir: String = "user://previews/upgrades"

@onready var game: ExpeditionGame = get_parent()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var ms := game.map_screen
	await _wait(1.6)
	# Act I climb, low on Grip so a missed target would end the run.
	game.expedition.grip = 12
	var first := _first_reachable(MapNode.Kind.CLIMB)
	ms._on_click(first.id)
	ms._confirm_selected()
	await _climb("a_act1")
	await _wait(0.8)
	game.expedition.grip = 90
	await _trader()
	# Act III climb.
	_jump_to_act(2)
	await _wait(1.0)
	var n := _first_reachable(MapNode.Kind.CLIMB)
	ms._on_click(n.id)
	ms._confirm_selected()
	await _climb("c_act3")
	await _wait(0.6)
	await _shell_panels()
	get_tree().quit(0)


func _climb(prefix: String) -> void:
	await _until(func() -> bool: return game.encounter != null and game.encounter.is_inside_tree())
	var enc: Node = game.encounter
	var enc_id := enc.get_instance_id()
	var still_here := func() -> bool: return game.encounter != null and game.encounter.get_instance_id() == enc_id
	var hud: ExpeditionHUD = enc.hud
	await _until(func() -> bool: return hud.window_open())
	await _wait(1.2)
	await _shot(prefix + "_1_window")
	# The low-Grip setup was only for the warning picture: climb on safely.
	var st: Object = enc.runner.get("state")
	if st != null and int(st.get("grip")) < 40:
		st.set("grip", 90)
	enc.handle_key(KEY_ENTER)
	# Just after a move lands: floating words and Jeff's line.
	await _until(func() -> bool: return enc.runner.resolutions.size() >= 2)
	await enc.beat_presented
	await _wait(0.25)
	await _shot(prefix + "_2_after_move")
	enc.presenter.playback_speed = 8.0
	var reward_shot := true
	while still_here.call():
		await _wait(0.1)
		if not still_here.call():
			break
		if game.reward_screen.is_open():
			await _wait(0.8)
			if reward_shot:
				await _shot(prefix + "_3_reward")
				reward_shot = false
			game.reward_screen.debug_select(0)
			game.reward_screen._confirm_selected()
			await _until(func() -> bool: return not still_here.call())
			break
		if hud.window_open():
			enc.handle_key(KEY_ENTER)
		elif enc.is_section_over() and not enc.overlay_open():
			await _wait(0.6)
			enc.handle_key(KEY_ENTER)
			await _until(func() -> bool: return game.reward_screen.is_open() or not still_here.call())
		if game.expedition.status != ExpeditionState.Status.CLIMBING:
			break


func _trader() -> void:
	var e := game.expedition
	var trader: MapNode = null
	for n in e.map.nodes:
		if n.kind == MapNode.Kind.SHOP and not n.prev.is_empty():
			trader = n
			break
	if trader == null:
		return
	e.current_id = trader.prev[0]
	e.deck.add_supplies(130)
	game.map_screen.refresh(false)
	game.map_screen._on_click(trader.id)
	game.map_screen._confirm_selected()
	await _until(func() -> bool: return game.trader_screen.is_open())
	await _wait(0.9)
	await _shot("b_trader_1_stall")
	game.trader_screen.debug_select(2)
	await _wait(0.5)
	await _shot("b_trader_2_card_selected")
	game.trader_screen.close()
	await _wait(0.4)


## Settings and June's pages, from the GameShell around the game.
func _shell_panels() -> void:
	var shell := _find_by_class(get_tree().root, "GameShell")
	if shell == null:
		return
	var settings: Node = shell.get("settings")
	if settings != null:
		settings.call("open")
		await _wait(0.8)
		await _shot("d_settings")
		settings.call("close")
		await _wait(0.4)
	var book: Node = shell.get("register_book")
	var profile: Object = shell.get("profile")
	if book != null and profile != null:
		book.call("open_for", profile)
		await _wait(0.8)
		await _shot("e_junes_pages")
		book.call("close")


func _find_by_class(n: Node, cls: String) -> Node:
	var s: Script = n.get_script()
	if s != null and String(s.get_global_name()) == cls:
		return n
	for c in n.get_children():
		var f := _find_by_class(c, cls)
		if f != null:
			return f
	return null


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


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(cond: Callable, timeout: float = 25.0) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
