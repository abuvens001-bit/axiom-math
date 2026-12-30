extends SceneTree

const NPC_FACTORY = preload("res://scripts/npc_factory.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run() -> void:
    var world := Node3D.new()
    world.name = "NpcFactoryTestWorld"
    root.add_child(world)
    await process_frame

    var commander := NPC_FACTORY.spawn(world, {
        "role": "elite_commander",
        "npc_id": "factory_commander",
        "position": Vector3(1.0, 0.0, 2.0)
    })
    _check(commander != null, "factory creates a commander through the shared Unit actor")
    _check(commander != null and commander.is_in_group("units"), "created NPC joins the shared units group")
    _check(commander != null and str(commander.get("npc_id")) == "factory_commander", "factory assigns a stable unique identity")
    _check(commander != null and commander.get("brain") != null and str(commander.get("npc_role")) == "elite_commander", "factory configures the matching brain profile")

    var knight := NPC_FACTORY.spawn(world, {
        "role": "common_knight",
        "npc_id": "factory_knight",
        "position": Vector3(3.0, 0.0, 2.0),
        "leader": commander
    })
    _check(knight != null and knight.get("commander") == commander, "factory injects an optional leader without a separate actor implementation")

    var villager := NPC_FACTORY.spawn(world, {
        "role": "village_family",
        "npc_id": "factory_villager",
        "position": Vector3(5.0, 0.0, 2.0),
        "family_role": "mother"
    })
    _check(villager != null and str(villager.get("family_role")) == "mother", "factory applies optional family-role data")

    var before_invalid := world.get_child_count()
    var unknown_role := NPC_FACTORY.spawn(world, {
        "role": "merchant",
        "npc_id": "invalid_role",
        "position": Vector3.ZERO
    })
    _check(unknown_role == null and world.get_child_count() == before_invalid, "unknown roles are rejected before creating a node")

    var missing_id := NPC_FACTORY.spawn(world, {
        "role": "common_knight",
        "position": Vector3.ZERO
    })
    _check(missing_id == null and world.get_child_count() == before_invalid, "missing identity is rejected without changing the scene")

    var missing_position := NPC_FACTORY.spawn(world, {
        "role": "common_knight",
        "npc_id": "missing_position"
    })
    _check(missing_position == null and world.get_child_count() == before_invalid, "invalid spawn position is rejected without changing the scene")

    var duplicate_id := NPC_FACTORY.spawn(world, {
        "role": "common_knight",
        "npc_id": "factory_knight",
        "position": Vector3.ZERO
    })
    _check(duplicate_id == null and world.get_child_count() == before_invalid, "duplicate IDs are rejected within the same parent")

    print("NPC FACTORY TEST: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
