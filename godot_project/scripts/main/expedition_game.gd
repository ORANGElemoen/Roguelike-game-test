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
##   --capture-events=DIR save map event screenshots (needs a display)
##   --smoke / --capture=DIR / --capture-deck=DIR / --capture-hand=DIR   the climbing view's own
##                        checks: these open The Broken Ridge on its own,
##                        as before the map

const CLIMBING_SCENE := "res://scenes/climbing/climbing_encounter.tscn"

## Hooks for GameShell (main menu, saves, end-of-run screen):
## a new expedition began (a fresh one or a loaded one).
signal expedition_started(expedition: ExpeditionState)
## Back on the map and taking input after a stop (a good moment to save).
signal map_ready
## A climbing section ended (before the reward).
signal section_finished(node: MapNode, result: EncounterResult)
## The expedition ended (summit or fall), back on the map.
signal expedition_ended(expedition: ExpeditionState)

@export var config: ExpeditionConfig
## Set by GameShell: the end of a run hands over to the shell's end screen
## instead of the map's own end panel.
var menu_mode: bool = false
## Set before adding to the tree to resume a saved expedition.
var start_state: ExpeditionState = null
## The grade and starting kit new expeditions start with (also N on the
## map). Set by GameShell from the run setup; 0 and the starter by default.
var run_grade: int = 0
var run_kit: StringName = Unlocks.STARTER_KIT
## A Daily Climb or a challenge route (Stage 9, SpecialRuns): N on the map
## climbs the same mountain with the same rules again. "" = a normal run.
var run_special: StringName = &""
var run_daily_date: String = ""
## The cards rewards and traders offer (GameShell holds back the cards not
## unlocked yet). Null = every card.
var card_pool: CardPool = null
## The loading screen before a climb and back to the map (GameShell passes
## its own; on its own this scene makes one).
var loading: LoadingScreen = null

var expedition: ExpeditionState
var map_screen: MapScreen
var encounter: Node = null
## True from picking a stop on the map until back on the map: the run saved
## at the stop before, so quitting now loses this climb or trader visit.
var in_section: bool = false
## The kind of stop [member in_section] is about.
var section_kind: MapNode.Kind = MapNode.Kind.CLIMB
## Reward screen and deck editor, above the map and the climbing view.
var overlay: CanvasLayer
var reward_screen: RewardScreen
var deck_editor: DeckEditor
var trader_screen: TraderScreen
var event_screen: EventScreen
var _pool: CardPool
var _reward_text: String = ""
var _smoke: bool = false
var _seed: int = -1
## Acts whose first climb has shown its loading screen (with the act's
## backdrop and intro line) this session.
var _acts_shown: Array[int] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--smoke" or a.begins_with("--capture=") or a.begins_with("--capture-deck=") or a.begins_with("--capture-hand="):
			# The climbing view's own checks run on The Broken Ridge alone.
			get_tree().change_scene_to_file.call_deferred(CLIMBING_SCENE)
			return
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	_smoke = "--smoke-expedition" in args
	if loading == null:
		loading = LoadingScreen.new()
		add_child(loading)
	if config == null:
		config = load("res://resources/expedition/expedition_config.tres")
	map_screen = MapScreen.new()
	map_screen.node_confirmed.connect(_on_node_confirmed)
	map_screen.new_expedition_requested.connect(func() -> void: new_expedition())
	map_screen.deck_requested.connect(open_deck_editor)
	add_child(map_screen)
	overlay = CanvasLayer.new()
	overlay.layer = 30
	add_child(overlay)
	reward_screen = RewardScreen.new()
	reward_screen.deck_requested.connect(open_deck_editor)
	overlay.add_child(reward_screen)
	trader_screen = TraderScreen.new()
	trader_screen.deck_requested.connect(open_deck_editor)
	overlay.add_child(trader_screen)
	event_screen = EventScreen.new()
	event_screen.deck_requested.connect(open_deck_editor)
	event_screen.chosen.connect(func(_i: int, _r: Dictionary) -> void: map_screen.top_bar.show_values(expedition, true))
	overlay.add_child(event_screen)
	deck_editor = DeckEditor.new()
	deck_editor.closed.connect(_on_deck_editor_closed)
	overlay.add_child(deck_editor)
	if start_state != null:
		use_expedition(start_state)
		start_state = null
	else:
		new_expedition(_seed)
	for a in args:
		if a.begins_with("--capture-map="):
			var cap: Node = load("res://scripts/debug/map_capture.gd").new()
			cap.set("out_dir", a.trim_prefix("--capture-map="))
			add_child(cap)
		if a.begins_with("--capture-upgrades="):
			var ucap: Node = load("res://scripts/debug/polish_upgrades_capture.gd").new()
			ucap.set("out_dir", a.trim_prefix("--capture-upgrades="))
			add_child(ucap)
		if a.begins_with("--capture-builds="):
			var bcap: Node = load("res://scripts/debug/builds_capture.gd").new()
			bcap.set("out_dir", a.trim_prefix("--capture-builds="))
			add_child(bcap)
		if a.begins_with("--capture-stage5="):
			var s5cap: Node = load("res://scripts/debug/stage5_capture.gd").new()
			s5cap.set("out_dir", a.trim_prefix("--capture-stage5="))
			add_child(s5cap)
		if a.begins_with("--capture-big-moment="):
			var bmcap: Node = load("res://scripts/debug/big_moment_capture.gd").new()
			bmcap.set("out_dir", a.trim_prefix("--capture-big-moment="))
			add_child(bmcap)
		if a.begins_with("--capture-stage4="):
			var s4cap: Node = load("res://scripts/debug/stage4_capture.gd").new()
			s4cap.set("out_dir", a.trim_prefix("--capture-stage4="))
			add_child(s4cap)
		if a.begins_with("--capture-colour="):
			var ccap: Node = load("res://scripts/debug/colour_capture.gd").new()
			ccap.set("out_dir", a.trim_prefix("--capture-colour="))
			add_child(ccap)
		if a.begins_with("--capture-crux-sharpen="):
			var cscap: Node = load("res://scripts/debug/crux_sharpen_capture.gd").new()
			cscap.set("out_dir", a.trim_prefix("--capture-crux-sharpen="))
			add_child(cscap)
		if a == "--probe-hitch":
			add_child(load("res://scripts/debug/hitch_probe.gd").new())
		if a.begins_with("--capture-events="):
			var ecap: Node = load("res://scripts/debug/event_capture.gd").new()
			ecap.set("out_dir", a.trim_prefix("--capture-events="))
			add_child(ecap)
	if _smoke:
		get_tree().create_timer(300.0).timeout.connect(func() -> void:
			printerr("SMOKE FAIL: expedition did not finish in time")
			get_tree().quit(1))
		_autoplay.call_deferred()


