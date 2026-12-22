class_name MapEventVisit
extends RefCounted
## One map event as the climber meets it: the event, the cards its choices
## would give or take (picked up front, so the screen can name them before
## you choose), and, once chosen, what happened.
##
## Everything comes from the expedition's seed and the route point, so the
## same mountain always offers the same cards and rolls the same gambles.
## Grip never drops below 1 at an event: it can hurt, but you can't fall.
##
##   var visit := expedition.event_visit(node, pool)
##   visit.why_not(0, expedition)   # "" when the choice can be taken
##   var out := visit.choose(0, expedition)   # {success, text, changes}

var event: MapEventDefinition
var node_id: int = -1
var seed: int = 0
## Per choice: the card its outcome gains (null if none), and its fail outcome's.
var gains: Array = []
var fail_gains: Array = []
## The loadout card an upgrade outcome would upgrade (null if none).
var upgrade_target: CardDefinition = null
## The climbing-deck card a trade gives away (null if none).
var lose_target: CardDefinition = null
## The choice taken (-1 = none yet), whether its gamble came off, and what
## it did, in words.
var chosen: int = -1
var success: bool = true
var result_text: String = ""
var changes: PackedStringArray = []


static func make(e: ExpeditionState, node: MapNode, pool: CardPool) -> MapEventVisit:
	var v := MapEventVisit.new()
	v.event = MapEventLibrary.get_event(node.event_id)
	v.node_id = node.id
	v.seed = absi(hash([e.seed, node.id, "event"]))
	if v.event == null:
		return v
	var rng := RandomNumberGenerator.new()
	rng.seed = v.seed
	var taken: Array[CardDefinition] = []
	for c in v.event.choices:
		v.gains.append(_pick_card(c.outcome, e.deck, pool, rng, taken))
		v.fail_gains.append(_pick_card(c.fail_outcome, e.deck, pool, rng, taken))
	v.upgrade_target = _pick_upgrade(e.deck, rng)
	if e.deck != null and e.deck.actives.size() >= 2:
		v.lose_target = e.deck.actives[rng.randi_range(0, e.deck.actives.size() - 1)]
	return v


func choice_count() -> int:
	return event.choices.size() if event != null else 0


func is_done() -> bool:
	return chosen >= 0


## Why choice [param i] can't be taken now, or "" if it can.
func why_not(i: int, e: ExpeditionState) -> String:
	if event == null or i < 0 or i >= event.choices.size():
		return "No such choice."
	var c: MapEventChoice = event.choices[i]
	if c.needs_supplies > 0 and e.deck.supplies < c.needs_supplies:
		return "You need %d Supplies (you have %d)." % [c.needs_supplies, e.deck.supplies]
	for o in [c.outcome, c.fail_outcome]:
		if o == null:
			continue
		if o.upgrade_card and upgrade_target == null:
			return "Nothing in your loadout to upgrade."
		if o.lose_card and lose_target == null:
			return "You have no card to trade."
	return ""


## What choice [param i] does, in short lines ("+10 Grip", "Gain Brace").
## A gamble's lines are its success; fail_lines() gives the other side.
func lines(i: int) -> PackedStringArray:
	var c: MapEventChoice = event.choices[i]
	return describe(c.outcome, gains[i])


func fail_lines(i: int) -> PackedStringArray:
	var c: MapEventChoice = event.choices[i]
	return describe(c.fail_outcome, fail_gains[i]) if c.is_gamble() else PackedStringArray()


func describe(o: MapEventOutcome, gain: CardDefinition) -> PackedStringArray:
	var out: PackedStringArray = []
	if o == null or o.is_empty():
		out.append("Nothing changes")
		return out
	if o.lose_card and lose_target != null:
		out.append("Give away %s" % lose_target.display_name)
	if gain != null:
		out.append("Gain %s (%s)" % [gain.display_name, gain.rarity_name().to_lower()])
	if o.upgrade_card and upgrade_target != null:
		out.append("Upgrade %s to %s" % [upgrade_target.display_name, CardUpgrades.upgraded(upgrade_target).display_name])
	if o.max_grip != 0:
		out.append("%s max Grip" % UIStyle.signed(o.max_grip))
	if o.grip != 0:
		out.append("%s Grip" % UIStyle.signed(o.grip))
	if o.stamina != 0:
		out.append("%s Stamina" % UIStyle.signed(o.stamina))
	if o.supplies != 0:
		out.append("%s Supplies" % UIStyle.signed(o.supplies))
	if o.score != 0:
		out.append("%s points" % UIStyle.signed(o.score))
	return out


