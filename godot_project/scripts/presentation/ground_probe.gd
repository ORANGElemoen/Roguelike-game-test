class_name GroundProbe
extends RefCounted
## Finds where things can stand (grounded props pass, 22 Dec 2026). Holds
## the upward-facing triangles of the surfaces in a scene (ledges, the
## shoulder, cliff tops, the map's mountain) in world space, bucketed on a
## grid, and answers "how high is the surface under (x, z)?" the way a ray
## cast straight down would, without needing colliders or a physics frame.
##
## Props use it to stand on the surface under them instead of a guessed
## height, and to check that their whole footprint is supported, so a tent
## never hangs off the front of a ledge. The ground test
## (tests/unit/test_grounded_props.gd) uses it to measure gaps.

## Triangles steeper than this (normal.y below it, about 53 degrees) are
## walls or the sloping sides of a slab, not floor to stand on.
const MIN_UP := 0.6
const CELL := 2.0

var _tris := PackedVector3Array()
var _cells := {}


## A probe over every mesh under [param roots] (MeshInstance3D and
## MultiMeshInstance3D), skipping nodes in [param skip] and their children.
static func from_nodes(roots: Array, skip: Array = []) -> GroundProbe:
	var probe := GroundProbe.new()
	for r in roots:
		if r != null:
			probe.add_node(r, skip)
	return probe


func add_node(root: Node, skip: Array = []) -> void:
	var skipped := {}
	for n in skip:
		skipped[n] = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if skipped.has(n):
			continue
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null:
			add_faces(mi.mesh.get_faces(), _xform(mi))


## Adds triangles (a flat list of corners) through [param xf].
func add_faces(faces: PackedVector3Array, xf: Transform3D = Transform3D.IDENTITY) -> void:
	for i in range(0, faces.size() - 2, 3):
		var a := xf * faces[i]
		var b := xf * faces[i + 1]
		var c := xf * faces[i + 2]
		var nrm := (b - a).cross(c - a)
		if nrm.length_squared() < 1e-12:
			continue
		nrm = nrm.normalized()
		# Either winding: a floor seen from above, not an underside, is what
		# counts, and undersides are culled by height in height_at anyway.
		if absf(nrm.y) < MIN_UP:
			continue
		var idx := _tris.size()
		_tris.append_array([a, b, c])
		var lo := Vector2i(floori(minf(a.x, minf(b.x, c.x)) / CELL), floori(minf(a.z, minf(b.z, c.z)) / CELL))
		var hi := Vector2i(floori(maxf(a.x, maxf(b.x, c.x)) / CELL), floori(maxf(a.z, maxf(b.z, c.z)) / CELL))
		for cx in range(lo.x, hi.x + 1):
			for cz in range(lo.y, hi.y + 1):
				var key := Vector2i(cx, cz)
				if not _cells.has(key):
					_cells[key] = PackedInt32Array()
				_cells[key].append(idx)


func triangle_count() -> int:
	return _tris.size() / 3


## Height of the highest surface under (x, z) that is no higher than
## [param below] (a ray cast straight down from there), or NAN over the drop.
func height_at(x: float, z: float, below: float = INF) -> float:
	var key := Vector2i(floori(x / CELL), floori(z / CELL))
	if not _cells.has(key):
		return NAN
	var best := -INF
	var p := Vector2(x, z)
	for idx in _cells[key]:
		var a := _tris[idx]
		var b := _tris[idx + 1]
		var c := _tris[idx + 2]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var c2 := Vector2(c.x, c.z)
		var v0 := b2 - a2
		var v1 := c2 - a2
		var d := v0.x * v1.y - v1.x * v0.y
		if absf(d) < 1e-9:
			continue
		var v2 := p - a2
		var u := (v2.x * v1.y - v1.x * v2.y) / d
		var v := (v0.x * v2.y - v2.x * v0.y) / d
		if u < -1e-5 or v < -1e-5 or u + v > 1.0 + 1e-5:
			continue
		var y := a.y + u * (b.y - a.y) + v * (c.y - a.y)
		if y <= below + 1e-4 and y > best:
			best = y
	return best if best > -INF else NAN


## True if every sample of the footprint has ground under it.
func supported(points: PackedVector2Array, below: float = INF) -> bool:
	for p in points:
		if is_nan(height_at(p.x, p.y, below)):
			return false
	return true


## How uneven the ground is under the points (highest minus lowest), INF
## if any point is over the drop.
func spread(points: PackedVector2Array, below: float = INF) -> float:
	var lo := INF
	var hi := -INF
	for p in points:
		var y := height_at(p.x, p.y, below)
		if is_nan(y):
			return INF
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return hi - lo if hi >= lo else INF


## Sample points of a footprint: the centre and a ring at [param inset] of
## the box's half extents (x, z), turned by [param yaw] and scaled.
static func footprint(at: Vector3, local_box: AABB, yaw: float, s: float = 1.0, inset: float = 0.8) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := local_box.get_center()
	var hx := local_box.size.x * 0.5 * inset
	var hz := local_box.size.z * 0.5 * inset
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	for off in [Vector2(0, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1),
			Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var local := Vector3(c.x + off.x * hx, 0.0, c.z + off.y * hz)
		var w := at + basis * local
		out.append(Vector2(w.x, w.z))
	return out


## Ground heights under each footprint point ([param below] caps the ray's
## start); NAN where a point is over the drop.
func heights(points: PackedVector2Array, below: float = INF) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in points:
		out.append(height_at(p.x, p.y, below))
	return out


## The height a prop with this footprint should stand at: the centre's
## ground, lowered toward the lowest supported sample so no corner is left
## in the air on a slope (a little sinking reads as resting in the ground,
## a gap reads as floating). NAN if the centre is over the drop.
func stand_height(points: PackedVector2Array, below: float = INF, max_sink: float = 0.25) -> float:
	var h := heights(points, below)
	if h.is_empty() or is_nan(h[0]):
		return NAN
	var lowest := h[0]
	for y in h:
		if not is_nan(y):
			lowest = minf(lowest, y)
	return maxf(lowest, h[0] - max_sink)


## The world bounds of [param n]'s meshes (its own and its children's).
static func world_aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b := _xform(mi) * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## The bounds of [param n]'s meshes in its own space (ignoring its own
## position, turn and scale): for a model whose origin is at its base.
static func local_aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := _xform(n).affine_inverse()
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b := inv * _xform(mi) * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Global transform that also works before the node enters the tree.
static func _xform(n: Node) -> Transform3D:
	if n is Node3D and (n as Node3D).is_inside_tree():
		return (n as Node3D).global_transform
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t
