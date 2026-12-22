extends SceneTree
## Writes the third batch of cards (22 Dec 2026: new mechanics and answers
## to the new hazard kinds) as .tres files under resources/cards:
##
##   godot --headless --script res://scripts/tools/build_card_batch_3.gd
##
## Run once to create the files. After that, edit them in the Inspector:
## running this again OVERWRITES them with these defaults. Numbers are
## prototype placeholders for balancing. See "Card batch 3" in
## documentation/DESIGN_DECISIONS.md.

const E := ClimbEvent.Type
const CAT := CardDefinition.Category
const RAR := CardDefinition.Rarity
const SLOT := CardDefinition.EquipmentSlot
const HK := BeatDefinition.HazardKind
## DecisionWindow.Kind flags.
const BEFORE := 1
const HAZARD := 2
const REST := 4


func _init() -> void:
	var ok := true
	for card in _cards():
		var folder := "res://resources/cards"
		if card.category == CAT.ACTIVE:
			folder += "/active"
		elif card.category == CAT.EQUIPMENT:
			folder += "/equipment"
		var path := "%s/%s.tres" % [folder, card.id]
		var err := ResourceSaver.save(card, path)
		print("%s: %s" % [path, error_string(err)])
		ok = ok and err == OK
	quit(0 if ok else 1)


func _card(id: String, name: String, desc: String, category: int, rarity: int) -> CardDefinition:
	var c := CardDefinition.new()
	c.id = StringName(id)
	c.display_name = name
	c.description = desc
	c.category = category
	c.rarity = rarity
	return c


func _trigger(event: int, effects: Array, conditions: Array = []) -> CardTrigger:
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


func _kinds(kinds: Array) -> HazardKindCondition:
	var c := HazardKindCondition.new()
	for k in kinds:
		c.kinds |= 1 << int(k)
	return c


