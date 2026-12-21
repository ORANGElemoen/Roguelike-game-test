class_name PlayerDeck
extends RefCounted
## The player's cards for a run: every card they own, and the loadout they
## take into the next section.
##
## RULES (decisions 22 to 27, 31 and 32; numbers are placeholders)
## - Owned: every card the player has. A second copy of a card (a duplicate
##   from a reward or trader) is either merged into the card's "+" version
##   or kept as its own card with its own id (CardUpgrades; gain_card()).
## - Build: the passive row, resolved strictly left to right. Up to
##   MAX_TECHNIQUES techniques plus equipment, at most one item per
##   equipment slot (Hands, Feet, Pack). Equipment sits in the same row so it
##   takes part in combos like any card.
## - Climbing deck ([member actives]): up to MAX_ACTIVES active cards. Each
##   section draws a hand of HAND_SIZE from it (draw_hand). A drawn card can
##   be played once that section, up to DecisionWindow.MAX_PLAYS per decision
##   window (the encounter enforces that part).
## Orange's playtest (21 Dec 2026): you should play more cards than sit in
## the passive row, so the row shrank from 8 techniques to 3 and the active
## side grew from 3 cards to a deck of 10 with a hand of 6.
## - Bench: owned cards that aren't in the build or the climbing deck.
## - New cards go straight into the loadout when there's room; otherwise
##   they wait on the bench.
## - The deck only changes between encounters; the UI enforces that.
##
## Relics (no limit, decision 27) aren't built yet. When they are, they get
## their own list here.

signal changed

## PROPOSALS (21 Dec 2026), tune here.
const MAX_TECHNIQUES := 3
## Active cards in the climbing deck.
const MAX_ACTIVES := 10
## Active cards drawn into the hand at the start of each section.
const HAND_SIZE := 6
const SLOTS: Array[int] = [
	CardDefinition.EquipmentSlot.HANDS,
	CardDefinition.EquipmentSlot.FEET,
	CardDefinition.EquipmentSlot.PACK,
]

## Where a card sits.
enum Place {
	NOT_OWNED = 0,
	BUILD = 1,
	HAND = 2,  ## in the climbing deck (active cards)
	BENCH = 3,
}

var owned: Array[CardDefinition] = []
## The passive row, left to right: techniques and equipment.
var build: Array[CardDefinition] = []
## The climbing deck: active cards a section's hand is drawn from.
var actives: Array[CardDefinition] = []
## Run currency for camps and shops (decision 16). Kept here until a
## run-level state exists.
var supplies: int = 0


static func from_preset(preset: DeckPreset) -> PlayerDeck:
	var deck := PlayerDeck.new()
	if preset == null:
		return deck
	for card in preset.build:
		deck.add_card(card)
	for card in preset.actives:
		deck.add_card(card)
	deck.supplies = preset.supplies
	return deck


# ---- Queries ------------------------------------------------------------------

func owns(card: CardDefinition) -> bool:
	return card != null and index_of_owned(card.id) >= 0


func index_of_owned(id: StringName) -> int:
	for i in owned.size():
		if owned[i].id == id:
			return i
	return -1


func place_of(card: CardDefinition) -> Place:
	if card == null or not owns(card):
		return Place.NOT_OWNED
	if build.has(card):
		return Place.BUILD
	if actives.has(card):
		return Place.HAND
	return Place.BENCH


## Owned cards that aren't in the loadout, in the order they were gained.
func bench() -> Array[CardDefinition]:
	var out: Array[CardDefinition] = []
	for card in owned:
		if not build.has(card) and not actives.has(card):
			out.append(card)
	return out


func technique_count() -> int:
	var n := 0
	for card in build:
		if not card.is_equipment():
			n += 1
	return n


## The equipment in [param slot], or null.
func equipped(slot: int) -> CardDefinition:
	for card in build:
		if card.is_equipment() and card.equipment_slot == slot:
			return card
	return null


func equipment_count() -> int:
	var n := 0
	for card in build:
		if card.is_equipment():
			n += 1
	return n


## The ordered passive row to hand to CardManager / the encounter.
func build_cards() -> Array[CardDefinition]:
	return build.duplicate()


## The whole climbing deck (every active card you're taking).
func active_cards() -> Array[CardDefinition]:
	return actives.duplicate()


## The hand for one section: HAND_SIZE cards drawn from the climbing deck,
## seeded so the same section always deals the same hand (previews stay
## exact and a replay deals the same cards). Kept in deck order, so the
## keys follow the order you set in the deck editor.
func draw_hand(seed: int) -> Array[CardDefinition]:
	if actives.size() <= HAND_SIZE:
		return actives.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pool := actives.duplicate()
	var picked: Array[CardDefinition] = []
	while picked.size() < HAND_SIZE:
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	var out: Array[CardDefinition] = []
	for card in actives:
		if picked.has(card):
			out.append(card)
	return out


