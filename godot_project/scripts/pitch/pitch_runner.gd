class_name PitchRunner
extends RefCounted
## The v0.3 climb, as pure rules with no nodes (the climbing screen only
## shows what this decides). One pitch: each turn draw a hand and get
## Stamina, play cards, end the turn, the mountain makes the move it showed.
## Reach the pitch's height to top out; Grip at 0 is a fall.
##
## Every number is exact and seeded, so preview_play() and fork() tell the
## player exactly what a card will do before they play it.

signal card_played(record: Dictionary)
signal turn_started(turn: int)
signal turn_ended(record: Dictionary)

const HAND_SIZE := 5
const STAMINA := 3
const FLOW_STEP := 0.25
## Flow per move (a balance knob, --set=flow=...).
static var flow_step: float = FLOW_STEP
const MAX_TURNS := 40
const FINGERTIPS_GRIP := 5

var pitch: PitchDefinition
var gear: Array[StringName] = []
## Pitches topped earlier this run (the Tally Stick reads it).
var pitches_topped: int = 0

var grip: int = 60
var max_grip: int = 60
var height: float = 0.0
var brace: int = 0
var stamina: int = 0
var flow: float = 1.0
var pace: int = 0
## Balance study knobs (scripts/debug/pace_study.gd): Pace gains are
## multiplied by pace_scale, and with measure_sources on each move records
## how many of its metres came from Pace and from Flow.
static var pace_scale: float = 1.0
static var measure_sources: bool = false
var move_metres: float = 0.0
var pace_metres: float = 0.0
var flow_metres: float = 0.0
var per_move_bonus: int = 0
var moves_this_turn: int = 0
var turn: int = 0
var stamina_next: int = 0
var powers: Array[PitchCard] = []
var hand: Array[PitchCard] = []
var draw_pile: Array[PitchCard] = []
var discard: Array[PitchCard] = []
var exhausted: Array[PitchCard] = []
var fingertips_ready: bool = false
var fingertips_used: bool = false
var topped: bool = false
var fell: bool = false
var grip_start: int = 60
var biggest_move: float = 0.0
var cards_played: int = 0
## Plays of each card this pitch, by deck key ("id" or "id+"), for Past runs.
var plays: Dictionary = {}
var _rng := RandomNumberGenerator.new()


## deck_keys: "id" or "id+" for every card the player owns in this climb.
func setup(p: PitchDefinition, deck_keys: Array, p_gear: Array, p_grip: int, p_max_grip: int, p_fingertips_ready: bool = false, p_pitches_topped: int = 0) -> void:
	pitch = p
	gear.clear()
	for g in p_gear:
		gear.append(StringName(g))
	grip = p_grip
	grip_start = p_grip
	max_grip = p_max_grip
	fingertips_ready = p_fingertips_ready
	pitches_topped = p_pitches_topped
	_rng.seed = hash([p.seed, "deck"])
	draw_pile.clear()
	for k in deck_keys:
		var c := PitchCardLibrary.from_key(String(k))
		if c != null:
			draw_pile.append(c)
	_shuffle(draw_pile)


func start() -> void:
	pace = pitch.start_pace
	# Camp Stove: the pitch starts with some Pace already built.
	var sp := int(_gear_sum("start_pace"))
	if sp > 0:
		_gain_pace(sp)
	begin_turn()


func is_over() -> bool:
	return topped or fell


func intent() -> Dictionary:
	return pitch.intent(maxi(turn, 1))


func next_intent() -> Dictionary:
	return pitch.intent(maxi(turn, 1) + 1)


## The mountain's move [param n] turns from now (0 = this turn).
func intent_in(n: int) -> Dictionary:
	return pitch.intent(maxi(turn, 1) + n)


