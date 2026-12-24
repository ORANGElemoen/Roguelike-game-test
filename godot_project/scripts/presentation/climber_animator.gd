class_name ClimberAnimator
extends Node3D
## Procedural animation for the Blender climber (Jeff). Presentation only.
##
## The climber has no skeleton: its parts are separate meshes. arm_l/arm_r
## pivot at the shoulders with forearm_l/forearm_r children at the elbows;
## leg_l/leg_r pivot at the hips with shin_l/shin_r children at the knees.
## This script builds a target pose each frame and eases every joint
## towards it. Without the forearm and shin children it still works, just
## stiffer.
##
## Animation pass (22 Dec 2026): climbing moves are hand-over-hand reaches
## with the opposite foot stepping high, then a pull that lifts the body
## (ClimbPresenter moves the climber up the route during the pull, so the
## body surges and pauses instead of gliding). A slip, a fall, a sit on a
## rest ledge, a summit celebration, a stumble at the top for a missed
## points target and a dazed "sent down" pose on the ground are their own
## states. Swap for an AnimationPlayer once a rigged climber exists; the
## presenter only calls set_state() and drive().
##
## Joint angles (radians, in the climber's own space, which faces +Z):
##   arm.x      0 hanging, negative swings forwards and up (-PI = straight up)
##   arm.z      outwards for the left arm (mirrored for the right)
##   forearm.x  0 straight, negative bends the elbow
##   leg.x      negative lifts the thigh forwards
##   shin.x     positive bends the knee
##   body.x     positive leans in (towards the wall), negative leans back
##   head.x     negative looks up, positive looks down

enum State {
	IDLE,       ## on the ground before a climb: chalks up, looks at the route
	CLIMB,      ## a climbing move (drive: phase in moves)
	REACH,      ## a big move on a difficult beat (drive: phase 0 to 1)
	SLIP,       ## a foot pops, hangs off one hand, scrambles back (drive)
	REST,       ## sits on a rest ledge, shakes out, chalks up (time)
	FALL,       ## peels off and flails (time)
	CELEBRATE,  ## topped out: jump, arms in a V, fist pump (time)
	HANG,       ## on the wall between moves: breathes, shakes out a hand (time)
	TOP_SLIP,   ## missed the points target: stumbles at the top, gets up tired (time)
	DOWN,       ## after a fall: on his back, dazed, hand to his helmet (time)
	WALK,       ## walking: onto the top after the last pull (time), or out of the inn (drive: phase in strides)
	LOOK_UP,    ## standing, thumbs under his pack straps, looking up at the mountain (time)
}

## How quickly joints catch up with the pose (higher is snappier).
@export var blend_rate: float = 14.0
## Climbing cycles per second for set_state(CLIMB) without drive().
@export var cycle_rate: float = 0.8

var state: State = State.IDLE
var speed_scale: float = 1.0
## Which hand leads the move being driven: 1 left, -1 right.
var lead: int = 1
## A grander celebration (beat the target well, or the summit).
var grand: bool = false
## While walking, 0 to 1: his head tips up at the mountain (WalkOutFilm).
var look_up: float = 0.0
## Gives the rock's front (world z) at a world (x, y), or NAN where there is
## none: hands and feet go onto it (ClimbingEncounter sets it).
var wall_probe: Callable
## Where the hands and feet hold the rock (world), with the arm and leg IK.
var holds := ClimberHolds.new()
var _ik := {&"arm_l": 0.0, &"arm_r": 0.0, &"leg_l": 0.0, &"leg_r": 0.0}

var _model: Node3D
var _joints: Dictionary = {}  # StringName -> Node3D
var _time: float = 0.0
var _state_time: float = 0.0
var _phase: float = 0.0
var _driven: bool = false
var _snap: bool = true
## Each joint's rotation as the model was built (hold_still puts them back).
var _rest: Dictionary = {}

const JOINTS := [&"arm_l", &"arm_r", &"forearm_l", &"forearm_r", &"leg_l", &"leg_r", &"shin_l", &"shin_r", &"body", &"head"]

# Arm poses for the lead hand (arm rotation, forearm bend).
const ARM_LOW := Vector3(-2.15, 0.0, 0.32)  ## a hold at head height, elbow bent
const FORE_LOW := -1.45
const ARM_HIGH := Vector3(-2.95, 0.0, 0.18)  ## reaching for the next hold
const FORE_HIGH := -0.15
const LEG_STAND := Vector3(-0.42, 0.0, 0.14)  ## a foot on a hold
const SHIN_STAND := 0.62
const LEG_STEP := Vector3(-1.45, 0.0, 0.22)   ## stepping high
const SHIN_STEP := 1.85
## Leg lengths for keeping the feet on the ground when the hips drop: hip
## to knee, and knee to the sole.
const THIGH := 0.36
const SHIN := 0.46
const HIP_H := 0.82
## Walking: how far the body travels in one cycle (a step with each foot)
## at the model's own scale, the share of a cycle each foot stands on the
## ground, and cycles a second when nothing drives the walk.
const WALK_STRIDE := 0.74
const WALK_STANCE := 0.62
const WALK_RATE := 1.4
## On the wall his hips sit this much lower (knees bent), so both feet can
## stand on holds a little apart in height.
const WALL_HIPS := -0.16


