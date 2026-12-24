class_name AudioDirector
extends Node
## Decides what plays when, by watching the game rather than being called
## from it, so the screens stay free of audio code (child of the Audio
## autoload, see AudioManager).
##
## - Every node that enters the tree is checked: buttons and sliders get UI
##   sounds; cards, choice tiles, map markers, the reward, trader and deck
##   screens and the climbing encounter get their own hooks. Classes are
##   matched by name and signal, so a screen that changes shape only loses
##   its sound, never crashes.
## - Each frame it looks at where the player is (menu, map, camp, climb,
##   major challenge) and keeps the music, ambience and weather right.
##
## The full list of events and their sounds is in the Audio section of
## documentation/ARCHITECTURE.md.

## Seconds between hover sounds, so sweeping the mouse doesn't machine-gun.
const HOVER_GAP := 0.05
const ACT_AMBIENCE: Array[String] = ["ambience/amb_act1_forest", "ambience/amb_act2_glacier", "ambience/amb_act3_ridge"]
const ACT_MAP_MUSIC: Array[String] = ["music/map_act1_lower_slopes", "music/map_act2_glacier", "music/map_act3_summit_ridge"]
const ACT_IDS: Array[String] = ["lower_slopes", "glacier", "summit_ridge"]
## Weather id -> ambience layer.
const WEATHER_LAYERS := {
	"fresh_snow": "ambience/weather_snow",
	"cold_snap": "ambience/weather_snow",
	"whiteout": "ambience/weather_storm",
	"high_winds": "ambience/weather_storm",
}
## Momentum at which the climbing music is at full intensity.
const FULL_MOMENTUM := 60.0
## Stamina share below which the climber breathes hard.
const LOW_STAMINA := 0.25

var audio: Node  # the AudioManager
var _game: Node = null  # ExpeditionGame
var _encounter: Node = null  # the climbing encounter
var _encounter_node_kind := -1
var _moves := 0
var _seen_seed := -1
var _seen_act := -1
var _seen_node := -1
var _seen_status := 0
var _seen_supplies := -1
var _ended_sting := false
## While set, this music plays instead of the scene's own (polish item 10):
## Juniper House under the story, the inn after a fall, Prue's stall.
var _override_music := ""
## When the multiplier last rang its rising note (msec), so the move's own
## flat multiplier hit doesn't ring over it.
var _stepped_msec := -100000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio = get_parent()
	get_tree().node_added.connect(_on_node_added)
	# Nodes already in the tree (the main scene can be there before us).
	_scan.call_deferred(get_tree().root)


func _scan(n: Node) -> void:
	for c in n.get_children():
		if c != audio:
			_on_node_added(c)
			_scan(c)