## What ending the turn now would do, for the End turn button: state is
## "summit", "safe" (all blocked or nothing to block), "hit", "fingertips"
## (Fingertips catches you) or "fall"; with damage and blocked.
func end_turn_outlook() -> Dictionary:
	if topped:
		return {"state": "summit", "damage": 0, "blocked": 0}
	var pe := preview_end_turn()
	var state := "safe"
	if pe.falls:
		state = "fall"
	elif pe.fingertips:
		state = "fingertips"
	elif int(pe.damage) > 0:
		state = "hit"
	return {"state": state, "damage": int(pe.damage), "blocked": int(pe.blocked)}


## The first lesson: makes sure card [param id] is in the hand, swapping it
## in for the last hand card whose id isn't in [param keep]. False if the
## deck has none or nothing can make room.
func put_in_hand(id: StringName, keep: Array = []) -> bool:
	for c in hand:
		if c.id == id:
			return true
	var slot := -1
	for i in range(hand.size() - 1, -1, -1):
		if hand[i].id not in keep:
			slot = i
			break
	return swap_into_hand(id, slot)


## Swaps the first card [param id] from the draw pile (or discard) into
## hand slot [param slot]. False if there's none.
func swap_into_hand(id: StringName, slot: int) -> bool:
	if slot < 0 or slot >= hand.size():
		return false
	for pile in [draw_pile, discard]:
		for j in pile.size():
			if pile[j].id == id:
				var out: PitchCard = hand[slot]
				hand[slot] = pile[j]
				pile[j] = out
				return true
	return false


func has_gear(id: StringName) -> bool:
	return id in gear


func _gear_fx_any(field: String) -> bool:
	for g in gear:
		var gd := PitchGear.get_gear(g)
		if gd != null and gd.fx.has(field):
			return true
	return false


func _gear_sum(field: String) -> float:
	var s := 0.0
	for g in gear:
		var gd := PitchGear.get_gear(g)
		if gd != null and gd.fx.has(field):
			s += float(gd.fx[field])
	return s


func _power_has(field: String) -> bool:
	for p in powers:
		if p.fx.has(field):
			return true
	return false


func begin_turn() -> void:
	turn += 1
	for p in powers:
		brace += int(p.fx.get("brace_per_turn", 0))
		var pt := int(p.fx.get("pace_per_turn", 0))
		if pt > 0:
			_gain_pace(pt)
	stamina = STAMINA + stamina_next
	stamina_next = 0
	if turn >= 3:
		stamina += int(_gear_sum("storm_stamina"))
	var prev := pitch.intent(turn - 1) if turn > 1 else {}
	if int(prev.get("stamina_down", 0)) > 0:
		stamina = maxi(0, stamina - int(prev.stamina_down))
	flow = 1.0
	moves_this_turn = 0
	per_move_bonus = 0
	# A whiteout (the Summit's major challenge) hides a card next turn.
	_draw(maxi(1, HAND_SIZE + int(_gear_sum("draw_plus")) - int(prev.get("draw_down", 0))))
	turn_started.emit(turn)


func _draw(n: int) -> Array[PitchCard]:
	var got: Array[PitchCard] = []
	for i in n:
		if draw_pile.is_empty():
			if discard.is_empty():
				break
			draw_pile = discard
			discard = []
			_shuffle(draw_pile)
		var c: PitchCard = draw_pile.pop_back()
		hand.append(c)
		got.append(c)
	return got


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## Why the card at hand index i can't be played now, or "" if it can.
func why_not(i: int) -> String:
	if is_over():
		return "The pitch is over."
	if i < 0 or i >= hand.size():
		return "No card there."
	var c := hand[i]
	if c.kind == PitchCard.Kind.STATUS:
		return "%s can't be played." % c.title
	if c.cost > stamina:
		return "Needs %d Stamina, you have %d." % [c.cost, stamina]
	return ""


func can_play(i: int) -> bool:
	return why_not(i) == ""


