class_name ClimbResolver
extends RefCounted
## Decides what happens on one beat: costs, hazards, success or failure,
## Momentum and score. Deterministic: no random rolls (the design asks that
## preparation, build and decisions decide outcomes, not dice).
##
## Every step emits a ClimbEvent through [member dispatcher], which the
## EncounterRunner wires to the CardManager. Cards can change the pending
## values in the modifier windows before they are committed.
##
## Event order for a movement beat:
##   movement_started
##   hazard_encountered → hazard_avoided | hazard_hit      (hazard beats only)
##   stamina_changed, grip_changed
##   movement_failed                                       (slip or fall; stops here)
##   movement_succeeded   ← the scoring pass: every scoring card resolves
##                          here, strictly left to right (see CardManager)
##   momentum_changed, score_awarded                       (commit)
##
## PROPOSALS (labelled in documentation/ARCHITECTURE.md):
## - A hazard that is not avoided always costs its severity in Grip and
##   counts as a slip (chain broken, no points or Momentum).
## - Missing Stamina is paid in Grip, point for point (exhaustion).
## - Perfect = can_be_perfect, no hazard hit, Stamina before the move was at
##   least twice its cost, and Grip after the move >= perfect_grip_threshold.

## Bonus points for a Perfect movement (design doc table lists 50).
const PERFECT_BONUS_POINTS := 50
## The safer route scores this share of the beat's base points.
const SAFER_ROUTE_POINTS_SHARE := 0.5

## Callable(event: ClimbEvent, resolution: BeatResolution) -> void
var dispatcher: Callable


func _init(p_dispatcher: Callable = Callable()) -> void:
	dispatcher = p_dispatcher


## [param safer_route]: the player chose the safer route at this beat's
## hazard window (ignored on beats without a hazard).
func resolve(state: RunState, beat: BeatDefinition, beat_index: int, safer_route: bool = false) -> BeatResolution:
	var r := BeatResolution.new(beat_index, beat)
	_emit(r, ClimbEvent.Type.MOVEMENT_STARTED, {"beat": String(beat.id), "kind": "rest" if beat.is_rest() else "movement"})
	if beat.is_rest():
		_resolve_rest(state, beat, r)
	elif safer_route and beat.has_hazard():
		_resolve_safer_route(state, beat, r)
	else:
		_resolve_movement(state, beat, r)
	return r


## Decision 9: no hazard damage, half points, no Momentum, chain kept.
## Normal Stamina and Grip costs still apply (Numb and Paced included);
## passive scoring cards don't fire. Cards on safer_route_taken see the
## half points as pending points and can change them (Patient Line).
func _resolve_safer_route(state: RunState, beat: BeatDefinition, r: BeatResolution) -> void:
	_emit(r, ClimbEvent.Type.HAZARD_ENCOUNTERED, {"hazard": beat.hazard_name, "severity": hazard_damage(state, beat), "kind": beat.hazard_kind})
	r.hazard_avoided = true
	r.pending_points = roundi(beat.base_points * SAFER_ROUTE_POINTS_SHARE)
	_emit(r, ClimbEvent.Type.SAFER_ROUTE_TAKEN, {"hazard": beat.hazard_name})
	var stamina_cost := _paced_cost(state, beat, r)
	var shortfall := maxi(stamina_cost - state.stamina, 0)
	_change_stamina(state, r, -stamina_cost)
	_change_grip(state, r, -(beat.grip_cost + shortfall + _numb_cost(state, r)))
	if state.has_fallen():
		r.outcome = BeatResolution.Outcome.FALL
		r.reason = "Grip ran out on the safer route around %s." % beat.hazard_name
		state.reset_chain()
		_emit(r, ClimbEvent.Type.MOVEMENT_FAILED, {"fell": true, "reason": r.reason})
		return
	r.outcome = BeatResolution.Outcome.SAFE
	r.reason = "Took the safer route around %s: half points, no Momentum, combo kept." % beat.hazard_name
	r.reason += _cost_notes(r)
	r.multiplier_used = state.score_multiplier
	r.points_awarded = roundi(r.pending_points * state.score_multiplier)
	state.add_score(r.points_awarded)
	_emit(r, ClimbEvent.Type.SCORE_AWARDED, {"base": r.pending_points, "multiplier": r.multiplier_used, "awarded": r.points_awarded})


## [param beat]'s hazard damage if it hits now: its severity plus the
## section's hazard bonus (a major challenge rule). 0 without a hazard.
## It lands as the hazard's kind says (Grip, Stamina, half Grip...).
static func hazard_damage(state: RunState, beat: BeatDefinition) -> int:
	if beat == null or not beat.has_hazard():
		return 0
	return beat.hazard_severity + (state.hazard_bonus if state != null else 0)


