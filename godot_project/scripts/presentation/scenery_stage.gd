class_name SceneryStage
extends RefCounted
## Dresses the climbing view around the wall (art upgrade, 21 Dec 2026):
## the act's sky, sun and haze (ActMood), the mountain around and below the
## climb (MountainBackdrop: the face dropping into a cloud sea, distant
## ranges, the shoulder above), and scattered scenery: pines and boulders on the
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
const PINE_A_CARDS := "res://assets/environments/scenery/pine_a_cards.glb"
const PINE_B_CARDS := "res://assets/environments/scenery/pine_b_cards.glb"
const BROADLEAF_A := "res://assets/environments/scenery/broadleaf_a.glb"
const BROADLEAF_B := "res://assets/environments/scenery/broadleaf_b.glb"
const SHRUB_A := "res://assets/environments/scenery/shrub_a.glb"
const SHRUB_B := "res://assets/environments/scenery/shrub_b.glb"
const SHRUB_DEAD := "res://assets/environments/scenery/shrub_dead.glb"
const BOULDER := "res://assets/environments/scenery/boulder.glb"
const ICE_SHARD := "res://assets/environments/scenery/ice_shard.glb"
const ICE_SEEP := "res://assets/environments/scenery/ice_seep.glb"
const ICE_ICICLES := "res://assets/environments/scenery/ice_icicles.glb"
const ICE_ICICLES_SMALL := "res://assets/environments/scenery/ice_icicles_small.glb"
const CLIFF_OVERHANG := "res://assets/environments/cliff_overhang.glb"
const CREST_CORNICE := "res://assets/environments/scenery/crest_cornice.glb"
## Lore props (Blender model plan, 22 Dec 2026; blender_source/props/build_lore_kit.py).
const SUMMIT_REGISTER := "res://assets/props/summit_register.glb"
const APEX_TENT := "res://assets/props/apex_tent.glb"
## Gerald the marmot (blender_source/characters/build_gerald.py), by the
## base camp tent at the start of Act I climbs.
const GERALD := "res://assets/characters/gerald.glb"
## Room Gerald keeps from where Jeff starts (m, flat distance).
const GERALD_ROOM := 0.9
## Where the register stands from the spot where Jeff tops out: to his right
## (the camera's side, so it shows beside him, not behind him) and a step
## back from the lip. Tried in turn until one has ground under it.
const REGISTER_SPOTS: Array[Vector2] = [Vector2(1.05, -0.6), Vector2(1.2, -0.9), Vector2(0.95, -1.2),
		Vector2(1.45, -0.6), Vector2(1.1, -1.6), Vector2(1.5, -1.5), Vector2(-1.1, -0.9), Vector2(-1.3, -1.4),
		Vector2(1.2, -2.1), Vector2(-1.2, -2.1)]

## Act I's moss and ground when there is no act (the authored set).
## Where the front of the wall sits (the face has relief of a few cm to 0.2 m).
const WALL_Z := 0.25
const DEFAULT_COVER := Color("5d7a3c")
const DEFAULT_GROUND := Color(0.55, 0.36, 0.24)
## Radius of the part of each tree that touches the ground (its trunk and
## roots); the crown may spread past a ledge's edge, the trunk may not.
const TRUNK_RADIUS := 0.35
## How uneven the ground under a rock or shrub may be before it would show
## a gap on its low side.
const MAX_SPREAD := 0.35
const TREES := [PINE_A, PINE_B, PINE_A_CARDS, PINE_B_CARDS, BROADLEAF_A, BROADLEAF_B]