func _cards() -> Array[CardDefinition]:
	var out: Array[CardDefinition] = []

	# ---- Techniques ----
	var mirror := _card("mirror_move", "Mirror Move", "Copies the card to its left.", CAT.PASSIVE, RAR.RARE)
	mirror.copies_left = true
	mirror.upgrade_notes = "Mirror Move+ copies the + version of the card to its left."
	out.append(mirror)

	var veins := _card("ice_in_the_veins", "Ice in the Veins", "A success: +2 points for every 5 Grip you're missing.", CAT.PASSIVE, RAR.UNCOMMON)
	var per_grip := AddPointsPerResourceEffect.new()
	per_grip.source = AddPointsPerResourceEffect.Source.MISSING_GRIP
	per_grip.amount = 2
	per_grip.step = 5
	veins.triggers = [_trigger(E.MOVEMENT_SUCCEEDED, [per_grip])]
	out.append(veins)

	var pitch := _card("pitch_by_pitch", "Pitch by Pitch", "A success: +5 points for each success in a row.", CAT.PASSIVE, RAR.COMMON)
	var per_success := AddPointsPerResourceEffect.new()
	per_success.source = AddPointsPerResourceEffect.Source.CONSECUTIVE
	per_success.amount = 5
	per_success.step = 1
	pitch.triggers = [_trigger(E.MOVEMENT_SUCCEEDED, [per_success])]
	out.append(pitch)

	var grit := _card("grit", "Grit", "After a slip: +12 Momentum.", CAT.PASSIVE, RAR.COMMON)
	var momentum := ChangeMomentumEffect.new()
	momentum.amount = 12
	grit.triggers = [_trigger(E.MOVEMENT_FAILED, [momentum])]
	out.append(grit)

	var patient := _card("patient_line", "Patient Line", "When you take the safer route: x2 its points.", CAT.PASSIVE, RAR.UNCOMMON)
	var double := MultiplyPendingPointsEffect.new()
	double.factor = 2.0
	# No flags ticked: only passes during the move itself (not when the
	# route is picked in the window, which has no movement yet).
	patient.triggers = [_trigger(E.SAFER_ROUTE_TAKEN, [double], [BeatFlagCondition.new()])]
	out.append(patient)

	# ---- Equipment ----
	var helmet := _card("climbing_helmet", "Climbing Helmet", "A hazard that hits you does 6 less damage.", CAT.EQUIPMENT, RAR.COMMON)
	helmet.equipment_slot = SLOT.PACK
	var less := ReduceHazardDamageEffect.new()
	less.amount = 6
	helmet.triggers = [_trigger(E.HAZARD_HIT, [less])]
	out.append(helmet)

	var mittens := _card("down_mittens", "Down Mittens", "A Numbing hazard that hits you: 4 less damage, and no Numb.", CAT.EQUIPMENT, RAR.COMMON)
	mittens.equipment_slot = SLOT.HANDS
	var less_numb := ReduceHazardDamageEffect.new()
	less_numb.amount = 4
	mittens.triggers = [_trigger(E.HAZARD_HIT, [less_numb, PreventNumbEffect.new()], [_kinds([HK.NUMBING])])]
	out.append(mittens)

	var boots := _card("insulated_boots", "Insulated Boots", "A Draining hazard that hits you does 10 less damage.", CAT.EQUIPMENT, RAR.COMMON)
	boots.equipment_slot = SLOT.FEET
	var less_drain := ReduceHazardDamageEffect.new()
	less_drain.amount = 10
	boots.triggers = [_trigger(E.HAZARD_HIT, [less_drain], [_kinds([HK.DRAINING])])]
	out.append(boots)

	var carabiner := _card("locking_carabiner", "Locking Carabiner", "A Rattling hazard that hits you: keep your Momentum, +5 Grip back.", CAT.EQUIPMENT, RAR.COMMON)
	carabiner.equipment_slot = SLOT.PACK
	var grip_back := ChangeGripEffect.new()
	grip_back.amount = 5
	# The Grip comes back after the hit has landed (on the slip), so it
	# counts at full Grip too.
	carabiner.triggers = [
		_trigger(E.HAZARD_HIT, [KeepMomentumEffect.new()], [_kinds([HK.RATTLING])]),
		_trigger(E.MOVEMENT_FAILED, [grip_back], [_kinds([HK.RATTLING])]),
	]
	out.append(carabiner)

	# ---- Active cards ----
	var dig := _card("dig_deep", "Dig Deep", "Spend all Momentum: +2 Grip per 3 spent.", CAT.ACTIVE, RAR.COMMON)
	dig.play_windows = BEFORE | HAZARD | REST
	var into_grip := SpendMomentumEffect.new()
	into_grip.into = SpendMomentumEffect.Into.GRIP
	into_grip.amount = 2.0
	into_grip.step = 3
	dig.play_effects = [into_grip]
	out.append(dig)

	var send := _card("send_it", "Send It", "Spend all Momentum: +0.2 multiplier per 10 spent.", CAT.ACTIVE, RAR.UNCOMMON)
	send.play_windows = HAZARD | REST
	var into_mult := SpendMomentumEffect.new()
	into_mult.into = SpendMomentumEffect.Into.MULTIPLIER
	into_mult.amount = 0.2
	into_mult.step = 10
	send.play_effects = [into_mult]
	out.append(send)

	var warm := _card("warm_hands", "Warm Hands", "Clear Numb and +10 Grip now.", CAT.ACTIVE, RAR.COMMON)
	warm.play_windows = BEFORE | HAZARD | REST
	warm.cost_momentum = 5
	var grip := ChangeGripEffect.new()
	grip.amount = 10
	warm.play_effects = [ClearNumbEffect.new(), grip]
	out.append(warm)

	var pace := _card("pace_yourself", "Pace Yourself", "Your next 3 movements cost 4 less Stamina each.", CAT.ACTIVE, RAR.COMMON)
	pace.play_windows = BEFORE | REST
	var paced := PaceNextMovesEffect.new()
	paced.amount = 4
	paced.moves = 3
	pace.play_effects = [paced]
	out.append(pace)
	return out
