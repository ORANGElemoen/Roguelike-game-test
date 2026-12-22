class_name MountainBackdrop
extends RefCounted
## Makes each climb read as one stretch of a huge mountain (mountain scale
## pass, 22 Dec 2026). Before this, a section was a short wall standing on
## flat ground; now the wall is the prow of a buttress high on the range:
##
## - the face carries on below the climb, past the section you just climbed
##   (a fixed rope, small ledges and last camp's lantern far below), down
##   into a sea of cloud with a valley glimpsed through the gaps
## - the climb starts from a bivouac ledge that juts out of the face, not
##   from the ground (the base camp props and the foot lantern stand on it)
## - the face turns back at arêtes on both sides, so past its edge there is
##   only air, distant ranges and the cloud sea
## - above the crest a broad shoulder leads to more of the mountain, set
##   back and fading into the haze
##
## Per act (ACTS): the higher the act, the further below the clouds and
## the valley lie and the lower the distant peaks stand, so Act I looks up
## at the range and Act III looks across and down on it.
##
## Called by SceneryStage.dress in place of the old flat ground. Returns
## the triangles of the surfaces things can stand on (the bivouac ledge and
## the shoulder), in the same space SceneryStage._ground_y reads.
## Presentation only: the simulation never reads any of it.

const CLIFF_VARIANTS := RouteStage.CLIFF_VARIANTS
const FAR_RANGE := "res://assets/environments/scenery/far_range.glb"
const GROUND := "res://assets/environments/scenery/ground.glb"
const LEDGE_SMALL := "res://assets/environments/ledge_small.glb"
const LEDGE_REST := "res://assets/environments/ledge_rest.glb"
const CLIFF_OVERHANG := "res://assets/environments/cliff_overhang.glb"

## Cliff tile: about 4.5 m wide and 6.1 m tall; rows overlap by 0.7 m.
const TILE_W := 4.0
const ROW_STEP := 5.4
## Columns of the main face (tile centres) and where it turns back.
const FACE_COLUMNS := [-10.0, -6.0, -2.0, 2.0, 6.0]
const RIGHT_EDGE := 8.0
const LEFT_EDGE := -12.0
## How sharply the face turns back at each arête (radians).
const ARETE_TURN := 1.0
const ARETE_TILES := 3
## How far down the face is built (it is lost in the haze by then).
const FACE_BOTTOM := -32.0
## Where the front of the main face sits (tile origins).
const FACE_Z := -0.4

## Per act: cloud sea height, valley floor, the distant ranges' height
## (y scale) and base, and how much mountain rises above the shoulder.
const ACTS := {
	&"lower_slopes": {"cloud_y": -60.0, "valley_y": -170.0, "range_sy": 5.2, "range_y": -66.0, "upper_rows": 3, "massif_sy": 4.2},
	&"glacier": {"cloud_y": -72.0, "valley_y": -230.0, "range_sy": 4.2, "range_y": -100.0, "upper_rows": 2, "massif_sy": 3.0},
	&"summit_ridge": {"cloud_y": -84.0, "valley_y": -290.0, "range_sy": 3.2, "range_y": -132.0, "upper_rows": 1, "massif_sy": 1.2},
}

static var _cloud_shader: Shader


static func settings(act: ActDefinition) -> Dictionary:
	var id: StringName = act.id if act != null else &"lower_slopes"
	return ACTS.get(id, ACTS[&"lower_slopes"])


## Builds the backdrop under [param root] (SceneryStage's "Scenery" node)
## and returns the standing surfaces' triangles.
static func build(root: Node3D, scene: Node3D, act: ActDefinition, crest: float, mood: Dictionary) -> PackedVector3Array:
	var s := settings(act)
	var holder := Node3D.new()
	holder.name = "MountainBackdrop"
	root.add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str("backdrop", crest, act.id if act != null else &"none"))
	var start := _start(scene)

	var cloud_y: float = s["cloud_y"]
	# The face below the climb fades into the haze (DropFog, height fog) well
	# before the clouds, so it only needs to reach about 30 m down.
	_fill_face(holder, scene, rng, crest, FACE_BOTTOM)
	_aretes(holder, rng, crest, FACE_BOTTOM)
	var faces := PackedVector3Array()
	faces.append_array(_bivouac_ledge(holder, rng, start))
	faces.append_array(_shoulder(holder, rng, crest))
	_upper_mountain(holder, rng, crest, int(s["upper_rows"]), float(s["massif_sy"]))
	_below(holder, rng, start, cloud_y)
	_valley(holder, s)
	_far_ranges(holder, s)
	_cloud_sea(holder, mood, cloud_y)
	holder.set_meta(&"standing_faces", faces)
	return faces


