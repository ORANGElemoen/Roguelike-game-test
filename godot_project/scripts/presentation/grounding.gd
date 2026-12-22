class_name Grounding
extends RefCounted
## Keeps standing props on the ground (grounded props pass, 22 Dec 2026).
##
## Anything that should stand on a surface (tents, camp gear, lanterns,
## trees, shrubs, boulders, ferns) is marked when it is placed. Its height
## then comes from the surface actually under it (GroundProbe), not from a
## guessed number, and a spot is only used when the prop's whole footprint
## has ground under it, so nothing hangs off a ledge over the drop.
##
## [method report] measures every marked prop; the ground test and the
## grounded-props capture use it.

## Meta key on a prop that stands on the ground; the value is how far its
## base sinks into the surface (metres).
const STANDS := &"stands_on_ground"
## Meta key: radius (m, before scale) of the part that touches the ground,
## for props whose top spreads far wider than their base (trees). Without
## it the whole model's outline is the footprint.
const BASE := &"ground_base"
## Meta key on a node whose meshes props may stand on (besides the ledges).
const SURFACE := &"ground_surface"
## Models props may stand on: the ledges (the bivouac ledge is made of them).
## The cliff faces are left out: their carved relief has small upward facets
## all over, which are not places to stand.
const SURFACE_MODELS := ["ledge_rest.glb", "ledge_small.glb"]
## Largest unevenness (m) under a prop that has no trunk before it would
## show a gap on its low side; more and it moves (see [method settle]).
const MAX_SPREAD := 0.35
## How far (m) a prop may be moved to find ground that fits it.
const RELOCATE_RADIUS := 1.6
## Meta key on a prop that lies along the slope under it (the tent).
const TILTED := &"ground_tilted"
## Meta key on the terrain holding its GroundProbe.
const PROBE := &"ground_probe"
## How far above a prop's current height the downward ray starts, so an
## overhang or the wall above never counts as its floor.
const RAY_START := 0.75
## Largest gap (m) under a prop's base that still reads as resting on it.
const FLOAT_TOLERANCE := 0.06


static var _box_cache := {}


## Marks [param n] as standing on the ground, sinking [param sink] metres
## in. [param base_radius] > 0: only a disc that size touches the ground
## (a trunk), not the whole outline.
static func mark(n: Node3D, sink: float = 0.03, base_radius: float = 0.0) -> Node3D:
	n.set_meta(STANDS, sink)
	if base_radius > 0.0:
		n.set_meta(BASE, base_radius)
	return n


## The bounds of a model file in its own space (cached).
static func model_box(path: String) -> AABB:
	if _box_cache.has(path):
		return _box_cache[path]
	var box := AABB()
	if ResourceLoader.exists(path):
		var n := (load(path) as PackedScene).instantiate() as Node3D
		box = GroundProbe.local_aabb(n)
		n.free()
	_box_cache[path] = box
	return box


## The part of a model's outline that touches the ground: a disc of
## [param base_radius] when given, else the whole outline.
static func base_box(box: AABB, base_radius: float = 0.0) -> AABB:
	if base_radius > 0.0:
		return AABB(Vector3(-base_radius, 0.0, -base_radius), Vector3(base_radius * 2.0, box.size.y, base_radius * 2.0))
	return box


## Where a prop with outline [param box] (see [method base_box]) can stand
## at (x, z), turned [param yaw] and scaled [param s]: the height to stand
## it at, or NAN when part of its footprint is over the drop or the ground
## under it is more uneven than [param max_spread] (it would float on one
## side). [param below] caps the downward ray (default: from high above).
static func spot(probe: GroundProbe, box: AABB, x: float, z: float, yaw: float, s: float = 1.0,
		max_spread: float = INF, below: float = INF) -> float:
	var centre := probe.height_at(x, z, below)
	if is_nan(centre):
		return NAN
	var pts := GroundProbe.footprint(Vector3(x, centre, z), box, yaw, s)
	var cap := centre + RAY_START if below == INF else below
	if not probe.supported(pts, cap) or probe.spread(pts, cap) > max_spread:
		return NAN
	return probe.stand_height(pts, cap)


static func is_marked(n: Node) -> bool:
	return n.has_meta(STANDS)


## The probe for the climbing set: the surfaces under [param terrain] that
## props stand on (the ledges, the shoulder, a visible flat ground). Built
## once and kept on the terrain; pass [param rebuild] after the set changes.
static func probe_for(terrain: Node3D, rebuild: bool = false) -> GroundProbe:
	if not rebuild and terrain.has_meta(PROBE):
		var p: GroundProbe = terrain.get_meta(PROBE)
		if p != null:
			return p
	var probe := GroundProbe.new()
	for n in surfaces(terrain):
		probe.add_node(n)
	terrain.set_meta(PROBE, probe)
	return probe


