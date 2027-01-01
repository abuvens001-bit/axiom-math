extends SceneTree
# Construction costs, placement rules, production and saving of new buildings.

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

func _free_spot(world: Node, kind: String = "") -> Vector3:
    for x in range(-60, 61, 3):
        for z in range(34, 80, 3):
            if world.placement_problem(Vector3(x, 0, z), kind).is_empty():
                return Vector3(x, 0, z)
    return Vector3.INF

func _run() -> void:
    var path := ProjectSettings.globalize_path(SAVE_CODEC._path_for("nexora_village_world"))
    DirAccess.remove_absolute(path)
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    await process_frame
    await physics_frame

    var menu = world.find_child("BuildMenu", true, false)
    _check(menu != null and menu.get_child_count() == ECONOMY.KINDS.size(), "the build menu offers every building")
    _check(world.placement_problem(Vector3(0, 0, 19)) != "", "nothing is built on a street")
    _check(world.placement_problem(Vector3(0, 0, -20)) != "", "nothing is built in the river")
    _check(world.placement_problem(Vector3(-10, 0, -8)) != "", "nothing is built into a house")

    _check(world.placement_problem(Vector3(0, 0, 60), "quarry") != "", "a quarry needs stone nearby")
    _check(world.placement_problem(Vector3(20, 0, 60), "sawmill") != "", "a sawmill needs the forest")
    world.wood = 10
    world.stone = 0
    world.gold = 0
    var count: int = world.buildings.size()
    _check(not world.begin_placement("fort") and world.placing_kind == "", "an unaffordable building cannot be chosen")
    var spot := _free_spot(world)
    _check(spot != Vector3.INF, "there is room to build")
    _check(not world.place_building("house", spot) and world.buildings.size() == count and world.wood == 10, "no money is taken when building fails")

    world.wood = 100
    _check(world.begin_placement("house") and world.place_building("house", spot), "a house is built")
    _check(world.wood == 40 and world.buildings.size() == count + 1, "the house costs 60 wood")
    var house = world.buildings[-1]
    _check(house.model_id == "cottage" and house.has_node("HouseModel"), "the new house is the detailed cottage")
    _check(world.placement_problem(spot) != "", "the same spot cannot be used twice")

    var before := {"wood": world.wood, "food": world.food, "gold": world.gold}
    var change: Dictionary = ECONOMY.income(world.buildings, world.units.size())
    world.run_economy_tick()
    _check(world.gold == before.gold + change.gold and change.gold > 0, "markets and houses earn gold")
    _check(change.food == ECONOMY.income(world.buildings, 0).food - 3, "five residents eat three food a tick")
    var farm_spot := _free_spot(world, "farm")
    _check(world.place_building("farm", farm_spot), "a farm is built")
    _check(ECONOMY.income(world.buildings, world.units.size()).food == change.food + 6, "a farm grows more food")
    world.food = 5
    _check(world.get_village_context()["supplies_low"], "residents notice when food runs short")

    world._save_world_state(true)
    world.queue_free()
    await process_frame
    var again = load("res://main.tscn").instantiate()
    root.add_child(again)
    await process_frame
    var restored: Array = again.buildings.filter(func(b): return b.has_meta("player_built"))
    _check(restored.size() == 2 and restored[0].model_id == "cottage" and restored[0].get_meta("kind") == "house" and restored[1].get_meta("kind") == "farm", "new buildings survive a restart")
    DirAccess.remove_absolute(path)
    print("ECONOMY TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
