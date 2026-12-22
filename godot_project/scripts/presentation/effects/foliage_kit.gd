class_name FoliageKit
extends RefCounted
## Plants grown in code (effects pass, 22 Dec 2026), no Blender needed:
##
## - Fractal trees: a trunk that splits into two or three branches, each of
##   which splits again, a few levels down. Leafy ones carry alpha-masked
##   leaf cards at the tips; bare snags (dead, wind-stripped trees) stand on
##   the snowy acts.
## - Ferns: clumps of fronds on flat cards, cut out by alpha, at the foot of
##   the wall in Act I.
## - Vines: strips of leaves hanging from the crest that follow the rock's
##   surface (WallSurface finds it), kept to the sides of the route.
##
## Everything here is scenery: nothing stands between the camera and the
## climber's line, and the simulation never reads it.

const FOLIAGE_SHADER := preload("res://assets/shaders/foliage_card.gdshader")
const BARK_SHADER := preload("res://assets/shaders/bark_surface.gdshader")

const LEAF_GREEN := Color("5f7f3a")
const FERN_GREEN := Color("6a8a3e")
const VINE_GREEN := Color("587a36")
const BARK := Color("6b5138")
const SNAG := Color("7d756c")

static var _tree_cache := {}
## Radius of the part of a code-grown tree, or a fern clump, that touches
## the ground (grounded props pass).
const TRUNK_RADIUS := 0.3
const FERN_ROOT := 0.18
## Foliage materials made this session (WeatherFX sways them in gusts).
static var foliage_materials: Array[ShaderMaterial] = []


## Adds trees, ferns and vines for the act under [param root].
static func decorate(root: Node3D, scene: Node3D, act_id: StringName, rng: RandomNumberGenerator,
		faces: PackedVector3Array, half_w: float, crest: float) -> void:
	var holder := Node3D.new()
	holder.name = "Foliage"
	root.add_child(holder)
	# Grounded props pass: stand on the surface actually under them.
	var probe := Grounding.probe_for(scene.get_node("Terrain"))
	match act_id:
		&"glacier":
			_trees(holder, rng, probe, half_w, 3, false)
		&"summit_ridge":
			_trees(holder, rng, probe, half_w, 2, false)
		_:
			_trees(holder, rng, probe, half_w, 7, true)
			_ferns(holder, scene, rng, probe, half_w)
			_vines(holder, scene, rng, half_w, crest)


static func _trees(holder: Node3D, rng: RandomNumberGenerator, probe: GroundProbe, half_w: float,
		count: int, leafy: bool) -> void:
	var placed := 0
	var tries := 0
	while placed < count and tries < 200:
		tries += 1
		var x := rng.randf_range(-20.0, 20.0)
		var z := rng.randf_range(-18.0, 4.0)
		# Beside the wall, never in front of the face the camera watches.
		if absf(x) < half_w + 3.5:
			continue
		if z > -2.0 and absf(x) < half_w + 7.0:
			continue
		var yaw := rng.randf_range(0, TAU)
		var s := rng.randf_range(0.8, 1.25)
		var trunk := Grounding.base_box(AABB(), TRUNK_RADIUS)
		var y := Grounding.spot(probe, trunk, x, z, yaw, s)
		if is_nan(y):
			continue  # over the drop, or the trunk would hang off an edge
		var mi := MeshInstance3D.new()
		mi.name = "FractalTree%d" % placed
		mi.mesh = tree_mesh(rng.randi() % 3, leafy)
		mi.position = Vector3(x, y - 0.1, z)
		mi.rotation.y = yaw
		mi.scale = Vector3.ONE * s
		# Thin limbs throw long straight shadow lines across the wall at a
		# low sun, which read as glitches: these trees cast none.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		Grounding.mark(mi, 0.1, TRUNK_RADIUS)
		placed += 1


## A cached fractal tree. [param variant] picks the seed; leafy trees get
## leaf cards at their twig tips, snags stay bare.
static func tree_mesh(variant: int, leafy: bool) -> ArrayMesh:
	var key := "%d_%s" % [variant, leafy]
	if _tree_cache.has(key):
		return _tree_cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + variant * 17 + (0 if leafy else 500)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var depth := 5 if leafy else 4
	var trunk_len := rng.randf_range(1.5, 1.9) if leafy else rng.randf_range(1.6, 2.2)
	_branch(wood, leaves, rng, Vector3.ZERO, Vector3.UP, trunk_len, 0.16 if leafy else 0.12, depth, leafy)
	wood.generate_normals()
	var mesh := wood.commit()
	var bark := ShaderMaterial.new()
	bark.shader = BARK_SHADER
	bark.set_shader_parameter("rock_noise", ProceduralTextures.rock_noise())
	bark.set_shader_parameter("bark_tint", BARK if leafy else SNAG)
	bark.set_shader_parameter("use_vertex_color", 0.0)
	bark.set_shader_parameter("ridges", 4.0)
	mesh.surface_set_material(0, bark)
	if leafy:
		leaves.generate_normals()
		leaves.commit(mesh)
		mesh.surface_set_material(1, _card_material(ProceduralTextures.leaf_cluster(&"broad%d" % variant, LEAF_GREEN, 40 + variant), 0.05))
	_tree_cache[key] = mesh
	return mesh


