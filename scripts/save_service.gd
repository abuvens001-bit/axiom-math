extends RefCounted
class_name SaveService

static func save_game(path: String, game: Node) -> Error:
    var config := ConfigFile.new()
    config.set_value("meta", "schema_version", 2)
    config.set_value("resources", "gold", game.gold)
    config.set_value("resources", "wood", game.wood)
    config.set_value("resources", "food", game.food)
    config.set_value("resources", "stone", game.stone)
    var saved_buildings: Array[Dictionary] = []
    for building in game.buildings:
        if not is_instance_valid(building):
            continue
        saved_buildings.append({"name": building.building_name, "terrain": building.terrain_type, "rarity": building.rarity, "trait": building.special_trait, "roof": building.roof_variant, "seed": building.variant_seed, "x": building.position.x, "y": building.position.y, "z": building.position.z, "rotation": building.rotation.y, "scale_x": building.scale.x, "scale_y": building.scale.y, "scale_z": building.scale.z})
    config.set_value("world", "buildings", saved_buildings)
    config.set_value("world", "rng_state", game.rng.state)
    if game.camera != null:
        config.set_value("world", "camera_position", [game.camera.position.x, game.camera.position.y, game.camera.position.z])
        config.set_value("world", "camera_rotation", [game.camera.rotation.x, game.camera.rotation.y, game.camera.rotation.z])
    var saved_units: Array[Dictionary] = []
    for unit in game.units:
        if is_instance_valid(unit):
            saved_units.append({"x": unit.position.x, "y": unit.position.y, "z": unit.position.z, "rotation": unit.rotation.y})
    config.set_value("world", "units", saved_units)
    return config.save(path)

static func load_game(path: String) -> Dictionary:
    var config := ConfigFile.new()
    if config.load(path) != OK:
        return {}
    return {"schema_version": config.get_value("meta", "schema_version", 1), "gold": config.get_value("resources", "gold", 250), "wood": config.get_value("resources", "wood", 180), "food": config.get_value("resources", "food", 120), "stone": config.get_value("resources", "stone", 100), "buildings": config.get_value("world", "buildings", []), "rng_state": config.get_value("world", "rng_state", 0), "camera_position": config.get_value("world", "camera_position", []), "camera_rotation": config.get_value("world", "camera_rotation", []), "units": config.get_value("world", "units", [])}
