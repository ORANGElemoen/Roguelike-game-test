class_name WalkOutFilm
extends SubViewportContainer
## The short 3D film at the start of every run (Option C of the opening
## scene plan, built for v0.2 on 24 Dec 2026; documentation/RUN_OPENING.md):
## the door of the Sent-Down Inn swings open, Jeff steps out onto the
## doorstep and down, turns along the path towards base camp, and the
## camera rises behind him to today's mountain. He stops, hooks his thumbs
## under his pack straps and looks up at it; the picture fades to black and
## the tally chalks on. The short version (repeat runs) starts with the
## door open and Jeff already stepping out.
##
## A StoryScene panel of kind "film" ({"kind": "film", "full": bool,
## "mountain": Mesh}), so it skips like every story panel: Enter, Space or a
## click goes on to the tally, Esc skips the rest, holding skips it all.
## Everything on screen is worked out from [member time] alone, so a capture
## can jump to any moment with [method seek]. Presentation only.
##
## The stage, in metres, in the inn model's own space (its front faces +Z,
## the door's face at z = 2.61): the inn at the origin at full size, Jeff's
## path curving right from the door to base camp, today's mountain far off
## to the east (+X).

signal done

const INN := "res://assets/props/sent_down_inn.glb"
const CLIMBER := "res://assets/characters/climber_placeholder.glb"
const FAR_RANGE := "res://assets/environments/scenery/far_range.glb"
const PINE_A := "res://assets/environments/scenery/pine_a_cards.glb"
const PINE_B := "res://assets/environments/scenery/pine_b_cards.glb"
const BOULDER := "res://assets/environments/scenery/boulder.glb"
const SHRUB_A := "res://assets/environments/scenery/shrub_a.glb"
const SHRUB_B := "res://assets/environments/scenery/shrub_b.glb"
const TENT := "res://assets/props/camp_tent.glb"
const LANTERN := "res://assets/props/camp_lantern.glb"
const ROPE := "res://assets/props/rope_coil.glb"

## How long each version runs, in seconds, fade to black included.
const FULL_TIME := 7.0
const SHORT_TIME := 3.6
## The picture is this wide for its height: a film's letterbox.
const ASPECT := 2.2
const FADE_IN := 0.35
const FADE_OUT := 0.55

## The door, in the inn's space: its hinge (left edge, at the ground), its
## size, and how far it swings open (out, towards the camera's side).
const DOOR_HINGE := Vector3(-0.575, 0.0, 2.64)
const DOOR_SIZE := Vector3(1.15, 2.25, 0.06)
const DOOR_OPEN := -1.85
## The full film: when the door swings open, and when Jeff starts and stops
## walking (then he looks up at the mountain).
const DOOR_AT := 0.45
const DOOR_TIME := 0.6
const WALK_FROM := 0.95
const WALK_TO := 5.85
## The short film: he's already stepping out, and walks until the fade.
const SHORT_WALK_TO := 3.6
## Jeff's path: from the dark doorway onto the doorstep (0.13 m up), down,
## then curving right along the path towards base camp.
const PATH: Array[Vector3] = [Vector3(0.0, 0.13, 2.76), Vector3(0.0, 0.13, 3.02), Vector3(0.04, 0.0, 3.55),
		Vector3(0.45, 0.0, 4.35), Vector3(1.7, 0.0, 5.05), Vector3(3.2, 0.0, 5.25), Vector3(4.4, 0.0, 5.05)]
## Where the short film picks him up along the path (metres).
const SHORT_START := 0.3
## Where today's mountain stands (its foot) and how much bigger than on the map.
const MOUNTAIN_AT := Vector3(560.0, -30.0, -205.0)
const MOUNTAIN_SCALE := 8.5

