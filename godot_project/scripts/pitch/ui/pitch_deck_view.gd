class_name PitchDeckView
extends Control
## The v0.3 deck and gear rack, opened with the Deck button or D on the map,
## at a reward, a camp, Prue's stall or an event: every card you carry (hover
## one to bring it forward, click or right-click it to read it, U or the
## button to see them all upgraded) and the rack in firing order. The rack can
## be reordered here (playtest, 26 Dec 2026): it fires left to right and an
## add after a multiplier is worth less, so where a piece sits matters.
## Click a piece (or Tab / a controller's RB) to pick it up, then ← → (or
## click another slot) to move it; Enter or a second click puts it down.

signal closed

const TILE_SCALE := 0.62
var _open: bool = false
var _cards: Array[PitchCardView] = []
var _e: ExpeditionState
var _tiles: Array[Control] = []
## The rack slot picked up to move (-1 = none).
var held: int = -1
## Every card shown as its upgraded version, with what changes picked out.
var upgrades: bool = false
var _up_btn: FeelButton
var _close_btn: FeelButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_up_btn = FeelButton.make("View upgrades", FeelButton.Tone.SECONDARY, KeyBindings.label(KEY_U), Vector2(230, 44))
	_up_btn.font_px = 16
	_up_btn.pressed.connect(toggle_upgrades)
	add_child(_up_btn)
	_close_btn = FeelButton.make("Close", FeelButton.Tone.PRIMARY, "Esc", Vector2(150, 44))
	_close_btn.font_px = 16
	_close_btn.pressed.connect(close)
	add_child(_close_btn)


func toggle_upgrades() -> void:
	upgrades = not upgrades
	PitchAudio.sfx("card_upgrade" if upgrades else "card_pickup", 1.0, -10.0)
	_build_cards()
	queue_redraw()


func is_open() -> bool:
	return _open


func open(e: ExpeditionState) -> void:
	_e = e
	held = -1
	upgrades = false
	size = get_viewport_rect().size
	_build_cards()
	_build_rack()
	visible = true
	_open = true
	PitchAudio.sfx("card_shuffle", 1.0, -8.0)
	queue_redraw()


func _build_cards() -> void:
	for v in _cards:
		v.queue_free()
	_cards.clear()
	_up_btn.position = Vector2(size.x - 24 - 150 - 8 - 230, 14)
	_up_btn.text = "Hide upgrades" if upgrades else "View upgrades"
	_up_btn.tone = FeelButton.Tone.GOOD if upgrades else FeelButton.Tone.SECONDARY
	_close_btn.position = Vector2(size.x - 24 - 150, 14)
	_close_btn.key_text = "B" if InputMode.using_pad() else "Esc"
	var keys := _e.climb_deck.duplicate()
	keys.sort()
	# As big as they fit between the heading and the rack.
	const TOP := 78.0
	var area := Vector2(size.x - 80.0, slot_rect(0).position.y - 58.0 - TOP)
	var how := PitchPileView.fit(keys.size(), area)
	var sc := minf(how[0], 0.9)
	var per_row: int = how[1]
	var cw := PitchCardView.SIZE.x * sc
	var ch := PitchCardView.SIZE.y * sc
	var gap := PitchPileView.GAP
	var rows := ceili(keys.size() / float(per_row))
	var x0 := (size.x - (per_row * cw + (per_row - 1) * gap)) * 0.5
	var y0 := TOP + maxf(0.0, (area.y - (rows * (ch + gap) - gap)) * 0.5)
	for i in keys.size():
		var card := PitchCardLibrary.from_key(keys[i])
		var up := card.upgrade() if upgrades else null
		var v := PitchCardView.new().setup(up if up != null else card).with_chalk()
		v.show_changes = up != null
		v.modulate = Color(0.62, 0.62, 0.66) if upgrades and up == null else Color.WHITE
		v.pressed.connect(func(cv: PitchCardView) -> void: CardInspector.open(cv.card))
		v.scale = Vector2(sc, sc)
		# Hovered, a card grows to full size from its top edge's middle (so the
		# top row stays on screen) and can be read.
		v.base_scale = sc
		v.zoom = 1.06 / sc - 1.0
		v.pivot_offset = Vector2(PitchCardView.SIZE.x * 0.5, 0)
		v.home = Vector2(x0 + (i % per_row) * (cw + gap), y0 + (i / per_row) * (ch + gap)) - Vector2(PitchCardView.SIZE.x * (1.0 - sc) * 0.5, 0)
		v.position = v.home
		add_child(v)
		_cards.append(v)


