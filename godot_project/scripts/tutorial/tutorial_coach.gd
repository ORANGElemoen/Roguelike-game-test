class_name TutorialCoach
extends Control
## The guided climb's coach: during a guided run it watches the game and,
## the first time each moment comes (the map, the first decision window,
## the first hazard, the rewards, a trader...), pauses the game and shows a
## short lesson of tips. The part of the screen a tip is about is lit up;
## everything else dims.
##
## Keys while a tip shows: Enter, Space or → next tip · Esc closes the
## lesson · X turns tips off for the rest of the run. The mouse works on
## the plaques. The game stays paused until the lesson closes.
##
## The words live in TutorialPages.lessons(); what has been seen lives in
## TutorialProgress (user://tutorial.cfg). GameShell starts the coach for
## a guided run (How to play → Play the guided climb) and stops it when the
## run ends or the player leaves it.

signal lesson_shown(lesson: StringName)
signal lesson_closed(lesson: StringName)

## Seconds a moment must hold (while the game runs) before its lesson
## shows, so screens finish opening first.
const SETTLE := 0.8
const CARD_W := 460.0
const PAD := 22.0
## Width of a tip's painting (Forge's tutorial pictures, tall), shown in a
## column left of the text; the card widens by that much.
const PICTURE_W := 150.0
const PICTURE_MIN_H := 230.0

var shell: GameShell
## Seconds a moment must hold before its lesson shows (tests shorten it).
var settle: float = SETTLE
## True during a guided run.
var active: bool = false
var lesson_id: StringName = &""
var tip_index: int = 0
var _tips: Array = []
var _lessons: Dictionary = {}
var _held: Dictionary = {}  # lesson -> seconds its moment has held
var _paused_by_me: bool = false
var _focus: Rect2 = Rect2()
var _card: Rect2 = Rect2()
var _pulse: float = 0.0
var _kicker: Label
var _title: Label
var _text: Label
var _next: PlaqueButton
var _off: PlaqueButton
## The current tip's painting, or null.
var _picture: Texture2D
var _picture_rect: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_kicker = UIStyle.label(self, "", 13, UIStyle.SANDSTONE_LIGHT, UIStyle.body_heavy())
	_title = UIStyle.label(self, "", 24, UIStyle.CREAM, UIStyle.display_font(800), 3)
	_text = UIStyle.label(self, "", 17, UIStyle.CREAM, UIStyle.body_bold(), 0, CARD_W - PAD * 2)
	_next = PlaqueButton.new()
	_next.key_text = "Enter"
	_next.pressed.connect(next_tip)
	add_child(_next)
	_off = PlaqueButton.new()
	_off.text = "TIPS OFF"
	_off.key_text = "X"
	_off.color = UIStyle.EARTH
	_off.pressed.connect(turn_off)
	add_child(_off)
	resized.connect(_layout)


## Starts coaching a guided run (a fresh one, or a loaded one).
func begin() -> void:
	_lessons = TutorialPages.lessons(shell.config if shell != null else null)
	_held = {}
	active = true


## Stops coaching (the run ended, or the player left it).
func stop() -> void:
	if is_showing():
		_close_lesson(false)
	active = false


func is_showing() -> bool:
	return lesson_id != &""


# ---- When lessons show ------------------------------------------------------------------

func _process(delta: float) -> void:
	if is_showing():
		_pulse += delta
		_update_focus()
		queue_redraw()
		return
	if not active or shell == null or shell.game == null or TutorialProgress.tips_off:
		return
	if get_tree().paused or shell.pause_menu.is_open() or shell.settings.is_open() or shell.end_screen.is_open() \
			or shell.confirm.is_open() or (shell.how_to != null and shell.how_to.is_open()):
		return
	var now := moment()
	for id in _held.keys():
		if id != now:
			_held.erase(id)
	if now == &"":
		return
	_held[now] = float(_held.get(now, 0.0)) + delta
	if _held[now] >= settle:
		_held.erase(now)
		show_lesson(now)


## The lesson whose moment is now and that hasn't shown yet (&"" = none).
func moment() -> StringName:
	for id in TutorialPages.lesson_order():
		if not TutorialProgress.has_seen(id) and _is_moment(id):
			return id
	return &""


