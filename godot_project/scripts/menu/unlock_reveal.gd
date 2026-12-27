class_name UnlockReveal
extends Control
## "New on the mountain": what a finished run unlocked, on the end screen.
## Each unlock turns over one after another with a burst of light: a card
## as the real card, a starting kit as its first cards, a grade as a star.
## Under each, what it is and the milestone that opened it.
##
## Fed from PlayerProfile.record_run(): {"kind": "milestone", "id": ...},
## {"kind": "grade", "id": grade}, and since Stage 7 {"kind": "chalk", "id":
## step index} (ChalkLine: a card, a profile picture or a tally board line)
## and {"kind": "goal", "id": goal id} (Guidebook: a chalk tick, the
## smallest token, as the goals are the smallest things).

## [kind ("card" | "kit" | "grade" | "picture" | "board" | "goal"), cards
## (Array[CardDefinition]), name, why, grade (or the picture's index)]
var items: Array = []
## The turning-over tweens, stopped when the items change under them (two
## runs ending back to back) so they don't reach for items that are gone.
var _tweens: Array[Tween] = []
var _holders: Array = []   # Control per item (cards inside), or null for a grade
var _shown: PackedFloat32Array = []   # 0..1 per item: how far it has turned over
var _burst: PackedFloat32Array = []   # 0..1 per item: the light burst
var _scale: float = 0.62
var _time: float = 0.0

const HEADER_H := 26.0
const CAPTION_H := 40.0
const GAP := 16.0
## More than this many share two rows ([member max_rows] allowing).
const ROW_MOST := 7
## More than this many and the guidebook's ticks count as one token.
const TICKS_APART := 10
## The end screen gives a summit room for two rows.
var max_rows: int = 1
const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place)


