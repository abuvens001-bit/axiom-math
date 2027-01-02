extends Node3D
# Keeps only the chunks around the hero in memory. Positions are relative to
# `origin`, which follows the hero so coordinates stay small 50 km out.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const MODELS = preload("res://scripts/expedition/models.gd")
const PROPS = preload("res://scripts/expedition/ashen/props.gd")
const GROUND = preload("res://scripts/expedition/ashen/ground.gdshader")
const TEXTURES = preload("res://scripts/expedition/ashen/textures.gd")
const BIOME_GROUND = preload("res://scripts/expedition/biome_ground.gdshader")
const BIOMES = preload("res://scripts/expedition/biomes.gd")
const CHUNK := 96.0
const NEAR := 1 # rings of detailed chunks
const FAR := 4 # rings in total
const NEAR_CELLS := 32
const FAR_CELLS := 12

var gen
var origin := Vector2i.ZERO # global metres of the local zero point
var chunks := {} # Vector2i -> {node, detailed, obstacles, lava, shelters}
var pending: Array = []
var solid: Array = [] # obstacles of built places, which never unload
var centre := Vector2i(2147483647, 0)
var far := FAR
var near_cells := NEAR_CELLS
var ground: ShaderMaterial # the Ashen Lands and everything without its own
var grounds := {} # region index -> ground material of that biome

func _init() -> void:
	ground = ShaderMaterial.new()
	ground.shader = GROUND
	ground.set_shader_parameter("grain", grain())
	for layer in [["ash_tex", "ash_dirt"], ["ruined_tex", "ruined_ground"], ["land_tex", "boss_land"], ["molten_tex", "molten_rock"], ["lava_tex", "lava"]]:
		ground.set_shader_parameter(layer[0], TEXTURES.get_texture(layer[1]))
	for index in range(REGIONS.LIST.size()):
		var id: String = REGIONS.LIST[index]["id"]
		if not BIOMES.GROUND.has(id):
			continue
		var look: Dictionary = BIOMES.GROUND[id]
		var material := ShaderMaterial.new()
		material.shader = BIOME_GROUND
		material.set_shader_parameter("grain", ground.get_shader_parameter("grain"))
		for layer in ["ground_tex", "second_tex", "feature_tex"]:
			material.set_shader_parameter(layer, TEXTURES.get_texture(look[layer]))
		for value in ["pool_from", "glow", "pool_roughness"]:
			material.set_shader_parameter(value, look[value])
		grounds[index] = material

static func grain() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	return texture

static func chunk_of(global: Vector2) -> Vector2i:
	return Vector2i(floori(global.x / CHUNK), floori(global.y / CHUNK))

# Full detail, or a lighter world for phones: fewer ground layers, coarser
# near ground and a shorter view (the fog hides the difference).
func set_quality(full: bool) -> void:
	ground.set_shader_parameter("rich", full)
	near_cells = NEAR_CELLS if full else 24
	var wanted := FAR if full else FAR - 1
	if wanted != far:
		far = wanted
		centre = Vector2i(2147483647, 0) # look again at which chunks are needed

func update(global: Vector2, budget: int = 1) -> void:
	var now := chunk_of(global)
	if now != centre:
		centre = now
		pending = []
		var wanted := {}
		for dz in range(-far, far + 1):
			for dx in range(-far, far + 1):
				var key := now + Vector2i(dx, dz)
				var detailed := maxi(absi(dx), absi(dz)) <= NEAR
				wanted[key] = detailed
				if not chunks.has(key) or chunks[key]["detailed"] != detailed:
					pending.append(key)
		for key in chunks.keys():
			if not wanted.has(key):
				_drop(key)
		pending.sort_custom(func(a, b): return (a - now).length_squared() < (b - now).length_squared())
	while budget > 0 and not pending.is_empty():
		var key: Vector2i = pending.pop_front()
		if chunks.has(key):
			_drop(key)
		_build(key, maxi(absi(key.x - centre.x), absi(key.y - centre.y)) <= NEAR)
		budget -= 1

func shift(by: Vector2i) -> void:
	origin += by
	# The ground pattern stays put while the scene moves under it.
	for material in [ground] + grounds.values():
		material.set_shader_parameter("world_shift", Vector2(origin))
	for entry in chunks.values():
		entry["node"].position -= Vector3(by.x, 0, by.y)

func _drop(key: Vector2i) -> void:
	var node: Node3D = chunks[key]["node"]
	remove_child(node)
	node.queue_free()
	chunks.erase(key)

