extends SceneTree
const Bridge = preload("res://scripts/cardinal/cardinal_model_bridge.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var bridge = Bridge.new()
    var snapshot := {"world_tick": 8, "population": 20, "active_players": 2, "food_days": 12.0,
        "stability": 0.8, "military_power": 10.0, "defence_power": 8.0,
        "active_major_threats": 0, "telemetry_quality": "partial"}
    var context: Dictionary = bridge.build_context(snapshot, [{"title": "Protect the frontier", "status": "active"}], {"difficulty_bias": 0.1})
    _check(int(context["schema_version"]) == 1 and context["active_goals"].size() == 1, "model context uses a bounded structured schema")
    var valid := {"schema_version": 1, "title": "A New Discovery", "narrative": "A strange marker is found beyond the ridge.",
        "actions": [{"type": "start_event", "count": 1, "threat_level": 1}]}
    _check(bool(bridge.validate_proposal(valid, snapshot, {})["approved"]), "valid structured proposal is accepted")
    _check(not bool(bridge.decode_response("not-json", snapshot, {})["approved"]), "malformed JSON is rejected")
    var forbidden := valid.duplicate(true)
    forbidden["script"] = "print('unsafe')"
    _check(not bool(bridge.validate_proposal(forbidden, snapshot, {})["approved"]), "executable content is rejected")
    var mind := valid.duplicate(true)
    mind["controls_npc_mind"] = true
    _check(not bool(bridge.validate_proposal(mind, snapshot, {})["approved"]), "NPC mind-control request is rejected")
    var boss := valid.duplicate(true)
    boss["actions"] = [{"type": "spawn_boss", "threat_level": 4}]
    _check(not bool(bridge.validate_proposal(boss, snapshot, {"allow_major_threat": true})["approved"]), "major boss is rejected with partial telemetry")
    var huge := valid.duplicate(true)
    huge["actions"] = [{"type": "modify_terrain", "radius": 900.0}]
    _check(not bool(bridge.validate_proposal(huge, snapshot, {})["approved"]), "oversized terrain action is rejected")
    print("CARDINAL MODEL BRIDGE TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
