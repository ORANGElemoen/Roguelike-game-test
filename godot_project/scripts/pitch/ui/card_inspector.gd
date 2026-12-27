class_name CardInspector
extends CanvasLayer
## Right-click any v0.3 card (in the hand, a reward, Prue's stall, the deck
## view) to read it in full (UI and game feel pass, 26 Dec 2026): the card
## large, what its kind and hold mean, every rule word on it explained, its
## build and its flavour line. Any click, key or a second right-click closes
## it; it swallows that input so nothing behind it acts.

const GLOSSARY := {
	"brace": ["Brace", "Blocks Grip the mountain would take at the end of the turn. Unused Brace is lost then."],
	"flow": ["Flow", "Multiplies every move. Each move you play in a turn raises it by %s; it resets at End turn."],
	"pace": ["Pace", "Extra metres added to every move you play this pitch."],
	"stamina": ["Stamina", "Pays for cards. You get %d each turn; the gem on a card is its cost."],
	"grip": ["Grip", "Your life. The mountain takes it at the end of each turn; at 0 you fall."],
	"draw": ["Draw", "Take cards from your draw pile into your hand."],
	"pumped": ["Pumped", "A dead card the mountain adds to your deck. It clogs your hand."],
	"exhaust": ["Exhaust", "Played once, then gone for the rest of the pitch."],
}

const KIND_TEXT := {
	PitchCard.Kind.MOVE: "MOVE: climbs metres. Moves raise Flow, so chaining them in one turn climbs more.",
	PitchCard.Kind.SKILL: "SKILL: doesn't climb. It braces, draws, rests or sets up the next move.",
	PitchCard.Kind.POWER: "POWER: once played, it works for the rest of the pitch.",
	PitchCard.Kind.STATUS: "STATUS: dead weight the mountain puts in your deck. It can't be played.",
}

const TAG_TEXT := {
	&"crimp": "CRIMP: small edges. Rock bands marked for Crimp moves multiply it.",
	&"jug": "JUG: big holds. Rock bands marked for Jug moves multiply it.",
	&"dyno": "DYNO: a jump. Overhangs multiply Dyno moves.",
}

const BUILD_TEXT := {
	&"grip": "IRON GRIP: hold on and Brace, and turn the hits you block into height.",
	&"hum": "THE HUM: long chains of moves in one turn, riding Flow.",
	&"haul": "LONG HAUL: Pace and steady metres that pay off over a long pitch.",
	&"edge": "ON THE EDGE: risk Grip for big moves.",
}

static var _current: CardInspector

var card: PitchCard
var live_metres: float = -1.0
var _view: PitchCardView
var _panel: PitchPanel
var _dim: ColorRect
var _lines: Array = []


static func is_open() -> bool:
	return _current != null and is_instance_valid(_current)


## Opens the inspector for [param c] over everything; [param metres] is
## what it climbs right now (moves in the hand), or -1.
static func open(c: PitchCard, metres: float = -1.0) -> CardInspector:
	if is_open():
		_current.close()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or c == null:
		return null
	var ins := CardInspector.new()
	ins.card = c
	ins.live_metres = metres
	ins.layer = 90
	tree.root.add_child(ins)
	_current = ins
	return ins


func _ready() -> void:
	var vs := get_viewport().get_visible_rect().size
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.02, 0.04, 0.0)
	_dim.size = vs
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(_dim)
	_view = PitchCardView.new().setup(card)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.live_metres = live_metres
	_view.pivot_offset = PitchCardView.SIZE * 0.5
	var big := 1.75
	_view.position = Vector2(vs.x * 0.5 - 40 - PitchCardView.SIZE.x * (0.5 + big * 0.5) - 20, vs.y * 0.5 - PitchCardView.SIZE.y * 0.5)
	add_child(_view)
	_lines = explain(card)
	var ph := clampf(_panel_height(), 420.0, vs.y - 32.0)
	_panel = PitchPanel.make(self, Rect2(vs.x * 0.5 - 20, (vs.y - ph) * 0.5, 470, ph), _paint_panel)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.pivot_offset = Vector2(0, ph * 0.5)
	# Opens with a pop: the card grows from its size in the hand.
	_view.scale = Vector2.ONE * 1.0
	_panel.modulate.a = 0.0
	_panel.position.x += 30
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "color:a", 0.78, 0.16)
	tw.tween_property(_view, "scale", Vector2.ONE * big, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.2).set_delay(0.06)
	tw.tween_property(_panel, "position:x", _panel.position.x - 30, 0.24).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	PitchAudio.sfx("card_pickup", 1.0, -6.0)


