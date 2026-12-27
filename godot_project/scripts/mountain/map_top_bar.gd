class_name MapTopBar
extends Control
## The map's top band, in the climbing HUD's style: the mountain and act
## on the left, Grip and Stamina carried between sections in the centre,
## the expedition score on the right.

const BAND_H := 62.0

var grip_bar: ResourceBar
var stamina_bar: ResourceBar
var title: String = "THE MOUNTAIN"
var subtitle: String = ""
var score: int = 0
## v0.3 run: no Stamina between climbs, the score is metres climbed.
var pitch_mode: bool = false
var sections: int = 0
var seed_text: String = ""
var supplies: int = 0
var seed: int = 0
## Map and event screen feel pass (27 Dec 2026): the score (metres) and
## Supplies count up to a new value with a gold flash, like the climb's
## numbers, instead of jumping.
var _score_shown: float = 0.0:
	set(v):
		_score_shown = v
		queue_redraw()
var _supplies_shown: float = 0.0:
	set(v):
		_supplies_shown = v
		queue_redraw()
var _score_flash: float = 0.0:
	set(v):
		_score_flash = v
		queue_redraw()
var _supplies_flash: float = 0.0:
	set(v):
		_supplies_flash = v
		queue_redraw()
var _count_tw: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	grip_bar = _bar("GRIP", HudIcon.Kind.GRIP, UIStyle.GRIP, UIStyle.GRIP_DEEP)
	stamina_bar = _bar("STAMINA", HudIcon.Kind.STAMINA, UIStyle.STAMINA, UIStyle.STAMINA_DEEP)
	resized.connect(_layout)
	_layout()


func _bar(t: String, icon: HudIcon.Kind, fill: Color, deep: Color) -> ResourceBar:
	var b := ResourceBar.new()
	b.title = t
	b.icon = icon
	b.fill_color = fill
	b.deep_color = deep
	add_child(b)
	return b


func _layout() -> void:
	var centre := maxf(size.x * 0.5, 640.0)
	grip_bar.position = Vector2(centre - 200, 8)
	grip_bar.size = Vector2(190, 44)
	stamina_bar.position = Vector2(centre + 10, 8)
	stamina_bar.size = Vector2(190, 44)
	queue_redraw()


func show_values(expedition: ExpeditionState, animate: bool = true) -> void:
	grip_bar.max_value = expedition.max_grip
	stamina_bar.max_value = expedition.max_stamina
	grip_bar.set_value(expedition.grip, animate)
	stamina_bar.set_value(expedition.stamina, animate)
	var act_i := expedition.current_act()
	var act := expedition.map.act(act_i)
	subtitle = "%s  ·  %s  ·  %s" % [expedition.act_label(act_i), act.display_name, expedition.map.weathers[act_i].display_name]
	var old_score := score
	var old_supplies := supplies
	score = expedition.score
	supplies = expedition.deck.supplies if expedition.deck else 0
	seed = expedition.seed
	pitch_mode = expedition.pitch_mode
	stamina_bar.visible = not pitch_mode
	sections = expedition.sections_climbed
	seed_text = "%d Supplies  ·  seed %d" % [supplies, seed]
	_count_to(old_score, old_supplies, animate)
	queue_redraw()


