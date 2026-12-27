class_name RunEndScreen
extends MenuPanel
## The end of a run: SUCCESS (summit reached) or FAILED, why, and the
## headline numbers. Show stats opens the full stats; Done goes back to the
## main menu; Climb again (Stage 7) goes straight to the run setup, or to a
## new run when there is nothing to choose yet. Nothing starts by itself.
##
## The chalk line (Stage 7, ChalkLine): under the numbers, the run's score
## fills the bar toward the next mark, from the lifetime total before the
## run to the one after, and names what it's filling toward.
##
## Keys: S shows or hides the stats, N climbs again, ← → choose, Enter
## presses (Done to start with).

signal done
## Climb again: a new run, past the main menu.
signal again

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
var again_button: MenuPlaque
## The chalk line: lifetime totals before and after this run (-1 = not shown).
var chalk_before: int = -1
var chalk_after: int = -1
## The total the bar shows right now, as it fills.
var chalk_now: float = 0.0
var _chalk: Control
var _sentence: Label
## Stage 9: which Daily Climb or challenge route this was, and for a Daily
## Climb whether it beat the day's best ("" for a normal run).
var special_note: String = ""
var _note: Label
var _lore: Label
var _cards: Label
## What the run unlocked, turning over one by one (UnlockReveal).
var reveal: UnlockReveal
var _stats: Control
## 0 Show stats, 1 Climb again, 2 Done.
var _focus: int = 2

const W := 660.0
const COLLAPSED_H := 326.0
const ROW_H := 30.0
const CHALK_H := 62.0
const NOTE_H := 26.0
## Seconds the chalk line takes to fill with the run's points.
const CHALK_FILL_TIME := 1.4


func _build() -> void:
	dim = 0.7
	title_centered = true
	panel_size = Vector2(W, COLLAPSED_H)
	_note = UIStyle.label(body, "", 15, UIStyle.GOLD, UIStyle.body_heavy(), 0, W - 60)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sentence = UIStyle.label(body, "", 17, UIStyle.CREAM, UIStyle.body_bold(), 0, W - 60)
	_sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lore = UIStyle.label(body, "", 15, UIStyle.SANDSTONE_LIGHT, UIStyle.body_bold(), 0, W - 60)
	_lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_why = UIStyle.label(body, "", 14, UIStyle.CREAM, UIStyle.body_bold(), 0, W - 80)
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chalk = Control.new()
	_chalk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chalk.draw.connect(_draw_chalk)
	body.add_child(_chalk)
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
	done_button.subtitle = "Enter · main menu"
	done_button.primary = true
	done_button.pressed.connect(func() -> void:
		close()
		done.emit())
	body.add_child(done_button)
	again_button = MenuPlaque.new()
	again_button.text = "CLIMB AGAIN"
	again_button.subtitle = "N · a new mountain"
	again_button.pressed.connect(func() -> void:
		close()
		again.emit())
	body.add_child(again_button)
	stats_button.hovered.connect(func() -> void: _set_focus(0))
	again_button.hovered.connect(func() -> void: _set_focus(1))
	done_button.hovered.connect(func() -> void: _set_focus(2))


## Fills the screen from a finished expedition and its stats.
## [param unlocked] is what the run opened (PlayerProfile.record_run).
## [param p_before] and [param p_after]: the chalk line's lifetime totals
## before and after this run (-1 leaves the chalk line out).
## [param note]: a line for a Daily Climb or challenge route (Stage 9;
## GameShell.special_end_note), shown in gold over the sentence.
func show_run(e: ExpeditionState, stats: RunStats, unlocked: Array = [], p_before: int = -1, p_after: int = -1, note: String = "") -> void:
	special_note = note
	_note.text = note
	var daily := SpecialRuns.is_daily(e.special)
	again_button.subtitle = "N · today's climb again" if daily else ("N · this route again" if e.special != &"" else "N · a new mountain")
	chalk_before = p_before
	chalk_after = maxi(p_after, p_before)
	chalk_now = float(maxi(p_before, 0))
	unlock_lines = []
	for u in unlocked:
		unlock_lines.append("UNLOCKED  ·  %s" % String(u.get("text", "")))
	won = e.status == ExpeditionState.Status.WON
	# A fall also lists what got you, so only a summit has room for two rows.
	reveal.max_rows = 2 if won else 1
	reveal.set_items(unlocked)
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
		["Sections cleared", _cleared_text(stats), HudIcon.Kind.FLAG],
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
	if e.pitch_mode:
		_pitch_lines(e, stats, where)
	_cards.text = cards_line
	stats_shown = false
	_apply_stats_shown()
	open()
	_set_focus(2)
	reveal.play()
	_fill_chalk()


