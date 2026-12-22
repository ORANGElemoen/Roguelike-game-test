class_name FollowCamera
extends Camera3D
## Side-on camera that follows the climber smoothly, keeping the route
## readable. Framing only: it never affects the simulation.

@export var target: Node3D
@export var offset: Vector3 = Vector3(1.6, 1.2, 5.6)
@export var look_offset: Vector3 = Vector3(0.4, 0.9, 0.0)
@export var smoothing: float = 3.0
## 0 = the normal framing, 1 = a close-up of the climber from the front (before the climb starts).
var zoom: float = 0.0
const CLOSE_OFFSET := Vector3(0.15, 1.62, 1.55)
const CLOSE_LOOK := Vector3(0.0, 1.56, 0.0)

var _shake: float = 0.0


func _ready() -> void:
	snap()


func snap() -> void:
	if target:
		global_position = target.global_position + _offset()
		look_at(target.global_position + _look(), Vector3.UP)


## A short, small shake (slips and falls). Presentation only.
func shake(amount: float = 0.12) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if target == null:
		return
	var wanted := target.global_position + _offset()
	global_position = global_position.lerp(wanted, clampf(delta * smoothing, 0.0, 1.0))
	look_at(global_position - _offset() + _look(), Vector3.UP)
	if _shake > 0.001:
		h_offset = randf_range(-1.0, 1.0) * _shake
		v_offset = randf_range(-1.0, 1.0) * _shake
		_shake = move_toward(_shake, 0.0, delta * 0.5)
	else:
		h_offset = 0.0
		v_offset = 0.0


func _offset() -> Vector3:
	return offset.lerp(CLOSE_OFFSET, zoom)


func _look() -> Vector3:
	return look_offset.lerp(CLOSE_LOOK, zoom)