func set_items(unlocked: Array) -> void:
	stop()
	for h in _holders:
		if h != null:
			h.queue_free()
	_holders = []
	items = []
	var pool := Unlocks._full_pool()
	for u in unlocked:
		if String(u.get("kind", "")) == "chalk":
			var i := int(u.get("id", -1))
			if i < 0 or i >= ChalkLine.steps().size():
				continue
			var st: Dictionary = ChalkLine.steps()[i]
			var why := "Chalk line · %s" % ChalkLine.amount(int(st.at))
			match String(st.kind):
				"card":
					if ExpeditionGame.use_pitch:
						var pc := PitchCardLibrary.make(StringName(st.id))
						if pc != null:
							items.append(["pcard", [pc], pc.title, why, 0])
						continue
					var c := pool.get_card(StringName(st.id))
					if c != null:
						items.append(["card", [c], c.display_name, why, 0])
				"picture":
					items.append(["picture", [], String(st.name), why, ProfileLook.avatar_index(String(st.id))])
				"board":
					items.append(["board", [], String(st.name), why, 0])
			continue
		if String(u.get("kind", "")) == "goal":
			var g := Guidebook.goal(StringName(u.get("id", "")))
			if not g.is_empty():
				items.append(["goal", [], String(g.title), "Guidebook · %s" % String(g.who), 0])
			continue
		if String(u.get("kind", "")) == "challenge":
			# A challenge route summited (Stage 9): a chalk tick, like a goal.
			var cr := ChallengeRoutes.route(StringName(u.get("id", "")))
			if not cr.is_empty():
				items.append(["goal", [], String(cr.name), "Challenge route · %s" % String(cr.who), 0])
			continue
		if String(u.get("kind", "")) == "grade":
			var g := int(u.get("id", 0))
			# Since Stage 8 a grade opens for one kit: name the kit under it.
			var why := DifficultyGrades.name_of(clampi(g, 0, 8))
			var kit := StringName(u.get("kit", ""))
			if Unlocks.KITS.has(kit):
				why = "%s kit" % Unlocks.kit_preset(kit).display_name
			items.append(["grade", [], "Grade %s" % ROMAN[clampi(g, 0, 8)], why, g])
			continue
		var m := Unlocks.milestone(StringName(u.get("id", "")))
		if m.is_empty():
			continue
		if m.kind == Unlocks.Kind.GEAR:
			var g := PitchGear.get_gear(StringName(m.reward))
			if g != null:
				items.append(["gear", [StringName(m.reward)], g.title, String(m.title), 0])
		elif m.kind == Unlocks.Kind.CARD:
			var cs: Array = []
			var names: PackedStringArray = []
			for id in Unlocks.cards_of(m):
				var c := pool.get_card(id)
				if c != null:
					cs.append(c)
					names.append(c.display_name)
			if not cs.is_empty():
				# Two or more cards fan out like a kit; the name would run long.
				items.append(["card", cs, names[0] if names.size() == 1 else "%d new cards" % names.size(), String(m.title), 0])
		else:
			var preset := Unlocks.kit_preset(m.reward)
			if ExpeditionGame.use_pitch:
				# v0.3: the kit is the plain ten cards with its own first card
				# in a Chalk Up's place, so show that card (the purse has none).
				var kc: String = PitchCardLibrary.KIT_CARD.get(ExpeditionState.KIT_BUILDS.get(StringName(m.reward), &""), "reach")
				var pk := PitchCardLibrary.make(StringName(kc))
				if pk != null:
					items.append(["pcard", [pk], "%s kit" % preset.display_name, String(m.title), 0])
					continue
			var cs: Array = []
			for c in preset.build:
				if cs.size() < 3:
					cs.append(c)
			items.append(["kit", cs, "%s kit" % preset.display_name, String(m.title), 0])
	_gather_ticks()
	_shown = PackedFloat32Array()
	_burst = PackedFloat32Array()
	for it in items:
		_shown.append(0.0)
		_burst.append(0.0)
		if it[0] in ["grade", "picture", "board", "goal"]:
			_holders.append(null)
			continue
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cards: Array = it[1]
		if it[0] in ["pcard", "gear"]:
			# v0.3: a pitch card or a piece of gear, drawn at the compact card's size.
			var node: Control
			if it[0] == "pcard":
				node = PitchCardView.new().setup(cards[0])
			else:
				var tile := PitchPanel.new()
				tile.size = PitchCardView.SIZE
				var gid: StringName = cards[0]
				tile.painter = func(ci: Control) -> void: PitchPickScreen.paint_gear(ci, gid)
				node = tile
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			node.scale = Vector2.ONE * (CardView.COMPACT_SIZE.y / PitchCardView.SIZE.y)
			holder.add_child(node)
			holder.size = PitchCardView.SIZE * node.scale
			holder.pivot_offset = holder.size * 0.5
			holder.modulate.a = 0.0
			add_child(holder)
			_holders.append(holder)
			continue
		for i in cards.size():
			var v := CardView.new()
			v.setup(cards[i], CardView.Layout.COMPACT, i)
			v.lift_height = 12.0
			v.home = Vector2(i * 30.0, 0)
			v.rotation = deg_to_rad((i - (cards.size() - 1) * 0.5) * 5.0)
			v.pivot_offset = v.size * Vector2(0.5, 1.0)
			holder.add_child(v)
		holder.size = Vector2(CardView.COMPACT_SIZE.x + (cards.size() - 1) * 30.0, CardView.COMPACT_SIZE.y)
		holder.pivot_offset = holder.size * 0.5
		holder.modulate.a = 0.0
		add_child(holder)
		_holders.append(holder)
	_place()
	queue_redraw()


## A big first summit can open fifteen things at once, too many to read:
## then the guidebook's ticks become one token that says how many.
func _gather_ticks() -> void:
	if items.size() <= TICKS_APART:
		return
	var ticks := items.filter(func(it) -> bool: return it[0] == "goal" and String(it[3]).begins_with("Guidebook"))
	if ticks.size() < 2:
		return
	items = items.filter(func(it) -> bool: return it not in ticks)
	items.append(["goal", [], "%d goals ticked" % ticks.size(), "Mags's guidebook", 0])


func _rows_n() -> int:
	return 2 if items.size() > ROW_MOST and max_rows > 1 else 1


## Two rows leave room beside each token for its words.
func _gap() -> float:
	return GAP if _rows_n() == 1 else 48.0


## How many items sit in row [param r], the first row taking the odd one.
func _row_size(r: int) -> int:
	if _rows_n() == 1:
		return items.size()
	return ceili(items.size() / 2.0) if r == 0 else items.size() / 2


## Each item's place at the current scale: [centre of its picture, width].
func _slots() -> Array:
	var out: Array = []
	var card_h := CardView.COMPACT_SIZE.y * _scale
	var i := 0
	for r in _rows_n():
		var n := _row_size(r)
		var total := -_gap()
		for k in n:
			total += _token_w(i + k) + _gap()
		var x := (size.x - total) * 0.5
		var y := HEADER_H + 4.0 + card_h * 0.5 + r * (card_h + CAPTION_H)
		for k in n:
			var w := _token_w(i + k)
			out.append([Vector2(x + w * 0.5, y), w])
			x += w + _gap()
		i += n
	return out


func is_empty() -> bool:
	return items.is_empty()


