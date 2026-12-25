class_name DailyScreen
extends ArtScreen
## Daily Climb on the main menu (Stage 9, "something new today", 24 Dec
## 2026), on the painted mountain like Choose your climb. On the left,
## today's mountain as Mags has chalked it: the date, the kit, the day's two
## twists, your best today, your best Daily ever and how many you've
## played, and Climb today's mountain. On the right, the challenge routes
## chalked up on the side of the board: a row each with a chalk tick once
## summited and a padlock until the one before is done, and under the list
## the picked route's odd rule, kit and who put it up.
##
## Nothing here is timed and nothing is lost by staying away: no streak, no
## countdown to tomorrow's mountain, and a run only starts on Enter.
##
## Keys: ↑ ↓ move between today's climb and the routes, ← → jump between
## the two sides, Enter climbs the picked one, Esc goes back.

## Today's climb (&"daily") or a challenge route's id was picked.
signal start_requested(special: StringName)

const LOCKED_LINE := "Opens after your first finished run"

var profile: PlayerProfile
var config: ExpeditionConfig
var today_button: MenuPlaque
var route_button: MenuPlaque
var back_button: MenuPlaque
var _shade: Control
var _ui: Control
## 0 = today's climb, 1.. = ChallengeRoutes.ROUTES[focus - 1].
var _focus: int = 0
## The last route row picked (→ goes back to it).
var _last_route: int = 1
var _date: String = ""
var _row_rects: Array = []
var _card_rect := Rect2()
var _detail_rect := Rect2()


## Whether [param p] has the Daily Climb: after its first finished run (a
## new profile meets the guided climb first).
static func daily_open(p: PlayerProfile) -> bool:
	return p != null and p.runs_finished >= 1


func _build() -> void:
	_shade = Control.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(_draw_shade)
	add_child(_shade)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	today_button = MenuPlaque.new()
	today_button.text = "CLIMB TODAY'S MOUNTAIN"
	today_button.subtitle = "Enter"
	today_button.primary = true
	today_button.pressed.connect(func() -> void: _start(&"daily"))
	add_child(today_button)
	route_button = MenuPlaque.new()
	route_button.text = "CLIMB THIS ROUTE"
	route_button.subtitle = "Enter"
	route_button.pressed.connect(func() -> void:
		var r := focused_route()
		if not r.is_empty():
			_start(StringName(r.id)))
	add_child(route_button)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.subtitle = "Esc"
	back_button.pressed.connect(func() -> void:
		MenuSounds.play(&"back")
		close())
	add_child(back_button)
	today_button.hovered.connect(func() -> void: _set_focus(0))
	route_button.hovered.connect(func() -> void:
		if _focus == 0:
			_set_focus(_last_route))


func _update_hints() -> void:
	if back_button == null:
		return
	var pad := InputMode.using_pad()
	today_button.subtitle = InputMode.pad_name("accept") if pad else "Enter"
	route_button.subtitle = today_button.subtitle
	back_button.subtitle = InputMode.pad_name("back") if pad else "Esc"


## Opens on today's mountain for [param p].
func open_for(p: PlayerProfile, base: ExpeditionConfig) -> void:
	profile = p
	config = base
	_date = DailyClimb.today()
	open()
	_set_focus(0)


## The date shown ("YYYY-MM-DD").
func date() -> String:
	return _date


func focus_index() -> int:
	return _focus


## The route picked on the right ({} while today's climb is picked).
func focused_route() -> Dictionary:
	if _focus <= 0 or _focus > ChallengeRoutes.ROUTES.size():
		return {}
	return ChallengeRoutes.ROUTES[_focus - 1]


func _start(special: StringName) -> void:
	if not is_open() or profile == null:
		return
	if SpecialRuns.is_daily(special):
		if not daily_open(profile):
			return
	elif not ChallengeRoutes.is_open(special, profile):
		sfx("ui_deny", -6.0)
		return
	close()
	start_requested.emit(special)


## Enter: climbs what's picked.
func confirm() -> void:
	if _focus == 0:
		today_button.press()
	else:
		route_button.press()


