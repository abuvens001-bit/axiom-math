class_name NexoraFamilySystem
extends RefCounted
## Deterministic family relationships and context-aware authored dialogue.
## It does not generate free-form language; it selects authored lines and records consequences.

const FAMILY_SCHEMA := "nexora.family.v1"
const DIALOGUE_SCHEMA := "nexora.dialogue_pack.v1"
var family_id := ""
var _roster: Dictionary = {}
var _profiles: Dictionary = {}
var _lines: Array = []
var _events: Array[Dictionary] = []
var _tick := 0

func load_family(roster: Dictionary, profiles: Array, dialogue_pack: Dictionary = {}) -> bool:
	if str(roster.get("schema_version", "")) != FAMILY_SCHEMA:
		return false
	if str(dialogue_pack.get("schema_version", DIALOGUE_SCHEMA)) != DIALOGUE_SCHEMA:
		return false
	var members: Array = roster.get("members", [])
	if members.size() != 5:
		return false
	var next_profiles: Dictionary = {}
	for profile in profiles:
		if not (profile is Dictionary):
			return false
		var id := str(profile.get("npc_id", ""))
		if id.is_empty() or next_profiles.has(id):
			return false
		next_profiles[id] = profile.duplicate(true)
	if next_profiles.size() != 5:
		return false
	var seen_members: Dictionary = {}
	for member in members:
		var member_id := str(member.get("npc_id", ""))
		if member_id.is_empty() or seen_members.has(member_id):
			return false
		seen_members[member_id] = true
		if not next_profiles.has(member_id):
			return false
		if str(next_profiles[member_id].get("family_id", "")) != str(roster.get("family_id", "")):
			return false
	if str(dialogue_pack.get("family_id", roster.get("family_id", ""))) != str(roster.get("family_id", "")):
		return false
	family_id = str(roster.get("family_id", ""))
	_roster = roster.duplicate(true)
	_profiles = next_profiles
	_lines = dialogue_pack.get("lines", []).duplicate(true)
	_events.clear()
	_tick = 0
	return true

func get_member_ids() -> Array:
	return _profiles.keys()

func get_profile(npc_id: String) -> Dictionary:
	return _profiles.get(npc_id, {}).duplicate(true)

func get_relationship(from_id: String, to_id: String) -> Dictionary:
	if not _profiles.has(from_id):
		return {}
	var relations: Dictionary = _profiles[from_id].get("relationships", {})
	return relations.get(to_id, {}).duplicate(true)

func adjust_relationship(from_id: String, to_id: String, bond_delta: float = 0.0, trust_delta: float = 0.0, reason: String = "") -> bool:
	if not _profiles.has(from_id) or not _profiles.has(to_id):
		return false
	var relations: Dictionary = _profiles[from_id].get("relationships", {})
	if not relations.has(to_id):
		return false
	var relation: Dictionary = relations[to_id].duplicate(true)
	relation["bond"] = clampf(float(relation.get("bond", 0.5)) + bond_delta, 0.0, 1.0)
	relation["trust"] = clampf(float(relation.get("trust", 0.5)) + trust_delta, 0.0, 1.0)
	if not reason.is_empty():
		relation["last_change_reason"] = reason
	relations[to_id] = relation
	_profiles[from_id]["relationships"] = relations
	return true

func select_dialogue(speaker_id: String, listener_id: String, trigger: String, context_tags: Array = []) -> Dictionary:
	if not _profiles.has(speaker_id) or not _profiles.has(listener_id):
		return {}
	var speaker: Dictionary = _profiles[speaker_id]
	var listener: Dictionary = _profiles[listener_id]
	var relation := get_relationship(speaker_id, listener_id)
	if relation.is_empty():
		return {}
	var best: Dictionary = {}
	var best_priority := -2147483648
	for line in _lines:
		if str(line.get("speaker_role", "")) != str(speaker.get("household_role", "")):
			continue
		if str(line.get("listener_role", "")) != str(listener.get("household_role", "")):
			continue
		if str(line.get("trigger", "")) != trigger:
			continue
		if float(relation.get("bond", 0.5)) < float(line.get("min_bond", 0.0)):
			continue
		if float(relation.get("trust", 0.5)) < float(line.get("min_trust", 0.0)):
			continue
		var required_tag := str(line.get("requires_tag", ""))
		if not required_tag.is_empty() and not context_tags.has(required_tag):
			continue
		var priority := int(line.get("priority", 0))
		if priority > best_priority:
			best_priority = priority
			best = line.duplicate(true)
	if best.is_empty():
		return {}
	_tick += 1
	return {
		"line_id": str(best.get("id", "")),
		"speaker_id": speaker_id,
		"listener_id": listener_id,
		"text": str(best.get("text", "")),
		"emotion": str(best.get("emotion", "neutral")),
		"tags": best.get("tags", []).duplicate(),
		"effect": best.get("effect", {}).duplicate(true),
		"tick": _tick
	}

func apply_dialogue_result(result: Dictionary) -> bool:
	var speaker_id := str(result.get("speaker_id", ""))
	var listener_id := str(result.get("listener_id", ""))
	if not _profiles.has(speaker_id) or not _profiles.has(listener_id):
		return false
	var effect: Dictionary = result.get("effect", {})
	if not adjust_relationship(speaker_id, listener_id, float(effect.get("bond", 0.0)), float(effect.get("trust", 0.0)), "dialogue:" + str(result.get("line_id", ""))):
		return false
	_add_memory(speaker_id, "conversation", "Разговор с " + str(_profiles[listener_id].get("display_name", listener_id)), str(result.get("line_id", "")))
	_add_memory(listener_id, "conversation", "Разговор с " + str(_profiles[speaker_id].get("display_name", speaker_id)), str(result.get("line_id", "")))
	return true

func record_family_event(event_id: String, description: String, participants: Array, importance: float = 0.5) -> bool:
	if event_id.is_empty() or description.is_empty():
		return false
	var valid_participants: Array[String] = []
	for participant in participants:
		var id := str(participant)
		if not _profiles.has(id):
			return false
		valid_participants.append(id)
	var event := {"event_id": event_id, "description": description, "participants": valid_participants, "importance": clampf(importance, 0.0, 1.0), "tick": _tick}
	_events.append(event)
	for id in valid_participants:
		_add_memory(id, "family_event", description, event_id)
	return true

func get_family_events() -> Array[Dictionary]:
	return _events.duplicate(true)

func _add_memory(npc_id: String, kind: String, description: String, tag: String) -> void:
	var memories: Array = _profiles[npc_id].get("memories", []).duplicate(true)
	memories.append({"kind": kind, "description": description, "tag": tag, "tick": _tick, "importance": 0.45})
	while memories.size() > 64:
		memories.pop_front()
	_profiles[npc_id]["memories"] = memories
