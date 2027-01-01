extends SceneTree
const Admin = preload("res://scripts/cardinal/cardinal_world_admin.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var admin = Admin.new()
    var weak_snapshot := {"valid": true, "telemetry_quality": "partial", "active_major_threats": 0,
        "food_days": 1.0, "stability": 0.1, "recent_losses_ratio": 0.8}
    var boss_action := {"type": "spawn_boss", "count": 1}
    var blocked: Dictionary = admin.execute(Node3D.new(), boss_action, weak_snapshot, {"allow_major_threat": false})
    _check(not bool(blocked["approved"]), "world admin cannot bypass threat policy")
    var unknown: Dictionary = admin.execute(Node3D.new(), {"type": "run_script"}, weak_snapshot, {})
    _check(not bool(unknown["approved"]), "world admin rejects arbitrary actions")
    var mind_control: Dictionary = admin.execute(Node3D.new(), {"type": "spawn_npc", "specification": {"controls_npc_mind": true}}, weak_snapshot, {})
    _check(not bool(mind_control["approved"]), "world admin rejects nested NPC mind-control instructions")
    var city: Dictionary = admin.execute(Node3D.new(), {"type": "create_location", "specification": {"valid": true, "kind": "city", "footprint_radius": 30.0}}, weak_snapshot, {})
    _check(not bool(city["approved"]), "city creation is blocked when telemetry is incomplete")
    var malformed: Dictionary = admin.execute(Node3D.new(), {"type": "start_event", "specification": "unstructured"}, weak_snapshot, {})
    _check(not bool(malformed["approved"]), "world admin rejects malformed action specifications")
    var no_world: Dictionary = admin.execute(null, {"type": "start_event"}, weak_snapshot, {})
    _check(not bool(no_world["approved"]), "world admin rejects missing world")
    _check(not bool(admin.rollback_action(null, "spawn_npc", "npc-1")["approved"]), "rollback rejects missing world")
    _check(not bool(admin.rollback_action(Node3D.new(), "spawn_boss", "boss-1")["approved"]), "rollback rejects unsupported action types")
    var event_pending: Dictionary = admin.execute(Node3D.new(), {"type": "start_event", "count": 1}, weak_snapshot, {})
    _check(not bool(event_pending["approved"]) and event_pending.get("status", "") == "adapter_pending", "unimplemented event execution is reported honestly")
    print("CARDINAL WORLD ADMIN TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
