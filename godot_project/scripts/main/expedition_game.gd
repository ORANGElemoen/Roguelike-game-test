class_name ExpeditionGame
extends Node
## The game flow (main scene): base camp → choose a route point on the
## mountain map → climb its section in the climbing view (or rest at a camp
## or cache) → back to the map, until the summit or a fall.
##
## Grip and Stamina carry between sections; Momentum and the multiplier
## reset each section (ExpeditionState). A fall ends the expedition; Enter or
## N then starts a new one on a new mountain.
##
## Command line (after --):
##   --seed=N             play the mountain with seed N (default: random)
##   --smoke-expedition   play a whole expedition fast with no input and
##                        exit 0 when it ends (summit or fall), 1 on a hang
##   --capture-map=DIR    save map screenshots (needs a display)
##   --smoke / --capture=DIR   the climbing view's own checks: these open
##                        The Broken Ridge on its own, as before the map

const CLIMBING_SCENE := "res://scenes/climbing/climbing_encounter.tscn"

@export var config: ExpeditionConfig

var expedition: ExpeditionState
var map_screen: MapScreen
var encounter: Node = null
var _smoke: bool = false
var _seed: int = -1


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--smoke" or a.begins_with("--capture="):
			# The climbing view's own checks run on The Broken Ridge alone.
			get_tree().change_scene_to_file.call_deferred(CLIMBING_SCENE)
			return
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	_smoke = "--smoke-expedition" in args
	if config == null:
		config = load("res://resources/expedition/expedition_config.tres")
	map_screen = MapScreen.new()
	map_screen.node_confirmed.connect(_on_node_confirmed)
	map_screen.new_expedition_requested.connect(func() -> void: new_expedition())
	add_child(map_screen)
	new_expedition(_seed)
	for a in args:
		if a.begins_with("--capture-map="):
			var cap: Node = load("res://scripts/debug/map_capture.gd").new()
			cap.set("out_dir", a.trim_prefix("--capture-map="))
			add_child(cap)
	if _smoke:
		get_tree().create_timer(300.0).timeout.connect(func() -> void:
			printerr("SMOKE FAIL: expedition did not finish in time")
			get_tree().quit(1))
		_autoplay.call_deferred()


func new_expedition(seed: int = -1) -> void:
	if seed < 0:
		seed = randi() % 1000000
	expedition = ExpeditionState.create(config, seed, ExpeditionAutopilot.default_passives(), ExpeditionAutopilot.default_actives())
	map_screen.setup(expedition)
	if not _smoke:
		map_screen.toast("A new mountain (seed %d). Choose your first route." % seed, UIStyle.SANDSTONE_LIGHT, 2.4)


func _on_node_confirmed(id: int) -> void:
	if encounter != null:
		return
	var node := expedition.enter(id)
	if node == null:
		return
	map_screen.accepting_input = false
	var trail := expedition.last_trail_stamina
	if node.is_climb():
		map_screen.refresh()
		if trail > 0 and not _smoke:
			map_screen.toast("+%d Stamina on the walk to %s" % [trail, node.title()], UIStyle.COOL, 1.0)
			await get_tree().create_timer(1.0).timeout
		await _climb(node)
	else:
		var gain := expedition.use_camp(node)
		map_screen.refresh()
		var text := "%s: +%d Grip, +%d Stamina" % [node.kind_name(), int(gain.grip), int(gain.stamina) + trail]
		map_screen.toast(text, UIStyle.COOL)
		map_screen.view.focus_on_current()
	map_screen.accepting_input = true


## Swaps the map for the climbing view, waits for the section to end and
## feeds the result back into the expedition.
func _climb(node: MapNode) -> void:
	var act_def := config.acts[node.act]
	var enc: Node = load(CLIMBING_SCENE).instantiate()
	enc.route = node.route
	enc.cards = expedition.passive_cards  # same array: reordering carries over
	enc.active_cards = expedition.active_cards
	enc.expedition_mode = true
	enc.start_state = expedition.make_run_state()
	enc.act = act_def
	enc.act_text = "%s · %s" % [expedition.act_label(node.act), act_def.display_name]
	enc.section_text = expedition.section_label(node)
	enc.auto_play = _smoke
	remove_child(map_screen)
	encounter = enc
	add_child(enc)
	var out: Array = await enc.finished
	var result: EncounterResult = out[0]
	var state: RunState = out[1]
	expedition.finish_section(node, result, state)
	await reward_step(node, result)
	encounter = null
	enc.queue_free()
	add_child(map_screen)
	map_screen.refresh(false)
	map_screen.view.focus_on_current(false)
	if result.completed and not expedition.last_act_camp.is_empty():
		var next_act := config.acts[node.act + 1]
		map_screen.toast("Camp above %s: +%d Grip, Stamina refilled. %s: %s" % [node.title(), int(expedition.last_act_camp.grip), expedition.act_label(node.act + 1), next_act.display_name], UIStyle.GOLD, 3.0)


## REWARD HOOK: runs after a section ends, before the map comes back.
## The card reward work (pick one of three cards or take Supplies,
## decision 31) plugs in here: show the reward screen, add the chosen card
## to expedition.passive_cards / active_cards, then return. Only completed
## sections earn rewards; [param result].score_gained says how well it went
## (decision 17: score decides reward quality).
func reward_step(node: MapNode, result: EncounterResult) -> void:
	if not result.completed or expedition.status != ExpeditionState.Status.CLIMBING:
		return
	await get_tree().process_frame


# ---- Expedition smoke run ------------------------------------------------------------------

## Plays the whole expedition through the real screens: the map picks like
## the balance autopilot, sections play at 20x with Calculated Risk at
## hazards (the safer route when it can't be afforded).
func _autoplay() -> void:
	var guard := 0
	while expedition.status == ExpeditionState.Status.CLIMBING and guard < 100:
		guard += 1
		await get_tree().process_frame
		var options := expedition.reachable()
		var pick := ExpeditionAutopilot._choose(expedition, options)
		var n := expedition.map.node(pick.id)
		print("%s %s: %s (%s)" % [expedition.act_label(n.act), expedition.section_label(n), n.title(), n.kind_name()])
		await _on_node_confirmed(pick.id)
		print("  grip %d stamina %d score %d" % [expedition.grip, expedition.stamina, expedition.score])
	var won := expedition.status == ExpeditionState.Status.WON
	print("EXPEDITION %s: %s Score %d, %d sections." % ["WON" if won else "OVER", expedition.end_reason, expedition.score, expedition.sections_climbed])
	print("SMOKE OK")
	get_tree().quit(0)
