class_name SceneryStage
extends RefCounted
## Dresses the climbing view around the wall (art upgrade, 21 Dec 2026):
## the act's sky, sun and haze (ActMood), a faceted ground with hills, a
## ring of distant peaks, and scattered scenery: pines and boulders on the
## lower slopes, ice blades and snowy boulders higher up, a few pines on the
## crest of the wall in Act I. Moss or snow on rock tops ("cover") takes the
## act's cover colour.
##
## Runs for both the authored Broken Ridge and generated sections, after
## RouteStage. Ends by adding the effects (FoliageKit, EffectsRig). Presentation only: the simulation never reads any of it.
## Scenery is kept out of the way of the climb: nothing is placed between
## the camera and the wall.

const GROUND := "res://assets/environments/scenery/ground.glb"
const FAR_RANGE := "res://assets/environments/scenery/far_range.glb"
const PINE_A := "res://assets/environments/scenery/pine_a.glb"
const PINE_B := "res://assets/environments/scenery/pine_b.glb"
const BOULDER := "res://assets/environments/scenery/boulder.glb"
const ICE_SHARD := "res://assets/environments/scenery/ice_shard.glb"

## Act I's moss and ground when there is no act (the authored set).
const DEFAULT_COVER := Color("5d7a3c")
const DEFAULT_GROUND := Color(0.55, 0.36, 0.24)


static func dress(scene: Node3D, act: ActDefinition) -> void:
	var mood := ActMood.for_act(act)
	var id: StringName = act.id if act != null else &"lower_slopes"
	var env_node: WorldEnvironment = scene.get_node_or_null("WorldEnvironment")
	if env_node:
		env_node.environment = ActMood.make_environment(mood, 1.0, true)
	var sun: DirectionalLight3D = scene.get_node_or_null("Sun")
	if sun:
		var fill: DirectionalLight3D = scene.get_node_or_null("Fill")
		if fill == null:
			fill = DirectionalLight3D.new()
			fill.name = "Fill"
			scene.add_child(fill)
		ActMood.light(sun, fill, mood)
		sun.directional_shadow_max_distance = 45.0

	var terrain: Node3D = scene.get_node("Terrain")
	var old := terrain.get_node_or_null("Scenery")
	if old:
		old.free()
	var root := Node3D.new()
	root.name = "Scenery"
	terrain.add_child(root)
	var flat_ground: Node3D = terrain.get_node_or_null("Ground")
	if flat_ground:
		flat_ground.visible = false

	var generated := terrain.get_node_or_null("Generated") != null
	var half_w := 8.2 if generated else 4.3
	var crest := _crest_y(scene)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(id, crest))

	var ground := _place(root, GROUND, Vector3(0, 0, 0))
	var faces := _faces(ground)
	for k in 4:
		_place(root, FAR_RANGE, Vector3.ZERO, PI + k * PI * 0.5)

	match id:
		&"glacier":
			_scatter(root, rng, faces, [ICE_SHARD], 12, half_w, 0.7, 1.5)
			_scatter(root, rng, faces, [BOULDER], 10, half_w, 0.6, 1.3)
		&"summit_ridge":
			_scatter(root, rng, faces, [BOULDER], 12, half_w, 0.6, 1.5)
			_scatter(root, rng, faces, [ICE_SHARD], 6, half_w, 0.6, 1.2)
		_:
			_scatter(root, rng, faces, [PINE_A, PINE_B], 34, half_w, 0.75, 1.35)
			_scatter(root, rng, faces, [BOULDER], 7, half_w, 0.5, 1.2)
			# A few pines on the crest of the wall, against the sky.
			for i in 5:
				var x := rng.randf_range(-half_w + 0.6, half_w - 0.6)
				if absf(x - _end_x(scene)) < 1.6:
					continue
				_place(root, PINE_B if rng.randf() < 0.6 else PINE_A, Vector3(x, crest - 0.25, rng.randf_range(-0.35, 0.05)),
						rng.randf_range(0, TAU), rng.randf_range(0.45, 0.8))

	var cover: Color = act.cover_color if act != null else DEFAULT_COVER
	var ground_col: Color = act.ground_color if act != null else DEFAULT_GROUND
	recolour(root, act, cover, ground_col, mood["far_rock"])
	# The wall and ledges: cover only (RouteStage already recoloured the rock).
	recolour(terrain, null, cover, ground_col, mood["far_rock"], root)

	# Effects pass: code-grown trees, ferns and vines, then the carved rock
	# surfaces, weather and lights (EffectsRig).
	FoliageKit.decorate(root, scene, id, rng, faces, half_w, crest)
	EffectsRig.install(scene, act, faces, half_w, crest)