## The height the strip needs (0 when there's nothing to show).
func strip_height() -> float:
	if items.is_empty():
		return 0.0
	return HEADER_H + (CardView.COMPACT_SIZE.y * _scale + CAPTION_H) * _rows_n() + 8.0


func _token_w(i: int) -> float:
	match String(items[i][0]):
		"grade":
			return CardView.COMPACT_SIZE.x * _scale
		"kit":
			return (CardView.COMPACT_SIZE.x + (items[i][1].size() - 1) * 30.0) * _scale
	return CardView.COMPACT_SIZE.x * _scale


func _place() -> void:
	if items.is_empty() or size.x <= 0.0:
		return
	# Shrink to fit when a run unlocked a lot.
	_scale = 0.62 if _rows_n() == 1 else 0.44
	var fit := 1.0
	var at := 0
	for r in _rows_n():
		var n := _row_size(r)
		var wide := 0.0
		for k in n:
			wide += _token_w(at + k)
		at += n
		if wide + _gap() * (n - 1) > size.x - 10.0:
			fit = minf(fit, (size.x - 10.0 - _gap() * (n - 1)) / wide)
	_scale *= fit
	var slots := _slots()
	for i in items.size():
		var c: Vector2 = slots[i][0]
		var h: Control = _holders[i]
		if h != null:
			h.scale = Vector2(_scale * maxf(_shown[i], 0.02), _scale)
			h.position = c - h.size * 0.5
			# Scale about the token's centre (the flip).
			h.pivot_offset = h.size * 0.5
	queue_redraw()


## Turns the unlocks over one after another.
func play(delay: float = 0.55) -> void:
	stop()
	for i in items.size():
		_shown[i] = 0.0
		_burst[i] = 0.0
		var t := create_tween()
		_tweens.append(t)
		t.tween_interval(delay + i * 0.38)
		t.tween_callback(func() -> void:
			if items[i][0] == "goal":
				# A goal is a small thing: a soft chalk tick, not a fanfare.
				_sfx("card_draw", -8.0)
			else:
				_sfx("reward_popup" if i == 0 else "card_draw", -4.0 if i == 0 else -2.0)
			if items[i][0] == "grade":
				_sfx("target_reached", -4.0)
			if _holders[i] != null:
				(_holders[i] as Control).modulate.a = 1.0)
		t.tween_method(func(v: float) -> void:
			_shown[i] = v
			_place(), 0.0, 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_callback(func() -> void:
			if _holders[i] != null:
				for c in (_holders[i] as Control).get_children():
					if c is CardView:
						(c as CardView).flash())
		var b := create_tween()
		_tweens.append(b)
		b.tween_interval(delay + i * 0.38 + 0.18)
		b.tween_method(func(v: float) -> void:
			_burst[i] = v
			queue_redraw(), 0.0, 1.0, 0.7)


func stop() -> void:
	for t in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()


## Shows everything at once (no animation).
func show_all() -> void:
	stop()
	for i in items.size():
		_shown[i] = 1.0
		_burst[i] = 1.0
		if _holders[i] != null:
			(_holders[i] as Control).modulate.a = 1.0
	_place()


func _process(delta: float) -> void:
	if items.is_empty() or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if items.is_empty():
		return
	var head := "NEW ON THE MOUNTAIN"
	var f := UIStyle.body_heavy()
	var tw := f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var cx := size.x * 0.5
	draw_line(Vector2(cx - tw * 0.5 - 90, 9), Vector2(cx - tw * 0.5 - 12, 9), Color(UIStyle.GOLD, 0.5), 1.0)
	draw_line(Vector2(cx + tw * 0.5 + 12, 9), Vector2(cx + tw * 0.5 + 90, 9), Color(UIStyle.GOLD, 0.5), 1.0)
	UIStyle.draw_text_centered(self, f, Vector2(cx, 9), head, 13, UIStyle.GOLD)
	var slots := _slots()
	var card_h := CardView.COMPACT_SIZE.y * _scale
	for i in items.size():
		var w: float = slots[i][1]
		var c: Vector2 = slots[i][0]
		# The light burst behind as it turns over.
		var b := _burst[i]
		if b > 0.0 and b < 1.0:
			draw_circle(c, w * (0.4 + b * 0.9), Color(UIStyle.GOLD, 0.35 * (1.0 - b)))
		if _shown[i] >= 1.0:
			draw_circle(c, w * 0.72, Color(UIStyle.GOLD, 0.07 + 0.04 * sin(_time * 2.5 + i)))
		match String(items[i][0]):
			"grade":
				_draw_grade_star(c, w * 0.42, _shown[i], int(items[i][4]))
			"picture":
				_draw_picture(c, w * 0.8, _shown[i], int(items[i][4]))
			"board":
				_draw_board(c, w, _shown[i])
			"goal":
				_draw_goal(c, w * 0.62, _shown[i])
		if _shown[i] > 0.6:
			var a := clampf((_shown[i] - 0.6) / 0.4, 0.0, 1.0)
			var ty := c.y + card_h * 0.5 + 15.0
			# Captions may run wider than the token when there's room.
			var cap_w := (w + _gap() - 6.0) if _rows_n() > 1 else maxf(w + _gap() - 2, minf(size.x / maxf(_row_size(0), 1.0) - 8.0, 220.0))
			_caption(Vector2(c.x, ty), String(items[i][2]), 13, Color(UIStyle.GOLD, a), cap_w)
			_caption(Vector2(c.x, ty + 17.0), String(items[i][3]), 11, Color(UIStyle.CREAM_DIM, a), cap_w)


func _draw_grade_star(c: Vector2, r: float, shown: float, g: int) -> void:
	if shown <= 0.0:
		return
	var sx := maxf(shown, 0.02)
	var pts := PackedVector2Array()
	for i in 10:
		var a := i * TAU / 10.0 - PI / 2.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a) * rr * sx, sin(a) * rr))
	draw_circle(c, r * 1.25, Color(0.12, 0.13, 0.25, 0.9))
	draw_arc(c, r * 1.25, 0, TAU, 40, UIStyle.GOLD, 2.0, true)
	draw_colored_polygon(pts, UIStyle.GOLD)
	UIStyle.draw_text_centered(self, UIStyle.display_font(900), c + Vector2(0, 2), ROMAN[clampi(g, 0, 8)], 15, UIStyle.INK)


