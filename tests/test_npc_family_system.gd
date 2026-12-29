extends SceneTree
const FamilySystem = preload("res://scripts/npc_intelligence/nexora_family_system.gd")
const ROSTER_PATH = "res://data/npc_families/ivan_household.json"
const DIALOGUE_PATH = "res://data/npc_families/ivan_dialogues.json"
const PROFILE_PATHS = [
	"res://data/npc_profiles/farmer_ivan.json",
	"res://data/npc_profiles/farmer_anna.json",
	"res://data/npc_profiles/farmer_elena.json",
	"res://data/npc_profiles/farmer_mikhail.json",
	"res://data/npc_profiles/farmer_stepan.json"
]
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var failures: Array[String] = []
	var roster = _read_json(ROSTER_PATH)
	var dialogue = _read_json(DIALOGUE_PATH)
	var profiles: Array = []
	for path in PROFILE_PATHS:
		profiles.append(_read_json(path))
	var family = FamilySystem.new()
	_check(family.load_family(roster, profiles, dialogue), "loads five-member family and dialogue pack", failures)
	var duplicate_roster = roster.duplicate(true)
	duplicate_roster["members"][4]["npc_id"] = duplicate_roster["members"][3]["npc_id"]
	var invalid_family = FamilySystem.new()
	_check(not invalid_family.load_family(duplicate_roster, profiles, dialogue), "rejects duplicate household member IDs", failures)
	var wrong_dialogue = dialogue.duplicate(true)
	wrong_dialogue["family_id"] = "family.someone_else"
	_check(not invalid_family.load_family(roster, profiles, wrong_dialogue), "rejects dialogue pack for another family", failures)
	if family.get_member_ids().size() == 5:
		_check(true, "exactly five unique family members load", failures)
	else:
		_check(false, "exactly five unique family members load", failures)
	var ivan := "civilian.farmer.ivan_001"
	var anna := "civilian.farmer_wife.anna_001"
	var before = family.get_relationship(ivan, anna)
	_check(family.adjust_relationship(ivan, anna, 0.02, 0.01, "test"), "relationship can be updated", failures)
	var after = family.get_relationship(ivan, anna)
	_check(float(after.bond) > float(before.bond), "bond increases within supported relationship", failures)
	var line = family.select_dialogue(ivan, anna, "worry", ["honesty"])
	_check(not line.is_empty(), "context selects an authored dialogue line", failures)
	_check(line.has("text") and line.has("emotion"), "dialogue includes text and emotional tone", failures)
	_check(family.apply_dialogue_result(line), "dialogue applies relationship effect and memories", failures)
	_check(family.get_profile(ivan).memories.size() > 0, "conversation is recorded in speaker memory", failures)
	_check(family.get_profile(anna).memories.size() > 0, "conversation is recorded in listener memory", failures)
	_check(family.record_family_event("test.event", "A test family event.", [ivan, anna], 0.7), "family event can be recorded", failures)
	_check(family.get_family_events().size() == 1, "family event enters shared history", failures)
	_check(not family.adjust_relationship(ivan, "unknown", 0.1, 0.1), "unknown NPC relationship is rejected", failures)
	_finish(failures)
func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var value = JSON.parse_string(file.get_as_text())
	return value if value is Dictionary else {}
func _check(condition: bool, label: String, failures: Array[String]) -> void:
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print("NEXORA FAMILY SYSTEM TESTS: ALL PASS")
		quit(0)
	else:
		push_error("NEXORA FAMILY SYSTEM TESTS FAILED: " + str(failures.size()))
		quit(1)