func _set_focus(i: int) -> void:
	_focus = clampi(i, 0, ChallengeRoutes.ROUTES.size())
	if _focus > 0:
		_last_route = _focus
	today_button.focused = _focus == 0
	var r := focused_route()
	route_button.focused = _focus > 0
	route_button.disabled = r.is_empty() or not ChallengeRoutes.is_open(StringName(r.id), profile)
	route_button.text = "CLIMB THIS ROUTE" if not route_button.disabled or r.is_empty() else "LOCKED"
	if _ui != null:
		_ui.queue_redraw()


# ---- Layout --------------------------------------------------------------------------

func _k() -> float:
	return clampf(size.y / 720.0, 0.8, 1.6)


func _left_x() -> float:
	return maxf(48.0, size.x * 0.06)


func _right_rect() -> Rect2:
	var x := size.x * 0.53
	return Rect2(x, 0, size.x * 0.955 - x, size.y)


func _layout() -> void:
	if _ui == null:
		return
	for c in [_shade, _ui]:
		c.position = Vector2.ZERO
		c.size = size
	var k := _k()
	var x := _left_x()
	var lw := size.x * 0.42
	_card_rect = Rect2(x, size.y * 0.09 + 36 * k + 62 * k, lw, 326 * k)
	today_button.size = Vector2(minf(lw, 380 * k), 58 * k)
	today_button.position = Vector2(x, _card_rect.end.y + 16 * k)
	back_button.size = Vector2(200 * k, 50 * k)
	back_button.position = Vector2(x, size.y - 50 * k - 30)
	var r := _right_rect()
	var top := size.y * 0.09 + 40 * k
	var rh := 44.0 * k
	_row_rects = []
	for i in ChallengeRoutes.ROUTES.size():
		_row_rects.append(Rect2(r.position.x, top + i * (rh + 4 * k), r.size.x, rh))
	var below: float = (_row_rects[_row_rects.size() - 1] as Rect2).end.y + 12 * k
	route_button.size = Vector2(300 * k, 54 * k)
	route_button.position = Vector2(r.end.x - 300 * k, size.y - 54 * k - 30)
	_detail_rect = Rect2(r.position.x, below, r.size.x, route_button.position.y - below - 14 * k)
	_ui.queue_redraw()
	_shade.queue_redraw()


func _process(delta: float) -> void:
	if not is_open():
		return
	_time += delta
	if intro < 1.0:
		_ui.queue_redraw()


# ---- Drawing -----------------------------------------------------------------------------

func _draw_shade() -> void:
	ArtScreen.draw_left_shade(_shade, size, 0.55, 0.82)
	var steps := 14
	var reach := 0.52
	for i in steps:
		var x0 := size.x * (1.0 - reach * i / steps)
		var x1 := size.x * (1.0 - reach * (i + 1) / steps)
		var a0 := 0.78 * pow(1.0 - float(i) / steps, 1.3)
		var a1 := 0.78 * pow(1.0 - float(i + 1) / steps, 1.3)
		var c0 := Color(0.07, 0.04, 0.04, a0)
		var c1 := Color(0.07, 0.04, 0.04, a1)
		_shade.draw_polygon(PackedVector2Array([Vector2(x1, 0), Vector2(x0, 0), Vector2(x0, size.y), Vector2(x1, size.y)]), PackedColorArray([c1, c0, c0, c1]))
	UIStyle.draw_vgradient(_shade, Rect2(0, size.y * 0.82, size.x, size.y * 0.18), Color(0.05, 0.03, 0.03, 0), Color(0.05, 0.03, 0.03, 0.6))


