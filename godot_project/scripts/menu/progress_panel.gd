class_name ProgressPanel
extends ArtScreen
## Progress (main menu): the Summit Log. Your milestones are flags on a
## trail up the painted mountain, from base camp to the summit; the grades
## are stars over the peak. Reached flags burn gold and the lit trail runs
## up to the highest one, where a little climber stands. Point at a flag or
## a star (or step with the arrow keys) and a note card shows what it takes
## and what it unlocks, with the real card or the kit's cards.
##
## Opening it draws the trail up the mountain, pops the flags in on the
## way and walks the climber up. Everything is placed on the painting
## (MenuArt.layer_point), so it stays on the mountain at any window shape
## and moves with the parallax.
##
## The tally board (v0.2): how many TallyBoard lines are chalked up, under
## the milestones, and B or its plaque opens the board (TallyBoardPanel).
##
## The chalk line (Stage 7, ChalkLine): under the totals, the lifetime
## points on Mags's line, the bar to the next mark and what it opens. G or
## its plaque opens Mags's guidebook (GuidebookPanel).
##
## Kits and ladders (Stage 8): the fourth total is the kit ladders, a
## small 4 x 9 chalk grid (kits by grades) with the ticks counted; L or a
## click on it opens the full grid (LadderPanel), with the card marks.
##
## Past runs (v0.3, RunHistoryPanel): H or its plaque opens every finished
## run of the profile, with its height, biggest move, cards and ending.
##
## Keys: ← → (or ↑ ↓) step through the flags and stars, R June's pages,
## B the tally board, G the guidebook, L the kit ladders, H past runs,
## Esc or Enter back.

signal register_requested

var profile: PlayerProfile
var back_button: MenuPlaque
## June's register pages (RegisterBook).
var register_button: MenuPlaque
var board_button: MenuPlaque
var board_panel: TallyBoardPanel
var guide_button: MenuPlaque
var guide_panel: GuidebookPanel
var ladder_panel: LadderPanel
var history_button: MenuPlaque
var history_panel: RunHistoryPanel
## Where the mini ladder grid sits (click it to open the kit ladders).
var _ladder_rect: Rect2
## [goal, reward, reached] for each milestone, in Unlocks order.
var rows: Array = []
## [label, value, HudIcon.Kind] down the left side.
var chips: Array = []
## 0..7 the trail's flags, 8..15 the grade stars (Grade 1 to 8); -1 none.
var selected: int = -1

var _shade: Control
var _left: Control
var _scene: Control
var _note: Control
var _note_lines: Array = []   # [text, size, color, font] drawn on the parchment
var _note_bar := Vector2(-1, -1)   # progress [current, goal], -1 = none
var _note_reward_y: float = 0.0
var _reward_holder: Control
var _hint: Label
var _base_config: ExpeditionConfig
## The trail's milestones (every one but the grade-3 summit, which sits on its star).
var _trail: Array = []
var _star_milestone: Dictionary = {}
var _pts: PackedVector2Array = []      # the trail's sampled polyline, base camp first
var _lens: PackedFloat32Array = []     # length along the polyline at each sample
var _marker_len: PackedFloat32Array = []   # length along the trail at each flag
var _marker_pos: Array = []
var _star_pos: Array = []
var _top: int = -1                     # highest reached flag (-1 = none)
var _pop := {}                         # flag index → when it popped (for the bounce)

## Where the trail goes on the massif painting (fractions of the picture):
## base camp, then a flag per milestone, switching back and forth up the
## big peak's face to the summit flag.
const BASE_UV := Vector2(0.515, 0.655)
const FLAG_UV := [
	Vector2(0.555, 0.615), Vector2(0.660, 0.578), Vector2(0.588, 0.517), Vector2(0.678, 0.465),
	Vector2(0.602, 0.410), Vector2(0.668, 0.347), Vector2(0.613, 0.272), Vector2(0.632, 0.152),
]
## The grade stars in the sky around the summit, Grade 1 to 8.
const STAR_UV := [
	Vector2(0.391, 0.262), Vector2(0.424, 0.181), Vector2(0.467, 0.119), Vector2(0.519, 0.079),
	Vector2(0.581, 0.062), Vector2(0.690, 0.067), Vector2(0.743, 0.105), Vector2(0.776, 0.167),
]
const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const NOTE_W := 300.0
const GREEN := Color("3f6b24")


