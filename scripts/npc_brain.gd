extends RefCounted
class_name NpcBrain

const MAX_SKILL_LEVEL := 2.0

const PROFILES := {
    "common_knight": {
        "display_name": "Рядовой рыцарь",
        "rank": "Common",
        "discipline": 0.82,
        "initiative": 0.38,
        "leadership": 0.12,
        "memory_capacity": 12,
        "description": "Дисциплинированный защитник. Выполняет приказы и держится командира."
    },
    "elite_commander": {
        "display_name": "Элитный командир",
        "rank": "Elite",
        "discipline": 0.96,
        "initiative": 0.88,
        "leadership": 0.95,
        "memory_capacity": 20,
        "description": "Опытный лидер. Следит за отрядом, выбирает маршрут патруля и отдаёт защитные приказы."
    },
    "village_family": {
        "display_name": "Семья жителей",
        "rank": "Civilian",
        "discipline": 0.70,
        "initiative": 0.62,
        "leadership": 0.30,
        "memory_capacity": 16,
        "description": "Мирная семья жителей. Держится вместе, возвращается домой, собирает припасы и помогает соседям."
    }
}

var role: String
var experience_points := 0
var skill_level := 1.0
var morale := 1.0
var memories: Array[Dictionary] = []
var learned_policy: Dictionary = {}

func _init(p_role: String = "common_knight") -> void:
    role = p_role if PROFILES.has(p_role) else "common_knight"

func get_profile() -> Dictionary:
    return PROFILES[role].duplicate(true)

func set_learned_policy(policy: Dictionary) -> void:
    learned_policy = policy.duplicate(true)

func _trained_action(state: String, fallback: String) -> String:
    return str(learned_policy.get(state, fallback))

func decide(context: Dictionary) -> Dictionary:
    if role == "village_family":
        if bool(context.get("neighbor_needs_help", false)):
            return {"action": _trained_action("neighbor_needs_help", "help_neighbor"), "reason": "neighbor_needs_help"}
        if bool(context.get("weather_bad", false)):
            return {"action": _trained_action("weather_bad", "seek_shelter"), "reason": "weather_bad"}
        if bool(context.get("family_separated", false)):
            return {"action": _trained_action("family_separated", "regroup_family"), "reason": "family_separated"}
        if bool(context.get("supplies_low", false)):
            return {"action": _trained_action("supplies_low", "gather_food"), "reason": "supplies_low"}
        return {"action": _trained_action("daily_routine", "return_home"), "reason": "daily_routine"}

    if role == "elite_commander":
        if float(context.get("squad_morale", morale)) < 0.35:
            return {"action": _trained_action("morale_low", "rally_squad"), "reason": "morale_low"}
        if bool(context.get("supplies_low", false)):
            return {"action": _trained_action("supplies_low", "return_to_camp"), "reason": "supplies_low"}
        if bool(context.get("squad_spread", false)):
            return {"action": _trained_action("squad_spread", "regroup_squad"), "reason": "formation_spread"}
        return {"action": _trained_action("stable_area", "patrol_home"), "reason": "area_watch"}

    if not str(context.get("order", "")).is_empty():
        return {"action": _trained_action("order_pending", "follow_order"), "reason": "commander_order"}
    if bool(context.get("commander_visible", false)):
        var distance := float(context.get("commander_distance", 0.0))
        if distance > 5.0:
            return {"action": _trained_action("commander_far", "follow_commander"), "reason": "keep_together"}
        return {"action": _trained_action("commander_near", "guard_post"), "reason": "commander_near"}
    return {"action": _trained_action("post_watch", "guard_post"), "reason": "post_secure"}

func record_experience(event_name: String, details: Dictionary = {}) -> void:
    experience_points += 1
    skill_level = minf(1.0 + float(experience_points) * 0.02, MAX_SKILL_LEVEL)
    remember("event", {
        "name": event_name,
        "details": details.duplicate(true),
        "experience": experience_points
    })

func remember(key: String, value: Variant) -> void:
    memories.append({"key": key, "value": value})
    var memory_limit: int = int(PROFILES[role]["memory_capacity"])
    while memories.size() > memory_limit:
        memories.pop_front()

func set_morale(value: float) -> void:
    morale = clampf(value, 0.0, 1.0)

func get_memory_snapshot() -> Array[Dictionary]:
    return memories.duplicate(true)
