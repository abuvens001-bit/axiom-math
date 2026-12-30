extends SceneTree

const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run() -> void:
    var npc_id := "codec_roundtrip_test"
    var role := "village_family"
    var state := {
        "experience_points": 42,
        "needs": {"hunger": 0.63, "energy": 0.27},
        "relationships": {"neighbor_01": 0.8},
        "memories": [{"key": "helped_neighbor", "value": {"day": 3}}]
    }
    _check(SAVE_CODEC.save(npc_id, role, state), "versioned NPC state writes successfully")
    var restored := SAVE_CODEC.load(npc_id, role)
    _check(not restored.is_empty(), "NPC state is restored as a dictionary")
    _check(int(restored.get("experience_points", -1)) == 42, "experience survives save/load")
    var restored_needs: Dictionary = restored.get("needs", {})
    _check(is_equal_approx(float(restored_needs.get("hunger", -1.0)), 0.63), "nested need values survive save/load")
    _check(is_equal_approx(float(restored_needs.get("energy", -1.0)), 0.27), "second nested need value survives save/load")
    var restored_relationships: Dictionary = restored.get("relationships", {})
    _check(is_equal_approx(float(restored_relationships.get("neighbor_01", -1.0)), 0.8), "relationship values survive save/load")
    var restored_memories: Array = restored.get("memories", [])
    _check(restored_memories.size() == 1 and str(restored_memories[0].get("key", "")) == "helped_neighbor", "episodic memory entries survive save/load")
    state["experience_points"] = 43
    _check(SAVE_CODEC.save(npc_id, role, state), "existing NPC save can be atomically replaced")
    _check(int(SAVE_CODEC.load(npc_id, role).get("experience_points", -1)) == 43, "latest NPC state replaces the previous save")
    _check(SAVE_CODEC.load(npc_id, "common_knight").is_empty(), "save cannot be loaded under a different role")
    _check(SAVE_CODEC.load("different_npc", role).is_empty(), "save cannot be loaded under a different identity")

    var unsafe_id := "../codec_outside"
    _check(SAVE_CODEC.save(unsafe_id, role, {"safe": true}), "path-like NPC identity is safely encoded")
    _check(SAVE_CODEC.load(unsafe_id, role).get("safe", false), "encoded path-like identity restores from its own save")
    var unsafe_path := ProjectSettings.globalize_path(SAVE_CODEC._path_for(unsafe_id))
    _check(unsafe_path.begins_with(ProjectSettings.globalize_path("user://npc_saves/")), "encoded identity remains inside the NPC save directory")

    var invalid_id_result := SAVE_CODEC.save("", role, state)
    _check(not invalid_id_result, "empty NPC identity is rejected")

    var corrupt_id := "corrupt_save_test"
    var corrupt_path := SAVE_CODEC._path_for(corrupt_id)
    var corrupt_file := FileAccess.open(corrupt_path, FileAccess.WRITE)
    if corrupt_file != null:
        corrupt_file.store_string("{invalid json")
        corrupt_file.close()
    _check(SAVE_CODEC.load(corrupt_id, role).is_empty(), "corrupt JSON save is rejected safely")

    var unsupported_id := "unsupported_version_test"
    _check(SAVE_CODEC.save(unsupported_id, role, state), "unsupported-version fixture is created")
    var unsupported_path := SAVE_CODEC._path_for(unsupported_id)
    var unsupported_data = JSON.parse_string(FileAccess.get_file_as_string(unsupported_path))
    unsupported_data["format_version"] = SAVE_CODEC.FORMAT_VERSION + 1
    var unsupported_file := FileAccess.open(unsupported_path, FileAccess.WRITE)
    if unsupported_file != null:
        unsupported_file.store_string(JSON.stringify(unsupported_data))
        unsupported_file.close()
    _check(SAVE_CODEC.load(unsupported_id, role).is_empty(), "future save format is rejected without applying partial state")

    var malformed_id := "malformed_payload_test"
    var malformed_path := SAVE_CODEC._path_for(malformed_id)
    var malformed_file := FileAccess.open(malformed_path, FileAccess.WRITE)
    if malformed_file != null:
        malformed_file.store_string(JSON.stringify({
            "format_version": SAVE_CODEC.FORMAT_VERSION,
            "npc_id": malformed_id,
            "role": role,
            "state": ["not", "a", "dictionary"]
        }))
        malformed_file.close()
    _check(SAVE_CODEC.load(malformed_id, role).is_empty(), "non-object state payload is rejected")

    var save_path := ProjectSettings.globalize_path(SAVE_CODEC._path_for(npc_id))
    DirAccess.remove_absolute(save_path)
    DirAccess.remove_absolute(unsafe_path)
    DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt_path))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(unsupported_path))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(malformed_path))

    print("NPC SAVE CODEC TEST: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
