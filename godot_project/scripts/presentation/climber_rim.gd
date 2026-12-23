class_name ClimberRim
extends RefCounted
## A soft rim of light around the climber (polish item 2, 23 Dec 2026), so
## Jeff reads at a glance against every wall: warm on the sandstone, cool
## and a little stronger on the blue-grey ice and ridge where he blended in.
## Presentation only. It sits on top of his own materials as an overlay, so
## his model and its colours are unchanged.

const SHADER := preload("res://assets/shaders/climber_rim.gdshader")
## Per act (0 to 2): rim colour and strength.
const ACT_RIMS := [
	[Color(1.0, 0.86, 0.62), 0.45],
	[Color(1.0, 0.9, 0.72), 0.6],
	[Color(1.0, 0.84, 0.6), 0.7],
]


static func material_for(act: int) -> ShaderMaterial:
	var a: Array = ACT_RIMS[clampi(act, 0, ACT_RIMS.size() - 1)]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("rim_color", a[0])
	m.set_shader_parameter("rim_strength", a[1])
	return m


## Puts the rim on every mesh under [param root]; returns how many.
static func apply(root: Node, act: int) -> int:
	if root == null:
		return 0
	return _apply(root, material_for(act))


static func _apply(n: Node, m: ShaderMaterial) -> int:
	var count := 0
	if n is GeometryInstance3D and (n is MeshInstance3D):
		(n as GeometryInstance3D).material_overlay = m
		count += 1
	for c in n.get_children():
		count += _apply(c, m)
	return count
