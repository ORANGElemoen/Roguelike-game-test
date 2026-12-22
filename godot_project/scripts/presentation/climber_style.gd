class_name ClimberStyle
extends RefCounted
## Gives the climber an ink outline so the smooth 3D model sits with the illustrated artwork.
## Each surface gets a copy of its material with an inverted-hull outline as the next pass.

const OUTLINE_SHADER := "res://assets/shaders/climber_outline.gdshader"
const SKIP_MATERIALS := ["mat_lamp_glow"]


static func apply_outline(model: Node, width: float = 0.011) -> void:
	var shader := load(OUTLINE_SHADER) as Shader
	if shader == null:
		return
	var ink := ShaderMaterial.new()
	ink.shader = shader
	ink.set_shader_parameter("width", width)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s)
			if src == null or src.resource_name in SKIP_MATERIALS:
				continue
			var m: Material = src.duplicate()
			m.next_pass = ink
			(mi as MeshInstance3D).set_surface_override_material(s, m)
