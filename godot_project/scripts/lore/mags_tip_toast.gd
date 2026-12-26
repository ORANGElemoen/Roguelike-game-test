class_name MagsTipToast
extends Control
## Mags's first-time tips on screen (MagsTips, polish item 17): a small
## note with her portrait and one line, the first time a profile meets a
## hazard, a slip, a trader and a major challenge. It doesn't pause the
## game or take any keys: it fades in, stays long enough to read, and fades
## out; a click on it closes it early. VoiceDirector speaks the line
## (voice/mags/mags_tip_<moment>) under the Voices setting; the words show
## either way, at the Text size setting.
##
## GameShell owns it, beside the guided climb's coach. Never during a
## guided run: the coach teaches the same moments there.

## A tip started.
signal shown(moment: StringName)
## The line to speak (VoiceDirector listens).
signal spoke(voice_id: String)

## Seconds a moment must hold before its tip shows, so screens finish opening.
const SETTLE := 0.6
const FADE := 0.3
## Reading time: a base plus a little per letter, so longer lines stay longer.
const HOLD_BASE := 4.5
const HOLD_PER_CHAR := 0.045
## Width of the note: wide and low over the climb (between the side panels,
## above the hand), narrower at Prue's stall (bottom left, under the cards).
const WIDTH := 600.0
const WIDTH_TRADER := 470.0
## Gap from the bottom of the screen to the note's bottom edge.
const CLIMB_BOTTOM := 268.0
## At the stall, low enough to leave the cards' notes (up to four lines) clear.
const TRADER_BOTTOM := 96.0
const PAD := 16.0
const PORTRAIT := Vector2(92, 108)
const BASE_TITLE := 12
const BASE_TEXT := 16

var shell: GameShell
var settle: float = SETTLE
## The tip showing (&"" = none).
var moment: StringName = &""
var _time: float = 0.0
var _hold: float = 0.0
var _held: Dictionary = {}
## A slip happened in this climb and its tip hasn't shown yet.
var _slip_pending: bool = false
var _card: Rect2 = Rect2()
var _portrait: LorePortrait
var _title: Label
var _text: Label
## Takes clicks on the note (closes it); the rest of the screen stays live.
var _hit: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_hit = Control.new()
	_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_hit.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			close()
			_hit.accept_event())
	add_child(_hit)
	_portrait = LorePortrait.new()
	_portrait.character = &"mags"
	_portrait.size = PORTRAIT
	add_child(_portrait)
	_title = UIStyle.label(self, "", BASE_TITLE, UIStyle.SANDSTONE_LIGHT, UIStyle.body_heavy())
	_text = UIStyle.label(self, "", BASE_TEXT, UIStyle.CREAM, UIStyle.body_bold(), 0, WIDTH - PORTRAIT.x - PAD * 3)
	get_tree().node_added.connect(_on_node_added)
	resized.connect(_layout)


## Listens for slips in every climb (ClimbPresenter.moment).
func _on_node_added(n: Node) -> void:
	if n is ClimbPresenter:
		n.moment.connect(func(kind: StringName, _r: BeatResolution) -> void:
			if kind == &"slip":
				_slip_pending = true)


func is_showing() -> bool:
	return moment != &""


func _process(delta: float) -> void:
	if is_showing():
		if not _still_there():
			close()
			return
		_time += delta
		var a := clampf(_time / FADE, 0.0, 1.0) * clampf((_hold - _time) / FADE, 0.0, 1.0)
		modulate.a = a
		if _time >= _hold:
			close()
		return
	var now := current_moment()
	for id in _held.keys():
		if id != now:
			_held.erase(id)
	if now == &"":
		return
	_held[now] = float(_held.get(now, 0.0)) + delta
	if _held[now] >= settle:
		_held.erase(now)
		show_tip(now)


## The tip whose moment is now and that this profile hasn't seen (&"" = none).
func current_moment() -> StringName:
	if not _can_show():
		if shell == null or shell.game == null or shell.game.encounter == null:
			_slip_pending = false
		return &""
	for id in MagsTips.order():
		if not MagsTips.has_seen(id) and _is_moment(id):
			return id
	return &""


## False once the screen the tip is about has gone (the stall closed, the
## climb ended): the note goes with it.
func _still_there() -> bool:
	if shell == null or shell.game == null:
		return false
	if shell.game.expedition != null and shell.game.expedition.pitch_mode:
		match moment:
			&"trader":
				return _prue_open()
			&"p_fingertips":
				return shell.game.encounter == null
		# The pitch tips go when the pitch ends: the hidden pitch screen
		# stays under the reward pick, and the note covered the picks.
		var ps := shell.game.encounter as PitchScreen
		return ps != null and ps.visible and not ps.done
	if moment == &"trader":
		return shell.game.trader_screen.is_open()
	return shell.game.encounter != null


func _prue_open() -> bool:
	var pk: PitchPickScreen = shell.game.pick_screen
	return pk != null and pk.is_open() and pk.heading == "PRUE'S STALL"


func _can_show() -> bool:
	if shell == null or shell.game == null or shell.game.expedition == null:
		return false
	if shell.coach != null and shell.coach.active:
		return false
	if shell.game.expedition.status != ExpeditionState.Status.CLIMBING:
		return false
	if get_tree().paused or shell.pause_menu.is_open() or shell.settings.is_open() or shell.end_screen.is_open() \
			or shell.confirm.is_open() or (shell.how_to != null and shell.how_to.is_open()):
		return false
	if shell.story != null and shell.story.is_open():
		return false
	if shell.loading != null and shell.loading.is_showing():
		return false
	return true