## The visible nodes under [param terrain] that props may stand on.
static func surfaces(terrain: Node3D) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [terrain]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if is_marked(n) or (n is Node3D and not (n as Node3D).visible):
			continue
		if n.has_meta(SURFACE) or SURFACE_MODELS.has(n.scene_file_path.get_file()) \
				or (n.name == &"Ground" and n.get_parent() == terrain):
			out.append(n)
			continue
		stack.append_array(n.get_children())
	return out


## How far out from the face the cliff rock reaches (its largest z) over
## x in [x0, x1] and heights [y0, y1], from the cliff tiles under
## [param terrain]; -INF if none are there. Props that stand at the foot
## of the wall keep their back behind this, so they never poke into it.
static func wall_front(terrain: Node3D, x0: float, x1: float, y0: float, y1: float) -> float:
	var best := -INF
	var stack: Array[Node] = [terrain]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if is_marked(n) or (n is Node3D and not (n as Node3D).visible):
			continue
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not _in_cliff(mi):
			continue
		var xf := GroundProbe._xform(mi)
		var box := xf * mi.mesh.get_aabb()
		if box.end.x < x0 or box.position.x > x1 or box.end.y < y0 or box.position.y > y1:
			continue
		var f := mi.mesh.get_faces()
		for v in f:
			var w := xf * v
			if w.x >= x0 and w.x <= x1 and w.y >= y0 and w.y <= y1:
				best = maxf(best, w.z)
	return best


static func _in_cliff(n: Node) -> bool:
	var c: Node = n
	while c != null:
		if c.scene_file_path.get_file().begins_with("cliff_face"):
			return true
		c = c.get_parent()
	return false


## Every marked prop under [param root] (not looking inside marked props).
static func marked_props(root: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n != root and is_marked(n) and n is Node3D:
			out.append(n)
			continue
		stack.append_array(n.get_children())
	return out


## The footprint of [param n] as it stands now (or at [param at] / [param yaw]).
static func footprint_of(n: Node3D, at: Vector3, yaw: float) -> PackedVector2Array:
	var box := base_box(GroundProbe.local_aabb(n), n.get_meta(BASE, 0.0))
	return GroundProbe.footprint(at, box, yaw, n.scale.x)


## True if a prop like [param n] would have ground under its whole
## footprint at [param at] turned [param yaw]. Needs [param n] in place
## (its children built); its own position is ignored.
static func fits(n: Node3D, probe: GroundProbe, at: Vector3, yaw: float, below: float = INF) -> bool:
	return probe.supported(footprint_of(n, at, yaw), below)


## Sets the marked prop's height to stand on the surface under it. If its
## footprint is not all on ground (or the ground under it is too uneven),
## it first moves to the nearest spot within [constant RELOCATE_RADIUS]
## where it fits. Returns false (and leaves it) when no spot fits.
static func settle(n: Node3D, probe: GroundProbe, below: float = NAN) -> bool:
	var pos := _world_pos(n)
	var yaw := n.rotation.y
	var cap := pos.y + RAY_START if is_nan(below) else below
	var box := base_box(GroundProbe.local_aabb(n), n.get_meta(BASE, 0.0))
	var max_spread := INF if n.has_meta(BASE) else MAX_SPREAD
	var y := spot(probe, box, pos.x, pos.z, yaw, n.scale.x, max_spread, cap)
	if is_nan(y):
		# Rings of candidate spots, nearest first.
		var found := false
		for ring in range(1, 9):
			var r := RELOCATE_RADIUS * ring / 8.0
			var steps := 6 * ring
			for k in steps:
				var a := TAU * k / steps
				var x := pos.x + cos(a) * r
				var z := pos.z + sin(a) * r
				y = spot(probe, box, x, z, yaw, n.scale.x, max_spread, cap)
				if not is_nan(y):
					_set_world_xz(n, x, z)
					found = true
					break
			if found:
				break
		if not found:
			return false
	var sink: float = n.get_meta(STANDS, 0.03)
	_set_world_y(n, y - sink)
	return true


## Tips [param n] (already settled) to lie along the ground under its
## footprint, up to [param max_angle] radians, so a prop on a gently
## sloping ledge rests on it all round instead of sinking on the high side.
## Returns how far (m) the ground strays from that plane under the
## footprint, which is what is left to hide by sinking.
static func tilt_to_ground(n: Node3D, probe: GroundProbe, max_angle: float = 0.18) -> float:
	var pos := _world_pos(n)
	var box := base_box(GroundProbe.local_aabb(n), n.get_meta(BASE, 0.0))
	var yaw := n.rotation.y
	var s := n.scale.x
	var hx := box.size.x * 0.5 * 0.8 * s
	var hz := box.size.z * 0.5 * 0.8 * s
	var c := box.get_center() * s
	var basis := Basis(Vector3.UP, yaw)
	var cap := pos.y + RAY_START
	var pts := {}
	for k in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2.ZERO]:
		var w := pos + basis * Vector3(c.x + k.x * hx, 0.0, c.z + k.y * hz)
		pts[k] = probe.height_at(w.x, w.z, cap)
		if is_nan(pts[k]):
			return INF
	var sx: float = (pts[Vector2(1, 0)] - pts[Vector2(-1, 0)]) / (2.0 * hx)
	var sz: float = (pts[Vector2(0, 1)] - pts[Vector2(0, -1)]) / (2.0 * hz)
	var ax := clampf(atan(sx), -max_angle, max_angle)
	var az := clampf(atan(sz), -max_angle, max_angle)
	# Roll about the prop's own z for the x slope, pitch about its x for z.
	var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, ax) * Basis(Vector3.RIGHT, -az)
	var mid: float = (pts[Vector2(1, 0)] + pts[Vector2(-1, 0)] + pts[Vector2(0, 1)] + pts[Vector2(0, -1)]) * 0.25
	var stray := 0.0
	for k in pts:
		var plane: float = mid + tan(ax) * k.x * hx + tan(az) * k.y * hz
		stray = maxf(stray, absf(pts[k] - plane))
	n.set_meta(TILTED, max_angle)
	var g := GroundProbe._xform(n)
	g.basis = tilt.scaled(Vector3.ONE * s)
	g.origin.y = mid - float(n.get_meta(STANDS, 0.03)) - minf(stray, 0.1)
	_set_world(n, g)
	return stray


