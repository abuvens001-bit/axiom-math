extends RefCounted
class_name CardinalModelBridge
# Safe contract for an optional external reasoning model. No network or code execution here.
const ALLOWED_ACTIONS := ["start_event", "spawn_boss", "spawn_npc", "create_location", "modify_terrain"]
const FORBIDDEN_KEYS := ["script", "source_code", "shell", "command", "eval", "execute_code"]

func build_context(snapshot: Dictionary, goals: Array, memory_summary: Dictionary) -> Dictionary:
    var safe_snapshot := {
        "world_tick": int(snapshot.get("world_tick", 0)),
        "population": int(snapshot.get("population", 0)),
        "active_players": int(snapshot.get("active_players", 0)),
        "food_days": float(snapshot.get("food_days", 0.0)),
        "stability": float(snapshot.get("stability", 0.0)),
        "military_power": float(snapshot.get("military_power", 0.0)),
        "defence_power": float(snapshot.get("defence_power", 0.0)),
        "active_major_threats": int(snapshot.get("active_major_threats", 0)),
        "telemetry_quality": str(snapshot.get("telemetry_quality", "partial"))
    }
    var goal_titles: Array[String] = []
    for goal in goals:
        if goal is Dictionary and str(goal.get("status", "active")) == "active":
            goal_titles.append(str(goal.get("title", "")))
    var raw_events: Variant = memory_summary.get("event_history", [])
    var recent_events: Array = raw_events.slice(-12) if raw_events is Array else []
    return {
        "schema_version": 1,
        "world": safe_snapshot,
        "active_goals": goal_titles.slice(0, 6),
        "memory": {
            "difficulty_bias": clampf(float(memory_summary.get("difficulty_bias", 0.0)), -0.15, 0.15),
            "recent_event_ids": recent_events
        },
        "rules": [
            "Propose world-level events only; do not control NPC minds or govern states.",
            "Never request irreversible changes or arbitrary code execution.",
            "Major threats require complete telemetry and an approved readiness policy.",
            "Every major threat needs warning, preparation, a discoverable weakness and counterplay.",
            "Return one JSON object matching the CARDINAL proposal schema."
        ]
    }

func decode_response(raw: String, snapshot: Dictionary, policy: Dictionary) -> Dictionary:
    var parsed: Variant = JSON.parse_string(raw)
    if not parsed is Dictionary:
        return _deny("Model response is not a valid JSON object.")
    return validate_proposal(parsed, snapshot, policy)

func validate_proposal(payload: Dictionary, snapshot: Dictionary, policy: Dictionary) -> Dictionary:
    if int(payload.get("schema_version", 0)) != 1:
        return _deny("Unsupported proposal schema version.")
    for key in FORBIDDEN_KEYS:
        if payload.has(key):
            return _deny("Executable content is forbidden.")
    if bool(payload.get("controls_npc_mind", false)) or bool(payload.get("changes_state_governance", false)):
        return _deny("NPC autonomy and state independence are protected.")
    var title := str(payload.get("title", "")).strip_edges()
    if title.is_empty() or title.length() > 120:
        return _deny("Proposal title is missing or too long.")
    var narrative := str(payload.get("narrative", ""))
    if narrative.length() > 1600:
        return _deny("Proposal narrative exceeds the content limit.")
    var actions: Variant = payload.get("actions", [])
    if not actions is Array or actions.size() > 4:
        return _deny("Proposal must contain no more than four structured actions.")
    var validated: Array[Dictionary] = []
    for action in actions:
        if not action is Dictionary:
            return _deny("Every action must be a structured object.")
        var result := _validate_action(action, snapshot, policy)
        if not bool(result.get("approved", false)):
            return result
        validated.append(result["action"])
    return {"approved": true, "proposal": {"title": title, "narrative": narrative, "actions": validated, "schema_version": 1}}

func _validate_action(action: Dictionary, snapshot: Dictionary, policy: Dictionary) -> Dictionary:
    var kind := str(action.get("type", ""))
    if kind not in ALLOWED_ACTIONS:
        return _deny("Action type is not allow-listed.")
    if bool(action.get("controls_npc_mind", false)) or bool(action.get("changes_state_governance", false)):
        return _deny("NPC autonomy and state independence are protected.")
    var count := int(action.get("count", 1))
    if count < 1 or count > 24:
        return _deny("Action count exceeds limits.")
    var radius := float(action.get("radius", 0.0))
    if radius < 0.0 or radius > 80.0:
        return _deny("Action radius exceeds limits.")
    var threat_level := int(action.get("threat_level", 1))
    if threat_level < 1 or threat_level > 4:
        return _deny("Threat level is outside the supported range.")
    if kind == "spawn_boss" and (not bool(policy.get("allow_major_threat", false)) or str(snapshot.get("telemetry_quality", "partial")) != "complete"):
        return _deny("Major threat is not approved by current world telemetry and policy.")
    return {"approved": true, "action": {"type": kind, "count": count, "radius": radius, "threat_level": threat_level}}
    
func _deny(reason: String) -> Dictionary:
    return {"approved": false, "reason": reason}
