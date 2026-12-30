extends RefCounted
class_name NpcBrain

const MAX_SKILL_LEVEL := 2.0
const LEARNING_RATE := 0.18
const DISCOUNT := 0.85
const MEMORY_DIR := "user://npc_memory"

const PROFILES := {
    "common_knight": {
        "display_name": "Рядовой рыцарь", "rank": "Common",
        "discipline": 0.82, "initiative": 0.38, "leadership": 0.12,
        "memory_capacity": 24,
        "description": "Дисциплинированный защитник. Выполняет приказы и держится командира."
    },
    "elite_commander": {
        "display_name": "Элитный командир", "rank": "Elite",
        "discipline": 0.96, "initiative": 0.88, "leadership": 0.95,
        "memory_capacity": 32,
        "description": "Опытный лидер. Следит за отрядом, выбирает маршрут и помогает жителям."
    },
    "village_family": {
        "display_name": "Житель деревни", "rank": "Civilian",
        "discipline": 0.70, "initiative": 0.62, "leadership": 0.30,
        "memory_capacity": 32,
        "description": "Мирный житель. Заботится о семье, соседях, доме и припасах."
    }
}

var role: String
var npc_id := "npc"
var experience_points := 0
var skill_level := 1.0
var morale := 1.0
var trust := 0.5
var mood := "calm"
var memories: Array[Dictionary] = []
var learned_policy: Dictionary = {}
var gameplay_q: Dictionary = {}
var chat_history: Array[Dictionary] = []
var last_state := ""
var hunger := 0.18
var energy := 0.92
var social_need := 0.35
var curiosity := 0.55
var stress := 0.12
var personality := {"sociability":0.5,"curiosity":0.5,"discipline":0.5,"bravery":0.5}
var relationships: Dictionary = {}
var recent_decisions: Array[String] = []
var life_goal := "help_the_village"
var social_cooldown_remaining := 0.0
const SOCIAL_ENCOUNTER_COOLDOWN := 45.0

func initialize_personality() -> void:
    var seed_value: int = absi(hash(npc_id))
    var local_rng := RandomNumberGenerator.new()
    local_rng.seed = seed_value
    personality = {
        "sociability": local_rng.randf_range(0.2, 0.9),
        "curiosity": local_rng.randf_range(0.2, 0.9),
        "discipline": local_rng.randf_range(0.35, 0.98),
        "bravery": local_rng.randf_range(0.2, 0.9)
    }
    var goals_by_role := {
        "village_family": ["support_family", "become_skilled_crafter", "help_neighbors", "explore_the_world"],
        "elite_commander": ["protect_the_village", "earn_respect", "train_the_guard"],
        "common_knight": ["master_combat_training", "protect_companions", "earn_honor"]
    }
    var goals: Array = goals_by_role.get(role, ["help_the_village"])
    life_goal = str(goals[local_rng.randi_range(0, goals.size() - 1)])

func advance_needs(delta: float, is_active: bool = false) -> void:
    var scale := maxf(delta, 0.0)
    social_cooldown_remaining = maxf(0.0, social_cooldown_remaining - scale)
    hunger = clampf(hunger + scale * 0.00042, 0.0, 1.0)
    energy = clampf(energy - scale * (0.00012 if is_active else 0.000035), 0.0, 1.0)
    social_need = clampf(social_need + scale * (0.00016 * (1.1 - float(personality.get("sociability", 0.5)))), 0.0, 1.0)
    curiosity = clampf(curiosity + scale * 0.00008, 0.0, 1.0)
    stress = clampf(stress + scale * (0.00005 if is_active else -0.00003), 0.0, 1.0)

func can_start_social_encounter() -> bool:
    return social_cooldown_remaining <= 0.0

func mark_social_encounter() -> void:
    social_cooldown_remaining = SOCIAL_ENCOUNTER_COOLDOWN

func satisfy_need(need: String, amount: float = 0.2) -> void:
    match need:
        "hunger": hunger = clampf(hunger - amount, 0.0, 1.0)
        "energy": energy = clampf(energy + amount, 0.0, 1.0)
        "social": social_need = clampf(social_need - amount, 0.0, 1.0)
        "curiosity": curiosity = clampf(curiosity - amount, 0.0, 1.0)
        "stress": stress = clampf(stress - amount, 0.0, 1.0)

func update_relationship(other_id: String, delta: float) -> void:
    if other_id.is_empty() or other_id == npc_id:
        return
    var current := float(relationships.get(other_id, 0.0))
    relationships[other_id] = clampf(current + delta, -1.0, 1.0)
    trust = clampf(trust + delta * 0.15, 0.0, 1.0)
    remember("relationship_change", {"other": other_id, "delta": delta})
    save_memory()

func get_relationship(other_id: String) -> float:
    return float(relationships.get(other_id, 0.0))

