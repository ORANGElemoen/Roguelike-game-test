class_name ClimberLimbIK
extends SkeletonModifier3D
## Puts the climber's hands and feet on real holds in the rock while he climbs.
##
## Each limb keeps a planted hold in world space. As the body moves up the route a limb that
## runs out of reach lets go and steps to a new hold, chosen by probing the actual rock near
## where the body wants it: ledge tops and protruding edges for the feet, edges and lips for
## the hands. Two-bone IK then bends arms and legs onto the holds. Hands never both step at
## once, nor do feet, so there is always something holding him on.
##
## The baked animation still drives the torso, head and pack; this only overrides the limbs,
## blended in and out by [member climbing]. Presentation only.

const SWING_TIME := 0.3
const HAND_REACH := 0.5       # steps once the arm is this stretched
const FOOT_REACH := 0.76
const FOOT_RAISE_LIMIT := 0.3 # steps when the foot is higher than this under the hip (knee too bent)
const HAND_DROP_LIMIT := 0.5  # steps when the hand is lower than this under the shoulder
const GRID_X := [-0.12, 0.0, 0.12]
const GRID_Y := [-0.2, -0.07, 0.07, 0.2]

## A limb let go of its hold / planted on a new one (the presenter turns these into weight shifts).
signal limb_lifted(is_hand: bool)
signal limb_planted(is_hand: bool, at: Vector3)

## Set by ClimberAnimator: true while climbing, reaching or resting on the wall.
var climbing: bool = false

## The pack swings on its straps: a spring driven by how the body accelerates.
var _pack_angle := 0.0
var _pack_vel := 0.0
var _body_vel := Vector3.ZERO

var _w: float = 0.0
var _prev_pos: Vector3
var _have_prev := false
var _dir := Vector2(0, 1)
var _limbs: Array = []
var _space: PhysicsDirectSpaceState3D
var _prev_pack_pos := Vector3.ZERO
var _have_pack_prev := false


func _init() -> void:
	name = "ClimberLimbIK"
	for sx in [1, -1]:
		var s := "L" if sx > 0 else "R"
		_limbs.append(_make_limb(true, sx, ["upper_arm." + s, "forearm." + s, "hand." + s]))
		_limbs.append(_make_limb(false, sx, ["thigh." + s, "shin." + s, "foot." + s]))


static func _make_limb(is_hand: bool, sx: int, bones: Array) -> Dictionary:
	return {"hand": is_hand, "sx": sx, "bones": bones, "idx": [], "has": false, "swing": false, "t": 0.0,
		"pos": Vector3.ZERO, "nrm": Vector3(0, 0, 1), "from": Vector3.ZERO, "to": Vector3.ZERO,
		"to_nrm": Vector3(0, 0, 1), "ledge": false, "l1": 0.0, "l2": 0.0}


func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or not skel.is_inside_tree():
		return
	_swing_pack(skel, delta)
	_w = move_toward(_w, 1.0 if climbing else 0.0, delta * 4.0)
	if _w <= 0.001:
		for L in _limbs:
			L.has = false
			L.swing = false
		_have_prev = false
		return
	if _limbs[0].idx.is_empty() and not _bind(skel):
		return
	_space = skel.get_world_3d().direct_space_state
	var to_world := skel.global_transform
	var to_skel := to_world.affine_inverse()
	_track_direction(to_world.origin, delta)

	var swinging_hands := 0
	var swinging_feet := 0
	for L in _limbs:
		if L.swing:
			if L.hand:
				swinging_hands += 1
			else:
				swinging_feet += 1
	for L in _limbs:
		var root_w: Vector3 = to_world * skel.get_bone_global_pose(L.idx[0]).origin
		_update_hold(L, root_w, delta, swinging_hands, swinging_feet)
		if L.swing and not L.get("counted", false):
			L.counted = true
			if L.hand:
				swinging_hands += 1
			else:
				swinging_feet += 1
		elif not L.swing:
			L.counted = false
		_solve(skel, L, to_world, to_skel)


func _swing_pack(skel: Skeleton3D, delta: float) -> void:
	var i := skel.find_bone("pack")
	if i < 0 or delta <= 0.0:
		return
	var p := skel.global_transform.origin
	var vel := (p - _prev_pack_pos) / delta if _have_pack_prev else Vector3.ZERO
	var acc := (vel - _body_vel) / delta
	_body_vel = vel
	_prev_pack_pos = p
	_have_pack_prev = true
	# The pack lags behind sudden pushes and jerks; free fall (acceleration = -g) leaves it floating.
	var push := clampf(acc.y * 0.012, -0.35, 0.35)
	var kick := clampf(acc.z * 0.01, -0.2, 0.2)
	var target := -push + kick
	_pack_vel += (-70.0 * (_pack_angle - target) - 9.0 * _pack_vel) * delta
	_pack_angle = clampf(_pack_angle + _pack_vel * delta, -0.5, 0.5)
	var base := skel.get_bone_pose_rotation(i)
	skel.set_bone_pose_rotation(i, Quaternion(Vector3.RIGHT, _pack_angle) * base)