func _resolve_rest(state: RunState, beat: BeatDefinition, r: BeatResolution) -> void:
	r.outcome = BeatResolution.Outcome.REST
	_emit(r, ClimbEvent.Type.REST_STARTED, {})
	_change_stamina(state, r, beat.stamina_restore)
	_change_grip(state, r, beat.grip_restore)
	r.reason = "Rested on %s." % beat.display_name
	if state.is_numb():
		state.clear_numb()
		r.reason += " Warmed up: no longer Numb."


func _resolve_movement(state: RunState, beat: BeatDefinition, r: BeatResolution) -> void:
	var stamina_before := state.stamina

	# 1. Hazard check. An unprepared hit's damage is set before hazard_hit
	# fires, so cards listening there can lower it.
	var hazard_hit := false
	var severity := hazard_damage(state, beat)
	if beat.has_hazard():
		_emit(r, ClimbEvent.Type.HAZARD_ENCOUNTERED, {"hazard": beat.hazard_name, "severity": severity, "kind": beat.hazard_kind})
		if state.hazard_wards > 0:
			state.hazard_wards -= 1
			r.hazard_avoided = true
			_emit(r, ClimbEvent.Type.HAZARD_AVOIDED, {"hazard": beat.hazard_name})
		else:
			hazard_hit = true
			r.hazard_damage = severity
			_emit(r, ClimbEvent.Type.HAZARD_HIT, {"hazard": beat.hazard_name, "severity": severity, "kind": beat.hazard_kind})
			r.hazard_damage = maxi(r.hazard_damage, 0)

	# 2. Costs. Missing Stamina is paid in Grip. A Draining hit costs
	# Stamina; the other kinds take Grip (see BeatDefinition.HazardKind).
	var stamina_cost := _paced_cost(state, beat, r)
	if hazard_hit and beat.hazard_kind == BeatDefinition.HazardKind.DRAINING:
		stamina_cost += r.hazard_damage
	var shortfall := maxi(stamina_cost - state.stamina, 0)
	_change_stamina(state, r, -stamina_cost)
	var grip_loss := beat.grip_cost + shortfall + _numb_cost(state, r)
	if hazard_hit:
		grip_loss += BeatDefinition.hit_grip(beat.hazard_kind, r.hazard_damage)
	_change_grip(state, r, -grip_loss)
	if hazard_hit:
		_apply_hazard_aftermath(state, beat, r)

	# 3. Fall or slip.
	if state.has_fallen():
		r.outcome = BeatResolution.Outcome.FALL
		r.reason = "Grip ran out on %s%s." % [beat.display_name, " after %s" % beat.hazard_name if hazard_hit else ""]
		state.reset_chain()
		_emit(r, ClimbEvent.Type.MOVEMENT_FAILED, {"fell": true, "reason": r.reason})
		return
	if hazard_hit:
		r.outcome = BeatResolution.Outcome.SLIP
		if beat.hazard_kind == BeatDefinition.HazardKind.GRIP:
			r.reason = "%s hit: lost %d Grip and the combo chain." % [beat.hazard_name, r.hazard_damage]
		else:
			r.reason = "%s hit (%s): %s, and the combo chain breaks." % [beat.hazard_name, beat.hazard_keyword(), _hit_done_text(beat, r)]
		if shortfall > 0:
			r.reason += " Exhausted: %d missing Stamina cost Grip." % shortfall
		r.reason += _cost_notes(r)
		state.reset_chain()
		_emit(r, ClimbEvent.Type.MOVEMENT_FAILED, {"fell": false, "reason": r.reason})
		return

	# 4. Success.
	state.consecutive_successes += 1
	var perfect := beat.can_be_perfect and shortfall == 0 \
			and stamina_before >= beat.stamina_cost * 2 \
			and state.grip >= beat.perfect_grip_threshold
	r.outcome = BeatResolution.Outcome.PERFECT if perfect else BeatResolution.Outcome.SUCCESS
	r.pending_momentum = beat.momentum_gain
	r.pending_points = beat.base_points + (PERFECT_BONUS_POINTS if perfect else 0)
	r.reason = "%s %s." % [beat.display_name, "climbed perfectly" if perfect else "climbed"]
	if shortfall > 0:
		r.reason += " Exhausted: %d missing Stamina cost Grip." % shortfall
	r.reason += _cost_notes(r)

	# 5. The scoring pass. Cards resolve left to right and change
	# r.pending_momentum, r.pending_points and the multiplier as they go.
	_emit(r, ClimbEvent.Type.MOVEMENT_SUCCEEDED, {
		"consecutive": state.consecutive_successes,
		"difficult": beat.is_difficult,
		"dangerous": beat.is_dangerous,
		"perfect": perfect,
		"hazard_avoided": r.hazard_avoided,
		"pending_momentum": r.pending_momentum,
		"pending_points": r.pending_points,
	})

	# A card may have spent the last of the Grip.
	if state.has_fallen():
		r.outcome = BeatResolution.Outcome.FALL
		r.reason = "Grip ran out on %s after card effects." % beat.display_name
		state.reset_chain()
		_emit(r, ClimbEvent.Type.MOVEMENT_FAILED, {"fell": true, "reason": r.reason})
		return

	# Last Push and similar boosts apply after the card pass.
	if not is_equal_approx(state.next_move_points_factor, 1.0):
		var boosted := roundi(r.pending_points * state.next_move_points_factor)
		r.reason += " Boosted: %d → %d points." % [r.pending_points, boosted]
		r.pending_points = boosted
		state.next_move_points_factor = 1.0

	# 6. Commit Momentum, then score: awarded = points × multiplier.
	r.momentum_gained = state.change_momentum(r.pending_momentum)
	if r.momentum_gained != 0:
		_emit(r, ClimbEvent.Type.MOMENTUM_CHANGED, {"delta": r.momentum_gained, "value": state.momentum})
	r.multiplier_used = state.score_multiplier
	r.points_awarded = roundi(r.pending_points * state.score_multiplier)
	state.add_score(r.points_awarded)
	_emit(r, ClimbEvent.Type.SCORE_AWARDED, {"base": r.pending_points, "multiplier": r.multiplier_used, "awarded": r.points_awarded})


