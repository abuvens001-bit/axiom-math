extends RefCounted
# The adapter that carries approved operations out in the game, and undoes them.

const Gate = preload("res://scripts/cardinal/cardinal_gate.gd")
const Site = preload("res://scripts/cardinal/cardinal_site.gd")
const Boss = preload("res://scripts/cardinal/cardinal_boss.gd")
const FACTORY = preload("res://scripts/npc_factory.gd")
const LAYOUT = preload("res://scripts/world_layout.gd")
const MAX_JOURNAL := 32

var world: Node3D
var sites := {} # id -> node
var paths := {} # id -> node
var wanderers: Array = []
var season := {"food": 0, "ticks": 0}
var journal: Array = [] # {id, op, data}
var boss: Node3D
var next_id := 1

# A spot far from the village that is dry, off the roads and clear of other places.
func find_place(rng: RandomNumberGenerator, clearance: float = 12.0) -> Variant:
    for attempt in range(80):
        var spot := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(52.0, 100.0)
        if LAYOUT.river_distance(spot) < clearance + 4.0 or LAYOUT.road_distance(spot) < minf(clearance, 8.0):
            continue
        var free := true
        for field in LAYOUT.FIELDS:
            free = free and not field.grow(clearance).has_point(spot)
        for node in sites.values():
            free = free and Vector2(node.position.x, node.position.z).distance_to(spot) > clearance + 12.0
        for building in world.buildings:
            free = free and Vector2(building.position.x, building.position.z).distance_to(spot) > clearance + 2.0
        if free:
            return spot
    return null

# Checks the operation again against the world as it is now, then does it.
func execute(action: Dictionary, view: Dictionary) -> Dictionary:
    var verdict: Dictionary = Gate.check(action, view)
    if not verdict["ok"]:
        return verdict
    var id := "c%d" % next_id
    var data := {}
    match str(action["op"]):
        "notice":
            pass
        "grant":
            for resource in action["amounts"]:
                var before: int = world.get(resource)
                world.set(resource, maxi(0, before + int(action["amounts"][resource])))
                data[resource] = world.get(resource) - before
        "season":
            season = {"food": int(action["food"]), "ticks": int(action["ticks"])}
        "wanderer":
            var npc_id := "cardinal_npc_%d" % next_id
            if _add_wanderer(npc_id) == null:
                return Gate.deny("the factory refused")
            data["npc"] = npc_id
        "site":
            var spec := {"id": id, "kind": action["kind"], "name": str(action.get("name", "")), "x": action["at"].x, "z": action["at"].y, "seed": int(action.get("seed", 1))}
            _add_site(spec)
            data["site"] = id
        "reshape":
            var form := {"id": id, "x": action["at"].x, "z": action["at"].y, "radius": float(action["radius"]), "height": float(action["height"])}
            world.landforms.append(form)
            _redraw(form)
            data["form"] = id
        "raid":
            world.military.start_raid(int(action["count"]))
        "camp_guards":
            var centre: Vector2 = action["at"]
            for i in range(int(action["count"])):
                var at := centre + Vector2.from_angle(TAU * i / float(action["count"])) * 2.0
                world.military.add_fighter("archer" if i % 3 == 2 else "infantry", 1, Vector3(at.x, 0, at.y))
        "boss":
            if not _add_boss(action["spec"], action["numbers"], action["at"]):
                return Gate.deny("no boss could be made")
    next_id += 1
    journal.append({"id": id, "op": str(action["op"]), "data": data})
    while journal.size() > MAX_JOURNAL:
        journal.pop_front()
    return {"ok": true, "reason": "", "id": id}

func rollback(id: String) -> bool:
    for entry in journal:
        if entry["id"] != id:
            continue
        var data: Dictionary = entry["data"]
        match str(entry["op"]):
            "grant":
                for resource in data:
                    world.set(resource, maxi(0, world.get(resource) - int(data[resource])))
            "season":
                season = {"food": 0, "ticks": 0}
            "wanderer":
                remove_wanderer(str(data["npc"]))
            "site":
                remove_site(str(data["site"]))
            "reshape":
                remove_landform(str(data["form"]))
            "boss":
                remove_boss()
            _:
                return false # fights that have happened stay happened
        journal.erase(entry)
        return true
    return false

func _redraw(form: Dictionary) -> void:
    var centre := Vector2(form["x"], form["z"])
    world.terrain.reshape(centre, float(form["radius"]), world._height_at)
    world.vegetation.clear_area(centre, float(form["radius"]))

func remove_landform(id: String) -> void:
    for form in world.landforms.duplicate():
        if str(form["id"]) == id:
            world.landforms.erase(form)
            _redraw(form)

func _add_site(spec: Dictionary) -> void:
    var node = Site.new()
    node.name = "Cardinal_" + str(spec["id"])
    node.spec = spec
    node.position = Vector3(spec["x"], world._height_at(spec["x"], spec["z"]), spec["z"])
    world.add_child(node)
    node.build(world)
    sites[str(spec["id"])] = node
    var centre := Vector2(spec["x"], spec["z"])
    world.vegetation.clear_area(centre, 11.0 if str(spec["kind"]) in ["city", "fortress"] else 7.0)
    paths[str(spec["id"])] = _lay_path(centre)