func close() -> void:
	if not _open:
		return
	_open = false
	held = -1
	visible = false
	closed.emit()


## Where rack slot [param i] sits.
func slot_rect(i: int) -> Rect2:
	var tw := PitchCardView.SIZE.x * TILE_SCALE * 0.82
	var th := PitchCardView.SIZE.y * TILE_SCALE * 0.82
	var gap := 18.0
	var x0 := (size.x - (PitchGear.RACK_SIZE * tw + (PitchGear.RACK_SIZE - 1) * gap)) * 0.5
	return Rect2(Vector2(x0 + i * (tw + gap), size.y - th - 64), Vector2(tw, th))


func _build_rack() -> void:
	for t in _tiles:
		t.queue_free()
	_tiles.clear()
	for i in _e.gear.size():
		var tile := PitchPanel.new()
		var r := slot_rect(i)
		tile.size = PitchCardView.SIZE
		tile.scale = Vector2.ONE * (r.size.x / PitchCardView.SIZE.x)
		tile.position = r.position - Vector2(0, 14.0 if i == held else 0.0)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		var gid: StringName = _e.gear[i]
		var slot := i
		tile.painter = func(ci: Control) -> void: PitchPickScreen.paint_gear(ci, gid, slot == held, str(slot + 1))
		tile.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_click_slot(slot)
				accept_event())
		add_child(tile)
		_tiles.append(tile)
	queue_redraw()


func _click_slot(i: int) -> void:
	if held < 0:
		pick_up(i)
	elif held == i:
		put_down()
	else:
		move_held_to(i)


## Picks up the piece in slot [param i] to move it.
func pick_up(i: int) -> void:
	if i < 0 or i >= _e.gear.size():
		return
	held = i
	PitchAudio.sfx("card_pickup", 1.0, -8.0)
	_build_rack()


func put_down() -> void:
	if held < 0:
		return
	held = -1
	PitchAudio.sfx("card_drop_play", 1.0, -10.0)
	_build_rack()


## Moves the held piece to slot [param to] and keeps holding it there.
func move_held_to(to: int) -> void:
	if held < 0:
		return
	to = clampi(to, 0, _e.gear.size() - 1)
	if _e.move_gear(held, to):
		held = to
		PitchAudio.sfx("gear_clink", 1.0, -6.0)
		_build_rack()


## What a plain Reach climbs with the rack as it stands, as count steps
## and the total (first move of a turn, Flow x1, no terrain).
static func rack_example(e: ExpeditionState) -> Dictionary:
	var p := PitchDefinition.make(100.0, 0, 1)
	p.bands = [&"rock", &"rock", &"rock"]
	var r := PitchRunner.new()
	r.setup(p, ["reach"], e.gear, maxi(e.grip, 1), maxi(e.max_grip, 1), true, e.pitches_topped)
	return r.score_move(PitchCardLibrary.make(&"reach"))


