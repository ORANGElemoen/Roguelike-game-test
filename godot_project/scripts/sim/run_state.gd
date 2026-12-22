class_name RunState
extends RefCounted
## Expedition resources: Grip, Stamina, Momentum and Score, plus the combo
## state (consecutive successes and the score multiplier).
##
## Pure data with clamped setters. It knows nothing about cards, beats or
## animation; UI can listen to its signals.

signal grip_changed(old_value: int, new_value: int)
signal stamina_changed(old_value: int, new_value: int)
signal momentum_changed(old_value: int, new_value: int)
signal score_changed(old_value: int, new_value: int)
signal multiplier_changed(old_value: float, new_value: float)

var max_grip: int
var max_stamina: int
var grip: int
var stamina: int
var momentum: int = 0
var score: int = 0
var score_multiplier: float = 1.0
## Highest multiplier reached this run (for the result screen).
var peak_multiplier: float = 1.0
## Successful movements in a row. Rests do not break or extend the chain;
## a slip or fall resets it.
var consecutive_successes: int = 0
## Each ward cancels the next hazard completely (Calculated Risk adds one).
var hazard_wards: int = 0
## Multiplies the points of the next movement after its card pass (Last Push).
## Resets to 1 once a movement uses it.
var next_move_points_factor: float = 1.0
## Extra Grip every hazard costs when it hits, for this section only (a
## major challenge's Shifting Seracs raises it after each hit).
var hazard_bonus: int = 0
## Numb (from a Numbing hazard): the next [member numb_moves] movements each
## cost [member numb_grip] extra Grip. A resting ledge clears it.
var numb_moves: int = 0
var numb_grip: int = 0
## Paced (Pace Yourself): the next [member paced_moves] movements each cost
## [member paced_stamina] less Stamina.
var paced_moves: int = 0
var paced_stamina: int = 0


func _init(p_max_grip: int = 100, p_max_stamina: int = 100) -> void:
	max_grip = p_max_grip
	max_stamina = p_max_stamina
	grip = max_grip
	stamina = max_stamina


## Changes Grip, clamped to 0..max_grip. Returns the delta actually applied.
func change_grip(delta: int) -> int:
	var old := grip
	grip = clampi(grip + delta, 0, max_grip)
	if grip != old:
		grip_changed.emit(old, grip)
	return grip - old


## Changes Stamina, clamped to 0..max_stamina. Returns the applied delta.
func change_stamina(delta: int) -> int:
	var old := stamina
	stamina = clampi(stamina + delta, 0, max_stamina)
	if stamina != old:
		stamina_changed.emit(old, stamina)
	return stamina - old


## Changes Momentum (never below 0). Returns the applied delta.
func change_momentum(delta: int) -> int:
	var old := momentum
	momentum = maxi(momentum + delta, 0)
	if momentum != old:
		momentum_changed.emit(old, momentum)
	return momentum - old


func add_score(points: int) -> void:
	var old := score
	score += points
	if score != old:
		score_changed.emit(old, score)


func set_score_multiplier(value: float) -> void:
	var old := score_multiplier
	score_multiplier = maxf(value, 0.0)
	peak_multiplier = maxf(peak_multiplier, score_multiplier)
	if not is_equal_approx(old, score_multiplier):
		multiplier_changed.emit(old, score_multiplier)


## Breaks the combo chain: consecutive count and multiplier go back to base.
## PROPOSAL: the design doc does not yet say whether a slip resets the
## multiplier; this is the current assumption.
func reset_chain() -> void:
	consecutive_successes = 0
	set_score_multiplier(1.0)


func has_fallen() -> bool:
	return grip <= 0


## An independent copy (used to forecast outcomes without touching the run).
## Signals are not copied.
func copy() -> RunState:
	var c := RunState.new(max_grip, max_stamina)
	c.grip = grip
	c.stamina = stamina
	c.momentum = momentum
	c.score = score
	c.score_multiplier = score_multiplier
	c.peak_multiplier = peak_multiplier
	c.consecutive_successes = consecutive_successes
	c.hazard_wards = hazard_wards
	c.next_move_points_factor = next_move_points_factor
	c.hazard_bonus = hazard_bonus
	c.numb_moves = numb_moves
	c.numb_grip = numb_grip
	c.paced_moves = paced_moves
	c.paced_stamina = paced_stamina
	return c


func snapshot() -> Dictionary:
	return {
		"grip": grip,
		"stamina": stamina,
		"momentum": momentum,
		"score": score,
		"multiplier": score_multiplier,
		"consecutive": consecutive_successes,
		"wards": hazard_wards,
		"points_factor": next_move_points_factor,
		"hazard_bonus": hazard_bonus,
		"numb_moves": numb_moves,
		"numb_grip": numb_grip,
		"paced_moves": paced_moves,
		"paced_stamina": paced_stamina,
	}


## Makes you Numb for [param moves] movements at [param grip] extra Grip
## each. A second Numb keeps whichever is worse of each.
func make_numb(moves: int, grip: int) -> void:
	numb_moves = maxi(numb_moves, moves)
	numb_grip = maxi(numb_grip, grip)


func clear_numb() -> void:
	numb_moves = 0
	numb_grip = 0


func is_numb() -> bool:
	return numb_moves > 0 and numb_grip > 0
