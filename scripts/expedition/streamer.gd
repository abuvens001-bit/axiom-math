extends Node3D
# Keeps only the chunks around the hero in memory. Positions are relative to
# `origin`, which follows the hero so coordinates stay small 50 km out.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const MODELS = preload("res://scripts/expedition/models.gd")
const CHUNK := 96.0
const NEAR := 1 # rings of detailed chunks
const FAR := 4 # rings in total
const NEAR_CELLS := 32
const FAR_CELLS := 12

var gen
var origin := Vector2i.ZERO # global metres of the local zero point
var chunks := {} # Vector2i -> {node, detailed, obstacles, lava, shelters}
var pending: Array = []
var centre := Vector2i(2147483647, 0)
var ground: StandardMaterial3D

func _init() -> void:
	ground = StandardMaterial3D.new()
	ground.vertex_color_use_as_albedo = true
	ground.roughness = 1.0

static func chunk_of(global: Vector2) -> Vector2i:
	return Vector2i(floori(global.x / CHUNK), floori(global.y / CHUNK))

func update(global: Vector2, budget: int = 1) -> void:
	var now := chunk_of(global)
	if now != centre:
		centre = now
		pending = []
		var wanted := {}
		for dz in range(-FAR, FAR + 1):
			for dx in range(-FAR, FAR + 1):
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
	var cells := NEAR_CELLS if detailed else FAR_CELLS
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
	var indices := PackedInt32Array()
	for j in range(cells + 1):
		for i in range(cells + 1):
			var at := (j + 1) * row + i + 1
			var h := heights[at]
			vertices.append(Vector3(i * step, h, j * step))
			normals.append(Vector3(heights[at - 1] - heights[at + 1], 2.0 * step, heights[at - row] - heights[at + row]).normalized())
			colours.append(gen.colour(x0 + i * step, z0 + j * step, h))
	for j in range(cells):
		for i in range(cells):
			var a := j * (cells + 1) + i
			var b := a + cells + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	_skirt(vertices, normals, colours, indices, cells)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var land := MeshInstance3D.new()
	land.mesh = mesh
	land.material_override = ground
	node.add_child(land)
	var entry := {"node": node, "detailed": detailed, "obstacles": [], "lava": [], "shelters": []}
	chunks[key] = entry
	if detailed:
		_scenery(key, entry)

# A short curtain under every edge hides cracks between detail levels.
func _skirt(vertices: PackedVector3Array, normals: PackedVector3Array, colours: PackedColorArray, indices: PackedInt32Array, cells: int) -> void:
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
	var spots := {"rock": [], "tree": []}
	for i in range(46):
		var local := Vector2(rng.randf() * CHUNK, rng.randf() * CHUNK)
		var global := Vector2(x0, z0) + local
		var kind := "rock" if i < 20 else "tree"
		var size := rng.randf_range(0.6, 1.7)
		if global.distance_to(gen.arena_centre()) < gen.ARENA_RADIUS + 8.0 or global.distance_to(gen.camp_centre()) < 18.0:
			continue
		var at := Vector3(local.x, gen.height(global.x, global.y), local.y)
		spots[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at))
		entry["obstacles"].append({"at": global, "radius": (0.7 if kind == "rock" else 0.3) * size})
	var leaf := MODELS.CHAR if ashen else (REGIONS.LIST[region]["high"] as Color if region >= 0 else Color(0.2, 0.42, 0.18))
	_scatter(node, MODELS.cylinder(0.25, 0.9, 1.0, 5), spots["rock"], MODELS.STONE, Vector3(0, 0.4, 0))
	_scatter(node, MODELS.cylinder(0.0 if not ashen else 0.06, 0.28 if ashen else 0.8, 3.0, 5), spots["tree"], leaf, Vector3(0, 1.5, 0))
	if not ashen:
		return
	for i in range(rng.randi_range(2, 5)):
		var local := Vector2(rng.randf_range(8, CHUNK - 8), rng.randf_range(8, CHUNK - 8))
		var global := Vector2(x0, z0) + local
		var radius := rng.randf_range(2.0, 4.5)
		if global.distance_to(gen.arena_centre()) < gen.ARENA_RADIUS + 10.0 or global.distance_to(gen.camp_centre()) < 22.0:
			continue
		var at := Vector3(local.x, gen.height(global.x, global.y) + 0.12, local.y)
		MODELS.part(node, MODELS.cylinder(radius, radius + 0.5, 0.25, 12), at, MODELS.EMBER, 1.5)
		entry["lava"].append({"at": global, "radius": radius})
	# One ruined hall in about every third chunk; it shelters from ash storms.
	if rng.randf() < 0.34:
		var local := Vector2(rng.randf_range(20, CHUNK - 20), rng.randf_range(20, CHUNK - 20))
		var global := Vector2(x0, z0) + local
		if global.distance_to(gen.arena_centre()) > gen.ARENA_RADIUS + 25.0:
			ruin(node, entry, global, local, rng)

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
	entry["shelters"].append({"at": global, "radius": 7.0})

func _scatter(parent: Node3D, mesh: Mesh, transforms: Array, colour: Color, lift: Vector3) -> void:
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
	node.material_override = MODELS.material(colour)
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
