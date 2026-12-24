class_name RunEndScreen
extends MenuPanel
## The end of a run: SUCCESS (summit reached) or FAILED, why, and the
## headline numbers. Show stats opens the full stats; Done goes back to the
## main menu.
##
## Keys: S shows or hides the stats, Enter is Done.

signal done

var won: bool = false
var stats_shown: bool = false
## [label, value, HudIcon.Kind or -1]
var stat_rows: Array = []
var headline: Array = []   # [label, value, colour]
var sentence: String = ""
## The story line under it: Mags after a fall, Jeff at the summit (LoreText).
var lore_line: String = ""
var cards_line: String = ""
## What this run unlocked (PlayerProfile.record_run), one line each.
var unlock_lines: PackedStringArray = []
## After a fall (Stage 4): the climbs that cost the most Grip, worst first,
## with the honest numbers ("why you fell").
var why_lines: PackedStringArray = []
var _why: Label
var stats_button: MenuPlaque
var done_button: MenuPlaque
var _sentence: Label
var _lore: Label
var _cards: Label
## What the run unlocked, turning over one by one (UnlockReveal).
var reveal: UnlockReveal
var _stats: Control
var _focus: int = 1

const W := 660.0
const COLLAPSED_H := 326.0
const ROW_H := 30.0


func _build() -> void:
	dim = 0.7
	title_centered = true
	panel_size = Vector2(W, COLLAPSED_H)
	_sentence = UIStyle.label(body, "", 17, UIStyle.CREAM, UIStyle.body_bold(), 0, W - 60)
	_sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lore = UIStyle.label(body, "", 15, UIStyle.SANDSTONE_LIGHT, UIStyle.body_bold(), 0, W - 60)
	_lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_why = UIStyle.label(body, "", 14, UIStyle.CREAM, UIStyle.body_bold(), 0, W - 80)
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats = Control.new()
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.draw.connect(_draw_stats)
	body.add_child(_stats)
	_cards = UIStyle.label(body, "", 14, UIStyle.CREAM_DIM, UIStyle.body_bold(), 0, W - 60)
	reveal = UnlockReveal.new()
	body.add_child(reveal)
	stats_button = MenuPlaque.new()
	stats_button.text = "SHOW STATS"
	stats_button.subtitle = KeyBindings.label(KEY_S)
	stats_button.pressed.connect(toggle_stats)
	body.add_child(stats_button)
	done_button = MenuPlaque.new()
	done_button.text = "DONE"
	done_button.subtitle = "Enter · back to the main menu"
	done_button.primary = true
	done_button.pressed.connect(func() -> void:
		close()
		done.emit())
	body.add_child(done_button)
	stats_button.hovered.connect(func() -> void: _set_focus(0))
	done_button.hovered.connect(func() -> void: _set_focus(1))


## Fills the screen from a finished expedition and its stats.
## [param unlocked] is what the run opened (PlayerProfile.record_run).
func show_run(e: ExpeditionState, stats: RunStats, unlocked: Array = []) -> void:
	unlock_lines = []
	for u in unlocked:
		unlock_lines.append("UNLOCKED  ·  %s" % String(u.get("text", "")))
	reveal.set_items(unlocked)
	won = e.status == ExpeditionState.Status.WON
	# Less dim over a painting, so it reads as a place and not a smudge.
	dim = 0.6 if ScreenArt.end_picture(won) != null else 0.7
	title = LoreText.SUMMIT_TITLE if won else LoreText.FALL_TITLE
	title_color = UIStyle.GOLD if won else UIStyle.BAD.lightened(0.15)
	accent = UIStyle.GOLD if won else UIStyle.BAD
	sentence = e.end_reason if e.end_reason != "" else ("You stood on the summit." if won else "The mountain won this time.")
	_sentence.text = sentence
	why_lines = [] if won else why_you_fell(e)
	_why.text = "WHAT GOT YOU\n" + "\n".join(why_lines) if not why_lines.is_empty() else ""
	lore_line = LoreText.end_line(won, _end_act(e), e.seed)
	_lore.text = lore_line
	headline = [
		["SCORE", UIStyle.thousands(e.score), UIStyle.GOLD],
		["HEIGHT CLIMBED (METRES)", UIStyle.thousands(stats.height_climbed()), UIStyle.SANDSTONE_LIGHT],
		["SECTIONS CLEARED", str(stats.sections_cleared()), UIStyle.CREAM],
	]
	var cur := e.current()
	var where := "Base camp" if cur == null else "%s, %s" % [e.act_label(cur.act), e.section_label(cur).to_lower()]
	var best := stats.best_section()
	var gained := stats.cards_gained(e)
	stat_rows = [
		["Height climbed", "%s m" % UIStyle.thousands(stats.height_climbed()), HudIcon.Kind.ARROW_UP],
		["Of the mountain", "%d%%" % roundi(stats.mountain_fraction(e) * 100.0), HudIcon.Kind.FLAG],
		["Highest point", where, HudIcon.Kind.FLAG],
		["Moves climbed", str(stats.moves_climbed()), HudIcon.Kind.MOVE],
		["Sections cleared", "%d of %d" % [stats.sections_cleared(), stats.sections.size()], HudIcon.Kind.FLAG],
		["Major challenges", str(stats.major_challenges_cleared()), HudIcon.Kind.DIFFICULT],
		["Camps, traders, events", str(stats.stops_visited(e)), HudIcon.Kind.REST],
		["Final score", UIStyle.thousands(e.score), HudIcon.Kind.SCORE],
		["Best section", ("+%s" % UIStyle.thousands(int(best.score))) if not best.is_empty() else "-", HudIcon.Kind.SCORE],
		["Peak combo", "x%s" % String.num(stats.peak_multiplier(), 1), HudIcon.Kind.MULTIPLIER],
		["Card triggers", str(stats.card_triggers()), HudIcon.Kind.MOMENTUM],
		["Cards gained", str(gained.size()), HudIcon.Kind.WARD],
		["Grip and Stamina left", "%d · %d" % [e.grip, e.stamina], HudIcon.Kind.GRIP],
		["Time on the mountain", RunStats.format_time(stats.play_seconds), -1],
	]
	var names: PackedStringArray = []
	for c in gained:
		names.append(c.display_name)
	cards_line = ""
	if not best.is_empty():
		cards_line = "Best section: %s.  " % String(best.get("title", ""))
	cards_line += ("New cards: %s." % ", ".join(names)) if not names.is_empty() else "No new cards this run."
	cards_line += "  Mountain seed %d." % e.seed
	_cards.text = cards_line
	stats_shown = false
	_apply_stats_shown()
	open()
	_set_focus(1)
	reveal.play()


