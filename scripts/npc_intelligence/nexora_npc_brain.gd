class_name NexoraNPCBrain
extends Node
## Offline, portable NPC intent selector. The game executes returned actions.
const SCHEMA_VERSION := "nexora.npc.v1"
const MAX_MEMORIES := 64
const WorldKnowledge = preload("res://scripts/npc_intelligence/nexora_world_knowledge.gd")
var npc_id := ""
var display_name := ""
var profession := "farmer"
var family_id := ""
var household_role := ""
var age_years := 0
var biography: Dictionary = {}
var personality: Dictionary = {}
var skills: Dictionary = {}
var needs: Dictionary = {}
var goals: Array[String] = []
var relationships: Dictionary = {}
var memories: Array[Dictionary] = []
var world_knowledge = WorldKnowledge.new()
var current_action := "idle"
var decision_tick := 0

func load_profile(profile: Dictionary) -> bool:
	if str(profile.get("schema_version", "")) != SCHEMA_VERSION:
		return false
	npc_id = str(profile.get("npc_id", ""))
	display_name = str(profile.get("display_name", ""))
	profession = str(profile.get("profession", "farmer"))
	if npc_id.is_empty() or display_name.is_empty():
		return false
	family_id = str(profile.get("family_id", ""))
	household_role = str(profile.get("household_role", ""))
	age_years = maxi(0, int(profile.get("age_years", 0)))
	biography = profile.get("biography", {}).duplicate(true)
	personality = _stats(profile.get("personality", {}))
	world_knowledge.initialize(profile.get("worldview", {}), profile.get("beliefs", {}))
	skills = _stats(profile.get("skills", {}))
	needs = _stats(profile.get("needs", {}))
	goals.clear()
	for goal in profile.get("goals", []):
		goals.append(str(goal))
	relationships = profile.get("relationships", {}).duplicate(true)
	memories.clear()
	for item in profile.get("memories", []):
		if item is Dictionary:
			memories.append(item.duplicate(true))
	_trim_memories()
	return true

func decide(world: Dictionary) -> Dictionary:
	decision_tick += 1
	_apply_previous_action()
	needs["hunger"] = clampf(float(needs.get("hunger", 0.0)) + clampf(float(world.get("elapsed_hours", 1.0)), 0.0, 24.0) * 0.018, 0.0, 1.0)
	needs["fatigue"] = clampf(float(needs.get("fatigue", 0.0)) + clampf(float(world.get("elapsed_hours", 1.0)), 0.0, 24.0) * 0.012, 0.0, 1.0)
	var danger := clampf(float(world.get("danger", 0.0)), 0.0, 1.0)
	var candidates: Array[Dictionary] = []
	if danger > 0.35 + float(personality.get("courage", 0.4)) * 0.3:
		candidates.append({"action": "seek_shelter", "score": 1.0 + danger})
	if float(needs.get("safety", 1.0)) < 0.45 and bool(world.get("home_available", true)):
		candidates.append({"action": "seek_shelter", "score": 0.8 + 1.0 - float(needs.safety)})
	if float(needs.get("hunger", 0.0)) > 0.65 and bool(world.get("food_available", true)):
		candidates.append({"action": "eat", "score": float(needs.hunger) + 0.25})
	if float(needs.get("fatigue", 0.0)) > 0.72 and bool(world.get("home_available", true)):
		candidates.append({"action": "rest", "score": float(needs.fatigue) + 0.2})
	if bool(world.get("social_opportunity", false)) and float(needs.get("social", 0.0)) > 0.6:
		candidates.append({"action": "socialize", "score": float(needs.social) * (0.5 + float(personality.get("sociability", 0.5)))})
	if bool(world.get("work_available", true)):
		var diligence := float(personality.get("diligence", 0.5))
		var skill := float(skills.get(profession, 0.25))
		candidates.append({"action": "work", "score": 0.35 + diligence * 0.35 + skill * 0.3})
	var chosen := {"action": "idle", "score": 0.0}
	for candidate in candidates:
		if float(candidate.score) > float(chosen.score):
			chosen = candidate
	current_action = str(chosen.action)
	return {"npc_id": npc_id, "action": current_action, "score": float(chosen.score), "tick": decision_tick, "reason": _reason(current_action)}

