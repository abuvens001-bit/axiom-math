extends RefCounted
class_name CardinalMemory
# Bounded, serializable outcome memory. This is online policy adaptation, not neural training.
const MAX_RECORDS := 128
const MAX_EVENT_HISTORY := 48
var records: Array[Dictionary] = []
var event_history: Array[String] = []
var difficulty_bias := 0.0

func remember_event(event_id: String) -> bool:
    if event_id.is_empty() or event_history.has(event_id):
        return false
    event_history.append(event_id)
    while event_history.size() > MAX_EVENT_HISTORY:
        event_history.pop_front()
    return true

func has_seen_event(event_id: String) -> bool:
    return event_history.has(event_id)

func observe_outcome(event_id: String, outcome: Dictionary) -> void:
    var success := clampf(float(outcome.get("player_success", 0.5)), 0.0, 1.0)
    var disruption := clampf(float(outcome.get("world_disruption", 0.0)), 0.0, 1.0)
    var enjoyment := clampf(float(outcome.get("engagement", 0.5)), 0.0, 1.0)
    records.append({"event_id": event_id, "player_success": success, "world_disruption": disruption, "engagement": enjoyment})
    while records.size() > MAX_RECORDS:
        records.pop_front()
    var adjustment := (0.5 - success) * 0.04 + (enjoyment - 0.5) * 0.02 - disruption * 0.03
    difficulty_bias = clampf(difficulty_bias + adjustment, -0.15, 0.15)

func export_state() -> Dictionary:
    return {"records": records.duplicate(true), "event_history": event_history.duplicate(), "difficulty_bias": difficulty_bias}

func import_state(data: Dictionary) -> void:
    records.clear()
    for item in data.get("records", []):
        if item is Dictionary:
            records.append(item.duplicate(true))
    while records.size() > MAX_RECORDS:
        records.pop_front()
    event_history.clear()
    for item in data.get("event_history", []):
        var event_id := str(item)
        if not event_id.is_empty() and not event_history.has(event_id):
            event_history.append(event_id)
    while event_history.size() > MAX_EVENT_HISTORY:
        event_history.pop_front()
    difficulty_bias = clampf(float(data.get("difficulty_bias", 0.0)), -0.15, 0.15)
