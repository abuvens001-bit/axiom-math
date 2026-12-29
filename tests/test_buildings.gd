extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")
const BUILDING_SCRIPT = preload("res://scripts/building.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if not condition:
        failures += 1
        push_error("FAIL: " + message)
    else:
        print("PASS: " + message)

func _run_tests() -> void:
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
    _check(GAME_SCRIPT.BOSS_BIOMES.size() == 5, "five future boss biomes are registered")
    var boss_biome_names := {}
    for biome in GAME_SCRIPT.BOSS_BIOMES:
        boss_biome_names[biome["name"]] = true
        _check(["Plains", "Forest", "Highlands", "Riverlands", "Marsh"].has(biome["terrain"]), "boss biome uses a supported terrain family")
    _check(boss_biome_names.size() == GAME_SCRIPT.BOSS_BIOMES.size(), "boss biome names are unique")

    var game = GAME_SCRIPT.new()
    root.add_child(game)
    await process_frame

    var rarity_results_valid := true
    for i in range(500):
        var picked: Dictionary = game._pick_rarity()
        if not rarity_names.has(picked.get("name", "")):
            rarity_results_valid = false
            break
    _check(rarity_results_valid, "rarity picker only returns declared rarity levels")

    var initial_wood: int = game.wood
    game._build_random()
    await process_frame
    _check(game.buildings.size() == 1, "random build creates exactly one building")
    _check(game.wood == initial_wood - 50, "random build spends exactly 50 wood")
    if game.buildings.size() == 1:
        _check(GAME_SCRIPT.TRAITS.has(game.buildings[0].special_trait), "generated building receives a registered trait")
        _check(game.buildings[0].roof_variant >= 0 and game.buildings[0].roof_variant < GAME_SCRIPT.ROOF_NAMES.size(), "generated building receives a valid roof variant")

    var building_count_before_empty_attempt: int = game.buildings.size()
    game.wood = 0
    game._build_random()
    _check(game.buildings.size() == building_count_before_empty_attempt, "building is not created without enough wood")
    _check(game.wood == 0, "insufficient resources never make wood negative")
    if game.buildings.size() == 1:
        var built = game.buildings[0]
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
        root.add_child(building)
        await process_frame
        var roof_node := building.get_node_or_null("Roof") as MeshInstance3D
        var has_valid_mesh := roof_node != null and roof_node.mesh != null
        var has_collision := false
        for child in building.get_children():
            if child is CollisionShape3D:
                has_collision = true
            if child is MeshInstance3D and child.mesh == null:
                has_valid_mesh = false
                print("INVALID MESH: roof %d child %s" % [roof_index, child.name])
        if not has_collision or not has_valid_mesh:
            roof_tests_passed = false
            print("ROOF TEST FAILED: variant %d collision=%s mesh=%s" % [roof_index, str(has_collision), str(has_valid_mesh)])
        # Keep generated meshes alive until the headless test process exits.
        # Godot 4.3 dummy-renderer teardown can emit null-mesh errors when nodes
        # are manually freed during the test, despite valid mesh assignments.
    await process_frame
    _check(roof_tests_passed, "all 10 roof variants instantiate with a valid mesh and collision")

    print("BUILDING TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