func _ready() -> void:
	for n in get_children():
		if n is Node3D:
			_model = n
			break
	for j in JOINTS:
		_joints[j] = find_child(String(j), true, false) as Node3D
	if _joints[&"arm_l"] == null or _joints[&"leg_l"] == null:
		push_warning("ClimberAnimator: limb nodes not found; is the climber model a child?")
	# The model's parts are all siblings; hang the arms, head and pack off
	# the body so leaning the body carries the shoulders with it.
	var body: Node3D = _joints[&"body"]
	if body != null:
		for part in [&"arm_l", &"arm_r", &"head", &"backpack"]:
			var n := find_child(String(part), true, false) as Node3D
			if n == null or n.get_parent() != body.get_parent():
				continue
			# Siblings: the part's place relative to the body is a plain
			# transform product, so this works before entering the tree.
			var local := body.transform.affine_inverse() * n.transform
			n.owner = null
			n.get_parent().remove_child(n)
			body.add_child(n)
			n.transform = local
	for j in JOINTS:
		if _joints[j] != null:
			_rest[j] = (_joints[j] as Node3D).rotation


## Stands him as the model was built and stops animating (the route map,
## where he only moves for the walk from the inn). [method wake] starts again.
func hold_still() -> void:
	set_process(false)
	for j in _rest:
		(_joints[j] as Node3D).rotation = _rest[j]
	if _model:
		_model.position = Vector3.ZERO
	_snap = true


func wake() -> void:
	_snap = true
	set_process(true)


## A state that runs on its own clock (idle, hang, rest, celebrate, ...).
func set_state(new_state: State) -> void:
	if new_state != state or _driven:
		_state_time = 0.0
	if new_state != State.HANG:
		holds.reset()  # off the wall: new holds when he climbs again
	state = new_state
	_driven = false


## A state whose progress the presenter sets (climb moves, slips): [param
## phase] runs 0 to 1 (for CLIMB, 0 to the number of moves). With
## [param from_pos] and [param to_pos] (his feet line, world, where this
## move starts and ends) and a [param move_key] for the move, the hands and
## feet take new holds on the rock.
func drive(new_state: State, phase: float, p_lead: int = 1, from_pos: Vector3 = Vector3.INF, to_pos: Vector3 = Vector3.INF, move_key: int = 0) -> void:
	if new_state != state:
		_state_time = 0.0
	state = new_state
	_phase = phase
	lead = p_lead
	_driven = true
	if from_pos == Vector3.INF:
		return
	var u := 0.0
	var move_lead := p_lead
	match new_state:
		State.CLIMB:
			var m := floori(phase)
			u = phase - m
			move_lead = p_lead if posmod(m, 2) == 0 else -p_lead
		State.REACH:
			u = phase
		State.SLIP:
			if phase < 0.6:
				return
			u = (phase - 0.6) / 0.4
			move_lead = -p_lead
		_:
			return
	holds.begin_move(move_key, self, from_pos, to_pos, move_lead, wall_probe)
	holds.update(u)


## Seconds (at speed 1) since the state began.
func state_time() -> float:
	return _state_time


## Puts every joint straight onto the next pose (no easing), e.g. on a restart.
func snap_next_pose() -> void:
	_snap = true


func _process(delta: float) -> void:
	_time += delta * speed_scale
	_state_time += delta * speed_scale
	var pose := _pose_for_state()
	var w := 1.0 if _snap else 1.0 - exp(-blend_rate * maxf(speed_scale, 1.0) * delta)
	_snap = false
	for j in JOINTS:
		var node: Node3D = _joints[j]
		if node == null:
			continue
		var target: Vector3 = pose.get(j, Vector3.ZERO)
		node.rotation = Vector3(
			lerp_angle(node.rotation.x, target.x, w),
			lerp_angle(node.rotation.y, target.y, w),
			lerp_angle(node.rotation.z, target.z, w))
	if _model:
		_model.position = _model.position.lerp(pose.get(&"hips", Vector3.ZERO), w)
	_apply_holds(pose.get(&"ik", {}), w)