func _on_node_added(n: Node) -> void:
	# Once per node: the start-up scan can meet nodes that node_added already
	# reported, and a second hook doubled sounds and printed "Signal already
	# connected" on every story scene (full playtest, 23 Dec 2026).
	if n.has_meta(&"audio_hooked"):
		return
	n.set_meta(&"audio_hooked", true)
	var cls := _class_of(n)
	match cls:
		"ExpeditionGame":
			_game = n
			return
		"CardView":
			_hook(n, "hover_changed", func(_v: Variant, on: bool) -> void:
				if on: audio.sfx("sfx/card_hover", 1.0, -6.0, HOVER_GAP))
			_hook(n, "pressed", func(_v: Variant) -> void: audio.sfx("sfx/card_pickup"))
			_hook(n, "reorder_requested", func(_a: int, _b: int) -> void: audio.sfx("sfx/card_reorder"))
			return
		"ChoiceTile":
			_hook(n, "hover_changed", func(_t: Variant, on: bool) -> void:
				if on: audio.sfx("sfx/card_hover", 1.0, -6.0, HOVER_GAP))
			_hook(n, "pressed", func(_t: Variant) -> void: audio.sfx("sfx/ui_click"))
			return
		"MapMarkerLayer":
			_hook(n, "hovered", func(id: int) -> void:
				if id >= 0: audio.sfx("sfx/map_hover", 1.0, -4.0, HOVER_GAP))
			return
		"MapScreen":
			_hook(n, "node_confirmed", func(_id: int) -> void:
				audio.sfx("sfx/route_chosen")
				audio.sfx_later(0.35, "sfx/trail_footsteps", 1.0, -3.0))
			return
		"RewardScreen":
			_hook(n, "visibility_changed", func() -> void:
				if n.visible: audio.sfx("sfx/reward_popup"))
			_hook(n, "finished", func(choice: Dictionary) -> void:
				if choice.get("card") != null:
					audio.sfx("sfx/card_picked")
				elif int(choice.get("supplies", 0)) > 0:
					audio.sfx("sfx/coins"))
			return
		"TraderScreen":
			_hook(n, "visibility_changed", func() -> void:
				if not n.visible and _override_music == "music/trader_prue":
					_override_music = ""
				if n.visible:
					_override_music = "music/trader_prue"
					audio.sfx("sfx/biscuit_bell", 1.0, -3.0)
					audio.sfx_later(0.45, "sfx/sale_stamp", 1.0, -4.0)
					if randf() < 0.35:
						audio.sfx_later(1.6, "sfx/biscuit_bray", 1.0, -6.0))
			return
		"DeckEditor":
			_hook(n, "visibility_changed", func() -> void:
				if n.visible: audio.sfx("sfx/card_shuffle", 1.0, -3.0))
			return
		"PlaqueButton":
			_hook_button(n)
			return
		# Polish item 5 (23 Dec 2026): moments that only clicked before.
		"StoryScene":
			_hook(n, "panel_shown", _on_story_panel)
			_hook(n, "finished", func() -> void: _override_music = "")
			return
		"RunEndScreen":
			_hook(n, "visibility_changed", func() -> void:
				if n.visible and not bool(n.get("won")):
					_override_music = "music/sent_down_inn"
				elif not n.visible and _override_music == "music/sent_down_inn":
					_override_music = "")
			return
		"EventScreen":
			_hook(n, "visibility_changed", func() -> void:
				if n.visible:
					audio.sfx("sfx/event_open")
					if _event_character(n) == &"gerald":
						audio.sfx_later(0.5, "sfx/gerald_squeak"))
			_hook(n, "chosen", func(i: int, result: Dictionary) -> void: _on_event_chosen(n, i, result))
			return
		"DuplicateChoice":
			_hook(n, "answered", func(answer: int) -> void:
				if answer == 1:  # DuplicateChoice.MERGE
					audio.sfx("sfx/card_upgrade"))
			return
		"UnlockReveal":
			_hook(n, "visibility_changed", func() -> void:
				if n.visible: audio.sfx("sfx/unlock_reveal"))
			return
		"PauseMenu":
			_hook(n, "visibility_changed", func() -> void:
				var was := bool(n.get_meta(&"audio_open", false))
				if n.visible and not was:
					audio.sfx("sfx/pause_in", 1.0, -4.0)
				elif was and not n.visible:
					audio.sfx("sfx/pause_out", 1.0, -4.0)
				n.set_meta(&"audio_open", n.visible))
			return
		"JeffBark":
			_hook(n, "spoke", func(line: String) -> void: _on_jeff_spoke(line))
			return
		"EffectsRig":
			_hook(n, "gusted", func() -> void: audio.sfx("sfx/gust_soft", 1.0, -10.0, 1.0))
			return
	if n is BaseButton:
		_hook_button(n)
	elif n is Slider:
		_hook(n, "value_changed", func(_v: float) -> void: audio.sfx("sfx/ui_slider_tick", 1.0, -4.0, 0.03))
	elif n.has_signal("beat_presented") and n.has_signal("encounter_ended"):
		_hook_encounter.call_deferred(n)


static func _class_of(n: Node) -> String:
	var s: Script = n.get_script()
	while s != null:
		var g := String(s.get_global_name())
		if g != "":
			return g
		s = s.get_base_script()
	return ""


func _hook(n: Node, sig: String, f: Callable) -> void:
	if n.has_signal(sig):
		n.connect(sig, f)


func _hook_button(n: Node) -> void:
	if n is Control:
		n.mouse_entered.connect(func() -> void: audio.sfx("sfx/ui_hover", 1.0, -2.0, HOVER_GAP))
	_hook(n, "pressed", func() -> void: audio.sfx(_button_sound(n)))


