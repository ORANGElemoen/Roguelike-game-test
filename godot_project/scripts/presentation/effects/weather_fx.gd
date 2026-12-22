class_name WeatherFX
extends RefCounted
## Particle weather for the climbing view (effects pass, 22 Dec 2026), all
## GPU particles with sprites drawn in code (ProceduralTextures):
##
## - Snowfall: soft flakes that tumble on turbulent air, carried sideways
##   harder during gusts. On the camera, like the old snowfall it replaces
##   (same node name), so it fills the view at any height.
## - Motes: a few warm specks of dust and pollen drifting in the sun (Act I).
## - Wind streaks: thin bright streaks that race across the view in a gust.
## - Spindrift: snow torn off the crest by a gust (snowy acts).
## - Mist: big faint puffs drifting along the foot of the wall.
##
## Counts scale with GraphicsQuality's "particles" knob.

const SOFT := preload("res://assets/shaders/soft_particle.gdshader")


static func _sprite_material(tex: Texture2D, tint: Color, energy: float = 1.0, soft: float = 0.3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOFT
	m.set_shader_parameter("sprite", tex)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("soft_distance", soft)
	return m


static func _particles(name: String, amount: int, lifetime: float, mesh_size: Vector2, mat: Material,
		process: ParticleProcessMaterial) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = name
	p.amount = maxi(1, amount)
	p.lifetime = lifetime
	p.process_material = process
	var q := QuadMesh.new()
	q.size = mesh_size
	q.material = mat
	p.draw_pass_1 = q
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	return p


## Snow around the camera: [param amount] is the act's snowfall (0..1).
static func snowfall(amount: float, scale: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	# Flakes 3.5 to 10 m in front of the camera, so none fill the lens.
	pm.emission_box_extents = Vector3(10, 0.5, 3.2)
	pm.direction = Vector3(-0.3, -1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(-0.5, -1.1, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.9
	pm.turbulence_noise_scale = 2.2
	pm.turbulence_noise_speed_random = 0.4
	pm.turbulence_influence_min = 0.04
	pm.turbulence_influence_max = 0.12
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.color = Color(1, 1, 1, 0.9)
	var mat := _sprite_material(ProceduralTextures.soft_dot(), Color(1, 1, 1), 1.25, 0.15)
	var p := _particles("Snowfall", int((140 + 520 * amount) * scale), 5.5, Vector2(0.06, 0.06), mat, pm)
	p.preprocess = 5.0
	p.position = Vector3(0, 5.5, -6.8)
	return p


## Dust and pollen hanging in the sun around the camera.
static func motes(scale: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7, 4, 2.5)
	pm.gravity = Vector3(0.05, 0.02, 0)
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.12
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 0.8))
	fade.add_point(0.75, Color(1, 1, 1, 0.8))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	var mat := _sprite_material(ProceduralTextures.soft_dot(), Color("fff0c8"), 2.2, 0.2)
	var p := _particles("Motes", int(60 * scale), 9.0, Vector2(0.035, 0.035), mat, pm)
	p.preprocess = 8.0
	p.position = Vector3(0, 0, -6.0)
	return p


## Thin streaks that race across the view during a gust. Emits only while
## [member GPUParticles3D.emitting] is on (EffectsRig turns it on per gust).
static func wind_streaks(scale: float, tint: Color) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2, 3.5, 2.5)
	pm.direction = Vector3(-1, 0.05, 0)
	pm.spread = 4.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 14.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 0.55))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	var mat := _sprite_material(ProceduralTextures.streak(), tint, 1.4, 0.2)
	var p := _particles("WindStreaks", int(36 * scale), 1.3, Vector2(1.8, 0.035), mat, pm)
	p.emitting = false
	p.position = Vector3(8.5, 0.6, -6.5)
	return p


## Snow ripped off the crest by the wind: emitted along [param crest_y].
static func spindrift(scale: float, half_w: float, crest_y: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(half_w, 0.2, 0.6)
	pm.direction = Vector3(-1, 0.6, 0.3)
	pm.spread = 25.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.5
	pm.gravity = Vector3(-1.5, -0.6, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.5
	pm.turbulence_noise_scale = 1.5
	pm.scale_min = 1.0
	pm.scale_max = 3.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.5))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	var mat := _sprite_material(ProceduralTextures.mist_puff(), Color(1, 1, 1), 1.1, 0.5)
	var p := _particles("Spindrift", int(70 * scale), 2.4, Vector2(0.5, 0.5), mat, pm)
	p.emitting = false
	p.position = Vector3(0, crest_y + 0.1, 0.4)
	return p


## Big faint puffs that drift along the foot of the wall.
static func mist(scale: float, tint: Color, half_w: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(half_w + 8.0, 0.6, 2.5)
	pm.direction = Vector3(1, 0.05, 0)
	pm.spread = 20.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.3
	pm.gravity = Vector3.ZERO
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.scale_min = 2.5
	pm.scale_max = 5.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 0.22))
	fade.add_point(0.7, Color(1, 1, 1, 0.22))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	var mat := _sprite_material(ProceduralTextures.mist_puff(), tint, 1.0, 1.2)
	mat.set_shader_parameter("near_fade", 2.5)
	var p := _particles("Mist", int(22 * scale), 16.0, Vector2(1, 0.6), mat, pm)
	p.preprocess = 16.0
	p.position = Vector3(0, 0.5, -0.5)
	return p


## A low bank of volumetric fog at the foot of the wall (Medium and High):
## the sun lights it from above and it thins out with height.
static func ground_fog(tint: Color, half_w: float) -> FogVolume:
	var fv := FogVolume.new()
	fv.name = "GroundFog"
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = Vector3((half_w + 14.0) * 2.0, 3.0, 22.0)
	fv.position = Vector3(0, 0.6, -4.0)
	var fm := FogMaterial.new()
	fm.density = 0.14
	fm.albedo = tint.lerp(Color.WHITE, 0.4)
	fm.height_falloff = 1.6
	fm.edge_fade = 0.6
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var nt := NoiseTexture3D.new()
	nt.width = 48
	nt.height = 24
	nt.depth = 48
	nt.seamless = true
	nt.noise = noise
	fm.density_texture = nt
	fv.material = fm
	return fv
