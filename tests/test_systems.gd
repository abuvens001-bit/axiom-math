extends SceneTree

const PLACEMENT = preload("res://scripts/placement_service.gd")
const ECONOMY = preload("res://scripts/economy_service.gd")
const NAV = preload("res://scripts/navigation_service.gd")
const BOSS = preload("res://scripts/boss.gd")
const MAIN_SCENE = preload("res://main.tscn")
const SAVE = preload("res://scripts/save_service.gd")

var failures := 0
var checks := 0
var boss_was_defeated := false

class FakeGame:
    extends Node
    var gold := 91
    var wood := 82
    var food := 73
    var stone := 64
    var buildings: Array = []
    var units: Array = []
    var rng := RandomNumberGenerator.new()
    var camera: Camera3D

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
    var obstacle := Node3D.new()
    obstacle.position = Vector3.ZERO
    var overlap: Dictionary = PLACEMENT.validate(Vector3(1,0,1), [obstacle], empty, Callable(self, "_flat_height"))
    _check(not overlap.valid and overlap.reason == "overlap", "overlapping building site is rejected")
    var nearby_unit := Node3D.new()
    nearby_unit.position = Vector3.ZERO
    var unit_blocked: Dictionary = PLACEMENT.validate(Vector3(1,0,1), empty, [nearby_unit], Callable(self, "_flat_height"))
    _check(not unit_blocked.valid and unit_blocked.reason == "unit_nearby", "site too close to a unit is rejected")
    _check(ECONOMY.production_for("Wheat Farm").food == 2, "farms produce food")
    _check(ECONOMY.production_for("Lumber Camp").wood == 2, "lumber camps produce wood")
    _check(ECONOMY.production_for("Iron Mine").stone == 2, "mines produce stone")
    var path: Array[Vector3] = NAV.find_path(Vector3(-8,0,0), Vector3(8,0,0), [])
    _check(not path.is_empty() and path[-1].x >= 7.0, "navigation returns a route to target")
    var wall := Node3D.new()
    wall.position = Vector3.ZERO
    var detour: Array[Vector3] = NAV.find_path(Vector3(-8,0,0), Vector3(8,0,0), [wall])
    var avoids_wall := false
    for waypoint in detour:
        if absf(waypoint.z) >= 4.0:
            avoids_wall = true
    _check(avoids_wall, "navigation detours around a building footprint")
    var blocked_goal: Array[Vector3] = NAV.find_path(Vector3(-8,0,0), Vector3(0,0,0), [wall])
    _check(blocked_goal.is_empty(), "navigation rejects a destination inside a blocked building footprint")
    var boss = BOSS.new()
    boss.health = 20
    boss.take_damage(10)
    _check(boss.health == 10, "boss health decreases when hit")
    boss.defeated.connect(_on_boss_defeated)
    boss.take_damage(10)
    _check(boss_was_defeated, "boss emits defeated signal at zero health")
    obstacle.free()
    nearby_unit.free()
    wall.free()
    boss.free()
    var fake := FakeGame.new()
    var save_result: Error = SAVE.save_game("user://nexora_test_save.cfg", fake)
    var loaded: Dictionary = SAVE.load_game("user://nexora_test_save.cfg")
    _check(save_result == OK and int(loaded.get("gold", 0)) == 91 and int(loaded.get("wood", 0)) == 82, "save/load round-trips resource values")
    _check(int(loaded.get("schema_version", 0)) == 2, "save files carry a schema version")
    fake.free()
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
    scene.wood = 0
    scene.call("_build_random")
    _check(scene.wood == 0 and scene.buildings.is_empty(), "failed build attempt does not spend resources")
    scene.wood = 180
    scene.call("_build_random")
    _check(scene.buildings.size() == 1 and scene.wood == 130, "successful build creates one building and charges exactly 50 wood")
    var saved_unit_count: int = scene.units.size()
    var save_status: Error = SAVE.save_game("user://nexora_save.cfg", scene)
    _check(save_status == OK, "full game save succeeds before unit restoration test")
    if saved_unit_count > 0:
        var removed_unit: Node3D = scene.units.pop_back()
        removed_unit.free()
    scene.call("_load_game")
    _check(scene.units.size() == saved_unit_count, "loading restores the exact saved unit count")
    var before_gold: int = scene.gold
    scene.call("_economy_tick")
    _check(scene.gold >= before_gold, "economy tick applies production without reducing resources")
    scene.call("_spawn_boss")
    var spawned_boss = scene.active_boss
    _check(is_instance_valid(spawned_boss), "boss region button spawns a guardian")
    if is_instance_valid(spawned_boss):
        var reward_before: int = scene.gold
        spawned_boss.take_damage(250)
        _check(scene.active_boss == null and scene.gold == reward_before + 250, "defeating guardian clears encounter and awards reward")
    scene.free()
    print("SYSTEM TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
