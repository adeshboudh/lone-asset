class_name ForestTextures
extends RefCounted
## Draws the pictures of the forest test: a fir branch, bark, grass and three grounds. Used by build_forest.gd only.

static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## A fir branch pointing up: a twig with side twigs, all covered in needles.
static func branch() -> Image:
	_rng.seed = 7
	var size: Vector2i = Vector2i(1024, 1536)
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.09, 0.15, 0.07, 0.0))
	var base: Vector2 = Vector2(size.x * 0.5, size.y - 4.0)
	var tip: Vector2 = Vector2(size.x * 0.5, 110.0)
	_twig(image, base, tip, 8.0, 52.0)
	for i: int in 18:
		var t: float = 0.06 + 0.88 * i / 17.0
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var reach: float = lerpf(470.0, 70.0, pow(t, 0.85)) * _rng.randf_range(0.85, 1.0)
		var angle: float = deg_to_rad(_rng.randf_range(40.0, 52.0)) * side
		var from: Vector2 = base.lerp(tip, t)
		_twig(image, from, from + Vector2.UP.rotated(angle) * reach, 5.0, 46.0)
	image.resize(size.x / 4, size.y / 4, Image.INTERPOLATE_LANCZOS)
	return image


static func _twig(image: Image, from: Vector2, to: Vector2, width: float, needle: float) -> void:
	var length: float = from.distance_to(to)
	var direction: Vector2 = from.direction_to(to)
	var steps: int = int(length / 11.0)
	for i: int in steps:
		var t: float = float(i) / steps
		var at: Vector2 = from.lerp(to, t)
		var reach: float = needle * lerpf(1.0, 0.55, t) * _rng.randf_range(0.75, 1.1)
		var shade: float = _rng.randf_range(0.65, 1.35) * lerpf(0.8, 1.15, t)
		var color: Color = Color(0.105 * shade, 0.185 * shade, 0.085 * shade, 1.0)
		for side: float in [-1.0, 1.0]:
			var lean: float = deg_to_rad(_rng.randf_range(38.0, 62.0)) * side
			_line(image, at, at + direction.rotated(lean) * reach, 4, color)
	_line(image, from, to, int(width), Color(0.17, 0.12, 0.08))


static func _line(image: Image, from: Vector2, to: Vector2, width: int, color: Color) -> void:
	var steps: int = maxi(int(from.distance_to(to) / 1.5), 1)
	for i: int in steps + 1:
		var at: Vector2i = Vector2i(from.lerp(to, float(i) / steps)) - Vector2i.ONE * (width / 2)
		image.fill_rect(Rect2i(at, Vector2i(width, width)), color)


## A tuft of grass blades for a flat card.
static func grass() -> Image:
	_rng.seed = 11
	var image: Image = Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.24, 0.27, 0.12, 0.0))
	for i: int in 90:
		var root: Vector2 = Vector2(512.0 + _rng.randfn(0.0, 190.0), 1023.0)
		var height: float = _rng.randf_range(350.0, 930.0) * (1.0 - absf(root.x - 512.0) / 900.0)
		var bend: float = _rng.randf_range(-230.0, 230.0)
		var dry: float = _rng.randf()
		var color: Color = Color(0.17, 0.24, 0.09).lerp(Color(0.42, 0.37, 0.2), dry * dry)
		for s: int in 60:
			var t: float = s / 60.0
			var at: Vector2 = root + Vector2(bend * t * t, -height * t)
			var next: Vector2 = root + Vector2(bend * pow(t + 0.017, 2.0), -height * (t + 0.017))
			var lit: Color = color * lerpf(0.55, 1.2, t)
			lit.a = 1.0
			_line(image, at, next, maxi(int(16.0 * (1.0 - t)), 3), lit)
	image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	return image


## [albedo with height in alpha, normal with roughness in alpha] of a tiling ground. `streak` stretches it upward (bark).
static func surface(dark: Color, light: Color, frequency: float, bump: float, roughness: float, seed_value: int,
		size: int = 1024, streak: float = 1.0, speckle: Color = Color(0, 0, 0, 0)) -> Array[Image]:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = 6
	noise.fractal_gain = 0.62
	var height: Image = noise.get_seamless_image(size, int(size / streak))
	height.convert(Image.FORMAT_L8)
	height.resize(size, size, Image.INTERPOLATE_CUBIC)
	noise.seed = seed_value + 1
	noise.frequency = 0.006
	var patches: Image = noise.get_seamless_image(size, size)
	_rng.seed = seed_value
	if speckle.a > 0.0:
		# Fallen needles and twigs: short random strokes that also stand out in the height.
		for i: int in 9000:
			var at: Vector2 = Vector2(_rng.randf_range(20.0, size - 20.0), _rng.randf_range(20.0, size - 20.0))
			_line(height, at, at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(6.0, 18.0), 1,
				Color.WHITE * _rng.randf_range(0.45, 0.95))
	patches.convert(Image.FORMAT_L8)
	var normal: Image = height.duplicate()
	normal.bump_map_to_normal_map(bump)
	normal.convert(Image.FORMAT_RGBA8)
	# Bytes instead of get_pixel: a million pixels each.
	var heights: PackedByteArray = height.get_data()
	var tints: PackedByteArray = patches.get_data()
	var colors: PackedByteArray = PackedByteArray()
	colors.resize(size * size * 4)
	var normals: PackedByteArray = normal.get_data()
	var rough: int = int(roughness * 255.0)
	var ramp: PackedColorArray = PackedColorArray()
	for level: int in 256:
		var h: float = level / 255.0
		var color: Color = dark.lerp(light, clampf(h * 1.3 - 0.15, 0.0, 1.0))
		ramp.append((color.lerp(speckle, speckle.a) if speckle.a > 0.0 and h > 0.72 else color) * 255.0)
	for i: int in size * size:
		var level: int = heights[i]
		var color: Color = ramp[level] * (0.75 + tints[i] / 510.0)
		var at: int = i * 4
		colors[at] = mini(int(color.r), 255)
		colors[at + 1] = mini(int(color.g), 255)
		colors[at + 2] = mini(int(color.b), 255)
		colors[at + 3] = level
		normals[at + 3] = rough
	return [Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, colors),
		Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, normals)]


## Compressed for the graphics card, with smaller copies for distance.
static func save(image: Image, path: String) -> Texture2D:
	image.generate_mipmaps()
	image.compress(Image.COMPRESS_S3TC)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	ResourceSaver.save(texture, path, ResourceSaver.FLAG_COMPRESS)
	texture.take_over_path(path)
	return texture