func _is_moment(id: StringName) -> bool:
	var game := shell.game
	if game == null or game.expedition == null or game.expedition.status != ExpeditionState.Status.CLIMBING:
		return false
	var enc: Node = game.encounter
	if game.expedition.pitch_mode:
		return _is_pitch_moment(id)
	var editor_open: bool = game.deck_editor.is_open() or (enc != null and enc.get("_editor") != null and enc._editor.is_open())
	match id:
		# The map's tips wait for its panels to finish sliding in, since
		# they point at them.
		&"map_first":
			return shell._map_idle() and not game.map_screen.intro_playing()
		&"map_back":
			return shell._map_idle() and not game.map_screen.intro_playing() and game.expedition.current() != null and TutorialProgress.has_seen(&"map_first")
		&"climb_first":
			return _window_kind(enc) == DecisionWindow.Kind.BEFORE_CLIMB and not editor_open
		&"climbing_first":
			return enc != null and TutorialProgress.has_seen(&"climb_first") and not editor_open \
					and not enc.hud.window_open() and not enc.is_section_over() and enc.runner.next_beat_index >= 1
		&"hazard_first":
			return _window_kind(enc) == DecisionWindow.Kind.HAZARD and not editor_open
		&"ledge_first":
			return _window_kind(enc) == DecisionWindow.Kind.REST and not editor_open
		&"top_out":
			return enc != null and enc.is_section_over() and enc.runner.result.completed \
					and not game.reward_screen.is_open() and not editor_open
		&"reward_first":
			return game.reward_screen.is_open() and not editor_open
		&"deck_first":
			return editor_open
		&"trader_first":
			return game.trader_screen.is_open() and not editor_open
	return false


## v0.3's moments. The first pitch teaches the turn itself (PitchScreen's
## own lesson), so nothing here shows while that lesson runs.
func _is_pitch_moment(id: StringName) -> bool:
	var game := shell.game
	var pitch := game.encounter as PitchScreen
	var pick_open: bool = game.pick_screen != null and game.pick_screen.is_open()
	var deck_open: bool = game.pitch_deck_view != null and game.pitch_deck_view.is_open()
	match id:
		# The map's tips wait for its panels to finish sliding in, since
		# they point at them.
		&"map_first":
			return shell._map_idle() and not game.map_screen.intro_playing()
		&"map_back":
			return shell._map_idle() and not game.map_screen.intro_playing() and game.expedition.current() != null and TutorialProgress.has_seen(&"map_first")
		&"pick_first":
			return pick_open and game.pick_screen.heading != "PRUE'S STALL" and not game.pick_screen.items.is_empty()
		&"trader_first":
			return pick_open and game.pick_screen.heading == "PRUE'S STALL"
		&"deck_first":
			return deck_open
		&"pitch_second":
			return _pitch_idle(pitch) and game.expedition.pitches_topped >= 1
		&"gear_first":
			return _pitch_idle(pitch) and not pitch.runner.gear.is_empty()
	return false


## A pitch on screen, waiting for the player's first card of a turn, with
## no lesson of its own running.
func _pitch_idle(pitch: PitchScreen) -> bool:
	return pitch != null and pitch.is_inside_tree() and pitch.visible and pitch.runner != null \
			and pitch.lesson_step < 0 and not pitch.busy and not pitch.done and pitch.runner.turn >= 1


## The kind of the decision window open in [param enc], or -1.
func _window_kind(enc: Node) -> int:
	if enc == null or not enc.hud.window_open() or enc.runner == null or enc.runner.window == null:
		return -1
	return enc.runner.window.kind


# ---- Showing a lesson ---------------------------------------------------------------------

## Shows [param id]'s tips now (pausing the game), and marks it seen.
func show_lesson(id: StringName) -> void:
	if _lessons.is_empty():
		_lessons = TutorialPages.lessons(shell.config if shell != null else null)
	if not _lessons.has(id):
		return
	lesson_id = id
	_tips = _lessons[id]
	tip_index = 0
	TutorialProgress.mark_seen(id)
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if shell != null:
		shell.menu_plaque.visible = false  # the shell's _process stops while paused
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)
	MenuSounds.play(&"click")
	_show_tip()
	lesson_shown.emit(id)


## True while the current tip shows its painting.
func picture_shown() -> bool:
	return is_showing() and _picture != null and _picture_rect.has_area()


func current_tip() -> Dictionary:
	return _tips[tip_index] if is_showing() and tip_index < _tips.size() else {}


func next_tip() -> void:
	if not is_showing():
		return
	if tip_index + 1 >= _tips.size():
		_close_lesson(true)
		return
	tip_index += 1
	MenuSounds.play(&"hover")
	_show_tip()


## Turns tips off for the rest of the guided run (How to play still has it all).
func turn_off() -> void:
	TutorialProgress.turn_tips_off()
	_close_lesson(true)
	active = false


func _close_lesson(sound: bool) -> void:
	var id := lesson_id
	lesson_id = &""
	_tips = []
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _paused_by_me:
		_paused_by_me = false
		get_tree().paused = false
	if sound:
		MenuSounds.play(&"click")
	lesson_closed.emit(id)