func _build() -> void:
	_base_config = load("res://resources/expedition/expedition_config.tres")
	_shade = Control.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(_draw_shade)
	add_child(_shade)
	_scene = Control.new()
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.draw.connect(_draw_scene)
	add_child(_scene)
	_left = Control.new()
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.draw.connect(_draw_left)
	add_child(_left)
	_note = Control.new()
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.draw.connect(_draw_note)
	_note.visible = false
	add_child(_note)
	_reward_holder = Control.new()
	_reward_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.add_child(_reward_holder)
	_hint = UIStyle.label(self, "Point at a flag or a star   ·   ← → step through   ·   R June's pages   ·   B the tally board   ·   G the guidebook   ·   L kit ladders   ·   H past runs   ·   Esc back", 13, UIStyle.CREAM_DIM, UIStyle.body_bold(), 4)
	back_button = MenuPlaque.new()
	back_button.text = "BACK"
	back_button.subtitle = "Esc"
	back_button.primary = true
	back_button.focused = true
	back_button.pressed.connect(func() -> void:
		MenuSounds.play(&"back")
		close())
	add_child(back_button)
	register_button = MenuPlaque.new()
	register_button.text = "JUNE'S PAGES"
	register_button.subtitle = "R"
	register_button.pressed.connect(func() -> void:
		MenuSounds.play(&"click")
		register_requested.emit())
	add_child(register_button)
	board_button = MenuPlaque.new()
	board_button.text = "THE TALLY BOARD"
	board_button.subtitle = "B"
	board_button.pressed.connect(func() -> void:
		MenuSounds.play(&"click")
		open_board())
	add_child(board_button)
	guide_button = MenuPlaque.new()
	guide_button.text = "MAGS'S GUIDEBOOK"
	guide_button.subtitle = "G"
	guide_button.pressed.connect(func() -> void:
		MenuSounds.play(&"click")
		open_guidebook())
	add_child(guide_button)
	history_button = MenuPlaque.new()
	history_button.text = "PAST RUNS"
	history_button.subtitle = "H"
	history_button.pressed.connect(func() -> void:
		MenuSounds.play(&"click")
		open_history())
	add_child(history_button)
	# The board and the guidebook open over everything above.
	board_panel = TallyBoardPanel.new()
	add_child(board_panel)
	guide_panel = GuidebookPanel.new()
	add_child(guide_panel)
	ladder_panel = LadderPanel.new()
	add_child(ladder_panel)
	history_panel = RunHistoryPanel.new()
	add_child(history_panel)
	for m in Unlocks.milestones():
		if m.id == &"summit_grade_3":
			_star_milestone = m
		else:
			_trail.append(m)


func _update_hints() -> void:
	if _hint == null:
		return
	if InputMode.using_pad():
		_hint.text = "%s step through the flags and stars   ·   %s back" % [InputMode.pad_name("dpad"), InputMode.pad_name("back")]
		back_button.subtitle = InputMode.pad_name("back")
	else:
		_hint.text = "Point at a flag or a star   ·   ← → step through   ·   R June's pages   ·   B the tally board   ·   G the guidebook   ·   L kit ladders   ·   H past runs   ·   Esc back"
		back_button.subtitle = "Esc"


func open_for(p: PlayerProfile) -> void:
	profile = p
	guide_button.subtitle = "G  ·  %d of %d ticked" % [Guidebook.done_count(p), Guidebook.goals().size()]
	var logged := RunHistory.entries(0, p).size()
	history_button.subtitle = "H  ·  %d run%s" % [logged, "" if logged == 1 else "s"]
	chips = [
		["RUNS FINISHED", str(p.runs_finished), HudIcon.Kind.MOVE],
		["SUMMITS", str(p.summits), HudIcon.Kind.FLAG],
		["BEST RUN", "%s m" % UIStyle.thousands(p.pitch_best_metres), HudIcon.Kind.SCORE] if ExpeditionGame.use_pitch else ["BEST SCORE", UIStyle.thousands(p.best_score), HudIcon.Kind.SCORE],
		["KIT LADDERS  ·  L", "%d of %d" % [LadderPanel.ticked_count(p), LadderPanel.cell_count()], HudIcon.Kind.DIFFICULT],
	]
	rows = []
	for m in Unlocks.milestones():
		rows.append([String(m.goal), Unlocks.reward_text(m), p.has_unlocked(m.id)])
	_top = -1
	for i in _trail.size():
		if p.has_unlocked(_trail[i].id):
			_top = i
	_pop.clear()
	selected = -1
	_note.visible = false
	open()
	_update_geometry()
	sfx("trail_footsteps", -4.0)


func reached_count() -> int:
	var n := 0
	for r in rows:
		if r[2]:
			n += 1
	return n


func _k() -> float:
	return clampf(size.y / 720.0, 0.8, 1.6)


func _layout() -> void:
	if _scene == null:
		return
	for c in [_shade, _scene, _left]:
		c.position = Vector2.ZERO
		c.size = size
	var k := _k()
	var x := maxf(48.0, size.x * 0.06)
	# Five plaques along the bottom, narrower on a narrow window.
	var bw := minf(236 * k, (size.x - x * 2.0 - 56 * k) / 5.0)
	back_button.size = Vector2(bw, 54 * k)
	back_button.position = Vector2(x, size.y - 54 * k - 44)
	register_button.size = Vector2(bw, 54 * k)
	register_button.position = back_button.position + Vector2(back_button.size.x + 14 * k, 0)
	board_button.size = Vector2(bw, 54 * k)
	board_button.position = register_button.position + Vector2(register_button.size.x + 14 * k, 0)
	guide_button.size = Vector2(bw, 54 * k)
	guide_button.position = board_button.position + Vector2(board_button.size.x + 14 * k, 0)
	history_button.size = Vector2(bw, 54 * k)
	history_button.position = guide_button.position + Vector2(guide_button.size.x + 14 * k, 0)
	_hint.position = Vector2(x, size.y - 30)
	_shade.queue_redraw()
	_left.queue_redraw()
	_place_note()


func _process(delta: float) -> void:
	if not is_open():
		return
	_time += delta
	_update_geometry()
	_scene.queue_redraw()
	if intro < 1.0:
		_left.queue_redraw()
	if _note.visible:
		_place_note()


# ---- Geometry ----------------------------------------------------------------------------

