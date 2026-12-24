class_name CardManager
extends RefCounted
## Holds the build (an ordered list of cards) and resolves card triggers.
##
## STRICT LEFT-TO-RIGHT RESOLUTION (decided by Orange, 21 Dec 2026)
## - When an event arrives, every card listening for it resolves in build
##   order, left to right. Within one card, triggers run in listed order.
## - Each effect reads and changes live values (pending Momentum, pending
##   points, the score multiplier, Grip, Stamina), so the next card sees what
##   the cards before it did. Moving a card changes the result.
## - An effect can raise a follow-up event (e.g. grip_changed). Follow-ups
##   wait until every card has had its turn on the current event, then
##   resolve in the order they were raised, each with its own left-to-right
##   pass (breadth-first).
## - Safeguards: a chain may go at most MAX_CHAIN_DEPTH follow-ups deep and
##   fire at most MAX_TRIGGERS_PER_CHAIN triggers. Hitting either stops the
##   chain and writes a note in the trigger log.
##
## COPYING (Mirror Move): a card with [member CardDefinition.copies_left]
## fires the triggers of the card to its left, in its own place and under
## its own name. Two copiers in a row both copy the first real card to their
## left; a copier at the far left copies nothing.
##
## Cards are indexed by event type, so dispatch is a lookup, not a match.

const MAX_CHAIN_DEPTH := 4
const MAX_TRIGGERS_PER_CHAIN := 64

var cards: Array[CardDefinition] = []
var _label: String = "section"
## event type -> Array of [CardDefinition, CardTrigger, index in the build],
## in build order.
var _listeners: Dictionary = {}


func add_card(card: CardDefinition) -> void:
	assert(card != null, "add_card(null)")
	cards.append(card)
	_rebuild_index()


func insert_card(card: CardDefinition, index: int) -> void:
	cards.insert(clampi(index, 0, cards.size()), card)
	_rebuild_index()


func remove_card(card: CardDefinition) -> void:
	cards.erase(card)
	_rebuild_index()


func clear() -> void:
	cards.clear()
	_listeners.clear()


func has_card(card_id: StringName) -> bool:
	return index_of(card_id) >= 0


func index_of(card_id: StringName) -> int:
	for i in cards.size():
		if cards[i].id == card_id:
			return i
	return -1


## Moves the card at [param from] to position [param to] (0 = leftmost).
## This is how players rearrange their build between encounters.
func move_card(from: int, to: int) -> void:
	if from < 0 or from >= cards.size():
		return
	var card := cards[from]
	cards.remove_at(from)
	cards.insert(clampi(to, 0, cards.size()), card)
	_rebuild_index()


## Replaces the order with the given card ids (unknown ids are ignored;
## cards not listed keep their relative order at the end).
func set_order(card_ids: Array[StringName]) -> void:
	var ordered: Array[CardDefinition] = []
	for id in card_ids:
		var i := index_of(id)
		if i >= 0 and not ordered.has(cards[i]):
			ordered.append(cards[i])
	for card in cards:
		if not ordered.has(card):
			ordered.append(card)
	cards = ordered
	_rebuild_index()


## A new manager with the same cards in the same order.
func copy() -> CardManager:
	var c := CardManager.new()
	for card in cards:
		c.cards.append(card)
	c._rebuild_index()
	return c


func card_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for card in cards:
		names.append(card.display_name)
	return names


## Resolves an event and every follow-up it causes. Records each trigger in
## [param trigger_log] and on the beat's resolution. Returns the follow-up
## events that were raised and resolved, in order, so the caller can record
## them.
## [param label] names where it happened when there is no beat resolution
## (e.g. "Before Loose Rock" for a decision window).
func handle_event(event: ClimbEvent, state: RunState, resolution: BeatResolution, trigger_log: TriggerLog, label: String = "section") -> Array[ClimbEvent]:
	_label = label
	var followups: Array[ClimbEvent] = []
	var queue: Array = [[event, 0]]
	var fired := 0
	var depth_noted := false  # one note per chain is enough
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var current: ClimbEvent = item[0]
		var depth: int = item[1]
		if depth > 0:
			followups.append(current)
		var listeners: Array = _listeners.get(current.type, [])
		for pair in listeners:
			if fired >= MAX_TRIGGERS_PER_CHAIN:
				_note_limit(trigger_log, resolution, current, depth,
						"more than %d triggers in one chain" % MAX_TRIGGERS_PER_CHAIN)
				return followups
			var card: CardDefinition = pair[0]
			var trigger: CardTrigger = pair[1]
			var ctx := TriggerContext.new(state, current, resolution, card, depth)
			if not trigger.conditions_met(ctx):
				continue
			var texts: PackedStringArray = []
			var nudges: Array[Dictionary] = []
			for effect in trigger.effects:
				if effect == null:
					continue
				# Measured around each effect for the build row's chips (Stage 6).
				var p0 := resolution.pending_points if resolution != null else 0
				var m0 := state.score_multiplier
				var text := effect.apply(ctx)
				if text != "":
					texts.append(text)
				var p1 := resolution.pending_points if resolution != null else 0
				if p1 != p0 or m0 != state.score_multiplier:
					nudges.append_array(ScoreNudge.of_effect(effect, p0, p1, m0, state.score_multiplier))
			fired += 1
			var record := TriggerRecord.new(current.beat_index, _beat_name(resolution), current.type, card.id, card.display_name, ", ".join(texts), depth)
			record.card_index = int(pair[2]) if pair.size() > 2 else -1
			record.nudges = nudges
			_record(trigger_log, resolution, record)
			for raised in ctx.take_raised():
				if depth + 1 > MAX_CHAIN_DEPTH:
					if not depth_noted:
						depth_noted = true
						_note_limit(trigger_log, resolution, raised, depth + 1,
								"%s would go more than %d follow-ups deep" % [card.display_name, MAX_CHAIN_DEPTH])
					continue
				queue.append([raised, depth + 1])
	return followups


func _record(trigger_log: TriggerLog, resolution: BeatResolution, record: TriggerRecord) -> void:
	if trigger_log != null:
		trigger_log.add(record)
	if resolution != null:
		resolution.triggers.append(record)


func _note_limit(trigger_log: TriggerLog, resolution: BeatResolution, event: ClimbEvent, depth: int, why: String) -> void:
	var note := TriggerRecord.new(event.beat_index, _beat_name(resolution), event.type, &"", "", why, depth)
	note.is_limit_note = true
	_record(trigger_log, resolution, note)
	push_warning("Card chain stopped: " + why)


func _beat_name(resolution: BeatResolution) -> String:
	return resolution.beat.display_name if resolution != null else _label


## The card whose triggers the card at [param index] fires: itself, or for
## a copier the nearest card to its left that isn't a copier (null if none).
## A "+" copier copies that card's "+" version.
func source_of(index: int) -> CardDefinition:
	if index < 0 or index >= cards.size():
		return null
	var card := cards[index]
	if not card.copies_left:
		return card
	var i := index - 1
	while i >= 0 and cards[i].copies_left:
		i -= 1
	if i < 0:
		return null
	return CardUpgrades.upgraded(cards[i]) if card.is_plus else cards[i]


func _rebuild_index() -> void:
	_listeners.clear()
	for index in cards.size():
		var card := cards[index]
		var source := source_of(index)
		if source == null:
			continue
		for trigger in source.triggers:
			if trigger == null:
				continue
			if not _listeners.has(trigger.event_type):
				_listeners[trigger.event_type] = []
			_listeners[trigger.event_type].append([card, trigger, index])