## Takes choice [param i]: rolls its gamble, applies the outcome to
## [param e] and returns {"success": bool, "text": String, "changes":
## PackedStringArray}. Returns {} if the choice can't be taken or one was
## already made.
func choose(i: int, e: ExpeditionState) -> Dictionary:
	if is_done() or why_not(i, e) != "":
		return {}
	var c: MapEventChoice = event.choices[i]
	success = true
	if c.is_gamble():
		var roll := RandomNumberGenerator.new()
		roll.seed = absi(hash([seed, "roll", i]))
		success = roll.randf() < c.chance
	var o: MapEventOutcome = c.outcome if success else c.fail_outcome
	var gain: CardDefinition = gains[i] if success else fail_gains[i]
	var upgraded := upgrade_target
	changes = apply(o, gain, e)
	chosen = i
	result_text = _fill(c.result_text if success else c.fail_text, gain, upgraded)
	return {"success": success, "text": result_text, "changes": changes}


## Applies [param o] to the expedition. Returns what actually changed.
func apply(o: MapEventOutcome, gain: CardDefinition, e: ExpeditionState) -> PackedStringArray:
	var out: PackedStringArray = []
	if o == null:
		return out
	if o.max_grip != 0:
		var before := e.max_grip
		e.max_grip = maxi(e.max_grip + o.max_grip, 20)
		if e.max_grip != before:
			out.append("%s max Grip (now %d)" % [UIStyle.signed(e.max_grip - before), e.max_grip])
	var g := e.grip
	e.grip = clampi(e.grip + o.grip, 1, e.max_grip)
	if e.grip != g:
		out.append("%s Grip" % UIStyle.signed(e.grip - g))
	var s := e.stamina
	e.stamina = clampi(e.stamina + o.stamina, 0, e.max_stamina)
	if e.stamina != s:
		out.append("%s Stamina" % UIStyle.signed(e.stamina - s))
	if o.supplies != 0 and e.deck != null:
		var before_sup := e.deck.supplies
		e.deck.add_supplies(o.supplies)
		out.append("%s Supplies" % UIStyle.signed(e.deck.supplies - before_sup))
	if o.score != 0:
		e.score += o.score
		out.append("%s points" % UIStyle.signed(o.score))
	if o.lose_card and lose_target != null and e.deck.remove_card(lose_target):
		out.append("Gave away %s" % lose_target.display_name)
	if gain != null and e.deck != null:
		var merging := e.deck.can_merge(gain)
		var now := e.deck.gain_card(gain, true)
		out.append(("%s upgraded to %s" % [gain.display_name, now.display_name]) if merging else ("Gained %s" % now.display_name))
	if o.upgrade_card and upgrade_target != null and e.deck != null:
		var up := e.deck.upgrade_card(upgrade_target)
		if up != null:
			out.append("%s is now %s" % [upgrade_target.display_name, up.display_name])
	e.changed.emit()
	return out


func _fill(text: String, gain: CardDefinition, upgraded: CardDefinition) -> String:
	var t := text
	t = t.replace("{gain}", gain.display_name if gain != null else "a card")
	t = t.replace("{lose}", lose_target.display_name if lose_target != null else "a card")
	t = t.replace("{upgrade}", upgraded.display_name if upgraded != null else "Your card")
	t = t.replace("{upgraded}", CardUpgrades.upgraded(upgraded).display_name if upgraded != null else "its + version")
	return t


## A card for [param o]'s gain: its rarity and kind, one you don't have yet
## where possible, never one already picked for another choice.
static func _pick_card(o: MapEventOutcome, deck: PlayerDeck, pool: CardPool, rng: RandomNumberGenerator, taken: Array[CardDefinition]) -> CardDefinition:
	if o == null or o.gain_card_rarity < 0 or pool == null:
		return null
	var fits := func(c: CardDefinition, rarity_matters: bool, new_only: bool) -> bool:
		if c.category == CardDefinition.Category.RELIC or c.is_plus or taken.has(c):
			return false
		if rarity_matters and c.rarity != o.gain_card_rarity:
			return false
		if new_only and deck != null and deck.owns_family(c):
			return false
		match o.gain_card_kind:
			MapEventOutcome.CardKind.ACTIVE:
				return c.is_active()
			MapEventOutcome.CardKind.TECHNIQUE:
				return c.is_technique()
			MapEventOutcome.CardKind.EQUIPMENT:
				return c.is_equipment()
		return true
	for pass_ in [[true, true], [true, false], [false, true], [false, false]]:
		var options: Array[CardDefinition] = []
		for c in pool.cards:
			if fits.call(c, pass_[0], pass_[1]):
				options.append(c)
		if not options.is_empty():
			var pick := options[rng.randi_range(0, options.size() - 1)]
			taken.append(pick)
			return pick
	return null


## A loadout card to upgrade: a technique first, then equipment, then an
## active card; never one that's already "+".
static func _pick_upgrade(deck: PlayerDeck, rng: RandomNumberGenerator) -> CardDefinition:
	if deck == null:
		return null
	var groups := [[], [], []]
	for c in deck.build:
		if not c.is_plus:
			groups[1 if c.is_equipment() else 0].append(c)
	for c in deck.actives:
		if not c.is_plus:
			groups[2].append(c)
	for g in groups:
		if not g.is_empty():
			return g[rng.randi_range(0, g.size() - 1)]
	return null