func _update_geometry() -> void:
	var raw: Array = [art.layer_point("massif", BASE_UV)]
	for uv in FLAG_UV:
		raw.append(art.layer_point("massif", uv))
	# A smooth trail through the points (Catmull-Rom), 10 samples a leg.
	_pts = PackedVector2Array()
	for i in raw.size() - 1:
		var p0: Vector2 = raw[maxi(i - 1, 0)]
		var p1: Vector2 = raw[i]
		var p2: Vector2 = raw[i + 1]
		var p3: Vector2 = raw[mini(i + 2, raw.size() - 1)]
		for s in 10:
			var t := s / 10.0
			_pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	_pts.append(raw[raw.size() - 1])
	_lens = PackedFloat32Array([0.0])
	for i in range(1, _pts.size()):
		_lens.append(_lens[i - 1] + _pts[i].distance_to(_pts[i - 1]))
	_marker_len = PackedFloat32Array()
	_marker_pos = []
	for i in FLAG_UV.size():
		_marker_len.append(_lens[(i + 1) * 10])
		_marker_pos.append(raw[i + 1])
	_star_pos = []
	for uv in STAR_UV:
		_star_pos.append(art.layer_point("massif", uv))


func _total_len() -> float:
	return _lens[_lens.size() - 1] if not _lens.is_empty() else 0.0


## The point at [param d] along the trail.
func _at(d: float) -> Vector2:
	if _pts.is_empty():
		return Vector2.ZERO
	d = clampf(d, 0.0, _total_len())
	for i in range(1, _pts.size()):
		if _lens[i] >= d:
			var span := _lens[i] - _lens[i - 1]
			var t := 0.0 if span <= 0.0 else (d - _lens[i - 1]) / span
			return _pts[i - 1].lerp(_pts[i], t)
	return _pts[_pts.size() - 1]


## The part of the trail between [param a] and [param b] along it.
func _span(a: float, b: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if b <= a or _pts.is_empty():
		return out
	out.append(_at(a))
	for i in _pts.size():
		if _lens[i] > a and _lens[i] < b:
			out.append(_pts[i])
	out.append(_at(b))
	return out


## How far the trail has drawn itself in (the intro).
func _reveal() -> float:
	# A little past the summit, so its flag pops in too.
	return (_total_len() + 80.0) * clampf(intro * 1.15, 0.0, 1.0)


## How far up the lit trail goes: to the highest reached flag.
func _lit_len() -> float:
	return _marker_len[_top] if _top >= 0 and _top < _marker_len.size() else 0.0


## 0..1: the flag pops in as the drawing trail reaches it.
func _marker_shown(i: int) -> float:
	if i >= _marker_len.size():
		return 0.0
	return clampf((_reveal() - _marker_len[i]) / 60.0, 0.0, 1.0)


func _star_shown(g: int) -> float:
	return clampf(intro * 2.2 - 0.9 - g * 0.06, 0.0, 1.0)


# ---- Drawing -----------------------------------------------------------------------------

func _draw_shade() -> void:
	# Dusk settles over the mountain so the trail's lights read.
	_shade.draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.05, 0.1, 0.22))
	ArtScreen.draw_left_shade(_shade, size, 0.5, 0.78)
	UIStyle.draw_vgradient(_shade, Rect2(0, size.y * 0.8, size.x, size.y * 0.2), Color(0.05, 0.03, 0.03, 0), Color(0.05, 0.03, 0.03, 0.6))


func _draw_scene() -> void:
	if _pts.is_empty():
		return
	var k := _k()
	var reveal := _reveal()
	# Constellation lines between the grade stars, lit between open grades.
	for g in range(1, _star_pos.size()):
		var shown := minf(_star_shown(g - 1), _star_shown(g))
		if shown <= 0.0:
			continue
		var open := profile != null and g + 1 <= profile.highest_grade
		var col := Color(UIStyle.GOLD, 0.55 * shown) if open else Color(UIStyle.CREAM_DIM, 0.18 * shown)
		dashed(_scene, PackedVector2Array([_star_pos[g - 1], _star_pos[g]]), col, 1.4, 5.0, 6.0, 0.0)
	# The faint trail up to the summit, as dashes.
	dashed(_scene, _span(0.0, minf(reveal, _total_len())), Color(UIStyle.CREAM, 0.4), 2.0 * k, 7.0 * k, 7.0 * k, 0.0)
	# The lit trail to the highest flag: a glow, a bright core, marching sparks.
	var lit := _span(0.0, minf(reveal, _lit_len()))
	if lit.size() >= 2:
		_scene.draw_polyline(lit, Color(UIStyle.GOLD, 0.22), 9.0 * k, true)
		_scene.draw_polyline(lit, Color(UIStyle.SANDSTONE_LIGHT, 0.9), 3.0 * k, true)
		dashed(_scene, lit, Color(1, 0.95, 0.8, 0.95), 2.0 * k, 3.0 * k, 14.0 * k, _time * 26.0)
	# Base camp.
	var base := _pts[0]
	_draw_tent(base, 12.0 * k)
	_label(base + Vector2(0, 24 * k), "BASE CAMP", 11, UIStyle.CREAM)
	# Flags.
	for i in _marker_pos.size():
		var shown := _marker_shown(i)
		if shown <= 0.0:
			continue
		if not _pop.has(i):
			_pop[i] = _time
			if profile != null and profile.has_unlocked(_trail[i].id):
				sfx("trigger_tick", -8.0)
		_draw_flag(i, _marker_pos[i], k)
	# The climber, walking up to the highest flag.
	# It stands just beside its flag, so the flag stays in view.
	var walk := clampf((intro - 0.35) / 0.65, 0.0, 1.0)
	var beside := (24.0 if _top == _trail.size() - 1 else 19.0) * k
	_draw_climber(_at(_lit_len() * walk) + Vector2(-beside, 0), k)
	# Grade stars.
	for g in _star_pos.size():
		var shown := _star_shown(g)
		if shown > 0.0:
			_draw_star(g, _star_pos[g], k, shown)