## Why [param card] can't go into the loadout right now, or "" if it can.
## Equipment into a taken slot is allowed: it swaps (see take()).
func why_cannot_take(card: CardDefinition) -> String:
	if card == null:
		return "No card."
	if not owns(card):
		return "You don't own %s." % card.display_name
	var place := place_of(card)
	if place == Place.BUILD or place == Place.HAND:
		return "%s is already in your loadout." % card.display_name
	if card.category == CardDefinition.Category.RELIC:
		return "Relics aren't in the game yet."
	if card.is_active():
		if actives.size() >= MAX_ACTIVES:
			return "Your climbing deck is full (%d active cards). Bench one first." % MAX_ACTIVES
		return ""
	if card.is_equipment():
		if card.equipment_slot == CardDefinition.EquipmentSlot.NONE:
			return "%s has no equipment slot set." % card.display_name
		return ""
	if technique_count() >= MAX_TECHNIQUES:
		return "Your build is full (%d techniques). Bench one first." % MAX_TECHNIQUES
	return ""


## What take() would do with [param card], in words (for the UI).
func take_preview(card: CardDefinition) -> String:
	var why := why_cannot_take(card)
	if why != "":
		return why
	if card.is_active():
		return "Joins your climbing deck (%d of %d)." % [actives.size() + 1, MAX_ACTIVES]
	if card.is_equipment():
		var current := equipped(card.equipment_slot)
		if current != null:
			return "Replaces %s in your %s slot; it goes to the bench." % [current.display_name, card.slot_name()]
		return "Fills your empty %s slot." % card.slot_name()
	return "Joins your build at the right end (technique %d of %d)." % [technique_count() + 1, MAX_TECHNIQUES]


## Where add_card() would put a card the player doesn't own yet, in words
## (shown under each reward). For a card you already have, what taking it
## again offers.
func add_preview(card: CardDefinition) -> String:
	if card == null:
		return ""
	if owns_family(card):
		var target := merge_target(card)
		if target != null:
			return "You have %s: merge into %s, or keep both." % [target.display_name, CardUpgrades.upgraded(target).display_name]
		return "You have %s: this adds a second copy." % family_of(card)[0].display_name
	if card.is_active():
		if actives.size() < MAX_ACTIVES:
			return "Joins your climbing deck (%d of %d)." % [actives.size() + 1, MAX_ACTIVES]
		return "Your climbing deck is full: goes to the bench."
	if card.is_equipment():
		var current := equipped(card.equipment_slot)
		if current == null:
			return "Fills your empty %s slot." % card.slot_name()
		return "%s slot has %s: goes to the bench." % [card.slot_name(), current.display_name]
	if technique_count() < MAX_TECHNIQUES:
		return "Joins your build (technique %d of %d)." % [technique_count() + 1, MAX_TECHNIQUES]
	return "Your build is full: goes to the bench."


# ---- Duplicates and upgrades ----------------------------------------------------

## Owned cards of the same family as [param card] (copies and the "+"
## version included), in the order they were gained.
func family_of(card: CardDefinition) -> Array[CardDefinition]:
	var out: Array[CardDefinition] = []
	if card == null:
		return out
	var f := card.family_id()
	for c in owned:
		if c.family_id() == f:
			out.append(c)
	return out


func owns_family(card: CardDefinition) -> bool:
	return not family_of(card).is_empty()


## The owned card a duplicate of [param card] would merge with: one of its
## family that isn't upgraded yet (the one in the loadout first). Null when
## there's none, or [param card] is itself a "+" card.
func merge_target(card: CardDefinition) -> CardDefinition:
	if card == null or card.is_plus:
		return null
	var best: CardDefinition = null
	for c in family_of(card):
		if c.is_plus:
			continue
		if best == null or (place_of(best) == Place.BENCH and place_of(c) != Place.BENCH):
			best = c
	return best


func can_merge(card: CardDefinition) -> bool:
	return merge_target(card) != null


## Gains [param card] from a reward or trader. A card you don't have yet goes
## in like add_card(). For one you already have: [param merge] upgrades your
## copy to its "+" version in place (same slot, same order); otherwise (or
## when there's nothing to merge with) you keep both, the new one as a copy.
## Returns the card now in the deck.
func gain_card(card: CardDefinition, merge: bool = false) -> CardDefinition:
	if card == null:
		return null
	if not owns_family(card):
		add_card(card)
		return card
	if merge and can_merge(card):
		return upgrade_card(merge_target(card))
	var copy := card
	if owns(card):
		var n := 2
		while index_of_owned(StringName("%s%s%d" % [card.id, CardUpgrades.COPY_MARK, n])) >= 0:
			n += 1
		copy = CardUpgrades.copy_of(card, n)
	add_card(copy)
	return copy


## Swaps the owned [param card] for its "+" version where it sits (build,
## climbing deck or bench). Returns the "+" card, or null.
func upgrade_card(card: CardDefinition) -> CardDefinition:
	if card == null or card.is_plus or not owns(card):
		return null
	var up := CardUpgrades.upgraded(card)
	if owns(up):
		var n := 2
		while index_of_owned(StringName("%s%s%d" % [up.id, CardUpgrades.COPY_MARK, n])) >= 0:
			n += 1
		up = CardUpgrades.copy_of(up, n)
	owned[owned.find(card)] = up
	var at := build.find(card)
	if at >= 0:
		build[at] = up
	at = actives.find(card)
	if at >= 0:
		actives[at] = up
	changed.emit()
	return up