## The camera: [time, position, what it looks at]. The look targets with a
## y below -50 follow Jeff instead (his chest), see _look.
const FOLLOW := -100.0
const FULL_SHOTS := [
	[0.0, Vector3(2.9, 1.55, 8.2), Vector3(0.0, 1.3, 2.6)],
	[1.4, Vector3(2.2, 1.4, 7.2), Vector3(0.0, 1.2, 2.9)],
	[2.8, Vector3(0.2, 1.6, 8.0), Vector3(0.0, FOLLOW, 0.0)],
	[4.4, Vector3(-1.0, 2.0, 8.4), Vector3(16.0, 2.6, 1.0)],
	[7.0, Vector3(-0.3, 1.85, 8.3), Vector3(40.0, 9.5, -8.0)],
]
const SHORT_SHOTS := [
	[0.0, Vector3(1.9, 1.45, 7.6), Vector3(0.0, FOLLOW, 0.0)],
	[1.5, Vector3(0.0, 1.7, 8.1), Vector3(0.0, FOLLOW, 0.0)],
	[3.6, Vector3(-0.6, 1.9, 8.3), Vector3(30.0, 5.0, -4.0)],
]

var full: bool = true
## Today's mountain (the route map's mesh); a range of far peaks without it.
var mountain: Mesh
## Seconds into the film.
var time: float = 0.0
var playing: bool = false

var _vp: SubViewport
var _stage: Node3D
var _cam: Camera3D
var _jeff: ClimberAnimator
var _jeff_model: Node3D
var _door: Node3D
var _spill: OmniLight3D
var _fade: ColorRect
var _path: Curve3D
var _built: bool = false


## Seconds the film runs: [param p_full] the whole walk, or the short one.
static func duration(p_full: bool) -> float:
	return FULL_TIME if p_full else SHORT_TIME


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	_build()
	_apply()


## Starts the film from the beginning.
func play() -> void:
	time = 0.0
	playing = true
	_apply()


## Jumps to [param t] seconds in (captures).
func seek(t: float) -> void:
	time = clampf(t, 0.0, duration(full))
	_apply()


## Stops the film and takes its stage down at once (StoryScene, before it
## frees the film), so nothing is drawn with a half-freed stage.
func stop() -> void:
	playing = false
	set_process(false)
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(_stage):
		_stage.get_parent().remove_child(_stage)
		_stage.queue_free()
	_built = false


func is_done() -> bool:
	return time >= duration(full)


func _process(delta: float) -> void:
	if not playing:
		return
	time += delta
	_apply()
	if is_done():
		playing = false
		done.emit()


# ---- The stage ------------------------------------------------------------------

func _build() -> void:
	if _built:
		return
	_built = true
	_stage = Node3D.new()
	_vp.add_child(_stage)
	# Act I's look, in the low light of early morning.
	var mood := ActMood.for_act(null).duplicate()
	mood["sun_rot"] = Vector3(-21.0, -38.0, 0.0)
	mood["sun_color"] = Color("ffd3a0")
	mood["sky_horizon"] = Color("f6d2a6")
	var env := WorldEnvironment.new()
	var e := ActMood.make_environment(mood, 0.55)
	e.fog_aerial_perspective = 0.2
	env.environment = e
	_stage.add_child(env)
	var sun := DirectionalLight3D.new()
	var fill := DirectionalLight3D.new()
	_stage.add_child(sun)
	_stage.add_child(fill)
	ActMood.light(sun, fill, mood)
	sun.directional_shadow_max_distance = 40.0

	_cam = Camera3D.new()
	_cam.fov = 44.0
	_cam.near = 0.1
	_cam.far = 900.0
	_cam.current = true
	_stage.add_child(_cam)
	PaintedLook.install(_cam, mood, 1.0, true)

	_ground()
	# The inn, its door (it opens) and the warm dark hall behind it.
	if ResourceLoader.exists(INN):
		var inn: Node3D = (load(INN) as PackedScene).instantiate()
		inn.name = "SentDownInn"
		_stage.add_child(inn)
		_soften_windows(inn)
	_doorway()
	_mountain()
	_scenery()
	# Jeff, with his animator and the dark outline he has in every climb.
	_jeff = ClimberAnimator.new()
	_jeff.name = "Jeff"
	_jeff_model = (load(CLIMBER) as PackedScene).instantiate()
	_jeff.add_child(_jeff_model)
	_stage.add_child(_jeff)
	ClimberOutline.apply(_jeff_model, 0)
	_path = _make_path()


