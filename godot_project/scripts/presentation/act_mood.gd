class_name ActMood
extends RefCounted
## The look of each act (art upgrade, 21 Dec 2026): sky, sun, haze and
## post-processing, shared by the climbing view and the route map so a
## section and its stretch of the mountain feel like the same place.
##
## Act I is a warm golden afternoon over sandstone and pines, Act II a crisp
## blue glacier, Act III a thin-air summit ridge under a deep sky with a rosy
## horizon. Presentation only: the simulation never reads any of it.
##
## Keyed by ActDefinition.id; anything unknown (or no act, as for the
## authored Broken Ridge) gets the Act I look.

const MOODS := {
	&"lower_slopes": {
		"sky_top": Color("3f74c4"), "sky_horizon": Color("f3cf9e"), "ground_horizon": Color("e8b98a"),
		"ground_bottom": Color("5a3a26"),
		"sun_rot": Vector3(-32.0, -38.0, 0.0), "sun_color": Color("ffd9a8"), "sun_energy": 1.55,
		"fill_color": Color("8fb0e8"), "fill_energy": 0.32,
		"ambient": 0.55, "fog_color": Color("efc999"), "fog_density": 0.0042, "fog_sky": 0.25,
		"far_rock": Color("8c6c7e"), "exposure": 1.0, "saturation": 1.12, "contrast": 1.06,
		"glow": 0.55,
	},
	&"glacier": {
		"sky_top": Color("2f63b8"), "sky_horizon": Color("cfe3f5"), "ground_horizon": Color("d6e6f4"),
		"ground_bottom": Color("8aa3bd"),
		"sun_rot": Vector3(-40.0, -28.0, 0.0), "sun_color": Color("fff3e2"), "sun_energy": 1.4,
		"fill_color": Color("9cc7ff"), "fill_energy": 0.42,
		"ambient": 0.7, "fog_color": Color("cfe2f3"), "fog_density": 0.006, "fog_sky": 0.3,
		"far_rock": Color("5d7391"), "exposure": 0.95, "saturation": 1.05, "contrast": 1.08,
		"glow": 0.7,
	},
	&"summit_ridge": {
		"sky_top": Color("1b2c63"), "sky_horizon": Color("efc1b4"), "ground_horizon": Color("e7c6c4"),
		"ground_bottom": Color("6f6f8c"),
		"sun_rot": Vector3(-22.0, -52.0, 0.0), "sun_color": Color("ffe4d0"), "sun_energy": 1.5,
		"fill_color": Color("8ea0e0"), "fill_energy": 0.45,
		"ambient": 0.6, "fog_color": Color("d9d8e6"), "fog_density": 0.0075, "fog_sky": 0.35,
		"far_rock": Color("6a6584"), "exposure": 0.98, "saturation": 1.08, "contrast": 1.1,
		"glow": 0.8,
	},
}


static func for_act(act: ActDefinition) -> Dictionary:
	var id: StringName = act.id if act != null else &"lower_slopes"
	return MOODS.get(id, MOODS[&"lower_slopes"])


## A fresh Environment for the act: procedural sky with a sun disc, AgX
## tonemapping, depth haze that also tints the sky's horizon, glow, SSAO
## (ignored by the Compatibility renderer) and a little colour grading.
static func make_environment(mood: Dictionary, fog_scale: float = 1.0) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = mood["sky_top"]
	sm.sky_horizon_color = mood["sky_horizon"]
	sm.sky_curve = 0.12
	sm.ground_horizon_color = mood["ground_horizon"]
	sm.ground_bottom_color = mood["ground_bottom"]
	sm.ground_curve = 0.06
	sm.sun_angle_max = 22.0
	sm.sun_curve = 0.08
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = mood["ambient"]
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = mood["exposure"]
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 1.6
	e.ssao_light_affect = 0.15
	e.glow_enabled = true
	e.glow_intensity = mood["glow"]
	e.glow_strength = 0.9
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 0.9
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = mood["fog_color"]
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.25
	e.fog_density = float(mood["fog_density"]) * fog_scale
	e.fog_sky_affect = mood["fog_sky"]
	e.fog_aerial_perspective = 0.35
	e.adjustment_enabled = true
	e.adjustment_saturation = mood["saturation"]
	e.adjustment_contrast = mood["contrast"]
	return e


## Points a sun and a soft cool fill light (from the other side, no
## shadows) at the act's angles and colours.
static func light(sun: DirectionalLight3D, fill: DirectionalLight3D, mood: Dictionary) -> void:
	var r: Vector3 = mood["sun_rot"]
	sun.rotation = Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))
	sun.light_color = mood["sun_color"]
	sun.light_energy = mood["sun_energy"]
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	if fill:
		fill.rotation = Vector3(deg_to_rad(-25.0), deg_to_rad(r.y + 160.0), 0.0)
		fill.light_color = mood["fill_color"]
		fill.light_energy = mood["fill_energy"]
		fill.shadow_enabled = false
		fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
