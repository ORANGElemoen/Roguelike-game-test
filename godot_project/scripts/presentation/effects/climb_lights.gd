class_name ClimbLights
extends RefCounted
## Glowing things in the climbing view (effects pass, 22 Dec 2026). With
## the environment's glow (bloom), bright emissive surfaces bleed a soft
## halo, so these read as real lights:
##
## - Headlamp: the climber's lamp lens glows and casts a small warm pool on
##   the rock in front of them.
## - Lanterns: a camp lantern on every resting ledge and one at the foot of
##   the route, with a warm light that flickers (EffectsRig animates it).
##
## The lantern is the modelled assets/props/camp_lantern.glb (Blender, 22 Dec
## 2026); if that file is missing it falls back to primitive meshes built here.

const LEDGE_REST := "res://assets/environments/ledge_rest.glb"
const LANTERN_MODEL := "res://assets/props/camp_lantern.glb"
const CAMP_TENT := "res://assets/props/camp_tent.glb"
const CAMP_STOVE := "res://assets/props/camp_stove.glb"
const ROPE_COIL := "res://assets/props/rope_coil.glb"
const LAMP_MATERIAL := "mat_lamp_glow"
const WARM := Color("ffc477")


## Lights the climber's headlamp. Returns the SpotLight3D, or null if the
## model has no lamp surface.
static func headlamp(climber_root: Node3D) -> SpotLight3D:
	var head := _find_mesh_with(climber_root, LAMP_MATERIAL)
	if head == null:
		return null
	var surface := -1
	for s in head.mesh.get_surface_count():
		var m := head.mesh.surface_get_material(s)
		if m and m.resource_name == LAMP_MATERIAL:
			surface = s
	var src := head.get_active_material(surface) as StandardMaterial3D
	if src:
		var glow: StandardMaterial3D = src.duplicate()
		glow.emission_enabled = true
		glow.emission = Color("fff1d0")
		glow.emission_energy_multiplier = 6.0
		head.set_surface_override_material(surface, glow)
	# Aim the light along the lens's direction from the head's middle.
	var verts: PackedVector3Array = head.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var lens := Vector3.ZERO
	for v in verts:
		lens += v
	lens /= maxf(1.0, verts.size())
	var spot := SpotLight3D.new()
	spot.name = "Headlamp"
	var skeleton := head.get_parent() as Skeleton3D
	var bone := skeleton.find_bone("head") if skeleton else -1
	if bone >= 0:
		# Rigged climber: ride on the head bone so the lamp follows every pose.
		var attach := BoneAttachment3D.new()
		attach.name = "HeadlampBone"
		attach.bone_name = "head"
		skeleton.add_child(attach)
		attach.add_child(spot)
		var rest := skeleton.get_bone_global_rest(bone)
		var lens_s := head.transform * lens
		var fwd_s := Vector3(lens_s.x - rest.origin.x, 0.0, lens_s.z - rest.origin.z)
		if fwd_s.length() < 0.001:
			fwd_s = Vector3(0, 0, 1)
		var aim_s := (fwd_s.normalized() + Vector3(0, -0.25, 0)).normalized()
		var world_pose := Transform3D(Basis.looking_at(aim_s, Vector3.UP), lens_s + fwd_s.normalized() * 0.03)
		spot.transform = rest.affine_inverse() * world_pose
	else:
		var centre := head.mesh.get_aabb().get_center()
		var fwd := Vector3(lens.x - centre.x, 0.0, lens.z - centre.z)
		if fwd.length() < 0.001:
			fwd = Vector3(0, 0, 1)
		head.add_child(spot)
		# In the head's own space: a little ahead of the lens, tipped down a touch.
		var aim := (fwd.normalized() + Vector3(0, -0.25, 0)).normalized()
		spot.transform = Transform3D(Basis.looking_at(aim, Vector3.UP), lens + fwd.normalized() * 0.03)
	spot.light_color = Color("fff1d0")
	spot.light_energy = 2.2
	spot.spot_range = 3.5
	spot.spot_angle = 26.0
	spot.spot_angle_attenuation = 1.6
	spot.shadow_enabled = false
	spot.light_volumetric_fog_energy = 0.6
	return spot


static func _find_mesh_with(root: Node, material_name: String) -> MeshInstance3D:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and m.resource_name == material_name:
				return mi
	return null


