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
## The climber came to rest after a fall.
signal fall_landed
## The climber hit something during a fall (speed in m/s), for sound and camera shake.
signal fall_impact(speed: float)
## A piece of falling rock or ice hit something (speed in m/s), for sound.
signal debris_knock(speed: float)
## Falling rock or ice reached the climber (the hazard hit), for camera shake.
signal debris_struck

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

## How far the climber's origin sits ahead of the rock face (his hands reach about this far).
const WALL_CLEARANCE := 0.4
## How quickly he eases in and out when the rock in front of him changes.
const WALL_FOLLOW := 5.0

## Gravity, m/s2. The climber's weight is real: climbing is effort against it, a slip drops him
## until his grip catches, and a fall is free fall that bounces off the wall and ledges.
const GRAVITY := 9.81
## How far his body hangs below its rest height while holding on (weight on the hands).
const HANG_SAG := 0.03
const SLIP_FREE_FALL := 0.2

var _tween: Tween
var _terrain: Node
## Spring-and-gravity motion of the body relative to the path (world axes, metres).
var _dyn := Vector3.ZERO
var _dyn_vel := Vector3.ZERO
var _slip_state := 0  # 0 none, 1 free fall, 2 caught by the grip
var _slip_t := 0.0
var _falling := false
var _settled := false
var _fall_vel := Vector3.ZERO
var _fall_angle := 0.0
var _fall_spin := 0.0
var _fall_t := 0.0
var _rest_t := 0.0
var _hooked := false
## The act (rock colours for falling rock and dust); set by the encounter.
var act: ActDefinition = null
## Before the first move he faces the camera and the camera is close, so his face shows.
var _intro := true
var _camera: FollowCamera
var _dust: ClimbDust
var _debris: FallingDebris
var _chalk_cooldown := 0.0
var _hidden_rocks: Array[Node] = []
var _collider_set: int = 0
var _wall_offset: float = 0.0


func reset_to_start() -> void:
	_kill_tween()
	_wall_offset = 0.0
	_dyn = Vector3.ZERO
	_dyn_vel = Vector3.ZERO
	_slip_state = 0
	_falling = false
	_settled = false
	_intro = true
	for rock in _hidden_rocks:
		if is_instance_valid(rock):
			(rock as Node3D).visible = true
	_hidden_rocks.clear()
	climber_root.rotation = Vector3.ZERO  # facing the camera
	_set_zoom(1.0)
	_apply_model_offset()
	follow.progress = 0.0
	climber_root.position = Vector3.ZERO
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
	if _intro:
		_intro = false
		await _turn_to_wall()
	var from := offset_for_beat_end(r.beat_index - 1)
	var to := offset_for_beat_end(r.beat_index)
	var d := (rest_duration if r.beat.is_rest() else beat_duration) / playback_speed
	beat_started.emit(r)
	_launch_debris(r, from, to)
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
			_tween.tween_callback(_start_slip)
			_tween.tween_interval(d * 0.4)
			_tween.tween_callback(animator.set_state.bind(ClimberAnimator.State.CLIMB))
			_tween.tween_property(follow, "progress", to, d * 0.5)
		BeatResolution.Outcome.FALL:
			animator.set_state(ClimberAnimator.State.CLIMB)
			var mid := lerpf(from, to, 0.5)
			_tween.tween_property(follow, "progress", mid, d * 0.5).from(from)
			_tween.tween_callback(_start_fall.bind(r.beat_index))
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
	if r.outcome == BeatResolution.Outcome.FALL and _falling and not _settled:
		await fall_landed
	beat_animation_finished.emit(r)


func play_finish(completed: bool) -> void:
	if completed:
		animator.set_state(ClimberAnimator.State.CELEBRATE)
		climber_root.rotation.y = 0.0  # turn to face the camera at the top
	_kill_tween()
	_tween = create_tween()
	_tween.tween_interval(1.0 / playback_speed)
	await _tween.finished


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null