func _draw_flag(i: int, p: Vector2, k: float) -> void:
	var reached := profile != null and profile.has_unlocked(_trail[i].id)
	var sel := selected == i
	var bounce := 1.0
	if _pop.has(i):
		var t := (_time - float(_pop[i])) / 0.35
		bounce = sin(clampf(t, 0.0, 1.0) * PI * 0.5) + sin(clampf(t, 0.0, 1.0) * PI) * 0.35
	var summit := i == _trail.size() - 1
	var r := (13.0 if summit else 10.0) * k * bounce * (1.25 if sel else 1.0)
	if r <= 0.5:
		return
	if reached:
		var pulse := 0.5 + 0.5 * sin(_time * 2.4 + i)
		_scene.draw_circle(p, r * (1.9 + 0.25 * pulse), Color(UIStyle.GOLD, 0.16 + 0.08 * pulse))
		_scene.draw_circle(p, r + 2.5 * k, UIStyle.INK)
		_scene.draw_circle(p, r, UIStyle.GOLD)
		_scene.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.4, Color(1, 1, 1, 0.28))
		# A little pennant on a pole.
		var pole := p + Vector2(-r * 0.2, r * 0.5)
		_scene.draw_line(pole, pole + Vector2(0, -r * 1.05), UIStyle.INK, maxf(1.5, 1.6 * k), true)
		_scene.draw_colored_polygon(PackedVector2Array([pole + Vector2(0, -r * 1.05), pole + Vector2(r * 0.8, -r * 0.8), pole + Vector2(0, -r * 0.55)]), UIStyle.BURNT_DEEP)
	else:
		_scene.draw_circle(p, r + 2.0 * k, Color(0.05, 0.03, 0.03, 0.85))
		_scene.draw_circle(p, r, Color(0.2, 0.17, 0.16, 0.95))
		_scene.draw_arc(p, r, 0, TAU, 28, Color(UIStyle.CREAM_DIM, 0.75), 1.5 * k, true)
		UIStyle.draw_text_centered(_scene, UIStyle.body_heavy(), p + Vector2(0, 0.5), str(i + 1), int(12 * k), UIStyle.CREAM_DIM)
	if sel:
		_scene.draw_arc(p, r + 6.0 * k, 0, TAU, 40, Color(UIStyle.CREAM, 0.9), 2.0 * k, true)
	if summit:
		_label(p + Vector2(0, -r - 16 * k), "THE SUMMIT", 12, UIStyle.GOLD if reached else UIStyle.CREAM)


func _draw_star(g: int, p: Vector2, k: float, shown: float) -> void:
	var grade := g + 1
	var open := profile != null and grade <= profile.highest_grade
	var sel := selected == FLAG_UV.size() + g
	var tw := 0.5 + 0.5 * sin(_time * (1.6 + g * 0.37) + g * 1.7)
	var r := (7.0 + (2.0 if sel else 0.0)) * k * shown
	if open:
		_scene.draw_circle(p, r * (2.6 + tw * 0.6), Color(UIStyle.GOLD, 0.12 * shown))
		_sparkle(p, r * (1.6 + tw * 0.25), Color(1, 0.93, 0.7, shown))
		_scene.draw_circle(p, r * 0.45, Color(1, 1, 0.92, shown))
	else:
		_scene.draw_circle(p, r * 0.5, Color(UIStyle.CREAM_DIM, (0.35 + 0.15 * tw) * shown))
		_scene.draw_arc(p, maxf(r * 1.05, 1.0), 0, TAU, 20, Color(UIStyle.CREAM_DIM, 0.3 * shown), 1.0, true)
	if sel:
		_scene.draw_arc(p, r * 2.2, 0, TAU, 32, Color(UIStyle.CREAM, 0.85), 1.6 * k, true)
	if grade == Unlocks.GRADE_GOAL and not _star_milestone.is_empty():
		# The Grade III summit's reward hangs on its star.
		var got := profile != null and profile.has_unlocked(_star_milestone.id)
		UIStyle.draw_diamond(_scene, p + Vector2(r * 1.9, -r * 1.4), 4.0 * k * shown, UIStyle.GOLD if got else Color(UIStyle.SANDSTONE, 0.8))
	_label(p + Vector2(0, r * 1.6 + 9 * k), ROMAN[grade], 11, Color(UIStyle.GOLD if open else UIStyle.CREAM_DIM, shown))


func _sparkle(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * TAU / 8.0 - PI / 2.0
		var rr := r if i % 2 == 0 else r * 0.32
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	_scene.draw_colored_polygon(pts, col)


func _draw_tent(p: Vector2, r: float) -> void:
	_scene.draw_circle(p + Vector2(0, -r * 0.3), r * 1.7, Color(UIStyle.BURNT, 0.2 + 0.07 * sin(_time * 3.0)))
	_scene.draw_colored_polygon(PackedVector2Array([p + Vector2(-r, r * 0.45), p + Vector2(0, -r), p + Vector2(r, r * 0.45)]), UIStyle.BURNT_DEEP)
	_scene.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.3, r * 0.45), p + Vector2(0, -r * 0.2), p + Vector2(r * 0.3, r * 0.45)]), Color(1, 0.8, 0.45))


