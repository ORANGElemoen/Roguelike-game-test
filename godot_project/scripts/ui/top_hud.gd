class_name TopHud
extends Control
## The top band of the ExpeditionHUD. Composes EncounterHeader (left),
## Grip and Stamina ResourceBars and the MomentumDisplay (centre) and the
## ComboDisplay (right) on a charcoal band, plus chips for lasting
## active-card effects (a hazard ward, a boosted next move), the Supplies you
## carry (a crate, between Momentum and the score) and the points target
## chip, which can be clicked (ExpeditionHUD opens its details).

signal target_pressed
## The counted-up score just passed the target (level 1), beat it by a
## quarter (level 2) or reached twice it (level 3, SMASHED, once a climb):
## ExpeditionHUD and AudioDirector make a moment of it.
signal target_crossed(level: int)

const BAND_H := 62.0

var header: EncounterHeader
var grip_bar: ResourceBar
var stamina_bar: ResourceBar
var momentum: MomentumDisplay
var combo: ComboDisplay

var _wards: int = 0
var _points_factor: float = 1.0
## Numb and Paced: [moves left, amount] (from RunState.snapshot()).
var _numb: Array = [0, 0]
var _paced: Array = [0, 0]
## Points target rule: the section's points target (0 = none) and its points so far.
var target: int = 0
var section_points: int = 0
## Grip a missed target costs at the top (for the target's details).
var slip_grip: int = 0
## Grip right now (for the run-ending miss warning).
var _grip: int = 0
var _warn_time: float = 0.0
## Supplies carried (-1 hides the crate: practice climbs have none).
var supplies: int = -1
var _section_start: int = 0
var _target_button: Control
var _supplies_tip: Control
var _target_hover: bool = false
## The streak this section started on (0 = none) and its multiplier.
var streak: int = 0
var streak_multiplier: float = 1.0
## Section points as counted up so far (the tally bar follows these).
var _shown_points: int = 0
var _fire_time: float = 0.0
## SMASHED (twice the target) was announced this climb: once a climb.
var _smashed_shown: bool = false
## Width of the tally bar plate.
const TALLY_W := 340.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	header = EncounterHeader.new()
	add_child(header)
	grip_bar = _bar("GRIP", HudIcon.Kind.GRIP, UIStyle.GRIP, UIStyle.GRIP_DEEP)
	stamina_bar = _bar("STAMINA", HudIcon.Kind.STAMINA, UIStyle.STAMINA, UIStyle.STAMINA_DEEP)
	momentum = MomentumDisplay.new()
	add_child(momentum)
	combo = ComboDisplay.new()
	add_child(combo)
	# Hover help for the resources (quality of life).
	_tip(grip_bar, "Grip: your hold on the rock. Moves and hazards cost it; at 0 you fall and the expedition ends. It carries between sections.")
	_tip(stamina_bar, "Stamina: your energy. Moves cost it; when it runs out, moves cost Grip instead. Rests and the walk between points restore it.")
	_tip(momentum, "Momentum: built by good moves. Active cards spend it. Starts at 0 each section.")
	_tip(combo, "Score and combo: successes in a row raise the multiplier on points. Beat the section's points target to avoid a slip at the top.")
	# Click the target chip for what it takes (ExpeditionHUD shows it).
	_target_button = Control.new()
	_target_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_target_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_target_button.visible = false
	_target_button.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			MenuSounds.play(&"click")
			target_pressed.emit()
			_target_button.accept_event())
	_target_button.mouse_entered.connect(func() -> void:
		_target_hover = true
		queue_redraw())
	_target_button.mouse_exited.connect(func() -> void:
		_target_hover = false
		queue_redraw())
	add_child(_target_button)
	_supplies_tip = Control.new()
	_supplies_tip.visible = false
	add_child(_supplies_tip)
	_tip(_supplies_tip, "Supplies: your money on the mountain. Rewards and caches add them; spend them at Traders.")
	combo.ticked.connect(_on_ticked)
	resized.connect(_layout)
	_layout()


## The counted-up score moved: the bar follows, and passing the target (or a
## quarter past it) is announced once.
func _on_ticked(shown: int) -> void:
	var before := _shown_points
	_shown_points = shown - _section_start
	for level in crossed_levels(before, _shown_points, target):
		if level == 3:
			if _smashed_shown:
				continue
			_smashed_shown = true
		target_crossed.emit(level)
	queue_redraw()


## True once this climb's SMASHED moment has been announced.
func smashed_shown() -> bool:
	return _smashed_shown


