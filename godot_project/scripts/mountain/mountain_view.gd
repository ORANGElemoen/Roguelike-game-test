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
var _walker: ClimberAnimator
## The walk from the inn's door to base camp during the glide: from, to (world).
var _walk_from := Vector3.INF
var _walk_to := Vector3.INF
## The Sent-Down Inn at base camp (Blender model plan, 22 Dec 2026): the
## lore makes the inn base camp, so it stands where a drawn tent used to.
var _inn: Node3D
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
## Grounded props pass: the plain, for the base camp to stand on.
var _plain_probe: GroundProbe
var _climber_yaw: float = 0.0
var _climber_perch: Node3D
## The camera's glide from the Sent-Down Inn up to base camp at the start
## of a run (glide_from_inn): 0 close on the inn, 1 the usual view.
var _glide: float = 1.0
var _glide_tween: Tween
## The glide ended (it ran its course or a key skipped it).
signal glide_finished

const PINE_A := "res://assets/environments/scenery/pine_a.glb"
const PINE_B := "res://assets/environments/scenery/pine_b.glb"
const BOULDER := "res://assets/environments/scenery/boulder.glb"
const ICE_SHARD := "res://assets/environments/scenery/ice_shard.glb"
const FAR_RANGE := "res://assets/environments/scenery/far_range.glb"
## Size of scenery on the map (the mountain is about 27 units across).
const MAP_PROP_SCALE := 0.17
const LEDGE_SMALL := "res://assets/environments/ledge_small.glb"
## Height of the plain around the mountain.
const PLAIN_Y := -0.9
## Radius (before scale) of the part of a pine that touches the ground.
const TRUNK_RADIUS := 0.35
## Scale of the rock perch under the climber and under each flag.
const CLIMBER_PERCH := 0.62
const FLAG_PERCH := 0.4
## The Sent-Down Inn (blender_source/props/build_lore_kit.py), about 9 m
## across, shrunk to the map's scale. It stands on the plain left of the
## base camp badge, clear of the climber, the badge and the first trails.
const INN := "res://assets/props/sent_down_inn.glb"
## The flag on every climbed point (build_map_flag.py); a drawn one if missing.
const FLAG := "res://assets/props/map_flag.glb"
const INN_SCALE := 0.17
const INN_OFFSET := Vector3(-2.3, 0.0, -0.2)
## Turned a little so its left gable shows as well as the front.
const INN_YAW := 0.35
## Room the inn needs on the plain (its outline's half-diagonal at map scale).
const INN_RADIUS := 1.0
## The glide from the inn: how long, how close it starts (times the usual
## view's size) and where on the inn it starts aimed.
const GLIDE_TIME := 2.6
const GLIDE_START_ZOOM := 0.3
const GLIDE_INN_AIM := Vector3(0.0, 0.7, 0.0)
## The climber's size on the map.
const CLIMBER_SCALE := 0.55
## The inn's doorstep, in the inn model's own space (its door faces +Z).
const INN_DOORSTEP := Vector3(0.0, 0.0, 3.0)
## Share of the glide before Jeff steps out, and where he arrives.
const WALK_START := 0.08
const WALK_END := 0.9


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
	ground.position.y = PLAIN_Y
	add_child(ground)
	_plain_probe = GroundProbe.from_nodes([ground])
	for k in 4:
		var far: Node3D = (load(FAR_RANGE) as PackedScene).instantiate()
		far.scale = Vector3.ONE * 0.6
		far.rotation.y = PI + k * PI * 0.5 + 0.3
		far.position.y = -0.9
		add_child(far)
		SceneryStage.recolour(far, null, Color.WHITE, Color.WHITE, ActMood.for_act(null)["far_rock"])

	_inn = _inn_model()
	add_child(_inn)
	Grounding.mark(_inn, 0.01)
	var climber_scene: PackedScene = load("res://assets/characters/climber_placeholder.glb")
	# Jeff stands still on the map, but walks from the inn to base camp in
	# the glide at the start of a run (v0.2), so his animator rides along.
	_walker = ClimberAnimator.new()
	_walker.name = "Climber"
	_walker.add_child(climber_scene.instantiate())
	_climber = _walker
	_climber.scale = Vector3.ONE * CLIMBER_SCALE
	add_child(_climber)
	_walker.hold_still()
	Grounding.mark(_climber, 0.0, 0.25)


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
	_inn.position = _on_plain(_positions[-1] + INN_OFFSET, INN_RADIUS)
	_inn.rotation.y = INN_YAW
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
	# Beside the badge. Grounded props pass: at base camp on the plain, on
	# the face on a rock perch sticking out of it, never in the air.
	if is_instance_valid(_climber_perch):
		_climber_perch.free()
	var spot := at + Vector3(-0.8, 0.0, 0.35)
	if expedition.current_id < 0:
		_climber.position = _on_plain(spot + Vector3(0.0, 0.0, 0.6), 0.25)
		_climber_yaw = 0.0
	else:
		var perch := _perch(spot, CLIMBER_PERCH, expedition.map.act(expedition.map.node(expedition.current_id).act))
		_climber_perch = perch["node"]
		_climber.position = perch["top"]
		_climber_yaw = perch["yaw"]
	_climber.rotation = Vector3(0, _climber_yaw, 0)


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
	if _walk_from != Vector3.INF:
		_update_walk()
	elif _climber:
		_climber.rotation.y = _climber_yaw + sin(_time * 1.3) * 0.25


