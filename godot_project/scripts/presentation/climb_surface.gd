class_name ClimbSurface
extends RefCounted
## Finds where the rock actually is in front of the climber, so he climbs over and around
## ledges and overhangs instead of through them. Presentation only: the simulation never reads it.
##
## The set's meshes get trimesh colliders on their own physics layer; the presenter then casts
## rays straight at the wall from in front of the climber and keeps him just ahead of the
## furthest-forward rock it hits.

const LAYER_BIT := 1 << 19  # physics layer 20, away from anything else
const COLLIDER_NAME := "ClimbSurfaceBody"
## Heights up the body, and offsets across it, that are checked for rock.
const SAMPLE_HEIGHTS := [0.1, 0.6, 1.1, 1.6, 1.95]
const SAMPLE_OFFSETS := [-0.3, 0.0, 0.3]
const RAY_FROM := 4.0
const RAY_TO := -4.0


## Adds colliders to every mesh under [param root] that does not have one yet.
static func add_colliders(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c.name != COLLIDER_NAME:
				stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or mi.has_node(COLLIDER_NAME) or not mi.is_visible_in_tree():
			continue
		mi.create_trimesh_collision()
		for c in mi.get_children():
			if c is StaticBody3D and c.name != COLLIDER_NAME:
				c.name = COLLIDER_NAME
				(c as StaticBody3D).collision_layer = LAYER_BIT
				(c as StaticBody3D).collision_mask = 0


## The z of the most forward rock around [param at] (the climber's feet), or NAN if none is hit.
static func front_z(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var best := NAN
	for h in SAMPLE_HEIGHTS:
		for dx in SAMPLE_OFFSETS:
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(at.x + dx, at.y + h, RAY_FROM), Vector3(at.x + dx, at.y + h, RAY_TO), LAYER_BIT)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var z: float = hit.position.z
			if is_nan(best) or z > best:
				best = z
	return best


## The z of the rock face at one point (x, y), or NAN. Used for small things like falling rocks.
static func wall_z_at(space: PhysicsDirectSpaceState3D, x: float, y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y, RAY_FROM), Vector3(x, y, RAY_TO), LAYER_BIT)
	var hit := space.intersect_ray(q)
	return NAN if hit.is_empty() else float(hit.position.z)
