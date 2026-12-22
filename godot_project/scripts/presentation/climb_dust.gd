class_name ClimbDust
extends Node3D
## A few small puffs, used sparingly: chalk when a hand grabs a hold, dust when something hits
## the rock or the ground. A pool of one-shot particle emitters, scaled by the Graphics
## setting's particle level. Presentation only.

const POOL := 4
var _emitters: Array[CPUParticles3D] = []
var _next := 0


func _init() -> void:
	name = "ClimbDust"
	for i in POOL:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.9
		p.lifetime = 0.7
		p.local_coords = false
		p.direction = Vector3(0, 0.3, 0.6)
		p.spread = 140.0
		p.gravity = Vector3(0, -0.5, 0)
		p.damping_min = 1.5
		p.damping_max = 3.0
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = ProceduralTextures.soft_dot()
		m.no_depth_test = false
		q.material = m
		p.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.75))
		g.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = g
		add_child(p)
		_emitters.append(p)


## A puff at [param pos]: [param count] soft specks of [param color], [param size] metres across
## and flying out at about [param speed] m/s.
func puff(pos: Vector3, count: int, color: Color, size: float = 0.08, speed: float = 0.5) -> void:
	var scale_k: float = float(GraphicsQuality.knob("particles"))
	var n := int(round(count * scale_k))
	if n <= 0:
		return
	var p := _emitters[_next]
	_next = (_next + 1) % POOL
	p.emitting = false
	p.global_position = pos
	p.amount = n
	p.color = color
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.7 / 0.12
	p.scale_amount_max = size * 1.3 / 0.12
	p.restart()
	p.emitting = true
