extends RefCounted
# Looks of the swamp, crystal and dark biomes: ground, sky and scenery. They
# have no bosses or creatures yet.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const MODELS = preload("res://scripts/expedition/models.gd")
const PROPS = preload("res://scripts/expedition/ashen/props.gd")
const TEXTURES = preload("res://scripts/expedition/ashen/textures.gd")

const GROUND := {
	"swamp": {"ground_tex": "swamp/ground", "second_tex": "swamp/moss", "feature_tex": "swamp/water",
		"pool_from": 0.52, "glow": 0.25, "pool_roughness": 0.15},
	"crystal": {"ground_tex": "crystal/ground", "second_tex": "crystal/veins", "feature_tex": "crystal/crystal",
		"pool_from": 0.66, "glow": 0.9, "pool_roughness": 0.3},
	"dark": {"ground_tex": "dark/ground", "second_tex": "dark/stone", "feature_tex": "dark/rift",
		"pool_from": 0.58, "glow": 2.2, "pool_roughness": 0.9},
}
const SKY := {
	"swamp": {"horizon": Color(0.42, 0.5, 0.46), "zenith": Color(0.17, 0.22, 0.23), "fog": 0.011,
		"sun": Color(0.78, 0.88, 0.76), "ambient": Color(0.55, 0.66, 0.58), "exposure": 0.95, "smoke": 0.7,
		"motes": Color(0.65, 0.95, 0.3)},
	"crystal": {"horizon": Color(0.1, 0.32, 0.65), "zenith": Color(0.02, 0.04, 0.14), "fog": 0.006,
		"sun": Color(0.6, 0.75, 1.0), "ambient": Color(0.4, 0.55, 0.95), "exposure": 0.95, "smoke": 0.35,
		"motes": Color(0.45, 0.85, 1.0)},
	"dark": {"horizon": Color(0.38, 0.12, 0.34), "zenith": Color(0.06, 0.03, 0.11), "fog": 0.005,
		"sun": Color(0.72, 0.58, 1.0), "ambient": Color(0.58, 0.45, 0.82), "exposure": 1.05, "smoke": 0.8,
		"motes": Color(0.75, 0.35, 1.0), "castle": 1.0},
}
const RADII := {"rock": 0.8, "tree": 0.45, "cluster": 0.9, "giant": 2.4, "spire": 2.2}

static var _cache := {}

# A bunch of leaning six-sided crystals with pointed tips.
static func cluster(variant: int) -> Mesh:
	var key := "cluster%d" % variant
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + variant
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(6):
			var lean := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-0.55, 0.55), 0, rng.randf_range(-0.55, 0.55))
			var tall := 2.8 if i == 0 else rng.randf_range(0.9, 2.0)
			var wide := 0.36 if i == 0 else rng.randf_range(0.15, 0.28)
			var up := (Vector3.UP + lean).normalized()
			var side := up.cross(Vector3.RIGHT).normalized()
			var foot := lean * 0.8
			var neck := foot + up * tall * 0.75
			for face in range(6):
				var a := side.rotated(up, face * TAU / 6.0) * wide
				var b := side.rotated(up, (face + 1) * TAU / 6.0) * wide
				for point in [foot + a, neck + a, foot + b, foot + b, neck + a, neck + b, neck + a, foot + up * tall, neck + b]:
					tool.add_vertex(point)
		tool.generate_normals()
		_cache[key] = tool.commit()
	return _cache[key]

# A tuft of tall swamp grass.
static func reeds() -> Mesh:
	if not _cache.has("reeds"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(11):
			var foot := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			var tip := foot + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.6, 1.4), rng.randf_range(-0.3, 0.3))
			var side := Vector3(0.05, 0, 0).rotated(Vector3.UP, rng.randf() * PI)
			for point in [foot - side, tip, foot + side, foot + side, tip, foot - side]:
				tool.add_vertex(point)
		tool.generate_normals()
		_cache["reeds"] = tool.commit()
	return _cache["reeds"]

