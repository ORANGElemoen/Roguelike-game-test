class_name CardUpgrades
extends RefCounted
## Upgraded "+" cards and second copies (Orange's idea, 21 Dec 2026; see
## "Card upgrades" in DESIGN_DECISIONS.md).
##
## Rewards and traders can offer a card you already have. Taking it, you
## either merge the two into the card's "+" version, or keep both as
## separate cards. Each card upgrades once.
##
## Both kinds are made here in code from the original card, so no extra
## .tres files are needed and every new card gets a "+" version for free:
## - "+" card: id "<id>_plus", name "<Name>+". Every number in its effects
##   is stronger (see stronger_int / stronger_factor), and the description
##   is rewritten to match. A card with nothing to scale (the hazard wards)
##   costs about a third less instead.
## - Copy: id "<id>@2", "<id>@3"... with the same name and rules, so the deck
##   (which keys cards by id) can hold several.
## CardPool.get_card() finds both by id, so saved runs load them.
##
## PROPOSALS (21 Dec 2026), tune here:
## - Flat amounts x1.5 (from 20 up, rounded to 5): +10 -> +15, +8 -> +12,
##   +20 -> +30, +15 -> +25.
## - Multipliers grow by half their bonus: x2 -> x2.5, x1.5 -> x1.75;
##   +0.5 score multiplier -> +0.75.
## - Hazard ward cards: cost x2/3 instead (Brace 12 -> 8 Stamina).

const PLUS_SUFFIX := "_plus"
const COPY_MARK := "@"
const STRONGER := 1.5
const CHEAPER := 2.0 / 3.0
## A copier's "+" text (Mirror Move+): it copies the "+" version instead.
const COPIER_PLUS_TEXT := "Copies the card to its left, as its upgraded + version."

## Upgraded cards by the original's instance id, copies by "<instance>@n",
## so the same card always gives back the same object.
static var _plus: Dictionary = {}
static var _copies: Dictionary = {}


## The id of the original card behind [param id] ("dyno@2" and "dyno_plus"
## both give "dyno").
static func family_id(id: StringName) -> StringName:
	var s := String(id)
	var at := s.find(COPY_MARK)
	if at >= 0:
		s = s.substr(0, at)
	if s.ends_with(PLUS_SUFFIX):
		s = s.trim_suffix(PLUS_SUFFIX)
	return StringName(s)


## The card from the pool that [param card] was made from (itself for an
## original).
static func original(card: CardDefinition) -> CardDefinition:
	while card != null and card.base_card != null:
		card = card.base_card
	return card


## The "+" version of [param card] (a "+" card gives itself back).
static func upgraded(card: CardDefinition) -> CardDefinition:
	if card == null or card.is_plus:
		return card
	card = original(card)
	var key := card.get_instance_id()
	if _plus.has(key):
		return _plus[key]
	var up: CardDefinition = card.duplicate()
	up.id = StringName(String(card.id) + PLUS_SUFFIX)
	up.display_name = card.display_name + "+"
	up.is_plus = true
	up.base_card = card
	var changes: Array = []
	var triggers: Array[CardTrigger] = []
	for t in card.triggers:
		var t2: CardTrigger = t.duplicate()
		var effects: Array[CardEffect] = []
		for e in t.effects:
			effects.append(_stronger(e, changes))
		t2.effects = effects
		triggers.append(t2)
	up.triggers = triggers
	var plays: Array[CardEffect] = []
	for e in card.play_effects:
		plays.append(_stronger(e, changes))
	up.play_effects = plays
	if changes.is_empty():
		up.cost_momentum = roundi(card.cost_momentum * CHEAPER)
		up.cost_stamina = roundi(card.cost_stamina * CHEAPER)
		up.cost_grip = roundi(card.cost_grip * CHEAPER)
	var misses := []
	up.description = rewrite_description(card.description, changes, misses)
	if card.copies_left:
		up.description = COPIER_PLUS_TEXT
	up.set_meta(&"description_misses", misses.size())
	_plus[key] = up
	return up