func _draw_climber(p: Vector2, k: float) -> void:
	# A small figure with a headlamp: legs, body, pack, head.
	var s := 9.0 * k
	var ink := UIStyle.INK
	if intro < 1.0:
		p.y += sin(_time * 12.0) * 0.8 * k
	_scene.draw_circle(p + Vector2(0, -s * 1.6), s * 2.0, Color(1, 0.85, 0.5, 0.16))
	_scene.draw_line(p + Vector2(-s * 0.35, 0), p + Vector2(-s * 0.1, -s * 1.0), ink, 2.4 * k)
	_scene.draw_line(p + Vector2(s * 0.35, 0), p + Vector2(s * 0.1, -s * 1.0), ink, 2.4 * k)
	_scene.draw_rect(Rect2(p + Vector2(-s * 0.62, -s * 1.95), Vector2(s * 0.36, s * 0.85)), UIStyle.EARTH)
	_scene.draw_rect(Rect2(p + Vector2(-s * 0.32, -s * 2.0), Vector2(s * 0.64, s * 1.05)), UIStyle.BURNT)
	_scene.draw_circle(p + Vector2(0, -s * 2.35), s * 0.36, Color("f0c9a0"))
	_scene.draw_circle(p + Vector2(s * 0.28, -s * 2.45), s * 0.13, Color(1, 0.96, 0.75))


func _label(p: Vector2, text: String, fs: int, col: Color) -> void:
	UIStyle.draw_text_centered(_scene, UIStyle.body_heavy(), p, text, int(fs * _k()), col, 4)


## Dashes along [param line], each [param dash] long with [param gap]
## between; [param offset] slides them along the line (marching).
static func dashed(ci: CanvasItem, line: PackedVector2Array, col: Color, width: float, dash: float, gap: float, offset: float) -> void:
	if line.size() < 2:
		return
	var period := dash + gap
	var phase := fposmod(offset, period)
	var acc := 0.0
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var seg := a.distance_to(b)
		if seg <= 0.0:
			continue
		var start := acc
		var end := acc + seg
		var d := floorf((start - phase) / period) * period + phase
		while d < end:
			var s0 := maxf(d, start)
			var s1 := minf(d + dash, end)
			if s1 > s0:
				ci.draw_line(a.lerp(b, (s0 - start) / seg), a.lerp(b, (s1 - start) / seg), col, width, true)
			d += period
		acc = end


