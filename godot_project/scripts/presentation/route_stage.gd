class_name RouteStage
extends RefCounted
## Builds the climbing view's set for a generated section: the climb path
## (one curve point per beat), cliff faces stacked to the route's height,
## ledges under hard moves and resting ledges, loose rock at hazards, and
## the act's look (rock colour, sky, ground, snowfall).
##
## Hand-made sections (The Broken Ridge) keep their authored set; this is
## only used when the scene is given another route. Presentation only: the
## simulation never reads any of it.

const CLIFF := "res://assets/environments/cliff_face.glb"
## Variants with other strata and cracks, mixed in so long walls don't repeat.
const CLIFF_VARIANTS := ["res://assets/environments/cliff_face.glb", "res://assets/environments/cliff_face_b.glb", "res://assets/environments/cliff_face_c.glb"]
const LEDGE_SMALL := "res://assets/environments/ledge_small.glb"
const LEDGE_REST := "res://assets/environments/ledge_rest.glb"
const LOOSE_ROCK := "res://assets/environments/loose_rock.glb"
## Albedo of the cliff kit's main sandstone, used to recolour it per act.
const KIT_ROCK := Color("c98a55")

## The authored props of the hand-made set, hidden for generated routes.
const AUTHORED_PROPS := ["CliffLeft", "CliffRight", "LedgeSmall", "LedgeRest", "LooseRock", "BoulderBase"]


## Replaces the scene's authored set with one built for [param route].
## Returns the curve point index where each beat ends.
static func build(scene: Node3D, route: RouteDefinition, act: ActDefinition) -> PackedInt32Array:
	var terrain: Node3D = scene.get_node("Terrain")
	for prop_name in AUTHORED_PROPS:
		var prop := terrain.get_node_or_null(prop_name)
		if prop:
			prop.visible = false
	var old := terrain.get_node_or_null("Generated")
	if old:
		old.free()
	var set_root := Node3D.new()
	set_root.name = "Generated"
	terrain.add_child(set_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(route.id))
	var curve := Curve3D.new()
	var p := Vector3(-1.6, 0.0, 1.3)
	curve.add_point(p)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var ends := PackedInt32Array()
	for i in route.beats.size():
		var beat: BeatDefinition = route.beats[i]
		var last := i == route.beats.size() - 1
		var start := p
		if beat.is_rest():
			p = Vector3(clampf(p.x + side * 1.1, -2.6, 2.6), p.y + 0.35, 1.25)
			# Front edge level with the climber so the ledge never hides them.
			_place(set_root, LEDGE_REST, p + Vector3(-0.3 * side, -0.55, -1.2), rng.randf_range(-0.1, 0.1))
		else:
			var dy := 1.05 + (0.35 if beat.is_difficult else 0.0) + (0.25 if beat.is_dangerous else 0.0)
			var dx := side * rng.randf_range(0.5, 0.95)
			if absf(p.x + dx) > 2.6:
				side = -side
				dx = -dx
			p = Vector3(p.x + dx, p.y + dy, rng.randf_range(1.2, 1.35))
			if beat.has_hazard():
				# On the wall behind the line, so it never hides the climber.
				var rock := start.lerp(p, 0.55)
				_place(set_root, LOOSE_ROCK, Vector3(rock.x + 0.35 * side, rock.y - 0.1, 0.65), rng.randf_range(0, TAU), 0.9)
			elif beat.is_difficult and not last:
				_place(set_root, LEDGE_SMALL, p + Vector3(-0.3, -0.4, -0.85), rng.randf_range(-0.15, 0.15))
		if last:
			p = Vector3(p.x - side * 0.3, p.y + 0.55, 0.3)  # step onto the top
		curve.add_point(p)
		ends.append(curve.point_count - 1)
		if rng.randf() < 0.6:
			side = -side

	var path: Path3D = scene.get_node("ClimbPath")
	path.curve = curve

	# Cliff faces from the top down: the top row's crest meets the last
	# point. The kit's face is 6.24 m tall and reaches z = 1.2 at its front,
	# so walls sit back far enough for the climber (z >= 1.2) to stay in front.
	var top_y := p.y
	var k := 0
	while true:
		var y := top_y - 6.1 - 5.4 * k
		if y < -5.4:
			break
		for x in [-6.0, -2.0, 2.0, 6.0]:
			_place(set_root, CLIFF_VARIANTS[rng.randi() % CLIFF_VARIANTS.size()], Vector3(x, y, -0.4 - 0.1 * k + rng.randf_range(-0.2, 0.0)))
		k += 1
	_place(set_root, LOOSE_ROCK, Vector3(-2.8, 0, 1.4), 1.0)  # a boulder at the foot
	apply_look(scene, act, set_root)
	return ends


## Colours the set and the world for the act.
static func apply_look(scene: Node3D, act: ActDefinition, set_root: Node3D = null) -> void:
	if act == null:
		return
	var env_node: WorldEnvironment = scene.get_node_or_null("WorldEnvironment")
	if env_node and env_node.environment:
		var env: Environment = env_node.environment.duplicate(true)
		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
		if sky_mat:
			sky_mat.sky_top_color = act.sky_top_color
			sky_mat.sky_horizon_color = act.sky_horizon_color
			sky_mat.ground_horizon_color = act.sky_horizon_color
		env_node.environment = env
	var ground: MeshInstance3D = scene.get_node_or_null("Terrain/Ground")
	if ground:
		var m := StandardMaterial3D.new()
		m.albedo_color = act.ground_color
		m.roughness = 0.95
		ground.material_override = m
	if set_root != null and not act.rock_color.is_equal_approx(KIT_ROCK):
		_recolour(set_root, act)
	if act.snowfall > 0.0:
		_add_snowfall(scene, act.snowfall)


static func _place(parent: Node3D, path: String, pos: Vector3, yaw: float = 0.0, s: float = 1.0) -> Node3D:
	var scene: PackedScene = load(path)
	var n: Node3D = scene.instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	return n


## Swaps the kit's sandstone for the act's rock, keeping light and dark
## shades and leaving snow white.
static func _recolour(root: Node, act: ActDefinition) -> void:
	var cache := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as StandardMaterial3D
			if mat == null or mat.resource_name.contains("cover"):
				continue  # moss / snow: SceneryStage gives it the act's cover colour
			if not cache.has(mat):
				var lum := mat.albedo_color.get_luminance()
				var copy: StandardMaterial3D = mat.duplicate()
				if lum < 0.8:
					var k := clampf(lum / KIT_ROCK.get_luminance(), 0.3, 1.6)
					copy.albedo_color = Color(act.rock_color.r * k, act.rock_color.g * k, act.rock_color.b * k)
				cache[mat] = copy
			mi.set_surface_override_material(s, cache[mat])


static func _add_snowfall(scene: Node3D, amount: float) -> void:
	var cam: Node3D = scene.get_node_or_null("Camera")
	if cam == null or cam.get_node_or_null("Snowfall"):
		return
	var p := CPUParticles3D.new()
	p.name = "Snowfall"
	p.amount = int(80 + 320 * amount)
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	# Keep flakes 4.5 to 9.5 m in front of the camera so none pass right
	# by the lens as big blobs.
	p.emission_box_extents = Vector3(9, 0.5, 2.5)
	p.position = Vector3(0, 5, -7)
	p.direction = Vector3(-0.4, -1, 0)
	p.spread = 12.0
	p.gravity = Vector3(-0.6, -1.2, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.scale_amount_min = 0.025
	p.scale_amount_max = 0.05
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.9)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = m
	p.mesh = mesh
	p.local_coords = false
	cam.add_child(p)
