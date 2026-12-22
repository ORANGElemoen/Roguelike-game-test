class_name MountainView
extends Node3D
## The 3D mountain overview (GDD 11.2, decision "isometric 3D for the
## mountain overview"): a stylised mountain with all three acts as colour
## bands, trails winding up its face between route points, and the climber
## standing where the expedition is. Seen through an orthographic
## three-quarter camera that scrolls up the mountain.
##
## Route point badges are drawn by MapMarkerLayer (2D, on top) at the
## positions this view projects. Presentation only.

const TRAIL_VISITED := Color("e8792f")
const TRAIL_OPEN := Color("f6ead2")
const TRAIL_OTHER := Color(0.16, 0.11, 0.09, 0.8)

var expedition: ExpeditionState
var shape: MountainShape
var camera: Camera3D
var focus_y: float = 4.0
var _target_focus: float = 4.0
var _mountain: MeshInstance3D
var _trails: MultiMeshInstance3D
var _climber: Node3D
var _base_tent: Node3D
var _flags: Node3D
var _time: float = 0.0
## Node id -> world position (badge anchor).
var _positions: Dictionary = {}

const CAMERA_PITCH := deg_to_rad(24.0)
const CAMERA_SIZE := 18.5
## Shifts the mountain left of centre so the route panel on the right
## doesn't cover it.
const CAMERA_X := 2.6


var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _scenery: Node3D
var _mood_act: int = -2

const PINE_A := "res://assets/environments/scenery/pine_a.glb"
const PINE_B := "res://assets/environments/scenery/pine_b.glb"
const BOULDER := "res://assets/environments/scenery/boulder.glb"
const ICE_SHARD := "res://assets/environments/scenery/ice_shard.glb"
const FAR_RANGE := "res://assets/environments/scenery/far_range.glb"
## Size of scenery on the map (the mountain is about 27 units across).
const MAP_PROP_SCALE := 0.17


func _ready() -> void:
	# The look (sky, sun, haze) follows the act the climber is in: ActMood.
	_env = WorldEnvironment.new()
	add_child(_env)
	_sun = DirectionalLight3D.new()
	add_child(_sun)
	_fill = DirectionalLight3D.new()
	add_child(_fill)
	_apply_mood(null)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_SIZE
	camera.near = 1.0
	camera.far = 260.0
	camera.current = true
	add_child(camera)
	# Painted shading pass: the map gets the act's painted shade and light
	# colours, but no brush blending or haze, so paths and labels stay crisp.
	PaintedLook.install(camera, ActMood.for_act(null), 0.0, false)

	_mountain = MeshInstance3D.new()
	add_child(_mountain)
	_trails = MultiMeshInstance3D.new()
	add_child(_trails)
	_flags = Node3D.new()
	add_child(_flags)
	_scenery = Node3D.new()
	add_child(_scenery)

	# The plain around the mountain and a ring of distant ranges for depth.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(320, 320)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("5c4b3a")  # muted, so the lit mountain stands out
	gm.roughness = 1.0
	pm.material = gm
	ground.mesh = pm
	ground.position.y = -0.9
	add_child(ground)
	for k in 4:
		var far: Node3D = (load(FAR_RANGE) as PackedScene).instantiate()
		far.scale = Vector3.ONE * 0.6
		far.rotation.y = PI + k * PI * 0.5 + 0.3
		far.position.y = -0.9
		add_child(far)
		SceneryStage.recolour(far, null, Color.WHITE, Color.WHITE, ActMood.for_act(null)["far_rock"])

	var tent_scene := _tent_mesh()
	_base_tent = tent_scene
	add_child(_base_tent)
	var climber_scene: PackedScene = load("res://assets/characters/climber_placeholder.glb")
	_climber = climber_scene.instantiate()
	_climber.scale = Vector3.ONE * 0.55
	add_child(_climber)