## One limb, then its children: each a little shorter and thinner, turned
## away from the parent, leaning up toward the light (leafy) or out and
## twisted (snags).
static func _branch(wood: SurfaceTool, leaves: SurfaceTool, rng: RandomNumberGenerator, start: Vector3, dir: Vector3,
		length: float, radius: float, depth: int, leafy: bool) -> void:
	var end := start + dir * length
	var end_r := radius * 0.66
	_tube(wood, start, end, radius, end_r)
	if depth <= 0:
		if leafy:
			_leaf_cards(leaves, rng, end, 0.55 + rng.randf() * 0.25)
		return
	var children := 3 if rng.randf() < 0.35 else 2
	var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD).normalized()
	var turn0 := rng.randf_range(0, TAU)
	for i in children:
		var axis := side.rotated(dir, turn0 + TAU * i / children)
		var spread := deg_to_rad(rng.randf_range(24.0, 40.0) if leafy else rng.randf_range(28.0, 50.0))
		var d := dir.rotated(axis, spread)
		d = (d + Vector3.UP * (0.25 if leafy else 0.05)).normalized()
		var l := length * rng.randf_range(0.66, 0.8)
		_branch(wood, leaves, rng, end, d, l, end_r * 0.92, depth - 1, leafy)
	# Leafy trees also carry leaves along the outer limbs, not only the tips.
	if leafy and depth <= 2:
		_leaf_cards(leaves, rng, end, 0.45)


## A tapered six-sided tube from [param a] to [param b].
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	const SIDES := 6
	for i in SIDES:
		var a0 := TAU * i / SIDES
		var a1 := TAU * (i + 1) / SIDES
		var o0 := u * cos(a0) + v * sin(a0)
		var o1 := u * cos(a1) + v * sin(a1)
		var p0 := a + o0 * ra
		var p1 := a + o1 * ra
		var p2 := b + o1 * rb
		var p3 := b + o0 * rb
		for p in [p0, p2, p1, p0, p3, p2]:
			st.add_vertex(p)


## Two crossed leaf cards at a twig tip (root at UV.y = 1 for the sway).
static func _leaf_cards(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, size: float) -> void:
	for k in 2:
		var yaw := rng.randf_range(0, PI) + k * PI * 0.5
		var right := Vector3(cos(yaw), 0, sin(yaw)) * size
		var up := Vector3(0, size, 0).rotated(right.normalized(), rng.randf_range(-0.4, 0.4))
		var c := at + Vector3(0, size * 0.15, 0)
		_quad(st, c - right - up, c + right - up, c + right + up, c - right + up)


static func _quad(st: SurfaceTool, bl: Vector3, br: Vector3, tr: Vector3, tl: Vector3) -> void:
	var pts := [bl, br, tr, bl, tr, tl]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in 6:
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


static var _card_cache := {}


static func _card_material(tex: Texture2D, sway: float) -> ShaderMaterial:
	var key := "%d_%s" % [tex.get_instance_id(), sway]
	if _card_cache.has(key):
		return _card_cache[key]
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("leaf_tex", tex)
	m.set_shader_parameter("sway", sway)
	foliage_materials.append(m)
	_card_cache[key] = m
	return m


static func _ferns(holder: Node3D, scene: Node3D, rng: RandomNumberGenerator, probe: GroundProbe, half_w: float) -> void:
	var mat := _card_material(ProceduralTextures.fern(&"act1", FERN_GREEN), 0.06)
	var start_x := _start_x(scene)
	var placed := 0
	var tries := 0
	while placed < 14 and tries < 200:
		tries += 1
		var x := rng.randf_range(-half_w - 4.0, half_w + 4.0)
		if absf(x - start_x) < 1.4:
			continue  # leave the climber's first steps clear
		var z := rng.randf_range(1.3, 2.6)
		# On the start ledge, its rooted middle clear of the edge (the
		# fronds may arch out over it, as ferns do).
		var yaw := rng.randf_range(0, TAU)
		var s := rng.randf_range(0.6, 1.0)
		var y := Grounding.spot(probe, Grounding.base_box(AABB(), FERN_ROOT), x, z, yaw, s, 0.2, 1.0)
		if is_nan(y):
			continue  # off the start ledge
		var clump := MeshInstance3D.new()
		clump.name = "Fern%d" % placed
		clump.mesh = _fern_clump(rng)
		clump.material_override = mat
		clump.position = Vector3(x, y - 0.02, z)
		clump.rotation.y = yaw
		clump.scale = Vector3.ONE * s
		holder.add_child(clump)
		Grounding.mark(clump, 0.02, FERN_ROOT)
		placed += 1