## Metres a move would climb now, with each step of the count for the
## screen: [{label, op ("=", "+", "x"), value}] and the result.
func score_move(c: PitchCard) -> Dictionary:
	var steps: Array[Dictionary] = []
	var base := float(c.fx.get("m", 0))
	steps.append({"label": c.display_title(), "op": "=", "value": base})
	if c.fx.has("m_from_brace"):
		var v := float(c.fx.m_from_brace) * brace
		base += v
		steps.append({"label": "Brace %d" % brace, "op": "+", "value": v})
	if c.fx.has("m_if_brace") and brace > 0:
		base += float(c.fx.m_if_brace)
		steps.append({"label": "Holding Brace", "op": "+", "value": float(c.fx.m_if_brace)})
	if c.fx.has("m_per_move"):
		var v := float(c.fx.m_per_move) * moves_this_turn
		base += v
		steps.append({"label": "%d moves this turn" % moves_this_turn, "op": "+", "value": v})
	if c.fx.has("m_per_flow"):
		# Crescendo: metres for every 0.25 of Flow above x1.
		var steps_up := floori((flow - 1.0) / 0.25 + 0.001)
		var v := float(c.fx.m_per_flow) * maxi(0, steps_up)
		base += v
		steps.append({"label": "Flow x%s" % str(snappedf(flow, 0.01)), "op": "+", "value": v})
	if c.fx.has("m_per_missing"):
		var v := float(c.fx.m_per_missing) * (max_grip - grip)
		base += v
		steps.append({"label": "Missing Grip", "op": "+", "value": v})
	if pace != 0:
		base += pace
		steps.append({"label": "Pace", "op": "+", "value": float(pace)})
	if per_move_bonus != 0:
		base += per_move_bonus
		steps.append({"label": "In the Zone", "op": "+", "value": float(per_move_bonus)})
	# From here the count runs on one total: x Flow, x terrain, then the
	# rack left to right (an add after a multiplier is worth less, so order
	# matters), then the card's own multipliers.
	var total := maxf(0.0, base)
	if flow != 1.0:
		total *= flow
		steps.append({"label": "Flow", "op": "x", "value": flow})
	if c.tag != &"" and c.tag == pitch.band_at(height):
		total *= PitchDefinition.BAND_MULT
		steps.append({"label": pitch.band_name(pitch.band_index(height)), "op": "x", "value": PitchDefinition.BAND_MULT})
	for g in gear:
		var gd := PitchGear.get_gear(g)
		if gd == null:
			continue
		var gfx := gd.fx
		if gfx.has("add"):
			total += float(gfx.add)
			steps.append({"label": gd.title, "op": "+", "value": float(gfx.add), "gear": g})
		if gfx.has("first_add") and moves_this_turn == 0:
			total += float(gfx.first_add)
			steps.append({"label": gd.title, "op": "+", "value": float(gfx.first_add), "gear": g})
		if gfx.has("chain_add") and moves_this_turn > 0:
			var v := float(gfx.chain_add) * moves_this_turn
			total += v
			steps.append({"label": gd.title, "op": "+", "value": v, "gear": g})
		if gfx.has("low_grip_add") and grip < max_grip / 2.0:
			total += float(gfx.low_grip_add)
			steps.append({"label": gd.title, "op": "+", "value": float(gfx.low_grip_add), "gear": g})
		if gfx.has("tag_mult") and gfx.tag_mult[0] == c.tag:
			total *= float(gfx.tag_mult[1])
			steps.append({"label": gd.title, "op": "x", "value": float(gfx.tag_mult[1]), "gear": g})
		if gfx.has("low_grip_mult") and grip < max_grip * 0.4:
			total *= float(gfx.low_grip_mult)
			steps.append({"label": gd.title, "op": "x", "value": float(gfx.low_grip_mult), "gear": g})
		if gfx.has("per_pitch_mult") and pitches_topped > 0:
			var v := 1.0 + float(gfx.per_pitch_mult) * pitches_topped
			total *= v
			steps.append({"label": gd.title, "op": "x", "value": v, "gear": g})
		if gfx.has("mult"):
			total *= float(gfx.mult)
			steps.append({"label": gd.title, "op": "x", "value": float(gfx.mult), "gear": g})
	if c.fx.get("edge_double", false) and grip < max_grip / 2.0:
		total *= 2.0
		steps.append({"label": "Below half Grip", "op": "x", "value": 2.0})
	if _power_has("edge_mult"):
		var v := 1.0 + float(max_grip - grip) / max_grip
		total *= v
		steps.append({"label": "Nerve", "op": "x", "value": v})
	var hits := int(c.fx.get("hits", 1))
	if hits > 1:
		total *= hits
		steps.append({"label": "%d times" % hits, "op": "x", "value": float(hits)})
	return {"metres": total, "base": base, "steps": steps}