func _show_tip() -> void:
	var tip := current_tip()
	var many := _tips.size() > 1
	_kicker.text = "GUIDED CLIMB" + ("  ·  TIP %d OF %d" % [tip_index + 1, _tips.size()] if many else "")
	_title.text = String(tip.title)
	_text.text = String(tip.text)
	_next.text = "NEXT" if tip_index + 1 < _tips.size() else "GOT IT"
	_picture = TutorialPages.tip_picture(tip)
	_update_focus()
	_layout()


# ---- Where things are on screen ------------------------------------------------------------

func _update_focus() -> void:
	var f := focus_rect(StringName(current_tip().get("focus", &"")))
	if f != _focus:
		_focus = f
		_layout()


## The screen rect of the part of the game [param focus] names (empty when
## there is nothing to light up, or it isn't on screen).
func focus_rect(focus: StringName) -> Rect2:
	if shell == null or shell.game == null or focus == &"":
		return Rect2()
	var game := shell.game
	var enc: Node = game.encounter
	var r := Rect2()
	var pitch := enc as PitchScreen
	match focus:
		&"pitch_wall":
			if pitch != null:
				r = _rect_of(pitch.wall)
		&"pitch_stats":
			if pitch != null:
				r = _rect_of(pitch._stats)
		&"pitch_count":
			if pitch != null:
				r = _rect_of(pitch._count)
		&"pitch_rack":
			if pitch != null:
				r = _rect_of(pitch._rack)
		&"pick_cards":
			if game.pick_screen != null and game.pick_screen.is_open():
				for i in mini(game.pick_screen.items.size(), game.pick_screen._nodes.size()):
					var c := game.pick_screen._nodes[i] as Control
					var nr := Rect2(c.global_position, PitchCardView.SIZE)
					r = nr if not r.has_area() else r.merge(nr)
		&"map_legend":
			r = _rect_of(game.map_screen.legend)
		&"map_top":
			r = _rect_of(game.map_screen.top_bar)
		&"hud_header":
			if enc != null:
				r = _rect_of(enc.hud.top.header)
				if r.has_area():
					r = r.merge(Rect2(r.position.x + 40, r.end.y, 260, 30))
		&"hud_grip":
			if enc != null:
				r = _rect_of(enc.hud.top.grip_bar)
		&"hud_stamina":
			if enc != null:
				r = _rect_of(enc.hud.top.stamina_bar)
		&"hud_momentum":
			if enc != null:
				r = _rect_of(enc.hud.top.momentum)
		&"hud_score":
			if enc != null:
				# The score, the multiplier and the TARGET chip under them,
				# at the right end of the combo display.
				var c := _rect_of(enc.hud.top.combo)
				if c.has_area():
					r = Rect2(c.end.x - 196, c.position.y + 2, 196, 88)
		&"hud_row":
			if enc != null:
				r = _rect_of(enc.hud.row)
		&"hud_result":
			if enc != null:
				r = _rect_of(enc.hud.result_panel)
		&"window_ahead":
			if enc != null:
				r = _rect_of(enc.hud.decision._ahead)
		&"window_hand":
			if enc != null:
				r = _rect_of(enc.hud.decision._hand)
		&"window_preview":
			if enc != null:
				r = _rect_of(enc.hud.decision._preview)
	if not r.has_area():
		return Rect2()
	return r.grow(6).intersection(Rect2(Vector2.ZERO, size))


## [param c]'s screen rect; for a holder with no size of its own (the
## hand), the rect around its visible children.
func _rect_of(c: Control) -> Rect2:
	if c == null or not c.is_visible_in_tree():
		return Rect2()
	if c.size.x >= 2.0 and c.size.y >= 2.0:
		return c.get_global_rect()
	var r := Rect2()
	for child in c.get_children():
		if child is Control and child.is_visible_in_tree() and child.size.x >= 2.0:
			var cr: Rect2 = child.get_global_rect()
			r = cr if not r.has_area() else r.merge(cr)
	return r