## [param summit]: this is the expedition's last climb (the Act III major
## challenge), so the summit register stands at the top.
static func dress(scene: Node3D, act: ActDefinition, summit: bool = false) -> void:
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

	# Mountain scale pass: no flat ground. The climb starts from a ledge high
	# on a buttress; the face drops away into a sea of cloud with the valley
	# and distant ranges far below (MountainBackdrop). Things stand on the
	# start ledge and the shoulder above the crest.
	var faces := MountainBackdrop.build(root, scene, act, crest, mood)

	_overhangs(root, scene, rng, half_w, crest)
	# Grounded props pass: every surface built so far (the route's ledges,
	# the bivouac ledge, the shoulder, the face) is what props stand on.
	var probe := Grounding.probe_for(terrain, true)

	match id:
		&"glacier":
			_scatter(root, rng, probe, faces, [ICE_SHARD], 12, half_w, 0.7, 1.5)
			_scatter(root, rng, probe, faces, [BOULDER], 10, half_w, 0.6, 1.3)
			_scatter(root, rng, probe, faces, [SHRUB_DEAD], 9, half_w, 0.8, 1.4)
			_ice_on_wall(root, scene, rng, half_w, crest)
		&"summit_ridge":
			_scatter(root, rng, probe, faces, [BOULDER], 12, half_w, 0.6, 1.5)
			_scatter(root, rng, probe, faces, [ICE_SHARD], 6, half_w, 0.6, 1.2)
			_scatter(root, rng, probe, faces, [SHRUB_DEAD], 6, half_w, 0.8, 1.3)
			# On the summit climb the crest stays clear round the top, so the
			# register beside Jeff is in plain view.
			_cornices(root, scene, half_w, crest, 4.8 if summit else 2.6)
		_:
			# Pines with needle cards, hand-modelled broadleaf trees and shrubs
			# (Blender job 4, 22 Dec 2026) beside the code-grown trees.
			_scatter(root, rng, probe, faces, [PINE_A_CARDS, PINE_B_CARDS], 30, half_w, 0.75, 1.35)
			_scatter(root, rng, probe, faces, [BROADLEAF_A, BROADLEAF_B], 6, half_w, 0.8, 1.3)
			_scatter(root, rng, probe, faces, [SHRUB_A, SHRUB_B], 16, half_w, 0.8, 1.5)
			_scatter(root, rng, probe, faces, [BOULDER], 7, half_w, 0.5, 1.2)
			# Shrubs and a broadleaf tree at each end of the wall, where the camera sees them.
			for side: float in [-1.0, 1.0]:
				# Mountain scale pass: the wall's ends drop away now, so these
				# stand on the shoulder above, as near the end as it reaches.
				var tx: float = side * (half_w + rng.randf_range(2.6, 3.6))
				var tree: String = BROADLEAF_A if side < 0.0 else BROADLEAF_B
				_place_back(root, probe, faces, tree, tx, rng.randf_range(-3.0, -1.0), rng.randf_range(0, TAU), rng.randf_range(0.9, 1.2), 0.08)
				for i in 3:
					var sx: float = side * (half_w + rng.randf_range(1.2, 3.4))
					var shrub: String = SHRUB_A if rng.randf() < 0.5 else SHRUB_B
					_place_back(root, probe, faces, shrub, sx, rng.randf_range(-0.8, 0.7), rng.randf_range(0, TAU), rng.randf_range(0.9, 1.4), 0.05)
			# A few pines on the crest of the wall, against the sky.
			for i in 5:
				var x := rng.randf_range(-half_w + 0.6, half_w - 0.6)
				if absf(x - _end_x(scene)) < 1.6:
					continue
				var pine: String = PINE_B_CARDS if rng.randf() < 0.6 else PINE_A_CARDS
				var pz := rng.randf_range(-0.35, 0.05)
				var yaw := rng.randf_range(0, TAU)
				var ps := rng.randf_range(0.45, 0.8)
				var py := Grounding.spot(probe, Grounding.base_box(Grounding.model_box(pine), TRUNK_RADIUS), x, pz, yaw, ps)
				if is_nan(py):
					continue  # the trunk would hang over the lip
				Grounding.mark(_place(root, pine, Vector3(x, py - 0.1, pz), yaw, ps), 0.1, TRUNK_RADIUS)

	var cover: Color = act.cover_color if act != null else DEFAULT_COVER
	var ground_col: Color = act.ground_color if act != null else DEFAULT_GROUND
	recolour(root, act, cover, ground_col, mood["far_rock"])
	# The wall and ledges: cover only (RouteStage already recoloured the rock).
	recolour(terrain, null, cover, ground_col, mood["far_rock"], root)

	# Effects pass: code-grown trees, ferns and vines, then the carved rock
	# surfaces, weather and lights (EffectsRig).
	FoliageKit.decorate(root, scene, id, rng, faces, half_w, crest)
	# The climb's start and top stand on the real ground (RouteStage); the
	# lights and base camp below go by where he starts.
	RouteStage.settle_on_ground(scene)
	EffectsRig.install(scene, act, faces, half_w, crest)
	# Every standing prop (the trees and rocks here, the foot boulder, the
	# base camp and lanterns) on the surface under it.
	Grounding.settle_all(terrain, probe)
	# The story's props, placed last on settled ground: the summit register
	# beside where Jeff tops out on the final climb, the Apex lot's camp on
	# the shoulder above every other Act III climb (the lore has them camp
	# on the ridge). See documentation/BLENDER_MODEL_PLAN.md.
	if summit:
		_summit_register(root, scene, probe)
	elif id == &"summit_ridge":
		_apex_camp(root, scene, probe)
	elif id == &"lower_slopes":
		_gerald(root, terrain, scene, probe)