## Arms and legs that hold the rock reach for their holds (IK), eased in
## and out by [param ik] (limb -> 0 to 1) from the pose.
func _apply_holds(ik: Dictionary, w: float) -> void:
	if not is_inside_tree():
		return
	var any := false
	for limb in _ik:
		_ik[limb] = lerpf(_ik[limb], float(ik.get(limb, 0.0)), w)
		any = any or _ik[limb] > 0.001
	if not any:
		return
	if not holds.valid:
		holds.settle(self, wall_probe)
	for s in [1, -1]:
		var tag := "_l" if s > 0 else "_r"
		ClimberHolds.reach(self, _joints[StringName("arm" + tag)], _joints[StringName("forearm" + tag)], holds.hand[s],
				ClimberHolds.UPPER_ARM, ClimberHolds.FOREARM, Vector3(s * 0.9, -0.55, -0.35), false, _ik[StringName("arm" + tag)])
		_reach_leg(s, tag)


## Knees out to the side, the way climbers stand on the wall; if that puts
## a knee into the rock (the side of a ledge he is stepping up beside), it
## points at the wall or in under him instead.
const KNEE_POLES := [Vector3(1.0, 0.15, 0.05), Vector3(0.35, 0.1, 1.0), Vector3(-0.5, 0.2, 0.8)]


func _reach_leg(s: int, tag: String) -> void:
	var leg: Node3D = _joints[StringName("leg" + tag)]
	var shin: Node3D = _joints[StringName("shin" + tag)]
	var weight: float = _ik[StringName("leg" + tag)]
	if leg == null or shin == null:
		return
	var q := leg.quaternion
	var r := shin.rotation
	var best := 0
	var best_into := INF
	for i in KNEE_POLES.size():
		_leg_ik(leg, shin, q, r, s, i, weight)
		if not wall_probe.is_valid() or weight < 0.3:
			return
		var knee := shin.global_transform * Vector3(0, 0, 0.04)
		var front: float = wall_probe.call(knee.x, knee.y)
		# How far the knee is into the rock (the rock there far in front
		# of him is not his to touch).
		var into := 0.0 if is_nan(front) or front > knee.z + 0.8 else front - (knee.z - 0.07)
		if into <= 0.0:
			return
		if into < best_into:
			best_into = into
			best = i
	_leg_ik(leg, shin, q, r, s, best, weight)


func _leg_ik(leg: Node3D, shin: Node3D, q: Quaternion, r: Vector3, s: int, pole: int, weight: float) -> void:
	leg.quaternion = q
	shin.rotation = r
	var p: Vector3 = KNEE_POLES[pole]
	ClimberHolds.reach(self, leg, shin, holds.foot[s], ClimberHolds.THIGH, ClimberHolds.SHIN, Vector3(s * p.x, p.y, p.z), true, weight)


# ---- Poses --------------------------------------------------------------------------

## Sets a left/right joint for [param side] (1 left, -1 right), mirroring
## the sideways angles for the right.
static func _side(p: Dictionary, joint: String, side: int, v: Vector3) -> void:
	p[StringName(joint + ("_l" if side > 0 else "_r"))] = Vector3(v.x, v.y * side, v.z * side)


static func _arm(p: Dictionary, side: int, arm: Vector3, fore: float) -> void:
	_side(p, "arm", side, arm)
	_side(p, "forearm", side, Vector3(minf(fore, 0.0), 0.0, 0.0))


static func _leg(p: Dictionary, side: int, leg: Vector3, shin: float) -> void:
	_side(p, "leg", side, leg)
	_side(p, "shin", side, Vector3(maxf(shin, 0.0), 0.0, 0.0))


## Bends one leg so its sole is on the ground [param fwd] metres in front of
## the hip (behind, if negative) while the hip is [param hip_h] up: two-bone
## IK in the leg's swing plane, the knee always bending forwards.
static func _plant(p: Dictionary, side: int, hip_h: float, fwd: float, spread: float = 0.1) -> void:
	var d := maxf(hip_h, 0.12)
	var reach := minf(sqrt(fwd * fwd + d * d), THIGH + SHIN - 0.001)
	var knee := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - reach * reach) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	var at_hip := acos(clampf((THIGH * THIGH + reach * reach - SHIN * SHIN) / (2.0 * THIGH * reach), -1.0, 1.0))
	_leg(p, side, Vector3(-(atan2(fwd, d) + at_hip), 0, spread), knee)


## Both feet planted under the hips in [param p] (after its hips are set).
static func _plant_both(p: Dictionary, fwd_l: float = 0.0, fwd_r: float = 0.0) -> void:
	var hips: Vector3 = p.get(&"hips", Vector3.ZERO)
	_plant(p, 1, HIP_H + hips.y, fwd_l - hips.z)
	_plant(p, -1, HIP_H + hips.y, fwd_r - hips.z)


