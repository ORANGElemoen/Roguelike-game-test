class_name CardManager
extends RefCounted
## Holds the cards in the current build and runs their triggers when an
## event arrives. Cards are indexed by event type, so dispatch is a lookup,
## not a match statement.
##
## Trigger order: cards fire in build order (the order they were added),
## and within a card, triggers fire in the order they are listed. This is
## the left-to-right rule players can learn (PROPOSAL; Balatro-style).

var cards: Array[CardDefinition] = []
## event type -> Array of [CardDefinition, CardTrigger] pairs, in build order.
var _listeners: Dictionary = {}


func add_card(card: CardDefinition) -> void:
	assert(card != null, "add_card(null)")
	cards.append(card)
	_rebuild_index()


func remove_card(card: CardDefinition) -> void:
	cards.erase(card)
	_rebuild_index()


func clear() -> void:
	cards.clear()
	_listeners.clear()


func has_card(card_id: StringName) -> bool:
	for card in cards:
		if card.id == card_id:
			return true
	return false


## Runs every trigger listening for this event. Records each trigger that
## fired in [param trigger_log] and on the beat's resolution.
func handle_event(event: ClimbEvent, state: RunState, resolution: BeatResolution, trigger_log: TriggerLog) -> void:
	var listeners: Array = _listeners.get(event.type, [])
	for pair in listeners:
		var card: CardDefinition = pair[0]
		var trigger: CardTrigger = pair[1]
		var ctx := TriggerContext.new(state, event, resolution, card)
		if not trigger.conditions_met(ctx):
			continue
		var texts: PackedStringArray = []
		for effect in trigger.effects:
			if effect == null:
				continue
			var text := effect.apply(ctx)
			if text != "":
				texts.append(text)
		var beat_name := resolution.beat.display_name if resolution != null else "section"
		var record := TriggerRecord.new(event.beat_index, beat_name, event.type, card.id, card.display_name, ", ".join(texts))
		if trigger_log != null:
			trigger_log.add(record)
		if resolution != null:
			resolution.triggers.append(record)


func _rebuild_index() -> void:
	_listeners.clear()
	for card in cards:
		for trigger in card.triggers:
			if trigger == null:
				continue
			if not _listeners.has(trigger.event_type):
				_listeners[trigger.event_type] = []
			_listeners[trigger.event_type].append([card, trigger])