## Sets the sky, sun and haze for an act (null: Act I's look).
func _apply_mood(act: ActDefinition) -> void:
	var mood := ActMood.for_act(act)
	# The map is seen from far away with an orthographic camera: much less
	# haze than the climbing view, or the mountain washes out.
	var e := ActMood.make_environment(mood, 0.25)
	e.ambient_light_energy = float(mood["ambient"]) * 0.75
	e.ssao_radius = 2.0
	e.fog_aerial_perspective = 0.0
	_env.environment = e
	ActMood.light(_sun, _fill, mood)
	# A steady three-quarter light across the face, whatever the act.
	_sun.rotation = Vector3(deg_to_rad(-34), deg_to_rad(-52), 0)
	_sun.directional_shadow_max_distance = 120.0
	if camera:
		PaintedLook.install(camera, mood, 0.0, false)


func setup(p_expedition: ExpeditionState) -> void:
	expedition = p_expedition
	var map := expedition.map
	shape = MountainShape.new(map.total_rows(), map.seed)
	var bands: Array = []
	for a in map.act_count():
		var crux := map.node(map.crux_ids[a])
		bands.append([shape.row_y(map.global_row(crux)) + MountainShape.ROW_H * 0.5, map.act(a)])
	_mountain.mesh = shape.build_mesh(bands)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	_mountain.material_override = mat
	_positions.clear()
	for n in map.nodes:
		_positions[n.id] = shape.node_position(n.x, shape.row_y(map.global_row(n)))
	_positions[-1] = shape.node_position(0.5, shape.row_y(0) - MountainShape.ROW_H * 1.1)
	_base_tent.position = _positions[-1] + Vector3(-0.9, -0.15, 0.2)
	_build_scenery(bands)
	refresh()
	focus_on_current(false)


## Rebuilds trails, flags and the climber for the expedition's state.
func refresh() -> void:
	var a := expedition.current_act()
	if a != _mood_act:
		_mood_act = a
		_apply_mood(expedition.map.act(clampi(a, 0, expedition.map.act_count() - 1)))
	_build_trails()
	_place_flags()
	var at: Vector3 = _positions.get(expedition.current_id, _positions[-1])
	_climber.position = at + Vector3(-0.8, 0.0, 0.35)  # beside the badge
	_climber.rotation = Vector3(0, 0, 0)


## World position of a route point (-1 = base camp).
func node_world(id: int) -> Vector3:
	return _positions.get(id, Vector3.ZERO)


func screen_pos(id: int) -> Vector2:
	var p := node_world(id) + Vector3(0, 0.25, 0)
	if camera.is_position_behind(p):
		return Vector2(-999, -999)
	return camera.unproject_position(p)


## Scrolls so the climber's next choices are in view.
func focus_on_current(animate: bool = true) -> void:
	var ys: Array[float] = []
	for n in expedition.reachable():
		ys.append(node_world(n.id).y)
	var y := node_world(expedition.current_id).y
	if not ys.is_empty():
		y = (ys.min() + ys.max()) * 0.5
	set_focus(y + 2.6, animate)


func set_focus(y: float, animate: bool = true) -> void:
	_target_focus = clampf(y, 3.5, shape.peak_y - 4.0) if shape else y
	if not animate:
		focus_y = _target_focus
		_place_camera()


func scroll(rows: float) -> void:
	set_focus(_target_focus + rows * MountainShape.ROW_H)


func _process(delta: float) -> void:
	_time += delta
	if absf(focus_y - _target_focus) > 0.001:
		focus_y = lerpf(focus_y, _target_focus, clampf(delta * 6.0, 0.0, 1.0))
	_place_camera()
	if _climber:
		_climber.rotation.y = sin(_time * 1.3) * 0.25