## The levels the count passed going from [param before] to [param after]
## section points: 1 the target, 2 a quarter past it, 3 twice it (SMASHED,
## Stage 6). When one step passes both 2 and 3, only 3 comes: the bigger
## moment stands alone instead of two banners on top of each other.
static func crossed_levels(before: int, after: int, p_target: int) -> Array[int]:
	var out: Array[int] = []
	if p_target <= 0 or after <= before:
		return out
	var best := ceili(p_target * RewardGenerator.OUTSTANDING_TARGET_RATIO)
	var smashed := ceili(p_target * EncounterRunner.SMASHED_TARGET_RATIO)
	if before < p_target and after >= p_target:
		out.append(1)
	var passes_smashed := before < smashed and after >= smashed
	if before < best and after >= best and not passes_smashed:
		out.append(2)
	if passes_smashed:
		out.append(3)
	return out


func _tip(c: Control, text: String) -> void:
	c.tooltip_text = text
	c.mouse_filter = Control.MOUSE_FILTER_PASS


func _bar(title: String, icon: HudIcon.Kind, fill: Color, deep: Color) -> ResourceBar:
	var b := ResourceBar.new()
	b.title = title
	b.icon = icon
	b.fill_color = fill
	b.deep_color = deep
	add_child(b)
	return b


func _layout() -> void:
	var mid := size.x * 0.5
	# On narrow screens the centre group shifts right of the header.
	var centre := maxf(mid, 640.0)
	grip_bar.position = Vector2(centre - 240, 8)
	grip_bar.size = Vector2(190, 44)
	stamina_bar.position = Vector2(centre - 30, 8)
	stamina_bar.size = Vector2(190, 44)
	momentum.position = Vector2(centre + 178, 0)
	combo.position = Vector2(size.x - combo.size.x - 16, 0)
	_place_controls()
	queue_redraw()


func _place_controls() -> void:
	if _target_button == null:
		return
	var tr := target_rect()
	_target_button.visible = tr.size.x > 0.0
	_target_button.position = tr.position
	_target_button.size = tr.size
	var sr := supplies_rect()
	_supplies_tip.visible = sr.size.x > 0.0
	_supplies_tip.position = sr.position
	_supplies_tip.size = sr.size


## Shows the Supplies crate with [param amount] (-1 hides it).
func set_supplies(amount: int) -> void:
	supplies = amount
	_place_controls()
	queue_redraw()


## Where the Supplies crate sits (empty when hidden).
func supplies_rect() -> Rect2:
	if supplies < 0 or momentum == null:
		return Rect2()
	var x := momentum.position.x + momentum.size.x + 16.0
	return Rect2(x, 8, 92, 46)


## The tally bar, below the score (empty when there's no target): this
## climb's points filling toward the target (Stage 1 of the builds plan).
func target_rect() -> Rect2:
	if target <= 0:
		return Rect2()
	return Rect2(size.x - TALLY_W - 16, BAND_H - 2, TALLY_W, 40)


## Grip a miss would cost if the climb ended now (it grows with the miss).
func miss_slip() -> int:
	return EncounterRunner.slip_for(target, section_points, slip_grip)


## True when missing the target from here would cost the last of the Grip
## and end the run (polish item 6): the bar turns red and says so.
func miss_would_fall() -> bool:
	return target > 0 and slip_grip > 0 and section_points < target and _grip <= miss_slip()


## The line beside the tally bar while a miss would end the run.
func miss_warning_text() -> String:
	return "MISS IT AND YOU FALL  -%d GRIP, YOU HAVE %d" % [miss_slip(), _grip]


func _target_text() -> String:
	var pts := maxi(_shown_points, 0)
	if EncounterRunner.is_smashed(target, pts):
		return "SMASHED  %s / %s" % [UIStyle.thousands(pts), UIStyle.thousands(target)]
	if pts >= ceili(target * RewardGenerator.OUTSTANDING_TARGET_RATIO):
		return "ON FIRE  %s / %s" % [UIStyle.thousands(pts), UIStyle.thousands(target)]
	if pts >= target:
		return "TARGET MET  %s / %s" % [UIStyle.thousands(pts), UIStyle.thousands(target)]
	return "TARGET  %s / %s" % [UIStyle.thousands(pts), UIStyle.thousands(target)]


func setup(route: RouteDefinition, act_text: String, section_text: String, max_grip: int, max_stamina: int) -> void:
	header.setup(route, act_text, section_text)
	grip_bar.max_value = max_grip
	stamina_bar.max_value = max_stamina


