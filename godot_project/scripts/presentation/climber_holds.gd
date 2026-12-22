class_name ClimberHolds
extends RefCounted
## Where the climber's hands and feet are on the rock, in the world, and
## the arm and leg IK that puts them there (clearance pass, 22 Dec 2026).
##
## On the wall each hand and foot holds a spot on the rock and stays there
## while his body moves; a move takes one hand up to a new hold and the
## opposite foot up to a new foothold, then the body rises past them.
## Holds sit on the rock's real surface (ClimberAnimator.wall_probe gives
## its depth), so hands touch the rock and never go into it. Presentation
## only.

## Hand and foot reach from the shoulder and hip: upper arm, forearm (to the
## middle of the glove), thigh, shin (to the ankle).
const UPPER_ARM := 0.263
const FOREARM := 0.33
const THIGH := 0.36
const SHIN := 0.375
## A new hand hold: how far out to the side and how high above his feet
## line where the move starts (as high as he can reach from there, with his
## hips low). Footholds: just out from under the hips, level with his feet
## line where the move ends (a high step), and the other foot follows up.
const HAND_X := 0.27
const HAND_Y := 1.66
const FOOT_X := 0.14
const FOOT_Y := -0.2
## The other foot follows up a little lower.
const TRAIL_Y := -0.28
## Glove and boot against the rock: the glove's middle stands this far
## out, and the ankle this far back from where the toe touches.
const GLOVE_OFF := 0.09
const ANKLE_BACK := 0.15
const ANKLE_UP := 0.08
## A palm flat on a top: the glove's middle this far above it.
const PALM_UP := 0.05
## With no rock behind (over the top), holds are on a plane this far in
## front of the feet line.
const PLANE := 0.42
## How far a moving hand or foot swings out from the rock on its way.
const ARC := 0.12

var valid := false
## Gives the top of a ledge or the ground (world y) under a world point,
## near its height, or NAN (ClimbingEncounter sets it).
static var floor_probe: Callable
## World positions: hands are the glove's middle, feet the ankle.
var hand := {1: Vector3.ZERO, -1: Vector3.ZERO}
var foot := {1: Vector3.ZERO, -1: Vector3.ZERO}

var _key: int = -2147483648
var _hand_from := Vector3.ZERO
var _hand_to := Vector3.ZERO
var _foot_from := Vector3.ZERO
var _foot_to := Vector3.ZERO
var _trail_from := Vector3.ZERO
var _trail_to := Vector3.ZERO
var _lead := 1
var _probe: Callable


func reset() -> void:
	valid = false
	_key = -2147483648


## Puts all four on the rock around where [param root] is now.
func settle(root: Node3D, probe: Callable) -> void:
	var f := _frame(root, (root.get_parent() as Node3D).global_position if root.get_parent() is Node3D else root.global_position)
	for s in [1, -1]:
		hand[s] = _on_rock(f, Vector3(s * HAND_X, 1.5, 0.0), probe, true)
		foot[s] = _on_rock(f, Vector3(s * FOOT_X, 0.0, 0.0), probe, false)
	valid = true


## Starts a move (once per [param key]): the [param lead] hand goes to a new
## hold above where the climber will be at [param to_pos] (world, his feet
## line), the opposite foot to a new foothold there.
func begin_move(key: int, root: Node3D, from_pos: Vector3, to_pos: Vector3, lead: int, probe: Callable) -> void:
	if key == _key:
		return
	_key = key
	_probe = probe
	if not valid:
		settle(root, probe)
	_lead = lead
	var start := _frame(root, from_pos)
	var f := _frame(root, to_pos)
	# A little variety in where the holds are, the same every time.
	var jx := (fposmod(sin(float(key) * 12.9898) * 43758.5453, 1.0) - 0.5) * 0.1
	var jy := fposmod(sin(float(key) * 78.233) * 12345.678, 1.0) * 0.08
	_hand_from = hand[lead]
	_hand_to = _on_rock(start, Vector3(lead * (HAND_X + jx), HAND_Y - jy, 0.0), probe, true)
	_foot_from = foot[-lead]
	_foot_to = _on_rock(f, Vector3(-lead * (FOOT_X + absf(jx)), FOOT_Y, 0.0), probe, false)
	_trail_from = foot[lead]
	_trail_to = _on_rock(f, Vector3(lead * FOOT_X, TRAIL_Y, 0.0), probe, false)


## Moves the travelling hand and foot for move progress [param u] (0 to 1):
## both travel during the reach, the first part of the move.
func update(u: float) -> void:
	if not valid:
		return
	var th := ClimberAnimator._ease(u / 0.42)
	var tf := ClimberAnimator._ease((u - 0.05) / 0.4)
	var tt := ClimberAnimator._ease((u - 0.72) / 0.26)
	# On the way, out round any bulge or ledge between the two holds.
	hand[_lead] = _clear(_arc(_hand_from, _hand_to, th), _probe, 0.05, GLOVE_OFF)
	foot[-_lead] = _clear(_arc(_foot_from, _foot_to, tf), _probe, 0.08, ANKLE_BACK)
	foot[_lead] = _clear(_arc(_trail_from, _trail_to, tt), _probe, 0.08, ANKLE_BACK)


static func _arc(a: Vector3, b: Vector3, t: float) -> Vector3:
	# Out from the rock (world +z) at the middle of the way.
	return a.lerp(b, t) + Vector3(0, 0, ARC * sin(t * PI))