## The glide at the start of a run: Jeff steps out of the inn's door and
## walks to his place at base camp while the camera pulls back.
func _begin_walk() -> void:
	if _walker == null or expedition == null or expedition.current_id >= 0:
		return
	_walk_to = _climber.position
	_walk_from = _inn.position + Basis(Vector3.UP, _inn.rotation.y) * (INN_DOORSTEP * INN_SCALE)
	_walk_from.y = _walk_to.y
	_walker.wake()
	_update_walk()


func _update_walk() -> void:
	var u := clampf((_glide - WALK_START) / (WALK_END - WALK_START), 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var span := _walk_to - _walk_from
	_climber.position = _walk_from + span * e
	if u < 1.0:
		_climber.rotation.y = atan2(span.x, span.z)
		_walker.drive(ClimberAnimator.State.WALK, span.length() * e / (ClimberAnimator.WALK_STRIDE * CLIMBER_SCALE))
	else:
		# There: he turns to face the camera and stands still.
		_end_walk()


func _end_walk() -> void:
	if _walk_from == Vector3.INF:
		return
	_climber.position = _walk_to
	_climber.rotation.y = _climber_yaw
	_walk_from = Vector3.INF
	_walk_to = Vector3.INF
	_walker.hold_still()


## True while Jeff walks from the inn to base camp (tests and captures).
func is_walking_out() -> bool:
	return _walk_from != Vector3.INF


func _place_camera() -> void:
	# Aim at the mountain's face at the focus height, not its axis, so the
	# route points at that height sit in the middle of the screen.
	var face_z := shape.base_radius(focus_y) * 0.9 if shape else 0.0
	var target := Vector3(CAMERA_X, focus_y, face_z)
	var cam_size := CAMERA_SIZE
	if _glide < 1.0 and _inn != null:
		# Start close on the inn's door and ease out to the usual view.
		var e := _glide * _glide * (3.0 - 2.0 * _glide)
		target = (_inn.position + GLIDE_INN_AIM).lerp(target, e)
		cam_size = lerpf(CAMERA_SIZE * GLIDE_START_ZOOM, CAMERA_SIZE, e)
	camera.size = cam_size
	camera.position = target + Vector3(0, sin(CAMERA_PITCH), cos(CAMERA_PITCH)) * 80.0
	camera.look_at(target, Vector3.UP)


## The start of a run (the morning at the inn, RunOpening): the camera
## starts close on the Sent-Down Inn and glides out and up to base camp
## over [param seconds]. Any key or click finishes it at once. Await it.
func glide_from_inn(seconds: float = GLIDE_TIME) -> void:
	if _inn == null or not is_inside_tree():
		return
	_glide = 0.0
	_begin_walk()
	_place_camera()
	_glide_tween = create_tween()
	_glide_tween.tween_property(self, "_glide", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glide_tween.tween_callback(_end_glide)
	await glide_finished


func is_gliding() -> bool:
	return _glide < 1.0


func skip_glide() -> void:
	if _glide < 1.0:
		_end_glide()


func _end_glide() -> void:
	if _glide_tween != null and _glide_tween.is_valid():
		_glide_tween.kill()
	_glide = 1.0
	_end_walk()
	_place_camera()
	glide_finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _glide >= 1.0:
		return
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		skip_glide()
		get_viewport().set_input_as_handled()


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
			# On a little rock perch on the face (grounded props pass).
			var perch := _perch(node_world(id) + Vector3(0.55, 0, 0.1), FLAG_PERCH, expedition.map.act(n.act), _flags)
			_flags.add_child(Grounding.mark(_flag(perch["top"]), 0.0, 0.05))


static func _flag(at: Vector3) -> Node3D:
	if ResourceLoader.exists(FLAG):
		var model: Node3D = (load(FLAG) as PackedScene).instantiate()
		model.name = "MapFlag"
		model.position = at
		return model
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


## [param p] moved out from the mountain's foot until [param radius] of
## clearance stays between it and the face, and set on the plain.
func _on_plain(p: Vector3, radius: float) -> Vector3:
	var th := atan2(p.x, p.z)
	var out := MountainShape.outward(th)
	var q := Vector3(p.x, PLAIN_Y, p.z)
	if shape:
		var need := shape.radius(th, PLAIN_Y + 0.1) + radius + 0.05
		var have := Vector2(q.x, q.z).length()
		if have < need:
			q += out * (need - have)
	if _plain_probe:
		var h := _plain_probe.height_at(q.x, q.z)
		if not is_nan(h):
			q.y = h
	return q


## A small rock ledge sticking out of the face near [param near], its back
## buried in the rock and its top level with [param near]'s height. Returns
## {"node", "top" (the middle of its top surface), "yaw" (facing out)}.
func _perch(near: Vector3, s: float, act: ActDefinition, parent: Node3D = null) -> Dictionary:
	var th := atan2(near.x, near.z)
	var out := MountainShape.outward(th)
	var surface := shape.point(th, near.y)
	var ledge: Node3D = (load(LEDGE_SMALL) as PackedScene).instantiate()
	ledge.scale = Vector3.ONE * s
	ledge.rotation.y = th  # its depth (+z) points out of the face
	# The kit ledge is 1.07 m deep and 0.48 m tall; bury its back 0.3 m.
	ledge.position = surface - out * (0.3 * s) + Vector3(0, -0.48 * s, 0)
	(parent if parent != null else self).add_child(ledge)
	SceneryStage.recolour(ledge, act, act.cover_color, act.ground_color, Color.WHITE)
	var top := surface + out * (0.35 * s)
	var h := GroundProbe.from_nodes([ledge]).height_at(top.x, top.z)
	if not is_nan(h):
		top.y = h
	return {"node": ledge, "top": top, "yaw": th}


## The inn's model, or a drawn tent if the file is missing.
static func _inn_model() -> Node3D:
	if ResourceLoader.exists(INN):
		var inn: Node3D = (load(INN) as PackedScene).instantiate()
		inn.name = "SentDownInn"
		inn.scale = Vector3.ONE * INN_SCALE
		return inn
	return _tent_mesh()


## Today's mountain (null before setup): the walk out of the inn at the
## start of a run (WalkOutFilm) shows it far off.
func mountain_mesh() -> Mesh:
	return _mountain.mesh if _mountain else null


## The inn as it stands (null before setup), for checks and captures.
func inn() -> Node3D:
	return _inn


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
		var yaw := rng.randf_range(0, TAU)
		var sc := MAP_PROP_SCALE * rng.randf_range(0.75, 1.3)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
		var kind := 0 if forest else (1 if y < act2_top and rng.randf() < 0.6 else 2)
		# Grounded props pass: the face is close to vertical, so a prop whose
		# middle sits on it has half its base in the air. Push each one in by
		# its base's radius so all of its base is in the rock.
		var r := TRUNK_RADIUS if kind == 0 else _base_radius(ICE_SHARD if kind == 1 else BOULDER)
		var t := Transform3D(basis, p - out * (r * sc + 0.01))
		if kind == 0:
			pines.append(t)
		elif kind == 1:
			ice.append(t)
		else:
			rocks.append(t)
	# A forest around the foot of the mountain.
	for i in 220:
		var a := rng.randf_range(-2.0, 2.0)
		var r := rng.randf_range(shape.base_radius(0.0) + 0.6, shape.base_radius(0.0) + 14.0)
		var p := Vector3(sin(a) * r, PLAIN_Y, cos(a) * r)
		if _near_route(p, segments) or p.distance_to(_positions[-1]) < 2.5:
			continue
		if Vector2(p.x - _inn.position.x, p.z - _inn.position.z).length() < INN_RADIUS + 0.7:
			continue  # keep the trees out of the inn
		var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * MAP_PROP_SCALE * rng.randf_range(0.9, 1.6))
		pines.append(Transform3D(basis, p))
	var acts := expedition.map
	_scatter_multimesh(PINE_A, pines, acts.act(0))
	_scatter_multimesh(ICE_SHARD, ice, acts.act(mini(1, acts.act_count() - 1)))
	_scatter_multimesh(BOULDER, rocks, acts.act(acts.act_count() - 1))


## Half the smaller side of a model's base, for pushing it into the face.
static func _base_radius(path: String) -> float:
	var box := Grounding.model_box(path)
	return minf(box.size.x, box.size.z) * 0.5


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