## What a non-Grip hazard does beyond its Grip: Rattling takes all your
## Momentum, Numbing makes you Numb (unless a card stopped it).
func _apply_hazard_aftermath(state: RunState, beat: BeatDefinition, r: BeatResolution) -> void:
	match beat.hazard_kind:
		BeatDefinition.HazardKind.RATTLING:
			if r.hazard_momentum_kept:
				return
			var lost := state.change_momentum(-state.momentum)
			if lost != 0:
				_emit(r, ClimbEvent.Type.MOMENTUM_CHANGED, {"delta": lost, "value": state.momentum, "source": "hazard"})
		BeatDefinition.HazardKind.NUMBING:
			if not r.hazard_numb_prevented and r.hazard_damage > 0:
				state.make_numb(BeatDefinition.NUMB_MOVES, BeatDefinition.numb_grip_for(r.hazard_damage))


## "lost 18 Stamina", "lost 9 Grip and all your Momentum", "lost 9 Grip and
## went Numb" (for the reason line after a hit).
func _hit_done_text(beat: BeatDefinition, r: BeatResolution) -> String:
	var g := BeatDefinition.hit_grip(beat.hazard_kind, r.hazard_damage)
	match beat.hazard_kind:
		BeatDefinition.HazardKind.DRAINING:
			return "lost %d Stamina" % r.hazard_damage
		BeatDefinition.HazardKind.RATTLING:
			if r.hazard_momentum_kept:
				return "lost %d Grip" % g
			return "lost %d Grip and all your Momentum" % g
		BeatDefinition.HazardKind.NUMBING:
			if r.hazard_numb_prevented or r.hazard_damage <= 0:
				return "lost %d Grip" % g
			return "lost %d Grip and went Numb for %d moves" % [g, BeatDefinition.NUMB_MOVES]
	return "lost %d Grip" % r.hazard_damage


## The movement's Stamina cost after Paced (Pace Yourself), counting one
## Paced move off.
func _paced_cost(state: RunState, beat: BeatDefinition, r: BeatResolution) -> int:
	var cost := beat.stamina_cost
	if state.paced_moves > 0 and state.paced_stamina > 0:
		r.paced_stamina_saved = mini(state.paced_stamina, cost)
		cost -= r.paced_stamina_saved
		state.paced_moves -= 1
		if state.paced_moves <= 0:
			state.paced_stamina = 0
	return cost


## Extra Grip for being Numb, counting one Numb move off.
func _numb_cost(state: RunState, r: BeatResolution) -> int:
	if not state.is_numb():
		return 0
	r.numb_grip_paid = state.numb_grip
	state.numb_moves -= 1
	if state.numb_moves <= 0:
		state.clear_numb()
	return r.numb_grip_paid


static func _cost_notes(r: BeatResolution) -> String:
	var out := ""
	if r.numb_grip_paid > 0:
		out += " Numb: +%d Grip." % r.numb_grip_paid
	if r.paced_stamina_saved > 0:
		out += " Paced: %d less Stamina." % r.paced_stamina_saved
	return out


func _change_grip(state: RunState, r: BeatResolution, delta: int) -> void:
	var applied := state.change_grip(delta)
	r.grip_delta += applied
	if applied != 0:
		_emit(r, ClimbEvent.Type.GRIP_CHANGED, {"delta": applied, "value": state.grip})


func _change_stamina(state: RunState, r: BeatResolution, delta: int) -> void:
	var applied := state.change_stamina(delta)
	r.stamina_delta += applied
	if applied != 0:
		_emit(r, ClimbEvent.Type.STAMINA_CHANGED, {"delta": applied, "value": state.stamina})


func _emit(r: BeatResolution, type: ClimbEvent.Type, data: Dictionary) -> void:
	var event := ClimbEvent.new(type, r.beat_index, data)
	r.events.append(event)
	if dispatcher.is_valid():
		dispatcher.call(event, r)
