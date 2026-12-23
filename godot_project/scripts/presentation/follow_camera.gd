class_name FollowCamera
extends Camera3D
## Camera that follows the climber smoothly, keeping the route readable.
## Framing only: it never affects the simulation.
##
## Mountain scale pass (22 Dec 2026): it stands off to the side and a little
## above, looking across the face and slightly down, so the rock runs off
## the top and bottom of the screen and past the face's edge you see the
## drop to the clouds. It used to sit square-on at the climber's height.

@export var target: Node3D
@export var offset: Vector3 = Vector3(5.0, 3.8, 8.6)
@export var look_offset: Vector3 = Vector3(1.0, 0.1, 0.0)
@export var smoothing: float = 3.0

## Followed instead of [member target] while set (the climber falling).
var focus: Node3D = null

var _shake: float = 0.0


func _ready() -> void:
	snap()


func snap() -> void:
	if target:
		global_position = _target_position() + offset
		look_at(_target_position() + look_offset, Vector3.UP)


func _target_position() -> Vector3:
	return focus.global_position if is_instance_valid(focus) else target.global_position


## A short, small shake (slips and falls). Presentation only.
func shake(amount: float = 0.12) -> void:
	if not GameSettings.screen_shake:
		return
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if target == null:
		return
	var wanted := _target_position() + offset
	global_position = global_position.lerp(wanted, clampf(delta * smoothing, 0.0, 1.0))
	look_at(global_position - offset + look_offset, Vector3.UP)
	if _shake > 0.001:
		h_offset = randf_range(-1.0, 1.0) * _shake
		v_offset = randf_range(-1.0, 1.0) * _shake
		_shake = move_toward(_shake, 0.0, delta * 0.5)
	else:
		h_offset = 0.0
		v_offset = 0.0