func _build(key: Vector2i, detailed: bool) -> void:
	var x0 := key.x * CHUNK
	var z0 := key.y * CHUNK
	var node := Node3D.new()
	node.position = Vector3(x0 - origin.x, 0, z0 - origin.y)
	add_child(node)
	var cells := near_cells if detailed else FAR_CELLS
	var step := CHUNK / cells
	var row := cells + 3 # one sample beyond each side, for normals
	var heights := PackedFloat32Array()
	heights.resize(row * row)
	for j in range(row):
		for i in range(row):
			heights[j * row + i] = gen.height(x0 + (i - 1) * step, z0 + (j - 1) * step)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var biome := REGIONS.index_at(x0 + CHUNK / 2, z0 + CHUNK / 2)
	var own := biome if grounds.has(biome) else 0
	for j in range(cells + 1):
		for i in range(cells + 1):
			var at := (j + 1) * row + i + 1
			var h := heights[at]
			# Just under the village's own ground, which is drawn over it.
			var sunk := 0.25 if gen.in_village(x0 + i * step, z0 + j * step, 0.1) else 0.0
			vertices.append(Vector3(i * step, h - sunk, j * step))
			normals.append(Vector3(heights[at - 1] - heights[at + 1], 2.0 * step, heights[at - row] - heights[at + row]).normalized())
			var shade: Color = gen.colour(x0 + i * step, z0 + j * step, h)
			shade.a = 1.0 - float(gen.lava(x0 + i * step, z0 + j * step))
			colours.append(shade)
			uvs.append(Vector2(gen.region_weight(x0 + i * step, z0 + j * step, own), 0))
	for j in range(cells):
		for i in range(cells):
			# The village draws its own square; leave that hole in ours.
			if gen.in_village(x0 + i * step, z0 + j * step, -0.5) and gen.in_village(x0 + (i + 1) * step, z0 + (j + 1) * step, -0.5):
				continue
			var a := j * (cells + 1) + i
			var b := a + cells + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	_skirt(vertices, normals, colours, uvs, indices, cells)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var land := MeshInstance3D.new()
	land.mesh = mesh
	land.material_override = grounds.get(own, ground)
	node.add_child(land)
	var entry := {"node": node, "detailed": detailed, "obstacles": [], "shelters": []}
	chunks[key] = entry
	if detailed:
		_scenery(key, entry)
		PROPS.merge(node, [land])

# A short curtain under every edge hides cracks between detail levels.
func _skirt(vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array, cells: int) -> void:
	var edges := [
		range(cells + 1).map(func(i): return i),
		range(cells + 1).map(func(i): return cells * (cells + 1) + cells - i),
		range(cells + 1).map(func(j): return (cells - j) * (cells + 1)),
		range(cells + 1).map(func(j): return j * (cells + 1) + cells),
	]
	for edge in edges:
		var base := vertices.size()
		for index in edge:
			vertices.append(vertices[index] - Vector3(0, 6, 0))
			normals.append(normals[index])
			colours.append(colours[index])
			uvs.append(uvs[index])
		for i in range(cells):
			indices.append_array([edge[i], base + i, edge[i + 1], edge[i + 1], base + i, base + i + 1])

func _scenery(key: Vector2i, entry: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, gen.world_seed))
	var x0 := key.x * CHUNK
	var z0 := key.y * CHUNK
	var node: Node3D = entry["node"]
	var region := REGIONS.index_at(x0 + CHUNK / 2, z0 + CHUNK / 2)
	var ashen := region == 0
	if grounds.has(region):
		BIOMES.scenery(self, key, entry, str(REGIONS.LIST[region]["id"]), rng)
		return
	var spots := {}
	for i in range(70):
		var local := Vector2(rng.randf() * CHUNK, rng.randf() * CHUNK)
		var global := Vector2(x0, z0) + local
		var size := rng.randf_range(0.6, 1.7)
		var kind := "rock" if i < 24 else ("tree" if i < 36 else ("basalt" if i < 40 else ("peak" if i < 42 else "pebble")))
		if not ashen and (kind == "basalt" or i >= 36):
			continue
		if not _free(global, 4.0):
			continue
		if kind == "pebble":
			size *= 0.3
		var key_name := "%s%d" % [kind, i % 3]
		if not spots.has(key_name):
			spots[key_name] = []
		var at := Vector3(local.x, gen.height(global.x, global.y), local.y)
		spots[key_name].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at))
		if kind != "pebble":
			entry["obstacles"].append({"at": global, "radius": {"rock": 0.8, "tree": 0.45, "basalt": 1.4, "peak": 2.2}[kind] * size})
	var leaf := REGIONS.LIST[region]["high"] as Color if region >= 0 else Color(0.2, 0.42, 0.18)
	var bark := TEXTURES.material("dead_wood", Color(0.8, 0.72, 0.7), 0.6)
	var boulder := TEXTURES.material("rocks", Color(1.15, 1.05, 1.05), 0.35)
	for key_name in spots:
		var variant := int(key_name.right(1))
		if key_name.begins_with("tree"):
			if ashen:
				_scatter(node, PROPS.tree(variant), spots[key_name], PROPS.DARK, Vector3.ZERO, bark)
			else:
				_scatter(node, MODELS.cylinder(0.0, 0.8, 3.0, 6), spots[key_name], leaf, Vector3(0, 1.5, 0))
		elif key_name.begins_with("basalt"):
			_scatter(node, PROPS.basalt(), spots[key_name], PROPS.ASH_STONE, Vector3(0, -0.2, 0), boulder)
		elif key_name.begins_with("peak"):
			_scatter(node, PROPS.peak(variant), spots[key_name], PROPS.ASH_STONE, Vector3(0, -0.4, 0), boulder)
		else:
			_scatter(node, PROPS.rock(variant), spots[key_name], PROPS.ASH_STONE if ashen else MODELS.STONE, Vector3.ZERO, boulder if ashen else null)
	if not ashen:
		return
	var remains := Vector2(rng.randf_range(10, CHUNK - 10), rng.randf_range(10, CHUNK - 10))
	if rng.randf() < 0.3 and _free(Vector2(x0, z0) + remains, 8.0):
		PROPS.bones(node, Vector3(remains.x, gen.height(x0 + remains.x, z0 + remains.y), remains.y), rng.randf() * TAU)
	# One ruined hall in about every third chunk; it shelters from ash storms.
	if rng.randf() < 0.34:
		var local := Vector2(rng.randf_range(20, CHUNK - 20), rng.randf_range(20, CHUNK - 20))
		var global := Vector2(x0, z0) + local
		if _free(global, 22.0):
			ruin(node, entry, global, local, rng)