## Starts a slip: the grip gives way and gravity pulls him down until the hands catch.
func _start_slip() -> void:
	_slip_state = 1
	_slip_t = 0.0
	_dyn_vel = Vector3(0, -0.3, 0.2)


## Starts a fall: he lets go and gravity takes over (see _step_fall).
func _start_fall(beat_index: int) -> void:
	_falling = true
	_settled = false
	_dyn = Vector3.ZERO
	_dyn_vel = Vector3.ZERO
	_slip_state = 0
	_apply_model_offset()
	var side := 1.0 if beat_index % 2 == 0 else -1.0
	# Letting go kicks him slightly off the wall; the rest is gravity.
	_fall_vel = Vector3(0.35 * side, 0.4, 1.1)
	_fall_spin = 1.8
	_fall_angle = climber_root.rotation.x
	_fall_t = 0.0
	_rest_t = 0.0
	animator.set_state(ClimberAnimator.State.FALL)


## Keeps the climber in front of the rock and gives his body weight.
func _physics_process(delta: float) -> void:
	if follow == null or climber_root == null or animator == null:
		return
	if _terrain == null:
		_terrain = path.get_parent().get_node_or_null("Terrain") if path and path.get_parent() else null
		if _terrain == null:
			return
	_refresh_colliders()
	_hook_limbs()
	var model := _model()
	if model == null:
		return
	var dt := delta * playback_speed
	_chalk_cooldown = maxf(_chalk_cooldown - dt, 0.0)
	var space := follow.get_world_3d().direct_space_state
	if _falling:
		_step_fall(space, dt)
		return
	var wall_z := ClimbSurface.front_z(space, follow.global_position)
	if not is_nan(wall_z):
		# Where the climber's origin should be, against where the path puts him.
		var wanted := wall_z + WALL_CLEARANCE - climber_root.global_position.z
		_wall_offset = lerpf(_wall_offset, wanted, 1.0 - exp(-delta * WALL_FOLLOW))
	_step_body(dt)
	_apply_model_offset()


## Weight on the hands: the body hangs a little below its rest height, and every step is a
## push or a pull that the spring settles. A slip is free fall until the grip catches.
func _step_body(dt: float) -> void:
	var on_wall := animator.state in [ClimberAnimator.State.CLIMB, ClimberAnimator.State.REACH, ClimberAnimator.State.REST]
	var target := Vector3(0, -HANG_SAG if on_wall else 0.0, 0)
	if animator.state == ClimberAnimator.State.REST:
		target.y = -HANG_SAG * 2.5  # sagging into the harness
		target.z = 0.04
	var k := 90.0
	var c := 11.0
	if _slip_state == 1:
		_slip_t += dt
		_dyn_vel.y -= GRAVITY * dt
		k = 0.0
		c = 0.4
		if _slip_t >= SLIP_FREE_FALL:
			_slip_state = 2
			_slip_t = 0.0
	elif _slip_state == 2:
		_slip_t += dt
		# The hands bite: a stiff spring takes his weight and he swings back out of it.
		k = 260.0
		c = 13.0
		target.y = -0.1
		if _slip_t > 0.45:
			_slip_state = 0
	_dyn_vel += (-k * (_dyn - target) - c * _dyn_vel) * dt
	_dyn += _dyn_vel * dt


func _hook_limbs() -> void:
	if _hooked or animator.limb_ik == null:
		return
	_hooked = true
	animator.limb_ik.limb_planted.connect(_on_limb_planted)
	animator.limb_ik.limb_lifted.connect(_on_limb_lifted)


## A hand lands and pulls the body up; a foot lands and takes his weight.
func _on_limb_planted(is_hand: bool, at: Vector3) -> void:
	_dyn_vel.y += 0.22 if is_hand else -0.16
	_dyn_vel.z += -0.05 if is_hand else 0.05
	# A small puff of chalk where a hand takes hold, but not on every grab.
	if is_hand and _chalk_cooldown <= 0.0 and playback_speed < 6.0:
		_ensure_fx()
		_chalk_cooldown = 0.5
		_dust.puff(at, 4, Color(0.97, 0.95, 0.9, 0.7), 0.05, 0.25)


