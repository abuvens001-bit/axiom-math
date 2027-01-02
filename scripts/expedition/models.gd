extends RefCounted
# Meshes built in code: scenery, creatures and the Ash Lord.

static var _materials := {}
const TEXTURES = preload("res://scripts/expedition/ashen/textures.gd")

static func material(colour: Color, glow: float = 0.0) -> StandardMaterial3D:
	# Dull greys are stone: they take the old stone texture from the art sheet.
	if glow <= 0.0 and colour.a >= 1.0 and colour.s < 0.3 and colour.v >= 0.14 and colour.v <= 0.45:
		var light := snappedf(0.55 + colour.v * 2.0, 0.1)
		return TEXTURES.material("old_stone", Color(light, light * 0.94, light * 0.9), 0.32)
	var key := "%s %.1f" % [colour.to_html(), glow]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.roughness = 0.9
		if colour.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = colour
			m.emission_energy_multiplier = glow
		_materials[key] = m
	return _materials[key]

static func part(parent: Node3D, mesh: Mesh, at: Vector3, colour: Color, glow: float = 0.0, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation = turn
	node.material_override = material(colour, glow)
	parent.add_child(node)
	return node

static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

static func cylinder(top: float, bottom: float, tall: float, sides: int = 7) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = tall
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh

static func ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh

const STONE := Color(0.2, 0.18, 0.18)
const CHAR := Color(0.09, 0.07, 0.06)
const EMBER := Color(1.0, 0.36, 0.05)

static func column(parent: Node3D, at: Vector3, tall: float) -> void:
	part(parent, box(Vector3(1.8, 0.5, 1.8)), at + Vector3(0, 0.25, 0), STONE)
	part(parent, cylinder(0.55, 0.65, tall), at + Vector3(0, 0.5 + tall / 2.0, 0), Color(0.34, 0.29, 0.26))
	part(parent, box(Vector3(1.5, 0.4, 1.5)), at + Vector3(0, 0.7 + tall, 0), STONE)

static func creature(kind: String) -> Node3D:
	var body := Node3D.new()
	body.name = kind
	if kind == "hound":
		part(body, box(Vector3(0.6, 0.6, 1.4)), Vector3(0, 0.7, 0), CHAR)
		part(body, box(Vector3(0.45, 0.45, 0.5)), Vector3(0, 1.0, -0.85), CHAR)
		part(body, box(Vector3(0.12, 0.1, 0.05)), Vector3(-0.12, 1.08, -1.12), EMBER, 2.0)
		part(body, box(Vector3(0.12, 0.1, 0.05)), Vector3(0.12, 1.08, -1.12), EMBER, 2.0)
		part(body, box(Vector3(0.2, 0.12, 1.2)), Vector3(0, 1.04, 0), EMBER, 1.2)
		for leg in [Vector3(-0.25, 0.25, -0.5), Vector3(0.25, 0.25, -0.5), Vector3(-0.25, 0.25, 0.5), Vector3(0.25, 0.25, 0.5)]:
			part(body, box(Vector3(0.18, 0.5, 0.18)), leg, STONE)
	elif kind == "brute":
		part(body, box(Vector3(1.4, 1.3, 0.9)), Vector3(0, 1.6, 0), STONE)
		part(body, ball(0.42), Vector3(0, 2.55, 0), CHAR)
		part(body, box(Vector3(0.5, 0.5, 0.1)), Vector3(0, 1.7, -0.46), EMBER, 1.6)
		for side in [-1.0, 1.0]:
			part(body, box(Vector3(0.45, 1.4, 0.45)), Vector3(side * 1.0, 1.4, 0), CHAR)
			part(body, box(Vector3(0.5, 1.0, 0.5)), Vector3(side * 0.4, 0.5, 0), CHAR)
	else: # wisp
		part(body, ball(0.35), Vector3(0, 1.8, 0), EMBER, 2.5)
		for i in range(3):
			part(body, box(Vector3(0.14, 0.14, 0.14)), Vector3(cos(i * TAU / 3.0) * 0.6, 1.8, sin(i * TAU / 3.0) * 0.6), Color(1.0, 0.7, 0.2), 2.0)
	return body

static func ash_lord() -> Node3D:
	var body := Node3D.new()
	body.name = "AshLord"
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "leg%d" % int(side)
		leg.position = Vector3(side * 0.8, 2.3, 0)
		body.add_child(leg)
		part(leg, cylinder(0.5, 0.42, 1.3), Vector3(0, -0.6, 0), STONE)
		part(leg, cylinder(0.4, 0.62, 1.1), Vector3(0, -1.75, 0), CHAR)
		part(leg, ball(0.36), Vector3(0, -1.15, -0.2), STONE)
		part(leg, box(Vector3(0.08, 0.7, 0.05)), Vector3(0, -1.7, -0.62), EMBER, 2.0)
		part(body, ball(0.95), Vector3(side * 1.8, 4.55, 0), STONE)
		for i in range(3):
			part(body, cylinder(0.0, 0.18, 1.0 - i * 0.2, 5), Vector3(side * (1.75 + i * 0.35), 5.4 - i * 0.18, 0), CHAR, 0.0, Vector3(0, 0, -side * (0.25 + i * 0.25)))
		part(body, cylinder(0.0, 0.24, 1.7, 5), Vector3(side * 0.62, 6.35, 0), CHAR, 0.0, Vector3(0, 0, -side * 0.65))
		part(body, cylinder(0.0, 0.14, 0.9, 5), Vector3(side * 1.25, 7.1, 0), CHAR, 0.0, Vector3(0, 0, -side * 0.15))
		part(body, box(Vector3(0.24, 0.12, 0.1)), Vector3(side * 0.23, 5.55, -0.66), Color(1.0, 0.85, 0.3), 3.5)
	part(body, cylinder(1.0, 0.75, 1.1), Vector3(0, 2.7, 0), STONE)
	part(body, cylinder(1.6, 1.0, 2.2), Vector3(0, 4.1, 0), CHAR)
	part(body, ball(0.68), Vector3(0, 5.45, 0), STONE)
	# The burning heart and the cracks running from it.
	part(body, ball(0.45), Vector3(0, 4.25, -1.15), EMBER, 3.0)
	for i in range(6):
		var angle := i * TAU / 6.0 + 0.3
		part(body, box(Vector3(0.08, 0.9, 0.06)), Vector3(sin(angle) * 0.75, 4.25 + cos(angle) * 0.7, -1.3), EMBER, 2.2, Vector3(0.12, 0, -angle))
	for i in range(5):
		part(body, cylinder(0.0, 0.16, 0.8, 5), Vector3((i - 2) * 0.28, 6.25 - absf(i - 2) * 0.1, 0.1), Color(1.0, 0.55, 0.1), 2.5)
	# A torn cloak.
	for i in range(5):
		part(body, box(Vector3(0.55, 3.6 - (i % 2) * 0.7, 0.1)), Vector3((i - 2) * 0.6, 3.2 + (i % 2) * 0.35, 1.15), Color(0.32, 0.05, 0.03), 0.15, Vector3(-0.16, 0, 0))
	var left := Node3D.new()
	left.position = Vector3(-2.05, 4.3, 0)
	body.add_child(left)
	part(left, cylinder(0.34, 0.5, 2.3), Vector3(0, -1.1, 0), CHAR)
	part(left, ball(0.55), Vector3(0, -2.35, 0), STONE)
	var arm := Node3D.new()
	arm.name = "arm"
	arm.position = Vector3(2.05, 4.3, 0)
	body.add_child(arm)
	part(arm, cylinder(0.34, 0.5, 2.3), Vector3(0, -1.1, 0), CHAR)
	part(arm, ball(0.55), Vector3(0, -2.35, 0), STONE)
	# The greatsword.
	part(arm, cylinder(0.14, 0.14, 1.4), Vector3(0, -2.35, -0.5), STONE, 0.0, Vector3(PI / 2.0, 0, 0))
	part(arm, box(Vector3(1.4, 0.25, 0.22)), Vector3(0, -2.35, -1.25), CHAR)
	part(arm, box(Vector3(0.16, 0.65, 3.8)), Vector3(0, -2.35, -3.2), Color(1.0, 0.42, 0.05), 1.8)
	part(arm, box(Vector3(0.22, 0.2, 3.9)), Vector3(0, -2.35, -3.2), CHAR)
	return body