static func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _pose_for_state() -> Dictionary:
	match state:
		State.CLIMB:
			var ph := _phase if _driven else _time * cycle_rate * 2.0
			var m := floori(ph)
			var side := lead if posmod(m, 2) == 0 else -lead
			return _on_holds(move_pose(ph - m, side, false), 1.0 if _driven else 0.0)
		State.REACH:
			var ph := _phase if _driven else fmod(_time * cycle_rate, 1.0)
			return _on_holds(move_pose(ph, lead, true), 1.0 if _driven else 0.0)
		State.SLIP:
			var t := _phase if _driven else fmod(_time * 0.8, 1.0)
			var p := slip_pose(t, lead)
			if not _driven:
				return p
			if t >= 0.6:
				return _on_holds(p, 1.0)
			# Hanging off the lead hand; the rest flails.
			var tag := "_l" if lead > 0 else "_r"
			p[&"ik"] = {StringName("arm" + tag): 1.0}
			return p
		State.REST:
			return rest_pose(_state_time)
		State.FALL:
			return fall_pose(_state_time)
		State.CELEBRATE:
			return celebrate_pose(_state_time, grand)
		State.HANG:
			var p := hang_pose(_state_time)
			var out: float = p.get(&"shake_out", 0.0)
			var side: int = p.get(&"shake_side", 1)
			var ik := {&"arm_l": 1.0, &"arm_r": 1.0, &"leg_l": 1.0, &"leg_r": 1.0}
			ik[&"arm_l" if side > 0 else &"arm_r"] = 1.0 - out
			p[&"ik"] = ik
			return p
		State.TOP_SLIP:
			return top_slip_pose(_state_time)
		State.DOWN:
			return down_pose(_state_time)
		State.WALK:
			# Driven (WalkOutFilm, the map): the phase is how far he has
			# walked, in strides, so the feet keep up with the ground.
			return walk_pose(_phase if _driven else _state_time * WALK_RATE, look_up)
		State.LOOK_UP:
			return look_up_pose(_state_time)
	return idle_pose(_state_time)


## [param p] with every arm and leg on its hold (weight [param w]).
static func _on_holds(p: Dictionary, w: float) -> Dictionary:
	p[&"ik"] = {&"arm_l": w, &"arm_r": w, &"leg_l": w, &"leg_r": w}
	return p


## Both hands on holds, feet on holds, breathing.
static func _wall_stance(p: Dictionary, t: float) -> void:
	var breathe := sin(t * 2.4)
	for s in [1, -1]:
		_arm(p, s, ARM_LOW + Vector3(-0.1, 0, 0), FORE_LOW + 0.25 + 0.04 * breathe)
		_leg(p, s, LEG_STAND, SHIN_STAND)
	p[&"body"] = Vector3(0.14 + 0.02 * breathe, 0, 0)
	p[&"head"] = Vector3(-0.3, 0, 0)
	p[&"hips"] = Vector3(0, WALL_HIPS + 0.01 * breathe, 0)


## One climbing move, [param u] 0 to 1: the lead hand reaches up while the
## opposite foot steps high (0 to 0.45), then the pull: the hand comes down
## to the chest as the stepping leg straightens and the body rises.
## ClimbPresenter.move_progress gives the matching height on the route.
static func move_pose(u: float, side: int, big: bool) -> Dictionary:
	var p := {}
	u = clampf(u, 0.0, 1.0)
	var reach := _ease(u / 0.45)
	var pull := _ease((u - 0.45) / 0.55)
	var high := ARM_HIGH + (Vector3(-0.15, 0, -0.08) if big else Vector3.ZERO)
	# Lead hand: up to the next hold, then pull it down to the chest.
	var lead_arm := ARM_LOW.lerp(high, reach) if u < 0.45 else high.lerp(ARM_LOW, pull)
	var lead_fore := lerpf(FORE_LOW, FORE_HIGH, reach) if u < 0.45 else lerpf(FORE_HIGH, FORE_LOW, pull)
	_arm(p, side, lead_arm, lead_fore)
	# Trailing hand holds on and presses as the body comes up.
	var press := sin(pull * PI)
	_arm(p, -side, ARM_LOW + Vector3(0.12 * press, 0, 0.04), FORE_LOW + 0.2 - 0.25 * press)
	# Opposite foot steps high, then pushes; the other foot follows a little.
	var step := reach if u < 0.45 else 1.0 - pull
	var big_step := 1.15 if big else 1.0
	_leg(p, -side, LEG_STAND.lerp(LEG_STEP * Vector3(big_step, 1, 1), step), lerpf(SHIN_STAND, SHIN_STEP * big_step, step))
	_leg(p, side, LEG_STAND + Vector3(-0.25 * press, 0, 0), SHIN_STAND + 0.45 * press)
	# Body: lean back to look at the hold, then in on the pull; sway to the
	# reaching side, hips over the stepping foot.
	var look := reach * (1.0 - pull)
	p[&"body"] = Vector3(0.12 - 0.08 * look + 0.16 * press, 0.1 * side * look, 0.07 * side * look)
	p[&"head"] = Vector3(-0.15 - 0.4 * look, 0.25 * side * look, 0.0)
	var sink := (0.1 if big else 0.04) * look
	var hop := (0.07 if big else 0.0) * sin(pull * PI)
	p[&"hips"] = Vector3(-0.07 * side * press, WALL_HIPS - sink + hop, 0.0)
	return p


