extends SceneTree
const Designer = preload("res://scripts/cardinal/cardinal_entity_designer.gd")
const Factory = preload("res://scripts/cardinal/cardinal_entity_factory.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var designer = Designer.new()
    var spec: Dictionary = designer.design("village_family", 42, Vector3(12.0, 0.0, 8.0), "settlement_growth")
    _check(bool(spec["valid"]), "designer creates an NPC request using an existing brain role")
    _check(bool(spec["autonomous_brain"]) and not bool(spec["cardinal_mind_control"]), "created NPC retains independent brain")
    _check(spec["npc_id"] == designer.design("village_family", 42, Vector3(12.0, 0.0, 8.0))["npc_id"], "NPC identity is reproducible from its seed")
    _check(not bool(designer.design("king", 1, Vector3.ZERO)["valid"]), "unsupported NPC roles are rejected")
    _check(not bool(designer.design("village_family", 1, Vector3(INF, 0, 0))["valid"]), "non-finite spawn positions are rejected")
    var factory = Factory.new()
    var no_world: Dictionary = factory.spawn_npc(null, spec, {"approved": true}, {"approved": true})
    _check(not bool(no_world["approved"]), "factory rejects missing world")
    var no_approval: Dictionary = factory.spawn_npc(Node3D.new(), spec, {"approved": false}, {"approved": true})
    _check(not bool(no_approval["approved"]), "factory requires independent gate and safety approvals")
    print("CARDINAL ENTITY FACTORY TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
