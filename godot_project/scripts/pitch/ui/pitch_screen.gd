class_name PitchScreen
extends Control
## The v0.3 climbing screen (scenes/pitch/pitch_screen.tscn). Shows one
## pitch run by PitchRunner and passes the player's choices to it.
##
## Keys: 1-5 (or Q W E R T) pick a card, the same key again or Enter plays
## it; a click plays at once. Space or End turn ends the turn. After the
## pitch, Enter or Continue leaves (signal finished).
##
## Set before adding to the tree: pitch, deck_keys, gear, grip, max_grip,
## fingertips_ready, pitches_topped, act, header texts.
##
## Command line (this scene on its own): --smoke plays a pitch with the bot
## and quits; --capture-pitch=DIR saves screenshots (needs a display).

signal finished(result: PitchResult)

const HAND_KEYS := ["1", "2", "3", "4", "5", "6", "7", "8"]
const HAND_KEYS_ALT := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I]

var pitch: PitchDefinition
var deck_keys: Array = []
var gear: Array = []
var grip: int = 60
var max_grip: int = 60
var fingertips_ready: bool = true
var pitches_topped: int = 0
var act: int = 0
var header_kicker: String = "ACT I · THE LOWER SLOPES"
var header_title: String = "Pitch"
var pause_hint: bool = false
## Play the pitch with the bot (smoke runs, the expedition autopilot).
var auto_play: bool = false
## Seconds between the bot's cards when auto_play (0 = instant).
var auto_delay: float = 0.0
## The first-ever pitch: a coach walks through moves, Brace and End turn.
var guided: bool = false
signal lesson_done
## Route hints (Grade 0, Settings): H or the button shows a good line for
## this turn, numbered on the cards. It stays on until turned off.
var hints_allowed: bool = true
static var hints_shown: bool = false
var _hint_btn: FeelButton
var _hint_bot: PitchBot
## The line as hand indices in play order, its metres and End turn words.
var hint_line: Array[int] = []
var _hint_metres: float = 0.0
var _hint_end: Array[String] = []
var _hint_tip: String = ""

var runner: PitchRunner
var wall: PitchWall
var hand_box: Control
var views: Array[PitchCardView] = []
var selected: int = -1
var busy: bool = false
var done: bool = false
var _stats: PitchPanel
var _intent: PitchPanel
var _rack: PitchPanel
var _count: PitchPanel
var _header: PitchPanel
var _end_btn: FeelButton
var _result: PitchPanel
var _go_btn: FeelButton
var _result_at: float = -10.0
const RESULT_LINE_DELAY := 0.3
const RESULT_LINE_STEP := 0.11
var _veil: ColorRect
var _count_steps: Array = []
var _count_shown: int = 0
var _count_total: float = 0.0
var _count_title: String = ""
var _flash_gear: StringName = &""
var _float_texts: Array = []
## Floating words (+12 m, -5 Grip, Blocked 6, Brace 5) draw on this layer,
## above the panels and the wall, so they're never hidden under them.
var _fx: Control
var _fx_dirty: bool = false
var _shake: float = 0.0
var _grip_shown: float = 60.0
var _last_damage: Dictionary = {}
## The mountain's move while it lands (End turn's half second): the intent
## panel shows the move that hit and what it did, before the next turn's.
var _hit_shown: Dictionary = {}
var _bot: PitchBot
var _end_face: Control
var _coach: PitchPanel
var _spot: Control
## Lesson step (-1 = no lesson or finished).
var lesson_step: int = -1
var _hover_index: int = -1
## Cards played this turn: each card's ching is pitched one step higher
## up a D major pentatonic scale (Orange's ask, 25 Dec 2026).
var _chain: int = 0
const CHAIN_SCALE := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
## When the last card was played and the last count chip landed (for the
## pop effects), in seconds of _time.
var _time: float = 0.0
var _chain_at: float = -10.0
var _chip_at: float = -10.0
var _capture_dir: String = ""
## Feel pass (26 Dec 2026): sparks, the draw and discard piles, the turn
## banner, the stamina gems' pops and the Grip bar's trail.
var _sparks: Array = []
var _draw_pile: PitchPanel
var _discard_pile: PitchPanel
## The cards of either pile, face up (click a pile, or D).
var pile_view: PitchPileView
var _pile_hover: PitchPanel
## Map and Deck at the top. The game opens the map ([signal map_requested]);
## it is hidden where there is no map to look at (above the summit).
var run_buttons: RunButtons
var map_allowed: bool = false
signal map_requested
## A look at the map or the cards asked for while a card is still being
## counted or the mountain is moving: it opens once that has played out,
## so nothing happens out of sight.
var _look_next: Callable = Callable()
var _banner: Dictionary = {}
var _stam_seen: int = -1
var _stam_pops: Dictionary = {}
var _stam_fill_at: float = -10.0
var _grip_trail: float = 60.0
var _grip_flash_at: float = -10.0
var _drag_ready: bool = false
var _drag_view: PitchCardView
var _drag_grab: Vector2 = Vector2.ZERO
var _drag_last: Vector2 = Vector2.ZERO
var _last_turn_banner: int = 0
## Input while a card is still being counted isn't lost (polish pass, 27 Dec
## 2026): the clicked cards wait here and play one after another, the count
## in hand hurries, and END_NEXT at the end of the line ends the turn.
var _queue: Array = []
const END_NEXT := &"end"
## True from End turn until the next hand is dealt.
var _ending: bool = false
## Seconds the result ignores clicks and keys, so the click that played the
## last card can't also skip it.
const RESULT_GUARD := 0.35
## The turn banner: seconds in, on screen until, and out.
const BANNER_IN := 0.2
const BANNER_HOLD := 0.85
const BANNER_OUT := 0.2
const DRAW_PILE_AT := Vector2(34, 0)
const PILE_SIZE := Vector2(104, 140)
## End turn sits bottom right, just above the discard pile (Orange's
## playtest, 27 Dec 2026: it was in an awkward spot under the Grip panel).
const END_SIZE := Vector2(214, 92)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_parse_cmdline()
	if pitch == null:
		# On its own: an Act II pitch with a mid-run Hum deck.
		act = 1
		pitch = PitchDefinition.make(86.0, act, 7)
		deck_keys = PitchCardLibrary.starter_deck(&"hum") + ["quick_feet", "flash+", "send_it", "clip_in", "read_the_route"]
		gear = [&"chalk_bag", &"crimp_tape", &"ice_axe"]
		grip = 44
		header_kicker = "ACT II · THE GLACIER · PITCH 3 OF 6"
		header_title = "The Blue Corner"
	runner = PitchRunner.new()
	runner.setup(pitch, deck_keys, gear, grip, max_grip, fingertips_ready, pitches_topped)
	_grip_shown = grip
	_grip_trail = grip
	_build()
	resized.connect(_relayout)
	runner.start()
	_music_build()
	if guided:
		# The lesson needs a move and a Brace card in the first hand.
		_lesson_hand()
		# The first hit is one Chalk Up can block, so Brace shows SAFE.
		var first := pitch.intent(1)
		if int(first.damage) > 5:
			first.damage = 5
			first.text = "Rockfall 5"
		lesson_step = 0
	_refresh_hand()
	if not _fast() and _capture_dir == "":
		_intro()
	_show_turn_banner()
	PitchAudio.play_music(("music/challenge_act%d" if pitch.is_crux else "music/climb_act%d") % (act + 1))
	if auto_play:
		_bot = PitchBot.new(PitchBot.Style.SKILLED, pitch.seed)
		_autoplay.call_deferred()
	elif _capture_dir != "":
		_capture.call_deferred()


## Screenshots for reports: a turn, a card's preview, a move's count, the
## mountain's hit and the result.
func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var shot := func(name: String) -> void:
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_capture_dir.path_join(name + ".png"))
	await shot.call("1_turn_start")
	var bot := PitchBot.new(PitchBot.Style.SKILLED, 3)
	var plan := bot.best_plan(runner)
	var first := -1
	for j in runner.hand.size():
		if not plan.is_empty() and runner.hand[j].key() == plan[-1]:
			first = j
	if first >= 0:
		selected = first
		_update_cards()
		views[first].set_lift(1.0)
		await shot.call("2_card_preview")
	selected = -1
	for key in plan:
		for j in runner.hand.size():
			if runner.hand[j].key() == key and runner.can_play(j):
				await play_card(j)
				break
	await shot.call("3_move_count")
	if not runner.is_over():
		await end_turn()
		await shot.call("4_after_the_hit")
	while not runner.is_over():
		var p2 := bot.best_plan(runner)
		for key in p2:
			for j in runner.hand.size():
				if runner.hand[j].key() == key and runner.can_play(j):
					await play_card(j)
					break
		if not runner.is_over():
			await end_turn()
	await shot.call("5_result")
	get_tree().quit(0)


func _parse_cmdline() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-pitch="):
			_capture_dir = a.get_slice("=", 1)
		if a == "--smoke":
			auto_play = true
			finished.connect(func(r: PitchResult) -> void:
				print("pitch smoke: %s %s m in %d turns, Grip %d -> %d" % ["TOPPED" if r.topped else "FELL", PitchFormat.metres(r.metres), r.turns, r.grip_before, r.grip_after])
				get_tree().quit(0))


# ---- Layout ------------------------------------------------------------------

