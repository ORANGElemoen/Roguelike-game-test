class_name ClimberFace
extends Node
## The climber's expression, driven by how he is doing. The model carries blend shapes for the
## brows, lids and mouth (built in Blender, build_climber.py: add_face_keys).
##
## - Plenty of Grip and Stamina: a confident, easy smile.
## - Low Stamina: heavy lids, low brows, a tired mouth, sweat.
## - Low Grip: wide eyes, worried brows, an open mouth, sweat. Slips and falls push it to fear,
##   reaching the top to joy.
## He blinks now and then. Presentation only: it reads numbers the simulation already holds.

const SHAPES := ["brow_raise", "brow_worry", "brow_low", "lids_wide", "lids_droop", "blink",
		"mouth_smile", "mouth_frown", "mouth_open", "sweat"]
## How fast each shape eases towards its target (per second).
const EASE_RATE := 7.0

## Fractions 0..1 of the climber's remaining Grip and Stamina.
var grip: float = 1.0
var stamina: float = 1.0
## Extra pushes from what is happening right now (0..1).
var shock: float = 0.0
var joy: float = 0.0
## Keeps the fear up (a fall in progress) instead of letting it fade.
var shock_hold: bool = false

var _mesh: MeshInstance3D
var _index := {}
var _value := {}
var _blink_t := 0.0
var _next_blink := 2.5
var _rng := RandomNumberGenerator.new()


func setup(model: Node) -> void:
	_rng.seed = 11
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null or m.get_blend_shape_count() == 0:
			continue
		_mesh = mi
		for i in m.get_blend_shape_count():
			_index[m.get_blend_shape_name(i)] = i
		break
	for s in SHAPES:
		_value[s] = 0.0
	set_process(_mesh != null)


func set_condition(grip_fraction: float, stamina_fraction: float) -> void:
	grip = clampf(grip_fraction, 0.0, 1.0)
	stamina = clampf(stamina_fraction, 0.0, 1.0)


## The target weight of every shape for the current condition (also used by previews).
func targets() -> Dictionary:
	var fear := clampf(maxf((1.0 - grip) * 1.15 - 0.1, 0.0) + shock, 0.0, 1.0)
	var tired := clampf((1.0 - stamina) * 1.15 - 0.1, 0.0, 1.0)
	var content := clampf(minf(grip, stamina) * 2.0 - 1.0, 0.0, 1.0)  # 0 until both are above half
	var j := maxf(content, joy)
	var t := {}
	t["mouth_smile"] = clampf(0.12 + j * 0.9 - tired * 0.15 - fear * 0.6, 0.0, 1.0)
	t["mouth_frown"] = clampf(tired * 0.55 + fear * 0.25 - j, 0.0, 1.0)
	t["mouth_open"] = clampf((fear - 0.35) * 1.4 + maxf(tired - 0.6, 0.0) * 0.5, 0.0, 1.0)
	t["brow_raise"] = clampf(j * 0.35 + fear * 0.6, 0.0, 1.0)
	t["brow_worry"] = clampf(fear * 1.1, 0.0, 1.0)
	t["brow_low"] = clampf(tired * 0.7 * (1.0 - fear), 0.0, 1.0)
	t["lids_wide"] = clampf(fear * 1.2, 0.0, 1.0)
	t["lids_droop"] = clampf(tired * 0.9 * (1.0 - fear), 0.0, 1.0)
	t["sweat"] = clampf(maxf(fear - 0.3, tired - 0.55) * 1.6, 0.0, 1.0)
	return t


func _process(delta: float) -> void:
	if not shock_hold:
		shock = move_toward(shock, 0.0, delta * 0.6)
	var t := targets()
	_blink_t += delta
	var blink := 0.0
	if _blink_t >= _next_blink:
		var phase := (_blink_t - _next_blink) / 0.16
		if phase >= 1.0:
			_blink_t = 0.0
			_next_blink = _rng.randf_range(2.2, 5.0)
		else:
			blink = sin(phase * PI)
	t["blink"] = blink * (1.0 - t["lids_wide"] * 0.8)
	var k := clampf(delta * EASE_RATE, 0.0, 1.0)
	for s in SHAPES:
		var v: float = lerpf(_value[s], t[s], 1.0 if s == "blink" else k)
		_value[s] = v
		if _index.has(s):
			_mesh.set_blend_shape_value(_index[s], v)


## Sets every shape at once (previews and tests).
func pose_now() -> void:
	var t := targets()
	t["blink"] = 0.0
	for s in SHAPES:
		_value[s] = t[s]
		if _index.has(s) and _mesh:
			_mesh.set_blend_shape_value(_index[s], t[s])