func _count_to(old_score: int, old_supplies: int, animate: bool) -> void:
	if _count_tw and _count_tw.is_valid():
		_count_tw.kill()
	if not animate or not is_inside_tree() or (score == old_score and supplies == old_supplies):
		_score_shown = score
		_supplies_shown = supplies
		return
	_count_tw = create_tween().set_parallel(true)
	if score != old_score:
		_count_tw.tween_property(self, "_score_shown", float(score), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_score_flash = 1.0
		_count_tw.tween_property(self, "_score_flash", 0.0, 0.8)
	else:
		_score_shown = score
	if supplies != old_supplies:
		_count_tw.tween_property(self, "_supplies_shown", float(supplies), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_supplies_flash = 1.0
		_count_tw.tween_property(self, "_supplies_flash", 0.0, 0.8)
		PitchAudio.sfx("coins", 1.0, -10.0)
	else:
		_supplies_shown = supplies


func _draw() -> void:
	var w := size.x
	var band := Rect2(0, 0, w, BAND_H)
	UIStyle.draw_vgradient(self, band, UIStyle.CHARCOAL_2, UIStyle.CHARCOAL)
	draw_texture_rect(UIStyle.grain(), band, true, Color(1, 0.9, 0.8, 0.05))
	draw_rect(Rect2(0, BAND_H, w, 3), UIStyle.BURNT_DEEP)
	draw_rect(Rect2(0, BAND_H + 3, w, 1), UIStyle.SANDSTONE.darkened(0.2))
	UIStyle.draw_vgradient(self, Rect2(0, BAND_H + 4, w, 10), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))
	# Emblem and title.
	var e := Vector2(36, 31)
	draw_circle(e, 23, UIStyle.INK)
	draw_circle(e, 21, UIStyle.EARTH)
	draw_arc(e, 21, 0, TAU, 40, UIStyle.SANDSTONE.darkened(0.1), 2.0, true)
	MapIcon.paint(self, MapNode.Kind.CRUX, e + Vector2(0, 2), 28, UIStyle.SANDSTONE_LIGHT)
	draw_string(UIStyle.display_font(800), Vector2(70, 30), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UIStyle.CREAM)
	draw_string(UIStyle.body_bold(), Vector2(70, 50), subtitle, HORIZONTAL_ALIGNMENT_LEFT, 420, 14, UIStyle.CREAM_DIM)
	# Divider before the bars.
	var x := grip_bar.position.x - 18
	draw_line(Vector2(x, 12), Vector2(x, BAND_H - 12), Color(UIStyle.SANDSTONE, 0.25), 1.0)
	UIStyle.draw_diamond(self, Vector2(x, BAND_H * 0.5), 3, UIStyle.BURNT_DEEP)
	# Score on the right.
	var f := UIStyle.display_font(800)
	var st := UIStyle.thousands(roundi(_score_shown))
	var px := roundi(26.0 * (1.0 + 0.14 * _score_flash))
	if pitch_mode:
		st += " m"
	var sw := f.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UIStyle.body_heavy(), Vector2(w - 24 - maxf(sw, 120), 22), "METRES CLIMBED" if pitch_mode else "EXPEDITION SCORE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM_DIM)
	if _score_flash > 0.01:
		draw_circle(Vector2(w - 24 - sw * 0.5, 41), sw * 0.6, Color(UIStyle.GOLD, 0.16 * _score_flash))
	draw_string(f, Vector2(w - 24 - sw, 50), st, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIStyle.GOLD.lerp(Color.WHITE, 0.4 * _score_flash))
	var sec := ("%d pitch%s topped" % [sections, "" if sections == 1 else "es"]) if pitch_mode else ("%d section%s climbed" % [sections, "" if sections == 1 else "s"])
	var x2 := stamina_bar.position.x + stamina_bar.size.x + 34
	if x2 + 150 < w - 24 - maxf(sw, 120):
		draw_line(Vector2(x2 - 16, 12), Vector2(x2 - 16, BAND_H - 12), Color(UIStyle.SANDSTONE, 0.25), 1.0)
		HudIcon.paint(self, HudIcon.Kind.FLAG, Vector2(x2 + 8, 24), 16, UIStyle.BURNT.lightened(0.2))
		draw_string(UIStyle.body_heavy(), Vector2(x2 + 22, 29), sec, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.CREAM)
		var shown := "%d Supplies  ·  seed %d" % [roundi(_supplies_shown), seed]
		draw_string(UIStyle.body_bold(), Vector2(x2 + 22, 48), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.CREAM_DIM.lerp(UIStyle.GOLD, _supplies_flash))
