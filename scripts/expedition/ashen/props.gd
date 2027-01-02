extends RefCounted
# Scenery, architecture and warriors of the Ashen Lands, all built in code.

const MODELS = preload("res://scripts/expedition/models.gd")
const ASH_STONE := Color(0.25, 0.21, 0.2)
const DARK := Color(0.1, 0.08, 0.08)
const BONE := Color(0.72, 0.66, 0.55)
const OBSIDIAN := Color(0.12, 0.07, 0.17)

static var _cache := {}
static var _halo: GradientTexture2D

# A lumpy, flat-shaded stone.
static func rock(variant: int) -> Mesh:
	var key := "rock%d" % variant
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + variant
		var points: Array[Vector3] = []
		for ring in [[-0.25, 1.0], [0.35, 0.85], [0.85, 0.45]]:
			for i in range(6):
				var angle: float = i * TAU / 6.0 + float(ring[0])
				var reach: float = float(ring[1]) * rng.randf_range(0.7, 1.3)
				points.append(Vector3(cos(angle) * reach, float(ring[0]) + rng.randf_range(-0.15, 0.15), sin(angle) * reach))
		points.append(Vector3(0, 1.15, 0))
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ring in range(2):
			for i in range(6):
				var a := ring * 6 + i
				var b := ring * 6 + (i + 1) % 6
				for index in [a, b, a + 6, b, b + 6, a + 6]:
					tool.add_vertex(points[index])
		for i in range(6):
			for index in [12 + i, 12 + (i + 1) % 6, 18]:
				tool.add_vertex(points[index])
		tool.generate_normals()
		_cache[key] = tool.commit()
	return _cache[key]

static func _limb(tool: SurfaceTool, from: Vector3, to: Vector3, wide: float, thin: float) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized()
	var other := along.cross(side)
	for i in range(5):
		var a := side.rotated(along, i * TAU / 5.0)
		var b := side.rotated(along, (i + 1) * TAU / 5.0)
		for point in [from + a * wide, to + a * thin, from + b * wide, from + b * wide, to + a * thin, to + b * thin]:
			tool.add_vertex(point)

# A burnt tree with crooked branches.
static func tree(variant: int) -> Mesh:
	var key := "tree%d" % variant
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 90 + variant
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bend := Vector3(rng.randf_range(-0.3, 0.3), 1.6, rng.randf_range(-0.3, 0.3))
		var top := bend + Vector3(rng.randf_range(-0.5, 0.5), 1.7, rng.randf_range(-0.5, 0.5))
		_limb(tool, Vector3.ZERO, bend, 0.32, 0.2)
		_limb(tool, bend, top, 0.2, 0.06)
		for i in range(4):
			var from: Vector3 = Vector3.ZERO.lerp(bend, 0.6) if i == 0 else bend.lerp(top, rng.randf_range(0.0, 0.7))
			var reach := Vector3(rng.randf_range(-1.3, 1.3), rng.randf_range(0.5, 1.3), rng.randf_range(-1.3, 1.3))
			_limb(tool, from, from + reach * 0.6, 0.11, 0.07)
			_limb(tool, from + reach * 0.6, from + reach + Vector3(0, 0.4, 0), 0.07, 0.01)
		tool.generate_normals()
		_cache[key] = tool.commit()
	return _cache[key]

# A cluster of hexagonal basalt columns.
static func basalt() -> Mesh:
	if not _cache.has("basalt"):
		var tool := SurfaceTool.new()
		var column := MODELS.cylinder(0.5, 0.55, 1.0, 6)
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var spots := [[0.0, 0.0, 3.4], [0.9, 0.2, 2.3], [-0.5, 0.8, 1.7], [-0.8, -0.5, 2.7], [0.4, -0.85, 1.1]]
		for spot in spots:
			var at := Transform3D(Basis().scaled(Vector3(1, spot[2], 1)), Vector3(spot[0], float(spot[2]) / 2.0, spot[1]))
			tool.append_from(column, 0, at)
		_cache["basalt"] = tool.commit()
	return _cache["basalt"]

