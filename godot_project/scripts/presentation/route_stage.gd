class_name RouteStage
extends RefCounted
## Builds the climbing view's set for a generated section: the climb path
## (one curve point per beat), cliff faces stacked to the route's height,
## ledges under hard moves and resting ledges, loose rock at hazards, and
## the act's look (rock colour, sky, ground). Snow and other weather come
## from EffectsRig.
##
## Hand-made sections (The Broken Ridge) keep their authored set, with its
## ledges moved clear of the line (fit_authored); this is only used when the
## scene is given another route. Presentation only: the simulation never
## reads any of it.

const CLIFF := "res://assets/environments/cliff_face.glb"
## Variants with other strata and cracks, mixed in so long walls don't repeat.
const CLIFF_VARIANTS := ["res://assets/environments/cliff_face.glb", "res://assets/environments/cliff_face_b.glb", "res://assets/environments/cliff_face_c.glb",
		"res://assets/environments/cliff_face_d.glb", "res://assets/environments/cliff_face_e.glb"]
const LEDGE_SMALL := "res://assets/environments/ledge_small.glb"
const LEDGE_REST := "res://assets/environments/ledge_rest.glb"
const LOOSE_ROCK := "res://assets/environments/loose_rock.glb"
## Albedo of the cliff kit's main sandstone, used to recolour it per act.
const KIT_ROCK := Color("c98a55")

