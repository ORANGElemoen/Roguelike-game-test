class_name ClimbPresenter
extends Node
## Plays back resolved beats: moves the climber along the route Path3D and
## sets animation states. It only READS BeatResolution results; the
## simulation has already decided everything before the animation starts.
##
## The climber starts at the route Path3D's first point. Beat i ends at the
## curve point listed in [member beat_end_points] (or point i + 1 if the list
## is empty), so a path can have extra shaping points between beats.

signal beat_animation_finished(resolution: BeatResolution)
## Emitted as each beat's animation starts (the audio times its sounds to it).
signal beat_started(resolution: BeatResolution)
## Emitted as something happens part-way through: &"slip" (a foot popped),
## &"fall" (he came off), &"land" (he hit the ground) and &"top_slip" (a
## stumble at the top for a missed target). [param resolution] is the
## beat's, or null at the end of a section.
signal moment(kind: StringName, resolution: BeatResolution)

@export var path: Path3D
@export var follow: PathFollow3D
@export var animator: ClimberAnimator
## Node that is offset for slips and falls (child of the PathFollow3D).
@export var climber_root: Node3D
## Curve point index where each beat ends. Empty = one point per beat.
@export var beat_end_points: PackedInt32Array = PackedInt32Array()
## Seconds per movement beat at speed 1.
@export var beat_duration: float = 1.2
## Seconds for a rest beat (mantle, turn, sit, stand) at speed 1.
@export var rest_duration: float = 2.2

var playback_speed: float = 1.0:
	set(value):
		playback_speed = maxf(value, 0.1)
		if animator:
			animator.speed_scale = playback_speed

var _tween: Tween


func reset_to_start() -> void:
	_kill_tween()
	_last_lead = -1
	follow.progress = 0.0
	climber_root.position = Vector3.ZERO
	climber_root.rotation = Vector3(0, PI, 0)
	animator.grand = false
	animator.set_state(ClimberAnimator.State.IDLE)
	animator.snap_next_pose()


func beat_count_on_path() -> int:
	if not beat_end_points.is_empty():
		return beat_end_points.size()
	return maxi(path.curve.point_count - 1, 0)


## Path progress where beat [param beat_index] ends (-1 = the start).
func offset_for_beat_end(beat_index: int) -> float:
	if beat_index < 0:
		return 0.0
	var point := beat_index + 1
	if not beat_end_points.is_empty():
		point = beat_end_points[clampi(beat_index, 0, beat_end_points.size() - 1)]
	return offset_for_point(point)


func offset_for_point(index: int) -> float:
	var curve := path.curve
	index = clampi(index, 0, curve.point_count - 1)
	return curve.get_closest_offset(curve.get_point_position(index))