# Joins the still parts under `root` into one mesh per material, so a phone
# draws a whole building in a few calls. Subtrees in `keep` stay separate.
static func merge(root: Node3D, keep: Array = []) -> void:
	var groups := {} # material -> [vertices, normals, indices]
	_collect(root, Transform3D.IDENTITY, keep, groups)
	for material in groups:
		var data: Array = groups[material]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = data[0]
		arrays[Mesh.ARRAY_NORMAL] = data[1]
		arrays[Mesh.ARRAY_INDEX] = data[2]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		root.add_child(node)

static func _collect(node: Node3D, at: Transform3D, keep: Array, groups: Dictionary) -> void:
	for child in node.get_children():
		if child in keep or not child is Node3D or child is CPUParticles3D or child is MultiMeshInstance3D or child is Light3D:
			continue
		var place: Transform3D = at * (child as Node3D).transform
		_collect(child, place, keep, groups)
		if not child is MeshInstance3D or child.mesh is QuadMesh or child.material_override == null:
			continue
		var material: Material = child.material_override
		# Ground meshes have their own shader; see-through parts keep their order.
		if not material is StandardMaterial3D or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if not groups.has(material):
			groups[material] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		var data: Array = groups[material]
		var source: Array = (child.mesh as Mesh).surface_get_arrays(0)
		var vertices: PackedVector3Array = data[0]
		var normals: PackedVector3Array = data[1]
		var indices: PackedInt32Array = data[2]
		var base := vertices.size()
		var turn := place.basis.inverse().transposed()
		for vertex in source[Mesh.ARRAY_VERTEX]:
			vertices.append(place * vertex)
		for normal in source[Mesh.ARRAY_NORMAL]:
			normals.append((turn * normal).normalized())
		var own: Variant = source[Mesh.ARRAY_INDEX]
		if own == null or own.is_empty():
			for i in range(source[Mesh.ARRAY_VERTEX].size()):
				indices.append(base + i)
		else:
			for i in own:
				indices.append(base + i)
		data[0] = vertices
		data[1] = normals
		data[2] = indices
		node.remove_child(child)
		# A glowing halo may hang on the part; it moves up with it.
		for orphan in child.get_children():
			child.remove_child(orphan)
			node.add_child(orphan)
			orphan.transform = (child as Node3D).transform * orphan.transform
		child.free()

# A soft-edged cloud of smoke that always faces the camera.
static func soft_puff(size: float, colour: Color) -> QuadMesh:
	var holder := Node3D.new()
	var glow := halo(holder, Vector3.ZERO, size, colour)
	var quad := glow.mesh as QuadMesh
	var material := glow.material_override as StandardMaterial3D
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.particles_anim_h_frames = 1
	quad.material = material
	holder.free()
	return quad