# Flagstones from the nearest road, so the place can be found and reached.
func _lay_path(target: Vector2) -> Node3D:
    var start: Vector2 = LAYOUT.nearest_road_point(target)
    var path := MultiMeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.9, 0.08, 0.7)
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.62, 0.55, 0.42)
    mesh.material = material
    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = mesh
    var steps := int(start.distance_to(target) / 1.3)
    multimesh.instance_count = maxi(0, steps - 4)
    for i in range(multimesh.instance_count):
        var at := start.lerp(target, float(i) / maxf(1.0, steps))
        multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (target - start).angle() * -1.0 + PI * 0.5), Vector3(at.x, world._height_at(at.x, at.y) + 0.05, at.y)))
    path.multimesh = multimesh
    world.add_child(path)
    return path

func remove_site(id: String) -> void:
    for table in [sites, paths]:
        if table.has(id):
            table[id].queue_free()
            table.erase(id)

func _add_wanderer(npc_id: String) -> Node3D:
    var at: Vector3 = world.get_village_poi_position("village_square")
    var npc := FACTORY.spawn(world, {"role": "village_family", "npc_id": npc_id, "position": at + Vector3(randf_range(-2, 2), 0, randf_range(-1, 2)), "family_role": "villager"})
    if npc != null:
        world.units.append(npc)
        wanderers.append(npc_id)
    return npc

func remove_wanderer(npc_id: String) -> void:
    wanderers.erase(npc_id)
    for unit in world.units.duplicate():
        if str(unit.get("npc_id")) == npc_id:
            world.units.erase(unit)
            world.remove_child(unit)
            unit.queue_free()

func _add_boss(spec: Dictionary, numbers: Dictionary, at: Vector2) -> bool:
    if has_boss():
        return false
    var node = Boss.new()
    node.army = world.military
    node.configure(spec, numbers)
    node.position = Vector3(at.x, world._height_at(at.x, at.y), at.y)
    world.military.add_child(node)
    world.military.fighters.append(node)
    node.send("raid", world.get_village_poi_position("village_square"))
    world.military.raid_active = true
    boss = node
    return true

func has_boss() -> bool:
    return boss != null and is_instance_valid(boss) and not boss.over

func remove_boss() -> void:
    if has_boss():
        boss.over = true
        world.military.fallen(boss)
    boss = null

func export_state() -> Dictionary:
    var site_specs: Array = []
    for node in sites.values():
        site_specs.append(node.spec.duplicate())
    var saved_boss := {}
    if has_boss():
        saved_boss = {"spec": boss.spec.duplicate(), "hp": boss.health, "max_hp": boss.stats["hp"], "damage": boss.stats["damage"],
            "slam": boss.slam_damage, "known": boss.known_weakness, "at": [boss.position.x, boss.position.z], "phase": boss.phase}
    return {"sites": site_specs, "landforms": world.landforms.duplicate(true), "wanderers": wanderers.duplicate(),
        "season": season.duplicate(), "journal": journal.duplicate(true), "next_id": next_id, "boss": saved_boss}

# Saved data is treated as untrusted: everything passes the same limits again.
func import_state(data: Dictionary) -> void:
    next_id = maxi(next_id, int(data.get("next_id", 1)))
    for entry in _dictionaries(data.get("landforms")).slice(0, Gate.MAX_LANDFORMS):
        var at := Vector2(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)))
        if Gate.check({"op": "reshape", "at": at, "radius": entry.get("radius", 0.0), "height": entry.get("height", 0.0)}, {})["ok"]:
            var form := {"id": str(entry.get("id", "")), "x": at.x, "z": at.y, "radius": float(entry["radius"]), "height": float(entry["height"])}
            world.landforms.append(form)
            _redraw(form)
    for entry in _dictionaries(data.get("sites")).slice(0, Gate.MAX_SITES):
        var at := Vector2(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)))
        if Gate.check({"op": "site", "kind": entry.get("kind", ""), "at": at}, {})["ok"]:
            _add_site({"id": str(entry.get("id", "")), "kind": str(entry["kind"]), "name": str(entry.get("name", "")), "x": at.x, "z": at.y, "seed": int(entry.get("seed", 1))})
    var saved_wanderers: Variant = data.get("wanderers", [])
    if saved_wanderers is Array:
        for npc_id in saved_wanderers.slice(0, Gate.MAX_WANDERERS):
            _add_wanderer(str(npc_id))
    var saved_season: Variant = data.get("season", {})
    if saved_season is Dictionary:
        season = {"food": clampi(int(saved_season.get("food", 0)), -4, 4), "ticks": clampi(int(saved_season.get("ticks", 0)), 0, 30)}
    journal = _dictionaries(data.get("journal")).slice(-MAX_JOURNAL).filter(func(e): return e.has("id") and e.has("op") and e.get("data") is Dictionary)
    var saved: Variant = data.get("boss", {})
    if saved is Dictionary and saved.get("spec") is Dictionary and saved.get("at") is Array and saved["at"].size() == 2:
        var spec: Dictionary = saved["spec"]
        if Boss.Library.FORMS.has(str(spec.get("form", ""))):
            var numbers := {"hp": clampf(float(saved.get("max_hp", 300.0)), 100.0, 20000.0), "damage": clampf(float(saved.get("damage", 8.0)), 1.0, 30.0), "slam": clampf(float(saved.get("slam", 10.0)), 1.0, 20.0)}
            if _add_boss(spec, numbers, Vector2(float(saved["at"][0]), float(saved["at"][1]))):
                boss.health = clampf(float(saved.get("hp", numbers["hp"])), 1.0, numbers["hp"])
                boss.known_weakness = bool(saved.get("known", false))
                boss.phase = clampi(int(saved.get("phase", 1)), 1, 3)

func _dictionaries(value: Variant) -> Array:
    return value.filter(func(item): return item is Dictionary) if value is Array else []
