extends SceneTree
# CARDINAL in the running game: limits, fairness, stories, fights, undo,
# learning, saving and a long run.

const Gate = preload("res://scripts/cardinal/cardinal_gate.gd")
const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const Memory = preload("res://scripts/cardinal/cardinal_memory.gd")
const Library = preload("res://scripts/cardinal/cardinal_library.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var failures := 0
var world: Node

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

func _open() -> void:
    world = load("res://main.tscn").instantiate()
    root.add_child(world)
    await process_frame
    await physics_frame
    # The test drives time itself: no economy ticks or timed raids of their own.
    world.set_process(false)
    world.military.set_process(false)

func _until(done: Callable, seconds: float) -> bool:
    for i in range(int(seconds * Engine.physics_ticks_per_second)):
        if done.call():
            return true
        await physics_frame
    return done.call()

# Tells a story forward until it reaches a stage or ends.
func _advance_to(stage: String, limit: int = 120) -> bool:
    var cardinal = world.cardinal
    for i in range(limit):
        if cardinal.arc.is_empty() or cardinal.arc["stage"] == stage:
            break
        cardinal.tick()
    return not cardinal.arc.is_empty() and cardinal.arc["stage"] == stage

func _recruit(kinds: Array, at: Vector3) -> void:
    var army = world.military
    for i in range(kinds.size()):
        army.add_fighter(kinds[i], 0, at + Vector3((i % 5) * 1.3 - 2.6, 0, (i / 5) * 1.3))

func _dismiss() -> void:
    for fighter in world.military.fighters.duplicate():
        world.military.fallen(fighter)
    world.cardinal.losses = 0.0
    world.cardinal.last_army = 0

func _walk_to(unit: Node3D, point: Vector3) -> void:
    unit.set_physics_process(false)
    unit.global_position = Vector3(point.x + 2.0, world._height_at(point.x + 2.0, point.z), point.z)

# Fights one great enemy to the end and reports who won.
func _battle(kinds: Array, know_weakness: bool) -> bool:
    _dismiss()
    var cardinal = world.cardinal
    cardinal.arc = {}
    cardinal.ticks_since_boss = Policy.BOSS_COOLDOWN
    world.food = 400
    _recruit(kinds, Vector3(0, 0, 34))
    if not cardinal.plan("darkness"):
        return false
    if know_weakness:
        _walk_to(world.units[0], cardinal.body.sites[cardinal.arc["shrine"]].position)
    if not _advance_to("battle"):
        return false
    var boss = cardinal.body.boss
    boss.global_position = Vector3(0, world._height_at(0, 40), 40)
    var start: float = boss.health
    await _until(func(): return not cardinal.body.has_boss() or world.military.soldiers().is_empty(), 150.0)
    var won: bool = not cardinal.body.has_boss() and not world.military.soldiers().is_empty()
    var left: float = cardinal.body.boss.health if cardinal.body.has_boss() else 0.0
    print("BATTLE %d soldiers, weakness %s: boss hp %d, left %d, won %s, survivors %d, difficulty %.2f" % [kinds.size(), know_weakness, start, left, won, world.military.soldiers().size(), cardinal.memory.difficulty])
    cardinal.body.remove_boss() # a lost fight must not spill into the next one
    return won

func _run() -> void:
    _clear_saves()
    await _open()
    var cardinal = world.cardinal
    var governments: Array = world.realm.states.duplicate(true)

    # The door into the world is narrow.
    var calm := {"defenders": 4, "boss_allowed": false, "boss_block": "no army"}
    _check(not Gate.check({"op": "notice", "controls_npc_mind": true}, calm)["ok"], "no reaching into NPC minds")
    _check(not Gate.check({"op": "notice", "changes_state_governance": true}, calm)["ok"], "no governing states")
    _check(not Gate.check({"op": "notice", "script": "OS.execute()"}, calm)["ok"], "no code")
    _check(not Gate.check({"op": "delete_world"}, calm)["ok"], "unknown operations are refused")
    _check(not Gate.check({"op": "grant", "amounts": {"gold": 100000}}, calm)["ok"], "rewards are capped")
    _check(not Gate.check({"op": "raid", "count": 9}, calm)["ok"], "a raid never outnumbers the defence")
    _check(not Gate.check({"op": "site", "kind": "camp", "at": Vector2(5, 5)}, calm)["ok"], "nothing is dropped on the village")
    _check(not Gate.check({"op": "reshape", "at": Vector2(60, 60), "radius": 90.0, "height": 2.0}, calm)["ok"], "landscape edits are small")
    _check(not Gate.check({"op": "boss"}, calm)["ok"], "no boss for an unready village")

    # A village without soldiers only gets help and discoveries.
    var seen: Dictionary = cardinal.view()
    _check(seen["telemetry"] == "complete" and seen["population"] == 5 and seen["soldiers"] == 0, "the world is read in full")
    var options: Dictionary = cardinal.candidates()
    _check(Policy.tier(seen) == "frail" and not options.has("darkness") and not options.has("bandits") and not options.has("drought"), "a weak village is not attacked or starved")
    world.food = 2
    _check(cardinal.candidates().get("relief", 0.0) > 3.0, "a hungry village is helped first")
    world.food = 120

    # Help and people.
    world.food = 20
    var wood: int = world.wood
    _check(cardinal.plan("relief") and not cardinal.plan("ruins"), "one story at a time")
    var relief_reward: Dictionary = cardinal.arc.get("variant", {}).get("reward", {"food": 70, "wood": 40})
    _advance_to("")
    _check(cardinal.arc.is_empty() and world.wood == wood + int(relief_reward.get("wood", 0))
        and world.food >= 20 + int(relief_reward.get("food", 0)), "the caravan arrives with its selected variant reward")
    var count: int = world.units.size()
    _check(cardinal.plan("refugees") and world.units.size() == count + 2, "refugees join the village")
    var refugee = world.units[-1]
    _check(refugee.brain != null and refugee.brain != world.units[-2].brain, "each with an independent mind")
    _advance_to("")

    # Places that really appear, and are explored on foot.
    _check(cardinal.plan("ruins") and cardinal.body.sites.size() == 1, "ruins appear")
    var site: Node3D = cardinal.body.sites[cardinal.arc["site"]]
    _check(site.find_children("*", "MeshInstance3D", false, false).size() >= 4 and cardinal.body.paths.size() == 1, "with walls and a path to them")
    _check(Vector2(site.position.x, site.position.z).length() > Gate.MIN_VILLAGE_DISTANCE, "far from the village")
    var gold: int = world.gold
    var ruins_reward: Dictionary = cardinal.arc.get("variant", {}).get("reward", {"gold": 90, "stone": 40})
    cardinal.tick()
    _check(world.gold == gold, "no reward before anyone goes there")
    _walk_to(world.units[1], site.position)
    cardinal.tick()
    _check(cardinal.arc.is_empty() and world.gold == gold + int(ruins_reward.get("gold", 0))
        and world.stone >= int(ruins_reward.get("stone", 0)), "reaching the ruins pays the selected variant reward")
    _check(cardinal.plan("neighbours"), "a settlement is founded")
    var town: Node3D = cardinal.body.sites[cardinal.arc["site"]]
    _check(town.find_children("*", "MeshInstance3D", false, false).size() >= 18, "with houses of its own")
    _walk_to(world.units[1], town.position)
    cardinal.tick()
    _check(cardinal.income()["gold"] == 2, "and then trades")
    world.units[1].set_physics_process(true)
    world.units[0].global_position = world.get_village_poi_position("village_square")
    world.units[1].global_position = world.get_village_poi_position("village_square")

    # A hostile camp, fought for real.
    Engine.time_scale = 6.0
    _recruit(["infantry", "infantry", "infantry", "infantry", "archer", "archer", "cavalry", "infantry"], Vector3(0, 0, 34))
    world.food = 400
    _check(cardinal.plan("bandits"), "a bandit camp is pitched")
    var camp: Node3D = cardinal.body.sites[cardinal.arc["site"]]
    var guards: Array = world.military.soldiers(1)
    _check(guards.size() >= 1 and guards.size() <= 5 and not world.military.raid_active, "fewer guards than soldiers, and no alarm")
    for soldier in world.military.soldiers():
        soldier.global_position = camp.position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
        soldier.send("guard", camp.position)
    gold = world.gold
    _check(await _until(func(): return world.military.soldiers(1).is_empty(), 90.0), "the army clears the camp")
    cardinal.tick()
    _check(cardinal.arc.is_empty() and world.gold == gold + 80 and not cardinal.body.sites.values().has(camp), "the camp is gone and its loot is yours")

    # The great threat: warned, prepared for, and winnable.
    _dismiss()
    _recruit(["infantry", "infantry", "infantry", "infantry", "infantry"], Vector3(0, 0, 34))
    _check(not cardinal.candidates().has("darkness"), "five soldiers are too few for a great threat")
    world.military.add_fighter("infantry", 0, Vector3(0, 0, 36))
    _check(cardinal.plan("darkness"), "six are enough")
    var obelisk: Node3D = cardinal.body.sites[cardinal.arc["site"]]
    var raised: float = world._height_at(obelisk.position.x, obelisk.position.z)
    _check(world.landforms.size() == 1 and absf(world.terrain.surface(obelisk.position.x, obelisk.position.z) - raised) < 0.3, "the land itself rises under the omen")
    _check(cardinal.body.sites.has(cardinal.arc["shrine"]) and not cardinal.arc["known"] and not cardinal.body.has_boss(), "there is a shrine to find and time to prepare")
    var warning_ticks := 0
    while not cardinal.arc.is_empty() and cardinal.arc["stage"] != "battle":
        cardinal.tick()
        warning_ticks += 1
    _check(warning_ticks >= 18 and cardinal.body.has_boss(), "three minutes of warning before it comes")
    var boss = cardinal.body.boss
    _check(boss.stats["damage"] <= 30.0 and boss.find_children("*", "MeshInstance3D", false, false).size() > 8, "the boss is a built creature with bounded blows")
    var before_walk: Vector3 = boss.global_position
    await _until(func(): return boss.global_position.distance_to(before_walk) > 3.0, 20.0)
    _check(boss.global_position.distance_to(before_walk) > 3.0, "it marches on the village")

    # Saved in the middle of the story.
    var name: String = cardinal.arc["boss"]["name"]
    boss.health -= 50.0
    var hp: float = boss.health
    world._save_world_state(true)
    world.queue_free()
    await process_frame
    await _open()
    cardinal = world.cardinal
    _check(cardinal.body.has_boss() and cardinal.arc.get("stage") == "battle" and cardinal.arc["boss"]["name"] == name, "the story and the boss survive a restart")
    _check(cardinal.body.has_boss() and absf(cardinal.body.boss.health - hp) < 60.0, "with its wounds")
    _check(world.landforms.size() == 1 and cardinal.body.sites.size() >= 3 and cardinal.neighbours == 1, "as do its places and friends")
    _check(cardinal.body.wanderers.size() == 2 and world.units.size() == 7, "and the people who joined")
    _check(world.military.soldiers(1).size() >= 1 and world.military.soldiers().size() == 6, "without copying the boss")
    cardinal.body.boss.take_damage(1000000.0)
    await process_frame
    _check(cardinal.arc.is_empty() and world.landforms.is_empty(), "when it falls the land returns to normal")

    # Every fight CARDINAL starts can be won, with or without the weakness.
    cardinal.memory.difficulty = Policy.MAX_DIFFICULTY
    _check(await _battle(["infantry", "infantry", "infantry", "infantry", "infantry", "infantry"], false), "six footmen can win knowing nothing, even at the hardest")
    cardinal.memory.difficulty = Policy.MAX_DIFFICULTY
    _check(await _battle(["infantry", "infantry", "infantry", "infantry", "infantry", "archer", "archer", "archer", "cavalry", "cavalry", "cavalry", "infantry", "archer", "infantry"], true), "a developed army wins too")
    Engine.time_scale = 1.0

    # Learning changes real numbers.
    var memory = Memory.new()
    var strong := {"army_dps": 80.0, "army_hp": 600.0}
    var usual: float = Policy.boss_numbers(strong, memory.difficulty)["hp"]
    memory.record("darkness", "lost", 0.9, true)
    var eased: float = Policy.boss_numbers(strong, memory.difficulty)["hp"]
    _check(eased < usual, "after a defeat the next boss is weaker")
    for i in range(20):
        memory.record("bandits", "won", 0.0, true)
    _check(memory.difficulty <= Policy.MAX_DIFFICULTY and Policy.boss_numbers(strong, memory.difficulty)["hp"] > eased, "after victories harder, within bounds")
    var liked = Memory.new()
    liked.record("ruins", "won")
    liked.record("relief", "ignored")
    for i in range(3):
        liked.record("refugees", "won")
    _check(liked.weight("ruins") > liked.weight("relief"), "stories that were enjoyed return more often")
    _check(liked.weight("refugees") < liked.weight("ruins"), "but not over and over")

    # Undo.
    _dismiss()
    var bounty: int = world.gold
    var given: Dictionary = cardinal.act({"op": "grant", "amounts": {"gold": 30}})
    _check(given["ok"] and cardinal.body.rollback(given["id"]) and world.gold == bounty, "a grant can be taken back")
    var flat: float = world._height_at(70, 70)
    var hill: Dictionary = cardinal.act({"op": "reshape", "at": Vector2(70, 70), "radius": 10.0, "height": 2.0})
    _check(hill["ok"] and world._height_at(70, 70) > flat + 1.5 and cardinal.body.rollback(hill["id"]) and is_equal_approx(world._height_at(70, 70), flat), "a landscape edit can be undone")
    var folk: int = world.units.size()
    var guest: Dictionary = cardinal.act({"op": "wanderer"})
    _check(guest["ok"] and cardinal.body.rollback(guest["id"]) and world.units.size() == folk, "a newcomer can be withdrawn")

    # An outside model may only suggest.
    cardinal.arc = {}
    _check(not cardinal.suggest('{"arc":"relief","script":"x"}')["ok"], "a suggestion cannot carry code")
    _check(not cardinal.suggest('{"arc":"darkness"}')["ok"], "nor force an unfair fight")
    _check(not cardinal.suggest("nonsense")["ok"], "nor be nonsense")
    _check(cardinal.suggest('{"arc":"ruins","reason":"explore"}')["ok"], "a fitting story is accepted")

    # Damaged save data is survived.
    cardinal.import_state({"version": 2, "world": {"sites": [{"kind": "bomb", "x": 60, "z": 60}, 7], "landforms": "x", "boss": 3}, "memory": {"difficulty": 99}, "arc": {"id": "darkness"}})
    _check(cardinal.memory.difficulty <= Policy.MAX_DIFFICULTY, "damaged saves are clamped")

    # A long life.
    _dismiss()
    cardinal.arc = {}
    _recruit(["infantry", "infantry", "infantry", "infantry", "infantry", "infantry", "archer", "archer"], Vector3(0, 0, 34))
    var told := {}
    var bounded := true
    for i in range(900):
        world.food = 300
        cardinal.tick()
        if not cardinal.arc.is_empty():
            told[cardinal.arc["id"]] = true
        if cardinal.body.has_boss():
            cardinal.body.boss.take_damage(1000000.0)
        if i % 40 == 39:
            for raider in world.military.soldiers(1):
                world.military.fallen(raider)
        bounded = bounded and cardinal.body.sites.size() <= Gate.MAX_SITES and world.landforms.size() <= Gate.MAX_LANDFORMS \
            and cardinal.body.wanderers.size() <= Gate.MAX_WANDERERS and world.military.soldiers(1).size() <= 12 and world.units.size() <= 30
    print("STORIES: %s" % [told.keys()])
    _check(bounded, "nine hundred ticks stay within every limit")
    _check(told.size() >= 5, "and tell varied stories")
    _check(world.realm.states == governments, "rival governments were never touched")

    world.command_ui.toggle("cardinal")
    _check(world.command_ui.panels["cardinal"].visible and cardinal.report().size() >= 3, "the player can read what CARDINAL is doing and why")
    _clear_saves()
    print("CARDINAL TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
