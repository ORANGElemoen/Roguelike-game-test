class_name MapScreen
extends Node
## The route map between encounters: the 3D MountainView plus its interface
## (top bar, weather panel, route point panel, legend, hints).
##
## Hover a route point to inspect it. Click a point you can reach (they
## glow) to select it, then click it again, press Enter or press the plaque
## to go. ← → cycle the points in reach, mouse wheel or ↑ ↓ look up and down
## the mountain, Home jumps back to the climber, D opens the deck, N starts
## a new expedition.

signal node_confirmed(id: int)
signal new_expedition_requested
## D: open the deck editor (the game flow owns it).
signal deck_requested
## Done looking at the map from a climb or another stop ([method begin_look]).
signal look_closed

var expedition: ExpeditionState
var view: MountainView
var layer: CanvasLayer
var markers: MapMarkerLayer
var top_bar: MapTopBar
var weather_panel: InfoPanel
var node_panel: InfoPanel
var go_button: PlaqueButton
var legend: MapLegend
var end_panel: InfoPanel
var _hint: Label
var _toast: Label
var _root: Control
var _selected: int = -2
var _hovered: int = -2
## While false (e.g. a toast is playing before a climb), input is ignored.
var accepting_input: bool = true
## Opened from a climb, a reward, a camp, Prue's stall or an event to look
## at only: scroll and hover work, nothing can be chosen.
var looking: bool = false
var _look_btn: FeelButton
var _deck_btn: FeelButton
## When N was last pressed mid-expedition (ms), to confirm abandoning it.
var _new_pressed_at: int = -1
const NEW_CONFIRM_MS := 3000
## Map and event screen feel pass (27 Dec 2026). The panels slide in when
## the map comes up (0 = off screen, 1 = in place) ...
var _intro: float = 1.0:
	set(v):
		_intro = v
		_layout()
## ... the route panel slides a little way in each time it shows another
## point (pixels still to travel) ...
var _node_slide: float = 0.0:
	set(v):
		_node_slide = v
		_layout()
## ... and a message rises into place as it fades in.
var _toast_rise: float = 0.0:
	set(v):
		_toast_rise = v
		_place_toast()
var _shown_id: int = -3
var _intro_tw: Tween
var _slide_tw: Tween
var _toast_tw: Tween
var _toast_at: int = -10000
var _toast_hold: float = 0.0
const TOAST_TOGETHER_MS := 250
const INTRO_TIME := 0.5


## The hint line in keys, or in controller buttons while one is in use.
func _hint_text() -> String:
	if looking:
		return "Hover to inspect   ·   wheel / ↑ ↓ look   ·   %s back" % ("B" if InputMode.using_pad() else "M or Esc")
	if InputMode.using_pad():
		return "← → choose a point   ·   %s go   ·   ↑ ↓ look   ·   %s back to you   ·   %s deck   ·   %s pause" % [InputMode.pad_name("accept"), InputMode.pad_name("select"), InputMode.pad_name("y"), InputMode.pad_name("start")]
	return "Hover to inspect   ·   click a glowing point, then again or Enter   ·   ← → choose   ·   wheel / ↑ ↓ look   ·   Home back to you   ·   %s deck   ·   %s new expedition" % [KeyBindings.label(KEY_D), KeyBindings.label(KEY_N)]


## True when a route from here still leads to [param n].
func _lies_ahead(n: MapNode) -> bool:
	var todo := expedition.reachable()
	var seen := {}
	while not todo.is_empty():
		var at: MapNode = todo.pop_back()
		if at == n:
			return true
		if seen.has(at.id):
			continue
		seen[at.id] = true
		for id in at.next:
			todo.append(expedition.map.node(id))
	return false


func on_input_device_changed() -> void:
	if _hint != null:
		_hint.text = _hint_text()


