extends RefCounted
# The seven bosses, built in code after the turnaround sheets. Every model faces
# -z. Moving parts are pivots named "leg-1", "leg1", "arm", "wing-1", "wing1".

const MODELS = preload("res://scripts/expedition/models.gd")
const PROPS = preload("res://scripts/expedition/ashen/props.gd")
const TEXTURES = preload("res://scripts/expedition/ashen/textures.gd")

static var _own := {}

static func create(id: String) -> Node3D:
	var body := Node3D.new()
	match id:
		"frost": _ice_king(body)
		"forest": _guardian(body)
		"sky": _dragon(body)
		"swamp": _swamp_lord(body)
		"crystal": _titan(body)
		"dark": _abyss_lord(body)
		_: _ash_lord(body)
	body.name = "Boss_" + id
	# One mesh per material inside every moving part keeps the draw calls low.
	var pivots: Array = []
	for pivot in ["leg-1", "leg1", "arm", "wing-1", "wing1"]:
		if body.has_node(pivot):
			pivots.append(body.get_node(pivot))
	PROPS.merge(body, pivots)
	for pivot in pivots:
		PROPS.merge(pivot)
	return body

# --- materials and shapes -------------------------------------------------------

static func _stone(tint: Color, name: String = "old_stone", tile: float = 0.55) -> Material:
	return TEXTURES.material(name, tint, tile)

static func _flat(colour: Color, metal: float = 0.0, glow: float = 0.0, two_sided: bool = false) -> StandardMaterial3D:
	var key := "%s %.1f %.1f %s" % [colour.to_html(), metal, glow, two_sided]
	if not _own.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.roughness = 0.85 - metal * 0.5
		m.metallic = metal * 0.6
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = colour
			m.emission_energy_multiplier = glow
		if two_sided:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_own[key] = m
	return _own[key]