## Copy number [param n] (2 and up) of [param card]: same rules, its own id.
static func copy_of(card: CardDefinition, n: int) -> CardDefinition:
	if card == null or n < 2:
		return card
	var key := "%d@%d" % [card.get_instance_id(), n]
	if _copies.has(key):
		return _copies[key]
	var c: CardDefinition = card.duplicate()
	c.id = StringName("%s%s%d" % [card.id, COPY_MARK, n])
	c.is_plus = card.is_plus
	c.base_card = card
	_copies[key] = c
	return c


## Finds a "+" card or a copy by id ("dyno_plus", "dyno@2",
## "dyno_plus@3"); null when the original isn't in [param pool].
static func resolve(id: StringName, pool: CardPool) -> CardDefinition:
	var s := String(id)
	var at := s.rfind(COPY_MARK)
	if at > 0:
		var source := pool.get_card(StringName(s.substr(0, at)))
		var n := s.substr(at + 1).to_int()
		return copy_of(source, n) if source != null and n >= 2 else null
	if s.ends_with(PLUS_SUFFIX) and s.length() > PLUS_SUFFIX.length():
		var base := pool.get_card(StringName(s.trim_suffix(PLUS_SUFFIX)))
		return upgraded(base) if base != null else null
	return null


## A flat amount made stronger: x1.5, rounded to 5 from 20 up.
static func stronger_int(n: int) -> int:
	if n <= 0:
		return n
	var v := n * STRONGER
	if v >= 20.0:
		return int(floor(v / 5.0 + 0.5)) * 5
	return int(floor(v + 0.5))


## A multiplier made stronger: its bonus over x1 grows by half.
static func stronger_factor(f: float) -> float:
	if f <= 1.0:
		return f
	return snappedf(1.0 + (f - 1.0) * STRONGER, 0.01)


## A copy of [param effect] with its number made stronger; the change goes
## into [param changes] as [old, new].
static func _stronger(effect: CardEffect, changes: Array) -> CardEffect:
	var e: CardEffect = effect.duplicate()
	for prop in ["amount", "factor", "points_factor"]:
		if not prop in e:
			continue
		var old: Variant = e.get(prop)
		var new: Variant = old
		if typeof(old) == TYPE_INT:
			new = stronger_int(old)
		elif prop == "amount":
			new = snappedf(float(old) * STRONGER, 0.01)  # added score multiplier
		else:
			new = stronger_factor(float(old))
		if new != old:
			e.set(prop, new)
			changes.append([old, new])
	return e


## [param text] with each old number in [param changes] swapped for its new
## one, in order. Numbers written with + or x in front are matched first
## ("Grip below 40: x2" changes the x2). Changes that weren't found go into
## [param misses].
static func rewrite_description(text: String, changes: Array, misses: Array = []) -> String:
	var re := RegEx.create_from_string("(?<![\\w.])([+x×]?)(\\d+(?:\\.\\d+)?)")
	var found := re.search_all(text)
	var used := {}
	var swaps := []  # [start, end, new text]
	for ch in changes:
		var pick := -1
		for pass_ in 2:
			for i in found.size():
				if used.has(i):
					continue
				var m: RegExMatch = found[i]
				if pass_ == 0 and m.get_string(1) == "":
					continue
				if absf(float(m.get_string(2)) - float(ch[0])) < 0.0001:
					pick = i
					break
			if pick >= 0:
				break
		if pick < 0:
			misses.append(ch)
			continue
		used[pick] = true
		var mm: RegExMatch = found[pick]
		swaps.append([mm.get_start(2), mm.get_end(2), _number_text(ch[1])])
	swaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for sw in swaps:
		text = text.substr(0, sw[0]) + sw[2] + text.substr(sw[1])
	return text


static func _number_text(v: Variant) -> String:
	if typeof(v) == TYPE_INT:
		return str(v)
	var s := "%.2f" % float(v)
	s = s.rstrip("0").rstrip(".")
	return s