## A profile picture from the chalk line, turning over.
func _draw_picture(c: Vector2, side: float, shown: float, index: int) -> void:
	if shown <= 0.0 or index < 0:
		return
	var sx := maxf(shown, 0.02)
	var r := Rect2(c - Vector2(side * 0.5 * sx, side * 0.5), Vector2(side * sx, side))
	ProfileLook.draw_avatar(self, r, index, UIStyle.GOLD, shown >= 1.0)


## A line on the tally board: a little slate with a fresh chalk mark.
func _draw_board(c: Vector2, w: float, shown: float) -> void:
	if shown <= 0.0:
		return
	var sx := maxf(shown, 0.02)
	var r := Rect2(c - Vector2(w * 0.5 * sx, w * 0.36), Vector2(w * sx, w * 0.72))
	draw_style_box(UIStyle.box(Color("5a3a22"), 5, Color("2c1a0f"), 2), r)
	draw_rect(r.grow(-5), Color("1f2b24"))
	if shown > 0.6:
		StoryArt.draw_tally(self, r.get_center() + Vector2(-w * 0.16, -w * 0.1), w * 0.26, 0.5, 5, clampf((shown - 0.6) / 0.4, 0.0, 1.0))


## A goal ticked in Mags's guidebook: a scrap of the book with a chalk tick.
func _draw_goal(c: Vector2, side: float, shown: float) -> void:
	if shown <= 0.0:
		return
	var sx := maxf(shown, 0.02)
	var r := Rect2(c - Vector2(side * 0.5 * sx, side * 0.5), Vector2(side * sx, side))
	UIStyle.draw_parchment(self, r, 6)
	if shown > 0.5:
		var a := clampf((shown - 0.5) / 0.5, 0.0, 1.0)
		var p0 := r.position + r.size * Vector2(0.24, 0.55)
		var p1 := r.position + r.size * Vector2(0.43, 0.74)
		var p2 := r.position + r.size * Vector2(0.78, 0.26)
		draw_polyline(PackedVector2Array([p0, p1, p2]), Color(UIStyle.INK, a), maxf(3.0, side * 0.09), true)


func _caption(p: Vector2, text: String, fs: int, col: Color, max_w: float) -> void:
	var f := UIStyle.body_heavy()
	var size_now := fs
	while size_now > 8 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now).x > max_w:
		size_now -= 1
	text = InfoPanel.ellipsize(text, f, size_now, max_w)
	UIStyle.draw_text_centered(self, f, p, text, size_now, col, 3)


func _sfx(name: String, volume_db: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var audio := tree.root.get_node_or_null(^"Audio")
	if audio != null and audio.has_method("sfx"):
		audio.call("sfx", "sfx/" + name, 1.0, volume_db, 0.03)