func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = ScreenArt.act_backdrop(act)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.55, 0.55, 0.62)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.05, 0.07, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var W := size.x
	_header = PitchPanel.make(self, Rect2(24, 12, 560, 52), _paint_header)
	wall = PitchWall.new()
	wall.position = Vector2(326, 64)
	wall.size = Vector2(300, 380)
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wall)
	wall.set_pitch(pitch)
	_stats = PitchPanel.make(self, Rect2(24, 70, 280, 382), _paint_stats)
	_intent = PitchPanel.make(self, Rect2(W - 624, 64, 600, 120), _paint_intent)
	_rack = PitchPanel.make(self, Rect2(W - 624, 196, 600, 128), _paint_rack)
	_count = PitchPanel.make(self, Rect2(W - 624, 332, 600, 120), _paint_count)
	# End turn: the shared plaque, coloured by what ending now does, with
	# its own face (icon, state, numbers) painted on top.
	_end_btn = FeelButton.make("", FeelButton.Tone.CUSTOM, "", END_SIZE)
	_end_btn.face_only = true
	_end_btn.pressed.connect(request_end_turn)
	add_child(_end_btn)
	_end_face = Control.new()
	_end_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_face.draw.connect(func() -> void: _paint_end_face(_end_face))
	_end_btn.add_child(_end_face)
	_end_face.position = Vector2.ZERO
	_end_face.size = _end_btn.size
	_end_btn.button_down.connect(_end_face.queue_redraw)
	_end_btn.button_up.connect(_end_face.queue_redraw)
	hand_box = Control.new()
	hand_box.position = Vector2(0, size.y - 250)
	hand_box.size = Vector2(W, 250)
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_box)
	# The draw pile (bottom left) the hand is dealt from, and the discard
	# pile (bottom right) played and swept cards go to. Click one to see its
	# cards.
	_draw_pile = PitchPanel.make(self, Rect2(Vector2.ZERO, PILE_SIZE), func(ci: Control) -> void: _paint_pile(ci, true))
	_discard_pile = PitchPanel.make(self, Rect2(Vector2.ZERO, PILE_SIZE), func(ci: Control) -> void: _paint_pile(ci, false))
	for p in [_draw_pile, _discard_pile]:
		var pile: PitchPanel = p
		pile.mouse_filter = Control.MOUSE_FILTER_STOP
		pile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pile.pivot_offset = PILE_SIZE * 0.5
		pile.mouse_entered.connect(func() -> void:
			_pile_hover = pile
			UIFeel.pop(pile, 0.05, 0.18)
			PitchAudio.sfx("card_hover", 0.9, -8.0, 0.04)
			pile.queue_redraw())
		pile.mouse_exited.connect(func() -> void:
			if _pile_hover == pile:
				_pile_hover = null
			pile.queue_redraw())
		pile.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				open_cards(PitchPileView.Pile.DRAW if pile == _draw_pile else PitchPileView.Pile.DISCARD)
				pile.accept_event())
	_place_corners()
	_result = PitchPanel.make(self, Rect2(W * 0.5 - 300, 150, 600, 340), _paint_result)
	_result.visible = false
	_result.z_index = 50
	_result.pivot_offset = _result.size * 0.5
	_go_btn = FeelButton.make("Go on", FeelButton.Tone.PRIMARY, "Enter", Vector2(240, 52))
	_go_btn.position = Vector2(_result.size.x * 0.5 - 120, _result.size.y - 70)
	_go_btn.attention = true
	_go_btn.pressed.connect(_leave_by_input)
	_result.add_child(_go_btn)
	# A dim veil under the result, so the half-empty panels behind it recede.
	_veil = ColorRect.new()
	_veil.color = Color(0.04, 0.03, 0.05, 0.55)
	_veil.size = size
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.z_index = 49
	_veil.visible = false
	add_child(_veil)
	_spot = Control.new()
	_spot.size = size
	_spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spot.z_index = 40
	_spot.draw.connect(func() -> void: _paint_spot(_spot))
	add_child(_spot)
	_hint_btn = FeelButton.make("", FeelButton.Tone.GOOD, "H", Vector2(250, 44))
	_hint_btn.position = Vector2(W - 274, 12)
	_hint_btn.font_px = 15
	_hint_btn.pressed.connect(toggle_hint)
	add_child(_hint_btn)
	run_buttons = RunButtons.new()
	run_buttons.map_btn.visible = map_allowed
	run_buttons.map_pressed.connect(request_map)
	run_buttons.deck_pressed.connect(open_cards.bind(PitchPileView.Pile.DECK))
	add_child(run_buttons)
	run_buttons.place(W - 24)
	_coach = PitchPanel.make(self, Rect2(W - 624, 332, 600, 120), _paint_coach)
	_coach.z_index = 41
	_coach.visible = false
	_fx = Control.new()
	_fx.size = size
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.z_index = 45
	_fx.draw.connect(func() -> void: _paint_floats(_fx))
	add_child(_fx)
	pile_view = PitchPileView.new()
	pile_view.z_index = 60
	add_child(pile_view)


## Shows your whole deck, the draw pile or the discard, face up.
func open_cards(which: PitchPileView.Pile) -> void:
	_look(func() -> void: pile_view.open(runner, deck_keys, which))


## Asks the game to show the map, to look at only.
func request_map() -> void:
	if map_allowed:
		_look(func() -> void: map_requested.emit())


## True while a card is being counted, one waits in line or the mountain moves.
func in_motion() -> bool:
	return busy or _ending or not _queue.is_empty()


func _look(open: Callable) -> void:
	if done or pile_view.is_open():
		return
	_cancel_drag()
	if in_motion():
		_look_next = open
	else:
		open.call()


## Map and Deck sit left of the good-line button, or in its place.
func _place_run_buttons() -> void:
	run_buttons.place(size.x - (24.0 + _hint_btn.size.x + 8.0 if _hint_btn.visible else 24.0))


## The draw pile bottom left; the discard bottom right with End turn just
## above it.
func _place_corners() -> void:
	var y := size.y - PILE_SIZE.y - 14.0
	_draw_pile.position = Vector2(28, y)
	_end_btn.position = Vector2(size.x - END_SIZE.x - 22, y - END_SIZE.y - 2)
	_discard_pile.position = Vector2(_end_btn.position.x + (END_SIZE.x - PILE_SIZE.x) * 0.5, y)


## The window changed shape (fullscreen, another resolution): the right-hand
## panels, the hand, the piles and the result go to their new places.
func _relayout() -> void:
	if _result == null or _fx == null:
		return
	var W := size.x
	_intent.position.x = W - 624
	_rack.position.x = W - 624
	_count.position.x = W - 624
	_coach.position.x = W - 624
	_hint_btn.position.x = W - 274
	_place_run_buttons()
	hand_box.position = Vector2(0, size.y - 250)
	hand_box.size = Vector2(W, 250)
	_place_corners()
	_result.position = Vector2(W * 0.5 - 300, 150)
	for full in [_veil, _spot, _fx]:
		full.size = size
	for i in views.size():
		_move_home(views[i], _hand_slot(i, views.size()), 0.0)


# ---- Hand --------------------------------------------------------------------

## Where hand card [param i] of [param n] sits and how it tilts: a gentle
## fan, the middle card highest, each one turned a little more toward the
## edges (like a hand of cards held up).
func _hand_slot(i: int, n: int) -> Array:
	var cw := PitchCardView.SIZE.x
	var gap := 2.0
	if n > 5:
		gap = maxf(-60.0, (720.0 - n * cw) / float(n - 1))
	# Centred between the draw pile and the End turn plaque.
	var mid := (28.0 + PILE_SIZE.x + size.x - END_SIZE.x - 22.0) * 0.5
	var x0 := mid - (n * cw + (n - 1) * gap) * 0.5
	var t := float(i) - float(n - 1) * 0.5
	var y := 2.0 + t * t * 2.0
	return [Vector2(x0 + i * (cw + gap), y), deg_to_rad(2.6 * t)]


func _refresh_hand() -> void:
	# The cards that stay keep their views (so a hover or a pick isn't lost
	# and nothing blinks) and slide to their new place; new ones are dealt in
	# from the draw pile.
	var picked: PitchCard = views[selected].card if selected >= 0 and selected < views.size() else null
	var stay := {}
	for v in views:
		stay[v.card] = v
	views.clear()
	selected = -1
	_hover_index = -1
	var n := runner.hand.size()
	var animate := not _fast()
	var dealt := 0
	var from_pile := _draw_pile.position + PILE_SIZE * 0.5 - PitchCardView.SIZE * 0.5 - hand_box.position if _draw_pile != null else Vector2(-PitchCardView.SIZE.x, 120)
	for i in n:
		var c := runner.hand[i]
		var slot := _hand_slot(i, n)
		var v: PitchCardView = stay.get(c)
		if v != null and v.in_hand and not v.loose:
			stay.erase(c)
			v.key_text = HAND_KEYS[i] if i < HAND_KEYS.size() else ""
			_move_home(v, slot, 0.16 if animate else 0.0)
			hand_box.move_child(v, -1)
			views.append(v)
			if c == picked:
				selected = i
			if v.hovered:
				_hover_index = i
			continue
		v = PitchCardView.new().setup(c, HAND_KEYS[i] if i < HAND_KEYS.size() else "")
		v.home = slot[0]
		v.fan_angle = slot[1]
		v.rotation = slot[1]
		v.pivot_offset = Vector2(PitchCardView.SIZE.x * 0.5, PitchCardView.SIZE.y)
		v.zoom = 0.1
		v.in_hand = true
		v.draggable = true
		v.position = v.home
		v.pressed.connect(_on_card_pressed)
		v.hover_changed.connect(_on_card_hover)
		v.drag_started.connect(_on_drag_started)
		v.drag_moved.connect(_on_drag_moved)
		v.drag_released.connect(_on_drag_released)
		hand_box.add_child(v)
		views.append(v)
		if animate:
			# Dealt from the draw pile, one after another, turning over into
			# place.
			v.slide_from(from_pile, 0.06 * dealt, 0.3)
			v.deal = 0.45
			v.rotation = -0.5
			v.create_tween().tween_property(v, "deal", 1.0, 0.3).set_delay(0.06 * dealt).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			dealt += 1
	for v in stay.values():
		v.queue_free()
	_open_round_hover()
	if animate and dealt > 0:
		PitchAudio.sfx("card_draw", 1.0, -10.0, 0.08)
		if _draw_pile != null:
			UIFeel.pop(_draw_pile, 0.08, 0.2)
	if _draw_pile != null:
		_draw_pile.queue_redraw()
		_discard_pile.queue_redraw()
	if pile_view != null:
		pile_view.sync()
	_compute_hint()
	_update_cards()


## Gives a hand card its place in the fan, sliding there over [param time].
func _move_home(v: PitchCardView, slot: Array, time: float) -> void:
	var from := v.home + v.slide
	var moved := v.home.distance_to(slot[0]) > 0.5
	v.home = slot[0]
	v.fan_angle = slot[1]
	if moved and time > 0.0:
		v.slide_from(from, 0.0, time)
	elif moved:
		v.slide = Vector2.ZERO


## The cards left in the hand slide together at once when one is played,
## and take their new keys, so the next one can be picked straight away.
func _close_gap() -> void:
	var n := views.size()
	for i in n:
		var v := views[i]
		v.key_text = HAND_KEYS[i] if i < HAND_KEYS.size() else ""
		v.set_nudge(0.0)
		_move_home(v, _hand_slot(i, n), 0.18)


## True when the screen plays with no waits (the autopilot at full speed).
func _fast() -> bool:
	return auto_play and auto_delay <= 0.0


