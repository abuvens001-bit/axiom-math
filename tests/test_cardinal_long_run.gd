extends SceneTree
const Threats = preload("res://scripts/cardinal/cardinal_threat_director.gd")
const Registry = preload("res://scripts/cardinal/cardinal_event_registry.gd")
const Memory = preload("res://scripts/cardinal/cardinal_memory.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 90210
    var registry = Registry.new()
    var memory = Memory.new()
    var max_major := 0
    var created := 0
    for tick in range(1, 601):
        var active_major := 0
        for event in registry.active.values():
            if bool(event.get("major_threat", false)):
                active_major += 1
        max_major = maxi(max_major, active_major)
        registry.advance(1)
        for event_id in registry.active.keys():
            var event: Dictionary = registry.active[event_id]
            if str(event.get("status", "")) == "awaiting_resolution":
                var success := rng.randf() > 0.25
                registry.resolve(str(event_id), success, {"player_success": 1.0 if success else 0.0})
                memory.observe_outcome(str(event_id), {"player_success": 1.0 if success else 0.0,
                    "world_disruption": 0.1 if success else 0.2, "engagement": 0.7})
        active_major = 0
        for event in registry.active.values():
            if bool(event.get("major_threat", false)):
                active_major += 1
        var snapshot := {
            "world_tick": tick,
            "active_players": 3,
            "population": 40,
            "military_power": 24.0,
            "defence_power": 18.0,
            "food_days": rng.randf_range(0.0, 24.0),
            "stability": rng.randf_range(0.1, 1.0),
            "recent_losses_ratio": rng.randf_range(0.0, 0.8),
            "active_major_threats": active_major,
            "telemetry_quality": "complete"
        }
        var proposal: Dictionary = Threats.new().assess(snapshot, {"difficulty_bias": memory.difficulty_bias})
        if bool(proposal.get("approved", false)):
            var threat: Dictionary = proposal["threat"]
            var registered: Dictionary = registry.register_event({
                "id": threat["id"], "title": threat["title"], "major_threat": true,
                "stages": threat["stages"], "counterplay": "Preparation and weakness discovery"
            })
            if bool(registered["approved"]):
                created += 1
        if tick % 100 == 0:
            _check(memory.difficulty_bias >= -0.15 and memory.difficulty_bias <= 0.15, "learning remains bounded at tick %d" % tick)
    _check(max_major <= 1, "600-tick simulation never exceeds one simultaneous major threat")
    _check(created > 0, "simulation can create major threat arcs when readiness permits")
    _check(memory.difficulty_bias >= -0.15 and memory.difficulty_bias <= 0.15, "long-run learning remains inside hard bounds")
    print("CARDINAL LONG-RUN TEST: failures=%d created=%d" % [failures, created])
    quit(1 if failures > 0 else 0)
