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
    _check(restored == state, "nested NPC state survives a complete save/load roundtrip")
    _check(SAVE_CODEC.load(npc_id, "common_knight").is_empty(), "save cannot be loaded under a different role")
    _check(SAVE_CODEC.load("different_npc", role).is_empty(), "save cannot be loaded under a different identity")

    var unsafe_id := "../codec_outside"
    _check(SAVE_CODEC.save(unsafe_id, role, {"safe": true}), "path-like NPC identity is safely encoded")
    _check(SAVE_CODEC.load(unsafe_id, role).get("safe", false), "encoded path-like identity restores from its own save")
    var unsafe_path := ProjectSettings.globalize_path(SAVE_CODEC._path_for(unsafe_id))
    _check(unsafe_path.begins_with(ProjectSettings.globalize_path("user://npc_saves/")), "encoded identity remains inside the NPC save directory")

    var invalid_id_result := SAVE_CODEC.save("", role, state)
    _check(not invalid_id_result, "empty NPC identity is rejected")
    var save_path := ProjectSettings.globalize_path(SAVE_CODEC._path_for(npc_id))
    DirAccess.remove_absolute(save_path)
    DirAccess.remove_absolute(unsafe_path)

    print("NPC SAVE CODEC TEST: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
