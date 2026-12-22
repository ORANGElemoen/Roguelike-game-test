class_name ProceduralTextures
extends RefCounted
## Textures made in code at start-up (effects pass, 22 Dec 2026), so the
## rock, bark, moss, snow, leaves and weather need no painted image files.
## Each is built once and cached for the session.
##
## - rock_noise(): one tiling RGBA texture shared by the rock, ground and
##   bark shaders. R: distance to the nearest cell edge (cracks and furrows),
##   G: broad fractal noise (warping and colour drift), B: fine grain,
##   A: blotches (where moss and snow settle).
## - soft_dot(), streak(), mist_puff(): sprites for SoftParticle.
## - leaf_cluster(), fern(), vine(): alpha-masked foliage cards for FoliageKit.

const ROCK_SIZE := 512

static var _cache := {}


static func rock_noise() -> Texture2D:
	if _cache.has(&"rock"):
		return _cache[&"rock"]
	var cells := FastNoiseLite.new()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.cellular_jitter = 1.0
	cells.frequency = 0.018
	cells.seed = 11
	var broad := _fbm(0.006, 5, 23)
	var grain := _fbm(0.06, 3, 37)
	var blotch := _fbm(0.012, 4, 51)
	blotch.domain_warp_enabled = true
	blotch.domain_warp_amplitude = 40.0
	var r := cells.get_seamless_image(ROCK_SIZE, ROCK_SIZE, false, false, 0.1, true).get_data()
	var g := broad.get_seamless_image(ROCK_SIZE, ROCK_SIZE, false, false, 0.1, true).get_data()
	var b := grain.get_seamless_image(ROCK_SIZE, ROCK_SIZE, false, false, 0.1, true).get_data()
	var a := blotch.get_seamless_image(ROCK_SIZE, ROCK_SIZE, false, false, 0.1, true).get_data()
	# get_seamless_image gives one byte per pixel (FORMAT_L8): interleave.
	var n := ROCK_SIZE * ROCK_SIZE
	var rgba := PackedByteArray()
	rgba.resize(n * 4)
	for i in n:
		var j := i * 4
		rgba[j] = r[i]
		rgba[j + 1] = g[i]
		rgba[j + 2] = b[i]
		rgba[j + 3] = a[i]
	var img := Image.create_from_data(ROCK_SIZE, ROCK_SIZE, false, Image.FORMAT_RGBA8, rgba)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[&"rock"] = tex
	return tex


static func _fbm(freq: float, octaves: int, seed_value: int) -> FastNoiseLite:
	var f := FastNoiseLite.new()
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.fractal_type = FastNoiseLite.FRACTAL_FBM
	f.fractal_octaves = octaves
	f.frequency = freq
	f.seed = seed_value
	return f


## A round sprite that fades softly to its edge (snowflakes, dust).
static func soft_dot() -> Texture2D:
	return _cached(&"dot", func() -> Image:
		return _radial(64, func(d: float) -> float: return pow(clampf(1.0 - d, 0.0, 1.0), 1.6)))