## The climbs that cost the most Grip this run, as lines for the end screen.
static func why_you_fell(e: ExpeditionState) -> PackedStringArray:
	var out: PackedStringArray = []
	for c in e.worst_climbs(3):
		var where := "%s, %s" % [String(c.title), e.act_label(int(c.act))]
		var line := "%s: lost %d Grip" % [where, int(c.lost)]
		if not bool(c.get("completed", true)):
			if bool(c.get("fingertips", false)):
				line = "%s: lost %d Grip, and Fingertips caught you" % [where, int(c.lost)]
			else:
				line = "%s: fell after losing the last %d Grip" % [where, int(c.lost)]
		var slip := int(c.get("slip", 0))
		var target := int(c.get("target", 0))
		var got := int(c.get("got", 0))
		if slip > 0 and target > 0:
			var short := target - got
			line += ", %d of it from missing the target by %s point%s (%s of %s)" % [slip, UIStyle.thousands(short), "" if short == 1 else "s", UIStyle.thousands(got), UIStyle.thousands(target)]
		out.append("- " + line + ".")
	return out


func _why_h() -> float:
	if why_lines.is_empty() or stats_shown:
		return 0.0
	return 30.0 + why_lines.size() * 24.0


func toggle_stats() -> void:
	stats_shown = not stats_shown
	_apply_stats_shown()


func _apply_stats_shown() -> void:
	stats_button.text = "HIDE STATS" if stats_shown else "SHOW STATS"
	var rows := ceili(stat_rows.size() / 2.0)
	panel_size = Vector2(W, COLLAPSED_H + _unlocks_h() + _why_h() + (rows * ROW_H + 70.0 if stats_shown else 0.0))
	_stats.visible = stats_shown
	_cards.visible = stats_shown
	_layout()


func _layout_body() -> void:
	if _sentence == null:
		return
	var y := content_top() + 2.0
	_sentence.position = Vector2(30, y)
	_sentence.size = Vector2(W - 60, 26)
	y += 28.0
	_lore.position = Vector2(30, y)
	_lore.size = Vector2(W - 60, 22)
	y += 42.0
	# Headline numbers sit in the panel's own _draw at this y.
	_headline_y = y
	y += 86.0
	_why.visible = _why_h() > 0.0
	_why.position = Vector2(40, y - 4)
	_why.size = Vector2(W - 80, _why_h())
	y += _why_h()
	reveal.position = Vector2(24, y - 6)
	reveal.size = Vector2(W - 48, maxf(_unlocks_h(), 1.0))
	reveal.visible = _unlocks_h() > 0.0
	y += _unlocks_h()
	_stats.position = Vector2(24, y)
	_stats.size = Vector2(W - 48, ceili(stat_rows.size() / 2.0) * ROW_H + 30)
	_cards.position = Vector2(30, y + _stats.size.y + 2)
	_cards.size = Vector2(W - 60, 40)
	var by := panel_size.y - 76.0
	stats_button.size = Vector2(250, 54)
	done_button.size = Vector2(250, 54)
	stats_button.position = Vector2(W * 0.5 - 262, by)
	done_button.position = Vector2(W * 0.5 + 12, by)
	_stats.queue_redraw()