func _apply_previous_action() -> void:
	match current_action:
		"eat": needs["hunger"] = maxf(0.0, float(needs.get("hunger", 0.0)) - 0.55)
		"rest": needs["fatigue"] = maxf(0.0, float(needs.get("fatigue", 0.0)) - 0.65)
		"socialize": needs["social"] = maxf(0.0, float(needs.get("social", 0.0)) - 0.4)
		"seek_shelter": needs["safety"] = minf(1.0, float(needs.get("safety", 1.0)) + 0.25)

func record_memory(kind: String, description: String, importance: float = 0.5, data: Dictionary = {}) -> void:
	memories.append({"tick": decision_tick, "type": kind, "description": description, "importance": clampf(importance, 0.0, 1.0), "data": data.duplicate(true)})
	_trim_memories()

func set_need(key: String, value: float) -> void:
	needs[key] = clampf(value, 0.0, 1.0)

func export_state() -> Dictionary:
	return {"schema_version": SCHEMA_VERSION, "npc_id": npc_id, "display_name": display_name, "profession": profession, "family_id": family_id, "household_role": household_role, "age_years": age_years, "biography": biography.duplicate(true), "personality": personality.duplicate(true), "skills": skills.duplicate(true), "needs": needs.duplicate(true), "goals": goals.duplicate(), "relationships": relationships.duplicate(true), "memories": memories.duplicate(true), "current_action": current_action, "decision_tick": decision_tick, "world_knowledge": world_knowledge.export_state()}

func import_state(state: Dictionary) -> bool:
	if str(state.get("schema_version", "")) != SCHEMA_VERSION or str(state.get("npc_id", "")) != npc_id:
		return false
	if state.has("world_knowledge") and not world_knowledge.import_state(state.world_knowledge):
		return false
	biography = state.get("biography", {}).duplicate(true)
	personality = _stats(state.get("personality", {}))
	skills = _stats(state.get("skills", {}))
	needs = _stats(state.get("needs", {}))
	goals.clear()
	for goal in state.get("goals", []):
		goals.append(str(goal))
	relationships = state.get("relationships", {}).duplicate(true)
	family_id = str(state.get("family_id", family_id))
	household_role = str(state.get("household_role", household_role))
	age_years = maxi(0, int(state.get("age_years", age_years)))
	memories.clear()
	for item in state.get("memories", []):
		if item is Dictionary:
			memories.append(item.duplicate(true))
	_trim_memories()
	current_action = str(state.get("current_action", "idle"))
	decision_tick = maxi(0, int(state.get("decision_tick", 0)))
	return true

func to_json() -> String:
	return JSON.stringify(export_state(), "\t")
func load_json(source: String) -> bool:
	var parsed = JSON.parse_string(source)
	return parsed is Dictionary and import_state(parsed)
func _stats(value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if value is Dictionary:
		for key in value:
			result[str(key)] = clampf(float(value[key]), 0.0, 1.0)
	return result
func _trim_memories() -> void:
	while memories.size() > MAX_MEMORIES:
		var weakest := 0
		for i in range(1, memories.size()):
			if float(memories[i].get("importance", 0.5)) < float(memories[weakest].get("importance", 0.5)):
				weakest = i
		memories.remove_at(weakest)
func _reason(action: String) -> String:
	match action:
		"seek_shelter": return "Danger or low safety."
		"eat": return "Hunger is a high-priority need."
		"rest": return "Fatigue is a high-priority need."
		"socialize": return "Social need and opportunity."
		"work": return "Work is available and matches the profession."
		_: return "No suitable action is available."
func knows_fact(fact_id: String) -> bool:
	return world_knowledge.knows_fact(fact_id)
func get_fact(fact_id: String) -> Dictionary:
	return world_knowledge.get_fact(fact_id)
func learn_fact(fact_id: String, fact: Dictionary, source: String = "observation") -> bool:
	return world_knowledge.learn_fact(fact_id, fact, source)
func form_belief(topic: String, conclusion: String, confidence: float, evidence: String = "") -> void:
	world_knowledge.form_belief(topic, conclusion, confidence, evidence)
func get_worldview() -> Dictionary:
	return world_knowledge.worldview.duplicate(true)