func _layout() -> void:
	if _title == null:
		return
	var vs := size
	var text_h := UIStyle.text_height(_text.text, UIStyle.body_bold(), 17, CARD_W - PAD * 2) + 8
	var pic_w := PICTURE_W + 16.0 if _picture != null else 0.0
	var h := PAD + 18 + 34 + text_h + 16 + 40 + PAD
	if _picture != null:
		h = maxf(h, PICTURE_MIN_H)
	var w := CARD_W + pic_w
	var pos: Vector2
	var gap := 18.0
	if not _focus.has_area():
		pos = Vector2((vs.x - w) * 0.5, (vs.y - h) * 0.42)
	else:
		var cx := clampf(_focus.get_center().x - w * 0.5, 16, vs.x - w - 16)
		if _focus.end.y + gap + h <= vs.y - 12:
			pos = Vector2(cx, _focus.end.y + gap)
		elif _focus.position.y - gap - h >= 12:
			pos = Vector2(cx, _focus.position.y - gap - h)
		else:
			# Beside it, on the side with more room.
			var cy := clampf(_focus.get_center().y - h * 0.5, 12, vs.y - h - 12)
			if vs.x - _focus.end.x >= _focus.position.x:
				pos = Vector2(minf(_focus.end.x + gap, vs.x - w - 12), cy)
			else:
				pos = Vector2(maxf(_focus.position.x - gap - w, 12), cy)
	_card = Rect2(pos.round(), Vector2(w, h))
	_picture_rect = Rect2(_card.position + Vector2(16, 18), Vector2(PICTURE_W, h - 34)) if _picture != null else Rect2()
	var x := _card.position.x + PAD + pic_w
	var y := _card.position.y + PAD
	_kicker.position = Vector2(x, y - 4)
	_title.position = Vector2(x, y + 12)
	_text.position = Vector2(x, y + 52)
	_text.size = Vector2(CARD_W - PAD * 2, text_h)
	_next.position = Vector2(_card.end.x - PAD - _next.size.x, _card.end.y - PAD - _next.size.y)
	_off.position = Vector2(x, _card.end.y - PAD - _off.size.y)
	queue_redraw()


func _draw() -> void:
	if not is_showing():
		return
	var dim := Color(0.04, 0.025, 0.02, 0.6)
	var full := Rect2(Vector2.ZERO, size)
	if _focus.has_area():
		var f := _focus
		draw_rect(Rect2(0, 0, size.x, f.position.y), dim)
		draw_rect(Rect2(0, f.end.y, size.x, size.y - f.end.y), dim)
		draw_rect(Rect2(0, f.position.y, f.position.x, f.size.y), dim)
		draw_rect(Rect2(f.end.x, f.position.y, size.x - f.end.x, f.size.y), dim)
		var glow := 0.55 + 0.45 * sin(_pulse * 4.0)
		draw_style_box(UIStyle.box(Color.TRANSPARENT, 8, Color(UIStyle.GOLD, 0.35 * glow), 6), f.grow(4))
		draw_style_box(UIStyle.box(Color.TRANSPARENT, 6, UIStyle.BURNT.lightened(0.2), 3), f)
	else:
		draw_rect(full, dim)
	UIStyle.draw_panel(self, _card, 12)
	draw_rect(Rect2(_card.position.x + 12, _card.position.y + 5, _card.size.x - 24, 3), UIStyle.BURNT)
	if _picture != null and _picture_rect.has_area():
		draw_style_box(UIStyle.box(UIStyle.EARTH_DEEP, 6), _picture_rect.grow(3))
		ArtSlots.draw_cover(self, _picture, _picture_rect)
		draw_style_box(UIStyle.box(Color.TRANSPARENT, 5, Color(UIStyle.BURNT, 0.8), 2), _picture_rect.grow(1))
	# A small diamond on the edge that faces the lit-up part.
	if _focus.has_area():
		var c := _card
		var p: Vector2
		if c.position.y >= _focus.end.y:
			p = Vector2(clampf(_focus.get_center().x, c.position.x + 24, c.end.x - 24), c.position.y)
		elif c.end.y <= _focus.position.y:
			p = Vector2(clampf(_focus.get_center().x, c.position.x + 24, c.end.x - 24), c.end.y)
		elif c.position.x >= _focus.end.x:
			p = Vector2(c.position.x, clampf(_focus.get_center().y, c.position.y + 24, c.end.y - 24))
		else:
			p = Vector2(c.end.x, clampf(_focus.get_center().y, c.position.y + 24, c.end.y - 24))
		UIStyle.draw_diamond(self, p, 9, UIStyle.INK)
		UIStyle.draw_diamond(self, p, 7, UIStyle.BURNT)


# ---- Input ---------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_showing():
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	if not is_showing():
		return
	match keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_RIGHT:
			next_tip()
		KEY_ESCAPE:
			_close_lesson(true)
		KEY_X:
			turn_off()


func _gui_input(event: InputEvent) -> void:
	# The backdrop eats clicks while a tip shows; a click outside the card
	# does nothing, so a stray click never skips a tip.
	if is_showing() and event is InputEventMouseButton:
		accept_event()
