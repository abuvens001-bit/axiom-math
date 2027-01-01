extends RefCounted
# Meshes built in code: scenery, creatures and the Ash Lord.

static var _materials := {}

static func material(colour: Color, glow: float = 0.0) -> StandardMaterial3D:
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
		part(body, cylinder(0.45, 0.6, 2.2), Vector3(side * 0.8, 1.1, 0), STONE)
		part(body, ball(0.85), Vector3(side * 1.75, 4.5, 0), STONE)
		part(body, cylinder(0.3, 0.45, 2.4), Vector3(side * 2.0, 3.2, 0), CHAR, 0.0, Vector3(0, 0, side * 0.18))
		part(body, cylinder(0.0, 0.22, 1.5), Vector3(side * 0.55, 6.4, 0), CHAR, 0.0, Vector3(0, 0, -side * 0.5))
		part(body, box(Vector3(0.22, 0.14, 0.1)), Vector3(side * 0.22, 5.5, -0.62), EMBER, 3.0)
	part(body, cylinder(1.5, 0.9, 2.6), Vector3(0, 3.5, 0), CHAR)
	part(body, ball(0.65), Vector3(0, 5.4, 0), STONE)
	part(body, box(Vector3(0.7, 0.9, 0.2)), Vector3(0, 3.8, -1.25), EMBER, 2.2)
	# The greatsword.
	part(body, box(Vector3(0.18, 4.2, 0.6)), Vector3(2.5, 3.6, -0.3), EMBER, 1.4, Vector3(0.35, 0, 0))
	part(body, box(Vector3(0.3, 0.3, 1.6)), Vector3(2.5, 1.9, -0.95), STONE, 0.0, Vector3(0.35, 0, 0))
	return body