## The played card flies from the hand to what it acts on (a move to Jeff
## on the wall, a Brace or a skill to your stats, a power to its line) and
## fades there, so a play reads as the card doing something.
func _fly_card(v: PitchCardView, c: PitchCard) -> void:
	var from := v.global_position - global_position
	var rot := v.rotation
	var sc := v.scale
	v.get_parent().remove_child(v)
	add_child(v)
	v.in_hand = false
	v.loose = true
	v.queued = 0
	v.dragging = false
	v.z_index = 44
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Keep it exactly where it was on screen while the pivot moves to its centre.
	v.pivot_offset = PitchCardView.SIZE * 0.5
	v.rotation = rot
	v.scale = sc
	v.position = from
	var target := Vector2(140, 240)
	var col := UIStyle.COOL
	if c.kind == PitchCard.Kind.MOVE:
		target = wall.position + Vector2(wall.jeff_x(), wall.y_of(runner.height))
		col = UIStyle.GOLD
	elif c.kind == PitchCard.Kind.POWER:
		target = Vector2(140, 360)
		col = UIStyle.MOMENTUM
	var to := target - PitchCardView.SIZE * 0.5
	var tw := v.create_tween()
	# Picked up: it straightens and grows for a beat, then flies.
	tw.set_parallel(true)
	tw.tween_property(v, "scale", Vector2.ONE * 1.14, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, "rotation", 0.0, 0.08)
	tw.tween_property(v, "position", v.position + Vector2(0, -18), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().set_parallel(true)
	tw.tween_property(v, "position", to, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(v, "scale", Vector2.ONE * 0.3, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(v, "rotation", deg_to_rad(randf_range(-12.0, 12.0)), 0.26)
	tw.tween_property(v, "modulate:a", 0.0, 0.1).set_delay(0.18)
	tw.chain().tween_callback(func() -> void:
		_burst(target, col, 14, 190.0)
		if _discard_pile != null:
			_discard_pile.queue_redraw())
	tw.tween_callback(v.queue_free)


## At End turn the cards left in the hand are swept off to the discard
## (off the bottom right) as the mountain moves.
func _sweep_hand() -> void:
	var k := 0
	var to := _discard_pile.position + PILE_SIZE * 0.5 - PitchCardView.SIZE * 0.5 - hand_box.position if _discard_pile != null else Vector2(size.x + 40, 160)
	for v in views:
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.in_hand = false
		v.loose = true
		v.pivot_offset = PitchCardView.SIZE * 0.5
		var tw := v.create_tween().set_parallel(true)
		tw.tween_property(v, "position", to, 0.3).set_delay(0.04 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(v, "scale", Vector2.ONE * 0.5, 0.3).set_delay(0.04 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(v, "rotation", deg_to_rad(8.0 + 4.0 * k), 0.3).set_delay(0.04 * k)
		tw.tween_property(v, "modulate:a", 0.0, 0.12).set_delay(0.04 * k + 0.2)
		k += 1
	if _discard_pile != null and k > 0:
		var pile := _discard_pile
		get_tree().create_timer(0.3 + 0.04 * k).timeout.connect(func() -> void:
			if is_instance_valid(pile):
				UIFeel.pop(pile, 0.1, 0.25)
				pile.queue_redraw())


func _update_cards() -> void:
	for i in views.size():
		var v := views[i]
		v.playable = runner.can_play(i) and not _ending and not done
		v.reason = runner.why_not(i)
		v.selected = i == selected
		v.live_metres = runner.score_move(v.card).metres if v.card.kind == PitchCard.Kind.MOVE else -1.0
		v.glow_playable = v.playable and lesson_step < 0
		v.queue_redraw()
	_update_ghost()
	_stats.queue_redraw()
	_intent.queue_redraw()
	_rack.queue_redraw()
	_header.queue_redraw()
	_end_btn.disabled = _ending or done
	_hint_btn.visible = hints_allowed and lesson_step < 0 and not done
	_place_run_buttons()
	_hint_btn.text = ("Hide the line" if hints_shown else "Show a good line")
	for k in views.size():
		views[k].hint_step = (hint_line.find(k) + 1) if hint_on() and not busy else 0
		views[k].queued = _queue.find(views[k].card) + 1
	_style_end_button()
	_end_face.queue_redraw()
	_coach.visible = lesson_step >= 0 and not done
	_count.visible = not _coach.visible
	_coach.queue_redraw()
	_spot.queue_redraw()
	_count.queue_redraw()


func _on_card_hover(v: PitchCardView, on: bool) -> void:
	_hover_index = views.find(v) if on else (-1 if views.find(v) == _hover_index else _hover_index)
	_open_round_hover()
	_update_ghost()
	_count.queue_redraw()


## The hand opens round the card under the pointer.
func _open_round_hover() -> void:
	for k in views.size():
		if views[k].dragging:
			continue
		var push := 0.0
		if _hover_index >= 0 and k != _hover_index:
			push = (-1.0 if k < _hover_index else 1.0) * (18.0 if absi(k - _hover_index) == 1 else 10.0)
		views[k].set_nudge(push)


func _update_ghost() -> void:
	var i := selected if selected >= 0 else _hover_index
	if i >= 0 and i < runner.hand.size() and runner.can_play(i) and not busy:
		var pv := runner.preview_play(i)
		wall.ghost = float(pv.get("height", runner.height))
	else:
		wall.ghost = -1.0


# ---- Drag to play ----------------------------------------------------------------

## A card picked up out of the hand follows the pointer; let go above the
## hand to play it, anywhere else and it drops back into place.
func _on_drag_started(v: PitchCardView) -> void:
	if _ending or done:
		v.drop()
		return
	_drag_view = v
	_drag_grab = v.grab_offset()
	_drag_last = get_global_mouse_position()
	v.set_lift(1.0)
	v.z_index = 30
	v.scale = Vector2.ONE * 1.06
	selected = views.find(v)
	_hover_index = selected
	PitchAudio.sfx("card_pickup", 1.0, -8.0)
	_update_cards()
	for k in views.size():
		if views[k] != v:
			views[k].set_nudge(0.0)


func _on_drag_moved(v: PitchCardView, at: Vector2) -> void:
	if v != _drag_view:
		return
	v.global_position = at - _drag_grab
	# It leans into the way it's moving.
	var vx := at.x - _drag_last.x
	_drag_last = at
	v.rotation = lerpf(v.rotation, clampf(vx * 0.02, -0.35, 0.35), 0.35)
	var was := _drag_ready
	_drag_ready = at.y < hand_box.global_position.y - 10.0
	if _drag_ready != was:
		var i := views.find(v)
		if _drag_ready and i >= 0 and runner.can_play(i):
			PitchAudio.sfx("card_hover", 1.2, -6.0)
	_fx_dirty = true
	if _fx != null:
		_fx.queue_redraw()


func _on_drag_released(v: PitchCardView, _at: Vector2) -> void:
	if v != _drag_view:
		return
	_drag_view = null
	var i := views.find(v)
	var ready := _drag_ready
	_drag_ready = false
	_fx_dirty = true
	var from := v.position
	if ready and i >= 0:
		play_card(i)  # refused: says why and shakes
		if v.loose or done:
			return  # it's on its way to the wall
	# Back into its place in the fan (to wait its turn, if another card is
	# still being counted).
	selected = -1
	v.set_lift(0.0)
	v.z_index = 0
	v.slide_from(from, 0.0, 0.22)
	_update_cards()


## Lets go of a card in the hand (End turn, or the pitch is over).
func _cancel_drag() -> void:
	if _drag_view != null and is_instance_valid(_drag_view):
		_drag_view.drop()
	_drag_view = null
	_drag_ready = false
	_fx_dirty = true


## The wall lights up while a card is held over it, as the place to drop it.
func _paint_drop_zone(ci: Control) -> void:
	if _drag_view == null or not is_instance_valid(_drag_view):
		return
	var i := views.find(_drag_view)
	var ok := i >= 0 and runner.can_play(i)
	var r := Rect2(wall.position - Vector2(10, 10), wall.size + Vector2(20, 20))
	var col := UIStyle.GOLD if ok else UIStyle.BAD
	var a := 0.9 if _drag_ready else 0.35
	ci.draw_style_box(UIStyle.box(Color(col, 0.08 if _drag_ready else 0.0), 16, Color(col, a), 3), r)
	var msg := ("Let go to play" if _drag_ready else "Drag up to play") if ok else runner.why_not(i)
	UIStyle.draw_text_centered(ci, UIStyle.display_font(800), Vector2(r.get_center().x, r.end.y + 20), msg, 18, Color(col, a), 5)


func _on_card_pressed(v: PitchCardView) -> void:
	var i := views.find(v)
	if i < 0:
		return
	play_card(i)


## The pitch for the [param n]th card of a turn (0 = the first): one step
## up the scale per card, so a long turn climbs like a run of notes.
static func chain_pitch(n: int) -> float:
	return pow(2.0, float(CHAIN_SCALE[clampi(n, 0, CHAIN_SCALE.size() - 1)]) / 12.0)


## Puts hand card [param i] in line to play when the count in hand is done.
func _queue_card(i: int) -> void:
	if _ending or done or i < 0 or i >= runner.hand.size() or END_NEXT in _queue:
		return
	var c := runner.hand[i]
	if c in _queue:
		return
	# What the cards ahead of it in the line will have spent by then.
	var ahead := 0
	for q in _queue:
		ahead += q.cost - int(q.fx.get("stamina", 0))
	if c.kind == PitchCard.Kind.STATUS or c.cost > runner.stamina - ahead:
		_refuse(i, runner.why_not(i) if not runner.can_play(i) else "Not enough Stamina after the cards ahead of it.")
		return
	_queue.append(c)
	selected = -1
	PitchAudio.sfx("card_pickup", 1.1, -8.0)
	_update_cards()


## The next thing in line, once a card's count is done.
func _play_next() -> void:
	if _queue.is_empty() or busy or done:
		return
	var q: Variant = _queue.pop_front()
	if q is StringName:
		_queue.clear()
		end_turn()
		return
	var i := runner.hand.find(q)
	if i >= 0 and runner.can_play(i):
		play_card(i)
	else:
		# The line no longer works out (a card changed what's left): stop it.
		_queue.clear()
		if i >= 0:
			_refuse(i, runner.why_not(i))
		_update_cards()


## A card that can't be played now shakes its head and says why.
func _refuse(i: int, why: String) -> void:
	PitchAudio.sfx("ui_back", 1.0, -6.0)
	if i < views.size():
		views[i].deny()
		_float(views[i].global_position + Vector2(20, -10) - global_position, why, UIStyle.BAD)


## End turn from the button or Space: at once, or as soon as the card
## being counted is done.
func request_end_turn() -> void:
	if done or _ending:
		return
	if busy:
		if END_NEXT not in _queue:
			_queue.append(END_NEXT)
			PitchAudio.sfx("card_pickup", 0.9, -8.0)
			_end_face.queue_redraw()
		return
	end_turn()


## Waits [param sec], or only a moment when something is waiting in line.
func _beat(sec: float) -> void:
	await get_tree().create_timer(minf(sec, 0.03) if not _queue.is_empty() else sec, false).timeout


func play_card(i: int) -> void:
	if done:
		return
	if busy:
		_queue_card(i)
		return
	if not runner.can_play(i):
		_refuse(i, runner.why_not(i))
		return
	busy = true
	# The turn banner gets out of the way of the play.
	if not _banner.is_empty() and float(_banner.t) < BANNER_HOLD:
		_banner.t = BANNER_HOLD
	selected = -1
	_hover_index = -1
	var c := runner.hand[i]
	PitchAudio.sfx("card_drop_play", randf_range(0.97, 1.03), -8.0)
	var cp := chain_pitch(_chain)
	PitchAudio.sfx("card_ching", cp, -2.0)
	_chain += 1
	_chain_at = _time
	_shake = maxf(_shake, minf(0.3, 0.05 * _chain))
	_music_build()
	if _chain == 4:
		PitchAudio.sfx("chain_peak", 1.0, -4.0)
	if i < views.size():
		var flown := views[i]
		views.remove_at(i)
		if _fast():
			flown.queue_free()
		else:
			_fly_card(flown, c)
			_close_gap()
	var rec := runner.play(i)
	_update_cards()
	await _present_play(rec, c)
	busy = false
	_lesson_after_play(c)
	_refresh_hand()
	if runner.topped:
		await _finish()
	else:
		_play_next()


func _present_play(rec: Dictionary, c: PitchCard) -> void:
	_grip_shown = runner.grip
	_grip_trail = maxf(_grip_trail, runner.grip)
	if c.kind == PitchCard.Kind.MOVE:
		_count_title = c.display_title()
		_count_steps = rec.steps
		_count_shown = 0
		_count_total = 0.0
		var fast := auto_play and auto_delay <= 0.0
		# A long rack counts faster, so a late move takes no longer to land
		# than an early one takes to read.
		var step_time := minf(0.09, 0.56 / maxf(1.0, _count_steps.size()))
		for k in _count_steps.size():
			_count_shown = k + 1
			_flash_gear = _count_steps[k].get("gear", &"")
			_count_sound(_count_steps[k], k)
			_chip_at = _time
			_count.queue_redraw()
			_rack.queue_redraw()
			if not fast:
				await _beat(step_time)
		_count_total = rec.metres
		_flash_gear = &""
		_count.queue_redraw()
		_rack.queue_redraw()
		PitchAudio.sfx("metres_land", 1.0, -3.0)
		match c.tag:
			&"crimp":
				PitchAudio.sfx("grab_crimp", randf_range(0.95, 1.08), -3.0)
			&"dyno":
				PitchAudio.sfx("grab_dyno", randf_range(0.95, 1.05), -3.0)
			_:
				PitchAudio.sfx("grab_rock", randf_range(0.9, 1.1), -4.0)
		if c.fx.has("flow_add"):
			PitchAudio.sfx("flow_up", chain_pitch(_chain - 1), -6.0)
		wall.climb_to(runner.height, 0.0 if fast else 0.4)
		var big: bool = float(rec.metres) >= pitch.height * 0.5
		if big:
			_shake = 0.5
			PitchAudio.sfx("combo_big", 1.0, -4.0)
		# Left of Jeff on the rock, so the number isn't drawn over him.
		# Kept low enough that, rising, it stays inside the wall (not the header).
		_float(Vector2(wall.position.x + 52, maxf(wall.position.y + wall.y_of(runner.height) - 8, wall.position.y + 96)), "+%s m" % PitchFormat.metres(rec.metres), UIStyle.GOLD, 28 if big else 22)
		# Chalk dust where Jeff's hand lands, more for a bigger move.
		_burst(wall.position + Vector2(wall.jeff_x(), wall.y_of(runner.height)), UIStyle.CREAM, 10 + mini(20, int(rec.metres)), 150.0 + 6.0 * float(rec.metres))
		if not fast:
			await _beat(0.22)
	else:
		var msg := c.display_title()
		if c.fx.has("brace") or c.fx.has("brace_mult") or c.fx.has("brace_missing"):
			msg = "Brace %d" % runner.brace
			PitchAudio.sfx("brace_set", 1.0, -3.0)
		elif c.fx.has("pace"):
			msg = "Pace +%d" % runner.pace
			PitchAudio.sfx("pace_up", 1.0, -4.0)
		elif c.fx.has("heal"):
			msg = "+%d Grip" % int(c.fx.heal)
			PitchAudio.sfx("grip_restored", 1.0, -4.0)
		elif c.kind == PitchCard.Kind.POWER:
			msg = "%s: all pitch" % c.display_title()
			PitchAudio.sfx("card_upgrade", 1.0, -4.0)
		elif c.fx.has("draw"):
			PitchAudio.sfx("card_draw", 1.0, -6.0)
		# Beside the number it changed, not over it.
		var at := Vector2(182, 244)
		if c.fx.has("pace") and not c.fx.has("brace"):
			at.y = 286
		elif c.fx.has("heal"):
			at.y = 166
		_float(at, msg, UIStyle.COOL, 20)
		_burst(Vector2(110, 240), UIStyle.COOL if not c.fx.has("heal") else UIStyle.GOOD, 12, 140.0)
		if not (auto_play and auto_delay <= 0.0):
			await _beat(0.15)


## One step of a move's count: a chip click for the base and additions
## (a carabiner clink when gear adds), a ching for multipliers, and a
## shimmer when the move matches the rock. Each rises with the step and
## with the card's place in the turn.
func _count_sound(step: Dictionary, k: int) -> void:
	var base := chain_pitch(maxi(0, _chain - 1))
	var up := base * (1.0 + 0.06 * k)
	var label := String(step.get("label", ""))
	if step.op == "x":
		if pitch != null and label == pitch.band_name(pitch.band_index(runner.height)):
			PitchAudio.sfx("terrain_bonus", base, -4.0)
		else:
			PitchAudio.sfx("score_mult_hit", up, -6.0)
	elif step.get("gear", &"") != &"":
		PitchAudio.sfx("gear_clink", up, -5.0)
	else:
		PitchAudio.sfx("score_tick", up, -4.0)


func end_turn() -> void:
	if busy or done or runner.is_over():
		return
	busy = true
	_ending = true
	_queue.clear()
	_cancel_drag()
	selected = -1
	_update_cards()
	if not _fast():
		_sweep_hand()
	var rec := runner.end_turn()
	_last_damage = rec
	var dmg := int(rec.get("damage", 0))
	var blocked := int(rec.get("blocked", 0))
	var fast := auto_play and auto_delay <= 0.0
	var it: Dictionary = rec.get("intent", {})
	_chain = 0
	_music_build()
	PitchAudio.sfx("turn_end", 1.0, -4.0)
	match int(it.get("kind", 0)):
		PitchDefinition.IntentKind.GUST, PitchDefinition.IntentKind.WHITEOUT:
			PitchAudio.sfx("wind_gust", 0.9 if int(it.get("kind", 0)) == PitchDefinition.IntentKind.WHITEOUT else 1.0, -3.0)
		PitchDefinition.IntentKind.SERAC:
			PitchAudio.sfx("ice_crack", 0.8, -2.0)
		PitchDefinition.IntentKind.BLOCK:
			PitchAudio.sfx("rockfall", 0.75, -1.0)
		_:
			PitchAudio.sfx("rockfall", 1.0, -3.0)
	if blocked > 0:
		PitchAudio.sfx("brace_block", 1.0, -2.0 if dmg == 0 else -7.0)
	if dmg > 0:
		_shake = 0.35 + minf(0.5, dmg / 30.0)
		PitchAudio.sfx("grip_lost", 1.0, -3.0)
		_float(Vector2(170, 164), "-%d Grip" % dmg, UIStyle.BAD, 28)
		_grip_flash_at = _time
		_burst(_stats.position + Vector2(16 + (_stats.size.x - 32) * clampf(float(runner.grip) / max_grip, 0.0, 1.0), 47), UIStyle.BAD, 16, 200.0)
		# The lost Grip shows as a pale chunk that drains away after a beat.
		var tr := create_tween()
		tr.tween_interval(0.0 if fast else 0.45)
		tr.tween_property(self, "_grip_trail", float(runner.grip), 0.0 if fast else 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	elif blocked > 0:
		_float(Vector2(182, 246), "Blocked %d" % blocked, UIStyle.COOL, 20)
		_burst(Vector2(110, 240), UIStyle.COOL, 18, 220.0)
	if dmg <= 0:
		_grip_trail = float(runner.grip)
	if rec.get("fingertips", false):
		PitchAudio.sfx("fingertips", 1.0, -2.0)
		_float(Vector2(size.x * 0.5 - 120, 140), "FINGERTIPS! Hanging on with %d Grip" % runner.grip, UIStyle.GOLD, 24)
	var tw := create_tween()
	tw.tween_property(self, "_grip_shown", float(runner.grip), 0.0 if fast else 0.4)
	tw.tween_callback(_stats.queue_redraw)
	if not fast:
		_hit_shown = {"intent": it, "damage": dmg, "blocked": blocked, "fingertips": rec.get("fingertips", false)}
		_intent.queue_redraw()
		_header.queue_redraw()
		await get_tree().create_timer(0.55, false).timeout
		# A fall keeps the move that did it on show behind the result.
		if not runner.fell:
			_hit_shown = {}
		_intent.queue_redraw()
		_header.queue_redraw()
	busy = false
	_ending = false
	if runner.fell:
		wall.fell = true
		PitchAudio.sfx("fall_rope_whip", 1.0, -2.0)
		await _finish()
		return
	PitchAudio.sfx("card_shuffle", 1.0, -10.0)
	_count_steps = []
	_count_total = 0.0
	_count.queue_redraw()
	_lesson_after_end_turn()
	_refresh_hand()
	_show_turn_banner()


func _finish() -> void:
	done = true
	_queue.clear()
	_cancel_drag()
	_finish_lesson()
	_update_cards()
	if runner.topped:
		PitchAudio.sfx("top_out", 1.0, -2.0)
		if runner.overshoot() > 0.0:
			PitchAudio.sfx("target_reached", 1.0, -3.0)
	_look_next = Callable()
	pile_view.close()
	run_buttons.visible = false
	_result.visible = true
	_veil.visible = true
	_result_at = _time
	if not _fast():
		# The result stamps in: the panel pops, the veil fades up, the lines
		# land one by one with a tick and Go on comes last.
		_result.scale = Vector2.ONE * 0.86
		_result.modulate.a = 0.0
		_veil.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_result, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_result, "modulate:a", 1.0, 0.16)
		tw.tween_property(_veil, "modulate:a", 1.0, 0.25)
		_go_btn.modulate.a = 0.0
		var lines := _result_lines().size()
		var tg := create_tween()
		tg.tween_interval(RESULT_LINE_DELAY + RESULT_LINE_STEP * lines)
		tg.tween_property(_go_btn, "modulate:a", 1.0, 0.2)
		for k in lines:
			get_tree().create_timer(RESULT_LINE_DELAY + RESULT_LINE_STEP * k, false).timeout.connect(func() -> void: PitchAudio.sfx("score_tick", 1.0 + 0.08 * k, -6.0))
	_result.queue_redraw()
	if auto_play:
		await get_tree().create_timer(0.05 if auto_delay <= 0.0 else 1.0, false).timeout
		_leave()


## A click or a key on the result, once it has had a moment to be seen.
func _leave_by_input() -> void:
	if _time - _result_at < RESULT_GUARD and not _fast():
		return
	_leave()


func _leave() -> void:
	if not done or not _result.visible:
		return
	_result.visible = false
	_veil.visible = false
	PitchAudio.set_intensity(0.0)
	finished.emit(runner.result())


func _autoplay() -> void:
	while is_inside_tree() and not runner.is_over():
		var played := false
		# Like PitchBot.play_turn: play the plan, and plan again when a card
		# draws new ones.
		var replans := 0
		while replans < 6 and not runner.is_over():
			replans += 1
			var plan := _bot.best_plan(runner)
			var drew := false
			for key in plan:
				var i := -1
				for j in runner.hand.size():
					if runner.hand[j].key() == key:
						i = j
						break
				if i < 0 or not runner.can_play(i):
					continue
				var size_before := runner.hand.size()
				await play_card(i)
				played = true
				if auto_delay > 0.0:
					await get_tree().create_timer(auto_delay, false).timeout
				if runner.is_over():
					break
				if runner.hand.size() >= size_before:
					drew = true
					break
			if not drew:
				break
		if runner.is_over():
			break
		await end_turn()
		if auto_delay > 0.0:
			await get_tree().create_timer(auto_delay, false).timeout
		elif not played:
			await get_tree().process_frame


# ---- Input -------------------------------------------------------------------

## Esc clears a picked card first; with nothing picked it pauses (GameShell).
func wants_escape() -> bool:
	return selected >= 0 or pile_view.is_open()


## True once the pitch is over and its result is on screen.
func is_section_over() -> bool:
	return done


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	# Hidden under the reward pick: its keys (Enter, a controller's A) are the pick's.
	if not is_visible_in_tree():
		return
	if done:
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_leave_by_input()
			get_viewport().set_input_as_handled()
		return
	# The mountain's half second: the hand is on its way out.
	if _ending:
		if e.keycode != KEY_ESCAPE:
			get_viewport().set_input_as_handled()
		return
	var idx := -1
	var label := OS.get_keycode_string(e.keycode)
	if label in HAND_KEYS:
		idx = HAND_KEYS.find(label)
	elif e.keycode in HAND_KEYS_ALT:
		idx = HAND_KEYS_ALT.find(e.keycode)
	if e.keycode in [KEY_LEFT, KEY_RIGHT] and not views.is_empty():
		# ← → (a controller's D-pad) step through the hand; Enter plays.
		var step := -1 if e.keycode == KEY_LEFT else 1
		idx = posmod((selected if selected >= 0 else (views.size() if step < 0 else -1)) + step, views.size())
		if idx == selected:
			idx = -1
	if idx >= 0 and idx < views.size():
		if selected == idx:
			play_card(idx)
		else:
			selected = idx
			PitchAudio.sfx("card_pickup", 1.0, -8.0)
			_update_cards()
			for v in views:
				v.set_lift(1.0 if v.selected else 0.0)
		get_viewport().set_input_as_handled()
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if selected >= 0:
			play_card(selected)
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_SPACE:
		UIFeel.press(_end_btn)
		request_end_turn()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_D:
		open_cards(PitchPileView.Pile.DECK)
		get_viewport().set_input_as_handled()
	elif e.keycode in [KEY_M, KEY_HOME]:
		request_map()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_H and hints_allowed and lesson_step < 0:
		UIFeel.press(_hint_btn)
		toggle_hint()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and selected >= 0:
		selected = -1
		_update_cards()
		for v in views:
			v.set_lift(0.0)
		get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if done and e is InputEventMouseButton and e.pressed:
		_leave_by_input()


# ---- Drawing -----------------------------------------------------------------

## The climbing music's second layer builds with the cards played this
## turn and with how high Jeff is, and falls back at the mountain's turn.
func _music_build() -> void:
	var prog := clampf(runner.height / maxf(pitch.height, 1.0), 0.0, 1.0)
	PitchAudio.set_intensity(clampf(0.12 + 0.18 * _chain + 0.25 * prog, 0.0, 1.0))


func _process(delta: float) -> void:
	_time += delta
	if _look_next.is_valid() and not in_motion() and not done:
		var look := _look_next
		_look_next = Callable()
		look.call()
	if _time - _chain_at < 0.6 or _time - _chip_at < 0.4:
		_count.queue_redraw()
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		# Settings → Screen shake off keeps the screen still (the hit still
		# reads from the numbers, the sparks and the Grip bar's flash).
		position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 14.0 if GameSettings.screen_shake else Vector2.ZERO
	elif position != Vector2.ZERO:
		position = Vector2.ZERO
	if not _sparks.is_empty():
		for sp in _sparks:
			sp.t += delta
			sp.v *= 1.0 - 2.6 * delta
			sp.v.y += 260.0 * delta
			sp.p += sp.v * delta
		_sparks = _sparks.filter(func(sp) -> bool: return sp.t < sp.life)
		_fx_dirty = true
	if not _banner.is_empty():
		_banner.t += delta
		if _banner.t > BANNER_HOLD + BANNER_OUT:
			_banner = {}
		_fx_dirty = true
	_stam_anim()
	if _result != null and _result.visible and _time - _result_at < 2.0:
		_result.queue_redraw()
	if _time - _grip_flash_at < 0.5 or absf(_grip_trail - _grip_shown) > 0.01 or _time - _stam_fill_at < 0.5 or not _stam_pops.is_empty():
		_stats.queue_redraw()
	if _drag_view != null:
		_fx_dirty = true
	for f in _float_texts:
		f.t += delta
	_float_texts = _float_texts.filter(func(f) -> bool: return f.t < 1.4)
	if _fx != null and (not _float_texts.is_empty() or _fx_dirty):
		_fx_dirty = not _float_texts.is_empty() or not _sparks.is_empty() or not _banner.is_empty() or _drag_view != null
		_fx.queue_redraw()


func _float(at: Vector2, text: String, col: Color, size_px: int = 20) -> void:
	# Quick plays land their words close together: the last one there fades
	# out as the next arrives, so they never pile up on each other.
	for f in _float_texts:
		if absf(f.at.x - at.x) < 60.0 and absf(f.at.y - 40.0 * f.t - at.y) < 70.0:
			f.t = maxf(f.t, 1.15)
	_float_texts.append({"at": at, "text": text, "col": col, "size": size_px, "t": 0.0})
	_fx_dirty = true
	if _fx != null:
		_fx.queue_redraw()


func _paint_floats(ci: Control) -> void:
	_paint_drop_zone(ci)
	for sp in _sparks:
		var k: float = 1.0 - sp.t / sp.life
		ci.draw_circle(sp.p, sp.size * (0.4 + 0.6 * k), Color(sp.col, k))
	_paint_banner(ci)
	for f in _float_texts:
		var a := clampf(1.4 - f.t, 0.0, 1.0)
		# A quick pop in: a touch bigger for the first tenth of a second.
		var grow := 1.0 + 0.25 * clampf(1.0 - f.t / 0.12, 0.0, 1.0)
		var px := int(f.size * grow)
		var p: Vector2 = f.at + Vector2(0, -40.0 * f.t)
		ci.draw_string_outline(UIStyle.display_font(800), p, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0.05, 0.03, 0.03, a))
		ci.draw_string(UIStyle.display_font(800), p, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(f.col, a))


func _paint_header(ci: Control) -> void:
	ci.draw_string(UIStyle.body_heavy(), Vector2(0, 16), header_kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
	var tn := runner.turn - (1 if not _hit_shown.is_empty() and not runner.is_over() else 0)
	var t := header_title + ("   ·   turn %d" % tn if tn > 0 else "")
	ci.draw_string(UIStyle.display_font(800), Vector2(0, 44), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UIStyle.CREAM)


func _paint_stats(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UIStyle.draw_panel(ci, r, 12, Color(UIStyle.CHARCOAL, 0.9))
	var f := UIStyle.display_font(800)
	var b := UIStyle.body_heavy()
	# Grip bar.
	ci.draw_string(b, Vector2(16, 26), "GRIP  your life", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GRIP)
	var bar := Rect2(16, 34, r.size.x - 32, 26)
	var fl := clampf(1.0 - (_time - _grip_flash_at) / 0.45, 0.0, 1.0)
	if fl > 0.0:
		bar.position.x += sin(_time * 70.0) * 4.0 * fl
	ci.draw_style_box(UIStyle.box(UIStyle.GRIP_DEEP.darkened(0.5), 6), bar)
	var frac := clampf(_grip_shown / max_grip, 0.0, 1.0)
	var trail := clampf(_grip_trail / max_grip, 0.0, 1.0)
	if trail > frac:
		ci.draw_style_box(UIStyle.box(Color("f4c2a0"), 6), Rect2(bar.position, Vector2(bar.size.x * trail, bar.size.y)))
	ci.draw_style_box(UIStyle.box(UIStyle.GRIP, 6), Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)))
	UIStyle.draw_vgradient(ci, Rect2(bar.position + Vector2(3, 2), Vector2(maxf(0.0, bar.size.x * frac - 6), bar.size.y * 0.35)), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0))
	if fl > 0.0:
		ci.draw_style_box(UIStyle.box(Color(1, 0.95, 0.9, 0.55 * fl), 6), bar)
	UIStyle.draw_text_centered(ci, f, bar.get_center() + Vector2(0, -1), "%d / %d" % [int(round(_grip_shown)), max_grip], 17, UIStyle.CREAM, 4)
	var pe := runner.preview_end_turn() if not runner.is_over() and _hit_shown.is_empty() else {}
	if not pe.is_empty() and int(pe.damage) > 0:
		var after := clampf(float(runner.grip - int(pe.damage)) / max_grip, 0.0, 1.0)
		ci.draw_rect(Rect2(bar.position.x + bar.size.x * after, bar.position.y, bar.size.x * (frac - after), bar.size.y), Color(UIStyle.BAD, 0.45 + 0.2 * sin(Time.get_ticks_msec() / 200.0)))
		ci.draw_string(b, Vector2(16, 78), "End turn now: -%d Grip%s" % [int(pe.damage), "  FALL!" if pe.falls else ("  (Fingertips)" if pe.fingertips else "")], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 13, UIStyle.BAD)
	elif not pe.is_empty():
		ci.draw_string(b, Vector2(16, 78), "End turn now: no Grip lost", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 13, UIStyle.GOOD)
	# Stamina pips.
	ci.draw_string(b, Vector2(16, 110), "STAMINA  this turn", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.STAMINA)
	var pips := maxi(runner.stamina, PitchRunner.STAMINA)
	for i in pips:
		var c := Vector2(30 + i * 34, 134)
		var full := i < runner.stamina
		var rad := 13.0
		if full:
			# A new turn's gems pop in one after another.
			var ft := clampf((_time - _stam_fill_at - 0.07 * i) / 0.3, 0.0, 1.0)
			rad = 13.0 * (0.4 + 0.6 * ft + 0.25 * sin(ft * PI))
			if _time < _stam_fill_at + 0.07 * i:
				full = false
		UIStyle.draw_gem(ci, c, 13.0 if not full else rad, UIStyle.STAMINA if full else UIStyle.CHARCOAL_3, UIStyle.STAMINA_DEEP if full else UIStyle.CHARCOAL_2)
		if _stam_pops.has(i):
			# Spent: the gem bursts into a ring of light and shrinks away.
			var pt := clampf((_time - float(_stam_pops[i])) / 0.35, 0.0, 1.0)
			ci.draw_arc(c, 13.0 + 14.0 * pt, 0, TAU, 24, Color(UIStyle.COOL, 1.0 - pt), 3.0, true)
			if pt < 1.0:
				UIStyle.draw_gem(ci, c, 13.0 * (1.0 - pt), UIStyle.STAMINA, UIStyle.STAMINA_DEEP)
	# Brace, Pace, Flow.
	var rows := [
		["BRACE", str(runner.brace), "blocks the next hit", UIStyle.COOL],
		["PACE", "+%d m" % runner.pace, "on every move", UIStyle.MOMENTUM],
		["FLOW", PitchFormat.mult(runner.flow), "rises with each move this turn", UIStyle.GOLD],
	]
	var y := 178.0
	for row in rows:
		ci.draw_string(b, Vector2(16, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, row[3])
		ci.draw_string(f, Vector2(90, y + 2), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UIStyle.CREAM)
		ci.draw_string(UIStyle.body_font(), Vector2(16, y + 20), row[2], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 12, UIStyle.CREAM_DIM)
		y += 54
	# Powers in play.
	if not runner.powers.is_empty():
		var names: PackedStringArray = []
		for p in runner.powers:
			names.append(p.display_title())
		ci.draw_multiline_string(UIStyle.body_bold(), Vector2(16, 334), "Powers: " + ", ".join(names), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30, 13, 3, UIStyle.CREAM)


func _paint_intent(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	ci.draw_style_box(UIStyle.box(Color(0.24, 0.09, 0.1, 0.94), 14, Color(0.94, 0.43, 0.35), 3, 6), r)
	if not _hit_shown.is_empty():
		_paint_hit(ci, r)
		return
	if runner.turn == 0:
		return
	if runner.is_over():
		ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "THE MOUNTAIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.75, 0.68))
		_draw_fit(ci, "Below you now", Vector2(18, 70), r.size.x - 36, 34)
		return
	var it := runner.intent()
	var nx := runner.next_intent()
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "THE MOUNTAIN, AT THE END OF THIS TURN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.75, 0.68))
	_draw_fit(ci, String(it.text), Vector2(18, 70), r.size.x - 36, 34)
	var then := "Then: %s.   The mountain hits a little harder every turn." % nx.text
	var warn := ""
	var in2 := runner.intent_in(2)
	if PitchDefinition.is_big(it):
		warn = "Big hit this turn. Brace for it."
	elif PitchDefinition.is_big(nx):
		then = "Next turn: %s! Save a Brace card for it." % nx.text
	elif PitchDefinition.is_big(in2):
		warn = "In 2 turns: %s." % in2.text
	if pitch.is_crux and warn == "":
		# A major challenge names itself and its moves in the warning's place.
		var cm: Array = PitchDefinition.crux_moves(act)
		ci.draw_string(UIStyle.body_heavy(), Vector2(r.size.x - 300, 26), String(cm[0]).to_upper() + "  ·  MAJOR CHALLENGE", HORIZONTAL_ALIGNMENT_RIGHT, 282, 12, UIStyle.GOLD)
	if warn != "":
		var wr := Rect2(r.size.x - 250, 12, 234, 24)
		ci.draw_style_box(UIStyle.box(UIStyle.BAD, 6), wr)
		ci.draw_string(UIStyle.body_heavy(), wr.position + Vector2(8, 17), warn, HORIZONTAL_ALIGNMENT_LEFT, wr.size.x - 12, 12, UIStyle.CREAM)
	ci.draw_string(UIStyle.body_bold(), Vector2(18, 100), then, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 14, Color(1, 0.8, 0.75) if not PitchDefinition.is_big(nx) else UIStyle.GOLD)


## The biggest type from [param px] down to [param least] at which
## [param text] fits [param width].
static func _fit_px(f: Font, text: String, width: float, px: int, least: int) -> int:
	while px > least and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px


## The mountain's move as a headline, shrunk to fit the panel ("Pumped
## forearms 4, adds 2 Pumped cards" ran off its edge at full size).
static func _draw_fit(ci: Control, text: String, at: Vector2, width: float, size_px: int) -> void:
	var f := UIStyle.display_font(900)
	var px := _fit_px(f, text, width, size_px, 18)
	ci.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, px, UIStyle.CREAM)


## The move that just landed and what it did, while End turn plays out.
func _paint_hit(ci: Control, r: Rect2) -> void:
	var it: Dictionary = _hit_shown.intent
	var dmg := int(_hit_shown.damage)
	var blocked := int(_hit_shown.blocked)
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "THE MOUNTAIN MOVES", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.75, 0.68))
	_draw_fit(ci, String(it.get("text", "")), Vector2(18, 70), r.size.x - 36, 34)
	var line := ""
	var col := UIStyle.BAD
	if dmg == 0 and blocked > 0:
		line = "Your Brace blocked all of it."
		col = UIStyle.GOOD
	elif dmg == 0:
		line = "It missed you."
		col = UIStyle.GOOD
	elif blocked > 0:
		line = "Brace blocked %d. You lose %d Grip." % [blocked, dmg]
	else:
		line = "You lose %d Grip." % dmg
	if _hit_shown.get("fingertips", false):
		line += "  Fingertips caught you!"
		col = UIStyle.GOLD
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 100), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 16, col)