## Back, close and cancel buttons sound different, and save has its own.
static func _button_sound(n: Node) -> String:
	var t := String(n.get("text") if n.get("text") != null else "").to_lower()
	for w in ["back", "close", "cancel", "return", "quit", "leave"]:
		if w in t:
			return "sfx/ui_back"
	if "save" in t:
		return "sfx/ui_save"
	return "sfx/ui_click"


# ---- Where the player is ------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _override_music != "":
		audio.sfx_loop("sfx/stamina_low_breath", false)
		audio.play_music(_override_music)
		return
	if _encounter != null and not is_instance_valid(_encounter):
		_encounter = null
	if _encounter != null and _encounter.is_inside_tree():
		_climb_frame()
		return
	audio.sfx_loop("sfx/stamina_low_breath", false)
	if _game != null and not is_instance_valid(_game):
		_game = null
	if _game != null and _game.is_inside_tree():
		_map_frame()
		return
	var scene := get_tree().current_scene
	if LaunchBeat.showing:
		# The launch beat: mountain wind and no music yet.
		audio.play_music("", 0.5)
		audio.play_ambience(ACT_AMBIENCE[2], 0.8)
		return
	if scene != null and "menu" in scene.scene_file_path.to_lower():
		audio.play_music("music/menu_theme")
		audio.play_ambience("")
		audio.set_weather("")


func _expedition() -> Object:
	if _game == null:
		return null
	return _game.get("expedition")


func _map_frame() -> void:
	var e := _expedition()
	if e == null:
		return
	var status := int(e.get("status"))
	var act: int = e.call("current_act")
	var node: Object = e.call("current")
	var node_id := int(e.get("current_id"))
	var supplies := int(e.get("deck").get("supplies")) if e.get("deck") != null else 0
	var seed := int(e.get("seed"))
	if seed != _seen_seed:
		# A new expedition: start fresh, no act-change horn.
		_seen_seed = seed
		_seen_act = act
		_seen_node = node_id
		_seen_status = status
		_seen_supplies = supplies
		_ended_sting = false
	if status != _seen_status:
		_seen_status = status
		if status == 1 and not _ended_sting:  # WON
			_ended_sting = true
			audio.play_sting("music/summit_reached")
		elif status == 2 and not _ended_sting:  # LOST
			_ended_sting = true
			audio.play_sting("music/run_failed")
	if act > _seen_act and status == 0:
		audio.sfx("sfx/act_change")
	_seen_act = act
	if node_id != _seen_node:
		_seen_node = node_id
		if node != null and _is_camp(node):
			audio.sfx_later(0.6, "sfx/grip_restored")
			audio.sfx_later(1.1, "sfx/stamina_restored")
	if supplies != _seen_supplies:
		if supplies < _seen_supplies:
			audio.sfx("sfx/buy")
		_seen_supplies = supplies
	if status != 0:
		return  # the sting plays; the map stays quiet behind the end panel
	var music := ACT_MAP_MUSIC[clampi(act, 0, ACT_MAP_MUSIC.size() - 1)]
	if node != null and int(node.get("kind")) == 2:  # standing at a rest camp
		music = "music/rest_camp"
	audio.play_music(music)
	_act_ambience(act, e)


func _is_camp(node: Object) -> bool:
	var k := int(node.get("kind"))
	return k == 2 or k == 3  # rest camp, supply cache


func _act_ambience(act: int, e: Object) -> void:
	audio.play_ambience(ACT_AMBIENCE[clampi(act, 0, ACT_AMBIENCE.size() - 1)])
	var weather := ""
	if e != null:
		var map: Object = e.get("map")
		if map != null:
			var ws: Array = map.get("weathers")
			if act >= 0 and act < ws.size() and ws[act] != null:
				weather = WEATHER_LAYERS.get(String(ws[act].get("id")), "")
	audio.set_weather(weather)


# ---- The climb ----------------------------------------------------------------------------