## Gerald the marmot sitting up by the base camp tent with a stolen biscuit
## (LORE.md: he steals Jeff's lunch). Beside the tent, clear of Jeff's start,
## the stove, the rope, the lanterns and the wall. Any fern or shrub that
## would poke into him is cleared; the camp itself never moves.
static func _gerald(root: Node3D, terrain: Node3D, scene: Node3D, probe: GroundProbe) -> Node3D:
	var camp := terrain.get_node_or_null("BaseCamp")
	if camp == null or not ResourceLoader.exists(GERALD):
		return null
	var tent: Node3D = null
	for c in camp.get_children():
		if (c as Node).scene_file_path.contains("camp_tent"):
			tent = c
	if tent == null:
		return null
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	var start: Vector3 = path.curve.get_point_position(0) if path and path.curve.point_count > 0 else Vector3.ZERO
	var tb := GroundProbe.world_aabb(tent)
	var model := Grounding.model_box(GERALD)
	# The camp and its lanterns are what he must never touch.
	var camp_boxes: Array[AABB] = []
	for n in Grounding.marked_props(terrain):
		if camp.is_ancestor_of(n) or n.name == "Lantern":
			camp_boxes.append(GroundProbe.world_aabb(n))
	# Spots round the tent, nearest its front corner on Jeff's side first.
	var want := Vector3(tb.position.x - 0.25, 0.0, tb.end.z - 0.1)
	var spots: Array[Vector3] = []
	for dx in range(-8, 13):
		for dz in range(-6, 7):
			spots.append(Vector3(tb.position.x - 1.0 + dx * 0.2, 0.0, tb.end.z - 1.0 + dz * 0.2))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(want) < b.distance_squared_to(want))
	var yaw := 0.35  # turned a little towards the camera
	for p in spots:
		if Vector2(p.x - start.x, p.z - start.z).length() < GERALD_ROOM:
			continue
		var y := Grounding.spot(probe, model, p.x, p.z, yaw, 1.0, 0.12, tb.position.y + 1.0)
		if is_nan(y):
			continue
		var box := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.z)) * model
		if box.intersects(tb.grow(0.08)) or camp_boxes.any(func(b: AABB) -> bool: return b.grow(0.05).intersects(box)):
			continue
		var wall := Grounding.wall_front(terrain, box.position.x, box.end.x, box.position.y + 0.05, box.end.y)
		if box.position.z < wall + 0.05:
			continue
		var g := _place(root, GERALD, Vector3(p.x, y - 0.01, p.z), yaw)
		g.name = "Gerald"
		Grounding.mark(g, 0.01)
		_clear_round(root, g)
		return g
	return null


## The summit register (LORE.md: "a tin box, painted red once, chained to an
## iron stake in the rock") on the shoulder beside the top of the climb.
static func _summit_register(root: Node3D, scene: Node3D, probe: GroundProbe) -> Node3D:
	var top := _end_point(scene)
	# The cornices along the crest stand where they are: keep out of them.
	var cornices: Array[AABB] = []
	for c in root.get_children():
		if (c as Node).scene_file_path.contains("crest_cornice"):
			cornices.append(GroundProbe.world_aabb(c))
	var model := Grounding.model_box(SUMMIT_REGISTER)
	for o: Vector2 in REGISTER_SPOTS:
		var x := top.x + o.x
		var z := top.z + o.y
		var yaw := -0.35 if o.x > 0.0 else 0.35  # the box's front turned towards Jeff and the camera
		var y := Grounding.spot(probe, model, x, z, yaw, 1.0, MAX_SPREAD, top.y + 1.0)
		if is_nan(y):
			continue
		var box := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)) * model
		if cornices.any(func(b: AABB) -> bool: return b.intersects(box)):
			continue
		var reg := _place(root, SUMMIT_REGISTER, Vector3(x, y - 0.03, z), yaw)
		reg.name = "SummitRegister"
		Grounding.mark(reg, 0.03)
		_clear_round(root, reg)
		return reg
	return null