func _paint_rack(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UIStyle.draw_panel(ci, r, 12, Color(UIStyle.CHARCOAL, 0.88))
	ci.draw_string(UIStyle.body_heavy(), Vector2(16, 22), "GEAR RACK  fires left to right on every move", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM_DIM)
	for i in PitchGear.RACK_SIZE:
		var tile := Rect2(16 + i * 114, 32, 104, 84)
		if i < runner.gear.size():
			var g := PitchGear.get_gear(runner.gear[i])
			var lit := runner.gear[i] == _flash_gear
			ci.draw_style_box(UIStyle.box(UIStyle.CHARCOAL_3 if not lit else UIStyle.BURNT_DEEP, 10, UIStyle.GOLD if lit else UIStyle.SANDSTONE, 3 if lit else 2), tile)
			var tex := PitchCardView.gear_art(runner.gear[i])
			if tex != null:
				# The gear's painting behind its words, dimmed so they stay readable.
				var ar := tile.grow(-3)
				PitchCardView.draw_cover(ci, tex, ar, 8.0, Color(1, 1, 1, 0.85 if lit else 0.6))
				ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.45 if lit else 0.62), 8), ar)
			ci.draw_string(UIStyle.body_heavy(), tile.position + Vector2(8, 20), g.title, HORIZONTAL_ALIGNMENT_LEFT, tile.size.x - 12, 13, UIStyle.CREAM)
			# Smaller type when the words need a fourth line, so none are cut.
			var tw := tile.size.x - 12.0
			var small := UIStyle.body_bold().get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, tw, 11).y > 44.0
			ci.draw_multiline_string(UIStyle.body_bold(), tile.position + Vector2(8, 36 if small else 39), g.text, HORIZONTAL_ALIGNMENT_LEFT, tw, 10 if small else 11, 4, UIStyle.CREAM)
		else:
			ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL_2, 0.7), 10, UIStyle.CHARCOAL_3, 2), tile)
			UIStyle.draw_text_centered(ci, UIStyle.body_font(), tile.get_center(), "empty", 13, UIStyle.CHARCOAL_3.lightened(0.3))