## The map is taken out of the tree while a climb is on screen. Quitting to
## the menu mid-climb (or from the reward) frees the game then, and the map,
## no longer a child, would stay behind: about 70 nodes and their looping
## tweens leaked on every such quit (perf playtest, 24 Dec 2026).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(map_screen) and map_screen.get_parent() == null:
		map_screen.free()


func new_expedition(seed: int = -1) -> void:
	if seed < 0:
		seed = randi() % 1000000
	if deck_editor != null and deck_editor.is_open():
		deck_editor.close()
	var e: ExpeditionState = null
	if run_special != &"":
		e = SpecialRuns.make(config, run_special, run_daily_date)
		if e != null:
			seed = e.seed
	if e == null:
		e = RunSetup.make(config, seed, run_grade, run_kit)
	use_expedition(e)
	if not _smoke:
		map_screen.toast(LoreText.NEW_MOUNTAIN % seed, UIStyle.SANDSTONE_LIGHT, 2.4)


## Plays [param e] from where it stands (a new or a loaded expedition).
func use_expedition(e: ExpeditionState) -> void:
	if deck_editor != null and deck_editor.is_open():
		deck_editor.close()
	expedition = e
	map_screen.setup(expedition)
	map_screen.view.focus_on_current(false)
	expedition_started.emit(expedition)
	if expedition.status == ExpeditionState.Status.CLIMBING:
		map_ready.emit()


func _on_node_confirmed(id: int) -> void:
	if encounter != null:
		return
	var node := expedition.enter(id)
	if node == null:
		return
	in_section = true
	section_kind = node.kind
	map_screen.accepting_input = false
	var trail := expedition.last_trail_stamina
	if node.is_climb():
		map_screen.refresh()
		if trail > 0 and not _smoke:
			map_screen.toast("+%d Stamina on the walk to %s" % [trail, node.title()], UIStyle.COOL, 0.7)
			await get_tree().create_timer(0.6, false).timeout
		await _climb(node)
	elif node.kind == MapNode.Kind.SHOP:
		map_screen.refresh()
		await visit_trader(node)
		map_screen.refresh(false)
		map_screen.view.focus_on_current()
	elif node.kind == MapNode.Kind.EVENT:
		map_screen.refresh()
		await visit_event(node)
		map_screen.refresh(false)
		map_screen.view.focus_on_current()
	else:
		var gain := expedition.use_camp(node)
		map_screen.refresh()
		var place := LoreText.CACHE_NAME if node.kind == MapNode.Kind.SUPPLY_CACHE else node.kind_name()
		var text := "%s: +%d Grip, +%d Stamina" % [place, int(gain.grip), int(gain.stamina) + trail]
		if int(gain.supplies) > 0:
			text += ", +%d Supplies" % int(gain.supplies)
		map_screen.toast(text, UIStyle.COOL)
		map_screen.view.focus_on_current()
	map_screen.accepting_input = true
	in_section = false
	if expedition.status == ExpeditionState.Status.CLIMBING:
		map_ready.emit()
	else:
		expedition_ended.emit(expedition)


