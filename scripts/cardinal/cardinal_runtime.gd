extends Node
class_name CardinalRuntime
# Autonomous planning runtime. It observes the live world and creates proposals;
# all mutations remain disabled until a separately tested world adapter is installed.
const Observer = preload("res://scripts/cardinal/cardinal_world_observer.gd")
const Director = preload("res://scripts/cardinal/cardinal_director.gd")
const Events = preload("res://scripts/cardinal/cardinal_event_intelligence.gd")
const Threats = preload("res://scripts/cardinal/cardinal_threat_director.gd")
const Goals = preload("res://scripts/cardinal/cardinal_goal_planner.gd")
const Diagnostics = preload("res://scripts/cardinal/cardinal_diagnostics.gd")
const Architect = preload("res://scripts/cardinal/cardinal_world_architect.gd")
const TerrainPlanner = preload("res://scripts/cardinal/cardinal_terrain_planner.gd")
const WorldAdmin = preload("res://scripts/cardinal/cardinal_world_admin.gd")
const ModelBridge = preload("res://scripts/cardinal/cardinal_model_bridge.gd")

@export var planning_interval := 30.0
@export var enabled := true
var world: Node
var observer = Observer.new()
var director = Director.new()
var event_intelligence = Events.new()
var threat_director = Threats.new()
var goal_planner = Goals.new()
var world_architect = Architect.new()
var terrain_planner = TerrainPlanner.new()
var world_admin = WorldAdmin.new()
var model_bridge = ModelBridge.new()
var elapsed := 0.0
var pending: Dictionary = {}
var history: Array[Dictionary] = []
var last_observation: Dictionary = {}
var last_report: Dictionary = {"status": "not_started"}

func bind_world(target: Node) -> void:
    world = target
    last_report = {"status": "bound", "message": "CARDINAL is observing in proposal-only mode."}

func _process(delta: float) -> void:
    if not enabled or not is_instance_valid(world):
        return
    elapsed += maxf(0.0, delta)
    if elapsed < maxf(1.0, planning_interval):
        return
    elapsed = 0.0
    step()

func step() -> Dictionary:
    if not is_instance_valid(world):
        last_report = {"status": "standby", "reason": "World is not bound."}
        return last_report
    last_observation = observer.capture(world)
    if not bool(last_observation.get("valid", false)):
        last_report = {"status": "standby", "reason": "World telemetry is unavailable."}
        return last_report
    if not pending.is_empty():
        last_report = {"status": "waiting", "pending": pending.duplicate(true), "observation": last_observation}
        return last_report

    var threat: Dictionary = threat_director.assess(last_observation, {"difficulty_bias": director.memory.difficulty_bias})
    last_observation["policy"] = threat.get("policy", {})
    goal_planner.update(last_observation, threat.get("policy", {}))
    var proposal: Dictionary = {}
    if bool(threat.get("approved", false)):
        var threat_spec: Dictionary = threat["threat"].duplicate(true)
        var dungeon: Dictionary = world_architect.propose_location(last_observation, int(last_observation.get("world_tick", 0)), "dungeon")
        if bool(dungeon.get("valid", false)):
            threat_spec["location_blueprint"] = dungeon
        proposal = {
            "id": str(threat_spec["id"]),
            "kind": "major_threat",
            "specification": threat_spec,
            "status": "proposed"
        }
    else:
        var event_result: Dictionary = event_intelligence.propose(
            last_observation,
            threat.get("policy", {}),
            director.memory,
            int(last_observation.get("world_tick", 0))
        )
        if bool(event_result.get("available", false)):
            event_spec: Dictionary = event_result["event"].duplicate(true)
            var location_kind := "ruin"
            if str(event_spec.get("type", "")) == "ancient_wake":
                location_kind = "dungeon"
            elif str(event_spec.get("type", "")) == "dark_omen":
                location_kind = "watchtower"
            var location: Dictionary = world_architect.propose_location(last_observation, int(event_spec.get("seed", 1)), location_kind)
            if bool(location.get("valid", false)):
                event_spec["location_blueprint"] = location
                var position: Vector2 = location["position"]
                var terrain_change: Dictionary = terrain_planner.propose_change("clear_corruption", position, 5.0, int(event_spec.get("seed", 1)))
                if bool(terrain_change.get("valid", false)):
                    event_spec["terrain_blueprint"] = terrain_change
            proposal = {
                "id": str(event_spec["id"]),
                "kind": "world_event",
                "specification": event_spec,
                "status": "proposed"
            }
    if proposal.is_empty():
        last_report = {"status": "standby", "reason": str(threat.get("reason", "No safe event is available.")), "observation": last_observation}
        return last_report
    pending = proposal
    last_report = {"status": "proposal_ready", "proposal": pending.duplicate(true), "observation": last_observation,
        "execution": "disabled_until_world_adapter_validation"}
    last_report["diagnostics"] = Diagnostics.explain(last_report)
    history.append(last_report.duplicate(true))
    while history.size() > 32:
        history.pop_front()
    return last_report

