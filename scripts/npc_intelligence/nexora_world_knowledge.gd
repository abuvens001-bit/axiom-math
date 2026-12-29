class_name NexoraWorldKnowledge
extends RefCounted
## Shared baseline knowledge plus NPC-specific discoveries and beliefs.
## World-specific lore is injected by the game; secrets are never globally exposed.

const KNOWLEDGE_SCHEMA := "nexora.world_knowledge.v1"
const BASELINE_FACTS := {
	"world.time_exists": {"category": "world", "text": "The world has a day and night cycle.", "confidence": 1.0},
	"world.weather_exists": {"category": "world", "text": "Weather can change and affect daily life.", "confidence": 1.0},
	"survival.food": {"category": "survival", "text": "Living people need food and water.", "confidence": 1.0},
	"survival.rest": {"category": "survival", "text": "Living people need rest.", "confidence": 1.0},
	"survival.shelter": {"category": "survival", "text": "Shelter can protect people from harsh weather and danger.", "confidence": 1.0},
	"survival.injury": {"category": "survival", "text": "Injuries and illness can make a person unable to work.", "confidence": 1.0},
	"social.communication": {"category": "society", "text": "People can exchange information through communication.", "confidence": 1.0},
	"social.trade": {"category": "society", "text": "People may exchange goods and services.", "confidence": 1.0},
	"social.property": {"category": "society", "text": "Communities may have rules about ownership and shared resources.", "confidence": 1.0},
	"social.authority": {"category": "society", "text": "Communities may have leaders, laws, and authorities.", "confidence": 1.0},
	"world.danger": {"category": "safety", "text": "Some situations and creatures can be dangerous.", "confidence": 1.0}
}

const DEFAULT_WORLDVIEW := {
	"trust": 0.5,
	"caution": 0.5,
	"compassion": 0.5,
	"tradition": 0.5,
	"curiosity": 0.5,
	"justice": 0.5,
	"loyalty": 0.5
}

var discovered_facts: Dictionary = {}
var beliefs: Dictionary = {}
var worldview: Dictionary = DEFAULT_WORLDVIEW.duplicate(true)

func initialize(personal_worldview: Dictionary = {}, personal_beliefs: Dictionary = {}) -> void:
	worldview = DEFAULT_WORLDVIEW.duplicate(true)
	for key in personal_worldview:
		if worldview.has(str(key)):
			worldview[str(key)] = clampf(float(personal_worldview[key]), 0.0, 1.0)
	beliefs = personal_beliefs.duplicate(true)

func knows_fact(fact_id: String) -> bool:
	return BASELINE_FACTS.has(fact_id) or discovered_facts.has(fact_id)

func get_fact(fact_id: String) -> Dictionary:
	if BASELINE_FACTS.has(fact_id):
		return BASELINE_FACTS[fact_id].duplicate(true)
	return discovered_facts.get(fact_id, {}).duplicate(true)

func learn_fact(fact_id: String, fact: Dictionary, source: String = "observation") -> bool:
	if fact_id.is_empty() or BASELINE_FACTS.has(fact_id):
		return false
	if str(fact.get("scope", "local")) == "secret" and source == "global":
		return false
	discovered_facts[fact_id] = {
		"category": str(fact.get("category", "unknown")),
		"text": str(fact.get("text", "")),
		"confidence": clampf(float(fact.get("confidence", 0.5)), 0.0, 1.0),
		"source": source,
		"scope": str(fact.get("scope", "local"))
	}
	return true

func form_belief(topic: String, conclusion: String, confidence: float, evidence: String = "") -> void:
	if topic.is_empty():
		return
	beliefs[topic] = {
		"conclusion": conclusion,
		"confidence": clampf(confidence, 0.0, 1.0),
		"evidence": evidence
	}

func export_state() -> Dictionary:
	return {
		"schema_version": KNOWLEDGE_SCHEMA,
		"discovered_facts": discovered_facts.duplicate(true),
		"beliefs": beliefs.duplicate(true),
		"worldview": worldview.duplicate(true)
	}

func import_state(state: Dictionary) -> bool:
	if str(state.get("schema_version", "")) != KNOWLEDGE_SCHEMA:
		return false
	discovered_facts = state.get("discovered_facts", {}).duplicate(true)
	beliefs = state.get("beliefs", {}).duplicate(true)
	initialize(state.get("worldview", {}), beliefs)
	return true