## A v0.3 run's numbers: metres and pitches, not v0.2's score, combos and
## card triggers.
func _pitch_lines(e: ExpeditionState, stats: RunStats, where: String) -> void:
	var best := stats.best_section()
	var sent := stats.smashed_count()
	headline = [
		["METRES CLIMBED", UIStyle.thousands(e.score), UIStyle.GOLD],
		["PITCHES TOPPED", str(stats.sections_cleared()), UIStyle.SANDSTONE_LIGHT],
		["BIGGEST MOVE", "%s m" % PitchFormat.metres(e.best_move), UIStyle.CREAM],
	]
	var gear_names: PackedStringArray = []
	for g in e.gear:
		gear_names.append(PitchGear.get_gear(g).title)
	stat_rows = [
		["Metres climbed", "%s m" % UIStyle.thousands(e.score), HudIcon.Kind.ARROW_UP],
		["Of the mountain", "%d%%" % roundi(stats.mountain_fraction(e) * 100.0), HudIcon.Kind.FLAG],
		["Highest point", where, HudIcon.Kind.FLAG],
		["Pitches topped", "%d of %d" % [stats.sections_cleared(), stats.sections.size()] + ("  ·  %d sent" % sent if sent > 0 else ""), HudIcon.Kind.FLAG],
		["Major challenges", str(stats.major_challenges_cleared()), HudIcon.Kind.DIFFICULT],
		["Above the summit", ("%d pitch%s, %s m" % [e.above, "" if e.above == 1 else "es", PitchFormat.metres(e.above_metres)]) if e.above > 0 else "-", HudIcon.Kind.ARROW_UP],
		["Camps, Prue, events", str(stats.stops_visited(e)), HudIcon.Kind.REST],
		["Best pitch", ("%s m, %s" % [UIStyle.thousands(int(best.score)), String(best.get("title", ""))]) if not best.is_empty() else "-", HudIcon.Kind.SCORE],
		["Biggest move", "%s m" % PitchFormat.metres(e.best_move), HudIcon.Kind.MOVE],
		["Cards played", str(stats.moves_climbed()), HudIcon.Kind.MOMENTUM],
		["Deck and rack", "%d cards · %d gear" % [e.climb_deck.size(), e.gear.size()], HudIcon.Kind.WARD],
		["Grip left", "%d of %d" % [e.grip, e.max_grip], HudIcon.Kind.GRIP],
		["Time on the mountain", RunStats.format_time(stats.play_seconds), -1],
	]
	cards_line = ("Best pitch: %s.  " % String(best.get("title", ""))) if not best.is_empty() else ""
	cards_line += ("Gear: %s." % ", ".join(gear_names)) if not gear_names.is_empty() else "No gear this run."
	cards_line += "  Mountain seed %d." % e.seed


## "7 of 9", and how many of them were smashed (twice the target, Stage 6).
static func _cleared_text(stats: RunStats) -> String:
	var t := "%d of %d" % [stats.sections_cleared(), stats.sections.size()]
	var smashed := stats.smashed_count()
	return t + ("  ·  %d smashed" % smashed if smashed > 0 else "")


