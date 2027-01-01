extends Node3D
# A place CARDINAL built: ruin, shrine, camp, dungeon mouth, hamlet, city.

var spec := {}

static var _materials := {}

func _box(size: Vector3, at: Vector3, colour: Color, yaw: float = 0.0, solid: bool = false) -> void:
    if not _materials.has(colour):
        var material := StandardMaterial3D.new()
        material.albedo_color = colour
        _materials[colour] = material
    var mesh := BoxMesh.new()
    mesh.size = size
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.material_override = _materials[colour]
    node.position = at
    node.rotation.y = yaw
    node.visibility_range_end = 150.0
    add_child(node)
    if solid:
        var body := StaticBody3D.new()
        body.position = at
        body.rotation.y = yaw
        var shape := BoxShape3D.new()
        shape.size = size
        var collider := CollisionShape3D.new()
        collider.shape = shape
        body.add_child(collider)
        add_child(body)

# Ground height under a local point, relative to this node.
func _ground(world: Node, x: float, z: float) -> float:
    return world._height_at(position.x + x, position.z + z) - position.y

func _house(world: Node, x: float, z: float, yaw: float, wall: Color, roof: Color, big: float = 1.0) -> void:
    var y := _ground(world, x, z)
    _box(Vector3(2.4, 1.9, 2.1) * big, Vector3(x, y + 0.9 * big, z), wall, yaw, true)
    _box(Vector3(2.7, 0.5, 2.4) * big, Vector3(x, y + 2.05 * big, z), roof, yaw)
    _box(Vector3(2.0, 0.5, 1.4) * big, Vector3(x, y + 2.5 * big, z), roof.darkened(0.15), yaw)

func build(world: Node) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = int(spec.get("seed", 1))
    var stone := Color(0.52, 0.5, 0.46)
    var wood := Color(0.42, 0.28, 0.16)
    var kind := str(spec.get("kind", "ruin"))
    match kind:
        "ruin":
            for i in range(11):
                var at := Vector2.from_angle(TAU * i / 11.0) * 4.5
                var height := rng.randf_range(0.5, 2.6)
                _box(Vector3(1.4, height, 0.6), Vector3(at.x, _ground(world, at.x, at.y) + height * 0.5, at.y), stone.darkened(rng.randf() * 0.3), -at.angle() + PI * 0.5, true)
            _box(Vector3(1.0, 0.7, 0.7), Vector3(0, _ground(world, 0, 0) + 0.35, 0), Color(0.8, 0.62, 0.15))
        "shrine":
            _box(Vector3(2.6, 0.3, 2.6), Vector3(0, 0.15, 0), stone)
            for x in [-1.0, 1.0]:
                for z in [-1.0, 1.0]:
                    _box(Vector3(0.3, 2.4, 0.3), Vector3(x, 1.4, z), Color(0.85, 0.83, 0.76))
            _box(Vector3(2.8, 0.3, 2.8), Vector3(0, 2.75, 0), Color(0.25, 0.4, 0.65))
            _box(Vector3(0.45, 0.9, 0.45), Vector3(0, 0.75, 0), Color(0.45, 0.85, 1.0), 0.8)
        "camp":
            for i in range(4):
                var at := Vector2.from_angle(TAU * i / 4.0 + 0.4) * 3.8
                var y := _ground(world, at.x, at.y)
                _box(Vector3(1.9, 1.0, 1.7), Vector3(at.x, y + 0.5, at.y), Color(0.55, 0.16, 0.12), -at.angle(), true)
                _box(Vector3(1.1, 0.6, 1.8), Vector3(at.x, y + 1.25, at.y), Color(0.4, 0.1, 0.08), -at.angle())
            _box(Vector3(0.9, 0.35, 0.9), Vector3(0, 0.2, 0), Color(0.95, 0.5, 0.1), 0.7)
        "obelisk":
            _box(Vector3(1.4, 5.5, 1.4), Vector3(0, 2.6, 0), Color(0.1, 0.08, 0.14), 0.4, true)
            _box(Vector3(0.8, 0.8, 0.8), Vector3(0, 5.9, 0), Color(0.6, 0.15, 0.8), 0.9)
            for i in range(7):
                var at := Vector2.from_angle(TAU * i / 7.0) * rng.randf_range(2.5, 5.0)
                _box(Vector3(0.35, rng.randf_range(0.8, 2.4), 0.35), Vector3(at.x, _ground(world, at.x, at.y) + 0.5, at.y), Color(0.15, 0.1, 0.2), rng.randf() * TAU)
        "dungeon":
            for side in [-1.0, 1.0]:
                _box(Vector3(1.2, 3.0, 2.0), Vector3(side * 1.6, 1.4, 0), stone.darkened(0.35), 0.0, true)
            _box(Vector3(4.6, 0.9, 2.2), Vector3(0, 3.2, 0), stone.darkened(0.2))
            _box(Vector3(2.0, 2.6, 0.2), Vector3(0, 1.3, -0.8), Color(0.03, 0.02, 0.04), 0.0, true)
        "hamlet":
            for i in range(6):
                var at := Vector2.from_angle(TAU * i / 6.0) * 5.5
                _house(world, at.x, at.y, -at.angle(), Color(0.82, 0.74, 0.58), Color(0.6, 0.45, 0.18))
            _box(Vector3(1.0, 0.9, 1.0), Vector3(0, _ground(world, 0, 0) + 0.45, 0), stone, 0.0, true)
        "fortress", "city":
            var radius := 10.0 if kind == "city" else 7.0
            for i in range(20):
                if i == 5:
                    continue # the gate
                var angle := TAU * i / 20.0
                var at := Vector2.from_angle(angle) * radius
                _box(Vector3(TAU * radius / 20.0, 2.6, 0.7), Vector3(at.x, _ground(world, at.x, at.y) + 1.1, at.y), stone, -angle + PI * 0.5, true)
                if i % 5 == 0:
                    _box(Vector3(1.6, 4.4, 1.6), Vector3(at.x, _ground(world, at.x, at.y) + 2.1, at.y), stone.darkened(0.2), -angle)
            _house(world, 0, 0, 0.0, stone.lightened(0.15), Color(0.28, 0.3, 0.45), 1.7)
            for i in range(10 if kind == "city" else 4):
                var at := Vector2.from_angle(TAU * i / (10.0 if kind == "city" else 4.0) + 0.3) * radius * 0.62
                _house(world, at.x, at.y, -at.angle(), Color(0.85, 0.8, 0.68), Color(0.62, 0.22, 0.16) if i % 2 == 0 else wood)
    var label := Label3D.new()
    label.text = str(spec.get("name", ""))
    label.position = Vector3(0, 7.2, 0)
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.font_size = 64
    label.outline_size = 16
    add_child(label)
