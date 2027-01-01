extends SceneTree
# Defences, recruiting, orders, combat, research, rival states, events and saving.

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

func _rich(world: Node) -> void:
    world.gold = 500
    world.wood = 500
    world.stone = 500
    world.food = 500

func _build(world: Node, kind: String) -> Node3D:
    _rich(world)
    for z in range(34, 90, 3):
        for x in range(-60, 61, 3):
            if world.placement_problem(Vector3(x, 0, z), kind).is_empty():
                return world.buildings[-1] if world.place_building(kind, Vector3(x, 0, z)) else null
    return null

func _frames(count: int) -> void:
    for i in range(count):
        await physics_frame

# Runs the battle until the check passes or the game time runs out.
func _until(done: Callable, seconds: float) -> bool:
    var frames := int(seconds * Engine.physics_ticks_per_second)
    for i in range(frames):
        if done.call():
            return true
        await physics_frame
    return done.call()

func _run() -> void:
    _clear_saves()
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    await process_frame
    await physics_frame
    var army = world.military

    _check(army.recruit("infantry") == "Сначала постройте казармы" and army.queue.is_empty(), "soldiers need barracks")
    var made := {}
    for kind in ["barracks", "watchtower", "wall", "wall", "gate", "church", "school"]:
        made[kind] = _build(world, kind)
        _check(made[kind] != null, "%s can be built" % kind)
    await process_frame
    for kind in ["watchtower", "wall", "gate", "church"]:
        _check(not made[kind].find_children("*", "CollisionShape3D", true, false).is_empty(), "%s is solid" % kind)
    var road: Vector2 = world.LAYOUT.nearest_road_point(Vector2(0, 55))
    _check(world.placement_problem(Vector3(road.x, 0, road.y), "wall") == "здесь дорога", "a wall cannot block a road")
    _check(world.placement_problem(Vector3(road.x, 0, road.y), "gate") != "здесь дорога", "a gate may stand on a road")

    _rich(world)
    for kind in ["infantry", "infantry", "infantry", "archer", "cavalry"]:
        army.recruit(kind)
    _check(army.queue.size() == 5 and world.gold == 500 - 30 * 3 - 35 - 70, "recruits are paid for and wait for training")
    Engine.time_scale = 6.0
    _check(await _until(func(): return army.soldiers().size() == 5, 40.0), "all five finish training")
    var horse = army.soldiers().filter(func(f): return f.kind == "cavalry")[0]
    _check(horse.legs.size() == 4 and horse.body != null, "cavalry is a rider on a horse")

    var ground := Vector3(0, world._height_at(0, 10), 10)
    army.squad = "cavalry"
    _check(army.order_squad("move", ground) == 1, "a single squad can be ordered")
    army.squad = "all"
    var line: Array = army.formation_points(ground, 5)
    army.formation = "wedge"
    _check(army.formation_points(ground, 5) != line, "formations differ")
    var start: Vector3 = horse.global_position
    army.order_squad("guard", ground)
    _check(await _until(func(): return army.soldiers().all(func(f): return Vector2(f.position.x - ground.x, f.position.z - ground.z).length() < 8.0), 60.0), "the army marches where it is sent")
    _check(horse.global_position.distance_to(start) > 2.0, "and really moves there")
    army.order_squad("patrol", ground + Vector3(8, 0, 0))
    _check(horse.order == "patrol", "patrol order is given")
    army.order_squad("guard", ground)

    army.start_raid(3)
    _check(army.soldiers(1).size() == 3 and army.raid_active, "a raid arrives by road")
    var villager = world.units.filter(func(u): return u.npc_role == "village_family")[0]
    _check(world.get_npc_schedule(villager)["action"] == "take_shelter", "villagers take shelter")
    for raider in army.soldiers(1):
        raider.global_position = Vector3(2, world._height_at(2, 14), 14)
    _check(await _until(func(): return not army.raid_active, 90.0), "the army defeats the raiders")
    _check(army.soldiers().size() >= 3, "a stronger army survives")

    army.start_raid(1)
    var target = army.soldiers(1)[0]
    var tower: Node3D = made["watchtower"]
    for soldier in army.soldiers():
        soldier.global_position = Vector3(-80, world._height_at(-80, -80), -80)
        soldier.send("guard", soldier.global_position)
    target.global_position = tower.position + Vector3(8, 0, 0)
    target.set_physics_process(false)
    var before: float = target.health
    army._towers_shoot()
    _check(target.health < before, "the watchtower shoots raiders")
    army.damage_wall(made["wall"], 10000.0)
    _check(not world.buildings.has(made["wall"]), "a wall can be broken")
    army.fallen(target)

    _rich(world)
    var research = world.research
    var farms_before: int = ECONOMY.income(world.buildings, 0, research.bonus(world.buildings))["food"]
    research.start(world, "rotation")
    _check(research.current == "rotation" and world.gold == 440, "research is paid for")
    for i in range(6):
        research.tick(world.buildings)
    _check(research.done == ["rotation"], "the school finishes it")
    _check(ECONOMY.income(world.buildings, 0, research.bonus(world.buildings))["food"] > farms_before, "and farms produce more")

    var realm = world.realm
    _check(realm.regions(0) == 1 and realm.regions(1) == 1 and realm.regions(3) == 1, "three rivals share the map with you")
    _check(realm.propose_alliance(1) != "" and not realm.state(1)["ally"], "strangers do not ally at once")
    _rich(world)
    for i in range(6):
        realm.gift(world, 1)
        world.gold = 500
    realm.propose_trade(1)
    realm.propose_alliance(1)
    _check(realm.state(1)["ally"] and realm.state(1)["trade"] and realm.income()["gold"] == 4, "gifts lead to trade and alliance")
    realm.declare_war(2)
    var raided := false
    for i in range(80):
        raided = realm.tick(world) or raided
    _check(raided, "an enemy state sends raids")
    _check(realm.owners.filter(func(o): return o > 0).size() > 3, "rival states expand on their own")
    var free: Array = realm.neighbours(realm.HOME)
    for region in free:
        realm.owners[region] = -1
    var men: int = army.soldiers().size()
    for i in range(maxi(0, 6 - men)):
        army.add_fighter("infantry", 0, ground)
    var result: String = realm.conquer(army, free[0])
    _check(realm.owners[free[0]] == 0 and result.begins_with("Земля захвачена"), "the army takes a neighbouring region")
    _check(realm.income()["food"] == 2, "which then pays tribute")

    world.food = 100
    realm.event(world, 0)
    _check(world.food == 60, "a bad harvest costs food")

    world.command_ui.toggle("army")
    world.command_ui.toggle("science")
    world.command_ui.toggle("world")
    var grid = world.find_child("Map", true, false)
    _check(grid != null and grid.get_child_count() == 25, "the world map shows every region")

    Engine.time_scale = 1.0
    var count: int = army.soldiers().size()
    var owners: Array = realm.owners.duplicate()
    world._save_world_state(true)
    world.queue_free()
    await process_frame
    var again = load("res://main.tscn").instantiate()
    root.add_child(again)
    await process_frame
    _check(again.military.soldiers().size() == count, "the army is saved")
    _check(again.research.done == ["rotation"], "research is saved")
    _check(again.realm.owners == owners and again.realm.state(1)["ally"] and again.realm.state(2)["war"], "the map and diplomacy are saved")
    _clear_saves()
    print("STRATEGY TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