func _hook_encounter(n: Node) -> void:
	if not is_instance_valid(n):
		return
	_encounter = n
	_moves = 0
	_encounter_node_kind = -1
	var e := _expedition()
	if e != null and n.get("expedition_mode"):
		var node: Object = e.call("current")
		if node != null:
			_encounter_node_kind = int(node.get("kind"))
	n.connect("beat_presented", _on_beat_presented)
	n.connect("encounter_ended", _on_encounter_ended)
	var presenter: Node = n.get("presenter")
	if presenter != null and presenter.has_signal("beat_started"):
		presenter.connect("beat_started", _on_beat_started)
	var hud: Node = n.get("hud")
	var top: Object = hud.get("top") if hud != null else null
	if top != null and top.has_signal("target_crossed"):
		var combo: Object = top.get("combo")
		var last := [-1]
		combo.connect("ticked", func(shown: int) -> void: _on_score_ticked(top, shown, last))
		top.connect("target_crossed", _on_target_crossed)
		if combo.has_signal("multiplier_stepped"):
			combo.connect("multiplier_stepped", _on_multiplier_stepped)
	if hud != null and hud.has_signal("option_confirmed"):
		hud.connect("option_confirmed", func(opt: Dictionary) -> void:
			if opt.get("card") != null:
				audio.sfx("sfx/card_drop_play")
			else:
				audio.sfx("sfx/ui_click"))
	audio.sfx("sfx/card_shuffle", 1.0, -4.0)
	for i in 4:
		audio.sfx_later(0.5 + i * 0.12, "sfx/card_draw", 1.0, -4.0)
	if _encounter_node_kind == 4:  # a major challenge: its rules plate comes up
		audio.sfx_later(0.6, "sfx/crux_reveal")


func _climb_act() -> int:
	var e := _expedition()
	if e != null and _encounter.get("expedition_mode"):
		var node: Object = e.call("current")
		if node != null:
			return int(node.get("act"))
	var act: Object = _encounter.get("act")
	if act != null:
		return maxi(ACT_IDS.find(String(act.get("id"))), 0)
	return 0


func _climb_frame() -> void:
	var act := _climb_act()
	var crux := _encounter_node_kind == 4
	if not _ended_sting:
		audio.play_music(("music/challenge_act%d" if crux else "music/climb_act%d") % (act + 1))
	_act_ambience(act, _expedition())
	var runner: Object = _encounter.get("runner")
	if runner == null:
		return
	var state: Object = runner.get("state")
	if state == null:
		return
	audio.set_intensity(float(state.get("momentum")) / FULL_MOMENTUM)
	var max_st := maxf(float(state.get("max_stamina")), 1.0)
	var low := float(state.get("stamina")) / max_st < LOW_STAMINA and not _ended_sting
	audio.sfx_loop("sfx/stamina_low_breath", low)


func _terrain() -> String:
	var act: Object = _encounter.get("act") if _encounter != null else null
	if act != null:
		return String(act.get("terrain"))
	return "rock"


func _speed() -> float:
	var p: Node = _encounter.get("presenter") if _encounter != null else null
	return maxf(float(p.get("playback_speed")), 0.1) if p != null else 1.0


## The move as it starts: hands and tools on the rock, then the slip, the
## fall or the hazard part-way through, timed to ClimbPresenter.play_beat.
func _on_beat_started(r: Object) -> void:
	var beat: Object = r.get("beat")
	var p: Node = _encounter.get("presenter")
	var rest: bool = beat.call("is_rest")
	var d := float(p.get("rest_duration" if rest else "beat_duration")) / _speed()
	var name := String(r.call("outcome_name")).to_lower()
	if int(r.get("beat_index")) == 0:
		_ended_sting = false  # a new climb (also after Climb again)
	_moves += 1
	_move_sound(0.0)
	if bool(beat.get("is_difficult")) and name in ["success", "perfect"]:
		audio.sfx_later(d * 0.55, "sfx/pullup_grunt", 1.0, -3.0)
	elif _moves % 3 == 0 and name in ["success", "perfect", "safe"]:
		audio.sfx_later(d * 0.6, "sfx/rope_clip", 1.0, -4.0)
	else:
		_move_sound(d * 0.5)
	var hazard := String(beat.get("hazard_name"))
	if hazard != "" and name != "safe":
		if bool(r.get("hazard_avoided")):
			# Answered: a quiet hint of the hazard, then the save.
			audio.sfx_later(d * 0.3, _hazard_sound(hazard), 1.0, -12.0)
			audio.sfx_later(d * 0.38, "sfx/hazard_warded")
		else:
			audio.sfx_later(d * 0.35, _hazard_sound(hazard))
	match name:
		"slip":
			audio.sfx_later(d * 0.5, "sfx/slip_scrape")
			audio.sfx_later(d * 0.65, "sfx/grip_lost", 1.0, -3.0)
		"fall":
			audio.sfx_later(d * 0.45, "sfx/fall_rope_whip")
	if rest:
		audio.sfx_later(d * 0.6, "sfx/stamina_restored", 1.0, -3.0)