## Where the climb starts (first curve point).
static func _start(scene: Node3D) -> Vector3:
	var path: Path3D = scene.get_node_or_null("ClimbPath")
	if path and path.curve and path.curve.point_count > 0:
		return path.curve.get_point_position(0)
	return Vector3(-1.6, 0.0, 1.3)


## Cliff tiles already in the set (RouteStage's or the authored ones).
static func _existing_tiles(scene: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var terrain: Node3D = scene.get_node_or_null("Terrain")
	if terrain == null:
		return out
	var stack: Array[Node] = [terrain]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var n3 := n as Node3D
		if n3 and n3.scene_file_path.contains("cliff_face") and n3.is_visible_in_tree():
			out.append(n3.position)
			continue
		if n.name == "Scenery":
			continue
		stack.append_array(n.get_children())
	return out


## Fills the main face out to both arêtes and down into the clouds, leaving
## the tiles that are already there.
static func _fill_face(holder: Node3D, scene: Node3D, rng: RandomNumberGenerator, crest: float, bottom: float) -> void:
	var have := _existing_tiles(scene)
	var top_row := crest - 6.1
	for t in have:
		top_row = maxf(top_row, t.y)
	var k := 0
	while true:
		var y := top_row - ROW_STEP * k
		if y + 6.1 < bottom:
			break
		for x in FACE_COLUMNS:
			var taken := false
			for t in have:
				if absf(t.x - x) < 1.0 and absf(t.y - y) < ROW_STEP * 0.5:
					taken = true
					break
			if taken:
				continue
			# Lower down the face steps out a little, so it sweeps down and
			# away under the climb instead of hanging over the drop.
			var z := FACE_Z + rng.randf_range(-0.2, 0.0) + clampf(-y * 0.03, 0.0, 0.9)
			var t := _tile(holder, rng, Vector3(x + rng.randf_range(-0.3, 0.3), y, z), rng.randf_range(-0.05, 0.05))
			t.scale = Vector3(rng.randf_range(0.95, 1.08), rng.randf_range(0.95, 1.1), 1.0)
		k += 1


## The face turns back on both sides: past these there is only air.
static func _aretes(holder: Node3D, rng: RandomNumberGenerator, crest: float, bottom: float) -> void:
	var c := cos(ARETE_TURN)
	var s := sin(ARETE_TURN)
	var k := 0
	while true:
		var y := crest - 6.1 - ROW_STEP * k
		if y + 6.1 < bottom:
			break
		var dz := clampf(-y * 0.03, 0.0, 0.9)
		for i in ARETE_TILES:
			var along := TILE_W * (i + 0.5)
			_tile(holder, rng, Vector3(RIGHT_EDGE + along * c, y, FACE_Z + dz - along * s), ARETE_TURN)
			_tile(holder, rng, Vector3(LEFT_EDGE - along * c, y, FACE_Z + dz - along * s), -ARETE_TURN)
		k += 1


static func _tile(holder: Node3D, rng: RandomNumberGenerator, at: Vector3, yaw: float) -> Node3D:
	var path: String = CLIFF_VARIANTS[rng.randi() % CLIFF_VARIANTS.size()]
	return _place(holder, path, at, yaw)


## The bivouac ledge the climb starts from: two big slabs of the kit's
## resting-ledge rock jutting out of the face, wide enough for the foot
## lantern and a small camp beside it, with a lip of boulders.
static func _bivouac_ledge(holder: Node3D, rng: RandomNumberGenerator, start: Vector3) -> PackedVector3Array:
	var ledge := Node3D.new()
	ledge.name = "BivouacLedge"
	holder.add_child(ledge)
	var faces := PackedVector3Array()
	# Piece: [x offset from the start, z, scale x, y, z, yaw]. The kit ledge
	# is 2.8 m wide, 0.92 m tall and 1.3 m deep, top at its own y = 0.92.
	var pieces := [
		[0.5, -0.3, 1.75, 1.7, 2.4, 0.04],
		# Wider and deeper than the first, so the base camp's tent fits on it
		# whole (grounded props pass).
		[3.7, -0.3, 1.45, 1.3, 3.8, -0.06],
	]
	for k in pieces.size():
		var piece: Array = pieces[k]
		var sy: float = piece[3]
		var n := _place(ledge, LEDGE_REST, Vector3(start.x + piece[0], start.y - 0.92 * sy + 0.02, piece[1]), piece[5])
		n.scale = Vector3(piece[2], sy, piece[4])
		# Grounded props pass: the kit ledge's top is rough, its highest bump
		# 0.92 m up but most of it well below, so lining up the bump left the
		# climber and the camp standing in the air. Lift each piece so its
		# real surface is level with the climber's feet: under the start for
		# the first piece, across the middle of the second.
		var probe := GroundProbe.from_nodes([n])
		var at := PackedVector2Array([Vector2(start.x, start.z), Vector2(start.x - 0.4, start.z + 0.4), Vector2(start.x + 0.5, start.z + 0.5)])
		if k > 0:
			var cx: float = start.x + float(piece[0])
			at = PackedVector2Array([Vector2(cx, 1.6), Vector2(cx - 0.8, 2.2), Vector2(cx + 0.8, 2.0)])
		var hs: Array[float] = []
		for p in at:
			var h := probe.height_at(p.x, p.y)
			if not is_nan(h):
				hs.append(h)
		if not hs.is_empty():
			hs.sort()
			n.position.y += start.y - hs[hs.size() / 2]
		faces.append_array(_top_faces(n))
		# A rock buttress under the slab, thick where it meets the face and
		# thinning toward the lip, so the ledge grows out of the wall instead
		# of reading as a thin shelf stuck on it.
		var depth: float = 1.29 * float(piece[4])
		var under := _place(ledge, CLIFF_OVERHANG, Vector3(n.position.x, n.position.y + 0.25 - 1.16 * 1.6, -0.1), float(piece[5]))
		under.name = "LedgeButtress%d" % k
		under.scale = Vector3(2.8 * float(piece[2]) / 3.0 * 0.92, 1.6, depth * 0.75 / 1.68)
	return faces


## The upward-facing triangles of a placed piece, in the holder's space.
static func _top_faces(n: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := mi.global_transform
		var f := mi.mesh.get_faces()
		var box := xf * mi.get_aabb()
		# Flat triangles in the upper half: the top, not the underside.
		var mid_y := box.position.y + box.size.y * 0.5
		for i in range(0, f.size(), 3):
			var a := xf * f[i]
			var b := xf * f[i + 1]
			var cc := xf * f[i + 2]
			var nrm := (b - a).cross(cc - a).normalized()
			if absf(nrm.y) > 0.6 and (a.y + b.y + cc.y) / 3.0 > mid_y:
				out.append_array([a, b, cc])
	return out


## The broad shoulder on top of the buttress. Its front follows the crest
## and both arêtes, so it never hangs over the drop.
static func _shoulder(holder: Node3D, rng: RandomNumberGenerator, crest: float) -> PackedVector3Array:
	var c := cos(ARETE_TURN)
	var s := sin(ARETE_TURN)
	var reach := TILE_W * ARETE_TILES
	var outline := PackedVector2Array([
		Vector2(LEFT_EDGE - reach * c, FACE_Z - reach * s), Vector2(LEFT_EDGE, 0.35), Vector2(RIGHT_EDGE, 0.35),
		Vector2(RIGHT_EDGE + reach * c, FACE_Z - reach * s), Vector2(RIGHT_EDGE + reach * c + 6.0, -14.0),
		Vector2(LEFT_EDGE - reach * c - 6.0, -14.0),
	])
	# Topped with the act's cover (moss in Act I, snow higher up).
	return _slab(holder, "Shoulder", outline, crest - 0.02, 0.8, rng, 0.12, "mat_cover_slab")


## A flat-topped slab: the outline (x, z) is the top at [param y]; the sides
## fall [param depth] and pull in towards the face, like rock jutting out.
## Top and sides use materials whose names SceneryStage and SurfaceFX know
## ("ground", "sandstone"), so they take the act's colours and surfaces.
static func _slab(holder: Node3D, name: String, outline: PackedVector2Array, y: float, depth: float,
		rng: RandomNumberGenerator, bump: float, top_name: String = "mat_ground_slab") -> PackedVector3Array:
	var idx := Geometry2D.triangulate_polygon(outline)
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	top.set_smooth_group(-1)
	var heights := PackedFloat32Array()
	for i in outline.size():
		heights.append(rng.randf_range(-bump, bump))
	var faces := PackedVector3Array()
	for i in range(0, idx.size(), 3):
		# Wound so the top faces up.
		for j in [0, 2, 1]:
			var v := outline[idx[i + j]]
			var p := Vector3(v.x, y + heights[idx[i + j]], v.y)
			top.set_color(Color.WHITE)
			top.set_uv(Vector2(v.x, v.y) * 0.25)
			top.add_vertex(p)
			faces.append(p)
	top.generate_normals()
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	sides.set_smooth_group(-1)
	var n := outline.size()
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var ta := Vector3(a.x, y + heights[i], a.y)
		var tb := Vector3(b.x, y + heights[(i + 1) % n], b.y)
		# The underside tucks back towards the face (z -> about 0).
		var ba := Vector3(a.x, y - depth * rng.randf_range(0.8, 1.2), minf(a.y, 0.0) + a.y * 0.15)
		var bb := Vector3(b.x, y - depth * rng.randf_range(0.8, 1.2), minf(b.y, 0.0) + b.y * 0.15)
		for p in [ta, ba, tb, tb, ba, bb]:
			sides.set_color(Color.WHITE)
			sides.set_uv(Vector2(p.x + p.z, p.y) * 0.25)
			sides.add_vertex(p)
	sides.generate_normals()
	var mesh := top.commit()
	sides.commit(mesh)
	var ground := StandardMaterial3D.new()
	ground.resource_name = top_name
	ground.albedo_color = SceneryStage.DEFAULT_GROUND
	ground.roughness = 0.95
	ground.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rock := StandardMaterial3D.new()
	rock.resource_name = "mat_sandstone_slab"
	rock.albedo_color = RouteStage.KIT_ROCK
	rock.roughness = 0.9
	rock.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, ground)
	mesh.surface_set_material(1, rock)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.set_meta(Grounding.SURFACE, true)  # props stand on it
	mi.mesh = mesh
	holder.add_child(mi)
	return faces


## More of the mountain above the shoulder: the next step of cliff right
## behind it (the next section), then the massif rising into the haze.
static func _upper_mountain(holder: Node3D, rng: RandomNumberGenerator, crest: float, rows: int, massif_sy: float) -> void:
	var band := Node3D.new()
	band.name = "UpperMountain"
	holder.add_child(band)
	for r in rows:
		var scale := 2.3 + 0.5 * r
		var y := crest - 1.5 + r * 6.1 * 1.8 * 0.85
		var z := -16.0 - 10.0 * r
		var x := -44.0 + rng.randf_range(-2.0, 2.0)
		while x < 44.0:
			var n := _tile(band, rng, Vector3(x, y + rng.randf_range(-1.0, 1.0), z + rng.randf_range(-1.5, 1.5)), rng.randf_range(-0.15, 0.15))
			n.scale = Vector3(scale, scale * rng.randf_range(0.9, 1.2), scale)
			x += TILE_W * scale * 0.85
	# The massif: the distant-range piece, close and tall, behind it all.
	var m := _place(band, FAR_RANGE, Vector3(0, crest - 20.0, -60.0), PI)
	m.name = "Massif"
	m.scale = Vector3(0.9, massif_sy, 0.5)


## The section you just climbed, below the ledge: a fixed rope running down
## the face past two small ledges to last camp, whose lantern still glows.
static func _below(holder: Node3D, rng: RandomNumberGenerator, start: Vector3, cloud_y: float) -> void:
	var below := Node3D.new()
	below.name = "BelowRoute"
	holder.add_child(below)
	var camp_y := start.y - 14.0
	var camp := Vector3(start.x - 3.2, camp_y, 1.0)
	var mid := [
		Vector3(start.x + 0.6, start.y - 4.6, 1.05),
		Vector3(start.x - 1.6, start.y - 9.3, 1.1),
	]
	for m in mid:
		_place(below, LEDGE_SMALL, m + Vector3(-0.3, -0.4, -0.85), rng.randf_range(-0.2, 0.2))
	_place(below, LEDGE_REST, camp + Vector3(0.0, -0.6, -1.3), rng.randf_range(-0.1, 0.1))
	# The rope: from the ledge's lip down through the small ledges to camp,
	# sagging a little between anchors.
	var pts: Array[Vector3] = [Vector3(start.x + 0.2, start.y - 0.05, 1.55)]
	for m in mid:
		pts.append(m + Vector3(0, 0.1, 0.35))
	pts.append(camp + Vector3(0.6, 0.15, 0.3))
	below.add_child(_rope(pts))
	# Last camp's lantern: just a glow (no light), so it costs nothing.
	var glow := MeshInstance3D.new()
	glow.name = "LastCampGlow"
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ffd59a")
	m.emission_enabled = true
	m.emission = Color("ffc477")
	m.emission_energy_multiplier = 8.0
	sphere.material = m
	glow.mesh = sphere
	glow.position = camp + Vector3(0.9, 0.15, -0.1)
	below.add_child(glow)


## A rope as a thin tube through [param pts], sagging between them.
static func _rope(pts: Array[Vector3]) -> MeshInstance3D:
	var line: Array[Vector3] = []
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		for k in 10:
			var t := k / 10.0
			var p := a.lerp(b, t)
			p.z += sin(t * PI) * 0.25
			line.append(p)
	line.append(pts[pts.size() - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.025
	var sides := 6
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var dir := (b - a).normalized()
		var u := dir.cross(Vector3.FORWARD).normalized()
		if u.length() < 0.1:
			u = dir.cross(Vector3.RIGHT).normalized()
		var v := dir.cross(u)
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var o0 := (u * cos(a0) + v * sin(a0)) * r
			var o1 := (u * cos(a1) + v * sin(a1)) * r
			for p in [a + o0, b + o0, b + o1, a + o0, b + o1, a + o1]:
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "FixedRope"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("c8452f")
	mat.roughness = 0.8
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The valley floor far below, seen through gaps in the cloud.
static func _valley(holder: Node3D, s: Dictionary) -> void:
	var v := _place(holder, GROUND, Vector3(0, s["valley_y"], 260.0))
	v.name = "Valley"
	v.scale = Vector3(10.0, 5.0, 10.0)


## A ring of distant ranges, standing in the valley: tall in Act I, level
## with you in Act II, below you on the summit ridge.
static func _far_ranges(holder: Node3D, s: Dictionary) -> void:
	for k in 4:
		var r := _place(holder, FAR_RANGE, Vector3(0, s["range_y"], 0), PI + k * PI * 0.5)
		r.name = "FarRange%d" % k
		var spread := 2.6 if k != 0 else 3.2
		r.scale = Vector3(spread, s["range_sy"], spread)
	# A second, nearer ring, turned so its peaks fall between the first's.
	for k in 4:
		var r := _place(holder, FAR_RANGE, Vector3(0, float(s["range_y"]) * 0.8, 0), PI * 0.25 + k * PI * 0.5)
		r.name = "NearRange%d" % k
		r.scale = Vector3(1.7, float(s["range_sy"]) * 0.75, 1.7)


## Two layers of cloud far below: thick against the mountain, breaking up
## into gaps further out.
static func _cloud_sea(holder: Node3D, mood: Dictionary, cloud_y: float) -> void:
	var tint: Color = (mood["fog_color"] as Color).lerp(Color.WHITE, 0.7)
	for layer in 2:
		var mi := MeshInstance3D.new()
		mi.name = "CloudSea%d" % layer
		var plane := PlaneMesh.new()
		plane.size = Vector2(1600, 1600)
		plane.subdivide_width = 0
		plane.subdivide_depth = 0
		mi.mesh = plane
		mi.position = Vector3(0, cloud_y - layer * 7.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cm := cloud_material(tint, layer)
		cm.set_shader_parameter("haze", mood["sky_horizon"])
		mi.material_override = cm
		holder.add_child(mi)


static func cloud_material(tint: Color, layer: int) -> ShaderMaterial:
	if _cloud_shader == null:
		_cloud_shader = load("res://assets/shaders/cloud_sea.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _cloud_shader
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 4
	noise.frequency = 0.008
	noise.seed = 11 + layer
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	m.set_shader_parameter("noise", tex)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("shade", tint.darkened(0.32).lerp(Color("8a94b8"), 0.25))
	m.set_shader_parameter("layer", float(layer))
	return m


static func _place(parent: Node3D, path: String, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n
