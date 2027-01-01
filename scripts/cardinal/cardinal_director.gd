extends RefCounted
class_name CardinalDirector
# CARDINAL Model C foundation: observe -> plan -> validate -> learn.
# World changes are proposals only; a game-owned adapter must execute them.
const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const Memory = preload("res://scripts/cardinal/cardinal_memory.gd")
const Gate = preload("res://scripts/cardinal/cardinal_action_gate.gd")
var memory = Memory.new()
var sequence := 0

func observe(snapshot: Dictionary) -> Dictionary:
    return {"world_tick": int(snapshot.get("world_tick", 0)),
        "population": maxi(0, int(snapshot.get("population", 0))),
        "active_players": maxi(0, int(snapshot.get("active_players", 0))),
        "active_major_threats": maxi(0, int(snapshot.get("active_major_threats", 0))),
        "policy": Policy.assess(snapshot, {"difficulty_bias": memory.difficulty_bias})}

func create_plan(snapshot: Dictionary) -> Dictionary:
    var observation := observe(snapshot)
    var policy: Dictionary = observation["policy"]
    var candidates := _candidate_actions(snapshot, policy)
    for candidate in candidates:
        var event_id := str(candidate.get("event_id", ""))
        if not event_id.is_empty() and memory.has_seen_event(event_id):
            continue
        var check: Dictionary = Gate.validate(candidate, snapshot, policy)
        if check["approved"]:
            if not event_id.is_empty():
                memory.remember_event(event_id)
            sequence += 1
            return {"plan_id": "cardinal-%d" % sequence, "observation": observation,
                "action": candidate, "validation": check, "status": "proposed"}
    return {"plan_id": "cardinal-%d" % (sequence + 1), "observation": observation, "action": {},
        "validation": {"approved": false, "reason": "No safe, useful action is currently available."}, "status": "standby"}

func record_outcome(event_id: String, outcome: Dictionary) -> void:
    memory.observe_outcome(event_id, outcome)

func export_state() -> Dictionary:
    return {"version": 1, "sequence": sequence, "memory": memory.export_state()}

func import_state(data: Dictionary) -> void:
    if int(data.get("version", 0)) != 1:
        return
    sequence = maxi(0, int(data.get("sequence", 0)))
    memory.import_state(data.get("memory", {}))

func _candidate_actions(snapshot: Dictionary, policy: Dictionary) -> Array[Dictionary]:
    var candidates: Array[Dictionary] = []
    var active_major := int(snapshot.get("active_major_threats", 0))
    var food_days := float(snapshot.get("food_days", 0.0))
    var stability := float(snapshot.get("stability", 0.5))
    var world_tick := int(snapshot.get("world_tick", 0))
    if active_major == 0 and bool(policy["allow_major_threat"]):
        candidates.append({"type": "spawn_boss", "event_id": "ancient_wake_%d" % int(world_tick / 1000),
            "count": 1, "threat_level": int(policy["target_level"]), "lore_seed": world_tick * 7919})
    if food_days < 5.0 or stability < 0.35:
        candidates.append({"type": "start_event", "event_id": "recovery_%d" % int(world_tick / 240),
            "event_kind": "recovery_opportunity", "count": 1})
    if candidates.is_empty() and world_tick > 0 and world_tick % 120 == 0:
        candidates.append({"type": "start_event", "event_id": "discovery_%d" % int(world_tick / 120),
            "event_kind": "exploration_discovery", "count": 1})
    return candidates