func choose_autonomous_candidate(candidates: Array) -> Dictionary:
    if candidates.is_empty():
        return {}
    var best_score := -INF
    var best: Dictionary = candidates[0]
    for candidate in candidates:
        if not candidate is Dictionary:
            continue
        var action := str(candidate.get("action", ""))
        var poi_id := str(candidate.get("poi_id", ""))
        var score := 0.15
        match str(candidate.get("need", "")):
            "hunger": score += hunger * 1.8
            "energy": score += (1.0 - energy) * 1.7
            "social": score += social_need * (0.9 + float(personality.get("sociability", 0.5)))
            "curiosity": score += curiosity * (0.8 + float(personality.get("curiosity", 0.5)))
            "duty": score += float(personality.get("discipline", 0.5)) * 0.8
            "calm": score += stress * 0.7
        score += float(candidate.get("personality_bonus", 0.0))
        match life_goal:
            "support_family":
                if poi_id.begins_with("home_") or action == "socialize": score += 0.32
            "become_skilled_crafter":
                if action in ["help_garden", "practice_optional"]: score += 0.38
            "help_neighbors":
                if action in ["socialize", "talk_to_residents", "help_garden"]: score += 0.36
            "explore_the_world":
                if str(candidate.get("need", "")) == "curiosity": score += 0.38
            "protect_the_village":
                if action == "check_watch": score += 0.42
            "train_the_guard", "master_combat_training":
                if action in ["practice_optional", "observe_training"]: score += 0.42
            "protect_companions":
                if action in ["socialize", "check_watch"]: score += 0.30
            "earn_honor", "earn_respect":
                if str(candidate.get("need", "")) == "duty": score += 0.30
        if recent_decisions.size() > 0 and recent_decisions.back() == action:
            score -= 0.55
        score += float(hash(npc_id + "|" + action + "|" + str(experience_points % 17)) % 100) / 1000.0
        if score > best_score:
            best_score = score
            best = candidate
    recent_decisions.append(str(best.get("action", "")))
    while recent_decisions.size() > 5:
        recent_decisions.pop_front()
    return best.duplicate(true)

func _init(p_role: String = "common_knight", p_npc_id: String = "npc") -> void:
    role = p_role if PROFILES.has(p_role) else "common_knight"
    npc_id = p_npc_id
    initialize_personality()

func get_profile() -> Dictionary:
    return PROFILES[role].duplicate(true)

func set_identity(p_npc_id: String) -> void:
    npc_id = p_npc_id
    load_memory()

func set_learned_policy(policy: Dictionary) -> void:
    learned_policy = policy.duplicate(true)

func _trained_action(state: String, fallback: String) -> String:
    return str(learned_policy.get(state, fallback))

func decide(context: Dictionary) -> Dictionary:
    if role == "village_family":
        if bool(context.get("neighbor_needs_help", false)):
            return {"action": "help_neighbor", "reason": "neighbor_needs_help"}
        if bool(context.get("weather_bad", false)):
            return {"action": "seek_shelter", "reason": "weather_bad"}
        if bool(context.get("family_separated", false)):
            return {"action": "regroup_family", "reason": "family_separated"}
        if bool(context.get("supplies_low", false)):
            return {"action": "gather_food", "reason": "supplies_low"}
        return {"action": "return_home", "reason": "daily_routine"}

    if role == "elite_commander":
        if float(context.get("squad_morale", morale)) < 0.35:
            return {"action": "rally_squad", "reason": "morale_low"}
        if bool(context.get("supplies_low", false)):
            return {"action": "return_to_camp", "reason": "supplies_low"}
        if bool(context.get("squad_spread", false)):
            return {"action": "regroup_squad", "reason": "formation_spread"}
        return {"action": "patrol_home", "reason": "area_watch"}

    if not str(context.get("order", "")).is_empty():
        return {"action": "follow_order", "reason": "commander_order"}
    if bool(context.get("commander_visible", false)):
        if float(context.get("commander_distance", 0.0)) > 5.0:
            return {"action": "follow_commander", "reason": "keep_together"}
        return {"action": "guard_post", "reason": "commander_near"}
    return {"action": "guard_post", "reason": "post_secure"}

func observe_gameplay(state: String, action: String, reward: float, next_state: String = "", persist: bool = true) -> void:
    var key := state + "|" + action
    var old_value := float(gameplay_q.get(key, 0.0))
    var next_best := 0.0
    for candidate in gameplay_q.keys():
        if str(candidate).begins_with(next_state + "|"):
            next_best = maxf(next_best, float(gameplay_q[candidate]))
    gameplay_q[key] = old_value + LEARNING_RATE * (reward + DISCOUNT * next_best - old_value)
    experience_points += 1
    skill_level = minf(1.0 + float(experience_points) * 0.002, MAX_SKILL_LEVEL)
    remember("gameplay", {"state": state, "action": action, "reward": reward, "next_state": next_state})
    if persist:
        save_memory()