func _paint_count(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.92), 14, UIStyle.GOLD, 3, 4), r)
	var pi := selected if selected >= 0 else _hover_index
	if not busy and not done and pi >= 0 and pi < runner.hand.size() and runner.hand[pi].kind == PitchCard.Kind.MOVE and runner.can_play(pi):
		var sm := runner.score_move(runner.hand[pi])
		_paint_steps(ci, r, "IF YOU PLAY  %s" % runner.hand[pi].display_title().to_upper(), sm.steps, float(sm.metres), true)
		return
	if hint_on() and not busy:
		_paint_hint(ci, r)
		return
	if _count_steps.is_empty():
		ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "YOUR MOVES", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOLD)
		var line := "Moves climb. Brace blocks. Chain moves in one turn for Flow."
		ci.draw_string(UIStyle.body_bold(), Vector2(18, 66), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 15, UIStyle.CREAM_DIM)
		ci.draw_string(UIStyle.body_bold(), Vector2(18, 92), "Climbed %s of %s m this pitch." % [PitchFormat.metres(runner.height), PitchFormat.metres(pitch.height)], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 15, UIStyle.CREAM)
		ci.draw_string(UIStyle.body_font(), Vector2(18, 112), "Click a card (or drag it up) to play it  ·  right-click any card to read what it does", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 13, UIStyle.SANDSTONE_LIGHT)
		return
	_paint_steps(ci, r, "LAST MOVE  %s" % _count_title.to_upper(), _count_steps.slice(0, mini(_count_shown, _count_steps.size())), _count_total, false)
	_paint_chain(ci, r)


