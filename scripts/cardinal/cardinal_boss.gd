extends "res://scripts/fighter.gd"
# A great enemy built from CARDINAL's specification. Its blows are announced,
# it has phases, and once its weakness is known the right troops hurt it more.

const Library = preload("res://scripts/cardinal/cardinal_library.gd")
const SLAM_RADIUS := 4.5
const SLAM_WARNING := 1.6
const SLAM_EVERY := 9.0
const LIFETIME := 240.0

signal finished(result: String)
signal wants_help

var spec := {}
var known_weakness := false
var slam_damage := 16.0
var slam_clock := 0.0
var warning: MeshInstance3D
var phase := 1
var age := 0.0
var over := false

func configure(boss_spec: Dictionary, numbers: Dictionary) -> void:
    spec = boss_spec
    var form: Dictionary = Library.FORMS[str(spec.get("form", "warden"))]
    kind = "infantry"
    team = 1
    slam_damage = float(numbers["slam"])
    stats = {"hp": float(numbers["hp"]), "damage": float(numbers["damage"]), "reach": 2.8, "speed": float(form["speed"]), "body": ""}
    health = float(numbers["hp"])
    set_meta("cardinal_boss", true)

func _make_body() -> void:
    var form: Dictionary = Library.FORMS[str(spec.get("form", "warden"))]
    var size: float = form["scale"] / 2.0
    var colour: Color = Library.COLOURS[int(spec.get("colour", 0)) % Library.COLOURS.size()]
    _part(self, Vector3(1.3, 1.6, 0.9) * size, Vector3(0, 1.9, 0) * size, colour)
    _part(self, Vector3(0.75, 0.7, 0.7) * size, Vector3(0, 3.05, 0) * size, colour.lightened(0.12))
    for side in [-1.0, 1.0]:
        _part(self, Vector3(0.45, 1.6, 0.5) * size, Vector3(side * 0.95, 1.8, 0) * size, colour.darkened(0.15))
        _part(self, Vector3(0.5, 1.15, 0.6) * size, Vector3(side * 0.4, 0.57, 0) * size, colour.darkened(0.3))
        _part(self, Vector3(0.13, 0.13, 0.08) * size, Vector3(side * 0.18, 3.1, -0.37) * size, Color(1.0, 0.35, 0.1))
    for i in range(int(form["horns"])):
        var side := -1.0 if i % 2 == 0 else 1.0
        _part(self, Vector3(0.14, 0.65, 0.14) * size, Vector3(side * (0.2 + 0.1 * (i / 2)), 3.65 - 0.08 * (i / 2), 0) * size, Color(0.8, 0.76, 0.66)).rotation.z = -side * (0.3 + 0.25 * (i / 2))
    _part(self, Vector3(0.4, 0.4, 0.2) * size, Vector3(0, 2.15, -0.5) * size, Color(0.4, 0.95, 1.0))

func _make_mark() -> void:
    var ring := CylinderMesh.new()
    ring.top_radius = SLAM_RADIUS
    ring.bottom_radius = SLAM_RADIUS
    ring.height = 0.05
    warning = MeshInstance3D.new()
    warning.mesh = ring
    warning.position.y = 0.1
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.albedo_color = Color(1.0, 0.15, 0.1, 0.4)
    warning.material_override = material
    warning.visible = false
    add_child(warning)

func hurt_factor() -> float:
    return 1.0

func take_damage(amount: float) -> void:
    if over or health <= 0.0:
        return
    health -= amount
    if phase == 1 and health < float(stats["hp"]) * 0.66:
        phase = 2
        wants_help.emit()
    elif phase == 2 and health < float(stats["hp"]) * 0.33:
        phase = 3
    if health <= 0.0:
        _finish("won")

# Damage from a soldier, larger for the troops that exploit a discovered weakness.
func strike(amount: float, attacker_kind: String) -> void:
    take_damage(amount * (1.6 if known_weakness and attacker_kind == str(spec.get("weakness", "")) else 1.0))

func _finish(result: String) -> void:
    if over:
        return
    over = true
    finished.emit(result)
    army.fallen(self)

func _physics_process(delta: float) -> void:
    if army == null or over:
        return
    age += delta
    if age > LIFETIME:
        _finish("ignored") # it loses interest; nothing is ever locked
        return
    if order == "raid" and Vector2(post.x - global_position.x, post.z - global_position.z).length() <= 2.0:
        _finish("lost")
        return
    slam_clock += delta
    var every := SLAM_EVERY - (2.0 if phase == 3 else 0.0)
    if slam_clock >= every - SLAM_WARNING and _nearest_foe() != null:
        warning.visible = true # stand back!
        if slam_clock >= every:
            slam()
        return
    slam_clock = minf(slam_clock, every - SLAM_WARNING)
    warning.visible = false
    super(delta)

func slam() -> void:
    slam_clock = 0.0
    warning.visible = false
    for other in army.soldiers(0):
        if other.global_position.distance_to(global_position) <= SLAM_RADIUS:
            other.take_damage(slam_damage)