func show_state(s: Dictionary, animate: bool = true) -> void:
	grip_bar.set_value(int(s.grip), animate)
	_grip = int(s.grip)
	stamina_bar.set_value(int(s.stamina), animate)
	momentum.set_value(int(s.momentum), animate)
	combo.set_values(int(s.score), float(s.multiplier), int(s.get("consecutive", 0)), animate)
	section_points = int(s.score) - _section_start
	if not animate:
		_shown_points = section_points
	_wards = int(s.get("wards", 0))
	_points_factor = float(s.get("points_factor", 1.0))
	_place_controls()
	_numb = [int(s.get("numb_moves", 0)), int(s.get("numb_grip", 0))]
	_paced = [int(s.get("paced_moves", 0)), int(s.get("paced_stamina", 0))]
	queue_redraw()


## The section's points target (0 hides the chip) and the expedition
## score it started from.
func set_target(points: int, start_score: int, p_slip_grip: int = 0) -> void:
	target = points
	slip_grip = p_slip_grip
	_section_start = start_score
	section_points = 0
	_shown_points = 0
	_smashed_shown = false
	_place_controls()
	queue_redraw()


## Ghost preview of values after a choice ({} clears it).
func set_preview(s: Dictionary) -> void:
	grip_bar.set_preview(int(s.grip) if s.has("grip") else -1)
	stamina_bar.set_preview(int(s.stamina) if s.has("stamina") else -1)
	momentum.set_preview(int(s.momentum) if s.has("momentum") else -1)
	combo.set_preview(int(s.score) if s.has("score") else -1, float(s.multiplier) if s.has("multiplier") else -1.0)


func _draw() -> void:
	var w := size.x
	var band := Rect2(0, 0, w, BAND_H)
	UIStyle.draw_vgradient(self, band, UIStyle.CHARCOAL_2, UIStyle.CHARCOAL)
	draw_texture_rect(UIStyle.grain(), band, true, Color(1, 0.9, 0.8, 0.05))
	draw_rect(Rect2(0, BAND_H, w, 3), UIStyle.BURNT_DEEP)
	draw_rect(Rect2(0, BAND_H + 3, w, 1), UIStyle.SANDSTONE.darkened(0.2))
	UIStyle.draw_vgradient(self, Rect2(0, BAND_H + 4, w, 10), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))
	# Dividers between the groups.
	for x in [grip_bar.position.x - 18, momentum.position.x + momentum.size.x + 6]:
		draw_line(Vector2(x, 12), Vector2(x, BAND_H - 12), Color(UIStyle.SANDSTONE, 0.25), 1.0)
		UIStyle.draw_diamond(self, Vector2(x, BAND_H * 0.5), 3, UIStyle.BURNT_DEEP)
	_draw_effect_chips()
	_draw_target_chip()
	_draw_supplies()


## The Supplies crate: icon, amount and a small label.
func _draw_supplies() -> void:
	var r := supplies_rect()
	if r.size.x <= 0.0:
		return
	HudIcon.paint(self, HudIcon.Kind.SUPPLIES, r.position + Vector2(13, 23), 24, UIStyle.SANDSTONE_LIGHT)
	var f := UIStyle.display_font(900)
	draw_string(f, r.position + Vector2(30, 27), str(supplies), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30, 20, UIStyle.GOLD)
	draw_string(UIStyle.body_heavy(), r.position + Vector2(30, 42), "SUPPLIES", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30, 10, UIStyle.CREAM_DIM)


## The streak this section started on (the tally bar shows it).
## How far the counted-up points are toward the target (1.0 = met), for the
## rising pitch of the count (0 with no target).
func tally_ratio() -> float:
	return float(maxi(_shown_points, 0)) / float(target) if target > 0 else 0.0


func set_streak(p_streak: int, p_multiplier: float) -> void:
	streak = p_streak
	streak_multiplier = p_multiplier
	queue_redraw()


