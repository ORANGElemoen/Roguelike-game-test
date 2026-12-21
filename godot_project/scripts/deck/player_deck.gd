class_name PlayerDeck
extends RefCounted
## The player's cards for a run: every card they own, and the loadout they
## take into the next section.
##
## RULES (decisions 22 to 27, 31 and 32; numbers are placeholders)
## - Owned: every card the player has, one copy of each (no duplicates yet).
## - Build: the passive row, resolved strictly left to right. Up to
##   MAX_TECHNIQUES techniques plus equipment, at most one item per
##   equipment slot (Hands, Feet, Pack). Equipment sits in the same row so it
##   takes part in combos like any card.
## - Hand: up to MAX_ACTIVES active cards taken into a section. Each can be
##   played once per section, one card per decision window (the encounter
##   enforces that part).
## - Bench: owned cards that aren't in the build or the hand.
## - New cards go straight into the loadout when there's room; otherwise
##   they wait on the bench.
## - The deck only changes between encounters; the UI enforces that.
##
## Relics (no limit, decision 27) aren't built yet. When they are, they get
## their own list here.

signal changed

const MAX_TECHNIQUES := 8
const MAX_ACTIVES := 3
const SLOTS: Array[int] = [
	CardDefinition.EquipmentSlot.HANDS,
	CardDefinition.EquipmentSlot.FEET,
	CardDefinition.EquipmentSlot.PACK,
]

## Where a card sits.
enum Place {
	NOT_OWNED = 0,
	BUILD = 1,
	HAND = 2,
	BENCH = 3,
}

var owned: Array[CardDefinition] = []
## The passive row, left to right: techniques and equipment.
var build: Array[CardDefinition] = []
## Active cards taken into the next section, in key order (Q W E).
var hand: Array[CardDefinition] = []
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
	if hand.has(card):
		return Place.HAND
	return Place.BENCH


## Owned cards that aren't in the loadout, in the order they were gained.
func bench() -> Array[CardDefinition]:
	var out: Array[CardDefinition] = []
	for card in owned:
		if not build.has(card) and not hand.has(card):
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


## The active cards to take into the encounter.
func active_cards() -> Array[CardDefinition]:
	return hand.duplicate()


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
		if hand.size() >= MAX_ACTIVES:
			return "Your hand is full (%d active cards). Bench one first." % MAX_ACTIVES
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
		return "Goes into your hand (%d of %d)." % [hand.size() + 1, MAX_ACTIVES]
	if card.is_equipment():
		var current := equipped(card.equipment_slot)
		if current != null:
			return "Replaces %s in your %s slot; it goes to the bench." % [current.display_name, card.slot_name()]
		return "Fills your empty %s slot." % card.slot_name()
	return "Joins your build at the right end (technique %d of %d)." % [technique_count() + 1, MAX_TECHNIQUES]


## Where add_card() would put a card the player doesn't own yet, in words
## (shown under each reward).
func add_preview(card: CardDefinition) -> String:
	if card == null:
		return ""
	if owns(card):
		return "Already in your deck."
	if card.is_active():
		if hand.size() < MAX_ACTIVES:
			return "Goes into your hand (%d of %d)." % [hand.size() + 1, MAX_ACTIVES]
		return "Your hand is full: goes to the bench."
	if card.is_equipment():
		var current := equipped(card.equipment_slot)
		if current == null:
			return "Fills your empty %s slot." % card.slot_name()
		return "%s slot has %s: goes to the bench." % [card.slot_name(), current.display_name]
	if technique_count() < MAX_TECHNIQUES:
		return "Joins your build (technique %d of %d)." % [technique_count() + 1, MAX_TECHNIQUES]
	return "Your build is full: goes to the bench."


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
## hand. Returns "" or the reason it can't.
func take(card: CardDefinition, index: int = -1) -> String:
	var why := why_cannot_take(card)
	if why != "":
		return why
	_take(card, index)
	changed.emit()
	return ""


func _take(card: CardDefinition, index: int) -> void:
	if card.is_active():
		hand.insert(clampi(index, 0, hand.size()) if index >= 0 else hand.size(), card)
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
	elif hand.has(card):
		hand.erase(card)
	else:
		return false
	changed.emit()
	return true


## Removes a card from the deck entirely (camps, later).
func remove_card(card: CardDefinition) -> bool:
	if not owns(card):
		return false
	build.erase(card)
	hand.erase(card)
	owned.remove_at(index_of_owned(card.id))
	changed.emit()
	return true


func move_in_build(from: int, to: int) -> void:
	_move(build, from, to)


func move_in_hand(from: int, to: int) -> void:
	_move(hand, from, to)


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
	if hand.size() > MAX_ACTIVES:
		problems.append("More than %d active cards in the hand." % MAX_ACTIVES)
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
	for card in hand:
		if not card.is_active():
			problems.append("%s is in the hand but isn't an active card." % card.display_name)
		if not owns(card):
			problems.append("%s is in the hand but not owned." % card.display_name)
	return problems


## Card ids only, for saving a run later.
func to_dict() -> Dictionary:
	return {
		"owned": owned.map(func(c: CardDefinition) -> String: return String(c.id)),
		"build": build.map(func(c: CardDefinition) -> String: return String(c.id)),
		"hand": hand.map(func(c: CardDefinition) -> String: return String(c.id)),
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
	for id in data.get("hand", []):
		var card := pool.get_card(StringName(id))
		if card != null and deck.owns(card) and not deck.hand.has(card):
			deck.hand.append(card)
	deck.supplies = int(data.get("supplies", 0))
	return deck


## A copy that shares the card resources but not the lists.
func copy() -> PlayerDeck:
	var d := PlayerDeck.new()
	d.owned = owned.duplicate()
	d.build = build.duplicate()
	d.hand = hand.duplicate()
	d.supplies = supplies
	return d
