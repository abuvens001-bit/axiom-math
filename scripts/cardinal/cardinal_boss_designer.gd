extends RefCounted
class_name CardinalBossDesigner
# Creates balanced, data-only boss specifications for a future tested entity factory.
const ARCHETYPES := {
    "warden": {"title": "The Hollow Warden", "role": "guardian", "base_health": 420.0, "base_damage": 18.0, "weakness": "exposed sigil"},
    "stalker": {"title": "The Dusk Stalker", "role": "hunter", "base_health": 300.0, "base_damage": 22.0, "weakness": "light and detection"},
    "colossus": {"title": "The Rootbound Colossus", "role": "siege", "base_health": 620.0, "base_damage": 16.0, "weakness": "slow turning and joint armour"}
}

func design(archetype_id: String, policy: Dictionary, seed_value: int = 1) -> Dictionary:
    if not ARCHETYPES.has(archetype_id):
        return {"valid": false, "reason": "Unknown boss archetype."}
    var level := clampi(int(policy.get("target_level", 1)), 1, 4)
    var archetype: Dictionary = ARCHETYPES[archetype_id]
    var scale := 0.65 + float(level) * 0.22
    var rng := RandomNumberGenerator.new()
    rng.seed = absi(hash("%s:%d" % [archetype_id, seed_value]))
    var health := float(archetype["base_health"]) * scale
    var damage := float(archetype["base_damage"]) * scale
    return {
        "valid": true,
        "id": "cardinal_boss_%s_%d" % [archetype_id, absi(seed_value) % 100000],
        "name": archetype["title"],
        "archetype": archetype_id,
        "threat_level": level,
        "health": snappedf(health, 1.0),
        "damage": snappedf(damage, 0.5),
        "abilities": _abilities(archetype_id, rng),
        "weakness": archetype["weakness"],
        "counterplay": ["Telegraphed attacks", "A discoverable vulnerability", "Time and space to prepare"],
        "phase_count": 3 if level >= 3 else 2,
        "reward_tier": level,
        "world_destruction_allowed": false,
        "factory_status": "specification_only"
    }

func _abilities(archetype_id: String, rng: RandomNumberGenerator) -> Array[String]:
    var pool := {
        "warden": ["Shield Pulse", "Sigil Guard", "Ground Slam"],
        "stalker": ["Shadow Step", "Marked Prey", "Dusk Howl"],
        "colossus": ["Root Sweep", "Stonefall", "Quake Stomp"]
    }
    var options: Array = pool[archetype_id].duplicate()
    options.shuffle()
    return [str(options[0]), str(options[1])]