func _place_camera() -> void:
	# Aim at the mountain's face at the focus height, not its axis, so the
	# route points at that height sit in the middle of the screen.
	var face_z := shape.base_radius(focus_y) * 0.9 if shape else 0.0
	var target := Vector3(CAMERA_X, focus_y, face_z)
	camera.position = target + Vector3(0, sin(CAMERA_PITCH), cos(CAMERA_PITCH)) * 80.0
	camera.look_at(target, Vector3.UP)


# ---- Trails -----------------------------------------------------------------------

func _build_trails() -> void:
	var map := expedition.map
	var visited_edges := {}
	var prev := -1
	for id in expedition.visited:
		visited_edges[Vector2i(prev, id)] = true
		prev = id
	var open := {}
	for n in expedition.reachable():
		open[Vector2i(expedition.current_id, n.id)] = true
	var transforms: Array[Transform3D] = []
	var colours: Array[Color] = []
	var edges: Array = []
	for n in map.start_nodes():
		edges.append(Vector2i(-1, n.id))
	for n in map.nodes:
		for nid in n.next:
			edges.append(Vector2i(n.id, nid))
	for e in edges:
		var col := TRAIL_OTHER
		var w := 1.0
		if visited_edges.has(e):
			col = TRAIL_VISITED
			w = 1.5
		elif open.has(e):
			col = TRAIL_OPEN
			w = 1.6
		_dash_trail(e.x, e.y, col, w, transforms, colours)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3(0.11, 0.05, 0.26)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box.material = m
	mm.mesh = box
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colours[i])
	_trails.multimesh = mm


func _dash_trail(a_id: int, b_id: int, col: Color, width: float, transforms: Array[Transform3D], colours: Array[Color]) -> void:
	var map := expedition.map
	var ya := node_world(a_id).y
	var yb := node_world(b_id).y
	var xa := 0.5 if a_id < 0 else map.node(a_id).x
	var xb := map.node(b_id).x
	var ta := shape.theta_for(xa, ya)
	var tb := shape.theta_for(xb, yb)
	var bend := 0.035 * (1.0 if (a_id + b_id) % 2 == 0 else -1.0)
	var pts: Array[Vector3] = []
	var steps := 24
	for i in steps + 1:
		var t := float(i) / steps
		var y := lerpf(ya, yb, t)
		var th := lerpf(ta, tb, t) + sin(t * PI) * bend
		pts.append(shape.point(th, y) + MountainShape.outward(th) * 0.1)
	# Walk the polyline and drop a dash every 0.36 units, skipping the ends
	# where the badges sit.
	var length := 0.0
	for i in range(1, pts.size()):
		length += pts[i].distance_to(pts[i - 1])
	var d := 0.5
	while d < length - 0.5:
		var acc := 0.0
		for i in range(1, pts.size()):
			var seg := pts[i].distance_to(pts[i - 1])
			if acc + seg >= d:
				var p := pts[i - 1].lerp(pts[i], (d - acc) / maxf(seg, 0.0001))
				var dir := (pts[i] - pts[i - 1]).normalized()
				var out := (p - Vector3(0, p.y, 0)).normalized()
				var basis := Basis.looking_at(dir, out).scaled(Vector3(width, 1.0, 1.0))
				transforms.append(Transform3D(basis, p))
				colours.append(col)
				break
			acc += seg
		d += 0.36


# ---- Flags and the base camp ----------------------------------------------------------

func _place_flags() -> void:
	for c in _flags.get_children():
		c.free()
	for id in expedition.visited:
		var n := expedition.map.node(id)
		if n.is_climb():
			_flags.add_child(_flag(node_world(id) + Vector3(0.55, 0, 0.1)))


static func _flag(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.025
	cm.height = 0.9
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("3a2518")
	cm.material = pm
	pole.mesh = cm
	pole.position.y = 0.45
	root.add_child(pole)
	var cloth := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.38, 0.22, 0.02)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("d8692c")
	bm.material = fm
	cloth.mesh = bm
	cloth.position = Vector3(0.2, 0.78, 0)
	root.add_child(cloth)
	return root