static func _fern_clump(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds := rng.randi_range(5, 8)
	for i in fronds:
		var yaw := TAU * i / fronds + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var tilt := rng.randf_range(0.7, 1.15)  # radians from vertical
		var length := rng.randf_range(0.55, 0.8)
		var tip := (out * sin(tilt) + Vector3.UP * cos(tilt)) * length
		var side := out.cross(Vector3.UP).normalized() * 0.16
		_quad(st, -side, side, tip + side, tip - side)
	st.generate_normals()
	return st.commit()


static func _vines(holder: Node3D, scene: Node3D, rng: RandomNumberGenerator, half_w: float, crest: float) -> void:
	var wall := WallSurface.new(scene.get_node("Terrain"))
	if wall.is_empty():
		return
	var mat := _card_material(ProceduralTextures.vine(&"act1", VINE_GREEN), 0.03)
	var route_min := INF
	var route_max := -INF
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve:
		for i in path.curve.point_count:
			var px := path.curve.get_point_position(i).x
			route_min = minf(route_min, px)
			route_max = maxf(route_max, px)
	var placed := 0
	var tries := 0
	while placed < 9 and tries < 120:
		tries += 1
		var x := rng.randf_range(-half_w + 0.3, half_w - 0.3)
		if x > route_min - 1.3 and x < route_max + 1.3:
			continue  # away from the climber's line
		var top := crest - rng.randf_range(0.1, 0.6)
		var length := rng.randf_range(1.4, 3.6)
		var mesh := _vine_strip(wall, x, top, length, rng.randf_range(0.22, 0.34))
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Vine%d" % placed
		mi.mesh = mesh
		mi.material_override = mat
		holder.add_child(mi)
		placed += 1


## A vertical leaf strip from [param top] down, laid on the rock face.
static func _vine_strip(wall: WallSurface, x: float, top: float, length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := maxi(2, int(length / 0.3))
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var drift := 0.0
	for i in segs + 1:
		var t := float(i) / segs
		var y := top - t * length
		drift += sin(y * 2.3 + x) * 0.03
		var zl := wall.front_z(x + drift - width * 0.5, y)
		var zr := wall.front_z(x + drift + width * 0.5, y)
		if is_nan(zl) or is_nan(zr):
			if i < 3:
				return null
			break
		var l := Vector3(x + drift - width * 0.5, y, zl + 0.05)
		var r := Vector3(x + drift + width * 0.5, y, zr + 0.05)
		if i > 0:
			var v0 := 1.0 - float(i - 1) / segs
			var v1 := 1.0 - t
			var pts := [prev_l, r, prev_r, prev_l, l, r]
			var uvs := [Vector2(0, v0), Vector2(1, v1), Vector2(1, v0), Vector2(0, v0), Vector2(0, v1), Vector2(1, v1)]
			for k in 6:
				st.set_uv(uvs[k])
				st.add_vertex(pts[k])
		prev_l = l
		prev_r = r
	st.generate_normals()
	return st.commit()


static func _start_x(scene: Node3D) -> float:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve and path.curve.point_count > 0:
		return path.curve.get_point_position(0).x
	return 0.0


## The front of the cliff kit seen from the camera: the largest z of any
## wall triangle at (x, y), from the cliff meshes' triangles binned in a grid.
class WallSurface:
	const CELL := 0.5
	var _bins := {}

	func _init(terrain: Node3D) -> void:
		var stack: Array[Node] = [terrain]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n.name == "Scenery":
				continue
			stack.append_array(n.get_children())
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
				continue
			if not (mi.mesh.resource_name.contains("cliff") or mi.name.begins_with("cliff")):
				continue
			var xf := mi.global_transform
			var f := mi.mesh.get_faces()
			for i in range(0, f.size(), 3):
				var a := xf * f[i]
				var b := xf * f[i + 1]
				var c := xf * f[i + 2]
				var nrm := (b - a).cross(c - a)
				if absf(nrm.z) < 0.0001:
					continue
				var lo := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
				var hi := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
				for cx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
					for cy in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
						var key := Vector2i(cx, cy)
						if not _bins.has(key):
							_bins[key] = PackedVector3Array()
						var arr: PackedVector3Array = _bins[key]
						arr.append_array([a, b, c])
						_bins[key] = arr

	func is_empty() -> bool:
		return _bins.is_empty()

	## NAN where no wall is there.
	func front_z(x: float, y: float) -> float:
		var key := Vector2i(floori(x / CELL), floori(y / CELL))
		if not _bins.has(key):
			return NAN
		var arr: PackedVector3Array = _bins[key]
		var best := -INF
		var p := Vector2(x, y)
		for i in range(0, arr.size(), 3):
			var a := arr[i]
			var b := arr[i + 1]
			var c := arr[i + 2]
			var a2 := Vector2(a.x, a.y)
			var b2 := Vector2(b.x, b.y)
			var c2 := Vector2(c.x, c.y)
			if not Geometry2D.point_is_inside_triangle(p, a2, b2, c2):
				continue
			var v0 := b2 - a2
			var v1 := c2 - a2
			var v2 := p - a2
			var d := v0.x * v1.y - v1.x * v0.y
			if absf(d) < 1e-7:
				continue
			var u := (v2.x * v1.y - v1.x * v2.y) / d
			var v := (v0.x * v2.y - v2.x * v0.y) / d
			best = maxf(best, a.z + u * (b.z - a.z) + v * (c.z - a.z))
		return best if best > -INF else NAN