## The cards played this turn as a rising run of notes in the panel's top
## right: one bar per card, each a step taller, the newest one flashing.
func _paint_chain(ci: Control, r: Rect2) -> void:
	if _chain <= 0 or done:
		return
	var n := mini(_chain, 6)
	var x0 := r.size.x - 18 - n * 14
	var pop := clampf(1.0 - (_time - _chain_at) / 0.5, 0.0, 1.0)
	for k in n:
		var h := 8.0 + 4.0 * k
		var bar := Rect2(Vector2(x0 + k * 14, 32 - h), Vector2(9, h))
		var col := UIStyle.GOLD if k < 3 else UIStyle.MOMENTUM
		if k == n - 1 and pop > 0.0:
			ci.draw_style_box(UIStyle.box(Color(col, 0.35 * pop), 4), bar.grow(3.0 + 3.0 * pop))
		ci.draw_style_box(UIStyle.box(col, 2), bar)
	ci.draw_string(UIStyle.body_heavy(), Vector2(x0 - 78, 28), "CARD %d" % _chain if _chain < 4 else "CHAIN x%d" % _chain, HORIZONTAL_ALIGNMENT_RIGHT, 72, 12, UIStyle.GOLD)


## A move's count as chips (Climb 4 m, x Flow 1.5, + Chalk Bag 2 ...) and
## its total; [param preview] draws it as what a card would do.
func _paint_steps(ci: Control, r: Rect2, title: String, steps: Array, total: float, preview: bool) -> void:
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOLD if not preview else UIStyle.CREAM)
	var x := 18.0
	var y := 50.0
	for k in steps.size():
		var s: Dictionary = steps[k]
		var t := ("%s %s" % [s.label, PitchFormat.metres(s.value)]) if s.op == "=" else ("%s %s %s" % [s.op if s.op == "+" else "x", s.label, (PitchFormat.metres(s.value) if s.op == "+" else str(snappedf(s.value, 0.01)))])
		var w := UIStyle.body_heavy().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
		if x + w > r.size.x - 16:
			x = 18.0
			y += 26
		var col := UIStyle.MOMENTUM if s.op == "+" else (UIStyle.BAD if s.op == "x" else UIStyle.CREAM)
		var chip := Rect2(x, y - 15, w, 22)
		# The chip that just landed pops: a brief glow around it.
		if not preview and k == steps.size() - 1:
			var pop := clampf(1.0 - (_time - _chip_at) / 0.35, 0.0, 1.0)
			if pop > 0.0:
				ci.draw_style_box(UIStyle.box(Color(col, 0.45 * pop), 8), chip.grow(2.0 + 4.0 * pop))
		ci.draw_style_box(UIStyle.box(col.darkened(0.6), 6, col, 1), chip)
		ci.draw_string(UIStyle.body_heavy(), Vector2(x + 8, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM)
		x += w + 6
	if total > 0.0:
		# The total grows a little with each card in the turn.
		var big := 0 if preview else mini(maxi(_chain - 1, 0), 3) * 3
		ci.draw_string(UIStyle.display_font(900), Vector2(18, r.size.y - 12), "= %s m" % PitchFormat.metres(total), HORIZONTAL_ALIGNMENT_LEFT, -1, 32 + big, (UIStyle.GOLD if _chain >= 3 else UIStyle.CREAM) if not preview else UIStyle.GOLD)
		if preview:
			var left := maxf(0.0, pitch.height - runner.height)
			var note := "Tops out!" if total >= left else "%s m left after it" % PitchFormat.metres(left - total)
			ci.draw_string(UIStyle.body_bold(), Vector2(r.size.x - 220, r.size.y - 18), note, HORIZONTAL_ALIGNMENT_RIGHT, 200, 14, UIStyle.GOOD if total >= left else UIStyle.CREAM_DIM)


## The result's lines: how the pitch went, the Grip and the Supplies.
func _result_lines() -> PackedStringArray:
	var res := runner.result()
	var lines: PackedStringArray = []
	if res.topped:
		lines.append("Topped a %s m pitch in %d %s" % [PitchFormat.metres(res.height), res.turns, "turn" if res.turns == 1 else "turns"])
	else:
		lines.append("Fell at %s of %s m on turn %d" % [PitchFormat.metres(res.metres), PitchFormat.metres(res.height), res.turns])
	if res.overshoot > 0.0:
		lines.append("+%s m past the top" % PitchFormat.metres(res.overshoot))
	lines.append("Grip %d → %d" % [res.grip_before, res.grip_after])
	lines.append("Biggest move: %s m" % PitchFormat.metres(res.biggest_move))
	if res.topped:
		lines.append("+%d Supplies" % res.supplies())
	if res.fingertips_used:
		lines.append("You hung on by your fingertips. The next fall ends the run.")
	return lines


func _paint_result(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UIStyle.draw_panel(ci, r, 16, Color(UIStyle.CHARCOAL, 0.97))
	var res := runner.result()
	var f := UIStyle.display_font(900)
	var head := "TOPPED OUT" if res.topped else "FELL"
	if res.topped and res.overshoot >= pitch.height * 0.25:
		head = "SENT IT!"
	var t := _time - _result_at if not _fast() else 10.0
	# The heading stamps down: big and faint, then its size with a bounce.
	var st := clampf(t / 0.22, 0.0, 1.0)
	var hs := int(44.0 * lerpf(1.5, 1.0, ease(st, 0.4)))
	var hcol: Color = UIStyle.GOLD if res.topped else UIStyle.BAD
	UIStyle.draw_text_centered(ci, f, Vector2(r.size.x * 0.5, 56), head, hs, Color(hcol, st), 6, Color(0.08, 0.05, 0.04, st))
	if st >= 1.0 and t < 0.6:
		var ring := (t - 0.22) / 0.38
		UIStyle.draw_text_centered(ci, f, Vector2(r.size.x * 0.5, 56), head, int(44.0 * (1.0 + 0.25 * ring)), Color(hcol, 0.35 * (1.0 - ring)), 0)
	var lines := _result_lines()
	var y := 110.0
	for k in lines.size():
		var lt := clampf((t - RESULT_LINE_DELAY - RESULT_LINE_STEP * k) / 0.16, 0.0, 1.0)
		if lt <= 0.0:
			break
		var l := lines[k]
		if l.begins_with("+") and l.ends_with(" Supplies") and lt < 1.0:
			# The Supplies count up as the line lands.
			l = "+%d Supplies" % int(round(res.supplies() * lt))
		UIStyle.draw_text_centered(ci, UIStyle.body_bold(), Vector2(r.size.x * 0.5, y + 8.0 * (1.0 - lt)), l, 18, Color(UIStyle.GOLD if l.ends_with("Supplies") else UIStyle.CREAM, lt))
		y += 28


# ---- End turn button ------------------------------------------------------------

const END_STATES := {
	"safe": ["SAFE", HudIcon.Kind.WARD],
	"hit": ["HIT", HudIcon.Kind.HAZARD],
	"fingertips": ["FINGERTIPS", HudIcon.Kind.GRIP],
	"fall": ["YOU FALL", HudIcon.Kind.HAZARD],
	"summit": ["TOP", HudIcon.Kind.FLAG],
}


func _end_colour(state: String) -> Color:
	match state:
		"safe", "summit":
			return UIStyle.GOOD
		"hit":
			return UIStyle.GOLD
	return UIStyle.BAD


func _style_end_button() -> void:
	if runner == null:
		return
	var ol := runner.end_turn_outlook()
	match ol.state:
		"safe", "summit":
			_end_btn.accent = Color("4f7a3a")
		"hit":
			_end_btn.accent = UIStyle.BURNT_DEEP
		_:
			_end_btn.accent = Color("8f2a1e")
	# Nothing left worth playing: End turn is the thing to press next.
	var any := false
	for k in runner.hand.size():
		if runner.can_play(k):
			any = true
			break
	_end_btn.attention = not any and not busy and not done and lesson_step < 0


## What ending the turn now does, on the button itself: an icon, the state
## and the numbers ("SAFE · Brace blocks all 6", "HIT · -4 Grip").
func end_turn_words() -> Array[String]:
	var ol := runner.end_turn_outlook()
	var it := runner.intent()
	var line := ""
	match ol.state:
		"safe":
			line = "Brace blocks all %d" % int(it.damage) if int(it.damage) > 0 else "Nothing to block"
		"hit":
			line = "-%d Grip" % int(ol.damage) + ("  (Brace blocks %d)" % int(ol.blocked) if int(ol.blocked) > 0 else "")
		"fingertips":
			line = "-%d Grip, hanging on with %d" % [int(ol.damage), PitchRunner.FINGERTIPS_GRIP]
		"fall":
			line = "-%d Grip: the run ends" % int(ol.damage)
		"summit":
			line = "You're at the top"
	return [String(END_STATES[ol.state][0]), line]


func _paint_end_face(ci: Control) -> void:
	if runner == null:
		return
	var r := Rect2(Vector2.ZERO, ci.size - Vector2(0, 4))
	if _end_btn.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]:
		r.position.y += 3.0
	var dim := _end_btn.disabled
	var ol := runner.end_turn_outlook()
	var col := _end_colour(ol.state) if not dim else UIStyle.CHARCOAL_3.lightened(0.3)
	if not dim:
		col = col.lightened(0.25)
	# END TURN and its key, then what ending now does, over up to two lines.
	var title := UIStyle.display_font(800)
	var kw := UIStyle.keycap_width("Space")
	var tw := title.get_string_size("END TURN", HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var x := r.position.x + (r.size.x - tw - 8.0 - kw) * 0.5
	ci.draw_string_outline(title, Vector2(x, r.position.y + 30), "END TURN", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 4, Color(0.08, 0.05, 0.04))
	ci.draw_string(title, Vector2(x, r.position.y + 30), "END TURN", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UIStyle.CREAM if not dim else UIStyle.CREAM_DIM)
	UIStyle.draw_keycap(ci, Rect2(Vector2(x + tw + 8.0, r.position.y + 13), Vector2(kw, 20)), "Space")
	if done:
		return
	# While the mountain moves the outlook is already the next turn's, so it
	# waits for that turn's hand.
	var lines: Array[String] = ["The mountain moves", ""]
	var icon := true
	if END_NEXT in _queue:
		lines = ["NEXT", "after this card"]
	elif not _ending:
		lines = end_turn_words()
	else:
		icon = false
	var f := UIStyle.body_heavy()
	var out := Color(0.08, 0.05, 0.04, 0.8)
	# On one line when it's short ("HIT  ·  -6 Grip"), which reads biggest.
	var one := "  ·  ".join(lines)
	if lines[1] != "" and f.get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24.0 <= r.size.x - 44.0:
		lines = [one, ""]
	var mid := r.position.x + r.size.x * 0.5
	var y1 := r.position.y + (53.0 if lines[1] != "" else 62.0)
	var w1 := f.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var iw := 24.0 if icon else 0.0
	if icon:
		HudIcon.paint(ci, END_STATES[ol.state][1], Vector2(mid - (w1 + iw) * 0.5 + 8.0, y1 - 5.0), 18, col)
	ci.draw_string_outline(f, Vector2(mid - (w1 + iw) * 0.5 + iw, y1), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 3, out)
	ci.draw_string(f, Vector2(mid - (w1 + iw) * 0.5 + iw, y1), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	if lines[1] != "":
		var px := _fit_px(f, lines[1], r.size.x - 40.0, 14, 10)
		var w2 := f.get_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		ci.draw_string_outline(f, Vector2(mid - w2 * 0.5, r.position.y + 73), lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, out)
		ci.draw_string(f, Vector2(mid - w2 * 0.5, r.position.y + 73), lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIStyle.CREAM if not dim else col)


# ---- Route hints -----------------------------------------------------------------

## True while a good line is shown on the cards.
func hint_on() -> bool:
	return hints_allowed and hints_shown and lesson_step < 0 and not done


func toggle_hint() -> void:
	if not hints_allowed or done:
		return
	hints_shown = not hints_shown
	PitchAudio.sfx("hint_show" if hints_shown else "card_pickup", 1.0 if hints_shown else 1.2, -5.0 if hints_shown else -8.0)
	_compute_hint()
	_update_cards()


## The skilled planner's best line for this hand, as hand indices in play
## order, with what it climbs and what End turn would then say.
func _compute_hint() -> void:
	hint_line.clear()
	_hint_metres = 0.0
	_hint_end = []
	_hint_tip = ""
	if not hint_on() or runner.is_over():
		return
	if _hint_bot == null:
		_hint_bot = PitchBot.new(PitchBot.Style.SKILLED, pitch.seed)
	var plan := _hint_bot.best_plan(runner)
	var used := {}
	for key in plan:
		for j in runner.hand.size():
			if not used.has(j) and runner.hand[j].key() == key:
				used[j] = true
				hint_line.append(j)
				break
	var f := runner.fork()
	var h0 := f.height
	var moves := 0
	var skills_first := false
	var braces := false
	for key in plan:
		for j in f.hand.size():
			if f.hand[j].key() == key and f.can_play(j):
				var c := f.hand[j]
				if c.kind == PitchCard.Kind.MOVE:
					moves += 1
				elif moves == 0:
					skills_first = true
				if c.fx.has("brace") or c.fx.has("brace_missing") or c.fx.has("brace_mult"):
					braces = true
				f.play(j)
				break
	_hint_metres = f.height - h0
	var ol := f.end_turn_outlook()
	_hint_end = [String(END_STATES[ol.state][0]), "-%d Grip" % int(ol.damage) if int(ol.damage) > 0 else "no Grip lost"]
	var dmg := int(runner.intent().damage)
	if plan.is_empty():
		_hint_tip = "Nothing in this hand beats ending the turn now."
	elif braces and dmg > 0 and moves == 0:
		_hint_tip = "The hit is big: Brace now and climb next turn."
	elif skills_first and moves >= 2:
		_hint_tip = "Skills first, then moves from smallest to biggest: each move raises Flow, so the big one goes last."
	elif braces and dmg > 0:
		_hint_tip = "Its Brace blocks the mountain's hit shown top right."
	elif moves >= 2:
		_hint_tip = "Smallest move first: each move raises Flow, so the biggest one goes last."
	else:
		_hint_tip = "Matching the rock (x1.5) and Flow make each move climb further."


func _paint_hint(ci: Control, r: Rect2) -> void:
	ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.94), 14, UIStyle.GOOD, 3, 4), r)
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 26), "A GOOD LINE THIS TURN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOOD)
	var line := ""
	if hint_line.is_empty():
		line = "End the turn: %s, %s." % [_hint_end[0].to_lower(), _hint_end[1]] if _hint_end.size() == 2 else "End the turn."
	else:
		var keys: PackedStringArray = []
		for j in hint_line:
			keys.append(HAND_KEYS[j] if j < HAND_KEYS.size() else "?")
		line = "Play %s in that order: about %s m, then End turn says %s (%s)." % [", ".join(keys), PitchFormat.metres(_hint_metres), _hint_end[0], _hint_end[1]]
	ci.draw_multiline_string(UIStyle.body_bold(), Vector2(18, 52), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 15, 2, UIStyle.CREAM)
	ci.draw_multiline_string(UIStyle.body_bold(), Vector2(18, 92), _hint_tip, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 14, 2, UIStyle.CREAM_DIM)


