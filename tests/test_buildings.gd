extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")
const BUILDING = preload("res://scripts/building.gd")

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
    var names := {}
    for entry in GAME_SCRIPT.BUILDING_CATALOG:
        terrain_counts[entry["terrain"]] = terrain_counts.get(entry["terrain"], 0) + 1
        names[entry["name"]] = true
    _check(names.size() == 100, "all building names are unique")
    for terrain in ["Plains", "Forest", "Highlands", "Riverlands", "Marsh"]:
        _check(terrain_counts.get(terrain, 0) == 20, terrain + " has 20 catalog entries")
    _check(terrain_counts.size() == 5, "exactly five terrain families exist")
    var rarity_total := 0.0
    var rarity_names := {}
    for rarity in GAME_SCRIPT.RARITIES:
        rarity_total += rarity["chance"]
        rarity_names[rarity["name"]] = true
    _check(is_equal_approx(rarity_total, 1.0), "rarity probabilities total 1.0")
    _check(rarity_names.size() == 7, "seven rarity levels are defined")
    _check(GAME_SCRIPT.TRAITS.size() == 30, "30 building traits are defined")
    _check(GAME_SCRIPT.ROOF_NAMES.size() == 10, "10 roof styles are defined")
    _check(GAME_SCRIPT.BOSS_BIOMES.size() == 5, "five boss biome concepts are registered")
    for roof_index in range(10):
        var building = BUILDING.new()
        building.roof_variant = roof_index
        building.variant_seed = roof_index + 1
        root.add_child(building)
        await process_frame
        var roof = building.get_node_or_null("Roof")
        var has_collision := false
        for child in building.get_children():
            if child is CollisionShape3D:
                has_collision = child.shape != null
        _check(roof is MeshInstance3D and roof.mesh != null, "roof variant %d has a mesh" % roof_index)
        _check(has_collision, "roof variant %d building has collision" % roof_index)
        building.free()
    print("BUILDING TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