func _is_moment(id: StringName) -> bool:
	var game := shell.game
	var enc: Node = game.encounter
	if game.expedition != null and game.expedition.pitch_mode:
		return _is_pitch_moment(id)
	match id:
		&"hazard":
			return _window_kind(enc) == DecisionWindow.Kind.HAZARD
		&"slip":
			return _slip_pending and enc != null
		&"trader":
			return game.trader_screen.is_open()
		&"major":
			return enc != null and enc.route != null and enc.route.is_major_challenge() \
					and _window_kind(enc) == DecisionWindow.Kind.BEFORE_CLIMB
	return false


## v0.3's moments: on a pitch waiting for a card (its own lesson done),
## at Prue's stall, or back on the map after Fingertips caught you.
func _is_pitch_moment(id: StringName) -> bool:
	var game := shell.game
	var ps := game.encounter as PitchScreen
	var on_pitch := ps != null and ps.visible and ps.runner != null and ps.runner.turn >= 1 \
			and ps.lesson_step < 0 and not ps.busy and not ps.done
	match id:
		&"p_storm":
			return on_pitch and ps.pitch.is_storm
		&"p_major":
			return on_pitch and ps.pitch.is_crux
		&"p_serac":
			if not on_pitch:
				return false
			for t in [ps.runner.turn, ps.runner.turn + 1, ps.runner.turn + 2]:
				if int(ps.pitch.intent(t).kind) == PitchDefinition.IntentKind.SERAC:
					return true
			return false
		&"trader":
			return _prue_open()
		&"p_fingertips":
			return game.expedition.fingertips_used and shell._map_idle()
	return false


func _window_kind(enc: Node) -> int:
	if enc == null or enc.hud == null or not enc.hud.window_open() or enc.runner == null or enc.runner.window == null:
		return -1
	return enc.runner.window.kind


## Shows [param id]'s tip now and marks it seen for this profile.
func show_tip(id: StringName) -> void:
	if not MagsTips.LINES.has(id):
		return
	moment = id
	if id == &"slip":
		_slip_pending = false
	MagsTips.mark_seen(id)
	var s := UIStyle.text_scale()
	_title.text = String(MagsTips.TITLES.get(id, "MAGS"))
	_title.add_theme_font_size_override("font_size", roundi(BASE_TITLE * s))
	_text.text = MagsTips.caption(id)
	_text.add_theme_font_size_override("font_size", roundi(BASE_TEXT * s))
	_time = 0.0
	_hold = maxf(HOLD_BASE + HOLD_PER_CHAR * MagsTips.line(id).length(), voice_seconds(id) + 1.0)
	modulate.a = 0.0
	visible = true
	_layout()
	shown.emit(id)
	spoke.emit(MagsTips.voice_id(id))


## How long Mags's recorded line for [param id] plays (0 when it won't be
## heard), so the note stays up until she has finished speaking.
static func voice_seconds(id: StringName) -> float:
	if GameSettings.voices == 0:
		return 0.0
	var path := VoiceDirector._file(MagsTips.voice_id(id))
	if path == "":
		return 0.0
	var stream := VoiceDirector._load_any(path)
	return stream.get_length() if stream != null else 0.0


func close() -> void:
	moment = &""
	visible = false
	if _hit != null:
		_hit.size = Vector2.ZERO


func _layout() -> void:
	if _text == null or not is_showing():
		return
	var s := UIStyle.text_scale()
	var vs := size
	var trader := moment in [&"trader", &"p_fingertips"]
	var w := minf((WIDTH_TRADER if trader else WIDTH) * s, vs.x - 32.0)
	var text_w := w - PORTRAIT.x - PAD * 3
	_text.custom_minimum_size.x = text_w
	_text.size.x = text_w
	var text_h := UIStyle.text_height(_text.text, UIStyle.body_bold(), roundi(BASE_TEXT * s), text_w)
	var h := maxf(PORTRAIT.y + PAD * 2, PAD + 22 * s + text_h + PAD)
	# On a climb: low in the middle, between the hazard panel and the
	# outcome preview, just above the hand. At Prue's stall: bottom left,
	# under the cards, clear of her greeting and the Next button.
	var pos := Vector2(24.0, vs.y - TRADER_BOTTOM - h) if trader \
			else Vector2((vs.x - w) * 0.5, vs.y - CLIMB_BOTTOM - h)
	_card = Rect2(pos.round(), Vector2(w, h))
	_hit.position = _card.position
	_hit.size = _card.size
	_portrait.position = _card.position + Vector2(PAD, (h - PORTRAIT.y) * 0.5)
	var x := _card.position.x + PAD * 2 + PORTRAIT.x
	_title.position = Vector2(x, _card.position.y + PAD - 2)
	_text.position = Vector2(x, _card.position.y + PAD + 20 * s)
	_text.size.y = text_h
	queue_redraw()


func _draw() -> void:
	if not is_showing():
		return
	UIStyle.draw_panel(self, _card, 12)
	draw_rect(Rect2(_card.position.x + 12, _card.position.y + 5, _card.size.x - 24, 3), UIStyle.BURNT)