## Rest ledges (kit: 2.8 m wide, rounded ends, flat top 0.2 to 1.1 m from
## its back): how far the climber steps across onto it, how far the ledge's
## middle is past where he stands, and how far its back is behind him. Its
## near edge ends up 0.36 m past the line below.
const REST_STEP := 1.0
## A longer step across, tried when the ledge would reach back over the line.
const REST_STEP_FAR := 1.5
const REST_STEP_FARTHEST := 2.0
## From where he stands on a rest ledge to its near end.
const REST_NEAR := 0.32
## How far up the ledge's top is from where he starts the rest move (a
## higher ledge, tried last, hangs over less of the line below).
const REST_RISE := 0.35
const REST_RISE_HIGH := 0.8
## Rest ledges may take him a little further out than the moves do (2.6 m).
const REST_MAX_X := 3.4
## Rest and foot ledges are squashed to this much of the kit's height.
const REST_THICK := 0.6
const SMALL_THICK := 0.8
const REST_IN := 0.8
const REST_BACK := 0.7
## Foot ledges under hard moves (kit: 1.7 m wide, flat top about 1 m wide
## and 0.2 to 0.7 m from its back): the ledge's middle past where he stands,
## its back behind him, and where he waits beside it before stepping on.
const SMALL_IN := 0.3
const SMALL_BACK := 0.55
const SMALL_BESIDE := 0.92
## The climber's body for clearance checks: half width, and height from his
## feet with an arm reaching up.
const BODY_HALF_W := 0.3
const BODY_H := 1.95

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
	# The climber's PathFollow3D doesn't rotate (ROTATION_NONE), so the
	# curve needs no up vectors; baking them could fail on a sharp kink
	# ("axis must be normalized", seed 20 in the perf sweep).
	curve.up_vector_enabled = false
	var p := Vector3(-1.6, 0.0, 1.3)
	curve.add_point(p)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var ends := PackedInt32Array()
	# Clearance pass (22 Dec 2026): ledges sit beside the line, never on it,
	# with their tops level with where the climber stands; the path goes up
	# beside a ledge and steps across onto it, and over the top it rises
	# past the lip before stepping in. scripts/debug/climb_clearance.gd
	# checks it.
	for i in route.beats.size():
		var beat: BeatDefinition = route.beats[i]
		var last := i == route.beats.size() - 1
		var start := p
		if beat.is_rest():
			# Step across whichever way leaves the ledge clear of the line he
			# came up (wider is better); he stands towards its near end, on
			# its flat top.
			var yaw := rng.randf_range(-0.04, 0.04)
			var best: Node3D = null
			var best_side := side
			var best_step := REST_STEP
			var best_rise := REST_RISE
			for option in [[side, REST_STEP, REST_RISE], [-side, REST_STEP, REST_RISE], [side, REST_STEP_FAR, REST_RISE], [-side, REST_STEP_FAR, REST_RISE],
					[side, REST_STEP, REST_RISE_HIGH], [-side, REST_STEP, REST_RISE_HIGH], [side, REST_STEP_FAR, REST_RISE_HIGH], [-side, REST_STEP_FAR, REST_RISE_HIGH],
					[side, REST_STEP_FARTHEST, REST_RISE], [-side, REST_STEP_FARTHEST, REST_RISE]]:
				var try_side: float = option[0]
				var step: float = option[1]
				var rise: float = option[2]
				if best != null and bool(best.get_meta(&"clear")) and is_equal_approx(best.scale.x, 1.0):
					break
				if absf(p.x + try_side * step) > REST_MAX_X:
					continue
				var t := Vector3(p.x + try_side * step, p.y + rise, 1.25)
				var cand := _place(set_root, LEDGE_REST, Vector3(t.x + try_side * REST_IN, t.y - 0.6, t.z - REST_BACK), yaw)
				cand.scale.y = REST_THICK  # a thinner slab hangs less far over the line below
				# Its near end just past his near foot, so the ledge reaches
				# away from the line he came up.
				var box := _box(cand)
				var near := box.position.x if try_side > 0 else box.end.x
				cand.position.x += (t.x - try_side * REST_NEAR) - near
				sit_on(cand, t)
				var beside_x := p.x + try_side * maxf(0.05, step - REST_STEP + 0.05)
				var clear := _keep_clear(cand, t, curve, [p, Vector3(beside_x, t.y + 0.05, 1.25)], 0.4)
				if best == null or (clear and (not bool(best.get_meta(&"clear")) or cand.scale.x > best.scale.x)):
					if best != null:
						best.free()
					cand.set_meta(&"clear", clear)
					best = cand
					best_side = try_side
					best_step = step
					best_rise = rise
				else:
					cand.free()
			side = best_side
			var target := Vector3(p.x + side * best_step, p.y + best_rise, 1.25)
			# Up (and across, for the far step) beside the ledge, then onto it.
			curve.add_point(Vector3(p.x + side * maxf(0.05, best_step - REST_STEP + 0.05), target.y + 0.05, 1.25))
			best.set_meta(&"stand_point", curve.point_count)  # the target, added below
			p = target
		else:
			var dy := 1.05 + (0.35 if beat.is_difficult else 0.0) + (0.25 if beat.is_dangerous else 0.0)
			var dx := side * rng.randf_range(0.5, 0.95)
			if absf(p.x + dx) > 2.6:
				side = -side
				dx = -dx
			p = Vector3(p.x + dx, p.y + dy, rng.randf_range(1.2, 1.35))
			var travel := signf(dx)
			if beat.has_hazard():
				# On the wall beside the line and back from it, so it never
				# hides the climber or sits in his way.
				var rock := start.lerp(p, 0.55)
				var stone := _place(set_root, LOOSE_ROCK, Vector3(rock.x - travel * 1.45, rock.y - 0.1, 0.3), rng.randf_range(0, TAU), 0.9)
				stone.set_meta(&"on_wall", true)
				stone.set_meta(&"beside", Vector2(rock.x, travel))
			elif beat.is_difficult and not last:
				# A foot ledge to stand on at the end of the hard move,
				# reaching away from where he comes from.
				var ledge := _place(set_root, LEDGE_SMALL, Vector3(p.x + travel * SMALL_IN, p.y - 0.42, p.z - SMALL_BACK), rng.randf_range(-0.08, 0.08))
				ledge.scale.y = SMALL_THICK
				sit_on(ledge, p)
				var beside := Vector3(p.x - travel * SMALL_BESIDE, p.y + 0.05, p.z)
				if _keep_clear(ledge, p, curve, [start, beside], 0.0):
					curve.add_point(beside)
					ledge.set_meta(&"stand_point", curve.point_count)
				else:
					ledge.free()  # no room for it here
		if last:
			# The last move ends just under the lip; he rises past it in
			# front of the rock, then steps in onto the top.
			var crest := p.y + 0.55
			curve.add_point(p)
			curve.add_point(Vector3(p.x - side * 0.1, crest + 0.06, 1.2))
			p = Vector3(p.x - side * 0.3, crest, 0.3)
		curve.add_point(p)
		ends.append(curve.point_count - 1)
		if rng.randf() < 0.6:
			side = -side

	var path: Path3D = scene.get_node("ClimbPath")
	path.curve = curve
	_clear_stones(set_root, curve)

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
	Grounding.mark(_place(set_root, LOOSE_ROCK, Vector3(-2.8, 0, 1.4), 1.0), 0.1)  # a boulder at the foot
	hug_wall(scene, set_root)
	apply_look(scene, act, set_root)
	return ends


