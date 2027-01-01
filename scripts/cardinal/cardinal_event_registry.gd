extends RefCounted
class_name CardinalEventRegistry
# Deterministic lifecycle manager for CARDINAL event specs; no game-world side effects.
const MAX_ACTIVE_EVENTS := 4
const MAX_HISTORY := 96
var active: Dictionary = {}
var history: Array[Dictionary] = []

func register_event(spec: Dictionary) -> Dictionary:
    var event_id := str(spec.get("id", ""))
    if event_id.is_empty():
        return _deny("Event ID is required.")
    if active.has(event_id) or _was_recorded(event_id):
        return _deny("Duplicate event ID.")
    if active.size() >= MAX_ACTIVE_EVENTS:
        return _deny("Active event capacity reached.")
    var major := bool(spec.get("major_threat", false))
    if major:
        for existing in active.values():
            if bool(existing.get("major_threat", false)):
                return _deny("A major threat is already active.")
    var stages: Array = spec.get("stages", [])
    if stages.is_empty() or stages.size() > 8:
        return _deny("Event must contain between one and eight stages.")
    var event := {
        "id": event_id,
        "title": str(spec.get("title", "Untitled event")),
        "major_threat": major,
        "stages": stages.duplicate(true),
        "stage_index": 0,
        "stage_elapsed": 0,
        "status": "active",
        "created_tick": int(spec.get("created_tick", 0)),
        "counterplay": str(spec.get("counterplay", "")),
        "failure_consequence": str(spec.get("failure_consequence", "Temporary setback only."))
    }
    active[event_id] = event
    return {"approved": true, "event": event.duplicate(true)}

func advance(world_ticks: int = 1) -> Array[Dictionary]:
    var transitions: Array[Dictionary] = []
    var elapsed := maxi(0, world_ticks)
    if elapsed == 0:
        return transitions
    for event_id in active.keys():
        var event: Dictionary = active[event_id]
        event["stage_elapsed"] = int(event["stage_elapsed"]) + elapsed
        var stage: Dictionary = event["stages"][int(event["stage_index"])]
        var duration := maxi(1, int(stage.get("duration_ticks", 1)))
        while int(event["stage_elapsed"]) >= duration and event["status"] == "active":
            event["stage_elapsed"] = int(event["stage_elapsed"]) - duration
            event["stage_index"] = int(event["stage_index"]) + 1
            if int(event["stage_index"]) >= event["stages"].size():
                event["status"] = "awaiting_resolution"
                transitions.append({"id": event_id, "status": "awaiting_resolution"})
                break
            stage = event["stages"][int(event["stage_index"])]
            duration = maxi(1, int(stage.get("duration_ticks", 1)))
            transitions.append({"id": event_id, "status": "stage_changed", "stage_index": event["stage_index"]})
        active[event_id] = event
    return transitions

func resolve(event_id: String, success: bool, outcome: Dictionary = {}) -> bool:
    if not active.has(event_id):
        return false
    var event: Dictionary = active[event_id]
    event["status"] = "completed" if success else "failed"
    event["outcome"] = outcome.duplicate(true)
    history.append(event.duplicate(true))
    while history.size() > MAX_HISTORY:
        history.pop_front()
    active.erase(event_id)
    return true

func cancel(event_id: String, reason: String) -> bool:
    if not active.has(event_id):
        return false
    return resolve(event_id, false, {"cancel_reason": reason, "safe_cancel": true})

func export_state() -> Dictionary:
    return {"version": 1, "active": active.duplicate(true), "history": history.duplicate(true)}

func import_state(data: Dictionary) -> void:
    if int(data.get("version", 0)) != 1:
        return
    active.clear()
    var loaded_active: Variant = data.get("active", {})
    if loaded_active is Dictionary:
        for key in loaded_active:
            var item: Variant = loaded_active[key]
            if item is Dictionary and active.size() < MAX_ACTIVE_EVENTS:
                active[str(key)] = item.duplicate(true)
    history.clear()
    var loaded_history: Variant = data.get("history", [])
    if loaded_history is Array:
        for item in loaded_history:
            if item is Dictionary:
                history.append(item.duplicate(true))
    while history.size() > MAX_HISTORY:
        history.pop_front()

func _was_recorded(event_id: String) -> bool:
    return history.any(func(item): return str(item.get("id", "")) == event_id)

func _deny(reason: String) -> Dictionary:
    return {"approved": false, "reason": reason}
