extends SceneTree
const Brain = preload("res://scripts/npc_intelligence/nexora_npc_brain.gd")
const PROFILE_PATH = "res://data/npc_profiles/farmer_ivan.json"
const FAMILY_PATH = "res://data/npc_families/ivan_household.json"
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var failures: Array[String] = []
	var file := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	_check(file != null, "profile file opens", failures)
	if file == null:
		_finish(failures)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	_check(parsed is Dictionary, "profile parses as JSON object", failures)
	var brain = Brain.new()
	_check(brain.load_profile(parsed), "profile loads into brain", failures)
	_check(brain.npc_id == "civilian.farmer.ivan_001", "stable NPC identity", failures)
	_check(brain.family_id == "family.ivan_household_001", "farmer is linked to his household", failures)
	_check(brain.household_role == "father_and_farmer" and brain.age_years == 36, "farmer household role and age load", failures)
	_check(brain.relationships.size() == 4, "farmer has four family relationships", failures)
	_check(brain.relationships.has("civilian.farmer_wife.anna_001"), "farmer relationship links to wife", failures)
	_check(brain.relationships.has("civilian.farmer_father.stepan_001"), "farmer relationship links to father", failures)
	_check(brain.knows_fact("survival.food"), "every NPC knows basic survival facts", failures)
	_check(brain.knows_fact("social.trade"), "every NPC knows basic social facts", failures)
	_check(not brain.knows_fact("lore.secret_kingdom_plot"), "NPC does not know undiscovered secrets", failures)
	_check(brain.learn_fact("local.village.bridge", {"category": "location", "text": "The old bridge is damaged.", "scope": "local"}, "observation"), "NPC can learn a local fact", failures)
	_check(brain.knows_fact("local.village.bridge"), "learned fact becomes available to this NPC", failures)
	_check(not brain.learn_fact("lore.secret_kingdom_plot", {"text": "A hidden plot.", "scope": "secret"}, "global"), "global source cannot leak secret facts", failures)
	brain.form_belief("old_bridge", "The bridge may collapse soon.", 0.7, "Observed damaged supports.")
	_check(brain.get_worldview().has("trust"), "NPC has an individual worldview", failures)
	var family_file := FileAccess.open(FAMILY_PATH, FileAccess.READ)
	_check(family_file != null, "family roster file opens", failures)
	if family_file != null:
		var family = JSON.parse_string(family_file.get_as_text())
		_check(family is Dictionary, "family roster parses", failures)
		if family is Dictionary:
			_check(str(family.get("schema_version", "")) == "nexora.family.v1", "family schema version is valid", failures)
			_check(family.get("members", []).size() == 5, "household contains exactly five members", failures)
			var unique_ids: Dictionary = {}
			for member in family.get("members", []):
				unique_ids[str(member.get("npc_id", ""))] = true
			_check(unique_ids.size() == 5 and unique_ids.has(brain.npc_id), "household has five unique NPC identities including Ivan", failures)
	var normal := brain.decide({"danger": 0.0, "food_available": true, "work_available": true, "home_available": true, "elapsed_hours": 0.0})
	_check(normal.action == "work", "farmer chooses work in safe ordinary conditions", failures)
	brain.set_need("hunger", 0.95)
	var hungry := brain.decide({"danger": 0.0, "food_available": true, "work_available": true, "home_available": true, "elapsed_hours": 0.0})
	_check(hungry.action == "eat", "hungry farmer chooses food", failures)
	var danger := brain.decide({"danger": 1.0, "food_available": true, "work_available": true, "home_available": true, "elapsed_hours": 0.0})
	_check(danger.action == "seek_shelter", "danger overrides routine work", failures)
	brain.record_memory("weather", "A storm damaged the northern field.", 0.9)
	var saved := brain.to_json()
	var restored = Brain.new()
	_check(restored.load_profile(parsed), "second brain loads profile", failures)
	_check(restored.load_json(saved), "saved state restores", failures)
	_check(restored.npc_id == brain.npc_id, "identity survives save/load", failures)
	_check(restored.family_id == brain.family_id, "family link survives save/load", failures)
	_check(restored.relationships.size() == 4, "family relationships survive save/load", failures)
	_check(restored.memories.size() == 1, "memory survives save/load", failures)
	_check(restored.knows_fact("local.village.bridge"), "individual knowledge survives save/load", failures)
	_check(not restored.import_state({"schema_version": "wrong", "npc_id": brain.npc_id}), "rejects incompatible save schema", failures)
	_finish(failures)
func _check(condition: bool, label: String, failures: Array[String]) -> void:
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print("NEXORA NPC BRAIN TESTS: ALL PASS")
		quit(0)
	else:
		push_error("NEXORA NPC BRAIN TESTS FAILED: " + str(failures.size()))
		quit(1)