# ---- Changes ------------------------------------------------------------------

## Adds a new card to the deck. It goes into the loadout if there's room
## (equipment only into an empty slot), otherwise onto the bench.
## Returns where it went. Owning it already is a no-op (NOT_OWNED returned
## for a null card).
func add_card(card: CardDefinition) -> Place:
	if card == null:
		return Place.NOT_OWNED
	if owns(card):
		return place_of(card)
	owned.append(card)
	if card.is_equipment() and equipped(card.equipment_slot) != null:
		changed.emit()
		return Place.BENCH
	if why_cannot_take(card) == "":
		_take(card, -1)
	changed.emit()
	return place_of(card)


## Moves a benched card into the loadout. Techniques and equipment go to
## [param index] in the build (-1 = right end); equipment swaps out what's
## in its slot, taking that item's place in the order. Actives go into the
## climbing deck. Returns "" or the reason it can't.
func take(card: CardDefinition, index: int = -1) -> String:
	var why := why_cannot_take(card)
	if why != "":
		return why
	_take(card, index)
	changed.emit()
	return ""


func _take(card: CardDefinition, index: int) -> void:
	if card.is_active():
		actives.insert(clampi(index, 0, actives.size()) if index >= 0 else actives.size(), card)
		return
	if card.is_equipment():
		var current := equipped(card.equipment_slot)
		if current != null:
			var at := build.find(current)
			build[at] = card
			return
	build.insert(clampi(index, 0, build.size()) if index >= 0 else build.size(), card)


## Takes a card out of the loadout onto the bench.
func bench_card(card: CardDefinition) -> bool:
	if build.has(card):
		build.erase(card)
	elif actives.has(card):
		actives.erase(card)
	else:
		return false
	changed.emit()
	return true


## Removes a card from the deck entirely (camps, later).
func remove_card(card: CardDefinition) -> bool:
	if not owns(card):
		return false
	build.erase(card)
	actives.erase(card)
	owned.remove_at(index_of_owned(card.id))
	changed.emit()
	return true


func move_in_build(from: int, to: int) -> void:
	_move(build, from, to)


func move_in_hand(from: int, to: int) -> void:
	_move(actives, from, to)


func _move(list: Array[CardDefinition], from: int, to: int) -> void:
	if from < 0 or from >= list.size() or to < 0 or to >= list.size() or from == to:
		return
	var card := list[from]
	list.remove_at(from)
	list.insert(to, card)
	changed.emit()


func add_supplies(amount: int) -> void:
	supplies = maxi(supplies + amount, 0)
	changed.emit()


## Problems with the loadout, empty when it's valid.
func validate() -> PackedStringArray:
	var problems: PackedStringArray = []
	if technique_count() > MAX_TECHNIQUES:
		problems.append("More than %d techniques in the build." % MAX_TECHNIQUES)
	if actives.size() > MAX_ACTIVES:
		problems.append("More than %d active cards in the climbing deck." % MAX_ACTIVES)
	for slot in SLOTS:
		var n := 0
		for card in build:
			if card.is_equipment() and card.equipment_slot == slot:
				n += 1
		if n > 1:
			problems.append("More than one item in the %s slot." % CardDefinition.equipment_slot_name(slot))
	for card in build:
		if card.is_active():
			problems.append("%s is an active card in the build." % card.display_name)
		if not owns(card):
			problems.append("%s is in the build but not owned." % card.display_name)
	for card in actives:
		if not card.is_active():
			problems.append("%s is in the climbing deck but isn't an active card." % card.display_name)
		if not owns(card):
			problems.append("%s is in the climbing deck but not owned." % card.display_name)
	return problems


## Card ids only, for saving a run later.
func to_dict() -> Dictionary:
	return {
		"owned": owned.map(func(c: CardDefinition) -> String: return String(c.id)),
		"build": build.map(func(c: CardDefinition) -> String: return String(c.id)),
		"actives": actives.map(func(c: CardDefinition) -> String: return String(c.id)),
		"supplies": supplies,
	}


static func from_dict(data: Dictionary, pool: CardPool) -> PlayerDeck:
	var deck := PlayerDeck.new()
	for id in data.get("owned", []):
		var card := pool.get_card(StringName(id))
		if card != null and not deck.owns(card):
			deck.owned.append(card)
	for id in data.get("build", []):
		var card := pool.get_card(StringName(id))
		if card != null and deck.owns(card) and not deck.build.has(card):
			deck.build.append(card)
	for id in data.get("actives", data.get("hand", [])):
		var card := pool.get_card(StringName(id))
		if card != null and deck.owns(card) and not deck.actives.has(card):
			deck.actives.append(card)
	deck.supplies = int(data.get("supplies", 0))
	return deck


## A copy that shares the card resources but not the lists.
func copy() -> PlayerDeck:
	var d := PlayerDeck.new()
	d.owned = owned.duplicate()
	d.build = build.duplicate()
	d.actives = actives.duplicate()
	d.supplies = supplies
	return d