static func _put(parent: Node3D, mesh: Mesh, at: Vector3, material: Material, turn: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation = turn
	node.scale = size
	node.material_override = material
	parent.add_child(node)
	return node

# A tapered bar from one point to another.
static func _bar(parent: Node3D, from: Vector3, to: Vector3, wide: float, thin: float, material: Material, sides: int = 6) -> void:
	var along := to - from
	var node := _put(parent, MODELS.cylinder(thin, wide, along.length(), sides), (from + to) / 2.0, material)
	var up := along.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	node.basis = Basis(side, up, side.cross(up))

# A pointed crystal.
static func _shard(parent: Node3D, foot: Vector3, tip: Vector3, wide: float, material: Material) -> void:
	var neck := foot.lerp(tip, 0.65)
	_bar(parent, foot, neck, wide * 0.7, wide, material)
	_bar(parent, neck, tip, wide, 0.0, material)

static func _pivot(body: Node3D, name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = name
	node.position = at
	body.add_child(node)
	return node

static func _eyes(parent: Node3D, at: Vector3, colour: Color, apart: float = 0.22) -> void:
	for side in [-1.0, 1.0]:
		_put(parent, MODELS.box(Vector3(0.24, 0.1, 0.1)), at + Vector3(side * apart, 0, 0), _flat(colour, 0.0, 3.5), Vector3(0, 0, side * 0.3))

# The glowing heart with cracks running from it.
static func _heart(parent: Node3D, at: Vector3, colour: Color) -> void:
	var glow := _flat(colour, 0.0, 2.6)
	_put(parent, MODELS.ball(0.3), at, glow, Vector3(0, 0, PI / 4.0), Vector3(1, 1.4, 0.6))
	for i in range(4):
		var angle := PI / 4.0 + i * PI / 2.0
		_bar(parent, at, at + Vector3(cos(angle) * 0.95, sin(angle) * 0.85, 0.16), 0.08, 0.01, glow, 4)
	for i in range(3):
		for side in [-1.0, 1.0]:
			_bar(parent, at + Vector3(0, -0.5 - i * 0.28, 0.05), at + Vector3(side * (0.5 - i * 0.1), -0.25 - i * 0.28, 0.14), 0.05, 0.02, glow, 4)

static func _cloak(parent: Node3D, material: Material, edge: Material) -> void:
	for i in range(7):
		var x := (i - 3) * 0.44
		var tall := 4.3 - (i % 2) * 0.8 - absf(i - 3) * 0.12
		var top := Vector3(x * 0.8, 5.0, 0.95)
		var foot := Vector3(x * 1.25, 5.0 - tall, 1.75)
		var along := foot - top
		_put(parent, MODELS.box(Vector3(0.5, along.length(), 0.08)), (top + foot) / 2.0, material, Vector3(atan2(-along.z, -along.y), 0, x * 0.1))
		_bar(parent, foot, foot + Vector3(x * 0.1, -0.55, 0.1), 0.22, 0.0, edge, 4)

# --- the armoured lords ----------------------------------------------------------

# Legs, torso, shoulders, arms and helm shared by the four armoured bosses.
static func _knight(body: Node3D, armour: Material, plate: Material, glow_colour: Color) -> Node3D:
	var glow := _flat(glow_colour, 0.0, 2.2)
	for side in [-1.0, 1.0]:
		var leg := _pivot(body, "leg%d" % int(side), Vector3(side * 0.72, 2.45, 0))
		_bar(leg, Vector3(0, 0.1, 0), Vector3(side * 0.08, -1.15, 0), 0.48, 0.38, armour)
		_put(leg, MODELS.ball(0.38), Vector3(side * 0.08, -1.15, -0.12), plate, Vector3.ZERO, Vector3(1, 1.2, 1))
		_bar(leg, Vector3(side * 0.08, -1.25, -0.25), Vector3(side * 0.08, -0.65, -0.5), 0.2, 0.0, plate, 4)
		_bar(leg, Vector3(side * 0.08, -1.2, 0), Vector3(side * 0.14, -2.25, 0), 0.36, 0.55, plate)
		_put(leg, MODELS.box(Vector3(0.75, 0.32, 1.0)), Vector3(side * 0.14, -2.3, -0.15), armour)
		_bar(leg, Vector3(side * 0.14, -2.33, -0.55), Vector3(side * 0.14, -2.4, -1.15), 0.28, 0.0, plate, 4)
		_bar(leg, Vector3(side * 0.1, -1.45, -0.46), Vector3(side * 0.14, -2.05, -0.52), 0.05, 0.02, glow, 4)
	# Hips, belt and the skirt of plates.
	_put(body, MODELS.cylinder(0.85, 0.95, 0.7, 8), Vector3(0, 2.75, 0), armour)
	_put(body, MODELS.cylinder(0.98, 0.98, 0.25, 8), Vector3(0, 3.1, 0), plate)
	_put(body, MODELS.box(Vector3(0.4, 0.4, 0.2)), Vector3(0, 3.1, -0.98), plate, Vector3(0, 0, PI / 4.0))
	for side in [-1.0, 1.0]:
		_put(body, MODELS.box(Vector3(0.65, 1.15, 0.18)), Vector3(side * 0.85, 2.45, -0.5), plate, Vector3(-0.12, -side * 0.6, side * 0.22))
	# Waist and broad chest.
	_put(body, MODELS.cylinder(0.95, 0.78, 0.85, 8), Vector3(0, 3.55, 0), armour)
	_put(body, MODELS.cylinder(1.5, 0.98, 1.45, 8), Vector3(0, 4.65, 0), armour, Vector3.ZERO, Vector3(1, 1, 0.75))
	for side in [-1.0, 1.0]:
		_put(body, MODELS.box(Vector3(1.05, 0.7, 0.35)), Vector3(side * 0.58, 4.95, -0.9), plate, Vector3(0.1, -side * 0.3, side * 0.18))
		for i in range(3):
			_put(body, MODELS.box(Vector3(0.5, 0.24, 0.25)), Vector3(side * 0.28, 4.15 - i * 0.28, -0.82 + i * 0.06), plate, Vector3(0, -side * 0.25, side * 0.25))
		# Layered shoulder guards with spikes.
		for i in range(3):
			_put(body, MODELS.ball(0.82 - i * 0.14), Vector3(side * (1.75 + i * 0.22), 5.35 - i * 0.38, 0), plate if i != 1 else armour, Vector3(0, 0, -side * 0.35), Vector3(1, 0.55, 1))
		for i in range(3):
			_bar(body, Vector3(side * (1.55 + i * 0.35), 5.6 - i * 0.18, 0), Vector3(side * (1.75 + i * 0.6), 6.45 - i * 0.42, 0), 0.17, 0.0, plate, 5)
	_heart(body, Vector3(0, 4.7, -1.14), glow_colour)
	# Arms.
	var left := _pivot(body, "arm-left", Vector3(-1.95, 4.95, 0))
	var arm := _pivot(body, "arm", Vector3(1.95, 4.95, 0))
	for limb in [[left, -1.0], [arm, 1.0]]:
		var part: Node3D = limb[0]
		var side: float = limb[1]
		_bar(part, Vector3.ZERO, Vector3(side * 0.3, -1.15, 0), 0.4, 0.3, armour)
		_put(part, MODELS.ball(0.32), Vector3(side * 0.3, -1.15, 0), plate)
		_bar(part, Vector3(side * 0.3, -1.15, 0), Vector3(side * 0.42, -2.3, -0.15), 0.3, 0.52, plate)
		_bar(part, Vector3(side * 0.62, -1.4, 0), Vector3(side * 1.05, -0.95, 0.1), 0.18, 0.0, plate, 4)
		_put(part, MODELS.box(Vector3(0.52, 0.55, 0.55)), Vector3(side * 0.44, -2.6, -0.18), armour)
		for i in range(3):
			_bar(part, Vector3(side * 0.44 + (i - 1) * 0.17, -2.85, -0.3), Vector3(side * 0.44 + (i - 1) * 0.2, -3.25, -0.5), 0.08, 0.0, armour, 4)
		_bar(part, Vector3(side * 0.55, -1.5, -0.35), Vector3(side * 0.6, -2.1, -0.5), 0.05, 0.02, glow, 4)
	# The closed helm, its face a sharp wedge.
	var head := Node3D.new()
	head.position = Vector3(0, 6.0, -0.1)
	body.add_child(head)
	_put(head, MODELS.cylinder(0.42, 0.52, 0.85, 8), Vector3.ZERO, plate)
	_put(head, MODELS.ball(0.45), Vector3(0, 0.38, 0), armour, Vector3.ZERO, Vector3(1, 0.7, 1))
	for side in [-1.0, 1.0]:
		_put(head, MODELS.box(Vector3(0.42, 0.55, 0.14)), Vector3(side * 0.18, -0.12, -0.46), armour, Vector3(0, -side * 0.55, side * 0.14))
	_bar(head, Vector3(0, 0.45, -0.46), Vector3(0, -0.6, -0.56), 0.09, 0.02, plate, 4)
	_eyes(head, Vector3(0, 0.08, -0.55), glow_colour, 0.2)
	return head

static func _crown(head: Node3D, material: Material, tall: float) -> void:
	for i in range(-2, 3):
		var foot := Vector3(i * 0.22, 0.5 - absf(i) * 0.05, -0.15 + absf(i) * 0.08)
		_bar(head, foot, foot + Vector3(i * 0.16, tall * (1.0 - absf(i) * 0.22), 0), 0.12, 0.0, material, 4)

# A greatsword with a jagged blade and a burning line down its middle.
static func _sword(arm: Node3D, blade: Material, glow_colour: Color, guard: Material) -> void:
	var hand := Vector3(0.44, -2.6, -0.2)
	var point := Vector3(0.35, -0.45, -1.0).normalized()
	_bar(arm, hand - point * 0.9, hand + point * 0.4, 0.12, 0.12, guard)
	_shard(arm, hand - point * 0.9, hand - point * 1.35, 0.2, _flat(glow_colour, 0.0, 2.0))
	var root := hand + point * 0.5
	var across := point.cross(Vector3.RIGHT).normalized()
	_bar(arm, root - across * 0.8, root + across * 0.8, 0.14, 0.14, guard)
	var tip := root + point * 3.6
	var flat := Basis(point.cross(across).normalized(), point, across).orthonormalized()
	var slab := _put(arm, MODELS.box(Vector3(0.16, 3.6, 0.75)), (root + tip) / 2.0, blade)
	slab.basis = flat
	_bar(arm, tip, tip + point * 0.8, 0.38, 0.0, blade, 4)
	var core := _put(arm, MODELS.box(Vector3(0.2, 3.3, 0.14)), (root + tip) / 2.0, _flat(glow_colour, 0.0, 2.4))
	core.basis = flat
	for i in range(1, 5):
		var at := root.lerp(tip, i / 5.0)
		for side in [-1.0, 1.0]:
			_bar(arm, at + across * side * 0.34, at + across * side * 0.62 + point * 0.3, 0.14, 0.0, blade, 4)

static func _ash_lord(body: Node3D) -> void:
	var armour := _stone(Color(0.6, 0.52, 0.5))
	var plate := _stone(Color(0.9, 0.72, 0.64), "old_stone", 0.8)
	var fire := Color(1.0, 0.38, 0.04)
	var head := _knight(body, armour, plate, fire)
	_crown(head, plate, 1.0)
	_cloak(body, _flat(Color(0.2, 0.18, 0.17), 0.0, 0.0, true), _flat(Color(0.75, 0.2, 0.03), 0.0, 1.2))
	_sword(body.get_node("arm"), _stone(Color(0.75, 0.62, 0.58)), fire, plate)

static func _ice_king(body: Node3D) -> void:
	var armour := _stone(Color(0.55, 0.72, 0.95))
	var plate := _stone(Color(0.95, 1.15, 1.4), "old_stone", 0.8)
	var ice := TEXTURES.glowing("frost/ice", Color(0.9, 1.0, 1.0), 0.7, 0.55)
	var head := _knight(body, armour, plate, Color(0.5, 0.88, 1.0))
	_crown(head, ice, 1.25)
	for side in [-1.0, 1.0]:
		for i in range(4):
			var foot := Vector3(side * (1.5 + i * 0.25), 5.5 - i * 0.22, 0.25 - (i % 2) * 0.4)
			_shard(body, foot, foot + Vector3(side * (0.25 + i * 0.22), 1.25 - i * 0.18, 0), 0.22, ice)
		var wrist: Node3D = body.get_node("arm" if side > 0.0 else "arm-left")
		for i in range(3):
			_shard(wrist, Vector3(side * 0.55, -1.5 - i * 0.3, 0), Vector3(side * 1.15, -1.05 - i * 0.3, 0.1), 0.12, ice)
	_cloak(body, _flat(Color(0.14, 0.18, 0.26), 0.0, 0.0, true), _flat(Color(0.45, 0.7, 0.95), 0.0, 0.5))
	_sword(body.get_node("arm"), ice, Color(0.75, 0.95, 1.0), plate)

static func _swamp_lord(body: Node3D) -> void:
	var armour := _stone(Color(0.46, 0.5, 0.32))
	var plate := _stone(Color(0.82, 0.66, 0.4), "old_stone", 0.8)
	var antler := _stone(Color(0.95, 0.82, 0.62), "dead_wood", 0.8)
	var moss := _stone(Color(0.8, 0.9, 0.55), "swamp/moss", 0.9)
	var bone := _flat(Color(0.74, 0.68, 0.52))
	var poison := Color(0.55, 1.0, 0.12)
	var head := _knight(body, armour, plate, poison)
	_crown(head, plate, 0.7)
	for side in [-1.0, 1.0]:
		_antler(head, Vector3(side * 0.35, 0.4, 0), side, antler, 1.0)
		_antler(body, Vector3(side * 1.9, 5.5, 0.35), side, antler, 0.75)
		_skull(body, Vector3(side * 2.0, 5.55, -0.55), bone, 0.34)
		_skull(body, Vector3(side * 1.0, 2.85, -0.8), bone, 0.24)
		_put(body, MODELS.ball(0.4), Vector3(side * 1.65, 5.6, 0.35), moss, Vector3.ZERO, Vector3(1.3, 0.5, 1))
	for i in range(3):
		_skull(body, Vector3((i - 1) * 0.6, 4.1 + absf(i - 1) * 0.25, 1.65), bone, 0.27)
	_cloak(body, _flat(Color(0.18, 0.2, 0.11), 0.0, 0.0, true), moss)
	# The scythe.
	var arm: Node3D = body.get_node("arm")
	var hand := Vector3(0.44, -2.6, -0.2)
	var shaft := Vector3(0.25, -0.4, -0.9).normalized()
	var end := hand + shaft * 2.7
	_bar(arm, hand - shaft * 1.6, end, 0.13, 0.13, antler)
	var blade := _stone(Color(0.7, 0.56, 0.42), "old_stone", 0.9)
	var bend := end + Vector3(-1.1, -0.15, -0.1)
	_bar(arm, end, bend, 0.34, 0.26, blade, 4)
	_bar(arm, bend, bend + Vector3(-0.75, -0.9, 0.35), 0.26, 0.0, blade, 4)
	_bar(arm, end, end + Vector3(0.7, 0.1, 0), 0.2, 0.0, blade, 4)
	for i in range(4):
		_put(arm, MODELS.ball(0.14), hand + shaft * (i * 0.65 - 0.6), _flat(poison, 0.0, 2.4), Vector3.ZERO, Vector3(1, 1.6, 1))

static func _antler(parent: Node3D, foot: Vector3, side: float, material: Material, size: float) -> void:
	var elbow := foot + Vector3(side * 0.6, 0.5, 0) * size
	var tip := elbow + Vector3(side * 0.25, 0.95, 0.1) * size
	_bar(parent, foot, elbow, 0.16 * size, 0.11 * size, material, 5)
	_bar(parent, elbow, tip, 0.11 * size, 0.0, material, 5)
	_bar(parent, elbow, elbow + Vector3(side * 0.65, 0.25, -0.1) * size, 0.08 * size, 0.0, material, 4)
	var low := foot.lerp(elbow, 0.6)
	_bar(parent, low, low + Vector3(-side * 0.1, 0.7, -0.15) * size, 0.08 * size, 0.0, material, 4)
	var high := elbow.lerp(tip, 0.5)
	_bar(parent, high, high + Vector3(-side * 0.35, 0.35, 0) * size, 0.06 * size, 0.0, material, 4)

static func _skull(parent: Node3D, at: Vector3, bone: Material, size: float) -> void:
	var dark := _flat(Color(0.05, 0.04, 0.03))
	_put(parent, MODELS.ball(size), at, bone, Vector3.ZERO, Vector3(1, 0.95, 1))
	_put(parent, MODELS.box(Vector3(size, size * 0.55, size * 0.8)), at + Vector3(0, -size * 0.85, 0), bone)
	var face := -1.0 if at.z < 0.5 else 1.0
	for side in [-1.0, 1.0]:
		_put(parent, MODELS.ball(size * 0.27), at + Vector3(side * size * 0.38, -size * 0.05, face * size * 0.85), dark)

static func _abyss_lord(body: Node3D) -> void:
	var armour := _stone(Color(0.48, 0.42, 0.68))
	var plate := _stone(Color(0.82, 0.76, 1.15), "old_stone", 0.8)
	var horn := _flat(Color(0.2, 0.12, 0.26), 0.5)
	var violet := Color(0.68, 0.25, 1.0)
	var head := _knight(body, armour, plate, violet)
	_crown(head, plate, 0.65)
	_put(head, MODELS.ball(0.09), Vector3(0, 0.32, -0.5), _flat(violet, 0.0, 3.0), Vector3.ZERO, Vector3(1, 1.8, 1))
	for side in [-1.0, 1.0]:
		var at := Vector3(side * 0.38, 0.3, 0)
		var wide := 0.28
		for step in [Vector3(0.6, 0.25, 0), Vector3(0.35, 0.65, 0), Vector3(-0.05, 0.65, -0.1), Vector3(-0.25, 0.4, -0.15)]:
			var next := at + Vector3(side * step.x, step.y, step.z)
			_bar(head, at, next, wide, maxf(wide - 0.07, 0.0), horn)
			wide = maxf(wide - 0.07, 0.0)
			at = next
		for i in range(4):
			var foot := Vector3(side * (2.6 + (i % 2) * 0.35), 6.0 - i * 0.55, 0.3 - i * 0.25)
			_shard(body, foot, foot + Vector3(side * 0.18, 0.5, 0), 0.13, plate)
	# The black sun on the chest.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.4
	ring.outer_radius = 0.54
	ring.rings = 24
	ring.ring_segments = 8
	_put(body, ring, Vector3(0, 4.75, -1.3), _flat(violet, 0.0, 3.0), Vector3(PI / 2.0, 0, 0))
	_put(body, MODELS.ball(0.4), Vector3(0, 4.75, -1.22), _flat(Color(0.02, 0.0, 0.04)), Vector3.ZERO, Vector3(1, 1, 0.7))
	_cloak(body, _flat(Color(0.17, 0.09, 0.22), 0.0, 0.0, true), _flat(Color(0.3, 0.1, 0.45), 0.0, 0.4))
	_sword(body.get_node("arm"), plate, violet, armour)

# --- the ancient guardian ----------------------------------------------------------

static func _guardian(body: Node3D) -> void:
	var bark := _stone(Color(0.92, 0.78, 0.58), "dead_wood", 0.7)
	var dark := _stone(Color(0.6, 0.52, 0.38), "dead_wood", 0.9)
	var moss := _stone(Color(0.85, 1.0, 0.6), "swamp/moss", 0.9)
	var cap := _flat(Color(0.75, 0.55, 0.36))
	var life := Color(0.25, 1.0, 0.35)
	var glow := _flat(life, 0.0, 2.2)
	for side in [-1.0, 1.0]:
		var leg := _pivot(body, "leg%d" % int(side), Vector3(side * 0.75, 2.5, 0))
		_bar(leg, Vector3.ZERO, Vector3(side * 0.15, -1.2, -0.1), 0.55, 0.36, bark)
		_bar(leg, Vector3(side * 0.15, -1.2, -0.1), Vector3(side * 0.25, -2.3, 0.05), 0.38, 0.62, bark)
		for i in range(4):
			var angle := i * TAU / 4.0 + 0.6
			_bar(leg, Vector3(side * 0.25, -2.1, 0), Vector3(side * 0.25 + cos(angle) * 0.85, -2.45, sin(angle) * 0.85), 0.24, 0.0, dark, 5)
		_bar(leg, Vector3(0, -0.2, -0.5), Vector3(side * 0.2, -1.9, -0.55), 0.06, 0.03, glow, 4)
		for i in range(2):
			_put(leg, MODELS.ball(0.28 - i * 0.07), Vector3(side * 0.62, -0.5 - i * 0.28, -0.1), cap, Vector3.ZERO, Vector3(1, 0.4, 1))
	# Twisted trunk of a body.
	_put(body, MODELS.cylinder(0.75, 0.9, 1.0, 7), Vector3(0, 2.8, 0), bark)
	_put(body, MODELS.cylinder(1.55, 0.75, 2.1, 7), Vector3(0, 4.3, 0), bark, Vector3.ZERO, Vector3(1, 1, 0.75))
	for side in [-1.0, 1.0]:
		_put(body, MODELS.box(Vector3(1.0, 0.65, 0.4)), Vector3(side * 0.62, 4.9, -0.85), dark, Vector3(0.1, -side * 0.35, side * 0.25))
		_bar(body, Vector3(side * 0.2, 2.6, -0.8), Vector3(side * 1.35, 5.2, -0.6), 0.12, 0.06, dark, 5)
		_put(body, MODELS.ball(0.85), Vector3(side * 1.75, 5.3, 0), bark, Vector3(0, 0, -side * 0.35), Vector3(1.1, 0.7, 1))
		_put(body, MODELS.ball(0.65), Vector3(side * 1.85, 5.65, 0.1), moss, Vector3.ZERO, Vector3(1.2, 0.4, 1.1))
		for i in range(3):
			var foot := Vector3(side * (1.5 + i * 0.4), 5.6 - i * 0.2, 0.2)
			var tip := foot + Vector3(side * (0.3 + i * 0.25), 0.9 - i * 0.15, 0)
			_bar(body, foot, tip, 0.14, 0.0, dark, 5)
			_put(body, MODELS.ball(0.14), tip, moss)
		# Long arms of knotted wood.
		var arm := _pivot(body, "arm" if side > 0.0 else "arm-left", Vector3(side * 1.9, 5.0, 0))
		_bar(arm, Vector3.ZERO, Vector3(side * 0.45, -1.3, 0), 0.45, 0.28, bark)
		_bar(arm, Vector3(side * 0.45, -1.3, 0), Vector3(side * 0.6, -2.7, -0.25), 0.3, 0.55, bark)
		for i in range(4):
			var from := Vector3(side * 0.6 + (i - 1.5) * 0.25, -2.75, -0.25)
			_bar(arm, from, from + Vector3((i - 1.5) * 0.14, -0.85, -0.25), 0.14, 0.0, dark, 5)
		_bar(arm, Vector3(side * 0.6, -1.5, -0.35), Vector3(side * 0.7, -2.4, -0.6), 0.06, 0.03, glow, 4)
	for i in range(3):
		_put(body, MODELS.ball(0.4 - i * 0.08), Vector3(0.75 - i * 0.2, 4.6 - i * 0.45, 1.15), cap, Vector3.ZERO, Vector3(1, 0.4, 1))
	# Moss hanging from the waist.
	for i in range(5):
		_put(body, MODELS.box(Vector3(0.34, 1.5 - absf(i - 2) * 0.28, 0.1)), Vector3((i - 2) * 0.3, 1.95 + absf(i - 2) * 0.14, -0.85), moss)
	_heart(body, Vector3(0, 4.55, -1.18), life)
	# The bearded face and antlers.
	_put(body, MODELS.ball(0.62), Vector3(0, 6.0, -0.15), bark, Vector3.ZERO, Vector3(0.95, 1.1, 0.95))
	_put(body, MODELS.box(Vector3(0.9, 0.2, 0.25)), Vector3(0, 6.24, -0.66), dark)
	_bar(body, Vector3(0, 6.2, -0.72), Vector3(0, 5.75, -0.9), 0.12, 0.1, dark, 4)
	_eyes(body, Vector3(0, 6.08, -0.7), life, 0.25)
	for i in range(5):
		_bar(body, Vector3((i - 2) * 0.17, 5.7, -0.62), Vector3((i - 2) * 0.24, 4.7 + absf(i - 2) * 0.2, -0.95), 0.13, 0.0, dark, 5)
	for side in [-1.0, 1.0]:
		_antler(body, Vector3(side * 0.38, 6.45, 0), side, dark, 1.35)
	# The staff with its green crystals.
	var staff: Node3D = body.get_node("arm")
	var hand := Vector3(0.6, -2.75, -0.35)
	var along := Vector3(0.2, -0.25, -0.9).normalized()
	var top := hand + along * 2.4
	_bar(staff, hand - along * 2.2, top, 0.15, 0.22, dark)
	_shard(staff, top, top + along * 1.3, 0.34, _flat(life, 0.0, 1.8))
	for i in range(4):
		var angle := i * TAU / 4.0
		var out := Vector3(cos(angle), sin(angle), 0) * 0.5
		_bar(staff, top - along * 0.2, top + along * 0.8 + out, 0.14, 0.07, bark, 5)
		_bar(staff, top + along * 0.8 + out, top + along * 1.55 + out * 0.3, 0.07, 0.0, bark, 5)

# --- the crystal titan ----------------------------------------------------------

static func _titan(body: Node3D) -> void:
	var rock := _stone(Color(0.72, 0.72, 0.82))
	var slab := _stone(Color(1.05, 1.05, 1.18), "old_stone", 0.8)
	var crystal := TEXTURES.glowing("crystal/crystal", Color(0.85, 0.35, 1.0), 0.8, 0.9)
	var violet := Color(0.78, 0.3, 1.0)
	var glow := _flat(violet, 0.0, 2.2)
	for side in [-1.0, 1.0]:
		var leg := _pivot(body, "leg%d" % int(side), Vector3(side * 0.9, 2.5, 0))
		_put(leg, PROPS.rock(0), Vector3(side * 0.05, -0.55, 0), rock, Vector3.ZERO, Vector3(0.55, 0.85, 0.55))
		_put(leg, MODELS.box(Vector3(0.9, 1.25, 0.95)), Vector3(side * 0.12, -1.75, 0), slab, Vector3(0, side * 0.2, 0))
		_put(leg, MODELS.box(Vector3(1.05, 0.4, 1.3)), Vector3(side * 0.15, -2.35, -0.15), rock)
		_shard(leg, Vector3(side * 0.08, -1.45, -0.4), Vector3(side * 0.12, -0.5, -0.8), 0.28, crystal)
	_put(body, MODELS.box(Vector3(1.8, 0.7, 1.2)), Vector3(0, 2.85, 0), rock)
	_put(body, MODELS.box(Vector3(2.0, 0.28, 1.34)), Vector3(0, 3.1, 0), slab)
	_put(body, MODELS.box(Vector3(0.38, 0.38, 0.15)), Vector3(0, 2.9, -0.72), glow, Vector3(0, 0, PI / 4.0))
	_put(body, MODELS.cylinder(1.25, 0.85, 1.0, 6), Vector3(0, 3.65, 0), rock)
	_put(body, MODELS.cylinder(1.9, 1.3, 1.5, 6), Vector3(0, 4.8, 0), rock, Vector3.ZERO, Vector3(1, 1, 0.75))
	for side in [-1.0, 1.0]:
		_put(body, MODELS.box(Vector3(1.35, 0.9, 0.45)), Vector3(side * 0.72, 5.05, -1.0), slab, Vector3(0.1, -side * 0.28, side * 0.16))
		for i in range(2):
			_put(body, MODELS.box(Vector3(0.6, 0.35, 0.3)), Vector3(side * 0.34, 4.15 - i * 0.4, -0.95 + i * 0.08), slab, Vector3(0, -side * 0.2, side * 0.15))
		_put(body, PROPS.rock(1), Vector3(side * 2.15, 5.15, 0), slab, Vector3(0, side, 0), Vector3(1.15, 0.85, 1.05))
		for i in range(5):
			var foot := Vector3(side * (1.75 + (i % 3) * 0.35), 5.85 - (i % 2) * 0.2, (i - 2) * 0.3)
			_shard(body, foot, foot + Vector3(side * (0.15 + (i % 3) * 0.28), 1.35 - (i % 2) * 0.4, (i - 2) * 0.15), 0.26, crystal)
		var arm := _pivot(body, "arm" if side > 0.0 else "arm-left", Vector3(side * 2.25, 4.9, 0))
		_put(arm, PROPS.rock(2), Vector3(side * 0.2, -0.85, 0), rock, Vector3.ZERO, Vector3(0.55, 0.9, 0.55))
		_put(arm, MODELS.box(Vector3(1.0, 1.4, 1.0)), Vector3(side * 0.5, -2.05, -0.1), slab, Vector3(-0.12, 0, side * 0.14))
		_put(arm, MODELS.box(Vector3(0.9, 0.75, 0.85)), Vector3(side * 0.65, -3.05, -0.2), rock)
		for i in range(3):
			_put(arm, MODELS.box(Vector3(0.24, 0.5, 0.3)), Vector3(side * 0.65 + (i - 1) * 0.29, -3.55, -0.45), slab, Vector3(-0.25, 0, 0))
			_shard(arm, Vector3(side * 0.9, -1.55 - i * 0.4, 0.1), Vector3(side * 1.6, -0.95 - i * 0.45, 0.25), 0.18, crystal)
	# A spine of crystals down the back.
	for i in range(5):
		_shard(body, Vector3(0, 5.5 - i * 0.55, 0.85), Vector3(0, 5.9 - i * 0.55, 1.65 - i * 0.08), 0.28 - i * 0.025, crystal)
	_heart(body, Vector3(0, 4.85, -1.32), violet)
	_put(body, MODELS.box(Vector3(0.95, 0.95, 0.85)), Vector3(0, 6.15, -0.15), slab)
	_put(body, MODELS.box(Vector3(1.05, 0.22, 0.25)), Vector3(0, 6.38, -0.62), rock)
	_put(body, MODELS.box(Vector3(0.65, 0.4, 0.3)), Vector3(0, 5.75, -0.55), rock)
	_eyes(body, Vector3(0, 6.17, -0.62), violet)
	for i in range(-2, 3):
		var foot := Vector3(i * 0.24, 6.55, -0.15 + absf(i) * 0.1)
		_shard(body, foot, foot + Vector3(i * 0.25, 1.25 - absf(i) * 0.3, 0.15), 0.17, crystal)

# --- the celestial dragon ----------------------------------------------------------

static func _dragon(body: Node3D) -> void:
	var scales := _stone(Color(1.9, 1.95, 2.05), "sky/marble", 0.8)
	var pale := _flat(Color(0.86, 0.86, 0.9), 0.15)
	var gold := _flat(Color(0.86, 0.64, 0.24), 0.8, 0.12)
	var membrane := _flat(Color(0.52, 0.74, 0.92), 0.2, 0.25, true)
	var light := Color(0.35, 0.8, 1.0)
	# Body and chest.
	_put(body, MODELS.ball(1.25), Vector3(0, 2.8, 0.5), scales, Vector3(0.25, 0, 0), Vector3(1, 1, 1.55))
	_put(body, MODELS.ball(1.15), Vector3(0, 3.15, -0.75), scales, Vector3.ZERO, Vector3(1.05, 1.1, 0.95))
	_put(body, MODELS.ball(0.75), Vector3(0, 3.0, -1.45), gold, Vector3.ZERO, Vector3(1.1, 1.25, 0.6))
	_put(body, MODELS.ball(0.38), Vector3(0, 3.0, -1.85), _flat(light, 0.0, 3.0))
	PROPS.halo(body, Vector3(0, 3.0, -2.3), 2.4, Color(0.3, 0.7, 1.0, 0.6))
	# The long neck.
	var neck := [Vector3(0, 3.5, -1.1), Vector3(0, 4.7, -1.65), Vector3(0, 5.75, -1.6), Vector3(0, 6.4, -2.0)]
	for i in range(3):
		var low: Vector3 = neck[i]
		var high: Vector3 = neck[i + 1]
		_bar(body, low, high, 0.75 - i * 0.14, 0.6 - i * 0.14, scales, 7)
		_put(body, MODELS.ball(0.6 - i * 0.13), high, scales)
		for k in range(3):
			var at := low.lerp(high, k / 3.0)
			_put(body, MODELS.box(Vector3(0.75 - i * 0.16, 0.16, 0.25)), at + Vector3(0, 0, -0.58 + i * 0.1), gold, Vector3(-0.35, 0, 0))
			_bar(body, at + Vector3(0, 0.1, 0.45 - i * 0.07), at + Vector3(0, 0.5, 0.95 - i * 0.12), 0.14, 0.0, gold, 4)
	# The head.
	_put(body, MODELS.box(Vector3(0.75, 0.62, 0.8)), Vector3(0, 6.55, -2.2), scales)
	_bar(body, Vector3(0, 6.55, -2.45), Vector3(0, 6.32, -3.5), 0.4, 0.2, pale, 5)
	_bar(body, Vector3(0, 6.22, -2.4), Vector3(0, 5.9, -3.25), 0.24, 0.1, scales, 4)
	_eyes(body, Vector3(0, 6.68, -2.62), light, 0.3)
	for side in [-1.0, 1.0]:
		_bar(body, Vector3(side * 0.28, 6.82, -2.1), Vector3(side * 0.65, 7.45, -1.55), 0.18, 0.11, gold, 5)
		_bar(body, Vector3(side * 0.65, 7.45, -1.55), Vector3(side * 0.6, 8.15, -1.4), 0.11, 0.0, gold, 5)
		for i in range(3):
			_bar(body, Vector3(side * 0.34, 6.6 - i * 0.22, -2.0), Vector3(side * (0.9 - i * 0.1), 6.75 - i * 0.32, -1.35), 0.12, 0.0, gold, 4)
		# Front legs walk; the hind legs stay planted.
		var front := _pivot(body, "leg%d" % int(side), Vector3(side * 0.95, 2.7, -0.85))
		_dragon_leg(front, side, -0.25, scales, gold)
		var hind := Node3D.new()
		hind.position = Vector3(side * 1.05, 2.5, 1.25)
		body.add_child(hind)
		_dragon_leg(hind, side, 0.35, scales, gold)
		# Wings: an arm bone, long fingers and skin stretched between them.
		var wing := _pivot(body, "wing%d" % int(side), Vector3(side * 0.8, 4.0, -0.2))
		var elbow := Vector3(side * 1.7, 2.1, 0.3)
		var wrist := Vector3(side * 3.2, 3.4, 0.2)
		_bar(wing, Vector3.ZERO, elbow, 0.28, 0.2, pale)
		_bar(wing, elbow, wrist, 0.2, 0.15, pale)
		_bar(wing, wrist, wrist + Vector3(side * 0.25, 0.8, -0.2), 0.13, 0.0, gold, 4)
		var tips := [Vector3(side * 5.6, 2.4, 0.5), Vector3(side * 4.9, 0.3, 0.8), Vector3(side * 3.4, -0.9, 1.0), Vector3(side * 1.6, -1.1, 1.0)]
		for tip in tips:
			_bar(wing, wrist, tip, 0.11, 0.03, pale, 4)
			_bar(wing, tip, tip + Vector3(side * 0.08, -0.45, 0.05), 0.07, 0.0, gold, 4)
		var rim: Array = tips + [Vector3(side * 0.2, -1.0, 0.8), Vector3.ZERO, elbow]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(rim.size() - 1):
			for point in [wrist, rim[i], rim[i + 1]]:
				tool.add_vertex(point)
		tool.generate_normals()
		_put(wing, tool.commit(), Vector3(0, 0, 0.03), membrane)
	# The tail curls to one side, with golden blades along it.
	var tail := [Vector3(0, 2.7, 2.1), Vector3(0.2, 1.8, 3.5), Vector3(1.0, 1.0, 4.6), Vector3(2.4, 0.7, 5.0), Vector3(3.7, 0.9, 4.6)]
	for i in range(4):
		var from: Vector3 = tail[i]
		var to: Vector3 = tail[i + 1]
		_bar(body, from, to, 0.65 - i * 0.14, 0.51 - i * 0.14, scales, 7)
		for k in range(2):
			var at := from.lerp(to, k * 0.5)
			_bar(body, at + Vector3(0, 0.4 - i * 0.07, 0), at + Vector3(0, 1.0 - i * 0.12, 0.3), 0.16, 0.0, gold, 4)
	var end: Vector3 = tail[4]
	for i in range(3):
		_bar(body, end, end + Vector3(0.9, (i - 1) * 0.5, -0.4), 0.2, 0.0, gold, 4)
	for i in range(5):
		_bar(body, Vector3(0, 3.9 - i * 0.16, -0.7 + i * 0.6), Vector3(0, 4.7 - i * 0.2, -0.35 + i * 0.6), 0.2, 0.0, gold, 4)

static func _dragon_leg(leg: Node3D, side: float, knee: float, scales: Material, gold: Material) -> void:
	var drop: float = leg.position.y
	var joint := Vector3(side * 0.35, -drop * 0.45, knee)
	var foot := Vector3(side * 0.4, -drop + 0.2, -0.1)
	_put(leg, MODELS.ball(0.6), Vector3.ZERO, scales, Vector3.ZERO, Vector3(0.8, 1.15, 1))
	_bar(leg, Vector3.ZERO, joint, 0.48, 0.3, scales)
	_bar(leg, joint, foot, 0.3, 0.26, scales)
	_bar(leg, joint + Vector3(0, 0, -0.22), foot + Vector3(0, 0.3, -0.26), 0.16, 0.1, gold, 4)
	_put(leg, MODELS.box(Vector3(0.65, 0.3, 0.75)), foot + Vector3(0, -0.05, -0.15), scales)
	for i in range(3):
		_bar(leg, foot + Vector3((i - 1) * 0.22, -0.08, -0.45), foot + Vector3((i - 1) * 0.3, -0.2, -0.95), 0.11, 0.0, gold, 4)