## A large, uneven puff for mist and ground haze.
static func mist_puff() -> Texture2D:
	return _cached(&"mist", func() -> Image:
		var size := 128
		var noise := _fbm(0.03, 4, 77)
		var img := Image.create(size, size, true, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				var d := Vector2(x - size * 0.5 + 0.5, y - size * 0.5 + 0.5).length() / (size * 0.5)
				var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = pow(a, 1.5) * clampf(0.35 + n * 0.9, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		img.generate_mipmaps()
		return img)


## A thin horizontal streak, bright in the middle, for gusts of wind.
static func streak() -> Texture2D:
	return _cached(&"streak", func() -> Image:
		var w := 128
		var h := 16
		var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var u := absf(x - w * 0.5 + 0.5) / (w * 0.5)
				var v := absf(y - h * 0.5 + 0.5) / (h * 0.5)
				var a := pow(clampf(1.0 - u, 0.0, 1.0), 1.3) * pow(clampf(1.0 - v, 0.0, 1.0), 2.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		img.generate_mipmaps()
		return img)


static func _radial(size: int, falloff: Callable) -> Image:
	var img := Image.create(size, size, true, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size * 0.5 + 0.5, y - size * 0.5 + 0.5).length() / (size * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, falloff.call(d)))
	img.generate_mipmaps()
	return img


static func _cached(key: StringName, make: Callable) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var img: Image = make.call()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## A cluster of broad leaves on a 256 px card, cut out by alpha (for the
## crowns of FoliageKit's fractal trees). [param hue] shifts the greens.
static func leaf_cluster(key: StringName, base: Color, seed_value: int) -> Texture2D:
	return _cached(StringName("leaves_%s" % key), func() -> Image:
		var size := 256
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(base.r, base.g, base.b, 0.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for i in 46:
			var ang := rng.randf_range(0, TAU)
			var rad := sqrt(rng.randf()) * size * 0.36
			var c := Vector2(size * 0.5, size * 0.5) + Vector2(cos(ang), sin(ang)) * rad
			var col := base.lightened(rng.randf_range(-0.12, 0.22)) if rng.randf() < 0.7 else base.darkened(rng.randf_range(0.0, 0.3))
			_leaf(img, c, rng.randf_range(0, TAU), rng.randf_range(15.0, 26.0), rng.randf_range(7.0, 11.0), col)
		img.generate_mipmaps()
		return img)


## One fern frond: a curved stem with pairs of leaflets that shrink toward
## the tip. Tip at the top of the card (UV.y = 0), root at the bottom.
static func fern(key: StringName, base: Color) -> Texture2D:
	return _cached(StringName("fern_%s" % key), func() -> Image:
		var w := 128
		var h := 256
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(base.r, base.g, base.b, 0.0))
		var stem := base.darkened(0.25)
		for i in 30:
			var t := i / 29.0  # 0 root .. 1 tip
			var y := h - 8.0 - t * (h - 20.0)
			var x := w * 0.5 + sin(t * 2.2) * 10.0 * t
			_disc(img, Vector2(x, y), 2.2 * (1.0 - t * 0.6), stem)
			if i % 2 == 0 and t > 0.06:
				var len := lerpf(46.0, 9.0, t)
				for side in [-1.0, 1.0]:
					var ang: float = -PI * 0.5 + side * lerpf(1.25, 0.9, t)
					var tip := Vector2(x, y) + Vector2(cos(ang), sin(ang)) * len
					var col := base.lightened(0.08 * sin(i * 1.7))
					_leaf(img, (Vector2(x, y) + tip) * 0.5, ang, len * 0.55, lerpf(6.5, 3.0, t), col)
		img.generate_mipmaps()
		return img)


## A hanging vine strip: a wandering stem with small leaves either side.
static func vine(key: StringName, base: Color) -> Texture2D:
	return _cached(StringName("vine_%s" % key), func() -> Image:
		var w := 64
		var h := 256
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(base.r, base.g, base.b, 0.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var stem := base.darkened(0.35)
		for y in range(0, h, 2):
			var x := w * 0.5 + sin(y * 0.045) * 9.0 + sin(y * 0.13) * 3.0
			_disc(img, Vector2(x, y), 1.6, stem)
			if y % 14 == 0:
				var side := 1.0 if (y / 14) % 2 == 0 else -1.0
				var ang := side * rng.randf_range(0.3, 1.0)
				var c := Vector2(x + side * 8.0, y + 3.0)
				_leaf(img, c, ang, rng.randf_range(8.0, 12.0), rng.randf_range(5.0, 7.0), base.lightened(rng.randf_range(-0.1, 0.2)))
		img.generate_mipmaps()
		return img)


## Paints a pointed leaf (a lens shape) with a lighter midrib.
static func _leaf(img: Image, c: Vector2, ang: float, half_len: float, half_w: float, col: Color) -> void:
	var dir := Vector2(cos(ang), sin(ang))
	var nrm := Vector2(-dir.y, dir.x)
	var r := int(ceil(half_len)) + 1
	var w := img.get_width()
	var h := img.get_height()
	for y in range(maxi(0, int(c.y) - r), mini(h, int(c.y) + r + 1)):
		for x in range(maxi(0, int(c.x) - r), mini(w, int(c.x) + r + 1)):
			var p := Vector2(x, y) - c
			var u := p.dot(dir) / half_len
			var v := p.dot(nrm) / half_w
			if absf(u) > 1.0:
				continue
			var edge := 1.0 - u * u
			if absf(v) > edge:
				continue
			var shade := 1.0 - 0.25 * absf(v) / maxf(edge, 0.01) + (0.12 if absf(v) < 0.08 else 0.0)
			img.set_pixel(x, y, Color(col.r * shade, col.g * shade, col.b * shade, 1.0))


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in range(maxi(0, int(c.y - r)), mini(h, int(c.y + r) + 1)):
		for x in range(maxi(0, int(c.x - r)), mini(w, int(c.x + r) + 1)):
			if Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, 1.0))