## What each part of [param c] means, as [heading, text] pairs: kind, hold,
## the rule words on it, its build.
static func explain(c: PitchCard) -> Array:
	var out: Array = []
	out.append(KIND_TEXT.get(c.kind, ""))
	if TAG_TEXT.has(c.tag):
		out.append(TAG_TEXT[c.tag])
	var words := c.text().to_lower()
	for k in GLOSSARY:
		if words.find(k) >= 0:
			var g: Array = GLOSSARY[k]
			var t := String(g[1])
			if k == "flow":
				t = t % str(PitchRunner.FLOW_STEP)
			elif k == "stamina":
				t = t % PitchRunner.STAMINA
			out.append("%s: %s" % [String(g[0]).to_upper(), t])
	if BUILD_TEXT.has(c.build):
		out.append(BUILD_TEXT[c.build])
	# What an upgrade makes of it, or what it was before one.
	var up := c.upgrade()
	if up != null:
		out.append("UPGRADED, %s: %s" % [up.display_title().to_upper(), PitchCard.upgrade_line(up)])
	elif c.upgraded:
		var was := c.base()
		out.append("BEFORE THE UPGRADE: %s%s" % ["Cost %d. " % was.cost if was.cost != c.cost else "", was.text()])
	return out


## How tall the panel has to be for everything on it.
func _panel_height() -> float:
	var w := 470.0 - 44.0
	var y := 102.0 + UIStyle.text_height(card.text(), UIStyle.body_bold(), 17, w) + 14.0
	for l in _lines:
		if String(l) != "":
			var line := String(l)
			y += 24.0 + UIStyle.text_height(line.substr(line.find(":") + 1).strip_edges(), UIStyle.body_font(), 14, w) + 6.0
	if card.flavour != "":
		y += UIStyle.text_height(card.flavour, UIStyle.hand_font(), 19, w) + 8.0
	return y + 34.0


func _paint_panel(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UIStyle.draw_panel(ci, r, 14, Color(UIStyle.CHARCOAL, 0.97))
	ci.draw_string(UIStyle.display_font(900), Vector2(22, 46), card.display_title(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 30, UIStyle.UPGRADE_LIGHT if card.upgraded else UIStyle.GOLD)
	var sub := "Costs %d Stamina" % card.cost if card.kind != PitchCard.Kind.STATUS else "Can't be played"
	if live_metres >= 0.0 and card.kind == PitchCard.Kind.MOVE:
		sub += "  ·  climbs %s m right now" % PitchFormat.metres(live_metres)
	ci.draw_string(UIStyle.body_heavy(), Vector2(22, 72), sub, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 14, UIStyle.STAMINA)
	var y := 102.0
	ci.draw_multiline_string(UIStyle.body_bold(), Vector2(22, y), card.text(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 44, 17, 4, UIStyle.CREAM)
	y += UIStyle.text_height(card.text(), UIStyle.body_bold(), 17, r.size.x - 44) + 14.0
	ci.draw_line(Vector2(22, y - 6), Vector2(r.size.x - 22, y - 6), Color(UIStyle.SANDSTONE, 0.4), 1.0)
	for l in _lines:
		var line := String(l)
		if line == "":
			continue
		var cut := line.find(":")
		var head := line.substr(0, cut + 1)
		var body := line.substr(cut + 1).strip_edges()
		ci.draw_string(UIStyle.body_heavy(), Vector2(22, y + 10), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.UPGRADE_LIGHT if head.begins_with("UPGRADED") or head.begins_with("BEFORE THE") else UIStyle.GOLD)
		ci.draw_multiline_string(UIStyle.body_font(), Vector2(22, y + 28), body, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 44, 14, 3, UIStyle.CREAM_DIM)
		y += 24.0 + UIStyle.text_height(body, UIStyle.body_font(), 14, r.size.x - 44) + 6.0
	if card.flavour != "":
		ci.draw_multiline_string(UIStyle.hand_font(), Vector2(22, r.size.y - 44), card.flavour, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 44, 19, 2, UIStyle.SANDSTONE_LIGHT)
	ci.draw_string(UIStyle.body_font(), Vector2(22, r.size.y - 12), "Click, right-click or any key to close", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UIStyle.CREAM_DIM, 0.7))


func _input(e: InputEvent) -> void:
	if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventJoypadButton and e.pressed):
		get_viewport().set_input_as_handled()
		close()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if _current == self:
		_current = null
	if not is_inside_tree():
		queue_free()
		return
	set_process_input(false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "color:a", 0.0, 0.12)
	tw.tween_property(_view, "scale", Vector2.ONE * 1.2, 0.12)
	tw.tween_property(_view, "modulate:a", 0.0, 0.12)
	tw.tween_property(_panel, "modulate:a", 0.0, 0.1)
	tw.chain().tween_callback(queue_free)
