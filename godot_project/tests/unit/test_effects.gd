extends "res://tests/test_case.gd"
## Effects pass (22 Dec 2026): code-made textures, plants and surfaces.


func test_rock_noise_is_a_tiling_rgba_texture() -> void:
	var tex := ProceduralTextures.rock_noise()
	assert_eq(tex.get_width(), ProceduralTextures.ROCK_SIZE)
	var img := tex.get_image()
	assert_eq(img.get_format(), Image.FORMAT_RGBA8, "four noise channels")
	assert_true(img.has_mipmaps(), "mipmapped, so it doesn't shimmer far away")
	assert_true(ProceduralTextures.rock_noise() == tex, "made once and cached")
	# Every channel actually varies.
	var lo := Color(1, 1, 1, 1)
	var hi := Color(0, 0, 0, 0)
	for i in 64:
		var c := img.get_pixel((i * 37) % img.get_width(), (i * 91) % img.get_height())
		lo = Color(minf(lo.r, c.r), minf(lo.g, c.g), minf(lo.b, c.b), minf(lo.a, c.a))
		hi = Color(maxf(hi.r, c.r), maxf(hi.g, c.g), maxf(hi.b, c.b), maxf(hi.a, c.a))
	assert_true(hi.r - lo.r > 0.2 and hi.g - lo.g > 0.2 and hi.b - lo.b > 0.2 and hi.a - lo.a > 0.2, "R, G, B and A all vary")


func test_foliage_cards_are_cut_out_by_alpha() -> void:
	for tex in [ProceduralTextures.fern(&"test", Color.GREEN), ProceduralTextures.vine(&"test", Color.GREEN),
			ProceduralTextures.leaf_cluster(&"test", Color.GREEN, 3)]:
		var img: Image = tex.get_image()
		var solid := 0
		var clear := 0
		for y in range(0, img.get_height(), 4):
			for x in range(0, img.get_width(), 4):
				var a := img.get_pixel(x, y).a
				if a > 0.9:
					solid += 1
				elif a < 0.1:
					clear += 1
		assert_true(solid > 10 and clear > 10, "a leafy shape with holes around it")


func test_fractal_trees_branch_and_snags_stay_bare() -> void:
	var leafy := FoliageKit.tree_mesh(0, true)
	var bare := FoliageKit.tree_mesh(0, false)
	assert_eq(leafy.get_surface_count(), 2, "wood and leaf cards")
	assert_eq(bare.get_surface_count(), 1, "a snag is wood only")
	# A trunk is 36 vertices; a branching tree has dozens of limbs.
	assert_true(leafy.surface_get_array_len(0) > 36 * 30, "the trunk split into many limbs")
	assert_true(FoliageKit.tree_mesh(0, true) == leafy, "cached")
	assert_true(leafy.get_aabb().size.y > 3.0, "tree sized")


func test_surface_fx_swaps_kit_materials_by_name() -> void:
	var mi := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var names := ["mat_sandstone", "mat_cover", "mat_ground", "mat_bark", "mat_far_rock", "mat_ice"]
	for n in names:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3.RIGHT)
		st.add_vertex(Vector3.UP)
		var m := StandardMaterial3D.new()
		m.resource_name = n
		m.albedo_color = Color(0.5, 0.4, 0.3)
		st.set_material(m)
		st.commit(mesh)
	mi.mesh = mesh
	var made := SurfaceFX.apply(mi, null, GraphicsQuality.Level.MEDIUM)
	assert_eq(made.size(), 5, "rock, cover, ground, bark and ice converted")
	assert_true((mi.get_surface_override_material(0) as ShaderMaterial).shader == SurfaceFX.ROCK_SHADER, "rock")
	assert_true(mi.get_surface_override_material(1).get_shader_parameter("cover_mode"), "cover in cover mode")
	assert_true((mi.get_surface_override_material(2) as ShaderMaterial).shader == SurfaceFX.GROUND_SHADER, "ground")
	assert_true((mi.get_surface_override_material(3) as ShaderMaterial).shader == SurfaceFX.BARK_SHADER, "bark")
	assert_true(mi.get_surface_override_material(4) == null, "far ranges untouched")
	# Painted shading pass: ice gets the painted ice shader, in its own colour.
	var ice := mi.get_surface_override_material(5) as ShaderMaterial
	assert_true(ice != null and ice.shader == SurfaceFX.ICE_SHADER, "ice painted")
	assert_eq(ice.get_shader_parameter("ice_color"), Color(0.5, 0.4, 0.3), "keeps the ice colour")
	assert_eq(ice.get_shader_parameter("is_snow"), 0.0, "ice is not snow")
	assert_eq(mi.get_surface_override_material(0).get_shader_parameter("rock_tint"), Color(0.5, 0.4, 0.3), "keeps the act's rock colour")
	assert_eq(mi.get_surface_override_material(0).get_shader_parameter("pom_steps"), GraphicsQuality.knob("pom_steps", GraphicsQuality.Level.MEDIUM))
	SurfaceFX.retune(made, GraphicsQuality.Level.LOW)
	assert_eq(mi.get_surface_override_material(0).get_shader_parameter("pom_steps"), 0, "Low: no parallax steps")
	mi.free()


func test_painted_look_on_camera_and_toggle() -> void:
	var root := Node3D.new()
	var cam := Camera3D.new()
	root.add_child(cam)
	var mood := ActMood.MOODS[&"glacier"]
	var quad := PaintedLook.install(cam, mood)
	assert_true(quad != null and quad.get_parent() == cam, "screen pass on the camera")
	assert_eq(PaintedLook.install(cam, mood), quad, "installing again reuses it")
	var m := quad.material_override as ShaderMaterial
	assert_eq(m.render_priority, Material.RENDER_PRIORITY_MIN, "drawn before snow, mist and clouds")
	assert_eq(m.get_shader_parameter("shadow_tint"), mood["paint_shadow"], "act's shadow colour")
	for level in [GraphicsQuality.Level.LOW, GraphicsQuality.Level.MEDIUM, GraphicsQuality.Level.HIGH]:
		assert_true(GraphicsQuality.knobs(level).has("paint_radius"), "brush size at every Graphics level")
	assert_eq(GraphicsQuality.knob("paint_radius", GraphicsQuality.Level.LOW), 0, "Low: no brush blending")
	for id in ActMood.MOODS:
		assert_true(ActMood.MOODS[id].has("paint_shadow") and ActMood.MOODS[id].has("paint_haze"), "painted colours for %s" % id)
	var was := PaintedLook.enabled
	PaintedLook.set_enabled(root, false)
	assert_eq(m.get_shader_parameter("enabled"), 0.0, "toggle off")
	PaintedLook.set_enabled(root, true)
	assert_eq(m.get_shader_parameter("enabled"), 1.0, "toggle on")
	PaintedLook.enabled = was
	root.free()