## Below the score: the tally bar. This climb's points (as they count up)
## fill toward the target mark; past it the bar turns gold, and past a
## quarter more it catches fire. The streak sits on the right.
func _draw_target_chip() -> void:
	if target <= 0:
		return
	var pts := maxi(_shown_points, 0)
	var best := ceili(target * RewardGenerator.OUTSTANDING_TARGET_RATIO)
	var met := pts >= target
	var fire := pts >= best
	var danger := miss_would_fall()
	var col := UIStyle.GOLD if met else (UIStyle.BAD if danger else UIStyle.BURNT)
	if fire:
		col = Color("ff7a2a").lerp(UIStyle.GOLD, 0.5 + 0.5 * sin(_fire_time * 9.0))
	if danger:
		# A slow pulse on the border, and the warning on a red tag beside it.
		col = col.lerp(Color.WHITE, 0.25 * (0.5 + 0.5 * sin(_warn_time * 5.0)))
	var r := target_rect()
	draw_style_box(UIStyle.box(UIStyle.CHARCOAL_2 if _target_hover else UIStyle.CHARCOAL, 7, col.lightened(0.2) if _target_hover else col, 2), r)
	HudIcon.paint(self, HudIcon.Kind.FLAG, r.position + Vector2(16, 14), 16, col.lightened(0.3))
	draw_string(UIStyle.body_heavy(), r.position + Vector2(30, 19), _target_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CREAM)
	if streak > 0:
		var st := "STREAK %d  x%s" % [streak, UIStyle.mult_text(streak_multiplier)]
		var sw := UIStyle.body_heavy().get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(UIStyle.body_heavy(), Vector2(r.end.x - sw - 10, r.position.y + 18), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ffb35a"))
	# The bar: the target mark at 70%, the quarter-past mark at the end.
	var bar := Rect2(r.position.x + 12, r.end.y - 14, r.size.x - 24, 8)
	draw_rect(bar.grow(1), UIStyle.INK)
	draw_rect(bar, UIStyle.CHARCOAL_3)
	var span := float(best) / 0.95
	var f := clampf(float(pts) / span, 0.0, 1.0)
	var fill := Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y))
	if fire:
		UIStyle.draw_vgradient(self, fill, Color("ffd27a"), Color("e0481c"))
	else:
		draw_rect(fill, col)
	var tx := bar.position.x + bar.size.x * float(target) / span
	var bx := bar.position.x + bar.size.x * float(best) / span
	draw_line(Vector2(tx, bar.position.y - 4), Vector2(tx, bar.end.y + 2), UIStyle.CREAM, 2.0)
	draw_line(Vector2(bx, bar.position.y - 4), Vector2(bx, bar.end.y + 2), Color("ff9a4a"), 2.0)
	if fire:
		# Little flames licking up off the bar.
		for i in 7:
			var fx := bar.position.x + fill.size.x * (0.3 + 0.1 * i)
			var h := 6.0 + 5.0 * (0.5 + 0.5 * sin(_fire_time * 11.0 + i * 1.7))
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 4, bar.position.y), Vector2(fx + 4, bar.position.y), Vector2(fx, bar.position.y - h)]), Color("ffb347", 0.85))
	if danger:
		var wt := miss_warning_text()
		var ww := UIStyle.body_heavy().get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var wr := Rect2(r.position.x - ww - 28, r.position.y + 5, ww + 20, 20)
		draw_style_box(UIStyle.box(UIStyle.BAD.darkened(0.45), 6, UIStyle.BAD, 1), wr)
		draw_string(UIStyle.body_heavy(), wr.position + Vector2(10, 14), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UIStyle.CREAM)


func _draw_effect_chips() -> void:
	var chips: Array = []
	if _wards > 0:
		chips.append([HudIcon.Kind.WARD, "Hazard ward ready", UIStyle.card_accent(&"calculated_risk")])
	if _points_factor > 1.0:
		chips.append([HudIcon.Kind.FLAG, "Next move x%d points" % roundi(_points_factor), UIStyle.card_accent(&"last_push")])
	if _numb[0] > 0 and _numb[1] > 0:
		chips.append([HudIcon.Kind.GRIP, "Numb: +%d Grip, %d move%s" % [_numb[1], _numb[0], "" if _numb[0] == 1 else "s"], UIStyle.card_accent(&"warm_hands")])
	if _paced[0] > 0 and _paced[1] > 0:
		chips.append([HudIcon.Kind.STAMINA, "Paced: -%d Stamina, %d move%s" % [_paced[1], _paced[0], "" if _paced[0] == 1 else "s"], UIStyle.card_accent(&"pace_yourself")])
	var x := grip_bar.position.x
	for chip in chips:
		var text: String = chip[1]
		var tw := UIStyle.body_heavy().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var r := Rect2(x, BAND_H - 2, tw + 40, 26)
		draw_style_box(UIStyle.box(UIStyle.CHARCOAL, 7, chip[2], 2), r)
		HudIcon.paint(self, chip[0], r.position + Vector2(16, 13), 16, (chip[2] as Color).lightened(0.3))
		draw_string(UIStyle.body_heavy(), r.position + Vector2(30, 18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM)
		x += r.size.x + 8


func _process(delta: float) -> void:
	if miss_would_fall():
		_warn_time += delta
		queue_redraw()
	if target > 0 and _shown_points >= ceili(target * RewardGenerator.OUTSTANDING_TARGET_RATIO):
		_fire_time += delta
		queue_redraw()
