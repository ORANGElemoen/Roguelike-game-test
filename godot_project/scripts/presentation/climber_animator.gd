class_name ClimberAnimator
extends Node3D
## Procedural placeholder animation for the Blender climber.
##
## With the rigged climber (climber_main.glb) it plays that model's own
## AnimationPlayer clips. For the unrigged placeholder, whose arms and legs are
## separate meshes with origins at the shoulders and hips, it swings them.
## The presenter only calls set_state() either way.
##
## The climber model faces +Z in its own space. Rotating a limb by a negative
## angle around X swings it forwards and up (towards the wall).

enum State {
	IDLE,
	CLIMB,
	REACH,
	SLIP,
	REST,
	FALL,
	CELEBRATE,
}

## How fast limbs ease towards their target pose.
@export var blend_speed: float = 10.0
## Climbing cycles per second at playback speed 1.
@export var cycle_rate: float = 1.6

var state: State = State.IDLE
var speed_scale: float = 1.0

var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _body: Node3D
var _head: Node3D
var _time: float = 0.0


func _ready() -> void:
	_arm_l = find_child("arm_l", true, false) as Node3D
	_arm_r = find_child("arm_r", true, false) as Node3D
	_leg_l = find_child("leg_l", true, false) as Node3D
	_leg_r = find_child("leg_r", true, false) as Node3D
	_body = find_child("body", true, false) as Node3D
	_head = find_child("head", true, false) as Node3D
	ClimberStyle.apply_outline(self)
	_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _player:
		for sk in find_children("*", "Skeleton3D", true, false):
			limb_ik = ClimberLimbIK.new()
			sk.add_child(limb_ik)
			break
		face = ClimberFace.new()
		face.name = "ClimberFace"
		add_child(face)
		face.setup(self)
		_play_clip()
		set_state(state)
		return
	if _arm_l == null or _leg_l == null:
		push_warning("ClimberAnimator: limb nodes not found; is the climber model a child?")


## Animation clip per state when the model has an AnimationPlayer (climber_main.glb).
## Blender names them idle_loop etc.; Godot drops the suffix and loops them.
const CLIPS := {
	State.IDLE: "idle",
	State.CLIMB: "climb",
	State.REACH: "reach",
	State.SLIP: "slip",
	State.REST: "rest",
	State.FALL: "fall",
	State.CELEBRATE: "celebrate",
}

var _player: AnimationPlayer
## The runtime limb system (null for the unrigged placeholder).
var limb_ik: ClimberLimbIK
## The expression controller (null when the model has no face shapes).
var face: ClimberFace


## Holds the current pose (a climber lying where he landed).
func freeze() -> void:
	if _player:
		_player.pause()


func set_state(new_state: State) -> void:
	state = new_state
	_play_clip()
	if face:
		face.joy = 1.0 if state == State.CELEBRATE else 0.0
		face.shock_hold = state == State.FALL
		if state == State.FALL:
			face.shock = 1.0
		elif state == State.SLIP:
			face.shock = maxf(face.shock, 0.7)
	if limb_ik:
		# On the wall, hands and feet go to real holds in the rock instead of the baked poses.
		limb_ik.climbing = state in [State.CLIMB, State.REACH, State.REST]


## The rigged climber carries its own animations; the procedural poses below
## remain as the fallback for the unrigged placeholder.
func _play_clip() -> void:
	if _player == null:
		return
	var clip: String = CLIPS[state]
	if _player.has_animation(clip):
		_player.play(clip, 0.15)


func _process(delta: float) -> void:
	if _player:
		_player.speed_scale = speed_scale
		return
	_time += delta * speed_scale
	var phase := _time * TAU * cycle_rate
	var arms := Vector2.ZERO  # x = left, y = right (X rotation, radians)
	var legs := Vector2.ZERO
	var arm_spread := 0.0     # Z rotation, outwards
	var lean := 0.0
	match state:
		State.IDLE:
			arms = Vector2(-0.15, -0.15)
			arm_spread = 0.1
		State.CLIMB:
			var s := sin(phase)
			arms = Vector2(-2.25 - 0.4 * s, -2.25 + 0.4 * s)
			legs = Vector2(-0.45 - 0.45 * maxf(-s, 0.0), -0.45 - 0.45 * maxf(s, 0.0))
			arm_spread = 0.25
			lean = 0.12
		State.REACH:
			var s := sin(phase * 0.5)
			arms = Vector2(-2.95, -2.0 + 0.3 * s)
			legs = Vector2(-0.2, -0.9)
			arm_spread = 0.15
			lean = 0.2
		State.SLIP:
			var jitter := sin(_time * 40.0) * 0.25
			arms = Vector2(-2.9 + jitter, -2.6 - jitter)
			legs = Vector2(0.3 + jitter, -0.3 - jitter)
			arm_spread = 0.6
			lean = -0.15
		State.REST:
			var breathe := sin(_time * 2.0) * 0.05
			arms = Vector2(-0.25 + breathe, -0.25 + breathe)
			legs = Vector2(-0.1, -0.1)
			arm_spread = 0.15
			lean = 0.05 + breathe
		State.FALL:
			var flail := sin(_time * 18.0) * 0.6
			arms = Vector2(-2.6 + flail, -2.6 - flail)
			legs = Vector2(-0.6 - flail, -0.6 + flail)
			arm_spread = 0.8
			lean = -0.4
		State.CELEBRATE:
			var wave := sin(_time * 8.0) * 0.25
			arms = Vector2(-3.0, -3.0)
			legs = Vector2.ZERO
			arm_spread = 0.35 + wave
	var w := clampf(delta * blend_speed * maxf(speed_scale, 1.0), 0.0, 1.0)
	_pose(_arm_l, arms.x, arm_spread, w)
	_pose(_arm_r, arms.y, -arm_spread, w)
	_pose(_leg_l, legs.x, 0.05, w)
	_pose(_leg_r, legs.y, -0.05, w)
	if _body:
		_body.rotation.x = lerp_angle(_body.rotation.x, -lean, w)
	if _head:
		_head.rotation.x = lerp_angle(_head.rotation.x, -lean * 1.5 + (-0.35 if state in [State.CLIMB, State.REACH] else 0.0), w)


func _pose(limb: Node3D, swing: float, spread: float, weight: float) -> void:
	if limb == null:
		return
	limb.rotation.x = lerp_angle(limb.rotation.x, swing, weight)
	limb.rotation.z = lerp_angle(limb.rotation.z, spread, weight)