## Animates one resolved beat. Await it.
##
## Animation pass (22 Dec 2026): a beat is one or more climbing moves. In
## each the climber reaches, then pulls, and only rises up the route on the
## pull ([method move_progress]), so the body surges and pauses. Slips,
## falls and rest ledges are timed so that [signal moment] fires as they
## happen (the camera shakes and Jeff speaks then); the audio's timings
## (slip at half the beat, the fall's rope whip just before) still match.
func play_beat(r: BeatResolution) -> void:
	var from := offset_for_beat_end(r.beat_index - 1)
	var to := offset_for_beat_end(r.beat_index)
	var d := (rest_duration if r.beat.is_rest() else beat_duration) / playback_speed
	var lead := _next_lead(r.beat_index, from, to)
	var walk_from := _walk_start(r.beat_index, from, to)
	beat_started.emit(r)
	_kill_tween()
	_tween = create_tween()
	match r.outcome:
		BeatResolution.Outcome.SUCCESS, BeatResolution.Outcome.PERFECT:
			var climb_to := to if walk_from < 0.0 else walk_from
			# As many hand-over-hand moves as the height needs (he can only
			# step and reach so far at a time); a hard beat takes its time.
			var moves := moves_for(from, climb_to)
			var climb_d := d * (1.0 + 0.25 * (moves - 2)) * (1.15 if r.beat.is_difficult else 1.0)
			if walk_from >= 0.0:
				climb_d *= 0.75
			_tween.tween_method(_drive_moves.bind(from, climb_to, moves, lead, ClimberAnimator.State.CLIMB), 0.0, 1.0, climb_d)
			_last_lead = lead if moves % 2 == 1 else -lead
			if walk_from >= 0.0:
				# Over the lip: walk in onto the top.
				_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.WALK))
				_tween.tween_property(follow, "progress", to, d * 0.25).from(walk_from)
		BeatResolution.Outcome.SLIP:
			var mid := lerpf(from, to, 0.45)
			_tween.tween_method(_drive_moves.bind(from, mid, moves_for(from, mid), lead, ClimberAnimator.State.CLIMB), 0.0, 1.0, d * 0.45)
			_tween.tween_callback(moment.emit.bind(&"slip", r))
			_tween.tween_method(_drive_slip.bind(mid, to, lead), 0.0, 1.0, d * 0.55)
			_last_lead = -lead
		BeatResolution.Outcome.FALL:
			var mid := lerpf(from, to, 0.4)
			_tween.tween_method(_drive_moves.bind(from, mid, 1, lead, ClimberAnimator.State.CLIMB), 0.0, 1.0, d * 0.45)
			_tween.tween_callback(_start_fall.bind(r))
			_tween.tween_method(_drive_fall.bind(0.0), 0.0, 1.0, d * 1.25)
			_tween.tween_callback(_land.bind(r))
		BeatResolution.Outcome.SAFE:
			# The longer way round: three steady moves, a bit slower.
			var safe_moves := maxi(3, moves_for(from, to))
			_tween.tween_method(_drive_moves.bind(from, to, safe_moves, lead, ClimberAnimator.State.CLIMB), 0.0, 1.0, d * 1.4)
			_last_lead = lead if safe_moves % 2 == 1 else -lead
		BeatResolution.Outcome.REST:
			# Mantle onto the ledge, turn round and sit with the legs over
			# the edge, then stand and face the wall again.
			_tween.tween_method(_drive_moves.bind(from, to, 1, lead, ClimberAnimator.State.CLIMB), 0.0, 1.0, d * 0.35)
			_last_lead = lead
			_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.REST))
			_tween.tween_property(climber_root, "rotation:y", REST_YAW, d * 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tween.tween_interval(d * 0.33)
			_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.HANG))
			_tween.tween_property(climber_root, "rotation:y", PI, d * 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_:
			_tween.tween_method(_drive_moves.bind(from, to, 2, lead, ClimberAnimator.State.CLIMB), 0.0, 1.0, d)
	await _tween.finished
	if r.outcome != BeatResolution.Outcome.FALL:
		animator.set_state(ClimberAnimator.State.HANG)
	beat_animation_finished.emit(r)


## The end of a section. [param completed]: he reached the top and passed.
## With [param result]: a missed points target is a stumble at the top (or,
## when it took the last Grip, a stumble and a fall); beating the target
## well is a bigger celebration. Await it.
func play_finish(completed: bool, result: EncounterResult = null, grand: bool = false) -> void:
	_kill_tween()
	_tween = create_tween()
	var missed := result != null and result.target_points > 0 and not result.target_met
	if completed:
		if missed:
			animator.set_state(ClimberAnimator.State.TOP_SLIP)
			moment.emit(&"top_slip", null)
			_tween.tween_property(climber_root, "rotation:y", FACE_CAMERA_YAW + 0.5, 0.4 / playback_speed).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tween.tween_interval(1.0 / playback_speed)
		else:
			animator.grand = grand or (result != null and result.target_ratio() >= 1.25)
			animator.set_state(ClimberAnimator.State.CELEBRATE)
			# Turn round to face the camera at the top.
			_tween.tween_property(climber_root, "rotation:y", FACE_CAMERA_YAW, 0.45 / playback_speed).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tween.tween_interval(0.75 / playback_speed)
	elif result != null and result.slip_grip_lost > 0 and animator.state != ClimberAnimator.State.DOWN:
		# The slip for a missed target took the last Grip: he stumbles at
		# the top, slides back over the edge and falls.
		animator.set_state(ClimberAnimator.State.TOP_SLIP)
		moment.emit(&"top_slip", null)
		_tween.tween_interval(0.35 / playback_speed)
		_tween.tween_callback(_start_fall.bind(null))
		_tween.tween_method(_drive_fall.bind(0.9), 0.0, 1.0, 1.4 / playback_speed)
		_tween.tween_callback(_land.bind(null))
		_tween.tween_interval(0.4 / playback_speed)
	else:
		_tween.tween_interval(1.0 / playback_speed)
	await _tween.finished


## Yaw (climber_root.rotation.y) facing the camera, and sitting on a ledge.
const FACE_CAMERA_YAW := 0.45
const REST_YAW := 0.25

## Progress through one climbing move ([param u] 0 to 1) as a share of the
## move's height: almost still while reaching, rising on the pull.
static func move_progress(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	# A little lift as the foot steps up, the rest on the pull.
	return 0.12 * smoothstep(0.0, 0.45, u) + 0.88 * smoothstep(0.35, 1.0, u)


## Height through [param moves] moves, [param t] 0 to 1 over them all.
static func moves_progress(t: float, moves: int) -> float:
	var total := clampf(t, 0.0, 1.0) * moves
	var m := mini(floori(total), moves - 1)
	return (m + move_progress(total - m)) / float(moves)


var _last_lead: int = -1


## The hand that leads this beat's first move: the other hand from the last
## move, unless the beat goes well to one side, when the hand on that side
## leads (he faces the wall, so moving to world +x is his right hand).
func _next_lead(beat_index: int, from: float, to: float) -> int:
	if beat_index == 0:
		_last_lead = -1
	var dx := path.curve.sample_baked(to).x - path.curve.sample_baked(from).x
	if absf(dx) > 0.45:
		return -1 if dx > 0.0 else 1
	return -_last_lead


## On the last beat, where the walk onto the top starts (the curve point
## before the end: the lip), or -1 when the beat has no such point.
func _walk_start(beat_index: int, from: float, to: float) -> float:
	if beat_index != beat_count_on_path() - 1 or beat_end_points.is_empty():
		return -1.0
	var end_point := beat_end_points[beat_index]
	var start_point := beat_end_points[beat_index - 1] if beat_index > 0 else 0
	if end_point - start_point < 2:
		return -1.0
	var lip := offset_for_point(end_point - 1)
	return lip if lip > from and lip < to else -1.0


func _drive_moves(t: float, from: float, to: float, moves: int, lead: int, state: ClimberAnimator.State) -> void:
	follow.progress = lerpf(from, to, moves_progress(t, moves))
	# Where this move starts and ends (his feet line, world), for the holds.
	var m := mini(floori(clampf(t, 0.0, 1.0) * moves), moves - 1)
	var a := _world_at(lerpf(from, to, float(m) / moves))
	var b := _world_at(lerpf(from, to, float(m + 1) / moves))
	var key := hash([snappedf(from, 0.001), snappedf(to, 0.001), m])
	if state == ClimberAnimator.State.REACH:
		animator.drive(state, t, lead, a, b, key)
	else:
		animator.drive(state, minf(t * moves, moves - 0.0001), lead, a, b, key)


## Climbing moves for the stretch of path [param from] to [param to]: one
## for each 0.6 m of height (at least one).
func moves_for(from: float, to: float) -> int:
	var rise := path.curve.sample_baked(to).y - path.curve.sample_baked(from).y
	return clampi(ceili(rise / 0.6), 1, 4)


## The climb path's point at [param offset], in the world.
func _world_at(offset: float) -> Vector3:
	return path.to_global(path.curve.sample_baked(offset))


## The slip after the first move: drop (the foot popped), hang, pull back
## up, then finish the beat with a quick move.
func _drive_slip(t: float, mid: float, to: float, lead: int) -> void:
	animator.drive(ClimberAnimator.State.SLIP, t, lead, _world_at(mid), _world_at(to), hash([snappedf(mid, 0.001), snappedf(to, 0.001), -1]))
	var drop := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.42, 0.62, t))
	var bounce := sin(clampf((t - 0.12) / 0.3, 0.0, 1.0) * PI * 2.0) * 0.05 * (1.0 - smoothstep(0.42, 0.62, t))
	climber_root.position.y = -0.42 * drop + bounce
	follow.progress = lerpf(mid, to, move_progress((t - 0.6) / 0.4))