func build_model_context() -> Dictionary:
    if not is_instance_valid(world):
        return {"valid": false, "reason": "World is not bound."}
    var snapshot: Dictionary = observer.capture(world)
    if not bool(snapshot.get("valid", false)):
        return {"valid": false, "reason": "World telemetry is unavailable."}
    var policy: Dictionary = threat_director.assess(snapshot, {"difficulty_bias": director.memory.difficulty_bias}).get("policy", {})
    snapshot["policy"] = policy
    return {"valid": true, "context": model_bridge.build_context(snapshot, goal_planner.goals, director.memory.export_state())}

func validate_model_response(raw_response: String) -> Dictionary:
    if not is_instance_valid(world):
        return {"approved": false, "reason": "World is not bound."}
    var snapshot: Dictionary = observer.capture(world)
    if not bool(snapshot.get("valid", false)):
        return {"approved": false, "reason": "Fresh world telemetry is unavailable."}
    var policy: Dictionary = threat_director.assess(snapshot, {"difficulty_bias": director.memory.difficulty_bias}).get("policy", {})
    return model_bridge.decode_response(raw_response, snapshot, policy)

func execute_action(action: Dictionary) -> Dictionary:
    if not is_instance_valid(world):
        return {"approved": false, "reason": "World is not bound."}
    var fresh_snapshot: Dictionary = observer.capture(world)
    if not bool(fresh_snapshot.get("valid", false)):
        return {"approved": false, "reason": "Fresh world telemetry is unavailable."}
    var current_policy: Dictionary = threat_director.assess(fresh_snapshot, {"difficulty_bias": director.memory.difficulty_bias}).get("policy", {})
    return world_admin.execute(world, action, fresh_snapshot, current_policy)

func resolve_proposal(proposal_id: String, outcome: Dictionary) -> bool:
    if pending.is_empty() or str(pending.get("id", "")) != proposal_id:
        return false
    director.record_outcome(proposal_id, outcome)
    director.memory.remember_event(proposal_id)
    pending.clear()
    return true

func reject_proposal(proposal_id: String, reason: String) -> bool:
    if pending.is_empty() or str(pending.get("id", "")) != proposal_id:
        return false
    history.append({"status": "rejected", "id": proposal_id, "reason": reason})
    director.memory.remember_event(proposal_id)
    pending.clear()
    return true

func export_state() -> Dictionary:
    return {"version": 1, "elapsed": elapsed, "pending": pending.duplicate(true),
        "history": history.duplicate(true), "director": director.export_state(), "goals": goal_planner.export_state()}

func import_state(data: Dictionary) -> void:
    if int(data.get("version", 0)) != 1:
        return
    elapsed = clampf(float(data.get("elapsed", 0.0)), 0.0, maxf(1.0, planning_interval))
    var raw_pending: Variant = data.get("pending", {})
    pending = raw_pending.duplicate(true) if raw_pending is Dictionary else {}
    history.clear()
    var raw_history: Variant = data.get("history", [])
    if raw_history is Array:
        for item in raw_history:
            if item is Dictionary:
                history.append(item.duplicate(true))
    while history.size() > 32:
        history.pop_front()
    var raw_director: Variant = data.get("director", {})
    if raw_director is Dictionary:
        director.import_state(raw_director)
    var raw_goals: Variant = data.get("goals", {})
    if raw_goals is Dictionary:
        goal_planner.import_state(raw_goals)