## Two or three teal Apex tents on the shoulder behind the crest, off to the
## sides of where the climber tops out so they never stand over him.
static func _apex_camp(root: Node3D, scene: Node3D, probe: GroundProbe) -> void:
	var top := _end_point(scene)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str("apex", top))
	var placed: Array[AABB] = []
	var model := Grounding.model_box(APEX_TENT)
	var want := 2 + rng.randi() % 2
	var tries := 0
	while placed.size() < want and tries < 120:
		tries += 1
		var side := -1.0 if (tries + placed.size()) % 2 == 0 else 1.0
		var x := top.x + side * rng.randf_range(3.6, 8.5)
		var z := rng.randf_range(-7.0, -2.8)
		var yaw := rng.randf_range(-0.6, 0.6)
		var y := Grounding.spot(probe, model, x, z, yaw, 1.0, MAX_SPREAD, top.y + 1.5)
		if is_nan(y):
			continue
		# Room between tents: their outlines (with the guy lines) never touch.
		var box := (Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)) * model).grow(0.4)
		if placed.any(func(b: AABB) -> bool: return b.intersects(box)):
			continue
		var tent := _place(root, APEX_TENT, Vector3(x, y - 0.02, z), yaw)
		tent.name = "ApexTent%d" % placed.size()
		Grounding.mark(tent, 0.02)
		Grounding.tilt_to_ground(tent, probe)
		_clear_round(root, tent)
		placed.append(box)


## Removes scattered scenery (rocks, shrubs, trees, ferns) that would poke
## into [param keep], so the lore props never clip through anything.
static func _clear_round(root: Node3D, keep: Node3D) -> void:
	var box := GroundProbe.world_aabb(keep).grow(0.05)
	for n in Grounding.marked_props(root):
		if n == keep or n.name.begins_with("ApexTent") or n.name == "SummitRegister" or n.name == "Gerald":
			continue
		var b := GroundProbe.world_aabb(n)
		if b.size != Vector3.ZERO and b.intersects(box):
			n.free()


## Where the climb ends: the top of the climbing path.
static func _end_point(scene: Node3D) -> Vector3:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve and path.curve.point_count > 0:
		return path.curve.get_point_position(path.curve.point_count - 1)
	return Vector3(0, 6.0, 0)


## Rock roofs that stick out of the wall (Blender job 2), kept well clear of
## the climb line in x so they never hide the climber.
static func _overhangs(root: Node3D, scene: Node3D, rng: RandomNumberGenerator, half_w: float, crest: float) -> void:
	var xs: Array[float] = []
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve:
		for i in path.curve.point_count:
			xs.append(path.curve.get_point_position(i).x)
	var placed := 0
	var tries := 0
	while placed < 4 and tries < 80:
		tries += 1
		var x := rng.randf_range(-half_w + 1.5, half_w - 1.5)
		var clear := true
		for px in xs:
			if absf(px - x) < 2.6:
				clear = false
				break
		if not clear:
			continue
		var y := rng.randf_range(2.0, maxf(2.5, crest - 2.2))
		_place(root, CLIFF_OVERHANG, Vector3(x, y, WALL_Z + 0.05), rng.randf_range(-0.06, 0.06), rng.randf_range(0.8, 1.1))
		placed += 1


## Act II: frozen seeps running down the face and rows of icicles hanging
## from the shelves (Blender jobs, 22 Dec 2026). Kept clear of the climber's
## first and last holds.
static func _ice_on_wall(root: Node3D, scene: Node3D, rng: RandomNumberGenerator, half_w: float, crest: float) -> void:
	var start_x := _start_x(scene)
	var end_x := _end_x(scene)
	var placed := 0
	var tries := 0
	while placed < 8 and tries < 60:
		tries += 1
		var x := rng.randf_range(-half_w + 0.8, half_w - 0.8)
		if absf(x - start_x) < 1.4 or absf(x - end_x) < 1.4:
			continue
		var h := rng.randf_range(1.8, maxf(2.0, crest - 0.4))
		if placed < 3:
			_place(root, ICE_SEEP, Vector3(x, crest - 0.15, WALL_Z + 0.3), 0.0, rng.randf_range(0.75, 1.0))
		else:
			_place(root, ICE_ICICLES if rng.randf() < 0.55 else ICE_ICICLES_SMALL, Vector3(x, h, WALL_Z), rng.randf_range(-0.12, 0.12))
		placed += 1


