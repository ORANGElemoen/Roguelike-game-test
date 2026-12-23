extends SceneTree
## Checks the climber's route for clipping (22 Dec 2026): builds generated
## climbs from a few expeditions, gives every rock, ledge and cliff mesh a
## collision shape, then walks a climber-sized body up each climb path and
## reports where it passes through something, and how far the feet are from
## the ground where he stands (start, rest ledges, top). Development tool:
##
##   godot --headless --path godot_project -s res://scripts/debug/climb_clearance.gd -- --seeds=1,2,3
##   (--verbose lists every hit; --ridge adds The Broken Ridge)

const EXPEDITION := "res://scenes/main/expedition.tscn"
const CLIMBING := "res://scenes/climbing/climbing_encounter.tscn"
## Body parts, relative to the climber's position on the path (his feet):
## [name, centre offset, radius]. The climber faces -Z (the wall).
const PARTS := [
	["feet", Vector3(0, 0.1, -0.02), 0.08],
	["shins", Vector3(0, 0.35, 0.0), 0.11],
	["hips", Vector3(0, 0.82, 0.02), 0.16],
	["chest", Vector3(0, 1.2, 0.0), 0.17],
	["pack", Vector3(0, 1.15, 0.22), 0.15],
	["head", Vector3(0, 1.6, 0.0), 0.13],
]
## Names of meshes that don't count (soft things he can brush past).
const SOFT := ["pine", "shrub", "fern", "vine", "leaf", "grass", "broadleaf", "snow_fall", "cloud", "mist", "tree", "foliage", "moss", "icicle", "cards"]

var seeds: Array = [1, 2, 3]
var verbose := false
## Also pose the climber through every move and check his hands, knees and
## feet (--limbs).
var limbs := false
var total_limb_hits := 0
var total_limb_samples := 0
var all_gaps: Array = []
var ridge := false
var total_hits := 0
var total_samples := 0
var routes := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = Array(a.trim_prefix("--seeds=").split(",")).map(func(v: String) -> int: return int(v))
		elif a == "--verbose":
			verbose = true
		elif a == "--ridge":
			ridge = true
		elif a == "--limbs":
			limbs = true
	_run.call_deferred()


func _run() -> void:
	var keep := root.get_children()
	for seed_value in seeds:
		var game: Node = load(EXPEDITION).instantiate()
		game.set("_seed", seed_value)
		root.add_child(game)
		await _wait(0.6)
		var expedition: ExpeditionState = game.get("expedition")
		var config: Object = game.get("config")
		for c in root.get_children():
			if not keep.has(c):
				c.free()
		await _wait(0.1)
		for node in expedition.map.nodes:
			if node.kind != MapNode.Kind.CLIMB or node.route == null:
				continue
			var enc: Node = load(CLIMBING).instantiate()
			enc.route = node.route
			enc.deck = expedition.deck
			enc.hand_seed = 1
			enc.standalone_rewards = false
			enc.expedition_mode = true
			enc.start_state = expedition.make_run_state()
			enc.act = config.acts[node.act]
			root.add_child(enc)
			await _probe(enc, "seed %d act %d %s" % [seed_value, node.act + 1, node.route.display_name])
			enc.free()
			await _wait(0.05)
	if ridge:
		var r: Node = load(CLIMBING).instantiate()
		root.add_child(r)
		await _probe(r, "Broken Ridge")
		r.free()
	print("\n%d climbs, %d samples, %d with the body inside something (%.1f%%)" % [routes, total_samples, total_hits, 100.0 * total_hits / maxf(total_samples, 1)])
	if limbs:
		all_gaps.sort()
		if not all_gaps.is_empty():
			print("hand to rock gap: median %.2f m, 10%% %.2f, 90%% %.2f" % [all_gaps[all_gaps.size() / 2], all_gaps[all_gaps.size() / 10], all_gaps[all_gaps.size() * 9 / 10]])
		print("posed moves: %d samples, %d with a hand, knee or foot inside rock (%.1f%%)" % [total_limb_samples, total_limb_hits, 100.0 * total_limb_hits / maxf(total_limb_samples, 1)])
	quit(0)