## Puts a lantern on each resting ledge under [param terrain] and one at
## the foot of the route. Returns the OmniLight3Ds (for the flicker).
static func lanterns(terrain: Node3D, foot: Vector3, shadows: bool) -> Array[OmniLight3D]:
	var lights: Array[OmniLight3D] = []
	var holder := Node3D.new()
	holder.name = "Lanterns"
	terrain.add_child(holder)
	var stack: Array[Node] = [terrain]
	var ledges: Array[Node3D] = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == holder or n.name == "Scenery":
			continue
		stack.append_array(n.get_children())
		var n3 := n as Node3D
		if n3 and n3.is_visible_in_tree() and (n3.scene_file_path == LEDGE_REST or n3.name == "LedgeRest"):
			ledges.append(n3)
	for ledge in ledges:
		var mi := _first_mesh(ledge)
		if mi == null:
			continue
		# Toward the back corner of the ledge, out of the climber's way.
		var local := Vector3(0.95, 0.0, 0.35)
		var top := _top_y(mi, local.x, local.z)
		if is_nan(top):
			continue
		var at := mi.global_transform * Vector3(local.x, top, local.z)
		lights.append(_lantern(holder, at, shadows))
	lights.append(_lantern(holder, foot, shadows))
	return lights


## A small base camp at the foot of the route: a tent off to the right, and a
## stove and a rope coil beside the foot lantern. Pieces whose model is
## missing are skipped. Dressing only; nothing in the game reads it.
static func base_camp(terrain: Node3D, foot: Vector3) -> void:
	var holder := Node3D.new()
	holder.name = "BaseCamp"
	terrain.add_child(holder)
	_place(holder, CAMP_TENT, foot + Vector3(3.1, 0.0, 1.3), -0.3)
	_place(holder, CAMP_STOVE, foot + Vector3(0.5, 0.0, 0.2), 0.5)
	_place(holder, ROPE_COIL, foot + Vector3(1.0, 0.0, 0.45), 0.9)


static func _place(parent: Node3D, path: String, at: Vector3, yaw: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var n := (load(path) as PackedScene).instantiate() as Node3D
	parent.add_child(n)
	n.global_position = at
	n.rotation.y = yaw


static func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _first_mesh(c)
		if m:
			return m
	return null


## Highest point of the mesh's triangles at local (x, z), or NAN.
static func _top_y(mi: MeshInstance3D, x: float, z: float) -> float:
	var f := mi.mesh.get_faces()
	var best := -INF
	var p := Vector2(x, z)
	for i in range(0, f.size(), 3):
		var a := f[i]
		var b := f[i + 1]
		var c := f[i + 2]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var c2 := Vector2(c.x, c.z)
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
		best = maxf(best, a.y + u * (b.y - a.y) + v * (c.y - a.y))
	return best if best > -INF else NAN


static func _lantern(parent: Node3D, at: Vector3, shadows: bool) -> OmniLight3D:
	var root := Node3D.new()
	root.name = "Lantern"
	parent.add_child(root)
	root.global_position = at
	if ResourceLoader.exists(LANTERN_MODEL):
		# The modelled lantern (blender_source/props/build_camp_kit.py). Its glass
		# is emissive, so the bloom picks it up; the light itself is added below.
		root.add_child((load(LANTERN_MODEL) as PackedScene).instantiate())
	else:
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color("2b2724")
		metal.metallic = 0.6
		metal.roughness = 0.45
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color("ffd59a")
		glass.emission_enabled = true
		glass.emission = WARM
		glass.emission_energy_multiplier = 5.0
		glass.roughness = 0.2
		_part(root, _cyl(0.075, 0.085, 0.03), metal, 0.015)          # base
		_part(root, _cyl(0.058, 0.058, 0.13), glass, 0.095)          # glowing glass
		for k in 4:                                                  # frame posts
			var post := _part(root, _cyl(0.008, 0.008, 0.14), metal, 0.095)
			post.position.x = cos(k * PI * 0.5 + 0.785) * 0.062
			post.position.z = sin(k * PI * 0.5 + 0.785) * 0.062
		_part(root, _cyl(0.03, 0.085, 0.05), metal, 0.185)            # cap
		var ring := TorusMesh.new()
		ring.inner_radius = 0.022
		ring.outer_radius = 0.032
		var handle := _part(root, ring, metal, 0.225)
		handle.rotation.x = PI * 0.5
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.position = Vector3(0, 0.1, 0)
	light.light_color = WARM
	light.light_energy = 1.3
	light.omni_range = 2.4
	light.omni_attenuation = 1.4
	light.shadow_enabled = shadows
	light.light_volumetric_fog_energy = 1.5
	root.add_child(light)
	return light


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 10
	c.rings = 1
	return c


static func _part(root: Node3D, mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = Vector3(0, y, 0)
	root.add_child(mi)
	return mi