func _draw_left() -> void:
	var k := _k()
	var x := maxf(48.0, size.x * 0.06)
	var y := size.y * 0.09
	var kick := "BETWEEN RUNS"
	var kf := UIStyle.body_heavy()
	var kw := kf.get_string_size(kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
	UIStyle.draw_ribbon(_left, Rect2(Vector2(x - 4, y), Vector2(kw + 42 * k, 26 * k)), UIStyle.BURNT_DEEP, 10 * k)
	_left.draw_string(kf, Vector2(x + 14 * k, y + 18 * k), kick, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), UIStyle.CREAM)
	y += 36 * k
	var f := UIStyle.display_font(900)
	var fs := int(50 * k)
	for word in ["SUMMIT", "LOG"]:
		var pos := Vector2(x, y + fs)
		_left.draw_string_outline(f, pos + Vector2(0, 4), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0.08, 0.04, 0.03, 0.55))
		_left.draw_string_outline(f, pos, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UIStyle.INK)
		_left.draw_string(f, pos, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.CREAM if word == "SUMMIT" else UIStyle.SANDSTONE_LIGHT)
		y += fs * 1.02
	y += 14 * k
	_left.draw_line(Vector2(x, y), Vector2(x + 110 * k, y), Color(UIStyle.SANDSTONE, 0.7), 2.0)
	UIStyle.draw_diamond(_left, Vector2(x + 122 * k, y), 5 * k, UIStyle.BURNT)
	_left.draw_line(Vector2(x + 134 * k, y), Vector2(x + 244 * k, y), Color(UIStyle.SANDSTONE, 0.7), 2.0)
	y += 22 * k
	# The totals, each a big number with its icon, sliding in one by one.
	for i in chips.size():
		var appear := clampf(intro * 3.0 - i * 0.25, 0.0, 1.0)
		if appear <= 0.0:
			continue
		var cy := y + i * 50 * k
		var dx := (1.0 - appear) * -24.0
		HudIcon.paint(_left, chips[i][2], Vector2(x + 13 * k + dx, cy + 18 * k), 22 * k, Color(UIStyle.SANDSTONE_LIGHT, appear))
		_left.draw_string(UIStyle.display_font(800), Vector2(x + 38 * k + dx, cy + 27 * k), chips[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(27 * k), Color(UIStyle.GOLD, appear))
		_left.draw_string(UIStyle.body_heavy(), Vector2(x + 40 * k + dx, cy + 43 * k), chips[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), Color(UIStyle.CREAM_DIM, appear))
		if chips[i][0] == "SUMMITS" and profile != null and profile.summits > 0:
			# Summit Tally: the summits chalked up beside the number.
			var nw := UIStyle.display_font(800).get_string_size(chips[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(27 * k)).x
			StoryArt.draw_tally(_left, Vector2(x + 52 * k + nw + dx, cy + 18 * k), 20 * k, k * 0.6, mini(profile.summits, 20), appear)
		if chips[i][0].begins_with("KIT LADDERS") and profile != null:
			var nw := UIStyle.display_font(800).get_string_size(chips[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(27 * k)).x
			_ladder_rect = Rect2(Vector2(x + 52 * k + maxf(nw, 80 * k), cy + 2 * k), Vector2(9 * 11 * k, 4 * 11 * k))
			_draw_mini_ladders(_ladder_rect.position + Vector2(dx, 0), k, appear)
	y += chips.size() * 50 * k + 12 * k
	# Milestones reached, as a bar that fills.
	var n := reached_count()
	var total := maxi(rows.size(), 1)
	var bw := 244 * k
	_left.draw_string(UIStyle.body_heavy(), Vector2(x, y + 12 * k), "MILESTONES  %d OF %d" % [n, rows.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIStyle.SANDSTONE_LIGHT)
	var bar := Rect2(x, y + 20 * k, bw, 10 * k)
	_left.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.45), 5, Color(UIStyle.SANDSTONE, 0.4), 1), bar)
	var fill := bar.size.x * float(n) / total * clampf(intro * 1.5, 0.0, 1.0)
	if fill > 2.0:
		_left.draw_style_box(UIStyle.box(UIStyle.GOLD, 5), Rect2(bar.position, Vector2(fill, bar.size.y)))
	# The tally board's lines, chalked as tally marks (B opens the board).
	if profile != null:
		var lines := 0
		for l in TallyBoard.LINES:
			if profile.board.has(String(l[0])):
				lines += 1
		var by := y + 50 * k
		_left.draw_string(UIStyle.body_heavy(), Vector2(x, by), "TALLY BOARD  %d OF %d LINES" % [lines, TallyBoard.LINES.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIStyle.SANDSTONE_LIGHT)
		if lines > 0:
			StoryArt.draw_tally(_left, Vector2(x + 10 * k, by + 18 * k), 18 * k, k * 0.55, lines, clampf(intro * 1.5, 0.0, 1.0))
		_draw_chalk_line(x, y + 96 * k, k)


## The kit ladders in small: a row of chalk dots per kit, one per grade
## (ticked = filled, next = gold ring, open = faint ring, locked = dim).
func _draw_mini_ladders(at: Vector2, k: float, appear: float) -> void:
	var step := 11.0 * k
	var ids: Array = Unlocks.KITS.keys()
	var chalk := Color(0.96, 0.95, 0.9)
	for row in ids.size():
		var kit := StringName(ids[row])
		for g in DifficultyGrades.MAX + 1:
			var c := at + Vector2(g * step + step * 0.5, row * step + step * 0.5)
			match LadderPanel.cell_state(profile, kit, g):
				"tick":
					_left.draw_circle(c, 3.6 * k, Color(chalk, appear))
				"next":
					_left.draw_arc(c, 3.4 * k, 0, TAU, 12, Color(UIStyle.GOLD, appear), 1.6 * k, true)
				"open":
					_left.draw_arc(c, 3.0 * k, 0, TAU, 12, Color(chalk, 0.45 * appear), 1.0 * k, true)
				_:
					_left.draw_circle(c, 1.4 * k, Color(chalk, 0.22 * appear))


## The chalk line: lifetime points, the bar to the next mark, what it opens.
func _draw_chalk_line(x: float, y: float, k: float) -> void:
	var total := profile.chalk_total()
	var marks := ChalkLine.reached(total)
	var w := 300 * k
	var f := UIStyle.body_heavy()
	_left.draw_string(f, Vector2(x, y), "THE CHALK LINE  %d OF %d MARKS" % [marks, ChalkLine.steps().size()], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIStyle.SANDSTONE_LIGHT)
	var seg := ChalkLine.segment(total)
	var nums := "%s / %s" % [UIStyle.thousands(total), ChalkLine.amount(int(seg[1]))] if int(seg[1]) > int(seg[0]) else ChalkLine.amount(total)
	var nw := f.get_string_size(nums, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x
	_left.draw_string(f, Vector2(x + w - nw, y), nums, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), UIStyle.GOLD)
	var frac := ChalkLine.fraction(total) * clampf(intro * 1.5, 0.0, 1.0)
	RunEndScreen.draw_chalk_bar(_left, Rect2(x, y + 8 * k, w, 12 * k), frac, _time)
	_left.draw_string(UIStyle.body_bold(), Vector2(x, y + 36 * k), ChalkLine.next_text(total), HORIZONTAL_ALIGNMENT_LEFT, w + 80 * k, int(13 * k), UIStyle.CREAM)


# ---- The note card -----------------------------------------------------------------------

func select(i: int) -> void:
	if i == selected:
		return
	selected = i
	_build_note()
	if i >= 0:
		sfx("map_hover", -6.0)


func _item_count() -> int:
	return FLAG_UV.size() + STAR_UV.size()


func _item_pos(i: int) -> Vector2:
	if i < 0:
		return Vector2.ZERO
	if i < _marker_pos.size():
		return _marker_pos[i]
	var g := i - FLAG_UV.size()
	return _star_pos[g] if g >= 0 and g < _star_pos.size() else Vector2.ZERO


## What the note says for the selected flag or star, as plain text (tests).
func note_text() -> String:
	var out: PackedStringArray = []
	for l in _note_lines:
		out.append(String(l[0]))
	return "\n".join(out)


func _build_note() -> void:
	for c in _reward_holder.get_children():
		_reward_holder.remove_child(c)
		c.queue_free()
	_note_lines = []
	_note_bar = Vector2(-1, -1)
	if selected < 0 or profile == null:
		_note.visible = false
		return
	if selected < FLAG_UV.size():
		var m: Dictionary = _trail[selected]
		var got := profile.has_unlocked(m.id)
		var prog := Unlocks.progress(m, profile)
		_note_lines = [
			["MILESTONE %d  ·  %s" % [selected + 1, "REACHED" if got else "AHEAD"], 12, GREEN if got else UIStyle.BURNT_DEEP, UIStyle.body_heavy()],
			[String(m.title).to_upper(), 24, UIStyle.INK, UIStyle.display_font(800)],
			[String(m.goal) + ".", 15, UIStyle.INK_SOFT, UIStyle.body_bold()],
		]
		var gift: String = LoreText.milestone_gift(m.id)
		if got and gift != "":
			_note_lines.append([gift, 14, UIStyle.INK, UIStyle.body_bold()])
		if not got and int(prog[1]) > 1:
			_note_bar = Vector2(prog[0], prog[1])
		_add_reward(m, got)
	else:
		var grade := selected - FLAG_UV.size() + 1
		var open := grade <= profile.highest_grade
		var status := ""
		if open:
			var n := int(profile.summits_by_grade.get(str(grade), 0))
			status = "Open. " + (("%d summit%s at this grade." % [n, "" if n == 1 else "s"]) if n > 0 else "No summit at this grade yet.")
		else:
			status = "Opens when you reach the summit at Grade %d." % (grade - 1)
		_note_lines = [
			["GRADE %s OF VIII  ·  %s" % [ROMAN[grade], "OPEN" if open else "LOCKED"], 12, GREEN if open else UIStyle.BURNT_DEEP, UIStyle.body_heavy()],
			[DifficultyGrades.name_of(grade).to_upper(), 24, UIStyle.INK, UIStyle.display_font(800)],
			[DifficultyGrades.rule_text(grade, _base_config), 15, UIStyle.INK_SOFT, UIStyle.body_bold()],
			[status, 14, UIStyle.INK, UIStyle.body_heavy()],
			["A summit here earns %s." % LoreText.page_label(grade), 14, UIStyle.INK_SOFT, UIStyle.body_bold()],
		]
		if grade == Unlocks.GRADE_GOAL and not _star_milestone.is_empty():
			var m := _star_milestone
			_note_lines.append(["%s: %s." % [String(m.title), String(m.goal)], 14, UIStyle.INK_SOFT, UIStyle.body_bold()])
			_add_reward(m, profile.has_unlocked(m.id))
	_note.visible = true
	_place_note()
	_note.pivot_offset = _note.size * 0.5
	_note.scale = Vector2(0.92, 0.92)
	_note.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_note, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_note, "modulate:a", 1.0, 0.12)


## The reward under the note: the card itself, or the kit's cards in a fan.
## Locked rewards are dimmed with a LOCKED ribbon.
func _add_reward(m: Dictionary, got: bool) -> void:
	var cards: Array[CardDefinition] = []
	var label := ""
	if m.kind == Unlocks.Kind.GEAR:
		# v0.3: a piece of gear, as Prue's stall draws it.
		_note_lines.append([("UNLOCKED " if got else "UNLOCKS ") + "THIS GEAR", 12, UIStyle.BURNT_DEEP, UIStyle.body_heavy()])
		var tile := PitchPanel.new()
		tile.size = PitchCardView.SIZE
		var gid := StringName(m.reward)
		tile.painter = func(ci: Control) -> void:
			PitchPickScreen.paint_gear(ci, gid)
			if not got:
				ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color(0.05, 0.04, 0.04, 0.45))
				UIStyle.draw_text_centered(ci, UIStyle.display_font(800), ci.size * 0.5, "LOCKED", 22, UIStyle.CREAM, 5)
		var sc := (CardView.FULL_SIZE.y * 0.74) / PitchCardView.SIZE.y
		tile.scale = Vector2(sc, sc)
		tile.position = Vector2((NOTE_W - PitchCardView.SIZE.x * sc) * 0.5, 0)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reward_holder.add_child(tile)
		return
	if m.kind == Unlocks.Kind.CARD:
		for id in Unlocks.cards_of(m):
			var c := Unlocks._full_pool().get_card(id)
			if c != null:
				cards.append(c)
		var these := "THESE CARDS" if cards.size() > 1 else "THIS CARD"
		label = ("UNLOCKS " if not got else "UNLOCKED ") + these
	else:
		var preset := Unlocks.kit_preset(m.reward)
		for c in preset.build:
			if cards.size() < 4:
				cards.append(c)
		label = "%s THE %s STARTING KIT" % ["UNLOCKED" if got else "UNLOCKS", preset.display_name.to_upper()]
	_note_lines.append([label, 12, UIStyle.BURNT_DEEP, UIStyle.body_heavy()])
	var n := cards.size()
	var single := n == 1
	var sc := 0.74 if single else 0.6
	for i in n:
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := CardView.new()
		v.setup(cards[i], CardView.Layout.FULL if single else CardView.Layout.COMPACT, i)
		v.lift_height = 10.0
		holder.add_child(v)
		if not got:
			v.set_state(false, "LOCKED")
		holder.scale = Vector2(sc, sc)
		var w := v.size.x * sc
		if single:
			holder.position = Vector2((NOTE_W - w) * 0.5, 0)
		else:
			var step := minf(w * 0.78, (NOTE_W - 36 - w) / maxf(n - 1, 1))
			var total := step * (n - 1) + w
			holder.pivot_offset = v.size * Vector2(0.5, 1.0)
			holder.position = Vector2((NOTE_W - total) * 0.5 + i * step, absf(i - (n - 1) * 0.5) * 5.0)
			holder.rotation = deg_to_rad((i - (n - 1) * 0.5) * 5.0)
		_reward_holder.add_child(holder)
		# Deal in one after another.
		holder.modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(0.07 * i)
		t.tween_property(holder, "modulate:a", 1.0, 0.16)
		if got:
			t.tween_callback(v.flash)


