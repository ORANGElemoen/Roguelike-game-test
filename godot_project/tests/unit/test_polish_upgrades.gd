extends "res://tests/test_case.gd"
## The polish upgrades Orange picked on 23 Dec 2026 (POLISH_PLAN.md): one
## test or more for each item that has logic of its own.


# ---- 2. Jeff easier to see ---------------------------------------------------------

func test_climber_rim_lights_every_mesh_of_the_climber() -> void:
	var scene: PackedScene = load("res://assets/characters/climber_placeholder.glb")
	var climber := scene.instantiate()
	var meshes := _count_meshes(climber)
	assert_true(meshes > 0, "the climber has meshes")
	assert_eq(ClimberRim.apply(climber, 2), meshes, "every mesh gets the rim")
	var m: Material = _first_mesh(climber).material_overlay
	assert_true(m is ShaderMaterial, "the rim is an overlay")
	assert_true(float((m as ShaderMaterial).get_shader_parameter("rim_strength")) > float(ClimberRim.ACT_RIMS[0][1]), "Act III's rim is stronger than Act I's")
	climber.free()


func _count_meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D else 0
	for k in n.get_children():
		c += _count_meshes(k)
	return c


func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for k in n.get_children():
		var m := _first_mesh(k)
		if m != null:
			return m
	return null
