class_name ComboDisplay
extends Control
## Climbing score and the combo multiplier (a flame plaque with the chain
## length). The multiplier gets a brief punch when it rises; both show the
## previewed value while a choice is considered.
##
## The score counts up in steps, like a till (Stage 2 of the builds plan,
## 24 Dec 2026: Orange wants Balatro's clinking numbers). Each step emits
## [signal ticked]; AudioDirector plays a tick that climbs in pitch and the
## tally bar fills with it. [method finish_count] jumps to the end.

## A count-up step: the score shown now.
signal ticked(shown: int)
## The multiplier rose (Stage 6): [param step] counts the rises this climb
## (MultiplierSteps), so each plays a semitone higher.
signal multiplier_stepped(step: int)

## Seconds a count-up takes at x1 (plus a little per step), divided by
## [member count_speed] (the climb's playback speed).
const COUNT_TIME := 0.42
const COUNT_STEP_TIME := 0.035
const MAX_STEPS := 14
var count_speed: float = 1.0
## A flash on each count-up step (decays in _process).
var _tick_flash: float = 0.0
var _last_tick: int = -1

var score: int = 0
var multiplier: float = 1.0
## The multiplier's rises this climb (reset by a value set without
## animation, i.e. a new climb, and by a fall in the multiplier).
var steps := MultiplierSteps.new()
var chain: int = 0
var preview_score: int = -1
var preview_multiplier: float = -1.0
var _tween: Tween
var score_shown: float = 0.0:
	set(v):
		score_shown = v
		queue_redraw()
var _mult_pulse: float = 0.0:
	set(v):
		_mult_pulse = v
		queue_redraw()
var _score_pulse: float = 0.0:
	set(v):
		_score_pulse = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(270, 80)


func set_values(p_score: int, p_mult: float, p_chain: int, animate: bool = true) -> void:
	if animate and p_mult > multiplier + 0.001:
		_punch("_mult_pulse")
	if animate:
		var step := steps.observe(p_mult)
		if step > 0:
			multiplier_stepped.emit(step)
	else:
		steps.reset(p_mult)
	if animate and p_score > score:
		_punch("_score_pulse")
	score = p_score
	multiplier = p_mult
	chain = p_chain
	if _tween and _tween.is_valid():
		_tween.kill()
	var gain := score - roundi(score_shown)
	if animate and is_inside_tree() and gain > 0:
		var steps := clampi(gain / 15 + 3, 3, MAX_STEPS)
		var from := roundi(score_shown)
		_tween = create_tween()
		_tween.tween_method(func(i: int) -> void: _count_step(from, score, i, steps), 1, steps, (COUNT_TIME + COUNT_STEP_TIME * steps) / maxf(count_speed, 0.5))
	else:
		score_shown = score
		ticked.emit(score)
	queue_redraw()


## One step of the count-up: a whole-number score, a tick.
func _count_step(from: int, to: int, i: int, steps: int) -> void:
	var v := from + roundi(float(to - from) * float(i) / float(steps))
	if v == _last_tick:
		return
	_last_tick = v
	score_shown = v
	_tick_flash = 1.0
	ticked.emit(v)


## True while the score is still counting up.
func counting() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## Skips the count-up to the score.
func finish_count() -> void:
	if counting():
		_tween.kill()
	if roundi(score_shown) != score:
		score_shown = score
		ticked.emit(score)


func set_preview(p_score: int, p_mult: float) -> void:
	preview_score = p_score
	preview_multiplier = p_mult
	queue_redraw()


## Screen position of the multiplier plaque.
func multiplier_anchor() -> Vector2:
	return global_position + Vector2(size.x - 49, 31)


func _punch(prop: String) -> void:
	set(prop, 1.0)
	create_tween().tween_property(self, prop, 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var right := size.x
	var badge := Rect2(right - 98, 6, 98, 50)
	# Each rise this climb punches a little harder (Stage 6), like the note.
	var grow := _mult_pulse * (4.0 + 0.6 * minf(steps.step, 8))
	draw_style_box(UIStyle.box(UIStyle.BURNT_DEEP.darkened(0.3), 10, UIStyle.INK, 2, 6), badge.grow(grow))
	UIStyle.draw_vgradient(self, badge.grow(grow - 4), UIStyle.BURNT.lightened(0.05 + 0.25 * _mult_pulse), UIStyle.BURNT_DEEP)
	HudIcon.paint(self, HudIcon.Kind.MULTIPLIER, badge.position + Vector2(18, 25), 24 + 6 * _mult_pulse, Color("ffd27a"))
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), badge.position + Vector2(60, 21), "x%.1f" % multiplier, 22 + int(4 * _mult_pulse), UIStyle.CREAM, 5)
	var chain_text := "%d in a row" % chain if chain > 0 else "no combo yet"
	UIStyle.draw_text_centered(self, UIStyle.body_heavy(), badge.position + Vector2(60, 40), chain_text, 11, Color(1, 0.93, 0.8, 0.9))
	if preview_multiplier >= 0.0 and not is_equal_approx(preview_multiplier, multiplier):
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), badge.position + Vector2(49, 70), "→ x%.1f" % preview_multiplier, 14, UIStyle.GOOD if preview_multiplier > multiplier else UIStyle.BAD, 4)
	var sx := badge.position.x - 14
	var f := UIStyle.display_font(900)
	var text := UIStyle.thousands(roundi(score_shown))
	var size_px := 26 + int(_score_pulse * 4) + int(_tick_flash * 3)
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(UIStyle.body_heavy(), Vector2(sx - 62, 18), "SCORE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM_DIM)
	HudIcon.paint(self, HudIcon.Kind.SCORE, Vector2(sx - 9, 13), 15, UIStyle.SANDSTONE_LIGHT)
	draw_string(f, Vector2(sx - tw, 47), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, UIStyle.CREAM.lerp(UIStyle.GOLD, maxf(_score_pulse, _tick_flash * 0.8)))
	if preview_score >= 0 and preview_score != score:
		var g := "%s pts" % UIStyle.signed(preview_score - score)
		var gw := UIStyle.body_heavy().get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string_outline(UIStyle.body_heavy(), Vector2(sx - gw, 72), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.8))
		draw_string(UIStyle.body_heavy(), Vector2(sx - gw, 72), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.GOOD if preview_score > score else UIStyle.BAD)


func _process(delta: float) -> void:
	if _tick_flash > 0.0:
		_tick_flash = maxf(_tick_flash - delta * 9.0, 0.0)
		queue_redraw()