func _note_height() -> float:
	var h := 20.0
	for l in _note_lines:
		h += UIStyle.text_height(l[0], l[3], l[1], NOTE_W - 36) + 6.0
	if _note_bar.x >= 0:
		h += 24.0
	_note_reward_y = h
	if _reward_holder.get_child_count() > 0:
		var single := _reward_holder.get_child_count() == 1
		h += (CardView.FULL_SIZE.y * 0.74) if single else (CardView.COMPACT_SIZE.y * 0.6 + 14.0)
		h += 16.0
	return h


func _place_note() -> void:
	if _note == null or not _note.visible or selected < 0:
		return
	var h := _note_height()
	var p := _item_pos(selected)
	var x := p.x + 34.0
	if x + NOTE_W > size.x - 16:
		x = p.x - 34.0 - NOTE_W
	var y := clampf(p.y - h * 0.35, 16.0, maxf(16.0, size.y - h - 16.0))
	_note.position = Vector2(x, y).round()
	_note.size = Vector2(NOTE_W, h)
	_reward_holder.position = Vector2(0, _note_reward_y)
	_note.queue_redraw()


func _draw_note() -> void:
	var r := Rect2(Vector2.ZERO, _note.size)
	_note.draw_style_box(UIStyle.box(Color(0, 0, 0, 0.3), 10), r.grow(5))
	UIStyle.draw_parchment(_note, r, 8)
	_note.draw_rect(Rect2(10, 6, r.size.x - 20, 3), UIStyle.BURNT)
	var y := 20.0
	for li in _note_lines.size():
		var l: Array = _note_lines[li]
		var font: Font = l[3]
		var fs: int = l[1]
		var h := UIStyle.text_height(l[0], font, fs, NOTE_W - 36)
		_note.draw_multiline_string(font, Vector2(18, y + fs * 0.95), l[0], HORIZONTAL_ALIGNMENT_LEFT, NOTE_W - 36, fs, -1, l[2])
		y += h + 6.0
		if li == 2 and _note_bar.x >= 0:
			var bar := Rect2(18, y, NOTE_W - 36 - 80, 10)
			_note.draw_style_box(UIStyle.box(Color(0.35, 0.25, 0.18, 0.35), 5), bar)
			var f := bar.size.x * clampf(_note_bar.x / maxf(_note_bar.y, 1.0), 0.0, 1.0)
			if f > 1.0:
				_note.draw_style_box(UIStyle.box(UIStyle.BURNT, 5), Rect2(bar.position, Vector2(f, 10)))
			_note.draw_string(UIStyle.body_heavy(), Vector2(bar.end.x + 8, y + 10), "%s / %s" % [UIStyle.thousands(int(_note_bar.x)), UIStyle.thousands(int(_note_bar.y))], HORIZONTAL_ALIGNMENT_LEFT, 80, 12, UIStyle.INK)
			y += 24.0