## The meadow in front of the inn and a worn path to base camp.
func _ground() -> void:
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("6f6a3c")
	gm.roughness = 1.0
	pm.material = gm
	ground.mesh = pm
	ground.position.y = -0.01
	_stage.add_child(ground)
	# The path: flat patches of bare earth along Jeff's way and on past it.
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color("9a7a55")
	dirt.roughness = 1.0
	var curve := _make_path()
	var length := curve.get_baked_length()
	var d := 0.6
	var k := 0
	while d < length + 6.0:
		var at: Vector3 = curve.sample_baked(minf(d, length))
		if d > length:
			at += Vector3(d - length, 0, -(d - length) * 0.3)
		var patch := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55 + 0.12 * sin(k * 1.7)
		cm.bottom_radius = cm.top_radius
		cm.height = 0.02
		cm.radial_segments = 10
		cm.material = dirt
		patch.mesh = cm
		patch.position = Vector3(at.x + 0.08 * sin(k * 2.3), 0.0, at.z + 0.08 * cos(k * 1.3))
		patch.scale = Vector3(1.0, 1.0, 0.62)
		patch.rotation.y = k * 0.9
		_stage.add_child(patch)
		d += 0.55
		k += 1


func _doorway() -> void:
	# The open doorway: a warm, dark hall (covers the model's closed door).
	var hall := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(DOOR_SIZE.x - 0.02, DOOR_SIZE.y - 0.02)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color("2a160c")
	qm.material = hm
	hall.mesh = qm
	hall.position = Vector3(0.0, DOOR_SIZE.y * 0.5, DOOR_HINGE.z - 0.01)
	_stage.add_child(hall)
	# The door itself, hinged on its left edge.
	_door = Node3D.new()
	_door.name = "Door"
	_door.position = DOOR_HINGE
	_stage.add_child(_door)
	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = DOOR_SIZE
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("5a3420")
	dm.roughness = 0.9
	bm.material = dm
	panel.mesh = bm
	panel.position = Vector3(DOOR_SIZE.x * 0.5, DOOR_SIZE.y * 0.5, DOOR_SIZE.z * 0.5)
	_door.add_child(panel)
	# Planks and an iron ring, so it reads as a door when it swings.
	for i in 3:
		var band := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(DOOR_SIZE.x * 0.92, 0.08, 0.02)
		var im := StandardMaterial3D.new()
		im.albedo_color = Color("2e2420")
		b.material = im
		band.mesh = b
		band.position = Vector3(DOOR_SIZE.x * 0.5, 0.35 + i * 0.75, DOOR_SIZE.z + 0.01)
		_door.add_child(band)
	# Warm light from the hall spills out as the door opens.
	_spill = OmniLight3D.new()
	_spill.light_color = Color("ffb070")
	_spill.omni_range = 4.5
	_spill.light_energy = 0.0
	_spill.position = Vector3(0.0, 1.7, DOOR_HINGE.z + 0.35)
	_stage.add_child(_spill)


## The lit windows are made to glow at night on the map; by day, close
## up, they'd burn white. Here they glow softly.
static func _soften_windows(root: Node) -> void:
	var soft := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or not m.resource_name.contains("window_glow"):
				continue
			if not soft.has(m):
				var d := m.duplicate() as StandardMaterial3D
				d.emission_energy_multiplier = m.emission_energy_multiplier * 0.22
				d.albedo_color = m.albedo_color.darkened(0.25)
				soft[m] = d
			mi.set_surface_override_material(i, soft[m])