## A limb leaves the rock: the weight swings a little off the wall until it lands again.
func _on_limb_lifted(is_hand: bool) -> void:
	_dyn_vel.z += 0.12 if not is_hand else 0.06
	_dyn_vel.y += 0.05 if not is_hand else 0.0


## Free fall: gravity pulls him down, he bounces off the wall and any ledge he meets, tumbles,
## hits the ground and comes to rest.
func _step_fall(space: PhysicsDirectSpaceState3D, dt: float) -> void:
	_fall_t += dt
	_fall_vel.y -= GRAVITY * dt
	_fall_vel *= 1.0 - 0.15 * dt  # a little air drag
	var prev := climber_root.global_position
	var pos := prev + _fall_vel * dt
	var impact := 0.0
	# The wall: he can't go into the rock, and scrapes and bounces off it.
	var wall_z := ClimbSurface.front_z(space, pos)
	if not is_nan(wall_z) and pos.z < wall_z + 0.3:
		pos.z = wall_z + 0.3
		if _fall_vel.z < 0.3:
			impact = maxf(impact, absf(_fall_vel.z))
			_fall_vel.z = 0.3 + absf(_fall_vel.z) * 0.25
			_fall_vel.x *= 0.85
			_fall_spin += 0.8
	# Ledges: land on a flat top, bounce, and get pushed off its lip.
	if _fall_vel.y < 0.0:
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, prev.y + 0.15, pos.z), Vector3(pos.x, pos.y - 0.02, pos.z), ClimbSurface.LAYER_BIT)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit.normal.y > 0.5:
			pos.y = hit.position.y
			impact = maxf(impact, -_fall_vel.y)
			_fall_vel.y = -_fall_vel.y * 0.25
			_fall_vel.z += 0.9
			_fall_vel.x += 0.5 * signf(_fall_vel.x if _fall_vel.x != 0.0 else 1.0)
			_fall_spin += 1.0
	# The ground.
	var on_ground := false
	if pos.y <= 0.0:
		pos.y = 0.0
		on_ground = true
		if _fall_vel.y < -0.8:
			impact = maxf(impact, -_fall_vel.y)
			_fall_vel.y = -_fall_vel.y * 0.22
			_fall_vel.x *= 0.5
			_fall_vel.z *= 0.5
			on_ground = false
		else:
			_fall_vel.y = 0.0
			var drag := clampf(1.0 - 7.0 * dt, 0.0, 1.0)
			_fall_vel.x *= drag
			_fall_vel.z *= drag
	climber_root.global_position = pos
	# Tumbling in the air; once down he flops onto his back.
	if on_ground:
		_fall_spin = lerpf(_fall_spin, 0.0, clampf(10.0 * dt, 0.0, 1.0))
		_fall_angle = lerpf(_fall_angle, 1.45, clampf(6.0 * dt, 0.0, 1.0))
	else:
		_fall_angle = minf(_fall_angle + _fall_spin * dt, 1.6)
	climber_root.rotation.x = _fall_angle
	if impact > 1.2:
		fall_impact.emit(impact)
		if impact > 2.5:
			_ensure_fx()
			_dust.puff(pos + Vector3(0, 0.1, 0.1), 12, Color(0.85, 0.78, 0.68, 0.6), 0.14, minf(impact * 0.25, 1.6))
	if on_ground and _fall_vel.length() < 0.35:
		_rest_t += dt
	else:
		_rest_t = 0.0
	if not _settled and (_rest_t > 0.35 or _fall_t > 5.0):
		_settled = true
		animator.freeze()
		fall_landed.emit()


func _model() -> Node3D:
	return climber_root.get_node_or_null("Model") as Node3D if climber_root else null