## Loose rocks sit beside their hazard move, but a later move (a traverse
## to a rest ledge, say) can pass the same spot: such a rock moves to the
## other side or further out, wherever no part of the line goes past it.
static func _clear_stones(set_root: Node3D, curve: Curve3D) -> void:
	var pts: Array = []
	for i in curve.point_count:
		pts.append(curve.get_point_position(i))
	for stone in set_root.get_children():
		if not (stone is Node3D) or not stone.has_meta(&"beside"):
			continue
		var n := stone as Node3D
		if not _path_hits(pts, _box(n).grow(0.1)):
			continue
		var b: Vector2 = n.get_meta(&"beside")
		for dx in [1.45, -2.0, 2.0, -2.6, 2.6, -3.2, 3.2]:
			n.position.x = b.x + b.y * dx
			if not _path_hits(pts, _box(n).grow(0.1)):
				break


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
	# Snowfall: EffectsRig adds it (WeatherFX) with the rest of the weather.


## How far in front of his feet's line each part of the climber reaches
## (towards the wall), in 0.25 m bands of height above his feet, measured
## over his climbing moves (hands, elbows, knees, toes, head).
const REACH_BANDS := [0.25, 0.3, 0.4, 0.42, 0.38, 0.33, 0.30, 0.25, 0.15]
## Space left between his nearest part and the rock.
const WALL_MARGIN := 0.05
## Where the climbing line sits when no rock is behind it.
const LINE_Z := 1.25


## Moves the climbing line in or out so the climber's hands and feet come
## to the rock without going into it (clearance pass, 22 Dec 2026): each
## point stands where the most forward part of his body, through a move,
## just meets the face behind. Ledges standing at a point move with it;
## loose rocks sit against the face. Call once the cliffs are placed.
static func hug_wall(scene: Node3D, set_root: Node3D) -> void:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	var terrain: Node3D = scene.get_node_or_null("Terrain")
	if path == null or path.curve == null or terrain == null:
		return
	var walls := wall_tiles(terrain, path)
	if walls.is_empty():
		return
	var curve := path.curve
	var n := curve.point_count
	var old := []
	for i in n:
		old.append(curve.get_point_position(i))
	for i in n:
		var p: Vector3 = old[i]
		if i == n - 1:
			continue  # the top: on the shoulder, away from the face
		var need := -INF
		if i == n - 2 and p.y >= (old[n - 1] as Vector3).y:
			# The lip: feet just over the crest, in front of the rock under it.
			var under := wall_z(walls, p.x, p.y - 0.15)
			if under > -INF:
				need = under + REACH_BANDS[0] + WALL_MARGIN
		else:
			# This point and part way along the moves either side of it.
			var samples := [p]
			if i > 0:
				samples.append(p.lerp(old[i - 1], 0.25))
				samples.append(p.lerp(old[i - 1], 0.5))
			if i < n - 2:
				samples.append(p.lerp(old[i + 1], 0.25))
				samples.append(p.lerp(old[i + 1], 0.5))
			for q: Vector3 in samples:
				need = maxf(need, needed_z(walls, q.x, q.y))
		if need == -INF:
			continue
		var z := clampf(need, LINE_Z - 1.0, LINE_Z + 1.2)
		curve.set_point_position(i, Vector3(p.x, p.y, z))
	for c in set_root.get_children():
		var node := c as Node3D
		if node == null:
			continue
		if node.has_meta(&"stand_point"):
			var k: int = node.get_meta(&"stand_point")
			if k < n:
				node.position.z += curve.get_point_position(k).z - (old[k] as Vector3).z
		elif node.has_meta(&"on_wall"):
			var w := wall_z(walls, node.position.x, node.position.y + 0.25)
			if w > -INF:
				node.position.z = w - 0.15