var _fall_from: Vector3 = Vector3.ZERO
var _fall_yaw: float = PI


func _start_fall(r: BeatResolution) -> void:
	_fall_from = climber_root.position
	_fall_yaw = climber_root.rotation.y
	animator.set_state(ClimberAnimator.State.FALL)
	moment.emit(&"fall", r)


## [param t] 0 to 1: he pushes off the wall, tumbles backwards and drops to
## the ground (y = 0 in world), landing on his back. [param tip] 0 is a
## fall off the wall, up to 1 off the top (he drifts further out).
func _drive_fall(t: float, tip: float) -> void:
	var push := smoothstep(0.0, 0.18, t)
	var drop := clampf((t - 0.12) / 0.78, 0.0, 1.0)
	var land := smoothstep(0.9, 1.0, t)
	var height := follow.global_position.y + _fall_from.y  # how far he falls
	var ground := -follow.global_position.y + 0.12
	climber_root.position.y = lerpf(_fall_from.y + 0.15 * push * (1.0 - drop), ground, drop * drop)
	climber_root.position.z = _fall_from.z + 0.7 * push + (0.5 + 0.4 * tip) * drop
	climber_root.position.x = _fall_from.x
	# Tumble backwards (head away from the wall), then come to rest on his back.
	var spin := lerpf(0.0, -0.6, push) + -2.2 * drop * clampf(height / 6.0, 0.4, 1.0)
	climber_root.rotation.x = lerpf(spin, -1.5, land)
	climber_root.rotation.y = _fall_yaw
	climber_root.rotation.z = 0.25 * sin(drop * PI) * (1.0 - land)


func _land(r: BeatResolution) -> void:
	animator.set_state(ClimberAnimator.State.DOWN)
	moment.emit(&"land", r)


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
