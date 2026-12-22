class_name PaintedLook
extends RefCounted
## The painted look (painted shading pass, 22 Dec 2026): makes the 3D view
## read like Orange's Forge paintings (the act backdrops in
## assets/ui/screens). Two halves:
##
## - Surfaces (SurfaceFX): rock, ground, bark, ice and snow are lit in a few
##   soft steps of light and shade instead of a smooth ramp, with brush
##   strokes in place of fine grain (painted.gdshaderinc). Always on.
## - The screen pass (painted_screen.gdshader), a quad in front of the
##   camera: brush blending (Kuwahara), the act's shadow and light colours,
##   and haze that flattens the distance into layers. Its brush size follows
##   the Graphics setting (knob "paint_radius": Low 0, Medium 2, High 3).
##
## Per act colours are in ActMood.MOODS ("paint_shadow", "paint_light",
## "paint_haze"). Presentation only.

const SCREEN_SHADER := preload("res://assets/shaders/painted_screen.gdshader")
const NODE_NAME := "PaintedLook"

## Set to false to see the plain 3D view (debug toggle: F9 in a climb, or
## start the game with -- --plain-look).
static var enabled: bool = not OS.get_cmdline_user_args().has("--plain-look")


## Puts the screen pass on [param camera] (or refreshes it) for the act's
## [param mood]. [param haze] scales the painted distance. [param brush]
## false leaves out the brush blending and keeps only the colour (the route
## map, whose paths, flags and labels must stay crisp).
static func install(camera: Camera3D, mood: Dictionary, haze: float = 1.0, brush: bool = true) -> MeshInstance3D:
	var quad := camera.get_node_or_null(NODE_NAME) as MeshInstance3D
	if quad == null:
		quad = MeshInstance3D.new()
		quad.name = NODE_NAME
		var mesh := QuadMesh.new()
		mesh.size = Vector2(2.0, 2.0)
		quad.mesh = mesh
		# The vertex shader puts it over the whole screen: never cull it.
		quad.extra_cull_margin = 16384.0
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		quad.position = Vector3(0, 0, -1.0)
		var m := ShaderMaterial.new()
		m.shader = SCREEN_SHADER
		# First among see-through things: snow, mist and clouds stay crisp.
		m.render_priority = Material.RENDER_PRIORITY_MIN
		quad.material_override = m
		camera.add_child(quad)
	quad.set_meta(&"brush", brush)
	configure(quad.material_override as ShaderMaterial, mood, haze, brush)
	return quad


static func configure(m: ShaderMaterial, mood: Dictionary, haze: float = 1.0, brush: bool = true) -> void:
	m.set_shader_parameter("radius", int(GraphicsQuality.knob("paint_radius")) if brush else 0)
	m.set_shader_parameter("shadow_tint", mood.get("paint_shadow", Color("5a2f45")))
	m.set_shader_parameter("light_tint", mood.get("paint_light", Color("ffd7a0")))
	m.set_shader_parameter("shadow_amount", float(mood.get("paint_shadow_amount", 0.4)))
	m.set_shader_parameter("light_amount", float(mood.get("paint_light_amount", 0.2)))
	m.set_shader_parameter("haze_color", mood.get("paint_haze", mood["fog_color"]))
	m.set_shader_parameter("haze_amount", float(mood.get("paint_haze_amount", 0.5)) * haze)
	m.set_shader_parameter("haze_start", float(mood.get("paint_haze_start", 18.0)))
	m.set_shader_parameter("haze_end", float(mood.get("paint_haze_end", 140.0)))
	m.set_shader_parameter("vivid", float(mood.get("paint_vivid", 1.12)))
	m.set_shader_parameter("enabled", 1.0 if enabled else 0.0)


## Graphics setting changed: new brush size on every installed pass.
static func retune(camera: Camera3D) -> void:
	var quad := camera.get_node_or_null(NODE_NAME) as MeshInstance3D if camera else null
	if quad and quad.get_meta(&"brush", true):
		(quad.material_override as ShaderMaterial).set_shader_parameter("radius", int(GraphicsQuality.knob("paint_radius")))


## Turns the whole painted look on or off (surfaces and screen pass) under
## [param root], for comparing with the plain view.
static func set_enabled(root: Node, on: bool) -> void:
	enabled = on
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n.name == NODE_NAME and n is MeshInstance3D:
			((n as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("enabled", 1.0 if on else 0.0)
	SurfaceFX.set_paint(on)