## Where the climber's feet line must be (its z) at (x, y) so nothing of
## him reaches into the rock: -INF where no rock is behind him.
static func needed_z(walls: Array, x: float, y: float) -> float:
	var need := -INF
	for b in REACH_BANDS.size():
		var h := y + b * 0.25 + 0.125
		for dx: float in [-0.22, 0.0, 0.22]:
			var w := wall_z(walls, x + dx, h)
			if w > -INF:
				need = maxf(need, w + float(REACH_BANDS[b]) + WALL_MARGIN)
	return need


## How far out the rock comes (its largest z) at (x, y), in the path's
## space, from [param walls] (wall_tiles); -INF where none is.
static func wall_z(walls: Array, x: float, y: float) -> float:
	var best := -INF
	for t in walls:
		var local: Vector3 = (t["inv"] as Transform3D) * Vector3(x, y, 0.0)
		var g: Dictionary = t["grid"]
		var cx := int(floor((local.x - float(g["x0"])) / WALL_CELL))
		var cy := int(floor((local.y - float(g["y0"])) / WALL_CELL))
		var w: int = g["w"]
		var h: int = g["h"]
		if cx < 0 or cy < 0 or cx >= w or cy >= h:
			continue
		var zs: PackedFloat32Array = g["z"]
		var lz := -INF
		for oy in range(maxi(cy - 1, 0), mini(cy + 2, h)):
			for ox in range(maxi(cx - 1, 0), mini(cx + 2, w)):
				lz = maxf(lz, zs[oy * w + ox])
		if lz == -INF:
			continue
		best = maxf(best, ((t["xf"] as Transform3D) * Vector3(local.x, local.y, lz)).z)
	return best


const WALL_CELL := 0.1
## Front-most rock depth on a grid, per cliff mesh (kept for the session).
static var _grids: Dictionary = {}


## The cliff tiles under [param terrain] that face the camera, each with
## its depth grid and its transforms out of and into [param space]. With
## [param solids], also the ledges, loose rocks and the start ledge (for
## where hands and feet can go, not for spacing the line from the wall).
static func wall_tiles(terrain: Node3D, space: Node3D, solids: bool = false) -> Array:
	var out: Array = []
	var to_space := space.global_transform.affine_inverse() if space.is_inside_tree() else Transform3D.IDENTITY
	for node in terrain.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not _visible(mi):
			continue
		var cliff := _in_cliff(mi)
		if not cliff and not (solids and _solid(mi)):
			continue
		var xf: Transform3D = to_space * mi.global_transform if mi.is_inside_tree() else _transform_to(mi, space)
		if xf.basis.orthonormalized().z.dot(Vector3.BACK) >= 0.97:
			out.append({"xf": xf, "inv": xf.affine_inverse(), "grid": _grid(mi.mesh)})
		else:
			# A turned rock, ledge or cliff tile near the climb: its own
			# grid, laid out in [param space].
			var box := xf * mi.mesh.get_aabb()
			if box.size.length() < 12.0 and box.intersects(AABB(Vector3(-6.0, -3.0, -2.0), Vector3(12.0, 16.0, 5.0))):
				out.append({"xf": Transform3D.IDENTITY, "inv": Transform3D.IDENTITY, "grid": _grid(mi.mesh, xf)})
	return out