## Swaps the map for the climbing view, waits for the section to end and
## feeds the result back into the expedition.
func _climb(node: MapNode) -> void:
	var act_def := config.acts[node.act]
	# The loading screen: the act's backdrop, where the climb is, and the
	# act's intro line on its first climb (always shown then), else a tip.
	var first_in_act := node.act not in _acts_shown
	if first_in_act:
		_acts_shown.append(node.act)
	var intro := LoreText.act_intro(node.act)
	var line := intro if first_in_act and intro != "" else LoadingScreen.next_line()
	var kicker := "%s · %s  ·  %s" % [expedition.act_label(node.act).to_upper(), act_def.display_name.to_upper(), expedition.section_label(node).to_upper()]
	loading.begin(&"climb", kicker, node.title(), line, ScreenArt.act_backdrop(node.act), [CLIMBING_SCENE], 2, first_in_act and not _smoke)
	var files := await loading.load_files()
	var packed: PackedScene = files.get(CLIMBING_SCENE)
	if packed == null:
		packed = load(CLIMBING_SCENE)
	var enc: Node = packed.instantiate()
	enc.pause_hint = menu_mode
	enc.route = node.route
	enc.deck = expedition.deck  # the build, hand and order come from the deck
	enc.hand_seed = ExpeditionAutopilot.hand_seed(expedition, node)
	enc.standalone_rewards = false  # the reward shows here, in reward_step()
	enc.expedition_mode = true
	enc.start_state = expedition.make_run_state()
	enc.target_points = node.target_points
	enc.target_slip_grip = node.slip_grip
	enc.streak = expedition.streak
	enc.fingertips_ready = expedition.fingertips_ready()
	enc.stakes_allowed = not TutorialProgress.is_guided(expedition.seed)
	enc.act = act_def
	enc.summit_climb = node == expedition.map.summit()
	enc.act_text = "%s · %s" % [expedition.act_label(node.act), act_def.display_name]
	enc.section_text = expedition.section_label(node)
	enc.auto_play = _smoke
	# Caught here in case the climb ends while the loading screen fades.
	var out: Array = []
	enc.finished.connect(func(r: EncounterResult, st: RunState) -> void: out.append_array([r, st]), CONNECT_ONE_SHOT)
	await loading.run_step("Setting up the climb", func() -> void:
		remove_child(map_screen)
		encounter = enc
		add_child(enc))
	await loading.frame_step("Drawing the climb")
	await loading.finish()
	while out.is_empty():
		if not is_inside_tree():
			return  # quit to the menu mid-climb: the game is being freed
		await get_tree().process_frame
	var result: EncounterResult = out[0]
	var state: RunState = out[1]
	expedition.finish_section(node, result, state)
	section_finished.emit(node, result)
	await reward_step(node, result)
	# Back to the mountain: the loading screen shows only if this was slow
	# last time (nothing to read from disk).
	loading.begin(&"map", "BACK ON THE MOUNTAIN", node.title(), LoadingScreen.next_line(), ScreenArt.act_backdrop(expedition.current_act()), [], 2)
	await loading.run_step("Back to the map", func() -> void:
		encounter = null
		enc.queue_free()
		add_child(map_screen)
		map_screen.refresh(false)
		map_screen.view.focus_on_current(false))
	await loading.frame_step("Drawing the mountain")
	await loading.finish()
	if _reward_text != "":
		map_screen.toast(_reward_text, UIStyle.GOLD, 2.4)
		_reward_text = ""
	if expedition.fingertips_just_now:
		var again := " Climb %s again to go on." % node.title() if node.kind == MapNode.Kind.CRUX else ""
		map_screen.toast("You hung on by your fingertips: %d Grip left. The next fall ends the run.%s" % [expedition.grip, again], UIStyle.CREAM, 4.5)
	if result.completed and not expedition.last_act_camp.is_empty():
		var next_act := config.acts[node.act + 1]
		var next_intro := LoreText.act_intro(node.act + 1)
		map_screen.toast("Camp above %s: +%d Grip, Stamina refilled. %s · %s" % [node.title(), int(expedition.last_act_camp.grip), expedition.act_label(node.act + 1), next_intro if next_intro != "" else next_act.display_name], UIStyle.GOLD, 4.0)