## A slip, [param t] 0 to 1: the foot pops (0 to 0.15), he hangs off the
## lead hand with the legs scrabbling (to 0.55), then finds the holds again
## and finishes with a quick move (0.6 to 1).
static func slip_pose(t: float, side: int) -> Dictionary:
	if t >= 0.6:
		return move_pose((t - 0.6) / 0.4, -side, false)
	var p := {}
	var pop := _ease(t / 0.15)
	var hang := clampf((t - 0.15) / 0.4, 0.0, 1.0)
	var regrab := _ease((t - 0.42) / 0.18)
	var kick := sin(t * 70.0) * (1.0 - regrab)
	# Holding on: the lead arm straightens overhead.
	_arm(p, side, ARM_LOW.lerp(Vector3(-3.0, 0, 0.12), pop), lerpf(FORE_LOW, -0.05, pop))
	# The other hand comes off, flails, then reaches back for the rock.
	var flail := Vector3(-1.5 + 0.35 * sin(t * 40.0), 0, 1.05)
	_arm(p, -side, ARM_LOW.lerp(flail, pop).lerp(ARM_LOW, regrab), lerpf(lerpf(FORE_LOW, -0.4, pop), FORE_LOW, regrab))
	# Feet off: one kicks out, both scrabble for the wall.
	_leg(p, -side, LEG_STAND.lerp(Vector3(0.3, 0, 0.35), pop).lerp(LEG_STAND, regrab) + Vector3(0.35 * kick, 0, 0), lerpf(0.15, SHIN_STAND, regrab) + 0.4 * maxf(kick, 0.0))
	_leg(p, side, LEG_STAND.lerp(Vector3(-0.1, 0, 0.18), pop).lerp(LEG_STAND, regrab) - Vector3(0.35 * kick, 0, 0), lerpf(0.4, SHIN_STAND, regrab) + 0.4 * maxf(-kick, 0.0))
	var swing := sin(hang * PI * 2.5) * (1.0 - hang) * 0.22 * pop
	p[&"body"] = Vector3(lerpf(0.12, -0.18, pop) * (1.0 - regrab) + 0.12 * regrab, 0, swing + 0.12 * side * pop * (1.0 - regrab))
	p[&"head"] = Vector3(lerpf(-0.3, 0.5, pop) * (1.0 - regrab) - 0.3 * regrab, -0.2 * side * pop, 0)
	p[&"hips"] = Vector3(0.05 * side * pop * (1.0 - regrab), 0, 0)
	return p


## Peeling off and falling: arms fly up, then windmill; legs pedal.
static func fall_pose(t: float) -> Dictionary:
	var p := {}
	var peel := _ease(t / 0.2)
	var k := t * 13.0
	for s in [1, -1]:
		var windmill := sin(k + (0.0 if s > 0 else PI)) * peel
		_arm(p, s, ARM_LOW.lerp(Vector3(-2.6 + 0.9 * windmill, 0, 0.95), peel), lerpf(FORE_LOW, -0.35 + 0.3 * windmill, peel))
		var pedal := sin(k * 0.8 + (0.0 if s > 0 else PI)) * peel
		_leg(p, s, LEG_STAND.lerp(Vector3(-0.55 + 0.45 * pedal, 0, 0.38), peel), lerpf(SHIN_STAND, 0.9 + 0.6 * pedal, peel))
	p[&"body"] = Vector3(-0.35 * peel, 0, 0.1 * sin(k * 0.5) * peel)
	p[&"head"] = Vector3(-0.5 * peel, 0, 0)
	return p