## What playing hand card i would do, without doing it.
func preview_play(i: int) -> Dictionary:
	var f := fork()
	if not f.can_play(i):
		return {}
	return f.play(i)


## Plays hand card i. Returns a record: {card, metres, steps, brace, grip,
## stamina, drawn, topped}.
func play(i: int) -> Dictionary:
	if not can_play(i):
		return {}
	var c: PitchCard = hand[i]
	hand.remove_at(i)
	stamina -= c.cost
	cards_played += 1
	var play_key := c.key()
	plays[play_key] = int(plays.get(play_key, 0)) + 1
	var rec := {"card": c, "metres": 0.0, "steps": [], "drawn": []}
	var fx := c.fx
	if fx.has("self_grip"):
		grip = maxi(1, grip - int(fx.self_grip))
	if fx.has("heal"):
		grip = mini(max_grip, grip + int(fx.heal))
	if fx.has("stamina"):
		stamina += int(fx.stamina)
	if fx.has("stamina_next"):
		stamina_next += int(fx.stamina_next)
	if fx.has("pace"):
		_gain_pace(int(fx.pace))
	if fx.has("per_move_bonus"):
		per_move_bonus += int(fx.per_move_bonus)
	if fx.has("brace_per_move"):
		brace += int(fx.brace_per_move) * moves_this_turn
	if fx.has("stamina_per_missing"):
		stamina += int((max_grip - grip) / int(fx.stamina_per_missing))
	if fx.has("pace_from_brace"):
		_gain_pace(int(brace / float(fx.pace_from_brace)))
	if fx.has("brace_missing"):
		brace += int((max_grip - grip) * float(fx.brace_missing))
	if c.kind == PitchCard.Kind.MOVE:
		var s := score_move(c)
		if measure_sources:
			_measure(c, float(s.metres))
		height += s.metres
		rec.metres = s.metres
		rec.steps = s.steps
		biggest_move = maxf(biggest_move, s.metres)
		moves_this_turn += 1
		var step := flow_step + _gear_sum("flow_plus")
		for p in powers:
			step += float(p.fx.get("flow_step", 0.0))
		flow += step + float(fx.get("flow_add", 0.0))
	if fx.has("brace"):
		brace += int(fx.brace)
	if fx.has("brace_mult"):
		brace = int(brace * float(fx.brace_mult))
	if c.kind == PitchCard.Kind.POWER:
		powers.append(c)
		if fx.get("pace_double", false):
			pace *= 2
	elif fx.get("exhaust", false):
		exhausted.append(c)
	else:
		discard.append(c)
	if fx.has("draw"):
		rec.drawn = _draw(int(fx.draw))
	if height >= pitch.height:
		topped = true
	rec.height = height
	rec.brace = brace
	rec.grip = grip
	rec.stamina = stamina
	rec.topped = topped
	card_played.emit(rec)
	return rec


func _gain_pace(n: int) -> void:
	pace += int(round(n * (2 if _power_has("pace_double") else 1) * pace_scale))