## Ledges, loose rocks and the start ledge's pieces.
static func _solid(n: Node) -> bool:
	var c: Node = n
	while c != null:
		var file := c.scene_file_path.get_file()
		if file.begins_with("ledge_") or file.begins_with("loose_rock") or file.begins_with("cliff_overhang") or String(c.name) == "BivouacLedge":
			return true
		c = c.get_parent()
	return false


static func _visible(n: Node3D) -> bool:
	var c: Node = n
	while c != null:
		if c is Node3D and not (c as Node3D).visible:
			return false
		c = c.get_parent()
	return true


static func _in_cliff(n: Node) -> bool:
	var c: Node = n
	while c != null:
		if c.scene_file_path.get_file().begins_with("cliff_face"):
			return true
		c = c.get_parent()
	return false


## The mesh's front-most depth (largest z) over its x-y extent, in 0.1 m
## cells, from its faces and their corners.
static func _grid(mesh: Mesh, laid: Transform3D = Transform3D.IDENTITY) -> Dictionary:
	var own := laid != Transform3D.IDENTITY
	var key := mesh.get_instance_id()
	if not own and _grids.has(key):
		return _grids[key]
	var box := laid * mesh.get_aabb()
	var w := int(ceil(box.size.x / WALL_CELL)) + 1
	var h := int(ceil(box.size.y / WALL_CELL)) + 1
	var zs := PackedFloat32Array()
	zs.resize(w * h)
	zs.fill(-INF)
	var x0 := box.position.x
	var y0 := box.position.y
	var f := mesh.get_faces()
	for i in range(0, f.size(), 3):
		var a := laid * f[i]
		var b := laid * f[i + 1]
		var c := laid * f[i + 2]
		for v: Vector3 in [a, b, c]:
			var vx := clampi(int(floor((v.x - x0) / WALL_CELL)), 0, w - 1)
			var vy := clampi(int(floor((v.y - y0) / WALL_CELL)), 0, h - 1)
			zs[vy * w + vx] = maxf(zs[vy * w + vx], v.z)
		var d := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
		if absf(d) < 1e-9:
			continue
		var gx0 := clampi(int(floor((minf(a.x, minf(b.x, c.x)) - x0) / WALL_CELL)), 0, w - 1)
		var gx1 := clampi(int(floor((maxf(a.x, maxf(b.x, c.x)) - x0) / WALL_CELL)), 0, w - 1)
		var gy0 := clampi(int(floor((minf(a.y, minf(b.y, c.y)) - y0) / WALL_CELL)), 0, h - 1)
		var gy1 := clampi(int(floor((maxf(a.y, maxf(b.y, c.y)) - y0) / WALL_CELL)), 0, h - 1)
		for gy in range(gy0, gy1 + 1):
			var py := y0 + (gy + 0.5) * WALL_CELL
			for gx in range(gx0, gx1 + 1):
				var px := x0 + (gx + 0.5) * WALL_CELL
				var u := ((px - a.x) * (c.y - a.y) - (c.x - a.x) * (py - a.y)) / d
				var v := ((b.x - a.x) * (py - a.y) - (px - a.x) * (b.y - a.y)) / d
				if u < -0.001 or v < -0.001 or u + v > 1.001:
					continue
				var z := a.z + u * (b.z - a.z) + v * (c.z - a.z)
				if z > zs[gy * w + gx]:
					zs[gy * w + gx] = z
	var g := {"x0": x0, "y0": y0, "w": w, "h": h, "z": zs}
	if not own:
		# Climbs build some meshes of their own; drop the grids of meshes
		# that are gone, so the cache doesn't grow with every climb.
		for k in _grids.keys():
			if not is_instance_id_valid(k):
				_grids.erase(k)
		_grids[key] = g
	return g