# Room for scenery: off the lava and away from every built place.
func _free(global: Vector2, room: float) -> bool:
	if gen.in_village(global.x, global.y, room):
		return false
	if gen.lava(global.x, global.y) > 0.1:
		return false
	return gen.flats.all(func(flat): return global.distance_to(flat["centre"]) > float(flat["radius"]) + room)

func ruin(node: Node3D, entry: Dictionary, global: Vector2, local: Vector2, rng: RandomNumberGenerator) -> void:
	var floor_y: float = gen.height(global.x, global.y)
	MODELS.part(node, MODELS.box(Vector3(13, 1.6, 10)), Vector3(local.x, floor_y - 0.7, local.y), Color(0.3, 0.26, 0.24))
	for i in range(8):
		var offset := Vector2(-5.5 + (i % 4) * 3.66, -4.0 if i < 4 else 4.0)
		var tall := rng.randf_range(1.5, 5.0)
		MODELS.column(node, Vector3(local.x + offset.x, floor_y, local.y + offset.y), tall)
		entry["obstacles"].append({"at": global + offset, "radius": 0.9})
	MODELS.part(node, MODELS.box(Vector3(12, 3.0, 0.8)), Vector3(local.x, floor_y + 1.5, local.y - 5.4), MODELS.STONE)
	for i in range(5):
		entry["obstacles"].append({"at": global + Vector2(-4.8 + i * 2.4, -5.4), "radius": 1.2})
	# A broken arch in front of the hall and one fallen column.
	for side in [-2.2, 2.2]:
		MODELS.part(node, MODELS.box(Vector3(1.0, 4.6, 1.0)), Vector3(local.x + side, floor_y + 2.3, local.y + 6.0), MODELS.STONE)
		entry["obstacles"].append({"at": global + Vector2(side, 6.0), "radius": 0.8})
	MODELS.part(node, MODELS.box(Vector3(5.4, 0.8, 1.2)), Vector3(local.x, floor_y + 4.9, local.y + 6.0), Color(0.3, 0.25, 0.23), 0.0, Vector3(0, 0, 0.07))
	MODELS.part(node, MODELS.cylinder(0.55, 0.6, 5.0), Vector3(local.x + 8.0, floor_y + 0.5, local.y + 1.0), Color(0.34, 0.29, 0.26), 0.0, Vector3(PI / 2.0, 0.4, 0))
	entry["shelters"].append({"at": global, "radius": 7.0})

func _scatter(parent: Node3D, mesh: Mesh, transforms: Array, colour: Color, lift: Vector3, skin: Material = null) -> void:
	if transforms.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = transforms.size()
	for i in range(transforms.size()):
		var t: Transform3D = transforms[i]
		many.set_instance_transform(i, t.translated_local(lift))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = skin if skin != null else MODELS.material(colour)
	parent.add_child(node)

# Entries of one list ("obstacles", "lava", "shelters") close to a position.
func around(global: Vector2, list: String) -> Array:
	var found: Array = []
	var key := chunk_of(global)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var entry: Variant = chunks.get(key + Vector2i(dx, dz))
			if entry != null:
				found.append_array(entry[list])
	if list == "obstacles":
		found.append_array(solid)
	return found

func inside(global: Vector2, list: String) -> bool:
	return around(global, list).any(func(e): return global.distance_to(e["at"]) < float(e["radius"]))

# Pushes a position out of anything solid.
func resolve(global: Vector2, radius: float) -> Vector2:
	for entry in around(global, "obstacles"):
		var away: Vector2 = global - entry["at"]
		var reach: float = float(entry["radius"]) + radius
		if away.length_squared() < reach * reach:
			global = entry["at"] + (away.normalized() if away.length_squared() > 0.0001 else Vector2.RIGHT) * reach
	return global