# ---- The first lesson ----------------------------------------------------------

const LESSON := [
	["Moves climb", "Pick Reach or Pull Up with its number key, then press it again to play it. The gold line on the wall shows where it takes Jeff."],
	["Brace blocks the hit", "Each move this turn raises Flow, so chaining moves climbs further. The mountain hits at the end of the turn (top right). Play Chalk Up: its Brace blocks the hit."],
	["End the turn", "The End turn button says what the mountain's hit will do: green is safe, gold costs Grip, red ends the run. Press Space to end the turn."],
	["Read the mountain", "Watch its next move and Brace when it's big. Reach the top before your Grip runs out. Stuck? Press H to see a good line."],
]


## Makes the first hand hold Chalk Up and at least one move, swapping in
## from the draw pile.
func _lesson_hand() -> void:
	var moves := runner.hand.filter(func(c: PitchCard) -> bool: return c.kind == PitchCard.Kind.MOVE).size()
	if not runner.hand.any(func(c: PitchCard) -> bool: return c.id == &"chalk_up"):
		for i in range(runner.hand.size() - 1, -1, -1):
			var c: PitchCard = runner.hand[i]
			if c.kind != PitchCard.Kind.MOVE or moves > 1:
				if runner.swap_into_hand(&"chalk_up", i) and c.kind == PitchCard.Kind.MOVE:
					moves -= 1
				break
	if moves == 0:
		for i in range(runner.hand.size() - 1, -1, -1):
			if runner.hand[i].id != &"chalk_up":
				runner.swap_into_hand(&"reach", i)
				break


