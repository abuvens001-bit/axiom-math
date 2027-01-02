extends RefCounted
# The Ashen Lands textures, cut from the art direction sheet, with mipmaps.

const PATH := "res://assets/textures/ashen/%s.png"
static var _cache := {}
static var _materials := {}

static func get_texture(name: String) -> Texture2D:
	if not _cache.has(name):
		var image := (load(PATH % name) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.generate_mipmaps()
		_cache[name] = ImageTexture.create_from_image(image)
	return _cache[name]

# Wraps a texture around any mesh, so code-built shapes need no UV layout.
static func material(name: String, tint: Color = Color.WHITE, tile: float = 0.3) -> StandardMaterial3D:
	var key := "%s %s %.2f" % [name, tint.to_html(), tile]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = get_texture(name)
		m.albedo_color = tint
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * tile
		m.roughness = 0.95
		_materials[key] = m
	return _materials[key]