## Settles every marked prop under [param root]. Returns how many could not
## be settled (centre over the drop); those are hidden.
static func settle_all(root: Node, probe: GroundProbe) -> int:
	var lost := 0
	for n in marked_props(root):
		if n.has_meta(TILTED):
			# Placed with care already (the tent): only follow the ground again.
			tilt_to_ground(n, probe, n.get_meta(TILTED))
		elif not settle(n, probe):
			n.visible = false
			lost += 1
	return lost


## Measures every visible marked prop under [param root]: for each, a
## Dictionary with "node", "name", "gap" (base above the ground under its
## centre; negative = sunk), "overhang" (share of footprint samples over the
## drop or more than a tolerance below the base) and "worst" (largest gap
## under any supported sample).
static func report(root: Node, probe: GroundProbe) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in marked_props(root):
		if not n.is_visible_in_tree():
			continue
		var xf := GroundProbe._xform(n)
		var sink: float = n.get_meta(STANDS, 0.03)
		var box := base_box(GroundProbe.local_aabb(n), n.get_meta(BASE, 0.0))
		var c := box.get_center()
		var hx := box.size.x * 0.5 * 0.8
		var hz := box.size.z * 0.5 * 0.8
		var off := 0
		var worst := 0.0
		var gap := NAN
		var samples := 0
		for k in [Vector2(0, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1),
				Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			# The prop's base (its own y = 0, lifted by how far it is meant to
			# sink) at this sample, wherever its turn and tilt put it.
			var w := xf * Vector3(c.x + k.x * hx, 0.0, c.z + k.y * hz)
			var base := w.y + sink
			var y := probe.height_at(w.x, w.z, base + RAY_START)
			samples += 1
			if k == Vector2.ZERO:
				gap = NAN if is_nan(y) else base - y
			if is_nan(y) or base - y > FLOAT_TOLERANCE * 3.0:
				off += 1
			if not is_nan(y):
				worst = maxf(worst, base - y)
		out.append({"node": n, "name": label(n), "gap": gap, "overhang": float(off) / samples, "worst": worst,
				"pos": xf.origin})
	return out


## A readable name: the model's file name, or the node's name.
static func label(n: Node) -> String:
	if n.scene_file_path != "":
		return n.scene_file_path.get_file().get_basename()
	return String(n.name)


static func _world_pos(n: Node3D) -> Vector3:
	return GroundProbe._xform(n).origin


static func _set_world_y(n: Node3D, y: float) -> void:
	var g := GroundProbe._xform(n)
	g.origin.y = y
	_set_world(n, g)


static func _set_world_xz(n: Node3D, x: float, z: float) -> void:
	var g := GroundProbe._xform(n)
	g.origin.x = x
	g.origin.z = z
	_set_world(n, g)


static func _set_world(n: Node3D, g: Transform3D) -> void:
	var parent := n.get_parent() as Node3D
	if parent != null:
		n.transform = GroundProbe._xform(parent).affine_inverse() * g
	else:
		n.transform = g