# ---- Input -------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := _hit(event.position)
		if hit >= 0:
			select(hit)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _ladder_rect.size.x > 0.0 and _ladder_rect.grow(8).has_point(event.position):
			MenuSounds.play(&"click")
			open_ladders()
		else:
			select(_hit(event.position))
	if event is InputEventMouseButton:
		accept_event()


## The flag or star under [param p] (-1 = none).
func _hit(p: Vector2) -> int:
	var best := -1
	var best_d := 26.0 * _k()
	for i in _item_count():
		var d := p.distance_to(_item_pos(i))
		if d < best_d:
			best_d = d
			best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func open_board() -> void:
	board_panel.open_for(profile)


func open_guidebook() -> void:
	guide_panel.open_for(profile)


func open_ladders() -> void:
	ladder_panel.open_for(profile)


func open_history() -> void:
	history_panel.open_for(profile)


func handle_key(keycode: Key) -> void:
	if board_panel.is_open():
		board_panel.handle_key(keycode)
		return
	if guide_panel.is_open():
		guide_panel.handle_key(keycode)
		return
	if ladder_panel.is_open():
		ladder_panel.handle_key(keycode)
		return
	if history_panel.is_open():
		history_panel.handle_key(keycode)
		return
	match keycode:
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			back_button.press()
		KEY_R:
			register_button.press()
		KEY_B:
			board_button.press()
		KEY_G:
			guide_button.press()
		KEY_H:
			history_button.press()
		KEY_L:
			MenuSounds.play(&"click")
			open_ladders()
		KEY_RIGHT, KEY_DOWN:
			select(posmod(selected + 1, _item_count()))
		KEY_LEFT, KEY_UP:
			select(_item_count() - 1 if selected <= 0 else selected - 1)
