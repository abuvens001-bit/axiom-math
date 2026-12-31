extends SceneTree
# New residents, their homes and jobs, storage limits, upgrades and saving them.

const ECONOMY = preload("res://scripts/economy.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var failures := 0

func _check(ok: bool, what: String) -> void:
    print(("PASS: " if ok else "FAIL: ") + what)
    if not ok:
        failures += 1
        push_error(what)

func _initialize() -> void:
    call_deferred("_run")

func _clear_saves() -> void:
    var directory := DirAccess.open(SAVE_CODEC.SAVE_DIR)
    if directory != null:
        for file in directory.get_files():
            directory.remove(file)

func _build(world: Node, kind: String) -> Node3D:
    for x in range(-60, 61, 3):
        for z in range(34, 80, 3):
            if world.placement_problem(Vector3(x, 0, z), kind).is_empty():
                return world.buildings[-1] if world.place_building(kind, Vector3(x, 0, z)) else null
    return null

func _newest(world: Node) -> Node:
    return world.units[-1]

func _run() -> void:
    _clear_saves()
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    await process_frame
    await physics_frame

    world.run_economy_tick()
    _check(world.units.size() == 5, "nobody arrives without a new house")

    world.wood = 500
    world.stone = 500
    world.gold = 500
    world.food = 200
    var house := _build(world, "house")
    _check(house != null and ECONOMY.housing(world.buildings) == 7, "a house has room for two more")
    world.food = 10
    world.run_economy_tick()
    _check(world.units.size() == 5, "nobody settles while food is short")
    world.food = 200
    world.run_economy_tick()
    _check(world.units.size() == 6, "one resident arrives per tick")
    world.run_economy_tick()
    world.run_economy_tick()
    _check(world.units.size() == 7, "the village stops at its housing limit")

    var newcomer := _newest(world)
    var home: Vector3 = world.get_village_poi_position("home_resident_01")
    _check(newcomer.npc_id == "resident_01" and newcomer.get_meta("home_poi") == "home_resident_01", "the newcomer is a distinct NPC with a home")
    _check(Vector2(home.x - house.position.x, home.z - house.position.z).length() < 4.0, "the home is at the new house")
    _check(newcomer.brain != null and newcomer.character_body != null, "the newcomer has a brain and a body")
    world.village_time_minutes = 9.0 * 60.0
    _check(world.get_npc_schedule(newcomer)["action"] == "tend_crops", "without a workplace the newcomer tends the garden")

    var sawmill: Node3D = null
    for x in range(-90, 91, 4):
        for z in range(-90, 91, 4):
            if sawmill == null and world.placement_problem(Vector3(x, 0, z), "sawmill").is_empty():
                world.place_building("sawmill", Vector3(x, 0, z))
                sawmill = world.buildings[-1]
    _check(sawmill != null, "a sawmill is built")
    var schedule: Dictionary = world.get_npc_schedule(newcomer)
    var at: Vector3 = schedule["target"]
    _check(schedule["action"] == "gather_and_cut_wood" and Vector2(at.x - sawmill.position.x, at.z - sawmill.position.z).length() < 4.0, "the newcomer goes to work at the sawmill")
    var wood_before: int = world.wood
    world.perform_npc_activity(newcomer, "gather_and_cut_wood")
    _check(world.wood == wood_before + 1, "their work adds wood")

    _check(world.upgrade_at(house.position), "a house can be upgraded")
    _check(ECONOMY.level_of(house) == 2 and ECONOMY.housing(world.buildings) == 8 and house.has_node("Pennant0"), "the upgrade adds a bed and a pennant")
    var wood_yield: int = ECONOMY.income(world.buildings, 0)["wood"]
    world.wood = 500
    _check(world.upgrade_at(sawmill.position) and ECONOMY.income(world.buildings, 0)["wood"] == wood_yield + 5, "an upgraded sawmill produces more")
    world.wood = 0
    world.stone = 0
    _check(not world.upgrade_at(sawmill.position) and ECONOMY.level_of(sawmill) == 2, "an unaffordable upgrade is refused")

    world.gold = 498
    world.run_economy_tick()
    _check(world.gold == 500, "stores stop at their limit")
    world.wood = 500
    world.stone = 500
    var store := _build(world, "warehouse")
    _check(store != null and ECONOMY.capacity(world.buildings) == 800, "a warehouse raises the limit")

    var count: int = world.units.size()
    world._save_world_state(true)
    world.queue_free()
    await process_frame
    var again = load("res://main.tscn").instantiate()
    root.add_child(again)
    await process_frame
    _check(again.units.size() == count, "new residents are still there after a restart")
    var ids: Array = again.units.map(func(u): return u.npc_id)
    _check(ids.has("resident_00") and ids.has("resident_01"), "with the same identities")
    var levels: Array = again.buildings.filter(func(b): return b.has_meta("player_built")).map(func(b): return ECONOMY.level_of(b))
    _check(levels == [2, 2, 1], "upgrade levels are saved")
    _check(again.village_pois.has("home_resident_01"), "homes are restored")
    _clear_saves()
    print("SETTLEMENT TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