## On the ground after a fall (ClimbPresenter lays him on his back): still
## for a beat, then the head lolls and a hand comes up to the helmet.
static func down_pose(t: float) -> Dictionary:
	var p := {}
	var stir := _ease((t - 0.6) / 0.8)
	_arm(p, 1, Vector3(-0.35, 0, 0.95).lerp(Vector3(-2.7, 0, 0.35), stir), lerpf(-0.2, -2.1, stir))
	_arm(p, -1, Vector3(-0.3, 0, 1.05), -0.3)
	_leg(p, 1, Vector3(-0.5, 0, 0.18), 0.85)
	_leg(p, -1, Vector3(-0.15, 0, 0.25), 0.25)
	p[&"body"] = Vector3.ZERO
	p[&"head"] = Vector3(-0.2, 0.35 * sin(t * 1.6) * stir, 0.0)
	return p


## Standing at the foot of the route: looks up at it, now and then dips a
## hand in the chalk bag and rubs the chalk in.
static func idle_pose(t: float) -> Dictionary:
	var p := {}
	var breathe := sin(t * 2.0)
	var cycle := fmod(t, 4.0)
	var side := 1 if posmod(floori(t / 4.0), 2) == 0 else -1
	var dip := _ease((cycle - 1.2) / 0.35) * (1.0 - _ease((cycle - 2.0) / 0.3))
	var rub := _ease((cycle - 2.1) / 0.3) * (1.0 - _ease((cycle - 3.2) / 0.3))
	for s in [1, -1]:
		var arm := Vector3(-0.18, 0, 0.12)
		var fore := -0.35
		if s == side:
			arm = arm.lerp(Vector3(0.55, 0, 0.12), dip)
			fore = lerpf(fore, -1.5, dip)
		arm = arm.lerp(Vector3(-0.95, 0, -0.12), rub)
		fore = lerpf(fore, -1.25 + 0.15 * sin(t * 22.0), rub)
		_arm(p, s, arm, fore)
		_leg(p, s, Vector3(0.0, 0, 0.06), 0.05)
	p[&"body"] = Vector3(-0.04 + 0.015 * breathe + 0.1 * rub, 0.12 * side * dip, 0)
	p[&"head"] = Vector3(lerpf(-0.45, 0.2, maxf(dip, rub)), 0.15 * sin(t * 0.7), 0)
	p[&"hips"] = Vector3(0, 0.008 * breathe, 0)
	return p


## On the wall waiting (decision windows, after a move): breathing, and
## every few seconds one hand comes off to shake out.
static func hang_pose(t: float) -> Dictionary:
	var p := {}
	_wall_stance(p, t)
	var cycle := fmod(t, 3.4)
	var side := 1 if posmod(floori(t / 3.4), 2) == 0 else -1
	var out := _ease((cycle - 1.4) / 0.3) * (1.0 - _ease((cycle - 2.6) / 0.3))
	var shake := sin(t * 32.0) * 0.25 * out
	_arm(p, side, (ARM_LOW + Vector3(-0.1, 0, 0)).lerp(Vector3(-0.35 + shake, 0, 0.3), out), lerpf(FORE_LOW + 0.25, -0.2 + shake, out))
	p[&"body"] = Vector3(0.14 - 0.06 * out, 0, 0.06 * -side * out)
	p[&"head"] = Vector3(lerpf(-0.3, 0.15, out), 0.3 * side * out, 0)
	p[&"shake_out"] = out
	p[&"shake_side"] = side
	return p


## Sitting on a rest ledge, facing out (ClimbPresenter turns him round):
## legs over the edge, shakes out each arm, chalks up, breathes out.
static func rest_pose(t: float) -> Dictionary:
	var p := {}
	var sit := _ease(t / 0.35)
	var breathe := sin(t * 1.8)
	var shake_l := _ease((t - 0.35) / 0.15) * (1.0 - _ease((t - 0.75) / 0.15))
	var shake_r := _ease((t - 0.75) / 0.15) * (1.0 - _ease((t - 1.15) / 0.15))
	var chalk := _ease((t - 1.15) / 0.15) * (1.0 - _ease((t - 1.45) / 0.15))
	for s in [1, -1]:
		var shaking := shake_l if s > 0 else shake_r
		var wobble := sin(t * 30.0 + s) * 0.25 * shaking
		# Hands on the ledge beside the hips, or out shaking, or at the chalk bag.
		var arm := Vector3(0.25, 0, 0.32).lerp(Vector3(-1.2 + wobble, 0, 0.45), shaking)
		var fore := lerpf(-0.25, -0.15 + wobble, shaking)
		if s < 0:
			arm = arm.lerp(Vector3(0.6, 0, 0.1), chalk)
			fore = lerpf(fore, -1.5, chalk)
		_arm(p, s, Vector3(-0.2, 0, 0.12).lerp(arm, sit), lerpf(-0.3, fore, sit))
		# Thighs on the ledge, shins over the edge, swinging a little.
		var swing := 0.15 * sin(t * 2.2 + (0.0 if s > 0 else 1.7)) * sit
		_leg(p, s, Vector3(0, 0, 0.08).lerp(Vector3(-1.5, 0, 0.12), sit), lerpf(0.05, 1.35 + swing, sit))
	p[&"body"] = Vector3(lerpf(0.0, -0.12 + 0.03 * breathe, sit), 0, 0)
	p[&"head"] = Vector3(lerpf(-0.2, 0.05 * breathe, sit), 0.35 * sin(t * 0.9) * sit, 0)
	# Shuffles forward to the ledge's lip so the legs hang over it.
	p[&"hips"] = Vector3(0, -0.72 * sit, 0.32 * sit)
	return p