func _probe(enc: Node, label: String) -> void:
	routes += 1
	await _wait(0.05)
	var terrain: Node3D = enc.get_node("Terrain")
	var bodies := []
	for mi in terrain.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree() or mi.mesh == null:
			continue
		var lname := _path_name(mi, terrain).to_lower()
		var soft := false
		for s in SOFT:
			soft = soft or lname.contains(s)
		if soft:
			continue
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = mi.mesh.create_trimesh_shape()
		if shape.shape == null:
			continue
		# Generated meshes wind their faces the other way: hit both sides.
		(shape.shape as ConcavePolygonShape3D).backface_collision = true
		body.add_child(shape)
		body.set_meta(&"what", _path_name(mi, terrain))
		mi.add_child(body)
		bodies.append(body)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = (enc as Node3D).get_world_3d().direct_space_state
	var presenter: ClimbPresenter = enc.get("presenter")
	var path: Path3D = presenter.path
	var curve := path.curve
	var route: RouteDefinition = enc.get("route")
	var hits_here := 0
	var samples := 0
	var where := {}
	for beat in route.beat_count():
		var a := presenter.offset_for_beat_end(beat - 1)
		var b := presenter.offset_for_beat_end(beat)
		var steps := maxi(4, int((b - a) / 0.08))
		for k in steps + 1:
			var off := lerpf(a, b, float(k) / steps)
			var p := path.to_global(curve.sample_baked(off))
			samples += 1
			for part in PARTS:
				var q := PhysicsShapeQueryParameters3D.new()
				var sphere := SphereShape3D.new()
				sphere.radius = part[2]
				q.shape = sphere
				q.transform = Transform3D(Basis(), p + part[1])
				var res := space.intersect_shape(q, 4)
				if res.is_empty():
					continue
				hits_here += 1
				var what: String = str(res[0]["collider"].get_meta(&"what", "?"))
				var kind := _beat_kind(route.beats[beat], beat == route.beat_count() - 1)
				var key := "%s %s in %s" % [kind, part[0], what.get_slice("/", 0) if what.contains("/") else what]
				where[key] = int(where.get(key, 0)) + 1
				if verbose:
					print("   beat %d (%s) t=%.2f %s inside %s at %s" % [beat, kind, float(k) / steps, part[0], what, p])
				break
	# Feet against the ground where he stands still: start, ledges, top.
	var stands := ["start %s" % _gap(space, path.to_global(curve.sample_baked(0.0)))]
	for beat in route.beat_count():
		if route.beats[beat].is_rest() or beat == route.beat_count() - 1:
			stands.append("%s %s" % ["rest" if route.beats[beat].is_rest() else "top", _gap(space, path.to_global(curve.sample_baked(presenter.offset_for_beat_end(beat))))])
	total_hits += hits_here
	total_samples += samples
	if verbose:
		_dump(enc)
	print("%s: %d/%d samples inside  |  feet %s" % [label, hits_here, samples, ", ".join(stands)])
	for key in where:
		print("     %3d  %s" % [where[key], key])
	if limbs:
		_probe_limbs(enc, space, route, presenter)
	for body in bodies:
		body.queue_free()