func _draw_ui() -> void:
	if profile == null:
		return
	var k := _k()
	var x := _left_x()
	var y := size.y * 0.09
	# Kicker and title, like the main menu's.
	var kick := "THE SENT-DOWN INN  ·  %s" % DailyClimb.pretty(_date).to_upper()
	var kf := UIStyle.body_heavy()
	var kw := kf.get_string_size(kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
	UIStyle.draw_ribbon(_ui, Rect2(Vector2(x - 4, y), Vector2(kw + 42 * k, 26 * k)), UIStyle.BURNT_DEEP, 10 * k)
	_ui.draw_string(kf, Vector2(x + 14 * k, y + 18 * k), kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UIStyle.CREAM)
	y += 36 * k
	var f := UIStyle.display_font(900)
	var fs := int(50 * k)
	var pos := Vector2(x, y + fs)
	_ui.draw_string_outline(f, pos + Vector2(0, 4), "DAILY CLIMB", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.08, 0.04, 0.03, 0.55))
	_ui.draw_string_outline(f, pos, "DAILY CLIMB", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UIStyle.INK)
	_ui.draw_string(f, pos, "DAILY", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.CREAM)
	var dw := f.get_string_size("DAILY ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_ui.draw_string(f, pos + Vector2(dw, 0), "CLIMB", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.SANDSTONE_LIGHT)
	_draw_today(k)
	_draw_routes(k)


## Today's mountain, chalked on parchment.
func _draw_today(k: float) -> void:
	var r := _card_rect
	var a := clampf(intro * 2.0, 0.0, 1.0)
	_ui.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.3), 10), r.grow(4))
	UIStyle.draw_parchment(_ui, r, 8)
	if _focus == 0:
		_ui.draw_style_box(UIStyle.box(Color(0, 0, 0, 0), 9, Color(UIStyle.GOLD, 0.85), 3), r.grow(5))
	var ink := UIStyle.INK
	var soft := UIStyle.INK_SOFT
	var hand := UIStyle.hand_font()
	var p := r.position + Vector2(20 * k, 0)
	var w := r.size.x - 40 * k
	_ui.draw_string(hand, p + Vector2(0, 34 * k), "Today's mountain", HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k), Color(ink, a))
	var seed_text := "Mountain %d" % DailyClimb.seed_for(_date)
	var sw := UIStyle.body_heavy().get_string_size(seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x
	_ui.draw_string(UIStyle.body_heavy(), p + Vector2(w - sw, 30 * k), seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), Color(soft, a))
	var kit := Unlocks.kit_preset(DailyClimb.kit_for(_date))
	_ui.draw_string(UIStyle.body_bold(), p + Vector2(0, 56 * k), "%s  ·  Standard grade  ·  the same for everyone today" % kit.display_name, HORIZONTAL_ALIGNMENT_LEFT, w, int(13 * k), Color(soft, a))
	_ui.draw_line(p + Vector2(0, 66 * k), p + Vector2(w, 66 * k), Color(ink, 0.3 * a), 1.5)
	var ty := 90.0 * k
	for t in DailyClimb.twists_for(_date):
		UIStyle.draw_diamond(_ui, p + Vector2(6 * k, ty - 6 * k), 5 * k, Color(UIStyle.BURNT, a))
		_ui.draw_string(UIStyle.body_heavy(), p + Vector2(18 * k, ty), String(t.name), HORIZONTAL_ALIGNMENT_LEFT, w - 18 * k, int(18 * k), Color(ink, a))
		_ui.draw_multiline_string(UIStyle.body_bold(), p + Vector2(18 * k, ty + 21 * k), DailyClimb.twist_text(t, config, _date), HORIZONTAL_ALIGNMENT_LEFT, w - 18 * k, int(14 * k), 2, Color(soft, a))
		ty += 66 * k
	_ui.draw_line(p + Vector2(0, ty - 10 * k), p + Vector2(w, ty - 10 * k), Color(ink, 0.3 * a), 1.5)
	# Your numbers: today's best, the best ever, how many played.
	var best := profile.best_daily(_date)
	var ever := profile.best_daily_ever()
	var cells := [
		["BEST TODAY", UIStyle.thousands(best) if best >= 0 else "Not yet"],
		["BEST DAILY EVER", UIStyle.thousands(ever) if ever >= 0 else "-"],
		["DAILY CLIMBS", str(profile.daily_played)],
	]
	var cw := w / 3.0
	for i in cells.size():
		var cx := p.x + cw * i + cw * 0.5
		UIStyle.draw_text_centered(_ui, UIStyle.body_heavy(), Vector2(cx, r.position.y + ty + 8 * k), cells[i][0], int(11 * k), Color(soft, a))
		UIStyle.draw_text_centered(_ui, UIStyle.display_font(800), Vector2(cx, r.position.y + ty + 34 * k), cells[i][1], int(24 * k), Color(UIStyle.BURNT_DEEP if i == 0 else ink, a))
	var mags := "Climb it as often as you like, love. I only chalk up your best." if daily_open(profile) else LOCKED_LINE + "."
	_ui.draw_string(hand, Vector2(p.x, r.end.y - 16 * k), mags, HORIZONTAL_ALIGNMENT_LEFT, w, int(20 * k), Color(soft, a))