## For the balance study: the metres this move owes to Pace (scored again
## without it) and to Flow (scored again at x1).
func _measure(c: PitchCard, metres: float) -> void:
	move_metres += metres
	var p0 := pace
	pace = 0
	pace_metres += metres - float(score_move(c).metres)
	pace = p0
	var f0 := flow
	flow = 1.0
	flow_metres += metres - float(score_move(c).metres)
	flow = f0


## What ending the turn now would cost: {damage, blocked, falls, fingertips}.
func preview_end_turn() -> Dictionary:
	if topped:
		return {"damage": 0, "blocked": 0, "falls": false, "fingertips": false}
	var it := intent()
	var dmg := maxi(0, int(it.damage) - brace)
	var falls := grip - dmg <= 0
	return {"damage": dmg, "blocked": mini(brace, int(it.damage)), "falls": falls and not fingertips_ready, "fingertips": falls and fingertips_ready}


## Ends the turn: the mountain hits, the hand is discarded, the next turn
## starts unless the pitch is over.
func end_turn() -> Dictionary:
	var rec := {"turn": turn, "damage": 0, "blocked": 0, "fingertips": false, "fell": false}
	if is_over():
		return rec
	var it := intent()
	var dmg := maxi(0, int(it.damage) - brace)
	rec.blocked = mini(brace, int(it.damage))
	rec.damage = dmg
	rec.intent = it
	grip -= dmg
	if int(it.get("pump", 0)) > 0:
		for n in int(it.pump):
			discard.append(PitchCardLibrary.make(&"pumped"))
	if grip <= 0:
		if fingertips_ready:
			fingertips_ready = false
			fingertips_used = true
			grip = FINGERTIPS_GRIP
			rec.fingertips = true
		else:
			grip = 0
			fell = true
			rec.fell = true
	var keep := _power_has("keep_brace") or _gear_fx_any("keep_brace")
	if not keep:
		brace = 0
	else:
		brace = maxi(0, brace - int(it.damage))
	discard.append_array(hand)
	hand.clear()
	turn_ended.emit(rec)
	if not fell:
		if turn >= MAX_TURNS:
			fell = true
			rec.fell = true
		else:
			begin_turn()
	return rec


## Metres past the top, the "Sent it" bonus.
func overshoot() -> float:
	return maxf(0.0, height - pitch.height) if topped else 0.0


func sent_supplies() -> int:
	return int(overshoot() / 10.0 * _gear_sum("sent_supplies"))


## A full copy that can be played forward without touching this one.
func fork() -> PitchRunner:
	var f := PitchRunner.new()
	f.pitch = pitch
	f.gear = gear.duplicate()
	f.pitches_topped = pitches_topped
	f.grip = grip
	f.max_grip = max_grip
	f.height = height
	f.brace = brace
	f.stamina = stamina
	f.flow = flow
	f.pace = pace
	f.per_move_bonus = per_move_bonus
	f.moves_this_turn = moves_this_turn
	f.turn = turn
	f.stamina_next = stamina_next
	f.powers = powers.duplicate()
	f.hand = hand.duplicate()
	f.draw_pile = draw_pile.duplicate()
	f.discard = discard.duplicate()
	f.exhausted = exhausted.duplicate()
	f.fingertips_ready = fingertips_ready
	f.fingertips_used = fingertips_used
	f.topped = topped
	f.fell = fell
	f.grip_start = grip_start
	f.biggest_move = biggest_move
	f.cards_played = cards_played
	f.plays = plays.duplicate()
	f._rng.seed = _rng.seed
	f._rng.state = _rng.state
	return f


func result() -> PitchResult:
	var r := PitchResult.new()
	r.topped = topped
	r.fell = fell
	r.metres = height
	r.height = pitch.height
	r.overshoot = overshoot()
	r.turns = turn
	r.grip_before = grip_start
	r.grip_after = grip
	r.fingertips_used = fingertips_used
	r.biggest_move = biggest_move
	r.sent_supplies = sent_supplies()
	r.cards_played = cards_played
	r.plays = plays.duplicate()
	return r
