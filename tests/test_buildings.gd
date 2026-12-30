extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")
const BUILDING_SCRIPT = preload("res://scripts/building.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _diagnose_mesh_tree(root_node: Node, context: String) -> void:
    var stack: Array[Node] = [root_node]
    var null_mesh_paths: Array[String] = []
    var null_multimesh_paths: Array[String] = []
    var null_multimesh_base_paths: Array[String] = []
    while not stack.is_empty():
        var current: Node = stack.pop_back()
        if current is MeshInstance3D and (current as MeshInstance3D).mesh == null:
            null_mesh_paths.append(str(current.get_path()))
        elif current is MultiMeshInstance3D:
            var multi_instance := current as MultiMeshInstance3D
            if multi_instance.multimesh == null:
                null_multimesh_paths.append(str(current.get_path()))
            elif multi_instance.multimesh.mesh == null:
                null_multimesh_base_paths.append(str(current.get_path()))
        for child in current.get_children():
            stack.append(child)
    print("BUILDING_MESH_DIAGNOSTIC: context=%s null_mesh=%s null_multimesh=%s null_multimesh_base=%s" % [context, str(null_mesh_paths), str(null_multimesh_paths), str(null_multimesh_base_paths)])

func _check(condition: bool, message: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        push_error("FAIL: " + message)
    else:
        print("PASS: " + message)

func _run_tests() -> void:
    var headless := DisplayServer.get_name() == "headless"
    print("BUILDING_TEST_RENDER_MODE: ", DisplayServer.get_name())
    _check(GAME_SCRIPT.BUILDING_CATALOG.size() == 100, "catalog contains exactly 100 buildings")

    var terrain_counts := {}
    var building_names := {}
    for entry in GAME_SCRIPT.BUILDING_CATALOG:
        var terrain: String = entry["terrain"]
        terrain_counts[terrain] = terrain_counts.get(terrain, 0) + 1
        building_names[entry["name"]] = true
    _check(building_names.size() == 100, "all building names are unique")
    for terrain in ["Plains", "Forest", "Highlands", "Riverlands", "Marsh"]:
        _check(terrain_counts.get(terrain, 0) == 20, terrain + " has 20 catalog entries")
    _check(terrain_counts.size() == 5, "catalog uses exactly five terrain families")

    var rarity_total := 0.0
    var rarity_names := {}
    for rarity in GAME_SCRIPT.RARITIES:
        rarity_total += rarity["chance"]
        rarity_names[rarity["name"]] = true
    _check(is_equal_approx(rarity_total, 1.0), "rarity probabilities total 1.0")
    _check(rarity_names.size() == 7, "seven distinct rarity levels are defined")
    _check(GAME_SCRIPT.TRAITS.size() == 30, "30 building traits are defined")
    _check(GAME_SCRIPT.ROOF_NAMES.size() == 10, "10 roof variants are defined")

    print("BUILDING_DIAGNOSTIC_STAGE: before_game_spawn")
    var game = GAME_SCRIPT.new()
    root.add_child(game)
    await process_frame
    _diagnose_mesh_tree(game, "game_after_spawn")
    print("BUILDING_DIAGNOSTIC_STAGE: after_game_spawn")

    var rarity_results_valid := true
    for i in range(500):
        var picked: Dictionary = game._pick_rarity()
        if not rarity_names.has(picked.get("name", "")):
            rarity_results_valid = false
            break
    _check(rarity_results_valid, "rarity picker only returns declared rarity levels")

    var initial_wood: int = game.wood
    var initial_buildings: int = game.buildings.size()
    game._build_random()
    await process_frame
    _check(initial_buildings == 12, "game starts with the twelve-building starter village")
    _check(game.buildings.size() == initial_buildings + 1, "random build appends exactly one building to the starter village")
    _check(game.wood == initial_wood - 50, "random build spends exactly 50 wood")
    if game.buildings.size() == initial_buildings + 1:
        var built = game.buildings.back()
        _check(terrain_counts.has(built.terrain_type), "built structure uses a supported terrain family")
        var matching_entry_found := false
        for entry in GAME_SCRIPT.BUILDING_CATALOG:
            if entry["name"] == built.building_name and entry["terrain"] == built.terrain_type:
                matching_entry_found = true
                break
        _check(matching_entry_found, "built structure matches the catalog terrain")

    var roof_tests_passed := true
    for roof_index in range(GAME_SCRIPT.ROOF_NAMES.size()):
        var building = BUILDING_SCRIPT.new()
        building.roof_variant = roof_index
        building.variant_seed = roof_index + 100
        print("BUILDING_DIAGNOSTIC_STAGE: roof_%d_before_add" % roof_index)
        root.add_child(building)
        await process_frame
        _diagnose_mesh_tree(building, "roof_%d_after_ready" % roof_index)
        var valid_mesh_count := 0
        var null_mesh_names: Array[String] = []
        for child in building.get_children():
            if child is MeshInstance3D:
                var mesh_instance := child as MeshInstance3D
                if mesh_instance.mesh == null:
                    null_mesh_names.append(mesh_instance.name)
                elif headless or mesh_instance.mesh.get_surface_count() > 0:
                    # Surface count queries touch RenderingServer and are only valid
                    # in the software-rendered test pass, not with the dummy driver.
                    valid_mesh_count += 1
                else:
                    null_mesh_names.append(mesh_instance.name)
        var collision_node := building.get_node_or_null("CollisionShape3D") as CollisionShape3D
        var collision_valid := collision_node != null and collision_node.shape != null
        if not collision_valid or valid_mesh_count == 0:
            roof_tests_passed = false
            push_error("Roof %d failed: collision_valid=%s, valid_mesh_count=%d, null_meshes=%s" % [roof_index, str(collision_valid), valid_mesh_count, str(null_mesh_names)])
        print("BUILDING_DIAGNOSTIC_STAGE: roof_%d_before_free" % roof_index)
        building.queue_free()
        await process_frame
    _check(roof_tests_passed, "all 10 roof variants instantiate with a mesh and collision")

    print("BUILDING TESTS: %d checks, %d failures" % [checks, failures])
    game.queue_free()
    await process_frame
    quit(1 if failures > 0 else 0)