func _lesson_after_play(c: PitchCard) -> void:
	if lesson_step == 0 and c.kind == PitchCard.Kind.MOVE:
		lesson_step = 1
		if not runner.hand.any(func(h: PitchCard) -> bool: return h.fx.has("brace")) and runner.brace == 0:
			lesson_step = 2
	elif lesson_step == 1 and runner.brace > 0:
		lesson_step = 2
	elif lesson_step == 3:
		_finish_lesson()


func _lesson_after_end_turn() -> void:
	if lesson_step in [0, 1, 2]:
		lesson_step = 3


func _finish_lesson() -> void:
	if lesson_step < 0:
		return
	lesson_step = -1
	lesson_done.emit()


func _paint_coach(ci: Control) -> void:
	if lesson_step < 0:
		return
	var r := Rect2(Vector2.ZERO, ci.size)
	ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.97), 14, UIStyle.GOLD, 3, 8), r)
	var step: Array = LESSON[lesson_step]
	ci.draw_string(UIStyle.body_heavy(), Vector2(18, 24), "FIRST CLIMB  ·  %d OF %d" % [lesson_step + 1, LESSON.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.GOLD)
	ci.draw_string(UIStyle.display_font(800), Vector2(18, 52), step[0], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 24, UIStyle.CREAM)
	ci.draw_multiline_string(UIStyle.body_bold(), Vector2(18, 78), step[1], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36, 14, 3, UIStyle.CREAM)


## A pulsing outline round what the lesson step is about.
func _paint_spot(ci: Control) -> void:
	if lesson_step < 0 or done:
		return
	var rect := Rect2()
	match lesson_step:
		0:
			# Round the hand as it lies, tilted end cards included.
			var from: Vector2 = _hand_slot(0, maxi(1, views.size()))[0]
			var to: Vector2 = _hand_slot(maxi(0, views.size() - 1), maxi(1, views.size()))[0]
			rect = Rect2(hand_box.position + Vector2(from.x - 14, 4), Vector2(to.x - from.x + PitchCardView.SIZE.x + 28, 236))
		1:
			rect = Rect2(_intent.position, _intent.size)
		2:
			rect = Rect2(_end_btn.position, _end_btn.size)
		3:
			rect = Rect2(wall.position, wall.size)
	var a := 0.55 + 0.35 * sin(Time.get_ticks_msec() / 220.0)
	ci.draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 14, Color(UIStyle.GOLD, a), 4), rect.grow(6))


# ---- Feel: sparks, piles, banner, intro -------------------------------------------

## A puff of [param n] sparks at [param at] (screen space), flying out at up
## to [param speed] px/s and falling as they fade.
func _burst(at: Vector2, col: Color, n: int, speed: float = 160.0) -> void:
	if _fast():
		return
	for k in n:
		var a := randf() * TAU
		var sp := randf_range(0.35, 1.0) * speed
		_sparks.append({"p": at, "v": Vector2(cos(a), sin(a) - 0.6) * sp, "t": 0.0, "life": randf_range(0.35, 0.7), "col": col.lightened(randf() * 0.3), "size": randf_range(2.0, 4.5)})
	_fx_dirty = true


## Watches Stamina: a gem that's spent pops out; a new turn's gems pop in.
func _stam_anim() -> void:
	if runner == null:
		return
	var now := runner.stamina
	if _stam_seen < 0:
		_stam_seen = now
		_stam_fill_at = _time
	elif now < _stam_seen:
		for k in range(now, _stam_seen):
			_stam_pops[k] = _time
		_stam_seen = now
	elif now > _stam_seen:
		# Refilled at End turn: they pop in with the new hand, not before.
		_stam_fill_at = _time + (0.6 if busy and not _fast() else 0.0)
		_stam_pops.clear()
		_stam_seen = now
	for k in _stam_pops.keys():
		if _time - float(_stam_pops[k]) > 0.4:
			_stam_pops.erase(k)


## A ribbon across the wall at the start of each turn: TURN 2, and the
## mountain's move at its end.
func _show_turn_banner() -> void:
	if _fast() or done or runner == null or runner.is_over() or runner.turn <= 0 or runner.turn == _last_turn_banner:
		return
	_last_turn_banner = runner.turn
	var it := runner.intent()
	_banner = {"text": "TURN %d" % runner.turn, "sub": "Then the mountain: %s" % String(it.get("text", "")), "t": 0.0}
	_fx_dirty = true


func _paint_banner(ci: Control) -> void:
	if _banner.is_empty():
		return
	var t: float = _banner.t
	var slide := 0.0
	if t < BANNER_IN:
		slide = -1.0 + ease(t / BANNER_IN, 0.25)
	elif t > BANNER_HOLD:
		slide = ease((t - BANNER_HOLD) / BANNER_OUT, 3.0)
	var a := clampf(1.0 - absf(slide), 0.0, 1.0)
	var w := 340.0
	var c := Vector2(wall.position.x + wall.size.x * 0.5 + slide * 420.0, wall.position.y + wall.size.y * 0.42)
	var r := Rect2(c - Vector2(w * 0.5, 34), Vector2(w, 68))
	UIStyle.draw_ribbon(ci, r.grow(2), Color(UIStyle.INK, 0.9 * a), 16)
	UIStyle.draw_ribbon(ci, r, Color(UIStyle.EARTH_DEEP.lerp(UIStyle.BURNT_DEEP, 0.5), 0.96 * a), 14)
	UIStyle.draw_text_centered(ci, UIStyle.display_font(900), c + Vector2(0, -10), String(_banner.text), 32, Color(UIStyle.GOLD, a), 5, Color(0.08, 0.05, 0.04, a))
	UIStyle.draw_text_centered(ci, UIStyle.body_heavy(), c + Vector2(0, 19), String(_banner.sub), _fit_px(UIStyle.body_heavy(), String(_banner.sub), w - 64.0, 14, 11), Color(UIStyle.CREAM, a), 3, Color(0.08, 0.05, 0.04, a))


## The screen comes together when a pitch opens: the panels slide in from
## their sides and fade up, a beat apart.
func _intro() -> void:
	var parts := [[_header, Vector2(0, -30)], [_stats, Vector2(-60, 0)], [_end_btn, Vector2(60, 0)], [wall, Vector2(0, 40)],
		[_intent, Vector2(60, 0)], [_rack, Vector2(60, 0)], [_count, Vector2(60, 0)], [_hint_btn, Vector2(0, -30)], [run_buttons, Vector2(0, -30)],
		[_draw_pile, Vector2(-60, 0)], [_discard_pile, Vector2(60, 0)]]
	var k := 0
	for part in parts:
		var c: Control = part[0]
		if c == null:
			continue
		var home: Vector2 = c.position
		c.position = home + part[1]
		c.modulate.a = 0.0
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "position", home, 0.38).set_delay(0.035 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, 0.3).set_delay(0.035 * k)
		k += 1


## A pile as a stack of card backs with its count (the more cards, the
## taller the stack); an empty pile is a dashed outline.
func _paint_pile(ci: Control, is_draw: bool) -> void:
	if runner == null:
		return
	var n := runner.draw_pile.size() if is_draw else runner.discard.size()
	var back := Rect2(Vector2(10, 8), Vector2(84, 108))
	if n == 0:
		ci.draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL, 0.45), 9, Color(UIStyle.CREAM_DIM, 0.35), 2), back)
	var layers := clampi(ceili(n / 3.0), 0, 4)
	for k in range(layers - 1, -1, -1):
		# Bottom card first, each one under the top a little lower and left.
		PitchScreen.paint_card_back(ci, Rect2(back.position + Vector2(-2.0 * k, 3.0 * k), back.size))
	var gc := Vector2(back.get_center().x, back.end.y - 4)
	UIStyle.draw_gem(ci, gc, 15, UIStyle.SANDSTONE if is_draw else UIStyle.CHARCOAL_3.lightened(0.2), UIStyle.EARTH)
	UIStyle.draw_text_centered(ci, UIStyle.display_font(900), gc + Vector2(0, -1), str(n), 15, UIStyle.CREAM, 4)
	# Under the pointer it lights up and says what a click does.
	var on := _pile_hover != null and _pile_hover == ci
	if on:
		ci.draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 12, UIStyle.GOLD, 3), back.grow(4))
	UIStyle.draw_text_centered(ci, UIStyle.body_heavy(), Vector2(back.get_center().x, ci.size.y - 4), "SEE CARDS" if on else ("DRAW" if is_draw else "DISCARD"), 12, UIStyle.GOLD if on else UIStyle.CREAM_DIM, 3)


## The back of a v0.3 card: a charcoal face, a sandstone frame and Old
## Tally's peak with the summit flag.
static func paint_card_back(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 9, Color.TRANSPARENT, 0, 4), r)
	ci.draw_style_box(UIStyle.box(UIStyle.CHARCOAL_2, 7), r.grow(-3))
	ci.draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 5, UIStyle.SANDSTONE.darkened(0.2), 2), r.grow(-8))
	var c := r.get_center()
	var hw := r.size.x * 0.28
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-hw, hw * 0.7), c + Vector2(0, -hw * 0.9), c + Vector2(hw, hw * 0.7)]), UIStyle.BURNT_DEEP)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-hw * 0.32, -hw * 0.5), c + Vector2(0, -hw * 0.9), c + Vector2(hw * 0.32, -hw * 0.5)]), UIStyle.CREAM)
	ci.draw_line(c + Vector2(0, -hw * 0.9), c + Vector2(0, -hw * 1.5), UIStyle.CREAM_DIM, 1.5)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -hw * 1.5), c + Vector2(hw * 0.45, -hw * 1.35), c + Vector2(0, -hw * 1.2)]), UIStyle.BURNT)
	UIStyle.draw_diamond(ci, c + Vector2(0, hw * 1.15), 4.0, UIStyle.GOLD)