static func halo(parent: Node3D, at: Vector3, size: float, colour: Color) -> MeshInstance3D:
	if _halo == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 0.75))
		gradient.set_color(1, Color(1, 1, 1, 0.0))
		_halo = GradientTexture2D.new()
		_halo.gradient = gradient
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(0.5, 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = _halo
	material.albedo_color = colour
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func fire(parent: Node3D, at: Vector3, size: float) -> CPUParticles3D:
	var flames := CPUParticles3D.new()
	flames.position = at
	flames.amount = 28
	flames.lifetime = 0.9
	flames.mesh = MODELS.box(Vector3.ONE * 0.22 * size)
	flames.material_override = MODELS.material(Color(1.0, 0.55, 0.08, 0.85))
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.35 * size
	flames.direction = Vector3.UP
	flames.spread = 14.0
	flames.gravity = Vector3(0, 1.5, 0)
	flames.initial_velocity_min = 0.8 * size
	flames.initial_velocity_max = 2.0 * size
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	flames.scale_amount_curve = fade
	parent.add_child(flames)
	halo(parent, at + Vector3(0, 0.5 * size, 0), 3.5 * size, Color(1.0, 0.45, 0.1, 0.7))
	return flames

static func _brazier(parent: Node3D, at: Vector3) -> void:
	MODELS.part(parent, MODELS.cylinder(0.18, 0.28, 1.2), at + Vector3(0, 0.6, 0), DARK)
	MODELS.part(parent, MODELS.cylinder(0.55, 0.25, 0.35, 8), at + Vector3(0, 1.35, 0), DARK)

# Returns the flames that are lit once the altar has been won.
static func altar(parent: Node3D) -> Node3D:
	for i in range(3):
		MODELS.part(parent, MODELS.cylinder(5.0 - i * 1.1, 5.3 - i * 1.1, 0.35, 8), Vector3(0, 0.15 + i * 0.35, 0), ASH_STONE.darkened(0.1 * i))
	for i in range(4):
		var at := Vector3(cos(i * TAU / 4.0 + 0.8) * 4.2, 0, sin(i * TAU / 4.0 + 0.8) * 4.2)
		MODELS.part(parent, MODELS.box(Vector3(0.8, 4.5, 0.8)), at + Vector3(0, 2.25, 0), ASH_STONE)
		MODELS.part(parent, MODELS.cylinder(0.0, 0.55, 1.0, 4), at + Vector3(0, 5.0, 0), DARK)
		MODELS.part(parent, MODELS.box(Vector3(0.12, 1.6, 0.84)), at + Vector3(0, 2.6, 0), MODELS.EMBER, 0.9)
	MODELS.part(parent, MODELS.cylinder(1.2, 0.8, 0.8, 6), Vector3(0, 1.6, 0), OBSIDIAN)
	var flames := Node3D.new()
	parent.add_child(flames)
	fire(flames, Vector3(0, 2.4, 0), 1.8)
	MODELS.part(flames, MODELS.cylinder(0.12, 0.35, 16.0, 6), Vector3(0, 10, 0), Color(1.0, 0.5, 0.1, 0.35))
	return flames

static func lore_stone(parent: Node3D) -> void:
	MODELS.part(parent, MODELS.box(Vector3(2.2, 0.3, 1.4)), Vector3(0, 0.15, 0), ASH_STONE)
	MODELS.part(parent, MODELS.box(Vector3(1.4, 2.8, 0.45)), Vector3(0, 1.7, 0), DARK, 0.0, Vector3(0, 0, 0.05))
	for i in range(4):
		MODELS.part(parent, MODELS.box(Vector3(0.9 - 0.12 * (i % 2), 0.09, 0.05)), Vector3(0, 2.5 - i * 0.4, 0.26), Color(0.3, 0.8, 1.0), 2.0)
	halo(parent, Vector3(0, 2.0, 0.5), 3.0, Color(0.25, 0.65, 1.0, 0.45))

static func chest(parent: Node3D) -> Node3D:
	MODELS.part(parent, MODELS.box(Vector3(1.4, 0.75, 0.9)), Vector3(0, 0.38, 0), Color(0.33, 0.19, 0.09))
	for x in [-0.55, 0.0, 0.55]:
		MODELS.part(parent, MODELS.box(Vector3(0.12, 0.8, 0.95)), Vector3(x, 0.4, 0), Color(0.85, 0.65, 0.2), 0.25)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.75, 0.45)
	parent.add_child(lid)
	MODELS.part(lid, MODELS.box(Vector3(1.45, 0.32, 0.95)), Vector3(0, 0.16, -0.45), Color(0.4, 0.23, 0.11))
	halo(lid, Vector3(0, 0.4, -0.45), 2.4, Color(1.0, 0.8, 0.3, 0.4))
	return lid

