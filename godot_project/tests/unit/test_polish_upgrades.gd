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


# ---- 4. Settings upgrade -------------------------------------------------------------

const SETTINGS := "user://test_polish_upgrades_settings.cfg"


func test_new_settings_save_and_load() -> void:
	GameSettings.path = SETTINGS
	GameSettings.reset_to_defaults()
	GameSettings.set_master(0.5)
	GameSettings.set_ambience(0.25)
	GameSettings.set_voice(0.6)
	GameSettings.set_text_size(2)
	GameSettings.set_screen_shake(false)
	GameSettings.set_reduce_flashes(true)
	GameSettings.save_settings()
	GameSettings.reset_to_defaults()
	assert_eq(GameSettings.text_scale(), 1.0, "defaults: normal text")
	assert_true(GameSettings.screen_shake, "defaults: shake on")
	GameSettings.load_settings()
	assert_eq(GameSettings.master_volume, 0.5, "master came back")
	assert_eq(GameSettings.ambience_volume, 0.25, "ambience came back")
	assert_eq(GameSettings.voice_volume, 0.6, "voices came back")
	assert_eq(GameSettings.text_scale(), 1.3, "larger text came back")
	assert_false(GameSettings.screen_shake, "shake off came back")
	assert_true(GameSettings.reduce_flashes, "reduce flashes came back")
	assert_eq(UIStyle.hint_size(), roundi(13 * 1.3), "hints grow with the text size")
	var amb := AudioServer.get_bus_index(GameSettings.AMBIENCE_BUS)
	assert_true(amb >= 0 and AudioServer.get_bus_send(amb) == &"Master", "ambience has its own volume, not under sound effects")
	assert_true(AudioServer.get_bus_index(GameSettings.VOICE_BUS) >= 0, "there is a Voice bus")
	assert_eq(AudioServer.get_bus_volume_db(amb), GameSettings.volume_to_db(0.25), "the Ambience bus follows its slider")
	GameSettings.reset_to_defaults()
	GameSettings.path = GameSettings.PATH
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func test_camera_shake_follows_the_setting() -> void:
	var cam := FollowCamera.new()
	GameSettings.screen_shake = false
	cam.shake(0.3)
	assert_eq(cam._shake, 0.0, "no shake when it's off")
	GameSettings.screen_shake = true
	cam.shake(0.3)
	assert_eq(cam._shake, 0.3, "shakes when it's on")
	cam.free()


# ---- 6. Warning before a run-ending miss ---------------------------------------------

func test_target_chip_warns_when_a_miss_would_end_the_run() -> void:
	var top := TopHud.new()
	top._ready()  # builds its bars without a scene tree
	top.set_target(640, 1000, 14)
	top.show_state({"grip": 30, "stamina": 50, "momentum": 0, "score": 1100, "multiplier": 1.0}, false)
	assert_false(top.miss_would_fall(), "30 Grip survives a 14 Grip slip")
	top.show_state({"grip": 12, "stamina": 50, "momentum": 0, "score": 1100, "multiplier": 1.0}, false)
	assert_true(top.miss_would_fall(), "12 Grip doesn't")
	assert_true("YOU HAVE 12" in top.miss_warning_text(), "the warning gives the numbers")
	top.show_state({"grip": 12, "stamina": 50, "momentum": 0, "score": 1700, "multiplier": 1.0}, false)
	assert_false(top.miss_would_fall(), "no warning once the target is met")
	top.free()


# ---- 7. Prue's lines and stall ---------------------------------------------------------

func test_prue_has_lines_for_every_moment_at_her_stall() -> void:
	for moment in [&"greet", &"sale", &"buy", &"meal", &"broke", &"leave"]:
		var lines: Array = LoreText.PRUE_LINES.get(moment, [])
		assert_true(lines.size() >= 2, "Prue has lines for %s" % moment)
		assert_eq(LoreText.prue_line(moment, 0), lines[0], "line 0 of %s" % moment)
		assert_eq(LoreText.prue_line(moment, lines.size()), lines[0], "picks wrap around")
	assert_true(LoreText.PRUE_LINES[&"greet"].size() >= 6, "several greetings, so visits don't repeat")


# ---- 8. Juice pass ---------------------------------------------------------------------

func test_edge_flash_is_softer_with_reduce_flashes() -> void:
	var f := FeedbackLayer.new()
	GameSettings.reduce_flashes = false
	f.edge_flash(Color.RED, 0.5)
	assert_eq(f._edge[3], 0.5, "full glow normally")
	GameSettings.reduce_flashes = true
	f.edge_flash(Color.RED, 0.5)
	assert_true(absf(float(f._edge[3]) - 0.2) < 0.001, "softer with Reduce flashes")
	GameSettings.reduce_flashes = false
	f.free()


func test_hit_stop_never_runs_headless() -> void:
	HitStop.hit(null, 0.1)
	assert_eq(Engine.time_scale, 1.0, "no freeze without a tree or a display")