## Ground below (+) or above (-) the feet, from a ray down from 1.2 m up.
func _gap(space: PhysicsDirectSpaceState3D, feet: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(feet + Vector3(0, 1.2, 0), feet + Vector3(0, -3.0, 0))
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return "no ground"
	if verbose:
		return "%+.2f m (%s)" % [feet.y - hit["position"].y, hit["collider"].get_meta(&"what", "?")]
	return "%+.2f m" % (feet.y - hit["position"].y)


func _beat_kind(beat: BeatDefinition, last: bool) -> String:
	if last:
		return "top"
	if beat.is_rest():
		return "rest"
	if beat.has_hazard():
		return "hazard"
	if beat.is_difficult:
		return "hard"
	return "move"


func _path_name(n: Node, stop: Node) -> String:
	var parts := []
	var c := n
	while c != null and c != stop:
		parts.push_front(String(c.name))
		c = c.get_parent()
	# Skip the Generated/Scenery holder so the prop's own name comes first.
	if parts.size() > 1 and parts[0] in ["Generated", "Scenery"]:
		parts.pop_front()
	return "/".join(parts)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _dump(enc: Node) -> void:
	var path: Path3D = enc.get("presenter").path
	var pts := []
	for i in path.curve.point_count:
		pts.append("%d:(%.2f,%.2f,%.2f)" % [i, path.curve.get_point_position(i).x, path.curve.get_point_position(i).y, path.curve.get_point_position(i).z])
	print("   path ", " ".join(pts), " ends ", enc.get("presenter").beat_end_points)
	for n in enc.get_node("Terrain/Generated").get_children():
		if String(n.name).begins_with("ledge") or String(n.name).begins_with("loose"):
			print("   ", n.name, " at ", n.position)


## Poses the climber through each beat's moves (as ClimbPresenter plays a
## clean climb) and checks hand, knee and foot spheres against the rock.
func _probe_limbs(enc: Node, space: PhysicsDirectSpaceState3D, route: RouteDefinition, presenter: ClimbPresenter) -> void:
	var animator: ClimberAnimator = presenter.animator
	presenter.reset_to_start()
	var parts := {}
	for n in ["forearm_l", "forearm_r", "shin_l", "shin_r"]:
		parts[n] = animator.find_child(n, true, false) as Node3D
	var where := {}
	var hits := 0
	var samples := 0
	var gaps: Array = []
	for beat in route.beat_count():
		var b: BeatDefinition = route.beats[beat]
		if b.is_rest():
			continue
		var from := presenter.offset_for_beat_end(beat - 1)
		var to := presenter.offset_for_beat_end(beat)
		var walk := presenter._walk_start(beat, from, to)
		if walk >= 0.0:
			to = walk
		var lead := presenter._next_lead(beat, from, to)
		var moves := presenter.moves_for(from, to)
		var state := ClimberAnimator.State.CLIMB
		var steps := 12 * moves
		for k in steps + 1:
			var t := float(k) / steps
			presenter._drive_moves(t, from, to, moves, lead, state)
			animator.snap_next_pose()
			animator._process(0.0)
			samples += 1
			var probes := [
				# Hands touch the rock: only a glove pushed into it counts.
				["hand", parts["forearm_l"].global_transform * Vector3(0.03, -0.34, 0.0), 0.03],
				["hand", parts["forearm_r"].global_transform * Vector3(-0.03, -0.34, 0.0), 0.03],
				["knee", parts["shin_l"].global_transform * Vector3(0, 0.0, 0.04), 0.06],
				["knee", parts["shin_r"].global_transform * Vector3(0, 0.0, 0.04), 0.06],
				["foot", parts["shin_l"].global_transform * Vector3(0, -0.39, 0.0), 0.05],
				["foot", parts["shin_r"].global_transform * Vector3(0, -0.39, 0.0), 0.05],
			]
			for hi in [0, 1]:
				var hand: Vector3 = probes[hi][1]
				var rq := PhysicsRayQueryParameters3D.create(hand + Vector3(0, 0, 0.3), hand + Vector3(0, 0, -2.0))
				var rh := space.intersect_ray(rq)
				if not rh.is_empty():
					gaps.append(hand.z - rh["position"].z)
			for pr in probes:
				var q := PhysicsShapeQueryParameters3D.new()
				var sphere := SphereShape3D.new()
				sphere.radius = pr[2]
				q.shape = sphere
				q.transform = Transform3D(Basis(), pr[1])
				var res := space.intersect_shape(q, 1)
				if res.is_empty():
					continue
				hits += 1
				var what: String = str(res[0]["collider"].get_meta(&"what", "?"))
				var key := "%s %s in %s" % [_beat_kind(b, beat == route.beat_count() - 1), pr[0], what.get_slice("/", 0)]
				where[key] = int(where.get(key, 0)) + 1
				if verbose:
					var probe_z: float = animator.wall_probe.call(pr[1].x, pr[1].y) if animator.wall_probe.is_valid() else NAN
					var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(pr[1] + Vector3(0, 0, 2.0), pr[1] + Vector3(0, 0, -2.0)))
					var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(pr[1] + Vector3(0, 1.0, 0), pr[1] + Vector3(0, -1.0, 0)))
					print("   pose beat %d t=%.2f %s inside %s at %s  probe z %.2f  ray z %s  ground y %s  root %s  feet %s" % [beat, t, pr[0], what, pr[1], probe_z, str(ray["position"].z) if not ray.is_empty() else "-", str(down["position"].y) if not down.is_empty() else "-", presenter.follow.global_position, animator.holds.foot])
				break
		presenter._last_lead = lead if moves % 2 == 1 else -lead
		animator.set_state(ClimberAnimator.State.HANG)
	total_limb_hits += hits
	total_limb_samples += samples
	gaps.sort()
	var med: float = gaps[gaps.size() / 2] if not gaps.is_empty() else NAN
	var lo: float = gaps[gaps.size() / 10] if not gaps.is_empty() else NAN
	var hi_gap: float = gaps[gaps.size() * 9 / 10] if not gaps.is_empty() else NAN
	all_gaps.append_array(gaps)
	print("   posed: %d/%d samples with a limb in rock; hand to rock gap median %.2f m (10%% %.2f, 90%% %.2f)" % [hits, samples, med, lo, hi_gap])
	for key in where:
		print("     %3d  %s" % [where[key], key])
	presenter.reset_to_start()