static func obsidian(parent: Node3D) -> Node3D:
	var crystals := Node3D.new()
	parent.add_child(crystals)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(7):
		var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		var tall := rng.randf_range(1.2, 3.2)
		MODELS.part(crystals, MODELS.cylinder(0.0, 0.4, tall, 5), Vector3(lean.x * 2.0, tall * 0.45, lean.z * 2.0), OBSIDIAN, 0.5, Vector3(lean.z, 0, -lean.x))
	halo(crystals, Vector3(0, 1.4, 0), 4.5, Color(0.55, 0.2, 1.0, 0.35))
	MODELS.part(parent, rock(1), Vector3(0, 0, 0), DARK).scale = Vector3(1.6, 0.5, 1.6)
	return crystals

# A burnt-out house of the people who lived here.
static func house(parent: Node3D, at: Vector3, turn: float) -> void:
	var home := Node3D.new()
	home.position = at
	home.rotation.y = turn
	parent.add_child(home)
	MODELS.part(home, MODELS.box(Vector3(6, 0.3, 5)), Vector3(0, 0.1, 0), DARK)
	MODELS.part(home, MODELS.box(Vector3(6, 3.2, 0.5)), Vector3(0, 1.6, -2.4), ASH_STONE)
	MODELS.part(home, MODELS.box(Vector3(0.5, 2.4, 5)), Vector3(-2.9, 1.2, 0), ASH_STONE)
	MODELS.part(home, MODELS.box(Vector3(0.5, 1.2, 2.6)), Vector3(2.9, 0.6, -1.0), ASH_STONE)
	MODELS.part(home, MODELS.box(Vector3(1.1, 1.0, 0.1)), Vector3(-1.2, 1.8, -2.12), Color(1.0, 0.4, 0.06), 1.4)
	for i in range(3):
		MODELS.part(home, MODELS.box(Vector3(0.22, 0.22, 5.6)), Vector3(-2.0 + i * 1.9, 3.1 - i * 0.55, -0.2), Color(0.07, 0.04, 0.03), 0.0, Vector3(0.16, 0.06 * i, 0))
	MODELS.part(home, MODELS.box(Vector3(0.9, 3.9, 0.9)), Vector3(2.4, 1.95, -2.2), ASH_STONE.darkened(0.2))

static func watchtower(parent: Node3D) -> void:
	MODELS.part(parent, MODELS.cylinder(2.4, 3.0, 11.0, 8), Vector3(0, 5.5, 0), ASH_STONE)
	MODELS.part(parent, MODELS.cylinder(3.0, 2.5, 1.2, 8), Vector3(0, 11.4, 0), ASH_STONE.darkened(0.15))
	for i in range(7):
		var at := Vector3(cos(i * TAU / 8.0) * 2.7, 12.4, sin(i * TAU / 8.0) * 2.7)
		MODELS.part(parent, MODELS.box(Vector3(0.7, 0.9 if i % 3 else 1.7, 0.7)), at, ASH_STONE)
	for y in [3.5, 7.5]:
		MODELS.part(parent, MODELS.box(Vector3(0.5, 1.1, 0.15)), Vector3(0, y, 2.85 - y * 0.05), Color(1.0, 0.45, 0.07), 1.6)
	fire(parent, Vector3(0, 12.6, 0), 1.2)

