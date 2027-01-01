extends RefCounted
class_name CardinalPolicy
# Deterministic difficulty and safety policy. No direct world mutation.
const MAX_THREAT_LEVEL := 4
const MAX_SIMULTANEOUS_MAJOR_THREATS := 1

static func assess(snapshot: Dictionary, memory: Dictionary = {}) -> Dictionary:
    var players := maxi(1, int(snapshot.get("active_players", 1)))
    var population := maxi(1, int(snapshot.get("population", players)))
    var military := maxf(0.0, float(snapshot.get("military_power", 0.0)))
    var defence := maxf(0.0, float(snapshot.get("defence_power", 0.0)))
    var supplies := maxf(0.0, float(snapshot.get("food_days", 0.0)))
    var stability := clampf(float(snapshot.get("stability", 0.5)), 0.0, 1.0)
    var losses := clampf(float(snapshot.get("recent_losses_ratio", 0.0)), 0.0, 1.0)
    var active_major := maxi(0, int(snapshot.get("active_major_threats", 0)))
    var telemetry_complete := str(snapshot.get("telemetry_quality", "partial")) == "complete"
    var force := military + defence * 0.65 + sqrt(float(population)) * 0.8
    var readiness := clampf(force / (12.0 + float(players) * 3.0), 0.0, 1.5)
    var resilience := clampf((supplies / 14.0) * 0.35 + stability * 0.45 + (1.0 - losses) * 0.20, 0.0, 1.0)
    var capacity := clampi(int(floor(readiness * 2.0 + resilience * 2.0)), 1, MAX_THREAT_LEVEL)
    if supplies < 3.0 or stability < 0.20 or losses > 0.55:
        capacity = mini(capacity, 1)
    if active_major >= MAX_SIMULTANEOUS_MAJOR_THREATS or not telemetry_complete:
        capacity = mini(capacity, 2)
    var learned_bias := clampf(float(memory.get("difficulty_bias", 0.0)), -0.15, 0.15)
    var target := clampi(int(round(float(capacity) + learned_bias)), 1, MAX_THREAT_LEVEL)
    return {"capacity_level": capacity, "target_level": target, "readiness": readiness, "resilience": resilience,
        "allow_major_threat": telemetry_complete and active_major == 0 and capacity >= 3 and supplies >= 7.0 and stability >= 0.45,
        "max_simultaneous_major_threats": MAX_SIMULTANEOUS_MAJOR_THREATS,
        "reason": _reason(supplies, stability, losses, active_major, capacity)}

static func _reason(food_days: float, stability: float, losses: float, active_major: int, level: int) -> String:
    if food_days < 3.0:
        return "Supplies are critically low; keep threats local."
    if stability < 0.20 or losses > 0.55:
        return "The world is recovering; do not escalate."
    if active_major > 0:
        return "A major threat is already active."
    return "Threat level is capped by current world readiness: %d." % level