## The Broken Ridge's own set, made clear of the climber (clearance pass,
## 22 Dec 2026): the left cliff steps back like the right one, the rest
## ledge stands beyond the traverse with its top where he stands, the loose
## rock sits beside the hazard move, the little ledge (which stood on the
## line) goes, and he rises past the lip before stepping onto the top.
static func fit_authored(scene: Node3D) -> void:
	var terrain: Node3D = scene.get_node_or_null("Terrain")
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if terrain == null or path == null or path.curve == null or path.curve.point_count != 8:
		return
	var curve := path.curve
	var cliff_left := terrain.get_node_or_null("CliffLeft") as Node3D
	if cliff_left:
		cliff_left.position.z = -0.3
	var small := terrain.get_node_or_null("LedgeSmall") as Node3D
	if small:
		small.visible = false
	var rest := terrain.get_node_or_null("LedgeRest") as Node3D
	if rest:
		var on := curve.get_point_position(5)
		rest.scale.y = REST_THICK
		rest.position = Vector3(on.x + REST_IN, on.y - 0.6, on.z - REST_BACK)
		sit_on(rest, on)
	var rock := terrain.get_node_or_null("LooseRock") as Node3D
	if rock:
		var mid := curve.get_point_position(2).lerp(curve.get_point_position(4), 0.55)
		rock.position = Vector3(mid.x - 1.45, mid.y - 0.1, 0.3)
		rock.scale = Vector3.ONE * 0.9
	# Over the lip: the point before the top rises above the crest, in front
	# of the rock (settle_on_ground puts both on the real top later).
	var top := curve.get_point_position(7)
	var lip := curve.get_point_position(6)
	curve.set_point_position(6, Vector3(lip.x, top.y + 0.06, 1.2))
	if rest:
		rest.set_meta(&"stand_point", 5)
	if rock:
		rock.set_meta(&"on_wall", true)
	hug_wall(scene, terrain)


## Narrows [param ledge] (keeping [param stand] on it) until the climber's
## body on the path so far and on [param approach] (points to come) stays
## out of it. Returns false if even the narrowest ledge (x scale
## [param min_scale], 0 = may be dropped) is in the way.
static func _keep_clear(ledge: Node3D, stand: Vector3, curve: Curve3D, approach: Array, min_scale: float) -> bool:
	var pts: Array = []
	for i in curve.point_count:
		pts.append(curve.get_point_position(i))
	pts.append_array(approach)
	var scale := 1.0
	for attempt in 6:
		var box := _box(ledge)
		if not _path_hits(pts, box):
			return true
		var next := scale * 0.78
		if next < maxf(min_scale, 0.35):
			if min_scale <= 0.0:
				return false
			next = maxf(min_scale, 0.35)
			if is_equal_approx(next, scale):
				return false
		ledge.position.x = stand.x + (ledge.position.x - stand.x) * next / scale
		ledge.scale.x *= next / scale
		scale = next
	return not _path_hits(pts, _box(ledge))


## Whether the climber's body, moving along [param pts], passes through
## [param box] (x and y; he stays in front of the wall in z).
static func _path_hits(pts: Array, box: AABB) -> bool:
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var steps := maxi(2, int(a.distance_to(b) / 0.1))
		for k in steps + 1:
			var c := a.lerp(b, float(k) / steps)
			if c.y >= box.end.y - 0.12:
				continue  # standing on it or above it
			if c.x + BODY_HALF_W > box.position.x and c.x - BODY_HALF_W < box.end.x and c.y + BODY_H > box.position.y and c.y < box.end.y:
				return true
	return false


