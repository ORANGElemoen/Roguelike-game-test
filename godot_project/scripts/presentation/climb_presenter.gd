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

@export var path: Path3D
@export var follow: PathFollow3D
@export var animator: ClimberAnimator
## Node that is offset for slips and falls (child of the PathFollow3D).
@export var climber_root: Node3D
## Seconds per movement beat at speed 1.
## Curve point index where each beat ends. Empty = one point per beat.
@export var beat_end_points: PackedInt32Array = PackedInt32Array()
@export var beat_duration: float = 1.2
@export var rest_duration: float = 1.6

var playback_speed: float = 1.0:
	set(value):
		playback_speed = maxf(value, 0.1)
		if animator:
			animator.speed_scale = playback_speed

var _tween: Tween


func reset_to_start() -> void:
	_kill_tween()
	follow.progress = 0.0
	climber_root.position = Vector3.ZERO
	climber_root.rotation = Vector3(0, PI, 0)
	animator.set_state(ClimberAnimator.State.IDLE)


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
func play_beat(r: BeatResolution) -> void:
	var from := offset_for_beat_end(r.beat_index - 1)
	var to := offset_for_beat_end(r.beat_index)
	var d := (rest_duration if r.beat.is_rest() else beat_duration) / playback_speed
	beat_started.emit(r)
	_kill_tween()
	_tween = create_tween()
	match r.outcome:
		BeatResolution.Outcome.SUCCESS, BeatResolution.Outcome.PERFECT:
			animator.set_state(ClimberAnimator.State.REACH if r.beat.is_difficult else ClimberAnimator.State.CLIMB)
			_tween.tween_property(follow, "progress", to, d).from(from).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		BeatResolution.Outcome.SLIP:
			animator.set_state(ClimberAnimator.State.CLIMB)
			var mid := lerpf(from, to, 0.6)
			_tween.tween_property(follow, "progress", mid, d * 0.5).from(from)
			_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.SLIP))
			_tween.tween_property(climber_root, "position:y", -0.45, d * 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_tween.tween_interval(d * 0.25)
			_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.CLIMB))
			_tween.tween_property(climber_root, "position:y", 0.0, d * 0.3)
			_tween.tween_property(follow, "progress", to, d * 0.5)
		BeatResolution.Outcome.FALL:
			animator.set_state(ClimberAnimator.State.CLIMB)
			var mid := lerpf(from, to, 0.5)
			_tween.tween_property(follow, "progress", mid, d * 0.5).from(from)
			_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.FALL))
			_tween.tween_method(_fall_to_ground, 0.0, 1.0, d * 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		BeatResolution.Outcome.SAFE:
			# The longer way round: steady climbing, a bit slower.
			animator.set_state(ClimberAnimator.State.CLIMB)
			_tween.tween_property(follow, "progress", to, d * 1.4).from(from).set_trans(Tween.TRANS_SINE)
		BeatResolution.Outcome.REST:
			animator.set_state(ClimberAnimator.State.CLIMB)
			_tween.tween_property(follow, "progress", to, d * 0.5).from(from)
			_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.REST))
			_tween.tween_interval(d * 0.5)
		_:
			_tween.tween_property(follow, "progress", to, d).from(from)
	await _tween.finished
	beat_animation_finished.emit(r)


func play_finish(completed: bool) -> void:
	if completed:
		animator.set_state(ClimberAnimator.State.CELEBRATE)
		climber_root.rotation.y = 0.0  # turn to face the camera at the top
	_kill_tween()
	_tween = create_tween()
	_tween.tween_interval(1.0 / playback_speed)
	await _tween.finished


## t goes 0 → 1: drop from the current height to the ground (y = 0 in world).
func _fall_to_ground(t: float) -> void:
	var height := follow.global_position.y
	climber_root.position.y = -height * t
	climber_root.position.z = 0.6 * t
	climber_root.rotation.x = -1.2 * t


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
