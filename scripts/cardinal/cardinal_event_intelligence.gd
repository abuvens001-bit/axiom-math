extends RefCounted
class_name CardinalEventIntelligence
# Produces structured, contextual event proposals. It does not execute them.
const EVENT_TYPES := ["recovery_opportunity", "exploration_discovery", "dark_omen", "ancient_wake", "harvest_festival", "frontier_mystery"]

func propose(snapshot: Dictionary, policy: Dictionary, memory: Object, seed_value: int = 1) -> Dictionary:
    var tick := int(snapshot.get("world_tick", 0))
    var food_days := float(snapshot.get("food_days", 0.0))
    var stability := float(snapshot.get("stability", 0.5))
    var active_major := int(snapshot.get("active_major_threats", 0))
    var kind := ""
    if food_days < 5.0 or stability < 0.35:
        kind = "recovery_opportunity"
    elif active_major == 0 and bool(policy.get("allow_major_threat", false)) and tick % 5 == 0:
        kind = "ancient_wake"
    elif int(policy.get("target_level", 1)) >= 2 and active_major == 0 and tick > 0 and tick % 5 == 0:
        kind = "dark_omen"
    elif tick > 0 and tick % 4 == 0:
        kind = "frontier_mystery"
    elif tick > 0 and tick % 3 == 0:
        kind = "harvest_festival"
    else:
        kind = "exploration_discovery"
    var event_id := "%s_%d" % [kind, int(tick / 3)]
    if is_instance_valid(memory) and memory.has_method("has_seen_event") and memory.call("has_seen_event", event_id):
        return {"available": false, "reason": "This event has already been recorded.", "event_id": event_id}
    var rng := RandomNumberGenerator.new()
    rng.seed = absi(hash("%s:%d:%d" % [kind, seed_value, tick]))
    var spec := _build_spec(kind, event_id, rng, policy, snapshot)
    return {"available": true, "event": spec, "validation_required": true}

func _build_spec(kind: String, event_id: String, rng: RandomNumberGenerator, policy: Dictionary, snapshot: Dictionary) -> Dictionary:
    var titles := {
        "recovery_opportunity": ["The Relief Caravan", "A Season of Aid", "The Empty Granary"],
        "exploration_discovery": ["The Forgotten Waystone", "Whispers Beyond the Ridge", "The Sealed Map"],
        "dark_omen": ["Ash Beneath the Snow", "The Black Star", "A Silence in the Forest"],
        "ancient_wake": ["The Sleeper Below", "The Crown of the Deep", "The First Shadow Stirs"],
        "harvest_festival": ["The First Harvest", "Lanterns of the Valley", "The Market of Plenty"],
        "frontier_mystery": ["Tracks at the Border", "The Vanished Surveyors", "Lights in the Old Watchtower"]
    }
    var title_list: Array = titles.get(kind, titles["exploration_discovery"])
    var title := str(title_list[rng.randi_range(0, title_list.size() - 1)])
    var major := kind == "ancient_wake"
    var threat_level := int(policy.get("target_level", 1)) if major else mini(2, int(policy.get("target_level", 1)))
    var objectives: Array[String] = ["Discover the source", "Prepare supplies and allies", "Resolve the event without irreversible world damage"]
    var weakness := "Investigation, preparation and coordinated defence"
    if kind == "recovery_opportunity":
        objectives = ["Locate the supply route", "Protect the travelling helpers", "Restore local reserves"]
        weakness = "Trade, escort and community preparation"
    elif kind == "ancient_wake":
        objectives = ["Find the ancient warning signs", "Discover and expose the boss weakness", "Prepare a counterforce before the final encounter"]
        weakness = "A discoverable relic-based vulnerability; the encounter must expose its counterplay before the final phase"
    return {
        "id": event_id,
        "type": kind,
        "title": title,
        "seed": rng.randi(),
        "threat_level": threat_level,
        "major_threat": major,
        "stages": [
            {"name": "Foreshadowing", "duration_ticks": 3, "impact": "low"},
            {"name": "Investigation and preparation", "duration_ticks": 6, "impact": "moderate"},
            {"name": "Resolution", "duration_ticks": 4, "impact": "bounded"}
        ],
        "objectives": objectives,
        "counterplay": weakness,
        "failure_consequence": "Temporary regional setback only; no permanent destruction or save lock.",
        "success_consequence": "World memory records the outcome and unlocks a contextual follow-up.",
        "requires_player_agency": true,
        "requires_validation": true
    }