## [param n]'s bounds in its parent's space.
static func _box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b := _transform_to(mi, n.get_parent()) * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Moves [param ledge] up or down so its top is at [param feet].y where
## [param feet] stands (both in the parent's space).
static func sit_on(ledge: Node3D, feet: Vector3) -> void:
	# The highest bit of top under where his two feet go (a boot is not a
	# point), so neither foot sinks into a bump.
	var top := NAN
	for o: Vector2 in [Vector2.ZERO, Vector2(0.2, 0.0), Vector2(-0.2, 0.0), Vector2(0.2, 0.12), Vector2(-0.2, 0.12), Vector2(0.0, -0.12)]:
		var y := surface_y(ledge, feet.x + o.x, feet.z + o.y)
		if not is_nan(y) and (is_nan(top) or y > top):
			top = y
	if not is_nan(top):
		ledge.position.y += feet.y - top


## Height of the highest upward-facing surface of [param node] at (x, z) in
## its parent's space, or NAN when nothing is under that point.
static func surface_y(node: Node3D, x: float, z: float) -> float:
	var parent := node.get_parent() as Node3D
	var best := NAN
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := _transform_to(mi, parent)
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := xf * f[i]
			var b := xf * f[i + 1]
			var cc := xf * f[i + 2]
			if absf((b - a).cross(cc - a).normalized().y) < 0.5:
				continue  # not facing up (a side or the underside)
			var y := faces_y(PackedVector3Array([a, b, cc]), x, z)
			if not is_nan(y) and (is_nan(best) or y > best):
				best = y
	return best