## The reward after a section (decision 31), before the map comes back:
## pick one of three cards or take Supplies (RewardScreen applies the
## choice to the deck). D on the reward screen opens the deck editor.
## Only completed sections earn rewards, and none after the summit.
func reward_step(node: MapNode, result: EncounterResult) -> void:
	if not result.completed or expedition.status != ExpeditionState.Status.CLIMBING:
		return
	if _pool == null:
		_pool = card_pool if card_pool != null else CardPool.load_all()
	if _smoke:
		print("  reward: %s" % ExpeditionAutopilot.take_first_reward(expedition, node, result, _pool))
		return
	# Stage 5: a technical climb that met its target offers a rare card,
	# and a climb whose stakes were raised and met gives a second pick.
	var rare_pick := node.kind == MapNode.Kind.TECHNICAL and result.target_points > 0 and result.target_met
	var picks := 2 if result.stakes_raised and result.target_met else 1
	var texts: PackedStringArray = []
	for pick in picks:
		reward_screen.heading = ""
		reward_screen.subheading = ""
		if rare_pick and pick == 0:
			reward_screen.heading = "TECHNICAL CLIMB DONE"
			reward_screen.subheading = "You met a technical climb's target: a rare card is in this pick."
		if pick == 1:
			reward_screen.heading = "STAKES WON"
			reward_screen.subheading = "You raised the stakes and met the target: one more pick."
		reward_screen.show_rewards(expedition.deck, result, hash([expedition.seed, node.id, pick]), _pool, expedition.rare_pity, rare_pick and pick == 0)
		if not reward_screen.is_open():
			break
		expedition.rare_pity = RewardGenerator.next_pity(expedition.rare_pity, reward_screen.offer)
		# The climb's result panel, build row and hints would show through the
		# reward's dimmed backdrop; the reward says everything they did.
		var climb_hud: Node = encounter.get("hud") if encounter != null and is_instance_valid(encounter) else null
		if climb_hud != null:
			climb_hud.set("visible", false)
		var choice: Dictionary = await reward_screen.finished
		if reward_screen.offer != null:
			var ids: Array = []
			for c in reward_screen.offer.cards:
				ids.append(String(c.id))
			var picked: CardDefinition = choice.get("card")
			expedition.log_offer(ids, String(picked.id) if picked != null else "")
		if climb_hud != null and is_instance_valid(climb_hud):
			climb_hud.set("visible", true)
		texts.append(String(choice.get("text", "")))
	reward_screen.heading = ""
	reward_screen.subheading = ""
	_reward_text = "  ".join(texts)


## The trader's stall (see "Traders" in DESIGN_DECISIONS.md): buy cards or a meal for Supplies,
## then Next goes back to the mountain.
func visit_trader(node: MapNode) -> void:
	if _pool == null:
		_pool = card_pool if card_pool != null else CardPool.load_all()
	var stock := expedition.trader_stock(node, _pool)
	if _smoke:
		print("  trader: %s" % ExpeditionAutopilot.shop(expedition, stock))
		return
	trader_screen.open(expedition, stock)
	await trader_screen.finished
	# Prue's goodbye on the map (polish item 7).
	map_screen.toast("Prue: \"%s\"" % LoreText.prue_line(&"leave", absi(hash([expedition.seed, node.id]))), UIStyle.SANDSTONE_LIGHT, 2.6)


## A map event (see "Map events" in DESIGN_DECISIONS.md): the story and its
## choices, then Next goes back to the mountain.
func visit_event(node: MapNode) -> void:
	if _pool == null:
		_pool = CardPool.load_all()
	var visit := expedition.event_visit(node, _pool)
	if _smoke:
		print("  event: %s" % ExpeditionAutopilot.event(expedition, visit))
		return
	event_screen.open(expedition, visit, config.acts[node.act])
	await event_screen.finished


## The deck editor, between encounters (on the map or from the reward).
func open_deck_editor() -> void:
	if deck_editor.is_open() or expedition.status != ExpeditionState.Status.CLIMBING:
		return
	if encounter != null and not reward_screen.is_open():
		return  # the climbing view has its own D key
	map_screen.accepting_input = false
	deck_editor.open(expedition.deck)


func _on_deck_editor_closed(_changed: bool) -> void:
	if reward_screen.is_open():
		reward_screen.refresh_notes()
	if trader_screen.is_open():
		trader_screen.refresh_notes()
	map_screen.accepting_input = encounter == null and not trader_screen.is_open() and not event_screen.is_open()
	if map_screen.is_inside_tree():
		map_screen.refresh(false)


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