static func _tent_mesh() -> Node3D:
	var root := Node3D.new()
	var tent := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.0, 0.7, 0.8)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("d8692c")
	pm.material = m
	tent.mesh = pm
	tent.position.y = 0.35
	root.add_child(tent)
	return root


# ---- Scenery ----------------------------------------------------------------------------

## Pines on the forest patches of Act I's band and around the foot of the
## mountain, ice blades and boulders higher up. Kept clear of route points
## and trails so nothing hides the map.
func _build_scenery(bands: Array) -> void:
	for c in _scenery.get_children():
		c.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = expedition.map.seed * 31 + 7
	var segments := _trail_segments()
	var pines: Array[Transform3D] = []
	var ice: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var act1_top: float = bands[0][0] if not bands.is_empty() else 12.0
	var act2_top: float = bands[1][0] if bands.size() > 1 else act1_top + 12.0
	for i in 2600:
		var y := rng.randf_range(-0.6, shape.peak_y - 5.0)
		var th := rng.randf_range(-1.75, 1.75)
		var forest := y < act1_top - 0.3
		if forest and not shape.cover_at(th, y) and rng.randf() > 0.08:
			continue
		if not forest and rng.randf() > 0.06:
			continue
		var p := shape.point(th, y)
		if _near_route(p, segments):
			continue
		var out := MountainShape.outward(th)
		var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * MAP_PROP_SCALE * rng.randf_range(0.75, 1.3))
		var t := Transform3D(basis, p - out * 0.05)
		if forest:
			pines.append(t)
		elif y < act2_top:
			if rng.randf() < 0.6:
				ice.append(t)
			else:
				rocks.append(t)
		else:
			rocks.append(t)
	# A forest around the foot of the mountain.
	for i in 220:
		var a := rng.randf_range(-2.0, 2.0)
		var r := rng.randf_range(shape.base_radius(0.0) + 0.6, shape.base_radius(0.0) + 14.0)
		var p := Vector3(sin(a) * r, -0.9, cos(a) * r)
		if _near_route(p, segments) or p.distance_to(_positions[-1]) < 2.5:
			continue
		var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * MAP_PROP_SCALE * rng.randf_range(0.9, 1.6))
		pines.append(Transform3D(basis, p))
	var acts := expedition.map
	_scatter_multimesh(PINE_A, pines, acts.act(0))
	_scatter_multimesh(ICE_SHARD, ice, acts.act(mini(1, acts.act_count() - 1)))
	_scatter_multimesh(BOULDER, rocks, acts.act(acts.act_count() - 1))


func _trail_segments() -> Array:
	var segs: Array = []
	var map := expedition.map
	for n in map.start_nodes():
		segs.append([node_world(-1), node_world(n.id)])
	for n in map.nodes:
		for nid in n.next:
			segs.append([node_world(n.id), node_world(nid)])
	return segs


func _near_route(p: Vector3, segments: Array) -> bool:
	for id in _positions:
		if p.distance_to(_positions[id]) < 0.95:
			return true
	for s in segments:
		var c := Geometry3D.get_closest_point_to_segment(p, s[0], s[1])
		if p.distance_to(c) < 0.55:
			return true
	return false


func _scatter_multimesh(path: String, transforms: Array[Transform3D], act: ActDefinition) -> void:
	if transforms.is_empty():
		return
	var holder: Node3D = (load(path) as PackedScene).instantiate()
	SceneryStage.recolour(holder, act, act.cover_color, act.ground_color, Color.WHITE)
	var src: MeshInstance3D = null
	var stack: Array[Node] = [holder]
	while not stack.is_empty() and src == null:
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			src = n
	if src == null:
		holder.free()
		return
	var mesh: Mesh = src.mesh.duplicate()
	for s in mesh.get_surface_count():
		var m := src.get_active_material(s)
		if m:
			mesh.surface_set_material(s, m)
	holder.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_scenery.add_child(mmi)
