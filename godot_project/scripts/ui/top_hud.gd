class_name TopHud
extends Control
## The top band of the ExpeditionHUD. Composes EncounterHeader (left),
## Grip and Stamina ResourceBars and the MomentumDisplay (centre) and the
## ComboDisplay (right) on a charcoal band, plus chips for lasting
## active-card effects (a hazard ward, a boosted next move), the Supplies you
## carry (a crate, between Momentum and the score) and the points target
## chip, which can be clicked (ExpeditionHUD opens its details).

signal target_pressed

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
	resized.connect(_layout)
	_layout()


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


## The points target chip, below the score (empty when there's no target).
func target_rect() -> Rect2:
	if target <= 0:
		return Rect2()
	var text := _target_text()
	var tw := UIStyle.body_heavy().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	return Rect2(size.x - tw - 56, BAND_H - 2, tw + 40, 30)


## True when missing the target from here would cost the last of the Grip
## and end the run (polish item 6): the chip turns red and says so.
func miss_would_fall() -> bool:
	return target > 0 and slip_grip > 0 and section_points < target and _grip <= slip_grip


## The line under the target chip while a miss would end the run.
func miss_warning_text() -> String:
	return "MISS IT AND YOU FALL  -%d GRIP, YOU HAVE %d" % [slip_grip, _grip]


func _target_text() -> String:
	if section_points >= target:
		return "TARGET MET  %s / %s" % [UIStyle.thousands(section_points), UIStyle.thousands(target)]
	return "TARGET  %s / %s" % [UIStyle.thousands(maxi(section_points, 0)), UIStyle.thousands(target)]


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


## Below the score: this section's points against its target, with a bar.
## Gold once met; the slip a miss costs is in the header's danger line.
func _draw_target_chip() -> void:
	if target <= 0:
		return
	var met := section_points >= target
	var danger := miss_would_fall()
	var col := UIStyle.GOLD if met else (UIStyle.BAD if danger else UIStyle.BURNT)
	if danger:
		# A slow pulse on the border, and the warning on a red tag below.
		col = col.lerp(Color.WHITE, 0.25 * (0.5 + 0.5 * sin(_warn_time * 5.0)))
	var text := _target_text()
	var r := target_rect()
	draw_style_box(UIStyle.box(UIStyle.CHARCOAL_2 if _target_hover else UIStyle.CHARCOAL, 7, col.lightened(0.2) if _target_hover else col, 2), r)
	HudIcon.paint(self, HudIcon.Kind.FLAG, r.position + Vector2(16, 13), 16, col.lightened(0.3))
	draw_string(UIStyle.body_heavy(), r.position + Vector2(30, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM)
	var bar := Rect2(r.position.x + 30, r.end.y - 8, r.size.x - 40, 4)
	draw_rect(bar, UIStyle.CHARCOAL_3)
	var f := clampf(float(section_points) / float(target), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)), col)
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
