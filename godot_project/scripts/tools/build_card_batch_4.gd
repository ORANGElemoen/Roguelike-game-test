extends SceneTree
## Writes the fourth batch of cards (24 Dec 2026, Stage 3 of the builds
## plan): the engine cards of the four builds, Iron Grip, Long Haul, The Hum
## and On the Edge. See "The four builds" in documentation/DESIGN_DECISIONS.md.
##
##   godot --headless --script res://scripts/tools/build_card_batch_4.gd
##
## Run once to create the files. After that, edit them in the Inspector:
## running this again OVERWRITES them with these defaults.

const E := ClimbEvent.Type
const CAT := CardDefinition.Category
const RAR := CardDefinition.Rarity
const RES := ResourceThresholdCondition.Resource_
## DecisionWindow.Kind flags.
const BEFORE := 1
const HAZARD := 2
const REST := 4


func _init() -> void:
	var ok := true
	for card in cards():
		var folder := "res://resources/cards/active" if card.category == CAT.ACTIVE else "res://resources/cards"
		var path := "%s/%s.tres" % [folder, card.id]
		var err := ResourceSaver.save(card, path)
		print("%s: %s" % [path, error_string(err)])
		ok = ok and err == OK
	quit(0 if ok else 1)


static func cards() -> Array[CardDefinition]:
	return [
		# Iron Grip: stay high on Grip and turn the extra into points.
		_passive("iron_grip", "Iron Grip", "A success with 75+ Grip: +0.4 multiplier.", RAR.UNCOMMON,
			[_trigger(E.MOVEMENT_SUCCEEDED, [_mult(0.4)], [_at_least(RES.GRIP, 75)])]),
		_passive("white_knuckles", "White Knuckles", "A success with 85+ Grip: +0.75 multiplier.", RAR.RARE,
			[_trigger(E.MOVEMENT_SUCCEEDED, [_mult(0.75)], [_at_least(RES.GRIP, 85)])]),
		_active("death_grip", "Death Grip", "Pay 12 Grip: your next movement scores x2.", RAR.COMMON,
			BEFORE | HAZARD | REST, {"grip": 12}, [_boost(2.0)]),
		_active("shake_out", "Shake Out", "Pay 10 Grip: +25 Stamina and +10 Momentum.", RAR.COMMON,
			BEFORE | HAZARD | REST, {"grip": 10}, [_stamina(25), _momentum(10)]),
		# Long Haul: keep a big Stamina tank and spend it.
		_passive("long_haul", "Long Haul", "A success with 50+ Stamina: +0.75 multiplier.", RAR.UNCOMMON,
			[_trigger(E.MOVEMENT_SUCCEEDED, [_mult(0.75)], [_at_least(RES.STAMINA, 50)])]),
		_passive("second_lungs", "Second Lungs", "A success with 60+ Stamina: +10 Momentum.", RAR.COMMON,
			[_trigger(E.MOVEMENT_SUCCEEDED, [_pending_momentum(10)], [_at_least(RES.STAMINA, 60)])]),
		_active("grind", "Grind", "Pay 20 Stamina: +15 Grip.", RAR.COMMON,
			BEFORE | HAZARD | REST, {"stamina": 20}, [_grip(15)]),
		_active("big_push", "Big Push", "Pay 25 Stamina: +1 score multiplier.", RAR.UNCOMMON,
			HAZARD | REST, {"stamina": 25}, [_mult(1.0)]),
		# The Hum: Momentum into multiplier, and what's left into Grip.
		_passive("ride_it_out", "Ride It Out", "When you top out: +2 Grip for every 3 Momentum you have left.", RAR.UNCOMMON,
			[_trigger(E.SECTION_COMPLETED, [_grip_per_momentum(2, 3)])]),
		# On the Edge: climb low on Grip for a big multiplier.
		_passive("hanging_on", "Hanging On", "A success with Grip below 55: +1 multiplier.", RAR.UNCOMMON,
			[_trigger(E.MOVEMENT_SUCCEEDED, [_mult(1.0)], [_below(RES.GRIP, 55)])]),
		_active("let_go", "Let Go", "Pay 10 Grip: +25 Momentum and +1 score multiplier.", RAR.COMMON,
			HAZARD | REST, {"grip": 10}, [_momentum(25), _mult(1.0)]),
	]


static func _passive(id: String, name: String, desc: String, rarity: int, triggers: Array) -> CardDefinition:
	var c := _card(id, name, desc, CAT.PASSIVE, rarity)
	var ts: Array[CardTrigger] = []
	for t in triggers:
		ts.append(t)
	c.triggers = ts
	return c


static func _active(id: String, name: String, desc: String, rarity: int, windows: int, cost: Dictionary, effects: Array) -> CardDefinition:
	var c := _card(id, name, desc, CAT.ACTIVE, rarity)
	c.play_windows = windows
	c.cost_grip = int(cost.get("grip", 0))
	c.cost_stamina = int(cost.get("stamina", 0))
	c.cost_momentum = int(cost.get("momentum", 0))
	var es: Array[CardEffect] = []
	for e in effects:
		es.append(e)
	c.play_effects = es
	return c


static func _card(id: String, name: String, desc: String, category: int, rarity: int) -> CardDefinition:
	var c := CardDefinition.new()
	c.id = StringName(id)
	c.display_name = name
	c.description = desc
	c.category = category
	c.rarity = rarity
	return c


static func _trigger(event: int, effects: Array, conditions: Array = []) -> CardTrigger:
	var t := CardTrigger.new()
	t.event_type = event
	var es: Array[CardEffect] = []
	for e in effects:
		es.append(e)
	t.effects = es
	var cs: Array[TriggerCondition] = []
	for c in conditions:
		cs.append(c)
	t.conditions = cs
	return t


static func _at_least(res: int, n: int) -> ResourceThresholdCondition:
	var c := ResourceThresholdCondition.new()
	c.resource = res
	c.threshold = n
	c.below = false
	return c


static func _below(res: int, n: int) -> ResourceThresholdCondition:
	var c := ResourceThresholdCondition.new()
	c.resource = res
	c.threshold = n
	c.below = true
	return c


static func _mult(a: float) -> AddScoreMultiplierEffect:
	var e := AddScoreMultiplierEffect.new()
	e.amount = a
	return e


static func _boost(f: float) -> BoostNextMovementEffect:
	var e := BoostNextMovementEffect.new()
	e.points_factor = f
	return e


static func _grip(n: int) -> ChangeGripEffect:
	var e := ChangeGripEffect.new()
	e.amount = n
	return e


static func _stamina(n: int) -> ChangeStaminaEffect:
	var e := ChangeStaminaEffect.new()
	e.amount = n
	return e


static func _momentum(n: int) -> ChangeMomentumEffect:
	var e := ChangeMomentumEffect.new()
	e.amount = n
	return e


static func _pending_momentum(n: int) -> AddPendingMomentumEffect:
	var e := AddPendingMomentumEffect.new()
	e.amount = n
	return e


static func _grip_per_momentum(amount: int, step: int) -> GripPerMomentumEffect:
	var e := GripPerMomentumEffect.new()
	e.amount = amount
	e.step = step
	return e
