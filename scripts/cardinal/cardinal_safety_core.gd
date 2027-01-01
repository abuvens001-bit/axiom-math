extends RefCounted
class_name CardinalSafetyCore
# Preflight and rollback journal. It does not mutate game state or execute actions.
const MAX_JOURNAL := 48
const MAX_CHANGE_FOOTPRINT := 250.0
var journal: Array[Dictionary] = []

func preflight(action: Dictionary, snapshot: Dictionary, validation: Dictionary) -> Dictionary:
    if not bool(validation.get("approved", false)):
        return _deny("Action-gate approval is required.")
    if not bool(snapshot.get("valid", true)):
        return _deny("World telemetry is invalid.")
    if bool(action.get("irreversible", false)) or bool(action.get("delete_world", false)):
        return _deny("Irreversible world changes are forbidden.")
    var impact := str(action.get("impact", "local"))
    if impact not in ["local", "regional"]:
        return _deny("Global world edits require a separate reviewed migration.")
    if impact == "regional" and str(snapshot.get("telemetry_quality", "partial")) != "complete":
        return _deny("Regional edits require complete world telemetry.")
    var radius := float(action.get("radius", 0.0))
    if radius < 0.0 or radius > MAX_CHANGE_FOOTPRINT:
        return _deny("Change footprint exceeds the safety limit.")
    if bool(action.get("controls_npc_mind", false)) or bool(action.get("changes_state_governance", false)):
        return _deny("NPC autonomy and state independence are protected.")
    return {"approved": true, "reason": "Preflight passed; snapshot and rollback token are still required before execution."}

func open_transaction(change_id: String, before_state: Dictionary, impact: String) -> Dictionary:
    if change_id.is_empty() or before_state.is_empty():
        return _deny("A transaction ID and non-empty recovery snapshot are required.")
    if impact not in ["local", "regional"]:
        return _deny("Unsupported transaction impact.")
    if journal.any(func(item): return str(item.get("id", "")) == change_id):
        return _deny("Transaction ID already exists.")
    var entry := {"id": change_id, "before_state": before_state.duplicate(true), "impact": impact, "status": "prepared"}
    journal.append(entry)
    while journal.size() > MAX_JOURNAL:
        journal.pop_front()
    return {"approved": true, "rollback_token": change_id}

func mark_applied(change_id: String) -> bool:
    for entry in journal:
        if str(entry.get("id", "")) == change_id and str(entry.get("status", "")) == "prepared":
            entry["status"] = "applied"
            return true
    return false

func rollback(change_id: String) -> Dictionary:
    for entry in journal:
        if str(entry.get("id", "")) == change_id and str(entry.get("status", "")) in ["prepared", "applied"]:
            entry["status"] = "rolled_back"
            return {"approved": true, "restore_state": entry["before_state"].duplicate(true)}
    return _deny("No recoverable transaction exists for this ID.")

func export_state() -> Dictionary:
    return {"version": 1, "journal": journal.duplicate(true)}

func import_state(data: Dictionary) -> void:
    if int(data.get("version", 0)) != 1:
        return
    journal.clear()
    for entry in data.get("journal", []):
        if entry is Dictionary:
            journal.append(entry.duplicate(true))
    while journal.size() > MAX_JOURNAL:
        journal.pop_front()

func _deny(reason: String) -> Dictionary:
    return {"approved": false, "reason": reason}
