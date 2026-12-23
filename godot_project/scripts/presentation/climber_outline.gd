class_name ClimberOutline
extends RefCounted
## A thin dark outline around the climber (polish item 2, 23 Dec 2026), so
## Jeff reads at a glance against every wall, the pale ice of Act III most
## of all. A light rim was tried first and washed his colours out on the
## ice; a dark edge keeps his jacket and helmet as they are and still
## separates him from the rock. Presentation only: an overlay on his own
## materials, his model is unchanged.

const SHADER := preload("res://assets/shaders/climber_outline.gdshader")
## Outline width per act (0 to 2), in metres.
const ACT_WIDTHS: Array[float] = [0.011, 0.013, 0.015]


static func material_for(act: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("width", ACT_WIDTHS[clampi(act, 0, ACT_WIDTHS.size() - 1)])
	return m


## Puts the outline on every mesh under [param root]; returns how many.
static func apply(root: Node, act: int) -> int:
	if root == null:
		return 0
	return _apply(root, material_for(act))


static func _apply(n: Node, m: ShaderMaterial) -> int:
	var count := 0
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = m
		count += 1
	for c in n.get_children():
		count += _apply(c, m)
	return count