## The challenge routes: a row each, then the picked one's details.
func _draw_routes(k: float) -> void:
	var rr := _right_rect()
	var head_y := (_row_rects[0] as Rect2).position.y - 14 * k
	var done := ChallengeRoutes.done_count(profile)
	_ui.draw_string(UIStyle.body_heavy(), Vector2(rr.position.x, head_y), "CHALLENGE ROUTES", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIStyle.GOLD if _focus > 0 else UIStyle.SANDSTONE_LIGHT)
	var count := "%d of %d ticked" % [done, ChallengeRoutes.ROUTES.size()]
	var cw := UIStyle.body_heavy().get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x
	_ui.draw_string(UIStyle.body_heavy(), Vector2(rr.end.x - cw, head_y), count, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIStyle.CREAM_DIM)
	for i in ChallengeRoutes.ROUTES.size():
		_draw_route_row(i, _row_rects[i], k)
	_draw_detail(k)


func _draw_route_row(i: int, r: Rect2, k: float) -> void:
	var route: Dictionary = ChallengeRoutes.ROUTES[i]
	var id := StringName(route.id)
	var open := ChallengeRoutes.is_open(id, profile)
	var got := ChallengeRoutes.is_done(id, profile)
	var focused := _focus == i + 1
	var appear := clampf(intro * 3.0 - i * 0.18, 0.0, 1.0)
	var rr := r
	rr.position.x += (1.0 - appear) * 30.0 * k
	var fill := Color(0.12, 0.08, 0.06, 0.72 * appear) if open else Color(0.08, 0.07, 0.07, 0.6 * appear)
	_ui.draw_style_box(UIStyle.box(fill, 8, Color(UIStyle.GOLD, 0.9 * appear) if focused else Color(UIStyle.SANDSTONE, 0.18 * appear), 2 if focused else 1), rr)
	if focused:
		UIStyle.draw_diamond(_ui, Vector2(rr.position.x - 12 * k, rr.get_center().y), 5 * k, UIStyle.BURNT)
	# The box: a chalk tick once done, a padlock while locked.
	var box := Rect2(rr.position + Vector2(12 * k, rr.size.y * 0.5 - 11 * k), Vector2(22 * k, 22 * k))
	if open:
		_ui.draw_rect(box, Color(UIStyle.CREAM, 0.55 * appear), false, 1.5)
		if got:
			var a := box.position + Vector2(3, 11) * k
			var b := box.position + Vector2(9, 18) * k
			var c := box.position + Vector2(26, -4) * k
			var tick := PackedVector2Array([a, b, c])
			_ui.draw_polyline(tick, Color(0, 0, 0, 0.5 * appear), 6.0 * k, true)
			_ui.draw_polyline(tick, Color(0.97, 0.96, 0.9, appear), 3.5 * k, true)
	else:
		_padlock(box.get_center(), 8.0 * k, Color(UIStyle.CREAM_DIM, 0.7 * appear))
	var name_col := UIStyle.CREAM if open else UIStyle.CREAM_DIM.darkened(0.2)
	var tx := box.end.x + 12 * k
	_ui.draw_string(UIStyle.display_font(800), Vector2(tx, rr.position.y + 20 * k), String(route.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, rr.size.x * 0.5, int(17 * k), Color(name_col, appear))
	var kit := Unlocks.kit_preset(StringName(route.kit))
	var sub := kit.display_name + ("  ·  Grade %d" % int(route.grade) if int(route.grade) > 0 else "")
	if not open:
		sub = ChallengeRoutes.lock_text(id, profile)
	_ui.draw_string(UIStyle.body_bold(), Vector2(tx, rr.position.y + 37 * k), sub, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - (tx - rr.position.x) - 90 * k, int(12 * k), Color(UIStyle.CREAM_DIM, appear))
	var who := "from %s" % String(route.who)
	var ww := UIStyle.body_bold().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x
	_ui.draw_string(UIStyle.body_bold(), Vector2(rr.end.x - ww - 12 * k, rr.position.y + 20 * k), who, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), Color(UIStyle.SANDSTONE_LIGHT, 0.8 * appear))
	if got:
		var dt := "DONE"
		var dw := UIStyle.body_heavy().get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k)).x
		_ui.draw_string(UIStyle.body_heavy(), Vector2(rr.end.x - dw - 12 * k, rr.position.y + 37 * k), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k), Color(UIStyle.GOOD.lightened(0.3), appear))