func _move_sound(delay: float) -> void:
	match _terrain():
		"ice":
			audio.sfx_later(delay, "sfx/ice_axe" if delay == 0.0 else "sfx/crampon_step", 1.0, -3.0)
		"ridge":
			audio.sfx_later(delay, "sfx/grab_rock" if delay == 0.0 else "sfx/crampon_step", 1.0, -3.0)
		_:
			audio.sfx_later(delay, "sfx/grab_rock", 1.0, -3.0)


static func _hazard_sound(hazard: String) -> String:
	var h := hazard.to_lower()
	if "wind" in h or "air" in h or "spindrift" in h:
		return "sfx/wind_gust"
	if "ice" in h or "snow" in h or "crevasse" in h or "cornice" in h or "verglas" in h:
		return "sfx/ice_crack"
	return "sfx/rockfall"


## After the move: the card chain ticks up in pitch like the ticker, then
## the score, multiplier and Momentum sounds.
func _on_beat_presented(r: Object) -> void:
	var speed := _speed()
	var triggers: Array = r.get("triggers")
	var step := 0.09 / minf(speed, 4.0)
	for i in triggers.size():
		audio.sfx_later(i * step, "sfx/trigger_tick", pow(2.0, minf(i, 12) * 2.0 / 12.0), -3.0)
	var after := triggers.size() * step + 0.05
	var points := int(r.get("points_awarded"))
	# The score's own ticks come from the count-up (_on_score_ticked).
	if triggers.size() >= 4:
		audio.sfx_later(after + 0.1, "sfx/combo_big")
	elif float(r.get("multiplier_used")) > 1.0 and points > 0 and Time.get_ticks_msec() - _stepped_msec > 250:
		# (A rise in the multiplier has just rung its own pitched note.)
		audio.sfx_later(after + 0.1, "sfx/score_mult_hit", 1.0, -3.0)
	if int(r.get("momentum_gained")) > 0:
		audio.sfx_later(after, "sfx/momentum_gain", 1.0, -6.0)
	if int(r.get("grip_delta")) > 0:
		audio.sfx_later(after, "sfx/grip_restored", 1.0, -4.0)


## Each step of the score counting up clicks, higher and louder as the climb's
## points close on the target and past it (Orange, 24 Dec 2026: the number
## going up should feel like Balatro's).
func _on_score_ticked(top: Object, shown: int, last: Array) -> void:
	var before: int = last[0]
	last[0] = shown
	if before < 0 or shown <= before or _speed() >= 8.0:
		return
	var ratio := clampf(float(top.call("tally_ratio")), 0.0, 1.6)
	audio.sfx("sfx/score_tick", pow(2.0, ratio * 10.0 / 12.0), -9.0 + 4.0 * minf(ratio, 1.25), 0.025)


## The multiplier rose (Stage 6): its bell rings a semitone higher for each
## rise this climb (MultiplierSteps), back to the first note when a slip
## breaks the combo or a new climb starts. Quiet when skipping.
func _on_multiplier_stepped(step: int) -> void:
	_stepped_msec = Time.get_ticks_msec()
	if _speed() >= 8.0:
		return
	audio.sfx("sfx/score_mult_hit", MultiplierSteps.pitch_for(step), -4.0)


## Met (1): the target chime now, not at the top. Beaten by a quarter (2):
## the big combo hit and a shower of coins. Twice the target (3, SMASHED,
## Stage 6): the biggest of them all, the combo hit low and full, the
## target's horn an octave up, and both coin showers.
func _on_target_crossed(level: int) -> void:
	if level == 1:
		audio.sfx("sfx/target_reached", 1.0, -2.0)
	elif level == 3:
		audio.sfx("sfx/combo_big", 0.94, 2.0)
		audio.sfx_later(0.05, "sfx/target_reached", 2.0, -2.0)
		audio.sfx_later(0.1, "sfx/coins_02", 1.0, 0.0)
		audio.sfx_later(0.22, "sfx/coins_01", 1.15, -2.0)
		audio.sfx_later(0.36, "sfx/coins_02", 1.3, -4.0)
	else:
		audio.sfx("sfx/combo_big", 1.12)
		audio.sfx_later(0.08, "sfx/coins_02", 1.0, -2.0)
		audio.sfx_later(0.2, "sfx/coins_01", 1.15, -4.0)


