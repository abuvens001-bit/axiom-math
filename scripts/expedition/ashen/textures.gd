extends RefCounted
# Ground and stone textures with mipmaps. A plain name is an Ashen Lands texture
# cut from the art sheet; "swamp/moss" names another biome's generated one.

const PATH := "res://assets/textures/%s.png"
static var _cache := {}
static var _materials := {}

static func get_texture(name: String) -> Texture2D:
	if not _cache.has(name):
		var image := (load(PATH % (name if name.contains("/") else "ashen/" + name)) as Texture2D).get_image()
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

# The same, for crystals that light themselves.
static func glowing(name: String, tint: Color, tile: float, energy: float) -> StandardMaterial3D:
	var key := "glow %s %s %.2f" % [name, tint.to_html(), energy]
	if not _materials.has(key):
		var m := material(name, tint, tile).duplicate() as StandardMaterial3D
		m.emission_enabled = true
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission = Color.WHITE
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = energy
		m.roughness = 0.35
		_materials[key] = m
	return _materials[key]