## Scatters [param count] props around the wall: on the ground to either
## side and behind it, never in front of the face where the camera looks.
static func _scatter(root: Node3D, rng: RandomNumberGenerator, faces: PackedVector3Array, paths: Array, count: int, half_w: float,
		min_s: float, max_s: float) -> void:
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 20:
		tries += 1
		var x := rng.randf_range(-24.0, 24.0)
		var z := rng.randf_range(-26.0, 6.0)
		var beside := absf(x) > half_w + 1.2
		var behind := z < -3.0
		if not (beside or behind):
			continue
		# Keep the foreground clear: nothing nearer the camera than the
		# wall's front, close to the middle of the view.
		if z > 1.0 and absf(x) < half_w + 5.0:
			continue
		# Straight behind the wall only far back, so nothing looms over the
		# crest above the climber.
		if not beside and z > -14.0:
			continue
		var s := rng.randf_range(min_s, max_s) * (1.0 + maxf(0.0, -z - 8.0) * 0.02)
		_place(root, paths[rng.randi() % paths.size()], Vector3(x, _ground_y(faces, x, z) - 0.08, z), rng.randf_range(0, TAU), s)
		placed += 1


## The ground mesh's triangles (it sits at the origin, unscaled).
static func _faces(ground: Node3D) -> PackedVector3Array:
	var stack: Array[Node] = [ground]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			return (n as MeshInstance3D).mesh.get_faces()
	return PackedVector3Array()


## Height of the ground patch at (x, z), from its triangles.
static func _ground_y(faces: PackedVector3Array, x: float, z: float) -> float:
	var p := Vector2(x, z)
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var c2 := Vector2(c.x, c.z)
		if not Geometry2D.point_is_inside_triangle(p, a2, b2, c2):
			continue
		var v0 := b2 - a2
		var v1 := c2 - a2
		var v2 := p - a2
		var d := v0.x * v1.y - v1.x * v0.y
		if absf(d) < 1e-6:
			continue
		var u := (v2.x * v1.y - v1.x * v2.y) / d
		var v := (v0.x * v2.y - v2.x * v0.y) / d
		return a.y + u * (b.y - a.y) + v * (c.y - a.y)
	return 0.0


static func _crest_y(scene: Node3D) -> float:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve and path.curve.point_count > 0:
		return path.curve.get_point_position(path.curve.point_count - 1).y
	return 6.0


static func _end_x(scene: Node3D) -> float:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve and path.curve.point_count > 0:
		return path.curve.get_point_position(path.curve.point_count - 1).x
	return 0.0


static func _place(parent: Node3D, path: String, pos: Vector3, yaw: float = 0.0, s: float = 1.0) -> Node3D:
	var scene: PackedScene = load(path)
	var n: Node3D = scene.instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	return n


## Gives the kit's act-coloured materials their colours: "cover" (moss or
## snow), "ground", "far_rock" and, when [param act] is given, the rock.
## Also makes sure the baked vertex shading is used. Skips [param skip].
static func recolour(root: Node, act: ActDefinition, cover: Color, ground_col: Color, far_rock: Color,
		skip: Node = null) -> void:
	var cache := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == skip:
			continue
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as StandardMaterial3D
			if mat == null:
				continue
			if not cache.has(mat):
				cache[mat] = _recoloured(mat, act, cover, ground_col, far_rock)
			if cache[mat] != mat:
				mi.set_surface_override_material(s, cache[mat])


static func _recoloured(mat: StandardMaterial3D, act: ActDefinition, cover: Color, ground_col: Color,
		far_rock: Color) -> StandardMaterial3D:
	var name := mat.resource_name
	var copy: StandardMaterial3D = mat.duplicate()
	copy.vertex_color_use_as_albedo = true
	if name.contains("cover"):
		copy.albedo_color = cover
		copy.roughness = 0.85 if cover.get_luminance() > 0.7 else 0.95
	elif name.contains("ground"):
		copy.albedo_color = ground_col
	elif name.contains("far_rock"):
		copy.albedo_color = far_rock
	elif act != null and mat.albedo_color.get_luminance() < 0.8 and (name.contains("sandstone") or name.contains("rock_grey")):
		var k := clampf(mat.albedo_color.get_luminance() / RouteStage.KIT_ROCK.get_luminance(), 0.3, 1.6)
		copy.albedo_color = Color(act.rock_color.r * k, act.rock_color.g * k, act.rock_color.b * k)
	return copy
