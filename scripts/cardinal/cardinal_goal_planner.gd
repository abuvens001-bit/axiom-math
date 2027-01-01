extends RefCounted
class_name CardinalGoalPlanner
# Long-horizon world-level goals. NPC and state decisions are explicitly out of scope.
const MAX_ACTIVE_GOALS := 6
const ALLOWED_DOMAINS := ["world_integrity", "exploration", "event_arc", "threat_preparation", "recovery"]
var goals: Array[Dictionary] = []
var next_id := 1

func update(snapshot: Dictionary, policy: Dictionary) -> Array[Dictionary]:
    var proposals: Array[Dictionary] = []
    var food_days := float(snapshot.get("food_days", 0.0))
    var stability := float(snapshot.get("stability", 0.5))
    var major_allowed := bool(policy.get("allow_major_threat", false))
    if food_days < 5.0 or stability < 0.35:
        proposals.append(_goal("recovery", "Restore world resilience", 100, "Improve supplies and settlement stability before escalation."))
    else:
        proposals.append(_goal("exploration", "Reveal a new frontier mystery", 35, "Create a discoverable point of interest connected to world history."))
    if major_allowed:
        proposals.append(_goal("threat_preparation", "Prepare a fair major threat arc", 55, "Ensure warning signs, weakness discovery and preparation routes exist."))
    for proposal in proposals:
        if goals.size() >= MAX_ACTIVE_GOALS:
            break
        if not _has_open_goal(str(proposal["domain"])):
            goals.append(proposal)
    return goals.duplicate(true)

func add_goal(domain: String, title: String, priority: int, description: String) -> Dictionary:
    if domain not in ALLOWED_DOMAINS:
        return {"approved": false, "reason": "Goal domain is not permitted."}
    if goals.size() >= MAX_ACTIVE_GOALS:
        return {"approved": false, "reason": "Active goal capacity reached."}
    if _has_open_goal(domain):
        return {"approved": false, "reason": "A goal in this domain is already active."}
    var goal := _goal(domain, title, priority, description)
    goals.append(goal)
    return {"approved": true, "goal": goal.duplicate(true)}

func highest_priority() -> Dictionary:
    if goals.is_empty():
        return {}
    var sorted := goals.duplicate(true)
    sorted.sort_custom(func(a, b): return int(a.get("priority", 0)) > int(b.get("priority", 0)))
    return sorted[0]

func resolve_goal(goal_id: String, success: bool, note: String = "") -> bool:
    for goal in goals:
        if str(goal.get("id", "")) == goal_id and str(goal.get("status", "")) == "active":
            goal["status"] = "completed" if success else "abandoned"
            goal["resolution"] = note
            return true
    return false

func export_state() -> Dictionary:
    return {"version": 1, "next_id": next_id, "goals": goals.duplicate(true)}

func import_state(data: Dictionary) -> void:
    if int(data.get("version", 0)) != 1:
        return
    next_id = maxi(1, int(data.get("next_id", 1)))
    goals.clear()
    for item in data.get("goals", []):
        if item is Dictionary and str(item.get("domain", "")) in ALLOWED_DOMAINS:
            goals.append(item.duplicate(true))
    while goals.size() > MAX_ACTIVE_GOALS:
        goals.pop_front()

func _goal(domain: String, title: String, priority: int, description: String) -> Dictionary:
    var result := {"id": "cardinal_goal_%d" % next_id, "domain": domain, "title": title,
        "priority": clampi(priority, 0, 100), "description": description, "status": "active"}
    next_id += 1
    return result

func _has_open_goal(domain: String) -> bool:
    return goals.any(func(goal): return str(goal.get("domain", "")) == domain and str(goal.get("status", "")) == "active")
