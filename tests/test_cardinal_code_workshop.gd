extends SceneTree

const Workshop = preload("res://scripts/cardinal/cardinal_code_workshop.gd")

func _initialize() -> void:
    var workshop = Workshop.new()
    var spec := {
        "id": "ashen_watchtower",
        "title": "Ashen Watchtower",
        "kind": "building",
        "description": "A lookout structure for the volcanic frontier.",
        "parameters": {"height": 18.0, "guard_slots": 4, "has_beacon": true}
    }
    var result: Dictionary = workshop.draft_module(spec)
    assert(result.get("ok", false), "A valid module must be staged: %s" % result)
    assert(result.get("status") == "staged_not_executed", "Drafts must never execute automatically")
    assert(FileAccess.file_exists(str(result["path"])), "The staged draft must exist")
    var source := FileAccess.get_file_as_string(str(result["path"]))
    assert(source.contains("const DEFINITION"), "Generated module must expose its definition")
    assert(source.contains("Ashen Watchtower"), "Generated module must preserve its title")
    assert(workshop.validate_module_source(source).get("ok", false), "Generated source must parse")

    var injected := spec.duplicate(true)
    injected["run_code"] = "OS.execute('bad')"
    assert(not workshop.draft_module(injected).get("ok", false), "Unknown fields must be rejected")
    var invalid_kind := spec.duplicate(true)
    invalid_kind["id"] = "bad_kind"
    invalid_kind["kind"] = "arbitrary_script"
    assert(not workshop.draft_module(invalid_kind).get("ok", false), "Unknown kinds must be rejected")
    var invalid_value := spec.duplicate(true)
    invalid_value["id"] = "bad_value"
    invalid_value["parameters"] = {"payload": ["not", "allowed"]}
    assert(not workshop.draft_module(invalid_value).get("ok", false), "Nested payloads must be rejected")
    print("CARDINAL CODE WORKSHOP: PASS")
    quit(0)