## Moves the model (not the path) so the hands and feet stay on the face of the rock and the
## body carries its spring motion.
func _apply_model_offset() -> void:
	var model := _model()
	if model == null:
		return
	var world := Vector3(_dyn.x, _dyn.y, _wall_offset + _dyn.z)
	if _falling:
		world = Vector3.ZERO
	model.position = climber_root.global_transform.basis.inverse() * world


func _refresh_colliders() -> void:
	var generated := _terrain.get_node_or_null("Generated")
	var key := generated.get_instance_id() if generated else 1
	if key == _collider_set:
		return
	_collider_set = key
	if generated:
		ClimbSurface.add_colliders(generated)
	for prop_name in RouteStage.AUTHORED_PROPS:
		var prop := _terrain.get_node_or_null(prop_name)
		if prop and prop.is_visible_in_tree():
			ClimbSurface.add_colliders(prop)


## The climber's remaining Grip and Stamina (fractions 0..1); the face shows how he is doing.
func set_condition(grip_fraction: float, stamina_fraction: float) -> void:
	if animator and animator.face:
		animator.face.set_condition(grip_fraction, stamina_fraction)


func _set_zoom(z: float) -> void:
	if _camera == null:
		_camera = get_parent().get_node_or_null("Camera") as FollowCamera
	if _camera:
		_camera.zoom = z


## He turns from the camera to the wall as the camera pulls back to the normal view.
func _turn_to_wall() -> void:
	var d := 0.7 / playback_speed
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(climber_root, "rotation:y", PI, d)
	if _camera == null:
		_camera = get_parent().get_node_or_null("Camera") as FollowCamera
	if _camera:
		t.tween_property(_camera, "zoom", 0.0, d)
	await t.finished


func _ensure_fx() -> void:
	if _dust != null:
		return
	var host := get_parent()
	_dust = ClimbDust.new()
	host.add_child(_dust)
	_debris = FallingDebris.new()
	_debris.name = "FallingDebris"
	_debris.speed_source = self
	_debris.act = act
	_debris.dust = _dust
	_debris.knock.connect(func(speed: float, _at: Vector3) -> void: debris_knock.emit(speed))
	_debris.struck.connect(_on_debris_struck)
	host.add_child(_debris)


## Falling rock or ice on hazard beats (Loose Rock, Rockfall, Falling Ice, Cornice). The simulation
## has already decided if it hits; this only shows it.
func _launch_debris(r: BeatResolution, from: float, to: float) -> void:
	if not r.beat.has_hazard():
		return
	var kind := FallingDebris.kind_for(r.beat.hazard_name)
	if kind.is_empty():
		return
	_ensure_fx()
	var aimed := not r.hazard_avoided and r.outcome != BeatResolution.Outcome.SAFE
	var mid := path.to_global(path.curve.sample_baked(lerpf(from, to, 0.5)))
	var above := mid + Vector3(0, 3.4, 0)
	var target := mid
	var terrain := get_parent().get_node_or_null("Terrain")
	var rock: Node3D = null
	if terrain and String(r.beat.hazard_name).to_lower().contains("loose rock"):
		rock = terrain.get_node_or_null("Generated/HazardRock%d" % r.beat_index) as Node3D
	if rock != null:
		# The rock on the wall is the one that comes away.
		above = rock.global_position
		target = path.to_global(path.curve.sample_baked(lerpf(from, to, 0.25)))
		rock.visible = false
		_hidden_rocks.append(rock)
	_debris.launch(String(kind[0]), int(kind[1]), above, target, aimed, hash(r.beat.hazard_name) + r.beat_index)


func _on_debris_struck(at: Vector3) -> void:
	_dyn_vel += Vector3(0, -0.7, 0.35)
	if animator and animator.face:
		animator.face.shock = 1.0
	if _dust:
		_dust.puff(at, 6, Color(0.85, 0.8, 0.7, 0.6), 0.1, 0.8)
	debris_struck.emit()
