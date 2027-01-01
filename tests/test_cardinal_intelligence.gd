extends SceneTree
const Observer = preload("res://scripts/cardinal/cardinal_world_observer.gd")
const Events = preload("res://scripts/cardinal/cardinal_event_intelligence.gd")
const Threats = preload("res://scripts/cardinal/cardinal_threat_director.gd")
const Bosses = preload("res://scripts/cardinal/cardinal_boss_designer.gd")
const Memory = preload("res://scripts/cardinal/cardinal_memory.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var observer = Observer.new()
    var invalid: Dictionary = observer.capture(null)
    _check(not bool(invalid.get("valid", true)), "observer safely rejects a missing world")
    var memory = Memory.new()
    var events = Events.new()
    var weak := {"world_tick": 2, "active_players": 1, "population": 6, "military_power": 0.0,
        "defence_power": 0.0, "food_days": 1.0, "stability": 0.1, "recent_losses_ratio": 0.8, "active_major_threats": 0}
    var policy := {"target_level": 1, "allow_major_threat": false}
    var recovery: Dictionary = events.propose(weak, policy, memory, 77)
    _check(bool(recovery["available"]), "event intelligence proposes a contextual recovery event")
    _check(recovery["event"]["type"] == "recovery_opportunity", "low-resilience world receives recovery content")
    memory.remember_event(recovery["event"]["id"])
    var duplicate: Dictionary = events.propose(weak, policy, memory, 77)
    _check(not bool(duplicate["available"]), "event intelligence prevents duplicate event proposals")
    var blocked: Dictionary = Threats.new().assess(weak)
    _check(not bool(blocked["approved"]), "threat director blocks a major threat in a weak world")
    var strong := {"world_tick": 10, "active_players": 4, "population": 60, "military_power": 40.0,
        "defence_power": 30.0, "food_days": 30.0, "stability": 0.9, "recent_losses_ratio": 0.0, "active_major_threats": 0, "telemetry_quality": "complete"}
    var incomplete := strong.duplicate(true)
    incomplete.erase("telemetry_quality")
    _check(not bool(Threats.new().assess(incomplete)["approved"]), "missing telemetry blocks major escalation")
    var threat: Dictionary = Threats.new().assess(strong)
    _check(bool(threat["approved"]), "threat director can approve a prepared world's major arc")
    _check(threat["threat"]["stages"].size() == 3, "darkness movement has staged escalation")
    _check(not bool(threat["threat"]["boss"]["world_destruction_allowed"]), "boss specification forbids world destruction")
    var boss: Dictionary = Bosses.new().design("warden", {"target_level": 1}, 42)
    _check(bool(boss["valid"]) and float(boss["health"]) > 0.0, "boss designer creates a bounded data specification")
    _check(not bool(Bosses.new().design("unknown", {}, 1).get("valid", false)), "unknown boss archetypes are rejected")
    print("CARDINAL INTELLIGENCE TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