## Today's mountain, far off and huge, with the far ranges round the horizon.
func _mountain() -> void:
	var far_rock: Color = ActMood.for_act(null)["far_rock"]
	for k in 5:
		if not ResourceLoader.exists(FAR_RANGE):
			break
		var far: Node3D = (load(FAR_RANGE) as PackedScene).instantiate()
		far.scale = Vector3.ONE * 3.2
		far.rotation.y = k * TAU / 5.0 + 0.4
		far.position = Vector3(0, -2.0, 0)
		_stage.add_child(far)
		SceneryStage.recolour(far, null, Color.WHITE, Color.WHITE, far_rock)
	if mountain != null:
		var mi := MeshInstance3D.new()
		# Its own copy: the route map keeps drawing the original.
		mi.mesh = mountain.duplicate()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 1.0
		mi.material_override = mat
		mi.scale = Vector3.ONE * MOUNTAIN_SCALE
		mi.position = MOUNTAIN_AT
		# Its face (the side the map looks at) turned towards the inn.
		mi.rotation.y = atan2(-MOUNTAIN_AT.x, -MOUNTAIN_AT.z)
		mi.name = "TodaysMountain"
		_stage.add_child(mi)


## Pines round the inn, shrubs and boulders by the path, and base camp
## ahead: the tent, a lantern and a coil of rope.
func _scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24122026
	var spots: Array[Vector3] = [Vector3(-6.2, 0, 1.0), Vector3(-7.4, 0, 4.2), Vector3(-5.6, 0, -2.8),
			Vector3(6.4, 0, -1.6), Vector3(9.5, 0, -4.0), Vector3(-9.0, 0, -6.0), Vector3(12.0, 0, 1.0),
			Vector3(-3.5, 0, -6.5), Vector3(4.0, 0, -6.8), Vector3(15.0, 0, -6.0), Vector3(-12.5, 0, 2.0)]
	for i in spots.size():
		_place(PINE_A if i % 2 == 0 else PINE_B, spots[i], rng.randf_range(0, TAU), rng.randf_range(0.9, 1.35))
	for p in [Vector3(-1.4, 0, 3.55), Vector3(1.6, 0, 3.75), Vector3(2.6, 0, 6.2), Vector3(-2.3, 0, 5.4), Vector3(5.6, 0, 6.3)]:
		_place(SHRUB_A if p.x < 0 else SHRUB_B, p, rng.randf_range(0, TAU), rng.randf_range(0.8, 1.2))
	for p in [Vector3(4.6, 0, 3.4), Vector3(-3.2, 0, 7.4), Vector3(8.4, 0, 6.8)]:
		_place(BOULDER, p, rng.randf_range(0, TAU), rng.randf_range(0.35, 0.6))
	_place(TENT, Vector3(8.6, 0, 3.6), -0.9, 1.0)
	_place(LANTERN, Vector3(7.3, 0, 4.7), 0.0, 1.0)
	_place(ROPE, Vector3(7.6, 0, 5.3), 0.6, 1.0)
	SceneryStage.recolour(_stage, null, SceneryStage.DEFAULT_COVER, SceneryStage.DEFAULT_GROUND, ActMood.for_act(null)["far_rock"])