## Topped out: a crouch, a jump with the arms flung up in a V, a landing,
## two fist pumps, then the V held with a sway. [param big]: a second jump.
static func celebrate_pose(t: float, big: bool) -> Dictionary:
	var p := {}
	var jumps := 2 if big else 1
	var jump_len := 0.55
	var after := t - jump_len * jumps
	var v_arm := Vector3(-2.75, 0, 0.72)
	if after < 0.0:
		var u := fmod(t, jump_len) / jump_len
		var crouch := _ease(u / 0.3) * (1.0 - _ease((u - 0.3) / 0.12)) + 0.5 * _ease((u - 0.82) / 0.1) * (1.0 - _ease((u - 0.92) / 0.08))
		var air := clampf((u - 0.35) / 0.48, 0.0, 1.0)
		var lift := sin(air * PI)
		var fling := _ease((u - 0.3) / 0.12)
		var first := t < jump_len
		for s in [1, -1]:
			var arm := Vector3(-0.2, 0, 0.12).lerp(Vector3(0.45, 0, 0.15), crouch) if first else v_arm
			_arm(p, s, arm.lerp(v_arm, fling), lerpf(-0.35, -0.1, fling))
		p[&"body"] = Vector3(0.35 * crouch - 0.12 * lift, 0, 0)
		p[&"head"] = Vector3(0.15 * crouch - 0.35 * lift, 0, 0)
		var hips_y := -0.22 * crouch + 0.38 * lift
		p[&"hips"] = Vector3(0, hips_y, 0)
		if hips_y <= 0.0:
			_plant_both(p)  # feet stay on the ground through the crouch
		else:
			for s in [1, -1]:
				_leg(p, s, Vector3(-0.25 * lift, 0, 0.1), 0.45 * lift)  # a little tuck in the air
		return p
	var pump := maxf(sin(after * 14.0), 0.0) * (1.0 - _ease((after - 0.45) / 0.2))
	var sway := sin(after * 2.6)
	_arm(p, 1, v_arm + Vector3(0, 0, 0.08 * sway), -0.15)
	_arm(p, -1, v_arm.lerp(Vector3(-2.35, 0, 0.4), pump) + Vector3(0, 0, -0.08 * sway), lerpf(-0.15, -1.9, pump))
	p[&"body"] = Vector3(-0.1, 0, 0.06 * sway)
	p[&"head"] = Vector3(-0.3, 0.25 * sin(after * 0.8), 0.05 * sway)
	p[&"hips"] = Vector3(0.03 * sway, -0.02, 0)
	_plant_both(p, 0.02, -0.02)
	return p


## Missed the points target: a foot slides on the top, he lands on his
## hands and a knee, gets up and stands bent over, hands on his knees,
## puffing; later a small, tired fist.
static func top_slip_pose(t: float) -> Dictionary:
	var p := {}
	var fall := _ease(t / 0.18)
	var up := _ease((t - 0.7) / 0.35)
	var down := fall * (1.0 - up)
	var puff := sin(t * 5.0)
	var fist := _ease((t - 1.9) / 0.25) * (1.0 - _ease((t - 2.8) / 0.25))
	for s in [1, -1]:
		var tired := Vector3(-0.95, 0, 0.2)
		var arm := Vector3(-0.2, 0, 0.12).lerp(Vector3(-1.35, 0, 0.42), down).lerp(tired, up)
		var fore := lerpf(lerpf(-0.3, -0.25, down), -0.55, up)
		if s < 0:
			arm = arm.lerp(Vector3(-2.3, 0, 0.35), fist)
			fore = lerpf(fore, -1.9, fist)
		_arm(p, s, arm, fore)
	p[&"body"] = Vector3(lerpf(0.65 * down, 0.55 - 0.3 * fist, up) + 0.03 * puff * up, 0, 0)
	p[&"head"] = Vector3(0.4 * down + up * (0.1 - 0.4 * fist), 0, 0)
	var hips_y := -0.42 * down - up * (0.14 + 0.015 * puff) * (1.0 - 0.6 * fist)
	p[&"hips"] = Vector3(0, hips_y, 0)
	# Feet stay on the ground: the front foot planted ahead, the sliding
	# foot sweeping back until that knee is down; then both feet under him.
	var h := HIP_H + hips_y
	var planted := {}
	_plant(planted, -1, h, 0.35 * down + 0.1 * up)
	_plant(planted, 1, h, -0.45 * down + 0.06 * up)
	p.merge(planted, true)
	if down > 0.01:
		# The back knee on the ground: thigh straight down, shin flat behind.
		var kneel := {}
		_leg(kneel, 1, Vector3(-0.12, 0, 0.12), 1.5)
		for j in [&"leg_l", &"shin_l"]:
			p[j] = (p[j] as Vector3).lerp(kneel[j], clampf((down - 0.5) * 2.0, 0.0, 1.0))
	return p