static func war_camp(parent: Node3D) -> void:
	for i in range(3):
		var at := Vector3(cos(i * 2.2 + 0.4) * 9.0, 0, sin(i * 2.2 + 0.4) * 9.0)
		MODELS.part(parent, MODELS.cylinder(0.0, 2.0, 2.8, 5), at + Vector3(0, 1.4, 0), Color(0.28, 0.07, 0.05))
		MODELS.part(parent, MODELS.box(Vector3(0.12, 4.2, 0.12)), at + Vector3(2.3, 2.1, 0), DARK)
		MODELS.part(parent, MODELS.box(Vector3(1.3, 1.5, 0.05)), at + Vector3(3.0, 3.4, 0), Color(0.55, 0.1, 0.05))
	for i in range(2):
		var at := Vector3(-5.5 + i * 11.0, 0, 6.0)
		_brazier(parent, at)
		fire(parent, at + Vector3(0, 1.6, 0), 0.7)
	for i in range(14):
		var at := Vector3(cos(i * TAU / 14.0) * 13.0, 0, sin(i * TAU / 14.0) * 13.0)
		if i % 7 != 0:
			MODELS.part(parent, MODELS.cylinder(0.0, 0.25, 2.0, 5), at + Vector3(0, 0.8, 0), DARK, 0.0, Vector3(0.25, 0, 0))

static func bones(parent: Node3D, at: Vector3, turn: float) -> void:
	var pile := Node3D.new()
	pile.position = at
	pile.rotation.y = turn
	parent.add_child(pile)
	for i in range(5):
		var size := 1.0 - absf(i - 2) * 0.18
		for side in [-1.0, 1.0]:
			MODELS.part(pile, MODELS.box(Vector3(0.16, 1.7 * size, 0.16)), Vector3(side * 0.75 * size, 0.55 * size, i * 0.75), BONE, 0.0, Vector3(0, 0, side * 0.55))
	MODELS.part(pile, MODELS.ball(0.55), Vector3(0, 0.4, -1.2), BONE)
	MODELS.part(pile, MODELS.cylinder(0.0, 0.16, 1.3, 5), Vector3(0.55, 0.9, -1.4), BONE, 0.0, Vector3(0.5, 0, -0.6))

# Servants of the Ash Lord: swordsmen and bowmen in black armour.
static func warrior(archer: bool) -> Node3D:
	var body := Node3D.new()
	var cloth := Color(0.4, 0.08, 0.05) if archer else DARK
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "leg%d" % int(side)
		leg.position = Vector3(side * 0.18, 0.85, 0)
		body.add_child(leg)
		MODELS.part(leg, MODELS.box(Vector3(0.22, 0.85, 0.26)), Vector3(0, -0.42, 0), DARK)
		MODELS.part(body, MODELS.ball(0.19), Vector3(side * 0.43, 1.52, 0), ASH_STONE)
	MODELS.part(body, MODELS.box(Vector3(0.66, 0.75, 0.36)), Vector3(0, 1.25, 0), cloth)
	MODELS.part(body, MODELS.box(Vector3(0.2, 0.2, 0.04)), Vector3(0, 1.35, -0.2), MODELS.EMBER, 2.0)
	MODELS.part(body, MODELS.ball(0.24), Vector3(0, 1.86, 0), ASH_STONE)
	MODELS.part(body, MODELS.box(Vector3(0.26, 0.06, 0.05)), Vector3(0, 1.87, -0.23), MODELS.EMBER, 2.5)
	var arm := Node3D.new()
	arm.name = "arm"
	arm.position = Vector3(0.46, 1.45, 0)
	body.add_child(arm)
	MODELS.part(arm, MODELS.box(Vector3(0.18, 0.7, 0.2)), Vector3(0, -0.3, 0), cloth)
	if archer:
		for side in [-1.0, 1.0]:
			MODELS.part(arm, MODELS.box(Vector3(0.06, 0.75, 0.06)), Vector3(0, -0.6 + side * 0.33, -0.22), BONE, 0.0, Vector3(side * 0.45, 0, 0))
	else:
		MODELS.part(arm, MODELS.box(Vector3(0.08, 0.1, 1.3)), Vector3(0, -0.65, -0.6), Color(0.9, 0.4, 0.1), 0.8)
		MODELS.part(body, MODELS.cylinder(0.45, 0.45, 0.1, 6), Vector3(-0.52, 1.15, -0.1), ASH_STONE, 0.0, Vector3(PI / 2.0, 0, 0))
	return body