## The climbs that cost the most Grip this run, as lines for the end screen.
static func why_you_fell(e: ExpeditionState) -> PackedStringArray:
	var out: PackedStringArray = []
	for c in e.worst_climbs(3):
		var where := "%s, %s" % [String(c.title), e.act_label(int(c.act))]
		var line := "%s: lost %d Grip" % [where, int(c.lost)]
		if not bool(c.get("completed", true)):
			if bool(c.get("fingertips", false)):
				line = "%s: Fingertips caught you once, but the last %d Grip went" % [where, int(c.lost)]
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


## The chalk line fills from the old total to the new one.
func _fill_chalk() -> void:
	if _chalk_h() <= 0.0:
		return
	if chalk_after <= chalk_before:
		chalk_now = chalk_after
		_chalk.queue_redraw()
		return
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_method(func(v: float) -> void:
		var crossed := ChalkLine.reached(int(v)) > ChalkLine.reached(int(chalk_now))
		chalk_now = v
		if crossed:
			_sfx("target_reached", -6.0)
		_chalk.queue_redraw(), float(chalk_before), float(chalk_after), CHALK_FILL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Shows the chalk line filled at once (tests, captures).
func finish_chalk() -> void:
	chalk_now = float(maxi(chalk_after, 0))
	if _chalk != null:
		_chalk.queue_redraw()


func _note_h() -> float:
	return NOTE_H if special_note != "" else 0.0


func _chalk_h() -> float:
	return CHALK_H if chalk_before >= 0 else 0.0


func _why_h() -> float:
	if why_lines.is_empty() or stats_shown:
		return 0.0
	return 26.0 + why_lines.size() * 20.0


func toggle_stats() -> void:
	stats_shown = not stats_shown
	_apply_stats_shown()


func _apply_stats_shown() -> void:
	stats_button.text = "HIDE STATS" if stats_shown else "SHOW STATS"
	var rows := ceili(stat_rows.size() / 2.0)
	panel_size = Vector2(W, COLLAPSED_H + _note_h() + _chalk_h() + _unlocks_h() + _why_h() + (rows * ROW_H + 52.0 if stats_shown else 0.0))
	_stats.visible = stats_shown
	_cards.visible = stats_shown
	_layout()


func _layout_body() -> void:
	if _sentence == null:
		return
	var y := content_top() + 2.0
	_note.visible = _note_h() > 0.0
	_note.position = Vector2(30, y - 4)
	_note.size = Vector2(W - 60, 22)
	y += _note_h()
	_sentence.position = Vector2(30, y)
	_sentence.size = Vector2(W - 60, 26)
	y += 28.0
	_lore.position = Vector2(30, y)
	_lore.size = Vector2(W - 60, 22)
	y += 42.0
	# Headline numbers sit in the panel's own _draw at this y.
	_headline_y = y
	y += 86.0
	_chalk.visible = _chalk_h() > 0.0
	_chalk.position = Vector2(30, y - 6)
	_chalk.size = Vector2(W - 60, maxf(_chalk_h() - 6.0, 1.0))
	y += _chalk_h()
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
	for b in [stats_button, again_button, done_button]:
		b.size = Vector2(196, 54)
	stats_button.position = Vector2(W * 0.5 - 98 - 208, by)
	again_button.position = Vector2(W * 0.5 - 98, by)
	done_button.position = Vector2(W * 0.5 + 98 + 12, by)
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


## The chalk line: the run's points going on Mags's line, the bar from the
## last mark to the next, and what the next mark opens.
func _draw_chalk() -> void:
	if chalk_before < 0:
		return
	var w := _chalk.size.x
	var now := int(chalk_now)
	var gained := maxi(chalk_after - chalk_before, 0)
	var f := UIStyle.body_heavy()
	_chalk.draw_string(f, Vector2(0, 13), "THE CHALK LINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.SANDSTONE_LIGHT)
	var hw := f.get_string_size("THE CHALK LINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_chalk.draw_string(f, Vector2(hw + 10, 13), "+%s this run" % ChalkLine.amount(gained), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOLD)
	var seg := ChalkLine.segment(now)
	var tot := "%s of %s" % [UIStyle.thousands(now), ChalkLine.amount(int(seg[1]))] if int(seg[1]) > int(seg[0]) else ChalkLine.amount(now)
	var tw := f.get_string_size(tot, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_chalk.draw_string(f, Vector2(w - tw, 13), tot, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.CREAM)
	# What was on the line before this run is fainter than what it added.
	var before_frac := 0.0
	if chalk_before >= int(seg[0]) and int(seg[1]) > int(seg[0]):
		before_frac = float(chalk_before - int(seg[0])) / float(int(seg[1]) - int(seg[0]))
	draw_chalk_bar(_chalk, Rect2(0, 20, w, 14), ChalkLine.fraction(now), _time, before_frac)
	_chalk.draw_string(UIStyle.body_bold(), Vector2(0, 52), ChalkLine.next_text(now), HORIZONTAL_ALIGNMENT_LEFT, w, 14, UIStyle.CREAM_DIM)


var _time: float = 0.0


func _process(delta: float) -> void:
	if is_open() and _chalk != null and _chalk.visible:
		_time += delta
		_chalk.queue_redraw()


## A chalk bar on a slate: [param frac] of [param r] filled with a rough
## chalk stroke. Shared by the end screen and the Progress screen.
## [param before]: the part (0..1) that was there before, drawn fainter.
static func draw_chalk_bar(ci: CanvasItem, r: Rect2, frac: float, t: float = 0.0, before: float = 0.0) -> void:
	ci.draw_style_box(UIStyle.box(Color("1f2b24"), 4, Color("5a3a22"), 2), r)
	var inner := r.grow(-3)
	var fw := inner.size.x * clampf(frac, 0.0, 1.0)
	if fw > 1.0:
		var chalk := Color(0.93, 0.92, 0.86)
		var bw := minf(inner.size.x * clampf(before, 0.0, 1.0), fw)
		if bw > 0.5:
			ci.draw_rect(Rect2(inner.position, Vector2(bw, inner.size.y)), Color(chalk, 0.4))
		ci.draw_rect(Rect2(inner.position + Vector2(bw, 0), Vector2(fw - bw, inner.size.y)), Color(chalk, 0.9))
		# Rough edges, like chalk dragged along the board.
		var n := int(fw / 6.0)
		for i in n:
			var x := inner.position.x + i * 6.0 + 2.0
			var j := sin(i * 12.9898 + 1.7) * 0.5 + 0.5
			ci.draw_line(Vector2(x, inner.position.y + j * 2.0), Vector2(x + 3.0, inner.end.y - (1.0 - j) * 2.0), Color(1, 1, 1, 0.25), 1.0)
		ci.draw_line(Vector2(inner.position.x + fw, inner.position.y - 1), Vector2(inner.position.x + fw, inner.end.y + 1), Color(UIStyle.GOLD, 0.6 + 0.3 * sin(t * 4.0)), 2.0)


func _sfx(name: String, volume_db: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var audio := tree.root.get_node_or_null(^"Audio")
	if audio != null and audio.has_method("sfx"):
		audio.call("sfx", "sfx/" + name, 1.0, volume_db, 0.03)


func _set_focus(i: int) -> void:
	_focus = i
	stats_button.focused = i == 0
	again_button.focused = i == 1
	done_button.focused = i == 2


func focus() -> int:
	return _focus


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
		KEY_N:
			MenuSounds.play(&"click")
			again_button.press()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			[stats_button, again_button, done_button][_focus].press()
		KEY_LEFT, KEY_UP:
			_set_focus(posmod(_focus - 1, 3))
			MenuSounds.play(&"hover")
		KEY_RIGHT, KEY_DOWN, KEY_TAB:
			_set_focus(posmod(_focus + 1, 3))
			MenuSounds.play(&"hover")


## The act the run ended in (0 to 2): where the climber stood.
func _end_act(e: ExpeditionState) -> int:
	if e.map == null or e.current_id < 0:
		return 0
	var n: MapNode = e.map.node(e.current_id)
	return n.act if n != null else 0
