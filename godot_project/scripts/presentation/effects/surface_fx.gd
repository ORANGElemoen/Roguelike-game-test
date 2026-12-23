class_name SurfaceFX
extends RefCounted
## Swaps the kit's plain colours for the code-made surfaces (effects pass,
## 22 Dec 2026): carved, self-shadowing rock (rock_surface.gdshader), moss
## and snow (the same shader in cover mode), detailed ground and bark.
##
## Runs after RouteStage and SceneryStage have recoloured the kit for the
## act, and reads each surface's colour from those materials, so the act's
## rock, cover and ground colours stay exactly as they were. Matching is by
## the kit's material names (mat_sandstone*, mat_rock_grey, mat_cover,
## mat_ground, mat_bark), so new Blender pieces with the same names pick it
## up for free. Distant ranges and needles keep their materials.
##
## Painted shading pass (22 Dec 2026): every surface made here is lit in soft
## steps with brush strokes (painted.gdshaderinc), and ice and snow
## (mat_ice*, mat_snow) get the painted ice shader. set_paint() turns the
## painted part off and on again, for comparing (see PaintedLook).
##
## Forge textures (23 Dec 2026): a painted rock or ice texture saved in
## assets/ui/textures adds its light and dark to the rock and ice
## (SurfaceTextures); with no file the surfaces are unchanged.

const ROCK_SHADER := preload("res://assets/shaders/rock_surface.gdshader")
const GROUND_SHADER := preload("res://assets/shaders/ground_surface.gdshader")
const BARK_SHADER := preload("res://assets/shaders/bark_surface.gdshader")
const ICE_SHADER := preload("res://assets/shaders/ice_surface.gdshader")

## Every material made so far (weak, so finished climbs are freed), for set_paint().
static var _made: Array[WeakRef] = []


## Converts every matching surface under [param root]. Returns the shader
## materials made, so the caller can retune them when the Graphics setting
## changes (see retune()).
static func apply(root: Node, act: ActDefinition, level: int = -1) -> Array[ShaderMaterial]:
	var made: Array[ShaderMaterial] = []
	var cache := {}
	var cover: Color = act.cover_color if act != null else SceneryStage.DEFAULT_COVER
	var snow := 1.0 if cover.get_luminance() > 0.7 else 0.0
	var mood := ActMood.for_act(act)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as StandardMaterial3D
			if mat == null:
				continue
			if not cache.has(mat):
				cache[mat] = _convert(mat, cover, snow, mood)
				if cache[mat] != null:
					made.append(cache[mat])
			if cache[mat] != null:
				mi.set_surface_override_material(s, cache[mat])
	retune(made, level)
	var paint := 1.0 if PaintedLook.enabled else 0.0
	_made = _made.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	for m in made:
		m.set_shader_parameter("paint_amount", paint)
		_made.append(weakref(m))
	return made


## Painted look on or off for every surface still in use.
static func set_paint(on: bool) -> void:
	for w in _made:
		var m := w.get_ref() as ShaderMaterial
		if m:
			m.set_shader_parameter("paint_amount", 1.0 if on else 0.0)


static func _convert(mat: StandardMaterial3D, cover: Color, snow: float, mood: Dictionary = {}) -> ShaderMaterial:
	var name := mat.resource_name
	var sm := ShaderMaterial.new()
	sm.resource_name = name + "_fx"
	if name.contains("far_rock") or name.contains("needles"):
		return null
	if name.contains("ice") or name.contains("snow"):
		sm.shader = ICE_SHADER
		sm.set_shader_parameter("ice_color", mat.albedo_color)
		sm.set_shader_parameter("is_snow", 1.0 if name.contains("snow") else 0.0)
		sm.set_shader_parameter("use_vertex_color", 1.0 if mat.vertex_color_use_as_albedo else 0.0)
		if name.contains("deep"):
			sm.set_shader_parameter("glow", 0.16)
		# Forge's painted ice, when it's in assets/ui/textures (snow skips it in the shader).
		SurfaceTextures.apply_detail(sm, &"ice", SurfaceTextures.ICE_STRENGTH, SurfaceTextures.ICE_SCALE)
	elif name.contains("cover"):
		sm.shader = ROCK_SHADER
		sm.set_shader_parameter("cover_mode", true)
		sm.set_shader_parameter("cover_color", mat.albedo_color)
		sm.set_shader_parameter("cover_is_snow", 1.0 if mat.albedo_color.get_luminance() > 0.7 else 0.0)
	elif name.contains("sandstone") or name.contains("rock_grey"):
		sm.shader = ROCK_SHADER
		sm.set_shader_parameter("rock_tint", mat.albedo_color)
		if mood.has("paint_rock"):
			# Painted: the rock of the act's painting (kept as light or dark
			# as the kit's piece, relative to the act's own rock).
			var pr: Color = mood["paint_rock"]
			var k := clampf(mat.albedo_color.get_luminance() / maxf(mood.get("paint_rock_ref", pr).get_luminance(), 0.01), 0.4, 1.6) if mood.has("paint_rock_ref") else 1.0
			sm.set_shader_parameter("paint_rock_tint", Color(pr.r * k, pr.g * k, pr.b * k))
			sm.set_shader_parameter("paint_rock_mix", float(mood.get("paint_rock_mix", 0.6)))
		sm.set_shader_parameter("cover_color", cover)
		sm.set_shader_parameter("cover_is_snow", snow)
		# Snowy acts dust every ledge; Act I has moss in the hollows.
		sm.set_shader_parameter("cover_on_rock", 0.55 if snow > 0.5 else 0.3)
		if name.contains("rock_grey"):
			# Loose blocks: fewer beds, more fractures.
			sm.set_shader_parameter("strata_strength", 0.25)
			sm.set_shader_parameter("crack_width", 0.06)
		# Forge's painted rock, when it's in assets/ui/textures.
		SurfaceTextures.apply_detail(sm, &"rock", SurfaceTextures.ROCK_STRENGTH, SurfaceTextures.ROCK_SCALE)
	elif name.contains("ground"):
		sm.shader = GROUND_SHADER
		sm.set_shader_parameter("ground_tint", mat.albedo_color)
		sm.set_shader_parameter("cover_color", cover if snow < 0.5 else Color.WHITE)
		sm.set_shader_parameter("cover_is_snow", 1.0 if mat.albedo_color.get_luminance() > 0.7 else 0.0)
	elif name.contains("bark") or name.contains("wood"):
		sm.shader = BARK_SHADER
		sm.set_shader_parameter("bark_tint", mat.albedo_color)
	else:
		return null
	sm.set_shader_parameter("rock_noise", ProceduralTextures.rock_noise())
	return sm


## Sets the parallax and crack-shadow steps for the Graphics level.
static func retune(materials: Array, level: int = -1) -> void:
	var k := GraphicsQuality.knobs(level)
	for m in materials:
		var sm := m as ShaderMaterial
		if sm and sm.shader == ROCK_SHADER:
			sm.set_shader_parameter("pom_steps", int(k["pom_steps"]))
			sm.set_shader_parameter("shadow_steps", int(k["pom_shadow_steps"]))