## The picked route on parchment: its odd rule, kit, mountain and who put
## it up (or, with today's climb picked, what the routes are).
func _draw_detail(k: float) -> void:
	var r := _detail_rect
	if r.size.y < 40.0:
		return
	_ui.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.28), 10), r.grow(3))
	UIStyle.draw_parchment(_ui, r, 8)
	var ink := UIStyle.INK
	var soft := UIStyle.INK_SOFT
	var hand := UIStyle.hand_font()
	var p := r.position + Vector2(16 * k, 0)
	var w := r.size.x - 32 * k
	var route := focused_route()
	if route.is_empty():
		_ui.draw_string(hand, p + Vector2(0, 30 * k), "Routes the regulars chalked up", HORIZONTAL_ALIGNMENT_LEFT, w, int(24 * k), ink)
		_ui.draw_multiline_string(UIStyle.body_bold(), p + Vector2(0, 54 * k), "Each is one mountain, one kit and one odd rule. The first opens with your first summit; each next one when you summit the one before. Ticks stay for good.", HORIZONTAL_ALIGNMENT_LEFT, w, int(13 * k), 4, soft)
		return
	var id := StringName(route.id)
	var open := ChallengeRoutes.is_open(id, profile)
	_ui.draw_string(hand, p + Vector2(0, 30 * k), String(route.name), HORIZONTAL_ALIGNMENT_LEFT, w * 0.6, int(26 * k), ink)
	var meta := "Mountain %d" % ChallengeRoutes.seed_of(route)
	var mw := UIStyle.body_heavy().get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x
	_ui.draw_string(UIStyle.body_heavy(), p + Vector2(w - mw, 26 * k), meta, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), soft)
	_ui.draw_multiline_string(UIStyle.body_heavy(), p + Vector2(0, 54 * k), ChallengeRoutes.rule_text(route), HORIZONTAL_ALIGNMENT_LEFT, w, int(14 * k), 3, ink)
	var line := "\"%s\" - %s" % [String(route.line), String(route.who)] if open else ChallengeRoutes.lock_text(id, profile)
	_ui.draw_multiline_string(hand, Vector2(p.x, r.end.y - 44 * k), line, HORIZONTAL_ALIGNMENT_LEFT, w, int(19 * k), 2, UIStyle.BURNT_DEEP if open else soft)


func _padlock(c: Vector2, s: float, col: Color) -> void:
	_ui.draw_arc(c + Vector2(0, -s * 0.35), s * 0.55, PI, TAU, 12, col, 2.0, true)
	_ui.draw_rect(Rect2(c + Vector2(-s * 0.8, -s * 0.3), Vector2(s * 1.6, s * 1.2)), col)


# ---- Input -------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _card_rect.has_point(event.position):
			_set_focus(0)
			return
		for i in _row_rects.size():
			if (_row_rects[i] as Rect2).has_point(event.position):
				if _focus == i + 1 and event.double_click:
					confirm()
				_set_focus(i + 1)
				MenuSounds.play(&"hover")
				return
	elif event is InputEventMouseButton:
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_ESCAPE:
			back_button.press()
		KEY_UP:
			_set_focus(posmod(_focus - 1, ChallengeRoutes.ROUTES.size() + 1))
			MenuSounds.play(&"hover")
		KEY_DOWN, KEY_TAB:
			_set_focus(posmod(_focus + 1, ChallengeRoutes.ROUTES.size() + 1))
			MenuSounds.play(&"hover")
		KEY_LEFT:
			_set_focus(0)
			MenuSounds.play(&"hover")
		KEY_RIGHT:
			_set_focus(_last_route)
			MenuSounds.play(&"hover")
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			confirm()