func _ready() -> void:
	add_to_group(&"input_device_listeners")
	view = MountainView.new()
	add_child(view)
	layer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_root)
	markers = MapMarkerLayer.new()
	markers.hovered.connect(_on_hover)
	markers.clicked.connect(_on_click)
	_root.add_child(markers)
	top_bar = MapTopBar.new()
	_root.add_child(top_bar)
	_deck_btn = FeelButton.make("Deck", FeelButton.Tone.SECONDARY, KeyBindings.label(KEY_D), Vector2(112, 42))
	_deck_btn.font_px = 16
	_deck_btn.pressed.connect(func() -> void:
		if accepting_input:
			deck_requested.emit())
	_root.add_child(_deck_btn)
	weather_panel = InfoPanel.new()
	_root.add_child(weather_panel)
	node_panel = InfoPanel.new()
	node_panel.bottom_space = 46.0
	_root.add_child(node_panel)
	go_button = PlaqueButton.new()
	go_button.key_text = "Enter"
	go_button.pressed.connect(_confirm_selected)
	node_panel.add_child(go_button)
	legend = MapLegend.new()
	_root.add_child(legend)
	end_panel = InfoPanel.new()
	end_panel.visible = false
	_root.add_child(end_panel)
	_look_btn = FeelButton.make("Back", FeelButton.Tone.PRIMARY, "Esc", Vector2(300, 52))
	_look_btn.attention = true
	_look_btn.visible = false
	_look_btn.pressed.connect(func() -> void: look_closed.emit())
	_root.add_child(_look_btn)
	_hint = UIStyle.label(_root, "", UIStyle.hint_size(), UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	_toast = UIStyle.label(_root, "", 20, UIStyle.CREAM, UIStyle.body_heavy(), 6)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Long toasts (the camp above a crux and the next act's line) wrap on a
	# dark plate in the middle of the map, instead of one line across it.
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var plate := UIStyle.box(Color(UIStyle.CHARCOAL, 0.86), 12, Color(UIStyle.GOLD, 0.5), 1, 4)
	plate.content_margin_left = 18
	plate.content_margin_right = 18
	plate.content_margin_top = 8
	plate.content_margin_bottom = 10
	_toast.add_theme_stylebox_override("normal", plate)
	_toast.modulate.a = 0.0
	markers.blockers = [top_bar, weather_panel, node_panel, legend, end_panel, _look_btn]
	_root.resized.connect(_layout)
	# Back from a climb (the game takes the map out of the tree and puts it
	# back): the panels slide in again.
	tree_entered.connect(func() -> void:
		if expedition != null:
			play_intro.call_deferred())


## Shows the map as it stands, to look at only. [param climb] is the pitch
## behind it (null at any other stop): the top bar shows the Grip you have
## in it right now.
func begin_look(climb: PitchScreen = null) -> void:
	looking = true
	accepting_input = false
	_toast.modulate.a = 0.0
	refresh(false)
	if climb != null and climb.runner != null and not climb.runner.is_over():
		top_bar.grip_bar.set_value(climb.runner.grip, false)
	_look_btn.text = "Back to the climb" if climb != null and not climb.done else "Back"
	_look_btn.key_text = "B" if InputMode.using_pad() else "Esc"
	_look_btn.visible = true
	view.focus_on_current(false)
	_layout()
	PitchAudio.sfx("card_shuffle", 0.8, -8.0)


func end_look() -> void:
	looking = false
	_look_btn.visible = false
	_hovered = -2
	markers.hovered_id = -2
	refresh(false)
	PitchAudio.sfx("card_pickup", 0.9, -10.0)


func setup(p_expedition: ExpeditionState) -> void:
	expedition = p_expedition
	view.setup(expedition)
	markers.setup(view, expedition)
	_selected = -2
	_hovered = -2
	end_panel.visible = false
	# A new mountain starts with a clean plate.
	_toast.text = ""
	_toast_at = -10000
	refresh(false)
	_layout()
	play_intro()


## The panels slide in from the edges and the top bar drops in.
func play_intro() -> void:
	if not is_inside_tree():
		return
	if _intro_tw and _intro_tw.is_valid():
		_intro_tw.kill()
	_intro = 0.0
	# Runs while the game is paused too: the first tips can pause the game
	# while the panels are still coming in, and they point at the panels.
	_intro_tw = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_intro_tw.tween_property(self, "_intro", 1.0, INTRO_TIME)


## True while the panels are still sliding in.
func intro_playing() -> bool:
	return _intro < 1.0


## Updates everything after the expedition changed.
func refresh(animate: bool = true) -> void:
	view.refresh()
	markers.refresh()
	top_bar.show_values(expedition, animate)
	_show_weather()
	var reach := expedition.reachable()
	if looking:
		_selected = -2
	elif not reach.is_empty() and not _is_reachable(_selected):
		_selected = reach[0].id if reach.size() == 1 else -2
	markers.selected_id = _selected
	_show_node()
	_hint.text = _hint_text()
	if expedition.status != ExpeditionState.Status.CLIMBING:
		show_end()
	_layout()


func _layout() -> void:
	if _root == null:
		return
	var w := _root.size.x
	var h := _root.size.y
	# Sliding in: each piece travels from just past its edge. The left
	# panels lead and the route panel follows a moment later.
	var lead := _ease_out(clampf(_intro / 0.8, 0.0, 1.0))
	var follow := _ease_out(clampf((_intro - 0.2) / 0.8, 0.0, 1.0))
	var off_left := (InfoPanel.W + 40.0) * (1.0 - lead)
	top_bar.position = Vector2(0, -(MapTopBar.BAND_H + 20.0) * (1.0 - lead))
	top_bar.size = Vector2(w, MapTopBar.BAND_H + 16)
	weather_panel.position = Vector2(16 - off_left, 84)
	node_panel.position = Vector2(w - InfoPanel.W - 16 + (InfoPanel.W + 40.0) * (1.0 - follow) + _node_slide, 84)
	go_button.position = Vector2((InfoPanel.W - go_button.size.x) * 0.5, node_panel.size.y - 52)
	legend.position = Vector2(16 - off_left, h - legend.size.y - 34)
	_hint.position = Vector2(16, h - 24)
	_hint.modulate.a = follow
	_place_toast()
	_look_btn.position = Vector2((w - _look_btn.size.x) * 0.5, h - 40.0 - _look_btn.size.y)
	_deck_btn.visible = expedition != null and expedition.pitch_mode and not looking
	_deck_btn.position = Vector2(maxf(w * 0.5, 640.0) + 40.0, 10.0 + top_bar.position.y)
	end_panel.position = Vector2((w - InfoPanel.W) * 0.5, (h - end_panel.size.y) * 0.5)


static func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)


func _place_toast() -> void:
	if _toast == null:
		return
	var w := _root.size.x
	var tw := clampf(w - 2.0 * (InfoPanel.W + 48.0), 360.0, 720.0)
	_toast.size = Vector2(tw, 0)
	# Along the bottom, over the ground you've already covered: in the middle
	# it hid the route points it was telling you to choose from.
	var th := maxf(_toast.size.y, _toast.get_minimum_size().y)
	_toast.position = Vector2((w - tw) * 0.5, _root.size.y - 40.0 - th + _toast_rise)


func toast(text: String, color: Color = UIStyle.CREAM, hold: float = 2.0) -> void:
	# Two messages at once (a new card and a camp's Grip back, say) share the
	# plate instead of the second one wiping out the first.
	var now := Time.get_ticks_msec()
	if now - _toast_at < TOAST_TOGETHER_MS and _toast.text != "" and _toast.text != text:
		text = "%s\n%s" % [_toast.text, text]
		hold = maxf(hold, _toast_hold) + 0.6
	_toast_at = now
	_toast_hold = hold
	_toast.text = text
	_toast_rise = 16.0
	_place_toast()
	_toast.add_theme_color_override("font_color", color)
	if _toast_tw and _toast_tw.is_valid():
		_toast_tw.kill()
	if not is_inside_tree():
		_toast.modulate.a = 1.0
		_toast_rise = 0.0
		return
	# Rises into place as it fades in, holds, then fades away.
	_toast.modulate.a = 0.0
	_toast_tw = create_tween()
	_toast_tw.tween_property(_toast, "modulate:a", 1.0, 0.16)
	_toast_tw.parallel().tween_property(self, "_toast_rise", 0.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tw.tween_interval(hold)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.5)


# ---- Selection --------------------------------------------------------------------

func _is_reachable(id: int) -> bool:
	return id >= 0 and expedition.can_enter(id)


func _on_hover(id: int) -> void:
	_hovered = id
	_show_node()


func _on_click(id: int) -> void:
	if looking:
		_hovered = id
		_show_node()
		return
	if not accepting_input or expedition.status != ExpeditionState.Status.CLIMBING:
		return
	if not _is_reachable(id):
		_hovered = id
		_show_node()
		markers.deny(id)
		PitchAudio.sfx("ui_back", 1.0, -8.0)
		toast("Out of reach from where you are.", UIStyle.CREAM_DIM, 1.2)
		return
	if _selected == id:
		_confirm_selected()
		return
	select(id)
	MenuSounds.play(&"click")


func select(id: int) -> void:
	_selected = id
	markers.selected_id = id
	_show_node()
	_layout()


func _confirm_selected() -> void:
	if not accepting_input:
		return
	if not _is_reachable(_selected):
		# Enter with nothing picked picks the first point in reach to look at.
		if not expedition.reachable().is_empty():
			_cycle(1)
		return
	markers.burst(_selected)
	node_confirmed.emit(_selected)


func _cycle(step: int) -> void:
	var reach := expedition.reachable()
	if reach.is_empty():
		return
	var i := -1
	for k in reach.size():
		if reach[k].id == _selected:
			i = k
	i = wrapi(i + step, 0, reach.size()) if i >= 0 else (0 if step > 0 else reach.size() - 1)
	select(reach[i].id)
	MenuSounds.play(&"hover")
	view.focus_on_current()


func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree() or expedition == null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			view.scroll(0.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.scroll(-0.6)
	if event is InputEventKey and event.pressed and not event.echo:
		if looking:
			# The key that closes the look mustn't reach the screen it goes back
			# to (Esc there would skip a reward, M would open the map again).
			get_viewport().set_input_as_handled()
		handle_key(event.keycode)


func handle_key(keycode: Key) -> void:
	if looking:
		match keycode:
			KEY_UP:
				view.scroll(1.0)
			KEY_DOWN:
				view.scroll(-1.0)
			KEY_M, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_HOME:
				look_closed.emit()
		return
	if not accepting_input:
		return
	match keycode:
		KEY_N:
			_request_new_expedition()
		KEY_D:
			deck_requested.emit()
		KEY_ENTER, KEY_KP_ENTER:
			if expedition.status != ExpeditionState.Status.CLIMBING:
				new_expedition_requested.emit()
			else:
				if go_button.visible:
					go_button.show_press()
				_confirm_selected()
		KEY_LEFT:
			_cycle(-1)
		KEY_RIGHT:
			_cycle(1)
		KEY_UP:
			view.scroll(1.0)
		KEY_DOWN:
			view.scroll(-1.0)
		KEY_HOME:
			view.focus_on_current()
		KEY_ESCAPE:
			select(-2)


## N mid-expedition asks for a second press, so a stray key can't throw
## away a run. After the end, or before the first move, one press is enough.
func _request_new_expedition() -> void:
	var underway := expedition.status == ExpeditionState.Status.CLIMBING and expedition.current_id >= 0
	var now := Time.get_ticks_msec()
	if underway and (_new_pressed_at < 0 or now - _new_pressed_at > NEW_CONFIRM_MS):
		_new_pressed_at = now
		toast("Press N again to abandon this expedition and start a new mountain.", UIStyle.BAD.lightened(0.3), 2.2)
		return
	_new_pressed_at = -1
	new_expedition_requested.emit()


# ---- Panels ---------------------------------------------------------------------------

func _show_weather() -> void:
	var a := expedition.current_act()
	var act := expedition.map.act(a)
	var w := expedition.map.weathers[a]
	weather_panel.kicker = "%s OF %s  ·  %s" % [expedition.act_label(a).to_upper(), expedition.act_label(expedition.map.act_count() - 1).trim_prefix("Act ").to_upper(), act.display_name.to_upper()]
	weather_panel.title = w.display_name.to_upper()
	weather_panel.title_color = UIStyle.COOL if a > 0 else UIStyle.SANDSTONE_LIGHT
	weather_panel.accent = UIStyle.COOL if a > 0 else UIStyle.BURNT
	weather_panel.art_id = &""
	weather_panel.sentence = "%s %s." % [w.description, act.subtitle]
	weather_panel.section_title = "WEATHER THIS ACT"
	if expedition.pitch_mode:
		# v0.2's weather changed the climb's costs ("Damp holds cost a little
		# more Grip"); v0.3's pitches don't use them, so only the scene stays.
		weather_panel.sentence = "%s." % act.subtitle
		weather_panel.section_title = "THE PITCHES THIS ACT"
		weather_panel.rows = pitch_rows(a, act)
		weather_panel.footer = ""
		weather_panel.refresh()
		return
	var rows: Array = []
	if w.hazard_severity_add != 0:
		rows.append([HudIcon.Kind.HAZARD, "Hazard damage", "%s Grip" % UIStyle.signed(w.hazard_severity_add), Color("ff9a7a")])
	if w.stamina_cost_add != 0:
		rows.append([HudIcon.Kind.STAMINA, "Every move", "%s Stamina" % UIStyle.signed(w.stamina_cost_add), UIStyle.STAMINA])
	if w.grip_cost_add != 0:
		rows.append([HudIcon.Kind.GRIP, "Every move", "%s Grip" % UIStyle.signed(w.grip_cost_add), UIStyle.GRIP])
	if w.rest_stamina_add != 0:
		rows.append([HudIcon.Kind.REST, "Resting ledges", "%s Stamina" % UIStyle.signed(w.rest_stamina_add), UIStyle.COOL])
	if rows.is_empty():
		rows.append([HudIcon.Kind.FLAG, "No change to the climbs", "", UIStyle.CREAM])
	rows.append_array(crux_rows(act))
	weather_panel.rows = rows
	weather_panel.footer = ""
	weather_panel.refresh()


## The act panel in a v0.3 run: what the pitches are like (heights, how
## hard the mountain hits) and the major challenge at the top.
static func pitch_rows(a: int, act: ActDefinition) -> Array:
	var hit: Array = PitchDefinition.HIT_RANGES[clampi(a, 0, PitchDefinition.HIT_RANGES.size() - 1)]
	var rows: Array = [
		[HudIcon.Kind.FLAG, "Pitch height", "%d to %d m" % [int(PitchRunSim.pitch_height(a, 0)), int(PitchRunSim.pitch_height(a, PitchRunSim.ACT_HEIGHTS.size() - 1))], UIStyle.CREAM],
		[HudIcon.Kind.HAZARD, "Mountain's first hit", "%d to %d Grip" % [roundi(hit[0] * PitchDefinition.hit_scale), roundi(hit[1] * PitchDefinition.hit_scale)], Color("ff9a7a")],
		[HudIcon.Kind.GRIP, "Storm pitches", "x%s taller, gear after" % str(PitchRunSim.STORM_HEIGHT), UIStyle.GRIP],
	]
	if act != null and act.crux_name != "":
		rows.append([-2, "AT THE TOP: %s" % act.crux_name.to_upper(), "", UIStyle.GOLD])
		rows.append([HudIcon.Kind.FLAG, "Major challenge", "%d m, gear after" % int(PitchRunSim.crux_height(a)), UIStyle.GOLD])
		rows.append([HudIcon.Kind.HAZARD, String(PitchDefinition.crux_moves(a)[1]), "", Color("ff9a7a")])
	return rows


## The act's major challenge for the act panel, from the act's first stop,
## so you can build toward it: a heading with its name, then each special
## rule in a few words ("One Way Up  ·  No safer route").
static func crux_rows(act: ActDefinition) -> Array:
	var rows: Array = []
	if act == null or act.crux_name == "":
		return rows
	rows.append([-2, "AT THE TOP: %s" % act.crux_name.to_upper(), "", UIStyle.GOLD])
	for rule in act.crux_rules:
		if rule != null:
			rows.append([HudIcon.Kind.FLAG, rule.display_name, rule.short_text, UIStyle.GOLD])
	return rows


## Shows the hovered route point, else the selected one, else a prompt.
func _show_node() -> void:
	var id := _hovered if _hovered >= 0 else _selected
	var n := expedition.map.node(id)
	var p := node_panel
	_slide_in_node(id)
	var go_was := go_button.visible
	go_button.visible = false
	p.art_id = &""
	p.footer = ""
	if n == null:
		var reach := expedition.reachable()
		p.kicker = "LOOKING AT THE MAP" if looking else "YOUR NEXT MOVE"
		p.title = "WHAT'S AHEAD" if looking else "CHOOSE YOUR ROUTE"
		p.title_color = UIStyle.SANDSTONE_LIGHT
		p.accent = UIStyle.BURNT
		p.sentence = "Hover a point to see what it is. You choose the next one when you're done here." if looking else "%d route point%s in reach. Hover one to see the climb, click it to choose." % [reach.size(), "" if reach.size() == 1 else "s"] if not reach.is_empty() else ""
		p.section_title = ""
		p.rows = []
		p.refresh()
		_layout()
		return
	var reach := _is_reachable(n.id)
	var visited := expedition.visited.has(n.id)
	p.kicker = "%s  ·  %s  ·  %s" % [expedition.act_label(n.act).to_upper(), expedition.section_label(n).to_upper(), n.kind_name().to_upper()]
	p.accent = MapIcon.colour(n.kind)
	p.slim_art = false
	if n.is_climb():
		_climb_panel(n)
	elif n.kind == MapNode.Kind.SHOP:
		_trader_panel(n)
	elif n.kind == MapNode.Kind.EVENT:
		_event_panel(n)
	else:
		_camp_panel(n, reach)
	if visited:
		p.footer = "You've been here."
	elif reach and looking:
		p.footer = "One of your next stops."
	elif reach:
		var verb := _verb(n)
		p.footer = "Click again or press Enter to %s." % verb if n.id == _selected else "Click to choose this route."
	else:
		p.footer = "Further on." if looking and _lies_ahead(n) else "Out of reach from where you are."
	p.footer_color = UIStyle.CREAM if reach else UIStyle.CREAM_DIM
	p.refresh()
	_fit_node_panel()
	go_button.visible = reach and n.id == _selected and not looking
	go_button.attention = go_button.visible
	if go_button.visible:
		go_button.text = _go_text(n)
		go_button.color = UIStyle.BURNT if n.is_climb() else UIStyle.STAMINA_DEEP
	_layout()
	if go_button.visible and not go_was:
		go_button.pop_in()


## When the route panel turns to another point it slides the last few
## pixels in and brightens, so the change reads (not on the first show).
func _slide_in_node(id: int) -> void:
	if id == _shown_id:
		return
	var first := _shown_id == -3
	_shown_id = id
	if first or not is_inside_tree():
		return
	if _slide_tw and _slide_tw.is_valid():
		_slide_tw.kill()
	_node_slide = 14.0
	node_panel.modulate.a = 0.6
	_slide_tw = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_slide_tw.tween_property(self, "_node_slide", 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tw.tween_property(node_panel, "modulate:a", 1.0, 0.16)


func _verb(n: MapNode) -> String:
	if n.is_climb():
		return "climb"
	match n.kind:
		MapNode.Kind.REST_CAMP:
			return "make camp"
		MapNode.Kind.SHOP:
			return "visit Prue" if expedition.pitch_mode else "visit the trader"
		MapNode.Kind.EVENT:
			return "find out what's there"
	return "open the cache"


func _go_text(n: MapNode) -> String:
	if n.is_climb():
		return "CLIMB"
	match n.kind:
		MapNode.Kind.REST_CAMP:
			return "MAKE CAMP"
		MapNode.Kind.SHOP:
			return "VISIT PRUE" if expedition.pitch_mode else "VISIT TRADER"
		MapNode.Kind.EVENT:
			return "GO AND SEE"
	return "OPEN CACHE"


## Keeps the route panel on screen: drops the picture first, then folds the
## end of a long move list into one line.
func _fit_node_panel() -> void:
	var p := node_panel
	var room := _root.size.y - 84.0 - 30.0
	if room <= 0.0 or p.size.y <= room:
		return
	if p.art_id != &"" and not p.slim_art:
		p.slim_art = true
		p.refresh()
		if p.size.y <= room:
			return
	if p.art_id != &"":
		p.art_id = &""
		p.refresh()
	var folded := 0
	while p.size.y > room and p.rows.size() > 8:
		var last: Array = p.rows[p.rows.size() - 1]
		if int(last[0]) == -2:
			break
		p.rows.remove_at(p.rows.size() - 1)
		if folded > 0:
			p.rows.remove_at(p.rows.size() - 1)  # the old "more moves" line
		folded += 1
		p.rows.append([HudIcon.Kind.MOVE, "... and %d more move%s" % [folded, "" if folded == 1 else "s"], "", UIStyle.CREAM_DIM])
		p.refresh()


func _climb_panel(n: MapNode) -> void:
	var p := node_panel
	if expedition.pitch_mode:
		_pitch_panel(n)
		return
	var route := n.route
	p.title = route.display_name.to_upper()
	p.title_color = UIStyle.GOLD if n.kind == MapNode.Kind.CRUX else UIStyle.SANDSTONE_LIGHT
	var hazards := 0
	var hits := 0
	var stamina := 0
	var grip := 0
	for b in route.beats:
		if b.is_rest():
			stamina -= b.stamina_restore
			grip -= b.grip_restore
		else:
			stamina += b.stamina_cost
			grip += b.grip_cost
			if b.has_hazard():
				# Shifting Seracs: each earlier hit makes this one harder.
				hazards += b.hazard_grip_risk() + CruxRule.escalation(route.rules) * hits
				hits += 1
	if route.beats.size() <= 7:
		if n.kind == MapNode.Kind.CRUX:
			p.art_id = CardArt.pick(&"map_summit", &"hazard")
		elif n.kind == MapNode.Kind.CLIMB:
			p.art_id = CardArt.pick(CardArt.act_art(&"map_climb", n.act), &"start")
		else:
			p.art_id = CardArt.pick(CardArt.act_art(&"map_climb", n.act), &"hazard")
	var tag := "  Hand-made section." if n.is_set_piece else ""
	p.sentence = "%s %s danger.%s" % [route.description, route.danger_label, tag]
	if route.is_major_challenge():
		p.sentence += " Its reward is a tier better."
	p.section_title = "WHAT IT TAKES"
	var rows: Array = [
		[HudIcon.Kind.FLAG, "Points target", UIStyle.thousands(n.target_points), UIStyle.GOLD],
		[HudIcon.Kind.GRIP, "Miss it: slip at the top", "-%d Grip" % n.slip_grip, Color("ff9a7a")],
		[HudIcon.Kind.STAMINA, "Stamina, rests included", "%s" % UIStyle.signed(-stamina), UIStyle.STAMINA],
		[HudIcon.Kind.GRIP, "Grip, rests included", "%s" % UIStyle.signed(-grip), UIStyle.GRIP],
		[HudIcon.Kind.HAZARD, "If every hazard hits", "about %s Grip" % UIStyle.signed(-hazards), Color("ff9a7a")],
		[HudIcon.Kind.SCORE, "Completion bonus", "+%d" % route.completion_points, UIStyle.GOLD],
	]
	if _is_reachable(n.id):
		rows.insert(5, _no_choice_row(n))
	if route.is_major_challenge():
		rows.append([-2, "SPECIAL RULES", "", UIStyle.GOLD])
		for rule in route.rules:
			rows.append([HudIcon.Kind.FLAG, rule.display_name, rule.short_text, UIStyle.GOLD])
	rows.append([-2, "THE ROUTE  ·  %d MOVES" % route.beats.size(), "", UIStyle.SANDSTONE_LIGHT])
	for b in route.beats:
		if b.is_rest():
			rows.append([HudIcon.Kind.REST, b.display_name, "+%d Stamina" % b.stamina_restore, UIStyle.COOL])
		elif b.has_hazard():
			var kw := b.hazard_keyword()
			rows.append([HudIcon.Kind.HAZARD, b.display_name + (" (%s)" % kw if kw != "" else ""), "%s if hit" % b.hit_short(), Color("ff9a7a")])
		elif b.is_difficult:
			rows.append([HudIcon.Kind.DIFFICULT, b.display_name, "%d pts" % b.base_points, UIStyle.SANDSTONE_LIGHT])
		else:
			rows.append([HudIcon.Kind.MOVE, b.display_name, "%d pts" % b.base_points, UIStyle.CREAM])
	p.rows = rows


## What happens if you climb [param n] from here with your build and make
## no choices: the real simulation, from your Grip and Stamina after the
## walk (exact, since the climb has no randomness).
func _no_choice_row(n: MapNode) -> Array:
	var r := no_choice_forecast(expedition, n)
	if r.completed:
		var col := UIStyle.GRIP if r.grip >= 30 else Color("ff9a7a")
		var label := "With no choices you end on" if r.target_met else "No choices (target missed)"
		return [HudIcon.Kind.GRIP, label, "%d Grip" % r.grip, col]
	return [HudIcon.Kind.HAZARD, "With no choices you fall on", String(r.fall_on), UIStyle.BAD.lightened(0.25)]


## Climbs [param n]'s section on a copy of the expedition's state with the
## deck's build and no choices. Returns {completed, grip, stamina, fall_on}.
static func no_choice_forecast(e: ExpeditionState, n: MapNode) -> Dictionary:
	var state := e.make_run_state()
	if e.current_id >= 0:
		state.stamina = mini(state.stamina + e.config.trail_stamina, state.max_stamina)
	var cards := CardManager.new()
	for c in e.deck.build_cards():
		cards.add_card(c)
	var runner := EncounterRunner.new(state, n.route, cards)
	runner.target_points = n.target_points
	runner.target_slip_grip = n.slip_grip
	var result := runner.run_to_end()
	var fall_on := ""
	if not result.completed and not runner.resolutions.is_empty():
		fall_on = runner.resolutions[runner.resolutions.size() - 1].beat.display_name
	if not result.completed and result.slip_grip_lost > 0:
		fall_on = "a slip at the top"
	return {"completed": result.completed, "grip": state.grip, "stamina": state.stamina, "fall_on": fall_on, "target_met": result.target_met}


## A climb in a v0.3 run: the pitch's height, its three bands of rock, the
## mountain's first two moves and what topping it brings.
func _pitch_panel(n: MapNode) -> void:
	var p := node_panel
	var pd := expedition.make_pitch(n)
	p.title = n.title().to_upper()
	p.title_color = UIStyle.GOLD if n.kind == MapNode.Kind.CRUX else UIStyle.SANDSTONE_LIGHT
	if n.kind == MapNode.Kind.CRUX:
		p.art_id = CardArt.pick(&"map_summit", &"hazard")
		p.sentence = "The act's major challenge, with moves of its own. %s" % String(PitchDefinition.crux_moves(n.act)[1])
	elif n.kind == MapNode.Kind.TECHNICAL:
		p.art_id = CardArt.pick(CardArt.act_art(&"map_climb", n.act), &"hazard")
		p.sentence = "A storm pitch: taller, and the mountain hits a quarter harder. Gear waits at the top."
	else:
		p.art_id = CardArt.pick(CardArt.act_art(&"map_climb", n.act), &"start")
		p.sentence = "A pitch of rock. Climb to the top before your Grip runs out."
	p.section_title = "WHAT IT TAKES"
	var rows: Array = [
		[HudIcon.Kind.FLAG, "Height", "%s m" % PitchFormat.metres(pd.height), UIStyle.GOLD],
		[HudIcon.Kind.HAZARD, "The mountain's first move", String(pd.intent(1).text), Color("ff9a7a")],
		[HudIcon.Kind.HAZARD, "Then", String(pd.intent(2).text), Color("ff9a7a")],
	]
	rows.append([-2, "THE ROCK, BOTTOM TO TOP", "", UIStyle.SANDSTONE_LIGHT])
	for run in pd.stretches():
		var where := pd.stretch_where(run)
		var name := pd.band_name(run[0]) + (" (%s)" % where if where != "" else "")
		rows.append([HudIcon.Kind.MOVE, name, "x%s %s moves" % [str(PitchDefinition.BAND_MULT), String(pd.bands[run[0]]).capitalize()], UIStyle.CREAM])
	rows.append([-2, "AT THE TOP", "", UIStyle.SANDSTONE_LIGHT])
	if n.kind != MapNode.Kind.CLIMB:
		rows.append([HudIcon.Kind.SCORE, "Pick a piece of gear", "1 of 3", UIStyle.GOLD])
	rows.append([HudIcon.Kind.SCORE, "Pick a card", "1 of 3", UIStyle.GOLD])
	rows.append([HudIcon.Kind.SCORE, "Supplies", "15, more if you go past", UIStyle.GOLD])
	p.rows = rows


func _camp_panel(n: MapNode, reach: bool) -> void:
	var p := node_panel
	var cfg := expedition.config
	if expedition.pitch_mode:
		_pitch_camp_panel(n, reach)
		return
	p.title = n.kind_name().to_upper()
	p.title_color = UIStyle.COOL if n.kind == MapNode.Kind.REST_CAMP else Color("a9d08a")
	p.art_id = CardArt.pick(&"map_rest" if n.kind == MapNode.Kind.REST_CAMP else &"map_supply", &"rest")
	var g := cfg.rest_camp_grip if n.kind == MapNode.Kind.REST_CAMP else cfg.supply_cache_grip
	var s := cfg.rest_camp_stamina if n.kind == MapNode.Kind.REST_CAMP else cfg.supply_cache_stamina
	if n.kind == MapNode.Kind.REST_CAMP:
		p.sentence = "Pitch the tent, eat and sleep. Recover Grip and Stamina before the climb ahead."
	else:
		p.sentence = "A cache left by an earlier expedition: Supplies, food and dry chalk."
	p.section_title = "WHAT YOU GET"
	var rows: Array = [
		[HudIcon.Kind.GRIP, "Grip", "+%d" % g, UIStyle.GRIP],
		[HudIcon.Kind.STAMINA, "Stamina", "+%d" % s, UIStyle.STAMINA],
	]
	if n.kind == MapNode.Kind.SUPPLY_CACHE and cfg.supply_cache_supplies > 0:
		rows.append([HudIcon.Kind.SCORE, "Supplies, to spend at traders", "+%d" % cfg.supply_cache_supplies, UIStyle.GOLD])
	if reach:
		rows.append([-2, "FROM WHERE YOU ARE (MAX %d)" % expedition.max_grip, "", UIStyle.CREAM_DIM])
		var after_walk := mini(expedition.stamina + cfg.trail_stamina, expedition.max_stamina)
		rows.append([HudIcon.Kind.GRIP, "Grip after", "%d" % mini(expedition.grip + g, expedition.max_grip), UIStyle.GRIP])
		rows.append([HudIcon.Kind.STAMINA, "Stamina after (walk included)", "%d" % mini(after_walk + s, expedition.max_stamina), UIStyle.STAMINA])
	p.rows = rows


## A camp or cache in a v0.3 run: it heals a share of your Grip.
func _pitch_camp_panel(n: MapNode, reach: bool) -> void:
	var p := node_panel
	var camp := n.kind == MapNode.Kind.REST_CAMP
	p.title = n.kind_name().to_upper()
	p.title_color = UIStyle.COOL if camp else Color("a9d08a")
	p.art_id = CardArt.pick(&"map_rest" if camp else &"map_supply", &"rest")
	p.sentence = "Pitch the tent, eat and sleep before the climb ahead." if camp else "A cache left by an earlier expedition: Supplies, food and dry chalk."
	p.section_title = "WHAT YOU GET"
	var share := expedition.pitch_camp_share(n.kind)
	var rows: Array = [[HudIcon.Kind.GRIP, "Grip back", "%d%% of your most" % int(round(share * 100.0)), UIStyle.GRIP]]
	if not camp and expedition.pitch_cache_supplies() > 0:
		rows.append([HudIcon.Kind.SCORE, "Supplies, to spend at Prue's", "+%d" % expedition.pitch_cache_supplies(), UIStyle.GOLD])
	if reach:
		var gain := expedition.camp_gain(n)
		rows.append([-2, "FROM WHERE YOU ARE (MAX %d)" % expedition.max_grip, "", UIStyle.CREAM_DIM])
		rows.append([HudIcon.Kind.GRIP, "Grip after", "%d" % (expedition.grip + int(gain.grip)), UIStyle.GRIP])
	p.rows = rows


func _trader_panel(n: MapNode) -> void:
	var p := node_panel
	if expedition.pitch_mode:
		p.title = "PRUE'S STALL"
		p.title_color = MapIcon.colour(n.kind).lightened(0.2)
		p.art_id = CardArt.pick(&"map_trader", &"rest")
		p.sentence = "Prue and Biscuit, camped on the trail. Spend Supplies on cards and gear."
		p.section_title = "FOR SALE"
		p.rows = [
			[HudIcon.Kind.FLAG, "Three cards, one at half price", "", UIStyle.CREAM],
			[HudIcon.Kind.SCORE, "Cards, by rarity", "%d / %d / %d" % [PitchCardLibrary.PRUE_PRICES.common, PitchCardLibrary.PRUE_PRICES.uncommon, PitchCardLibrary.PRUE_PRICES.rare], UIStyle.GOLD],
			[HudIcon.Kind.FLAG, "Two pieces of gear", "", UIStyle.CREAM],
			[HudIcon.Kind.SCORE, "Gear, by rarity", "%d / %d / %d" % [PitchGear.PRUE_PRICES.common, PitchGear.PRUE_PRICES.uncommon, PitchGear.PRUE_PRICES.rare], UIStyle.GOLD],
			[HudIcon.Kind.SCORE, "Your Supplies", "%d" % expedition.deck.supplies, UIStyle.GOLD],
		]
		return
	p.title = "TRAVELLING TRADER"
	p.title_color = MapIcon.colour(n.kind).lightened(0.2)
	p.art_id = CardArt.pick(&"map_trader", &"rest")
	p.sentence = "A trader camped on the trail. Spend Supplies on new cards or a hot meal. One card is always on sale."
	p.section_title = "FOR SALE"
	p.rows = [
		[HudIcon.Kind.FLAG, "Six cards, two of each kind", "", UIStyle.CREAM],
		[HudIcon.Kind.SCORE, "Common, uncommon, rare", "%d / %d / %d" % TraderStock.CARD_PRICES, UIStyle.GOLD],
		[HudIcon.Kind.SCORE, "One card on sale", "-%d to -%d%%" % [TraderStock.SALE_DISCOUNTS[0], TraderStock.SALE_DISCOUNTS[2]], UIStyle.BAD.lightened(0.3)],
		[HudIcon.Kind.GRIP, "Hot meal: Grip and Stamina", "%d Supplies" % TraderStock.MEAL_PRICE, UIStyle.GRIP],
		[HudIcon.Kind.SCORE, "Sharpen a card to its +", "%d Supplies" % TraderStock.SHARPEN_PRICE, UIStyle.GOLD],
		[HudIcon.Kind.SCORE, "Your Supplies", "%d" % expedition.deck.supplies, UIStyle.GOLD],
	]


func _event_panel(n: MapNode) -> void:
	var p := node_panel
	var visited := expedition.visited.has(n.id)
	var ev := MapEventLibrary.get_event(n.event_id)
	p.title = ev.title.to_upper() if visited and ev != null else "SOMETHING ON THE TRAIL"
	p.title_color = MapIcon.colour(n.kind).lightened(0.35)
	p.art_id = &""
	p.sentence = "You won't know until you get there: a short story and a choice. It might help you or cost you, and some choices are a gamble."
	p.section_title = "WHAT TO EXPECT"
	p.rows = [
		[HudIcon.Kind.FLAG, "Two or three choices", "", UIStyle.CREAM],
		[HudIcon.Kind.SCORE, "Cards, Supplies, Grip or Stamina", "", UIStyle.GOLD],
		[HudIcon.Kind.GRIP, "You can't fall at an event", "Grip stays 1+", UIStyle.GRIP],
		[HudIcon.Kind.STAMINA, "Stamina after the walk", "%d" % mini(expedition.stamina + expedition.config.trail_stamina, expedition.max_stamina), UIStyle.STAMINA],
	]
	if expedition.pitch_mode:
		p.rows[1] = [HudIcon.Kind.SCORE, "Cards, Supplies or Grip", "", UIStyle.GOLD]
		p.rows.remove_at(3)


func show_end() -> void:
	var won := expedition.status == ExpeditionState.Status.WON
	end_panel.kicker = "EXPEDITION OVER"
	end_panel.title = "SUMMIT REACHED" if won else "YOU FELL"
	end_panel.title_color = UIStyle.GOLD if won else UIStyle.BAD
	end_panel.accent = UIStyle.GOLD if won else UIStyle.BAD
	end_panel.art_id = CardArt.pick(&"end_summit" if won else &"end_fall", &"start" if won else &"hazard")
	end_panel.sentence = expedition.end_reason
	end_panel.section_title = "THIS EXPEDITION"
	var cur := expedition.current()
	end_panel.rows = [
		[HudIcon.Kind.SCORE, "Final score", UIStyle.thousands(expedition.score), UIStyle.GOLD],
		[HudIcon.Kind.FLAG, "Sections climbed", str(expedition.sections_climbed), UIStyle.CREAM],
		[HudIcon.Kind.ARROW_UP, "Highest point", "%s, %s" % [expedition.act_label(cur.act), expedition.section_label(cur).to_lower()] if cur else "Base camp", UIStyle.CREAM],
	]
	end_panel.footer = "Press Enter or N to start a new expedition on a new mountain."
	end_panel.refresh()
	if not end_panel.visible and is_inside_tree():
		end_panel.modulate.a = 0.0
		create_tween().tween_property(end_panel, "modulate:a", 1.0, 0.3)
	end_panel.visible = true
	node_panel.visible = false
	_layout()
