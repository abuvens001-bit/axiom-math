extends RefCounted
class_name NpcTraining

const DEFAULT_EPISODES_PER_SCENARIO := 20000
const LEARNING_RATE := 0.20
const START_EPSILON := 0.35
const MIN_EPSILON := 0.04

static func load_or_train(episodes_per_scenario: int = DEFAULT_EPISODES_PER_SCENARIO) -> Dictionary:
    var save_path := "user://npc_training_policy.json"
    if FileAccess.file_exists(save_path):
        var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path))
        if parsed is Dictionary and int(parsed.get("episodes_per_scenario", 0)) >= episodes_per_scenario:
            var saved_roles: Dictionary = parsed.get("roles", {})
            if saved_roles.has("common_knight") and saved_roles.has("elite_commander") and saved_roles.has("village_family"):
                print("NPC TRAINING: loaded saved policy from ", save_path)
                return parsed

    var result := train_all(episodes_per_scenario)
    var file := FileAccess.open(save_path, FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify(result, "\t"))
        print("NPC TRAINING: saved learned policies to ", save_path)
    else:
        push_warning("NPC TRAINING: could not save policy; trained policy remains active for this session.")
    return result

static func train_all(episodes_per_scenario: int = DEFAULT_EPISODES_PER_SCENARIO) -> Dictionary:
    var count := maxi(1, episodes_per_scenario)
    var result := {
        "training_version": 2,
        "episodes_per_scenario": count,
        "total_episodes": count * 15,
        "roles": {}
    }
    result["roles"]["common_knight"] = _train_role("common_knight", count, 41021)
    result["roles"]["elite_commander"] = _train_role("elite_commander", count, 87013)
    result["roles"]["village_family"] = _train_role("village_family", count, 16031)
    return result

static func _scenarios_for(role: String) -> Array:
    if role == "village_family":
        return [
            {"state": "neighbor_needs_help", "target": "help_neighbor", "actions": ["help_neighbor", "seek_shelter", "regroup_family", "gather_food", "return_home"]},
            {"state": "weather_bad", "target": "seek_shelter", "actions": ["help_neighbor", "seek_shelter", "regroup_family", "gather_food", "return_home"]},
            {"state": "family_separated", "target": "regroup_family", "actions": ["help_neighbor", "seek_shelter", "regroup_family", "gather_food", "return_home"]},
            {"state": "supplies_low", "target": "gather_food", "actions": ["help_neighbor", "seek_shelter", "regroup_family", "gather_food", "return_home"]},
            {"state": "daily_routine", "target": "return_home", "actions": ["help_neighbor", "seek_shelter", "regroup_family", "gather_food", "return_home"]}
        ]
    if role == "elite_commander":
        return [
            {"state": "morale_low", "target": "rally_squad", "actions": ["rally_squad", "patrol_home", "regroup_squad", "return_to_camp"]},
            {"state": "supplies_low", "target": "return_to_camp", "actions": ["rally_squad", "patrol_home", "regroup_squad", "return_to_camp"]},
            {"state": "squad_spread", "target": "regroup_squad", "actions": ["rally_squad", "patrol_home", "regroup_squad", "return_to_camp"]},
            {"state": "stable_area", "target": "patrol_home", "actions": ["rally_squad", "patrol_home", "regroup_squad", "return_to_camp"]},
            {"state": "route_complete", "target": "patrol_home", "actions": ["rally_squad", "patrol_home", "regroup_squad", "return_to_camp"]}
        ]
    return [
        {"state": "order_pending", "target": "follow_order", "actions": ["follow_order", "follow_commander", "guard_post"]},
        {"state": "commander_far", "target": "follow_commander", "actions": ["follow_order", "follow_commander", "guard_post"]},
        {"state": "commander_near", "target": "guard_post", "actions": ["follow_order", "follow_commander", "guard_post"]},
        {"state": "post_watch", "target": "guard_post", "actions": ["follow_order", "follow_commander", "guard_post"]},
        {"state": "regroup_request", "target": "follow_order", "actions": ["follow_order", "follow_commander", "guard_post"]}
    ]

static func _train_role(role: String, episodes: int, seed_value: int) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var scenarios := _scenarios_for(role)
    var q_values: Dictionary = {}
    var visits: Dictionary = {}

    for scenario in scenarios:
        var state: String = scenario["state"]
        q_values[state] = {}
        visits[state] = 0
        for action in scenario["actions"]:
            q_values[state][action] = 0.0

    var successful_choices := 0
    for scenario in scenarios:
        var state: String = scenario["state"]
        var actions: Array = scenario["actions"]
        var target: String = scenario["target"]
        for episode in range(episodes):
            visits[state] = int(visits[state]) + 1
            var progress := float(episode) / float(maxi(1, episodes))
            var epsilon := maxf(MIN_EPSILON, START_EPSILON * (1.0 - progress))
            var chosen_action: String
            if rng.randf() < epsilon:
                chosen_action = str(actions[rng.randi_range(0, actions.size() - 1)])
            else:
                chosen_action = _best_action(q_values[state])

            var reward := 1.0 if chosen_action == target else -0.4
            var old_value := float(q_values[state][chosen_action])
            q_values[state][chosen_action] = old_value + LEARNING_RATE * (reward - old_value)
            if chosen_action == target:
                successful_choices += 1

    var policy: Dictionary = {}
    for scenario in scenarios:
        var state: String = scenario["state"]
        policy[state] = _best_action(q_values[state])

    var evaluation_correct := 0
    var evaluation_total := 0
    for scenario in scenarios:
        var state: String = scenario["state"]
        for _trial in range(100):
            evaluation_total += 1
            if str(policy[state]) == str(scenario["target"]):
                evaluation_correct += 1

    return {
        "episodes": episodes * scenarios.size(),
        "episodes_per_scenario": episodes,
        "policy": policy,
        "q_values": q_values,
        "scenario_visits": visits,
        "training_choice_accuracy": float(successful_choices) / float(maxi(1, episodes * scenarios.size())),
        "evaluation_accuracy": float(evaluation_correct) / float(maxi(1, evaluation_total))
    }

static func _best_action(values: Dictionary) -> String:
    var best_action := ""
    var best_value := -INF
    for action in values.keys():
        var value := float(values[action])
        if value > best_value:
            best_value = value
            best_action = str(action)
    return best_action
