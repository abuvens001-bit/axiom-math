extends SceneTree

const PLACEMENT = preload("res://scripts/placement_service.gd")
const ECONOMY = preload("res://scripts/economy_service.gd")
const NAV = preload("res://scripts/navigation_service.gd")
const BOSS = preload("res://scripts/boss.gd")
const MAIN_SCENE = preload("res://main.tscn")

var failures := 0
var checks := 0
var boss_was_defeated := false

func _initialize() -> void:
    call_deferred("_run")

func _check(value: bool, label: String) -> void:
    checks += 1
    if value:
        print("PASS: " + label)
    else:
        failures += 1
        push_error("FAIL: " + label)

func _flat_height(_x: float, _z: float) -> float:
    return 0.0

func _steep_height(x: float, _z: float) -> float:
    return x * 0.5

func _on_boss_defeated(_name: String) -> void:
    boss_was_defeated = true

func _run() -> void:
    var empty: Array = []
    var good: Dictionary = PLACEMENT.validate(Vector3.ZERO, empty, empty, Callable(self, "_flat_height"))
    _check(good.valid, "clear flat building site is accepted")
    var outside: Dictionary = PLACEMENT.validate(Vector3(40,0,0), empty, empty, Callable(self, "_flat_height"))
    _check(not outside.valid and outside.reason == "out_of_bounds", "out-of-bounds site is rejected")
    var steep: Dictionary = PLACEMENT.validate(Vector3.ZERO, empty, empty, Callable(self, "_steep_height"))
    _check(not steep.valid and steep.reason == "slope", "steep site is rejected")
    _check(ECONOMY.production_for("Wheat Farm").food == 2, "farms produce food")
    _check(ECONOMY.production_for("Lumber Camp").wood == 2, "lumber camps produce wood")
    _check(ECONOMY.production_for("Iron Mine").stone == 2, "mines produce stone")
    var path: Array[Vector3] = NAV.find_path(Vector3(-8,0,0), Vector3(8,0,0), [])
    _check(not path.is_empty() and path[-1].x >= 7.0, "navigation returns a route to target")
    var boss = BOSS.new()
    boss.health = 20
    boss.take_damage(10)
    _check(boss.health == 10, "boss health decreases when hit")
    boss.defeated.connect(_on_boss_defeated)
    boss.take_damage(10)
    _check(boss_was_defeated, "boss emits defeated signal at zero health")
    var scene = MAIN_SCENE.instantiate()
    root.add_child(scene)
    await process_frame
    var pending: Array[Node] = [scene]
    var null_meshes := 0
    while not pending.is_empty():
        var current: Node = pending.pop_back()
        if current is MeshInstance3D and current.mesh == null:
            null_meshes += 1
            print("NULL_MESH_NODE: " + str(current.get_path()))
        for child in current.get_children():
            pending.append(child)
    _check(null_meshes == 0, "main scene contains no MeshInstance3D nodes without meshes")
    print("SYSTEM TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