## Height at (x, z) of the highest of [param faces] (triangles) over that
## point, or NAN when none is.
static func faces_y(faces: PackedVector3Array, x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := NAN
	for i in range(0, faces.size() - 2, 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var c2 := Vector2(c.x, c.z)
		if not Geometry2D.point_is_inside_triangle(p, a2, b2, c2):
			continue
		var d := (b2.x - a2.x) * (c2.y - a2.y) - (c2.x - a2.x) * (b2.y - a2.y)
		if absf(d) < 1e-8:
			continue
		var u := ((p.x - a2.x) * (c2.y - a2.y) - (c2.x - a2.x) * (p.y - a2.y)) / d
		var v := ((b2.x - a2.x) * (p.y - a2.y) - (p.x - a2.x) * (b2.y - a2.y)) / d
		var y := a.y + u * (b.y - a.y) + v * (c.y - a.y)
		if is_nan(best) or y > best:
			best = y
	return best


## [param n]'s transform in [param ancestor]'s space (works out of the tree).
static func _transform_to(n: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != ancestor:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


## After the scenery is built (SceneryStage.dress): stands the start and the
## top of the climb on the ground that is really there (the bivouac ledge,
## the cliff tops and the shoulder are uneven), so his feet neither float
## nor sink.
static func settle_on_ground(scene: Node3D) -> void:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	var terrain: Node3D = scene.get_node_or_null("Terrain")
	if path == null or path.curve == null or path.curve.point_count < 3 or terrain == null or not path.is_inside_tree():
		return
	var curve := path.curve
	curve.up_vector_enabled = false  # see build(): the climber doesn't rotate with the path
	var first := curve.get_point_position(0)
	var y0 := ground_y(terrain, path, first, 1.2)
	if not is_nan(y0):
		curve.set_point_position(0, Vector3(first.x, y0, first.z))
	var n := curve.point_count - 1
	var top := curve.get_point_position(n)
	var y1 := ground_y(terrain, path, top, 0.8)
	if not is_nan(y1):
		curve.set_point_position(n, Vector3(top.x, y1, top.z))
		var lip := curve.get_point_position(n - 1)
		if lip.y > top.y - 0.4:
			curve.set_point_position(n - 1, Vector3(lip.x, maxf(lip.y, y1 + 0.06), lip.z))


## Height (in [param space]'s coordinates) of the highest solid surface
## under [param at] within [param window] metres up or down, or NAN.
## Looks at the rock, ledges and ground under [param terrain], not at
## plants, snow or ice dressing.
static func ground_y(terrain: Node3D, space: Node3D, at: Vector3, window: float) -> float:
	var to_space := space.global_transform.affine_inverse()
	var best := NAN
	for node in terrain.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or _soft(mi, terrain):
			continue
		var xf := to_space * mi.global_transform
		var box := xf * mi.mesh.get_aabb()
		if at.x < box.position.x or at.x > box.end.x or at.z < box.position.z or at.z > box.end.z:
			continue
		if box.end.y < at.y - window or box.position.y > at.y + window:
			continue
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := xf * f[i]
			var b := xf * f[i + 1]
			var c := xf * f[i + 2]
			# Mostly level faces only. Kit meshes and generated ones wind
			# their triangles opposite ways, so either sign counts: a face
			# just above him would be in his way anyway.
			if absf((b - a).cross(c - a).normalized().y) < 0.5:
				continue
			var y := faces_y(PackedVector3Array([a, b, c]), at.x, at.z)
			if is_nan(y) or absf(y - at.y) > window:
				continue
			if is_nan(best) or y > best:
				best = y
	return best


## The level faces of the solid meshes under [param terrain], in [param
## space], gathered once for [method ground_y_at]: the climber's feet and
## palms ask for the ground many times a move, and walking the whole
## terrain and reading every mesh's faces each time stalled the first
## move of every climb (about 30 to 60 ms, polish fixes 24 Dec 2026).
## With [param near] (in [param space]), only meshes that reach into it.
static func floor_faces(terrain: Node3D, space: Node3D, near: AABB = AABB()) -> Array:
	var to_space := space.global_transform.affine_inverse()
	var out: Array = []
	for node in terrain.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or _soft(mi, terrain):
			continue
		var xf := to_space * mi.global_transform
		if near.has_volume() and not near.intersects(xf * mi.mesh.get_aabb()):
			continue
		var f := mi.mesh.get_faces()
		var level := PackedVector3Array()
		for i in range(0, f.size(), 3):
			var a := xf * f[i]
			var b := xf * f[i + 1]
			var c := xf * f[i + 2]
			if absf((b - a).cross(c - a).normalized().y) < 0.5:
				continue
			level.append_array([a, b, c])
		if not level.is_empty():
			out.append({"box": xf * mi.mesh.get_aabb(), "faces": level})
	return out


## [method ground_y] from faces gathered by [method floor_faces].
static func ground_y_at(floors: Array, at: Vector3, window: float) -> float:
	var best := NAN
	for fl in floors:
		var box: AABB = fl["box"]
		if at.x < box.position.x or at.x > box.end.x or at.z < box.position.z or at.z > box.end.z:
			continue
		if box.end.y < at.y - window or box.position.y > at.y + window:
			continue
		var f: PackedVector3Array = fl["faces"]
		for i in range(0, f.size(), 3):
			var y := faces_y(f.slice(i, i + 3), at.x, at.z)
			if is_nan(y) or absf(y - at.y) > window:
				continue
			if is_nan(best) or y > best:
				best = y
	return best


const SOFT_NAMES := ["pine", "shrub", "fern", "vine", "leaf", "grass", "broadleaf", "tree", "foliage", "moss", "icicle", "cards", "snow", "cloud", "mist", "fog", "tent", "lantern", "seep"]


static func _soft(n: Node, stop: Node) -> bool:
	var c := n
	while c != null and c != stop:
		var lower := String(c.name).to_lower()
		for s in SOFT_NAMES:
			if lower.contains(s):
				return true
		c = c.get_parent()
	return false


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
