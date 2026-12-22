class_name MountainShape
extends RefCounted
## The mountain's form, shared by the mesh and the route points so markers
## sit exactly on the surface. A wide base narrowing to a summit spire, with
## noise ridges. Angle 0 faces the map camera; route points spread across
## the front face, wider low down and closer together near the top.

const ROW_H := 1.75
## Height of Act I's first row.
const BASE_Y := 1.6
const R0 := 13.5

var peak_y: float = 40.0
var _noise := FastNoiseLite.new()


func _init(total_rows: int, seed: int) -> void:
	peak_y = BASE_Y + (total_rows - 1) * ROW_H + 4.5
	_noise.seed = seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.22
	_noise.fractal_octaves = 3


## Height of a global row (0 = Act I's first row).
func row_y(global_row: int) -> float:
	return BASE_Y + global_row * ROW_H


func base_radius(y: float) -> float:
	var t := clampf(y / peak_y, 0.0, 1.0)
	return maxf(R0 * (1.0 - 0.55 * t - 0.45 * pow(t, 6.0)), 0.0)


## Radius at an angle and height, with ridges and gullies.
func radius(theta: float, y: float) -> float:
	var b := base_radius(y)
	var n := _noise.get_noise_3d(cos(theta) * 3.0, y * 0.12, sin(theta) * 3.0)
	var ridges := 0.05 * sin(theta * 7.0 + y * 0.21) + 0.03 * sin(theta * 13.0 - y * 0.35)
	return b * (1.0 + 0.09 * n + ridges)


func point(theta: float, y: float) -> Vector3:
	var r := radius(theta, y)
	return Vector3(sin(theta) * r, y, cos(theta) * r)


## Outward direction (horizontal) at an angle.
static func outward(theta: float) -> Vector3:
	return Vector3(sin(theta), 0.0, cos(theta))


## Half the angle the route points spread over at height [param y].
func spread(y: float) -> float:
	return clampf(9.0 / maxf(base_radius(y), 0.1), 0.7, 1.12)


## Angle for a route point at 0..1 across the face.
func theta_for(x: float, y: float) -> float:
	return lerpf(-spread(y), spread(y), x)


## Where a route point sits (slightly off the surface).
func node_position(x: float, y: float) -> Vector3:
	var th := theta_for(x, y)
	return point(th, y) + outward(th) * 0.12


## Builds the flat-shaded mountain mesh, coloured by act bands.
## [param bands]: Array of [y_top, ActDefinition] from the bottom up.
func build_mesh(bands: Array) -> ArrayMesh:
	var seg := 120
	var rings := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # flat shading: a faceted, painted look
	var y0 := -1.0
	var grid: Array = []
	var cols: Array = []
	for j in rings + 1:
		var y := lerpf(y0, peak_y, float(j) / rings)
		var row: Array[Vector3] = []
		var crow: Array[Color] = []
		for i in seg:
			var th := TAU * float(i) / seg
			var p := point(th, y) if j < rings else Vector3(0, peak_y + 0.6, 0)
			row.append(p)
			crow.append(_colour(th, y, bands))
		grid.append(row)
		cols.append(crow)
	for j in rings:
		for i in seg:
			var i2 := (i + 1) % seg
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i2]
			var c: Vector3 = grid[j + 1][i2]
			var d: Vector3 = grid[j + 1][i]
			var ca: Color = cols[j][i]
			_tri(st, a, c, b, ca)
			_tri(st, a, d, c, (cols[j + 1][i] as Color).lerp(ca, 0.5))
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


## True where the act's cover (forest, ice or snow patches) shows at this
## point of the face; the same rule the mesh colours use.
func cover_at(theta: float, y: float) -> bool:
	return _noise.get_noise_3d(cos(theta) * 6.0, y * 0.4, sin(theta) * 6.0) > 0.12


func _colour(theta: float, y: float, bands: Array) -> Color:
	# Which act band, blended across the boundary.
	var idx := bands.size() - 1
	for k in bands.size():
		if y <= float(bands[k][0]):
			idx = k
			break
	var act: ActDefinition = bands[idx][1]
	var n := _noise.get_noise_3d(cos(theta) * 6.0, y * 0.4, sin(theta) * 6.0)
	var strata := 0.5 + 0.5 * sin(y * 2.3 + n * 3.0)
	var col := act.rock_dark_color.lerp(act.rock_color, clampf(0.35 + strata * 0.5 + n, 0.0, 1.0))
	if n > 0.12:
		col = act.cover_color.darkened(clampf(0.25 - n, 0.0, 0.2))  # forest, ice or snow patches
	if idx > 0:
		var below: ActDefinition = bands[idx - 1][1]
		var edge := float(bands[idx - 1][0])
		var k := clampf((y - edge) / 1.2, 0.0, 1.0)
		if k < 1.0:
			var bcol := below.rock_dark_color.lerp(below.rock_color, clampf(0.35 + strata * 0.5 + n, 0.0, 1.0))
			col = bcol.lerp(col, k)
	# Snow on the summit spire.
	if y > peak_y - 3.5:
		col = col.lerp(Color("f4f6f8"), clampf((y - (peak_y - 3.5)) / 1.5, 0.0, 1.0))
	return col