func choose_gameplay_action(state: String, candidates: Array, fallback: String) -> String:
    var best_action := fallback
    var best_score := -INF
    for candidate in candidates:
        var action := str(candidate)
        var score := float(gameplay_q.get(state + "|" + action, 0.0))
        if score > best_score:
            best_score = score
            best_action = action
    return best_action

func respond_to_player(message: String) -> String:
    var normalized := message.to_lower()
    var answer := ""
    if normalized.contains("привет") or normalized.contains("здравств"):
        answer = "Здравствуй. Рад тебя видеть. Что происходит в деревне?"
    elif normalized.contains("помощ") or normalized.contains("помоги"):
        answer = "Я постараюсь помочь. Скажи, что именно нужно сделать."
    elif normalized.contains("семь") or normalized.contains("дом"):
        answer = "Для меня важны дом и близкие. Я стараюсь держаться рядом с ними."
    elif normalized.contains("работ") or normalized.contains("дела"):
        answer = "Сейчас я занят своими обязанностями. Но могу обсудить, чем помочь."
    elif normalized.contains("спасибо"):
        answer = "Не за что. Я запомню, что ты помог мне."
        trust = minf(1.0, trust + 0.05)
    elif normalized.contains("почему") or normalized.contains("зачем"):
        answer = "Я оцениваю ситуацию и выбираю то, что считаю полезным для жителей."
    else:
        answer = "Я не совсем понял. Расскажи немного подробнее — я постараюсь разобраться."
    chat_history.append({"player": message, "npc": answer})
    if chat_history.size() > 12:
        chat_history.pop_front()
    remember("conversation", {"player": message, "reply": answer})
    save_memory()
    return answer

func record_experience(event_name: String, details: Dictionary = {}) -> void:
    experience_points += 1
    skill_level = minf(1.0 + float(experience_points) * 0.002, MAX_SKILL_LEVEL)
    remember("event", {"name": event_name, "details": details.duplicate(true), "experience": experience_points})
    save_memory()

func remember(key: String, value: Variant) -> void:
    memories.append({"key": key, "value": value})
    var memory_limit: int = int(PROFILES[role]["memory_capacity"])
    while memories.size() > memory_limit:
        memories.pop_front()

func set_morale(value: float) -> void:
    morale = clampf(value, 0.0, 1.0)

func get_memory_snapshot() -> Array[Dictionary]:
    return memories.duplicate(true)

func _memory_file_path() -> String:
    # NPC IDs may come from profiles or saves; encode them before using them as filenames.
    var safe_id := npc_id.to_utf8_buffer().hex_encode()
    return MEMORY_DIR + "/" + safe_id + ".json"

func save_memory() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MEMORY_DIR))
    var file := FileAccess.open(_memory_file_path(), FileAccess.WRITE)
    if file == null:
        push_warning("NPC memory could not be saved for " + npc_id)
        return
    file.store_string(JSON.stringify({
        "npc_id": npc_id, "role": role, "experience_points": experience_points,
        "skill_level": skill_level, "trust": trust, "mood": mood,
        "memories": memories, "gameplay_q": gameplay_q, "chat_history": chat_history,
        "needs": {"hunger": hunger, "energy": energy, "social_need": social_need, "curiosity": curiosity, "stress": stress},
        "personality": personality, "relationships": relationships, "life_goal": life_goal,
        "social_cooldown_remaining": social_cooldown_remaining
    }, "\t"))

func load_memory() -> void:
    var path := _memory_file_path()
    if not FileAccess.file_exists(path):
        return
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not parsed is Dictionary or str(parsed.get("role", "")) != role:
        return
    experience_points = int(parsed.get("experience_points", 0))
    skill_level = float(parsed.get("skill_level", 1.0))
    trust = float(parsed.get("trust", 0.5))
    mood = str(parsed.get("mood", "calm"))
    memories.assign(parsed.get("memories", []))
    gameplay_q = parsed.get("gameplay_q", {})
    chat_history.assign(parsed.get("chat_history", []))
    var saved_needs: Dictionary = parsed.get("needs", {})
    hunger = float(saved_needs.get("hunger", hunger))
    energy = float(saved_needs.get("energy", energy))
    social_need = float(saved_needs.get("social_need", social_need))
    curiosity = float(saved_needs.get("curiosity", curiosity))
    stress = float(saved_needs.get("stress", stress))
    relationships = parsed.get("relationships", {})
    life_goal = str(parsed.get("life_goal", life_goal))
    social_cooldown_remaining = maxf(0.0, float(parsed.get("social_cooldown_remaining", 0.0)))
    var saved_personality: Dictionary = parsed.get("personality", {})
    if not saved_personality.is_empty():
        personality = saved_personality
