class_name EffectsRig
extends Node3D
## The climbing view's effects (effects pass, 22 Dec 2026), added by
## SceneryStage as the "Effects" node once the set is dressed:
##
## - code-made rock, moss, snow, ground and bark surfaces (SurfaceFX)
## - weather: snow, motes, wind gusts with streaks and spindrift, mist and a
##   bank of volumetric ground fog (WeatherFX)
## - the climber's headlamp and camp lanterns that glow (ClimbLights)
## - the painted look's screen pass on the camera (PaintedLook)
##
## Every few seconds a gust blows through: streaks race past, the snow is
## pushed sideways, snow tears off the crest and the leaves sway harder.
##
## Listens for the Graphics setting (group "graphics_listeners") and
## rebuilds the heavy parts at the new level. Presentation only.

const GUST_MIN := 5.0
const GUST_MAX := 11.0
const GUST_LENGTH := 2.6

var scene: Node3D
var act: ActDefinition
var mood: Dictionary
var faces: PackedVector3Array
var half_w: float = 8.0
var crest: float = 6.0

var surface_materials: Array[ShaderMaterial] = []
var lantern_lights: Array[OmniLight3D] = []
var headlamp: SpotLight3D
var snow: GPUParticles3D
var streaks: GPUParticles3D
var spindrift: GPUParticles3D

var _rng := RandomNumberGenerator.new()
var _gust_in: float = 3.0
var _gust_t: float = -1.0
var _time: float = 0.0
var _weather: Array[Node] = []


static func install(p_scene: Node3D, p_act: ActDefinition, p_faces: PackedVector3Array, p_half_w: float,
		p_crest: float) -> EffectsRig:
	var old := p_scene.get_node_or_null("Effects")
	if old:
		old.free()
	var rig := EffectsRig.new()
	rig.name = "Effects"
	rig.scene = p_scene
	rig.act = p_act
	rig.mood = ActMood.for_act(p_act)
	rig.faces = p_faces
	rig.half_w = p_half_w
	rig.crest = p_crest
	p_scene.add_child(rig)
	return rig


func _ready() -> void:
	add_to_group(&"graphics_listeners")
	_rng.seed = hash(str(act.id if act else &"none", crest))
	_gust_in = _rng.randf_range(2.0, 4.0)
	var terrain: Node3D = scene.get_node("Terrain")
	surface_materials = SurfaceFX.apply(terrain, act)
	var climber: Node3D = scene.get_node_or_null("ClimbPath/ClimberFollow/ClimberRoot")
	if climber:
		headlamp = ClimbLights.headlamp(climber)
	var foot := _foot_spot()
	lantern_lights = ClimbLights.lanterns(terrain, foot, GraphicsQuality.knob("lantern_shadows"))
	ClimbLights.base_camp(terrain, foot)
	var cam: Camera3D = scene.get_node_or_null("Camera")
	if cam:
		PaintedLook.install(cam, mood)
	_build_weather()


func _snowy() -> bool:
	return act != null and act.snowfall > 0.0


func _build_weather() -> void:
	for n in _weather:
		if is_instance_valid(n):
			n.free()
	_weather.clear()
	var k := GraphicsQuality.knobs()
	var scale: float = k["particles"]
	var fog_col: Color = mood["fog_color"]
	var cam: Node3D = scene.get_node_or_null("Camera")
	if cam:
		if _snowy():
			snow = WeatherFX.snowfall(act.snowfall, scale)
			_attach(cam, snow)
		else:
			snow = null
			_attach(cam, WeatherFX.motes(scale))
		streaks = WeatherFX.wind_streaks(scale, Color.WHITE if _snowy() else Color("fff3dc"))
		_attach(cam, streaks)
	if _snowy():
		spindrift = WeatherFX.spindrift(scale, half_w, crest)
		_attach(self, spindrift)
	else:
		spindrift = null
	_attach(self, WeatherFX.mist(scale, fog_col.lerp(Color.WHITE, 0.4), half_w))
	if k["fog_volumes"]:
		# Mountain scale pass: there is no ground now, so the fog bank hangs
		# just under the start ledge, a cloud band clinging to the face.
		var bank := WeatherFX.ground_fog(fog_col, half_w)
		bank.position = Vector3(0, -5.0, -1.0)
		_attach(self, bank)


func _attach(parent: Node, n: Node) -> void:
	parent.add_child(n)
	_weather.append(n)


## Beside the climber's first hold, on the ground.
func _foot_spot() -> Vector3:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	var start := Vector3(-1.6, 0, 1.3)
	if path and path.curve and path.curve.point_count > 0:
		start = path.curve.get_point_position(0)
	var x := start.x + 0.85
	var z := start.z + 0.55
	# The top of the start ledge there (grounded props pass), not whatever
	# ledge triangle happens to come first.
	var y := Grounding.probe_for(scene.get_node("Terrain")).height_at(x, z, start.y + 0.6)
	if is_nan(y):
		y = SceneryStage._ground_y(faces, x, z) if faces.size() > 0 else start.y
	return Vector3(x, y, z)


## Graphics setting changed: new environment, surfaces and weather.
func on_graphics_changed() -> void:
	var env_node: WorldEnvironment = scene.get_node_or_null("WorldEnvironment")
	if env_node:
		env_node.environment = ActMood.make_environment(mood, 1.0, true)
	var sun: DirectionalLight3D = scene.get_node_or_null("Sun")
	if sun:
		ActMood.light(sun, scene.get_node_or_null("Fill"), mood)
	SurfaceFX.retune(surface_materials)
	PaintedLook.retune(scene.get_node_or_null("Camera"))
	var shadows: bool = GraphicsQuality.knob("lantern_shadows")
	for l in lantern_lights:
		if is_instance_valid(l):
			l.shadow_enabled = shadows
	_build_weather()


## True while a gust is blowing (for captures and tests).
func gusting() -> bool:
	return _gust_t >= 0.0


## A gust started (AudioDirector plays a soft whoosh with it).
signal gusted


## Starts a gust now.
func gust() -> void:
	_gust_t = 0.0
	gusted.emit()
	if streaks:
		streaks.restart()
		streaks.emitting = true
	if spindrift:
		spindrift.restart()
		spindrift.emitting = true


func _process(delta: float) -> void:
	_time += delta
	# Gusts.
	var g := 0.0
	if _gust_t >= 0.0:
		_gust_t += delta
		var t := _gust_t / GUST_LENGTH
		g = sin(clampf(t, 0.0, 1.0) * PI)
		if t > 0.55:
			if streaks:
				streaks.emitting = false
			if spindrift:
				spindrift.emitting = false
		if t >= 1.0:
			_gust_t = -1.0
			_gust_in = _rng.randf_range(GUST_MIN, GUST_MAX)
	else:
		_gust_in -= delta
		if _gust_in <= 0.0:
			gust()
	if snow:
		var pm := snow.process_material as ParticleProcessMaterial
		pm.gravity = Vector3(-0.5 - 3.5 * g, -1.1, 0.2 * g)
	for m in FoliageKit.foliage_materials:
		m.set_shader_parameter("wind_strength", 1.0 + 4.0 * g)
	# Lantern flicker: two slow waves and a quick shimmer.
	for i in lantern_lights.size():
		var l := lantern_lights[i]
		if is_instance_valid(l):
			var f := sin(_time * 7.3 + i * 1.7) * 0.06 + sin(_time * 2.1 + i) * 0.05 + sin(_time * 23.0 + i * 3.1) * 0.03
			l.light_energy = 1.3 * (1.0 + f)