func _place(path: String, at: Vector3, yaw: float, s: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	_stage.add_child(n)
	return n


static func _make_path() -> Curve3D:
	var c := Curve3D.new()
	for i in PATH.size():
		# Smooth handles (a third of the way to each neighbour).
		var prev: Vector3 = PATH[maxi(i - 1, 0)]
		var nxt: Vector3 = PATH[mini(i + 1, PATH.size() - 1)]
		var h := (nxt - prev) / 6.0
		c.add_point(PATH[i], -h, h)
	c.bake_interval = 0.05
	return c


# ---- The timeline ----------------------------------------------------------------

func _apply() -> void:
	if not _built or not is_instance_valid(_stage):
		return
	var t := time
	var total := duration(full)
	# The door.
	var open := 1.0 if not full else _smooth((t - DOOR_AT) / DOOR_TIME)
	_door.rotation.y = DOOR_OPEN * open
	_spill.light_energy = 1.6 * open
	# Jeff along the path.
	var length := _path.get_baked_length()
	var d := _walked(t, length)
	var walking := _is_walking(t)
	var at: Vector3 = _path.sample_baked(d)
	var ahead: Vector3 = _path.sample_baked(minf(d + 0.25, length))
	if ahead.distance_to(at) < 0.05:
		ahead = at + (_path.sample_baked(length) - _path.sample_baked(maxf(length - 0.3, 0.0)))
	_jeff.position = at
	_jeff.rotation.y = atan2(ahead.x - at.x, ahead.z - at.z)
	# Out of sight behind the door until it has swung well open.
	_jeff.visible = open > 0.55
	if walking:
		# His head comes up at the mountain over the last second of the walk.
		_jeff.look_up = _smooth((t - (WALK_TO - 1.1)) / 1.1) * 0.6 if full else 0.0
		_jeff.drive(ClimberAnimator.State.WALK, d / ClimberAnimator.WALK_STRIDE)
	elif _jeff.state != ClimberAnimator.State.LOOK_UP:
		_jeff.set_state(ClimberAnimator.State.LOOK_UP)
	# The camera.
	var shots: Array = FULL_SHOTS if full else SHORT_SHOTS
	var cam := _sample(shots, t, 1)
	var look := _look(shots, t, at)
	_cam.position = cam
	_cam.look_at(look, Vector3.UP)
	# In from black, and out to black for the tally.
	var a := 1.0 - _smooth(t / FADE_IN)
	a = maxf(a, _smooth((t - (total - FADE_OUT)) / FADE_OUT))
	_fade.color.a = a


## Metres along the path at [param t]: easing into his stride at the door
## and out of it where he stops (the full film); the short one walks on.
func _walked(t: float, length: float) -> float:
	if full:
		var u := clampf((t - WALK_FROM) / (WALK_TO - WALK_FROM), 0.0, 1.0)
		# Speed ramps up over the first and down over the last 15 %.
		return length * _ramp(u, 0.15)
	var v := clampf(t / SHORT_WALK_TO, 0.0, 1.0)
	# He's still walking when the picture fades: he never reaches the end.
	return SHORT_START + (length * 0.9 - SHORT_START) * _ramp(v, 0.0, 0.2)


func _is_walking(t: float) -> bool:
	return t < WALK_TO if full else true


## A trapezoid speed profile's distance (0 to 1) at [param u]: speeding up
## over [param ease_in], slowing down over [param ease_out].
static func _ramp(u: float, ease_in: float, ease_out: float = -1.0) -> float:
	if ease_out < 0.0:
		ease_out = ease_in
	var top := 1.0 / (1.0 - 0.5 * ease_in - 0.5 * ease_out)
	if u < ease_in:
		return 0.5 * top * u * u / ease_in
	if u > 1.0 - ease_out:
		var r := 1.0 - u
		return 1.0 - 0.5 * top * r * r / ease_out
	return top * (u - 0.5 * ease_in)


## What the camera looks at: the shot's target, or Jeff's chest where the
## target says FOLLOW (blended smoothly between shots).
func _look(shots: Array, t: float, jeff: Vector3) -> Vector3:
	var pts: Array[Vector3] = []
	for s in shots:
		var v: Vector3 = s[2]
		pts.append(jeff + Vector3(0.0, 1.15, 0.0) if v.y < -50.0 else v)
	return _catmull(shots, pts, t)


func _sample(shots: Array, t: float, field: int) -> Vector3:
	var pts: Array[Vector3] = []
	for s in shots:
		pts.append(s[field])
	return _catmull(shots, pts, t)


## A smooth path through [param pts] at the times of [param shots].
static func _catmull(shots: Array, pts: Array[Vector3], t: float) -> Vector3:
	var n := shots.size()
	if t <= float(shots[0][0]):
		return pts[0]
	if t >= float(shots[n - 1][0]):
		return pts[n - 1]
	var i := 0
	while i < n - 2 and t > float(shots[i + 1][0]):
		i += 1
	var u := (t - float(shots[i][0])) / (float(shots[i + 1][0]) - float(shots[i][0]))
	var p0: Vector3 = pts[maxi(i - 1, 0)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(i + 2, n - 1)]
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


static func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Jeff (tests and captures).
func jeff() -> ClimberAnimator:
	return _jeff


func door_open() -> float:
	return _door.rotation.y / DOOR_OPEN if _door else 0.0