func _bind(skel: Skeleton3D) -> bool:
	for L in _limbs:
		L.idx = []
		for b in L.bones:
			var i := skel.find_bone(b)
			if i < 0:
				return false
			L.idx.append(i)
		var r0 := skel.get_bone_global_rest(L.idx[0]).origin
		var r1 := skel.get_bone_global_rest(L.idx[1]).origin
		var r2 := skel.get_bone_global_rest(L.idx[2]).origin
		L.l1 = r0.distance_to(r1)
		L.l2 = r1.distance_to(r2)
	return true


func _track_direction(pos: Vector3, delta: float) -> void:
	if _have_prev and delta > 0.0:
		var v := (pos - _prev_pos) / delta
		var vxy := Vector2(v.x, v.y)
		if vxy.length() > 0.2:
			_dir = _dir.lerp(vxy.normalized(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
	_prev_pos = pos
	_have_prev = true


# -- holds ------------------------------------------------------------------------------

func _ideal(L: Dictionary, root_w: Vector3) -> Vector3:
	# Mostly upwards; sideways reach is limited so arms and legs never splay out.
	var up := maxf(_dir.y, 0.35)
	var side := clampf(_dir.x, -1.0, 1.0)
	if L.hand:
		return root_w + Vector3(side * 0.2 + L.sx * 0.02, up * 0.42 + 0.05, 0)
	return root_w + Vector3(side * 0.16 - L.sx * 0.02, up * 0.3 - 0.6, 0)


func _update_hold(L: Dictionary, root_w: Vector3, delta: float, swinging_hands: int, swinging_feet: int) -> void:
	if not L.has:
		var h := _find_hold(L, _ideal(L, root_w))
		if h.is_empty():
			return
		L.pos = h.pos
		L.nrm = h.nrm
		L.ledge = h.ledge
		L.has = true
		L.swing = false
		return
	if L.swing:
		L.t += delta / SWING_TIME
		if L.t >= 1.0:
			L.swing = false
			L.pos = L.to
			L.nrm = L.to_nrm
			limb_planted.emit(L.hand, L.pos)
		return
	var reach: float = HAND_REACH if L.hand else FOOT_REACH
	var rel: Vector3 = L.pos - root_w
	var need := rel.length() > reach
	if L.hand and rel.y < -HAND_DROP_LIMIT:
		need = true
	if not L.hand and rel.y > -FOOT_RAISE_LIMIT:
		need = true
	if not need:
		return
	if L.hand and swinging_hands > 0:
		return
	if not L.hand and swinging_feet > 0:
		return
	var h := _find_hold(L, _ideal(L, root_w))
	if h.is_empty() or (h.pos as Vector3).distance_to(L.pos) < 0.06:
		return
	L.from = L.pos
	L.to = h.pos
	L.to_nrm = h.nrm
	L.ledge = h.ledge
	L.swing = true
	L.t = 0.0
	limb_lifted.emit(L.hand)


## Probes the rock around [param ideal] and returns {pos, nrm, ledge} for the best hold, or {}.
func _find_hold(L: Dictionary, ideal: Vector3) -> Dictionary:
	var samples: Array = []
	var zsum := 0.0
	for dx in GRID_X:
		for dy in GRID_Y:
			var x: float = ideal.x + dx
			var y: float = ideal.y + dy
			var hit := _ray(Vector3(x, y, ClimbSurface.RAY_FROM), Vector3(x, y, ClimbSurface.RAY_TO))
			if hit.is_empty():
				continue
			samples.append(hit)
			zsum += hit.position.z
	if samples.is_empty():
		return {}
	var base_z := zsum / samples.size()
	var best := {}
	var best_score := -INF
	for hit in samples:
		var p: Vector3 = hit.position
		var n: Vector3 = hit.normal
		if n.z < 0.0:
			n = -n
		var cand_pos := p + n * 0.035
		var cand_n := n
		var ledge := false
		# A ledge top in front of this spot: something flat to stand on or grab.
		var depth: float = 0.22 if not L.hand else 0.06
		var top := _ray(Vector3(p.x, p.y + 0.25, p.z + depth), Vector3(p.x, p.y - 0.3, p.z + depth))
		if not top.is_empty() and top.normal.y > 0.6:
			ledge = true
			cand_pos = top.position
			cand_n = top.normal
		var score: float = (p.z - base_z) * 3.0 - Vector3(p.x, p.y, 0).distance_to(Vector3(ideal.x, ideal.y, 0)) * 1.4
		if ledge:
			score += 2.0 if not L.hand else 1.0
		score += maxf(n.y, 0.0) * 0.6
		if score > best_score:
			best_score = score
			best = {"pos": cand_pos, "nrm": cand_n, "ledge": ledge, "wall": p, "wall_n": n}
	if best.is_empty():
		return {}
	var pos: Vector3 = best.pos
	var nrm: Vector3 = best.nrm
	if not L.hand:
		# Ankle position: the sole rests on a ledge, or the toe smears on the wall.
		if best.ledge:
			pos = pos + Vector3(0, 0.1, 0)
		else:
			pos = (best.wall as Vector3) + (best.wall_n as Vector3) * 0.23
	return {"pos": pos, "nrm": nrm, "ledge": best.ledge}


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, ClimbSurface.LAYER_BIT)
	return _space.intersect_ray(q)


func _current_target(L: Dictionary) -> Vector3:
	if not L.swing:
		return L.pos
	var t := smoothstep(0.0, 1.0, clampf(L.t, 0.0, 1.0))
	var p: Vector3 = (L.from as Vector3).lerp(L.to, t)
	var arc := sin(PI * t) * (0.14 if L.hand else 0.2)
	return p + Vector3(0, 0.03 * sin(PI * t), arc)


# -- two-bone IK ----------------------------------------------------------------------------

func _solve(skel: Skeleton3D, L: Dictionary, to_world: Transform3D, to_skel: Transform3D) -> void:
	if not L.has:
		return
	var i0: int = L.idx[0]
	var i1: int = L.idx[1]
	var i2: int = L.idx[2]
	var o0 := skel.get_bone_pose_rotation(i0)
	var o1 := skel.get_bone_pose_rotation(i1)
	var o2 := skel.get_bone_pose_rotation(i2)
	var root := skel.get_bone_global_pose(i0).origin
	var target: Vector3 = to_skel * _current_target(L)
	var sx: float = L.sx
	var pole := Vector3(sx * 0.7, -0.7, -0.35) if L.hand else Vector3(sx * 0.12, 0.0, 1.0)
	var j := _two_bone(root, target, L.l1, L.l2, pole)
	var mid: Vector3 = j[0]
	var end: Vector3 = j[1]
	_aim(skel, i0, root, mid - root, o0)
	_aim(skel, i1, mid, end - mid, o1)
	var nrm: Vector3 = L.nrm
	var end_dir: Vector3
	if L.hand:
		var fd := (end - mid).normalized()
		var into := to_skel.basis * (-nrm)
		end_dir = (into * 0.65 + Vector3.UP * 0.2 + fd * 0.15).normalized()
	else:
		var fwd := to_skel.basis * Vector3(0, 0, -1)
		var wall_in := to_skel.basis * Vector3(-nrm.x, 0, -nrm.z)
		end_dir = (fwd * 0.5 + wall_in * 0.5 + Vector3(0, -0.12 if L.ledge else -0.3, 0)).normalized()
	_aim(skel, i2, end, end_dir, o2)


func _two_bone(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := target - root
	var dist := clampf(d.length(), absf(l1 - l2) + 0.0001, l1 + l2 - 0.0001)
	var dn := d.normalized() if d.length() > 0.000001 else Vector3.DOWN
	var a := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var p := pole - dn * pole.dot(dn)
	p = p.normalized() if p.length() > 0.000001 else Vector3(0, 0, 1)
	return [root + dn * a + p * h, root + dn * dist]


## Points bone [param i] along [param dir] from [param head] (minimal twist from its rest
## orientation) and blends the result with its animated rotation by the current weight.
func _aim(skel: Skeleton3D, i: int, head: Vector3, dir: Vector3, anim_rot: Quaternion) -> void:
	var rest := skel.get_bone_global_rest(i)
	var rest_y := rest.basis.y.normalized()
	var q := Quaternion(rest_y, dir.normalized())
	var g := Transform3D(Basis(q) * rest.basis, head)
	var parent := skel.get_bone_parent(i)
	var pg := skel.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var local := pg.affine_inverse() * g
	var rot := local.basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(i, anim_rot.slerp(rot, _w))