func _unhandled_input(ev: InputEvent) -> void:
	if not _open or not (ev is InputEventKey):
		return
	# Nothing behind it (a reward, Prue's stall) hears a key while it's open.
	get_viewport().set_input_as_handled()
	if not ev.pressed or ev.echo:
		return
	var k: Key = ev.keycode
	var n := _e.gear.size()
	if k == KEY_TAB and n > 0:
		if held < 0:
			pick_up(n - 1 if ev.shift_pressed else 0)
		else:
			pick_up(posmod(held + (-1 if ev.shift_pressed else 1), n))
	elif k in [KEY_LEFT, KEY_RIGHT] and held >= 0:
		move_held_to(held + (-1 if k == KEY_LEFT else 1))
	elif k >= KEY_1 and k <= KEY_5 and int(k - KEY_1) < n:
		_click_slot(int(k - KEY_1))
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE] and held >= 0:
		put_down()
	elif k in [KEY_D, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		close()
	elif k == KEY_U:
		toggle_upgrades()


func _gui_input(e: InputEvent) -> void:
	if _open and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		close()


func _draw() -> void:
	if not _open or _e == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.05, 0.9))
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), Vector2(size.x * 0.5, 36), "YOUR DECK  ·  %d CARDS" % _e.climb_deck.size(), 30, UIStyle.GOLD, 5)
	# The rack: a heading, an arrow for the firing order, the empty slots.
	var first := slot_rect(0)
	var last := slot_rect(PitchGear.RACK_SIZE - 1)
	var head_y := first.position.y - 34
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(size.x * 0.5, head_y), "GEAR RACK  ·  FIRES LEFT TO RIGHT ON EVERY MOVE", 14, UIStyle.CREAM)
	var arrow_y := head_y + 12
	draw_line(Vector2(first.position.x, arrow_y), Vector2(last.end.x, arrow_y), Color(UIStyle.GOLD, 0.6), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(last.end.x + 10, arrow_y), Vector2(last.end.x - 2, arrow_y - 6), Vector2(last.end.x - 2, arrow_y + 6)]), Color(UIStyle.GOLD, 0.8))
	for i in range(_e.gear.size(), PitchGear.RACK_SIZE):
		var r := slot_rect(i)
		draw_style_box(UIStyle.box(Color(UIStyle.CHARCOAL_2, 0.7), 10, UIStyle.CHARCOAL_3, 2), r)
		UIStyle.draw_text_centered(self, UIStyle.body_font(), r.get_center(), "empty", 13, UIStyle.CHARCOAL_3.lightened(0.3))
	# What the rack does to a plain move, so the order's effect reads.
	var line := ""
	if not _e.gear.is_empty():
		var ex := rack_example(_e)
		var parts: PackedStringArray = []
		for s in ex.steps:
			if s.op == "=":
				parts.append("Reach %s m" % PitchFormat.metres(s.value))
			elif s.op == "+":
				parts.append("+%s %s" % [PitchFormat.metres(s.value), s.label])
			else:
				parts.append("x%s %s" % [str(snappedf(s.value, 0.01)), s.label])
		line = "A Reach with this rack:  %s  =  %s m" % [",  ".join(parts), PitchFormat.metres(ex.metres)]
	else:
		line = "No gear yet: storm pitches, major challenges and Prue's stall have it."
	UIStyle.draw_text_centered(self, UIStyle.body_bold(), Vector2(size.x * 0.5, size.y - 40), line, 15, UIStyle.GOLD if not _e.gear.is_empty() else UIStyle.CREAM_DIM)
	var hint := "Right-click a card to read it  ·  D or Esc to close"
	if _e.gear.size() > 1:
		hint = "Right-click a card to read it  ·  Click a piece or press Tab, then ← → to move it  ·  adds before multipliers climb further  ·  D or Esc to close"
	if InputMode.using_pad():
		hint = "RB or LB pick a piece, then ← → to move it  ·  B or Y to close" if _e.gear.size() > 1 else "B or Y to close"
	if held >= 0:
		hint = "← → move %s  ·  %s to put it down" % [PitchGear.get_gear(_e.gear[held]).title, "A" if InputMode.using_pad() else "Enter or click it"]
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(size.x * 0.5, size.y - 16), hint, 13, UIStyle.CREAM_DIM)
