class_name FallingDebris
extends Node3D
## Rocks and ice that actually fall on hazard beats (Loose Rock, Rockfall, Falling Ice). Each
## piece is real free fall: gravity, tumbling, bounces off the wall, ledges and the ground, a
## puff of dust on each hard knock, then it settles and fades. Whether it hits the climber is
## decided by the simulation (the beat's hazard result); this only shows it. Presentation only.

signal knock(speed: float, at: Vector3)
## A piece passed the climber while aimed at him (the hazard hit).
signal struck(at: Vector3)

const ROCK := "res://assets/environments/loose_rock.glb"
const ICE := "res://assets/environments/scenery/ice_icicles_small.glb"
const GRAVITY := 9.81

## Beats whose hazard is something falling: name keyword -> piece kind and count.
const KINDS := {"loose rock": ["rock", 1], "rockfall": ["rock", 4], "falling ice": ["ice", 4], "cornice": ["rock", 2]}

var speed_source: Node
var act: ActDefinition
var dust: ClimbDust
var _bits: Array = []
var _rng := RandomNumberGenerator.new()


static func kind_for(hazard_name: String) -> Array:
	var h := hazard_name.to_lower()
	for key in KINDS:
		if key in h:
			return KINDS[key]
	return []


## Drops [param count] pieces from above [param above]. [param aimed] pieces come down on the
## climber at [param target]; the rest fall to the side of the line.
func launch(kind: String, count: int, above: Vector3, target: Vector3, aimed: bool, seed_value: int) -> void:
	_rng.seed = seed_value
	var scene: PackedScene = load(ICE if kind == "ice" else ROCK)
	if scene == null:
		return
	for i in count:
		var node: Node3D = scene.instantiate()
		var size := _rng.randf_range(0.22, 0.4) if kind == "rock" else _rng.randf_range(0.5, 0.8)
		node.scale = Vector3.ONE * size
		if act != null and kind == "rock" and not act.rock_color.is_equal_approx(RouteStage.KIT_ROCK):
			RouteStage.recolour_node(node, act)
		var side := 1.0 if (i % 2 == 0) else -1.0
		var dx := _rng.randf_range(-0.1, 0.1) if (aimed and i == 0) else side * _rng.randf_range(0.55, 1.0)
		var pos := Vector3(target.x + dx, above.y + _rng.randf_range(0.0, 1.2), target.z + 0.25)
		add_child(node)
		node.global_position = pos
		_bits.append({"node": node, "vel": Vector3(_rng.randf_range(-0.2, 0.2), 0.0, 0.3),
			"spin": Vector3(_rng.randf_range(-4, 4), _rng.randf_range(-3, 3), _rng.randf_range(-4, 4)),
			"delay": i * 0.16 + _rng.randf_range(0.0, 0.1), "r": size * 0.5, "bounces": 0, "rest": 0.0,
			"aimed": aimed and i == 0, "passed": false, "target_y": target.y, "size": size})


func _physics_process(delta: float) -> void:
	if _bits.is_empty():
		return
	var speed := 1.0
	if speed_source != null:
		speed = maxf(float(speed_source.get("playback_speed")), 0.1)
	var dt := delta * speed
	var space := get_world_3d().direct_space_state
	for b in _bits.duplicate():
		if b.delay > 0.0:
			b.delay -= dt
			continue
		var node: Node3D = b.node
		var vel: Vector3 = b.vel
		if b.rest > 0.0:
			b.rest += dt
			var fade: float = clampf(1.0 - (b.rest - 1.0) / 0.8, 0.0, 1.0)
			node.scale = Vector3.ONE * b.size * fade
			if b.rest > 1.8:
				node.queue_free()
				_bits.erase(b)
			continue
		var prev := node.global_position
		vel.y -= GRAVITY * dt
		var pos := prev + vel * dt
		var hit_speed := 0.0
		# The wall.
		var wz := ClimbSurface.wall_z_at(space, pos.x, pos.y)
		if not is_nan(wz) and pos.z < wz + b.r:
			pos.z = wz + b.r
			hit_speed = maxf(hit_speed, absf(vel.z) + 0.5)
			vel.z = absf(vel.z) * 0.35 + 0.25
			vel.x *= 0.8
			b.spin = (b.spin as Vector3) * 0.8
		# Ledges.
		if vel.y < 0.0:
			var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, prev.y + b.r, pos.z), Vector3(pos.x, pos.y - b.r, pos.z), ClimbSurface.LAYER_BIT)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and hit.normal.y > 0.5:
				pos.y = hit.position.y + b.r
				hit_speed = maxf(hit_speed, -vel.y)
				vel.y = -vel.y * 0.35
				vel.z += 0.5
				vel.x += _rng.randf_range(-0.4, 0.4)
				b.bounces += 1
		# The ground.
		if pos.y <= b.r:
			pos.y = b.r
			if vel.y < -1.0:
				hit_speed = maxf(hit_speed, -vel.y)
				vel.y = -vel.y * 0.3
				vel.x *= 0.6
				vel.z *= 0.6
				b.bounces += 1
			else:
				vel.y = 0.0
				vel.x *= 0.85
				vel.z *= 0.85
				if vel.length() < 0.3:
					b.rest = 0.001
		node.global_position = pos
		node.rotation += (b.spin as Vector3) * dt
		b.vel = vel
		if hit_speed > 1.5:
			knock.emit(hit_speed, pos)
			if dust != null:
				dust.puff(pos, 4, _dust_colour(), 0.09, 0.6)
		# An aimed piece reaching the climber's height.
		if b.aimed and not b.passed and pos.y <= b.target_y:
			b.passed = true
			struck.emit(pos)
		if b.bounces >= 4 and b.rest == 0.0:
			b.rest = 0.001


func _dust_colour() -> Color:
	var c := act.rock_color if act != null else Color("c98a55")
	return Color(c.r * 0.8 + 0.2, c.g * 0.8 + 0.2, c.b * 0.8 + 0.2, 0.55)