var _headline_y: float = 0.0


## Room for the unlocks turning over.
func _unlocks_h() -> float:
	# The stats take the room once shown; the unlocks have had their moment.
	if reveal == null or reveal.is_empty() or stats_shown:
		return 0.0
	return reveal.strip_height() + 6.0


func _draw() -> void:
	# The Success or Failed painting fills the screen behind the panel
	# (assets/ui/panels/end_summit, end_fall); MenuPanel's dim goes over it.
	var picture := ScreenArt.end_picture(won) if is_open() else null
	if picture != null:
		ScreenArt.draw_backdrop(self, picture, Rect2(Vector2.ZERO, size), 1.0, 0.0, 0.4)
	# The banner, drawn before the panel title so the title sits under it.
	super._draw()
	var r := panel_rect()
	# SUCCESS / FAILED ribbon across the top edge.
	var word := "SUCCESS" if won else "FAILED"
	var col := UIStyle.GOOD.darkened(0.25) if won else UIStyle.BAD.darkened(0.2)
	var f := UIStyle.display_font(900)
	var tw := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var band := Rect2(Vector2(r.get_center().x - tw * 0.5 - 50, r.position.y - 26), Vector2(tw + 100, 46))
	UIStyle.draw_ribbon(self, band.grow(2), UIStyle.INK, 16)
	UIStyle.draw_ribbon(self, band, col, 15)
	UIStyle.draw_vgradient(self, Rect2(band.position + Vector2(18, 3), Vector2(band.size.x - 36, 16)), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0))
	UIStyle.draw_text_centered(self, f, band.get_center() + Vector2(0, -1), word, 30, UIStyle.CREAM, 5)
	# Headline numbers in three columns.
	var hy := r.position.y + _headline_y
	var cw := (r.size.x - 48) / 3.0
	for i in headline.size():
		var cell := Rect2(r.position.x + 24 + cw * i + 4, hy, cw - 8, 72)
		draw_style_box(UIStyle.box(Color(0, 0, 0, 0.28), 8, Color(UIStyle.SANDSTONE, 0.25), 1), cell)
		UIStyle.draw_text_centered(self, UIStyle.body_heavy(), Vector2(cell.get_center().x, cell.position.y + 18), headline[i][0], 12, UIStyle.CREAM_DIM)
		UIStyle.draw_text_centered(self, UIStyle.display_font(800), Vector2(cell.get_center().x, cell.position.y + 46), headline[i][1], 28, headline[i][2], 4)


func _draw_stats() -> void:
	var w := _stats.size.x
	var half := ceili(stat_rows.size() / 2.0)
	var colw := (w - 16) / 2.0
	_stats.draw_string(UIStyle.body_heavy(), Vector2(6, 14), "EXPEDITION STATS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.SANDSTONE_LIGHT)
	var tw := UIStyle.body_heavy().get_string_size("EXPEDITION STATS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_stats.draw_line(Vector2(tw + 16, 9), Vector2(w - 6, 9), Color(UIStyle.SANDSTONE, 0.35), 1.0)
	for i in stat_rows.size():
		var col := 0 if i < half else 1
		var row := i if i < half else i - half
		var x := col * (colw + 16)
		var cy := 26.0 + row * ROW_H + ROW_H * 0.5
		if row % 2 == 0:
			_stats.draw_rect(Rect2(x, cy - ROW_H * 0.5, colw, ROW_H), Color(1, 1, 1, 0.03))
		var kind: int = stat_rows[i][2]
		if kind >= 0:
			HudIcon.paint(_stats, kind, Vector2(x + 14, cy), 16, InfoPanel._icon_color(kind, UIStyle.SANDSTONE_LIGHT))
		var vt: String = stat_rows[i][1]
		var vw := UIStyle.body_heavy().get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_stats.draw_string(UIStyle.body_bold(), Vector2(x + 30, cy + 5), stat_rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, colw - vw - 42, 15, UIStyle.CREAM)
		_stats.draw_string(UIStyle.body_heavy(), Vector2(x + colw - 8 - vw, cy + 5), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIStyle.GOLD if i in [7, 8] else UIStyle.CREAM)


func _set_focus(i: int) -> void:
	_focus = i
	stats_button.focused = i == 0
	done_button.focused = i == 1


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
		get_viewport().set_input_as_handled()


func handle_key(keycode: Key) -> void:
	match keycode:
		KEY_S:
			stats_button.press()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			(stats_button if _focus == 0 else done_button).press()
		KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_UP, KEY_DOWN:
			_set_focus(1 - _focus)
			MenuSounds.play(&"hover")


## The act the run ended in (0 to 2): where the climber stood.
func _end_act(e: ExpeditionState) -> int:
	if e.map == null or e.current_id < 0:
		return 0
	var n: MapNode = e.map.node(e.current_id)
	return n.act if n != null else 0