func _on_encounter_ended(result: Object) -> void:
	audio.sfx_loop("sfx/stamina_low_breath", false)
	if not bool(result.get("completed")):
		_ended_sting = true
		audio.play_sting("music/run_failed")
		return
	var e := _expedition()
	if _encounter_node_kind == 4 and e != null:
		var node: Object = e.call("current")
		var map: Object = e.get("map")
		if node != null and map != null and int(node.get("act")) == int(map.call("act_count")) - 1:
			_ended_sting = true
			audio.play_sting("music/summit_reached")
			return
	audio.sfx("sfx/top_out")
	if int(result.get("target_points")) > 0:
		# A met target already chimed as the count passed it.
		if not bool(result.get("target_met")):
			audio.sfx_later(0.55, "sfx/target_missed")


# ---- Story, events, Jeff (polish item 5) ----------------------------------------------

## Each story panel turns a page; some panels add their own sound.
func _on_story_panel(i: int, p: Dictionary) -> void:
	_override_music = "music/sent_down_inn" if String(p.get("art", "")) == "sent_down_doorstep" else "music/story_juniper_house"
	# The morning at the inn (RunOpening) names its own music.
	if p.has("music"):
		_override_music = String(p.music)
	if String(p.get("kind", "")) == "film":
		# Jeff walks out of the inn (WalkOutFilm): the door, his boots on
		# the path, the mountain's wind as the camera rises. No page turn.
		var full := bool(p.get("full", true))
		if full:
			audio.sfx_later(WalkOutFilm.DOOR_AT, "sfx/inn_door")
		var steps := WalkOutFilm.WALK_FROM if full else 0.05
		audio.sfx_later(steps, "sfx/trail_footsteps", 1.05, -6.0)
		audio.sfx_later(steps + 2.2, "sfx/trail_footsteps", 1.0, -8.0)
		audio.sfx_later(3.6 if full else 1.6, "sfx/gust_soft", 0.9, -10.0)
		return
	if String(p.get("kind", "")) == "tally":
		# The run's new tally mark, chalked on.
		audio.sfx_later(0.35, "sfx/slip_scrape", 1.9, -9.0)
	elif p.has("music") and String(p.get("art", "")) == "opening_3_watch":
		# The mountain shifts in the night.
		audio.sfx_later(0.9, "sfx/rockfall", 0.45, -15.0)
	if i > 0:
		audio.sfx("sfx/page_turn", 1.0, -3.0)
	var art := String(p.get("art", ""))
	if String(p.get("kind", "")) == "page":
		audio.sfx_later(0.35, "sfx/ink_reveal", 1.0, -2.0)
	elif art == "summit_register_reading":
		audio.sfx_later(0.2, "sfx/tin_lid_open")
	elif art == "opening_3_watch":
		audio.sfx_later(0.3, "sfx/watch_tick")
	elif art in ["opening_4_inn_door", "sent_down_doorstep"]:
		audio.sfx_later(0.2, "sfx/inn_door")


func _on_event_chosen(screen: Node, i: int, result: Dictionary) -> void:
	var visit: Object = screen.get("visit")
	var gamble := false
	if visit != null and visit.get("event") != null:
		var choices: Array = visit.get("event").get("choices")
		if i >= 0 and i < choices.size() and choices[i] != null:
			gamble = bool(choices[i].call("is_gamble"))
	if gamble:
		audio.sfx_later(0.15, "sfx/gamble_win" if bool(result.get("success", true)) else "sfx/gamble_lose")


static func _event_character(screen: Node) -> StringName:
	var visit: Object = screen.get("visit")
	if visit == null or visit.get("event") == null:
		return &""
	return LoreText.event_character(StringName(visit.get("event").get("id")))


## Jeff's speech bubble: a soft mumble until his recorded voice exists
## (VoiceDirector plays the real line instead when there is one).
func _on_jeff_spoke(line: String) -> void:
	var voice: Node = audio.get_node_or_null("VoiceDirector")
	if voice != null and voice.has_method("will_voice") and voice.call("will_voice", line):
		return
	audio.sfx("sfx/speech_blip", 1.0, -6.0, 0.3)
