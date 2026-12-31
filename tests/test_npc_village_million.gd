extends SceneTree

const GAME_SCENE = preload("res://main.tscn")
const TOTAL_EPISODES := 1000000
const PERCEPTION_TRIALS := 1000
const NPC_ROLES := ["elite_commander", "common_knight", "village_family"]
const VILLAGE_EVENTS := [
    {"state":"daily_routine", "context":{}, "target":"return_home"},
    {"state":"neighbor_needs_help", "context":{"neighbor_needs_help":true}, "target":"help_neighbor"},
    {"state":"weather_bad", "context":{"weather_bad":true}, "target":"seek_shelter"},
    {"state":"family_separated", "context":{"family_separated":true}, "target":"regroup_family"},
    {"state":"supplies_low", "context":{"supplies_low":true}, "target":"gather_food"}
]
const FAMILY_ACTIONS := ["return_home", "help_neighbor", "seek_shelter", "regroup_family", "gather_food"]
const COMMANDER_ACTIONS := ["patrol_home", "regroup_squad", "rally_squad", "return_to_camp"]
const KNIGHT_ACTIONS := ["follow_commander", "guard_post", "follow_order"]

var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()
var village: Node3D
var npcs: Array = []
var per_npc_episodes := {}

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
    rng.seed = 20261230
    village = GAME_SCENE.instantiate()
    root.add_child(village)
    await process_frame
    await physics_frame
    npcs = village.get("units")
    _check(npcs.size() >= 5, "full village scene spawns commander, knight and all family NPCs")

    # The gameplay scene already creates its deterministic twelve-building starter village.
    # Do not add another twelve through the player construction action: this test validates
    # the generated settlement, not duplicate player purchases.
    var buildings: Array = village.get("buildings")
    _check(buildings.size() == 12, "village generator creates twelve real building nodes")
    _check(village.get_node_or_null("GPU_Instanced_Grass") != null, "village includes its actual instanced vegetation")
    _check(village.get_node_or_null("GPU_Instanced_Rocks") != null, "village includes its actual instanced rocks")

    var valid_brains := true
    for npc in npcs:
        var brain: Variant = npc.get("brain")
        if brain == null or not NPC_ROLES.has(str(npc.get("npc_role"))):
            valid_brains = false
        per_npc_episodes[str(npc.get("npc_id"))] = 0
    _check(valid_brains, "every spawned NPC has an initialized role-specific brain")

    # One million varied decision/feedback experiences distributed evenly across every spawned NPC.
    var reward_total := 0.0
    var state_coverage := {}
    for episode in range(TOTAL_EPISODES):
        var npc_index := episode % npcs.size()
        var npc: Node = npcs[npc_index]
        var brain: Variant = npc.get("brain")
        var role := str(npc.get("npc_role"))
        var scenario_index := rng.randi_range(0, VILLAGE_EVENTS.size() - 1)
        var scenario: Dictionary = VILLAGE_EVENTS[scenario_index]
        var state := str(scenario["state"])
        var actions: Array
        var target := str(scenario["target"])
        var decision: Dictionary
        if role == "village_family":
            actions = FAMILY_ACTIONS
            decision = brain.decide(scenario["context"])
            target = str(decision["action"])
        elif role == "elite_commander":
            actions = COMMANDER_ACTIONS
            var morale := rng.randf_range(0.0, 1.0)
            var context := {
                "squad_morale": morale,
                "squad_spread": rng.randf() < 0.35,
                "supplies_low": rng.randf() < 0.2
            }
            decision = brain.decide(context)
            target = str(decision["action"])
            state = "commander_m%.1f_s%d_f%d" % [morale, int(context["squad_spread"]), int(context["supplies_low"])]
        else:
            actions = KNIGHT_ACTIONS
            var distance := rng.randf_range(0.0, 30.0)
            decision = brain.decide({"commander_visible":true, "commander_distance":distance})
            target = str(decision["action"])
            state = "knight_commander_far" if distance > 5.0 else "knight_commander_near"
        var chosen: String = brain.choose_gameplay_action(state, actions, str(actions[0]), 0.12)
        var reward := 1.0 if chosen == target else -0.35
        brain.observe_gameplay(state, chosen, reward, state, false)
        reward_total += reward
        state_coverage[state] = int(state_coverage.get(state, 0)) + 1
        per_npc_episodes[str(npc.get("npc_id"))] = int(per_npc_episodes[str(npc.get("npc_id"))]) + 1

    var episode_sum := 0
    var every_npc_trained := true
    for npc in npcs:
        var npc_id := str(npc.get("npc_id"))
        var count := int(per_npc_episodes[npc_id])
        episode_sum += count
        var brain: Variant = npc.get("brain")
        if count <= 0 or int(brain.experience_points) < count:
            every_npc_trained = false
    _check(episode_sum == TOTAL_EPISODES, "exactly one million varied learning episodes were distributed")
    _check(every_npc_trained, "every village NPC received independent training experiences")
    _check(state_coverage.size() >= 8, "training covered multiple role-specific and randomized world states")
    var mean_reward := reward_total / float(TOTAL_EPISODES)
    _check(mean_reward > 0.65, "epsilon-greedy NPC training improves reward beyond random action selection")

    var policy_checks := 0
    var policy_correct := 0
    for npc in npcs:
        var brain: Variant = npc.get("brain")
        var role := str(npc.get("npc_role"))
        if role == "village_family":
            for scenario in VILLAGE_EVENTS:
                var state := str(scenario["state"])
                var expected := str(brain.decide(scenario["context"])["action"])
                var learned: String = brain.choose_gameplay_action(state, FAMILY_ACTIONS, str(FAMILY_ACTIONS[0]))
                policy_checks += 1
                if learned == expected:
                    policy_correct += 1
        elif role == "elite_commander":
            var commander_cases := [
                {"morale":0.2, "spread":false, "supplies":false, "target":"rally_squad"},
                {"morale":0.8, "spread":true, "supplies":false, "target":"regroup_squad"},
                {"morale":0.8, "spread":false, "supplies":true, "target":"return_to_camp"},
                {"morale":0.8, "spread":false, "supplies":false, "target":"patrol_home"}
            ]
            for scenario in commander_cases:
                var state := "commander_m%.1f_s%d_f%d" % [float(scenario["morale"]), int(scenario["spread"]), int(scenario["supplies"])]
                var context := {"squad_morale":scenario["morale"], "squad_spread":scenario["spread"], "supplies_low":scenario["supplies"]}
                var expected := str(brain.decide(context)["action"])
                var learned: String = brain.choose_gameplay_action(state, COMMANDER_ACTIONS, str(COMMANDER_ACTIONS[0]))
                policy_checks += 1
                if learned == expected:
                    policy_correct += 1
        else:
            for distance in [3.0, 15.0]:
                var state := "knight_commander_far" if distance > 5.0 else "knight_commander_near"
                var expected := str(brain.decide({"commander_visible":true, "commander_distance":distance})["action"])
                var learned: String = brain.choose_gameplay_action(state, KNIGHT_ACTIONS, str(KNIGHT_ACTIONS[0]))
                policy_checks += 1
                if learned == expected:
                    policy_correct += 1
    _check(policy_checks >= 20 and policy_correct == policy_checks, "every NPC role selects the learned best action for representative village scenarios")

    # Exercise each NPC's real PhysicsDirectSpaceState perception in the generated village.
    var world_state_count := 0
    for trial in range(PERCEPTION_TRIALS):
        var npc: Node3D = npcs[trial % npcs.size()]
        var angle := rng.randf_range(-PI, PI)
        var direction := Vector3.FORWARD.rotated(Vector3.UP, angle)
        var perception: Dictionary = npc.call("_sense_navigation", direction)
        if perception.has("forward") and perception.has("left") and perception.has("right"):
            world_state_count += 1
    _check(world_state_count == PERCEPTION_TRIALS, "all NPCs completed one thousand live 3D perception probes")

    var finite_q_values := true
    var learned_entries := 0
    for npc in npcs:
        var brain: Variant = npc.get("brain")
        for key in brain.gameplay_q:
            var q := float(brain.gameplay_q[key])
            if is_nan(q) or is_inf(q):
                finite_q_values = false
            learned_entries += 1
    _check(finite_q_values and learned_entries > 0, "all learned Q-values remain finite after the million-episode run")

    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
    var report := FileAccess.open("res://build/npc_village_million_report.json", FileAccess.WRITE)
    var report_data := {
        "test":"nexora_full_village_npc_training",
        "seed":20261230,
        "training_episodes":TOTAL_EPISODES,
        "perception_trials":PERCEPTION_TRIALS,
        "npc_count":npcs.size(),
        "building_count":buildings.size(),
        "state_coverage":state_coverage.size(),
        "q_entries":learned_entries,
        "mean_training_reward":mean_reward,
        "policy_checks":policy_checks,
        "policy_correct":policy_correct,
        "per_npc_episodes":per_npc_episodes,
        "checks":checks,
        "failures":failures,
        "renderer":"headless_Godot_physics_and_gameplay_logic_not_visual_device_test"
    }
    if report != null:
        report.store_string(JSON.stringify(report_data, "\t"))
        report.close()
    _check(report != null, "million-episode village report was written")
    print("NEXORA VILLAGE NPC TRAINING: %d episodes, %d NPCs, %d buildings, %d perception probes, %d checks, %d failures" % [TOTAL_EPISODES, npcs.size(), buildings.size(), PERCEPTION_TRIALS, checks, failures])
    village.queue_free()
    await process_frame
    quit(1 if failures > 0 else 0)