## Walking (the top-out, and the walk out of the Sent-Down Inn at the start
## of a run, WalkOutFilm). A real gait (walk pass, 24 Dec 2026): each foot
## stays put on the ground for most of its stride while the body passes over
## it (so the feet don't slide when the body moves at
## [constant WALK_STRIDE] per cycle), then swings through with the knee
## lifting. The hips dip as a foot lands and rise over the standing leg,
## the arms swing against the legs with a little bend, the shoulders turn
## with them and the head stays steady. [param t] is in walk cycles (one
## step with each foot); [param look_up] (0 to 1) tips his head up at the
## mountain and slows the swing.
static func walk_pose(t: float, look_up: float = 0.0) -> Dictionary:
	var p := {}
	var bob := 0.0
	for s in [1, -1]:
		# Each foot's own place in its stride: 0 lands, STANCE lifts off.
		var u := fposmod(t + (0.0 if s > 0 else 0.5), 1.0)
		var fwd: float
		var lift := 0.0
		if u < WALK_STANCE:
			# On the ground: from in front of the hip to behind it, at the body's speed.
			fwd = lerpf(0.5, -0.5, u / WALK_STANCE) * WALK_STRIDE * WALK_STANCE
		else:
			var v := (u - WALK_STANCE) / (1.0 - WALK_STANCE)
			fwd = lerpf(-0.5, 0.5, _ease(v)) * WALK_STRIDE * WALK_STANCE
			lift = sin(v * PI) * 0.09
		# Over the standing foot the hips ride highest.
		if u < WALK_STANCE:
			bob = maxf(bob, sin(u / WALK_STANCE * PI))
		p[&"_fwd" + str(s)] = fwd
		p[&"_lift" + str(s)] = lift
	var hips_y := -0.035 + 0.025 * bob
	p[&"hips"] = Vector3(0, hips_y, 0)
	var h := HIP_H + hips_y
	for s in [1, -1]:
		_plant(p, s, h - float(p[&"_lift" + str(s)]), float(p[&"_fwd" + str(s)]), 0.08)
		p.erase(&"_fwd" + str(s))
		p.erase(&"_lift" + str(s))
	# Arms swing against the legs (the left arm with the right leg).
	var swing := sin(t * TAU) * lerpf(1.0, 0.4, look_up)
	for s in [1, -1]:
		var a := -swing * float(s)
		_arm(p, s, Vector3(0.32 * a - 0.05, 0, 0.1), -0.25 - 0.3 * maxf(-a, 0.0))
	p[&"body"] = Vector3(lerpf(0.07, -0.04, look_up), 0.07 * swing, 0.02 * sin(t * TAU))
	p[&"head"] = Vector3(lerpf(-0.06, -0.55, look_up), -0.06 * swing, 0)
	return p


## Standing still and looking up at the mountain (the end of the walk out
## of the inn): weight on one leg, both thumbs hooked under the pack's
## straps, a breath, and the head tipped up.
static func look_up_pose(t: float) -> Dictionary:
	var p := {}
	var breathe := sin(t * 2.0)
	var hitch := _ease(t / 0.5)
	p[&"hips"] = Vector3(0.015, -0.01 + 0.006 * breathe, 0)
	_plant_both(p, 0.1, -0.08)
	for s in [1, -1]:
		# Thumbs under the shoulder straps, elbows out.
		_arm(p, s, Vector3(-0.2, 0, 0.12).lerp(Vector3(-0.75, 0, 0.42), hitch), lerpf(-0.3, -2.15, hitch))
	p[&"body"] = Vector3(-0.06 + 0.015 * breathe, 0, 0.02)
	p[&"head"] = Vector3(lerpf(-0.2, -0.6, _ease((t - 0.2) / 0.6)), 0.08 * sin(t * 0.6), 0)
	return p
