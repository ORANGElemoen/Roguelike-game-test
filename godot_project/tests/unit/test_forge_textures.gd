extends "res://tests/test_case.gd"
## Forge's rock, ice and parchment textures and the guided climb's tip
## paintings (SurfaceTextures, TutorialPages.tip_picture): used when saved,
## and the code-drawn look kept when not.

const DIR := "user://test_forge_textures/"


func _noise(path: String, light: float) -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for y in 64:
		for x in 64:
			var v := clampf(light + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v * 0.9, v * 0.8))
	img.save_png(path)


func _use_test_folder() -> String:
	DirAccess.make_dir_recursive_absolute(DIR + "textures")
	DirAccess.make_dir_recursive_absolute(DIR + "tutorial")
	_noise(DIR + "textures/rock.png", 0.5)
	_noise(DIR + "textures/ice.png", 0.7)
	_noise(DIR + "textures/parchment.png", 0.8)
	_noise(DIR + "tutorial/grip.png", 0.5)
	var before := ArtSlots.root
	ArtSlots.root = DIR
	ArtSlots.clear_cache()
	SurfaceTextures.clear_cache()
	return before


func _restore(before: String) -> void:
	ArtSlots.root = before
	ArtSlots.clear_cache()
	SurfaceTextures.clear_cache()
	for f in ["textures/rock.png", "textures/ice.png", "textures/parchment.png", "tutorial/grip.png"]:
		DirAccess.remove_absolute(DIR + f)


func _material(name: String, colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = name
	m.albedo_color = colour
	return m


func test_with_no_files_the_code_drawn_look_stays() -> void:
	var before := ArtSlots.root
	ArtSlots.root = DIR + "empty/"
	ArtSlots.clear_cache()
	SurfaceTextures.clear_cache()
	assert_true(SurfaceTextures.parchment() == null and SurfaceTextures.rock() == null and SurfaceTextures.ice() == null)
	var rock := SurfaceFX._convert(_material("mat_sandstone", Color(0.8, 0.55, 0.33)), Color.WHITE, 0.0)
	assert_eq(float(rock.get_shader_parameter("detail_strength")), 0.0, "no rock texture: no detail")
	var ice := SurfaceFX._convert(_material("mat_ice", Color(0.45, 0.7, 0.88)), Color.WHITE, 1.0)
	assert_eq(float(ice.get_shader_parameter("detail_strength")), 0.0, "no ice texture: no detail")
	var tips: Dictionary = TutorialPages.v02_lessons()
	assert_true(TutorialPages.tip_picture(tips[&"climb_first"][1]) == null, "no painting: the tip shows text only")
	_restore(before)


func test_saved_textures_reach_the_rock_and_ice() -> void:
	var before := _use_test_folder()
	var tex := SurfaceTextures.rock()
	assert_true(tex != null, "rock texture found")
	assert_true(tex.get_image().has_mipmaps(), "mipmaps made for a file not yet imported")
	var mean := SurfaceTextures.mean_brightness(&"rock")
	assert_true(mean > 0.3 and mean < 0.6, "average brightness measured (%.2f)" % mean)
	var rock := SurfaceFX._convert(_material("mat_sandstone", Color(0.8, 0.55, 0.33)), Color.WHITE, 0.0)
	assert_eq(float(rock.get_shader_parameter("detail_strength")), SurfaceTextures.ROCK_STRENGTH)
	assert_true(rock.get_shader_parameter("detail_tex") == tex)
	assert_true(absf(float(rock.get_shader_parameter("detail_mean")) - mean) < 0.001)
	var grey := SurfaceFX._convert(_material("mat_rock_grey", Color(0.5, 0.5, 0.5)), Color.WHITE, 0.0)
	assert_eq(float(grey.get_shader_parameter("detail_strength")), SurfaceTextures.ROCK_STRENGTH, "loose blocks too")
	var cover := SurfaceFX._convert(_material("mat_cover", Color(0.3, 0.4, 0.2)), Color.WHITE, 0.0)
	assert_true(cover.get_shader_parameter("detail_strength") == null or float(cover.get_shader_parameter("detail_strength")) == 0.0, "moss and snow cover keep their look")
	var ice := SurfaceFX._convert(_material("mat_ice", Color(0.45, 0.7, 0.88)), Color.WHITE, 1.0)
	assert_eq(float(ice.get_shader_parameter("detail_strength")), SurfaceTextures.ICE_STRENGTH)
	assert_true(ice.get_shader_parameter("detail_tex") == SurfaceTextures.ice())
	_restore(before)


func test_a_saved_parchment_is_found_with_its_brightness() -> void:
	var before := _use_test_folder()
	assert_true(SurfaceTextures.parchment() != null)
	assert_true(SurfaceTextures.mean_brightness(&"parchment") > SurfaceTextures.mean_brightness(&"rock"), "paper lighter than rock")
	_restore(before)


func test_rounded_outline_stays_inside_its_rect() -> void:
	var r := Rect2(10, 20, 200, 100)
	var pts := UIStyle.rounded_rect_points(r, 8.0)
	assert_eq(pts.size(), 24, "four corners of six points")
	for p in pts:
		assert_true(r.grow(0.01).has_point(p), "%s inside" % p)
	assert_eq(UIStyle.rounded_rect_points(r, 0.0).size(), 4, "square corners")


func test_tips_with_a_painting_name_it_and_find_it() -> void:
	var tips: Dictionary = TutorialPages.v02_lessons()
	var named := {}
	for id in tips:
		for t in tips[id]:
			if StringName(t.get("picture", &"")) != &"":
				named[t.picture] = t.title
	assert_eq(named.size(), 3, "grip, read the route and rope each on one tip")
	assert_true(named.has(&"grip") and named.has(&"read_the_route") and named.has(&"rope"))
	var before := _use_test_folder()
	assert_true(TutorialPages.tip_picture(tips[&"climb_first"][1]) != null, "GRIP IS YOUR LIFE finds tutorial/grip")
	assert_true(TutorialPages.tip_picture(tips[&"map_first"][0]) == null, "read_the_route not saved here: text only")
	_restore(before)


func test_the_real_forge_files_load() -> void:
	ArtSlots.clear_cache()
	SurfaceTextures.clear_cache()
	for t in [SurfaceTextures.rock(), SurfaceTextures.ice(), SurfaceTextures.parchment()]:
		assert_true(t != null and t.get_size() == Vector2(1024, 1024), "texture in assets/ui/textures")
	var tips: Dictionary = TutorialPages.v02_lessons()
	assert_true(TutorialPages.tip_picture(tips[&"map_first"][0]) != null, "read_the_route")
	assert_true(TutorialPages.tip_picture(tips[&"climb_first"][1]) != null, "grip")
	assert_true(TutorialPages.tip_picture(tips[&"map_back"][2]) != null, "rope")
	var pitch_tips: Dictionary = TutorialPages.pitch_lessons()
	assert_true(TutorialPages.tip_picture(pitch_tips[&"map_first"][0]) != null, "v0.3: read_the_route")
	assert_true(TutorialPages.tip_picture(pitch_tips[&"deck_first"][0]) != null, "v0.3: rope")
	assert_true(TutorialPages.tip_picture(pitch_tips[&"map_back"][2]) != null, "v0.3: grip")
