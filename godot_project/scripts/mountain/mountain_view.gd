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


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.47, 0.72)
	sm.sky_horizon_color = Color(0.93, 0.78, 0.6)
	sm.ground_horizon_color = Color(0.93, 0.78, 0.6)
	sm.ground_bottom_color = Color(0.35, 0.24, 0.17)
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1, 0.88, 0.74)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-30), deg_to_rad(-70), 0)
	add_child(sun)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_SIZE
	camera.near = 1.0
	camera.far = 200.0
	camera.current = true
	add_child(camera)

	_mountain = MeshInstance3D.new()
	add_child(_mountain)
	_trails = MultiMeshInstance3D.new()
	add_child(_trails)
	_flags = Node3D.new()
	add_child(_flags)

	# Foothills and a distant range for depth.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.47, 0.36, 0.24)
	gm.roughness = 1.0
	pm.material = gm
	ground.mesh = pm
	ground.position.y = -0.9
	add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 9:
		var hill := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = rng.randf_range(10, 18)
		cm.height = rng.randf_range(9, 20)
		cm.radial_segments = 7
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(0.55, 0.42, 0.33).lerp(Color(0.72, 0.68, 0.7), rng.randf())
		hm.roughness = 1.0
		cm.material = hm
		hill.mesh = cm
		var ang := lerpf(-2.6, 2.6, float(i) / 8.0) + PI
		hill.position = Vector3(sin(ang) * 48, cm.height * 0.5 - 1.0, cos(ang) * 48 - 10)
		add_child(hill)

	var tent_scene := _tent_mesh()
	_base_tent = tent_scene
	add_child(_base_tent)
	var climber_scene: PackedScene = load("res://assets/characters/climber_placeholder.glb")
	_climber = climber_scene.instantiate()
	_climber.scale = Vector3.ONE * 0.55
	add_child(_climber)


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
	refresh()
	focus_on_current(false)


## Rebuilds trails, flags and the climber for the expedition's state.
func refresh() -> void:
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
