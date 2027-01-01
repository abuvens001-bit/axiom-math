extends RefCounted
class_name CardinalThreatDirector
# Plans staged, counterable threats; no NPC/state control and no direct spawning.
const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const BossDesigner = preload("res://scripts/cardinal/cardinal_boss_designer.gd")

func assess(snapshot: Dictionary, memory: Dictionary = {}) -> Dictionary:
    var policy: Dictionary = Policy.assess(snapshot, memory)
    var allowed := bool(policy.get("allow_major_threat", false))
    if not allowed:
        return {"approved": false, "policy": policy, "reason": str(policy.get("reason", "Threat escalation denied."))}
    var archetype_ids := ["warden", "stalker", "colossus"]
    var index := posmod(int(snapshot.get("world_tick", 0)), archetype_ids.size())
    var boss := BossDesigner.new().design(archetype_ids[index], policy, int(snapshot.get("world_tick", 0)))
    return {
        "approved": true,
        "policy": policy,
        "threat": {
            "id": "darkness_movement_%d" % int(snapshot.get("world_tick", 0)),
            "title": "The Advancing Darkness",
            "boss": boss,
            "stages": [
                {"name": "Signs", "duration_ticks": 4, "severity": 1},
                {"name": "Regional pressure", "duration_ticks": 6, "severity": mini(2, int(policy["target_level"]))},
                {"name": "Confrontation", "duration_ticks": 5, "severity": int(policy["target_level"])}
            ],
            "player_counterplay": ["Early warnings", "Preparation window", "Weakness discovery", "Retreat and regroup option"],
            "world_impact_cap": "regional",
            "rollback_required": true
        }
    }