## Act III: snow cornices along the crest. The wall is 4.4 m a section; the
## last pieces keep clear of where the climber tops out (by [param clear] m).
static func _cornices(root: Node3D, scene: Node3D, half_w: float, crest: float, clear: float = 2.6) -> void:
	var end_x := _end_x(scene)
	var x := -half_w + 2.2
	var k := 0
	while x < half_w - 1.0:
		if absf(x - end_x) > clear:
			var c := _place(root, CREST_CORNICE, Vector3(x, crest - 0.2, WALL_Z - 0.2), 0.0, 1.0)
			c.scale.x = 1.0 + 0.1 * (k % 2)
		x += 4.2
		k += 1


static func _start_x(scene: Node3D) -> float:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve and path.curve.point_count > 0:
		return path.curve.get_point_position(0).x
	return 0.0


## Scatters [param count] props around the wall: on the ground to either
## side and behind it, never in front of the face where the camera looks.
static func _scatter(root: Node3D, rng: RandomNumberGenerator, probe: GroundProbe, faces: PackedVector3Array, paths: Array, count: int, half_w: float,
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
		if not on_ground(faces, x, z):
			continue  # over the drop, or off the top onto the shoulder's sloping edge
		var s := rng.randf_range(min_s, max_s) * (1.0 + maxf(0.0, -z - 8.0) * 0.02)
		var path: String = paths[rng.randi() % paths.size()]
		var yaw := rng.randf_range(0, TAU)
		if _try_place(root, probe, path, x, z, yaw, s, 0.08) == null:
			continue  # over the drop, or hanging off an edge
		placed += 1


## Places a standing model at (x, z) if its footprint (a tree's trunk, any
## other model's whole outline) has ground under it, on that ground.
## Returns the node, or null if it would hang over the drop.
static func _try_place(root: Node3D, probe: GroundProbe, path: String, x: float, z: float, yaw: float, s: float,
		sink: float) -> Node3D:
	var tree := TREES.has(path)
	var r := TRUNK_RADIUS if tree else 0.0
	var y := Grounding.spot(probe, Grounding.base_box(Grounding.model_box(path), r), x, z, yaw, s,
			INF if tree else MAX_SPREAD)
	if is_nan(y):
		return null
	return Grounding.mark(_place(root, path, Vector3(x, y - sink, z), yaw, s), sink, r)


## Like [method _try_place], stepping back (away from the camera) up to
## 16 m until the model fits.
static func _place_back(root: Node3D, probe: GroundProbe, faces: PackedVector3Array, path: String, x: float, z: float,
		yaw: float, s: float, sink: float) -> Node3D:
	var zz := z
	for i in 32:
		if on_ground(faces, x, zz):
			var n := _try_place(root, probe, path, x, zz, yaw, s, sink)
			if n != null:
				return n
		zz -= 0.5
	return null


## The ground mesh's triangles (it sits at the origin, unscaled).
static func _faces(ground: Node3D) -> PackedVector3Array:
	var stack: Array[Node] = [ground]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			return (n as MeshInstance3D).mesh.get_faces()
	return PackedVector3Array()


## True if (x, z) is over one of the triangles (the start ledge or the
## shoulder), false over the drop.
static func on_ground(faces: PackedVector3Array, x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for i in range(0, faces.size(), 3):
		if Geometry2D.point_is_inside_triangle(p, Vector2(faces[i].x, faces[i].z), Vector2(faces[i + 1].x, faces[i + 1].z),
				Vector2(faces[i + 2].x, faces[i + 2].z)):
			return true
	return false


## Height of the ground patch at (x, z), from its triangles: the highest
## one there (the top, not an underside), or 0 over the drop.
static func _ground_y(faces: PackedVector3Array, x: float, z: float) -> float:
	var best := -INF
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
		best = maxf(best, a.y + u * (b.y - a.y) + v * (c.y - a.y))
	return best if best > -INF else 0.0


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