static func scenery(streamer, key: Vector2i, entry: Dictionary, id: String, rng: RandomNumberGenerator) -> void:
	var corner: Vector2 = Vector2(key) * float(streamer.CHUNK)
	var node: Node3D = entry["node"]
	var counts: Dictionary = {
		"swamp": {"rock": 10, "tree": 24, "reeds": 60},
		"crystal": {"rock": 16, "cluster": 22, "giant": 3, "spire": 3},
		"dark": {"rock": 16, "tree": 16, "cluster": 7, "spire": 5, "floating": 5},
	}[id]
	var spots := {}
	for kind in counts:
		for i in range(counts[kind]):
			var local := Vector2(rng.randf() * streamer.CHUNK, rng.randf() * streamer.CHUNK)
			var at := corner + local
			var size := rng.randf_range(0.6, 1.7)
			if kind == "giant":
				size *= 2.6
			elif kind == "tree" and id == "swamp":
				size *= 1.5
			if not streamer._free(at, 4.0):
				continue
			var y: float = streamer.gen.height(at.x, at.y)
			if kind == "floating":
				y += rng.randf_range(4.0, 9.0)
			var name := "%s %d" % [kind, i % 3]
			if not spots.has(name):
				spots[name] = []
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size)
			spots[name].append(Transform3D(basis, Vector3(local.x, y, local.y)))
			if RADII.has(kind):
				entry["obstacles"].append({"at": at, "radius": float(RADII[kind]) * size})
	var stone: Material = {"swamp": TEXTURES.material("swamp/moss", Color(0.75, 0.75, 0.68), 0.4),
		"crystal": TEXTURES.material("crystal/ground", Color(1.1, 1.1, 1.2), 0.35),
		"dark": TEXTURES.material("dark/stone", Color(0.9, 0.85, 1.0), 0.35)}[id]
	var bark := TEXTURES.material("dead_wood", Color(0.5, 0.55, 0.4) if id == "swamp" else Color(0.3, 0.22, 0.4), 0.6)
	var shine := TEXTURES.glowing("crystal/crystal", Color.WHITE if id == "crystal" else Color(0.75, 0.35, 1.0), 0.45, 0.75)
	for name in spots:
		var kind: String = name.get_slice(" ", 0)
		var variant := int(name.get_slice(" ", 1))
		var lift := Vector3.ZERO
		var mesh: Mesh
		var skin := stone
		if kind == "tree":
			mesh = PROPS.tree(variant)
			skin = bark
		elif kind == "reeds":
			mesh = reeds()
			skin = TEXTURES.material("swamp/moss", Color(0.9, 1.0, 0.7), 0.9)
		elif kind == "cluster" or kind == "giant":
			mesh = cluster(variant)
			skin = shine
		elif kind == "spire":
			mesh = PROPS.peak(variant)
			lift = Vector3(0, -0.4, 0)
		else:
			mesh = PROPS.rock(variant)
		streamer._scatter(node, mesh, spots[name], Color.WHITE, lift, skin)
	# A broken gateway in about every third chunk of the ruined biomes.
	if id != "crystal" and rng.randf() < 0.4:
		var local := Vector2(rng.randf_range(20, streamer.CHUNK - 20), rng.randf_range(20, streamer.CHUNK - 20))
		if streamer._free(corner + local, 12.0):
			_ruin(streamer, node, entry, corner + local, local, stone, rng)

static func _ruin(streamer, node: Node3D, entry: Dictionary, at: Vector2, local: Vector2, stone: Material, rng: RandomNumberGenerator) -> void:
	var y: float = streamer.gen.height(at.x, at.y)
	var pieces: Array = []
	for side in [-3.0, 3.0]:
		var tall := rng.randf_range(4.5, 8.0)
		pieces.append([Vector3(1.6, tall, 1.6), Vector3(side, tall / 2.0 - 0.3, 0), 0.0])
		pieces.append([Vector3(2.2, 0.6, 2.2), Vector3(side, tall, 0), 0.0])
		entry["obstacles"].append({"at": at + Vector2(side, 0), "radius": 1.1})
	pieces.append([Vector3(7.6, 0.8, 1.2), Vector3(0, 4.4, 0), rng.randf_range(-0.12, 0.12)])
	for i in range(5):
		var x := 5.5 + i * 1.5
		var tall := rng.randf_range(0.6, 3.2)
		pieces.append([Vector3(1.3, tall, 0.9), Vector3(x, tall / 2.0 - 0.3, -0.4), 0.0])
		entry["obstacles"].append({"at": at + Vector2(x, -0.4), "radius": 0.8})
	for piece in pieces:
		var part := MODELS.part(node, MODELS.box(piece[0]), Vector3(local.x, y, local.y) + (piece[1] as Vector3), MODELS.STONE, 0.0, Vector3(0, 0, piece[2]))
		part.material_override = stone
