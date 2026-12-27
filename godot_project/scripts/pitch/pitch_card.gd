class_name PitchCard
extends RefCounted
## One card of the v0.3 climb (see documentation/V0_3_PITCH.md). Built from
## a row of PitchCardLibrary. A card in a deck is an id plus whether it is
## the upgraded "+" version; that is all a save needs.
##
## Kinds: MOVE gains metres, SKILL does something else, POWER lasts the
## rest of the pitch, STATUS is dead weight the mountain puts in your deck.

enum Kind { MOVE, SKILL, POWER, STATUS }

## Number fields an upgrade raises by default (about 40%, at least +1).
const UPGRADE_FIELDS: Array[StringName] = [&"m", &"brace", &"pace", &"heal", &"draw", &"hits_m", &"m_per_move", &"brace_per_turn", &"pace_per_turn", &"per_move_bonus"]

var id: StringName
var title: String = ""
var kind: Kind = Kind.MOVE
var cost: int = 1
var build: StringName = &"any"   # any, start, grip, hum, haul, edge, status
var rarity: StringName = &"common"  # basic, common, uncommon, rare, status
var tag: StringName = &""        # crimp, jug, dyno (terrain bands favour one)
var upgraded: bool = false
var text_template: String = ""
var flavour: String = ""
## Effect numbers and flags (see PitchRunner for what each does).
var fx: Dictionary = {}


static func from_row(row: Dictionary, plus: bool = false) -> PitchCard:
	var c := PitchCard.new()
	c.id = row.id
	c.title = row.title
	c.kind = row.kind
	c.cost = int(row.get("cost", 1))
	c.build = row.get("build", &"any")
	c.rarity = row.get("rarity", &"common")
	c.tag = row.get("tag", &"")
	c.text_template = row.get("text", "")
	c.flavour = row.get("flavour", "")
	c.fx = (row.get("fx", {}) as Dictionary).duplicate()
	if plus:
		c.upgraded = true
		var up: Dictionary = row.get("up", {})
		if up.is_empty():
			for f in UPGRADE_FIELDS:
				if c.fx.has(f):
					var v: float = float(c.fx[f])
					if v == floorf(v):
						c.fx[f] = int(v + maxf(1.0, ceilf(absf(v) * 0.4)))
					else:
						c.fx[f] = snappedf(v * 1.4, 0.05)
		else:
			for k in up:
				if k == "cost":
					c.cost = int(up[k])
				else:
					c.fx[k] = up[k]
	return c


func display_title() -> String:
	return title + ("+" if upgraded else "")


## This card's upgraded version, or null when it already is one or has none.
func upgrade() -> PitchCard:
	if upgraded or kind == Kind.STATUS:
		return null
	return PitchCardLibrary.make(id, true)


## The card before its upgrade (itself when it isn't upgraded).
func base() -> PitchCard:
	return PitchCardLibrary.make(id, false) if upgraded else self


## The words of the rules text as [word, true if the upgrade changed it].
func text_words() -> Array:
	var mine := text().split(" ", false)
	var was := base().text().split(" ", false)
	var out: Array = []
	for i in mine.size():
		out.append([mine[i], i >= was.size() or mine[i] != was[i]])
	return out


## What the upgrade does to [param c], in one line: the rules text as it
## becomes, and the cost when that changes.
static func upgrade_line(plus: PitchCard) -> String:
	var s := plus.text()
	if plus.cost != plus.base().cost:
		s = "Costs %d instead of %d. %s" % [plus.cost, plus.base().cost, s]
	return s


func is_playable_kind() -> bool:
	return kind != Kind.STATUS


func key() -> String:
	return String(id) + ("+" if upgraded else "")


## The rules text with this card's numbers filled in.
func text() -> String:
	var s := text_template
	for k in fx:
		var v = fx[k]
		var shown := str(v)
		if typeof(v) == TYPE_FLOAT:
			shown = str(int(v)) if v == floorf(v) else str(snappedf(v, 0.01))
		s = s.replace("{%s}" % k, shown)
	return s


func tag_name() -> String:
	match tag:
		&"crimp": return "Crimp"
		&"jug": return "Jug"
		&"dyno": return "Dyno"
	return ""


func kind_name() -> String:
	match kind:
		Kind.MOVE: return "Move"
		Kind.SKILL: return "Skill"
		Kind.POWER: return "Power"
	return "Status"


func build_name() -> String:
	match build:
		&"grip": return "Iron Grip"
		&"hum": return "The Hum"
		&"haul": return "Long Haul"
		&"edge": return "On the Edge"
	return ""