## The climber's frame (his facing) with its origin moved to [param at].
static func _frame(root: Node3D, at: Vector3) -> Transform3D:
	var parent := root.get_parent() as Node3D
	var offset := root.global_position - parent.global_position if parent != null else Vector3.ZERO
	return Transform3D(root.global_transform.basis, at + offset)


## A hold at [param local] (in the climber's frame [param f], x out to his
## left, y up) pushed onto the rock in front of him: a glove's middle, or an
## ankle with its toe on the rock.
static func _on_rock(f: Transform3D, local: Vector3, probe: Callable, is_hand: bool) -> Vector3:
	var plane := f * Vector3(local.x, local.y, PLANE)
	var at := plane
	if probe.is_valid():
		# The rock's front around the spot (a glove or boot is not a point).
		var z := NAN
		for o: Vector2 in [Vector2.ZERO, Vector2(0.06, 0), Vector2(-0.06, 0), Vector2(0, 0.06), Vector2(0, -0.06)]:
			var zz: float = probe.call(plane.x + o.x, plane.y + o.y)
			if not is_nan(zz) and (is_nan(z) or zz > z):
				z = zz
		# Only rock within reach counts (not a face far behind or in front).
		if not is_nan(z) and absf(z - plane.z) < 0.45:
			at = Vector3(plane.x, plane.y, z)
	var out := f.basis * Vector3(0, 0, -1)  # away from the rock
	if is_hand:
		var glove := _clear(at + out * GLOVE_OFF, probe, 0.05, GLOVE_OFF)
		# Over the lip (or a ledge top at hand height): the palm goes flat
		# on top, not into it.
		if floor_probe.is_valid():
			var top: float = floor_probe.call(glove.x, glove.y, glove.z)
			if not is_nan(top) and glove.y < top + PALM_UP:
				glove.y = top + PALM_UP
				glove = _clear(glove, probe, 0.05, GLOVE_OFF)
		return glove
	var ankle := _clear(at + out * ANKLE_BACK + Vector3(0, ANKLE_UP, 0), probe, 0.08, ANKLE_BACK)
	# Never into a ledge or the ground: stand on it instead.
	if floor_probe.is_valid():
		var ground: float = floor_probe.call(ankle.x, ankle.y, ankle.z)
		if not is_nan(ground) and ankle.y < ground + ANKLE_UP + 0.02:
			ankle.y = ground + ANKLE_UP + 0.02
			# Higher up the rock may stand further out (or that was the
			# underside of a bulge): out of it again.
			ankle = _clear(ankle, probe, 0.08, ANKLE_BACK)
	return ankle


## [param p] moved out (world +z) until it stands at least [param gap] in
## front of the rock all around it ([param r]: how wide a glove or boot is),
## so a hold never ends up inside a bulge the first look missed.
static func _clear(p: Vector3, probe: Callable, r: float, gap: float) -> Vector3:
	if not probe.is_valid():
		return p
	var front := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var zz: float = probe.call(p.x + o.x, p.y + o.y)
		if not is_nan(zz):
			front = maxf(front, zz)
	if front > -INF and p.z < front + gap:
		p.z = front + gap
	return p


## Bends [param upper] and [param lower] (a shoulder or hip, then the elbow
## or knee) so the end reaches [param target] (world), the joint bending
## towards [param pole] (in the climber's frame). [param knee]: a knee bends
## backwards where an elbow bends forwards. [param weight] 0 leaves the
## pose as it is, 1 is all IK.
static func reach(root: Node3D, upper: Node3D, lower: Node3D, target: Vector3, l1: float, l2: float, pole: Vector3, knee: bool, weight: float) -> void:
	if upper == null or lower == null or weight <= 0.001:
		return
	var parent := upper.get_parent() as Node3D
	var to_root := _to_root(root, parent)
	var s := to_root * upper.position
	var t := root.to_local(target)
	var d := t - s
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.001)
	var dir := d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var a := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var pole_perp := pole - dir * pole.dot(dir)
	if pole_perp.length() < 0.0001:
		pole_perp = Vector3.BACK - dir * Vector3.BACK.dot(dir)
	pole_perp = pole_perp.normalized()
	var e := s + dir * a + pole_perp * h
	var end := s + dir * dist
	var y_axis := (s - e).normalized()  # the limb hangs along its -Y
	var bend := (end - e) - y_axis * (end - e).dot(y_axis)
	var z_axis := bend.normalized() if bend.length() > 0.0001 else pole_perp
	if knee:
		z_axis = -z_axis  # a knee's bend (positive) swings the shin to -Z
	var x_axis := y_axis.cross(z_axis).normalized()
	z_axis = x_axis.cross(y_axis).normalized()
	var want := Basis(x_axis, y_axis, z_axis)
	var parent_rot := to_root.basis.orthonormalized()
	var local := (parent_rot.inverse() * want).orthonormalized()
	var angle := (e - s).angle_to(end - e)
	var q := upper.quaternion.slerp(local.get_rotation_quaternion(), clampf(weight, 0.0, 1.0))
	upper.quaternion = q
	var bend_x := angle if knee else -angle
	lower.rotation = Vector3(lerp_angle(lower.rotation.x, bend_x, weight), lower.rotation.y * (1.0 - weight), lower.rotation.z * (1.0 - weight))


## [param n]'s transform in [param root]'s space.
static func _to_root(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf
