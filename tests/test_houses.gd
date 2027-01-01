extends SceneTree

const IDS := ["cottage", "townhouse", "smithy", "merchant", "lodge"]
const DIR := "res://assets/3d/houses/"
const BUILDING := "res://scripts/building.gd"
var failures := 0
var report: Dictionary

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    print(("PASS: " if ok else "FAIL: ") + label)
    if not ok:
        failures += 1

func _vec(values: Array) -> Vector3:
    return Vector3(values[0], values[1], values[2])

func _remove_save() -> void:
    var codec = load("res://scripts/npc_save_codec.gd")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(codec._path_for("nexora_village_world")))

# Transform of a node relative to the model root, through every parent in between.
func _relative(node: Node3D, ancestor: Node) -> Transform3D:
    var result := node.transform
    var parent := node.get_parent()
    while parent != ancestor:
        result = (parent as Node3D).transform * result
        parent = parent.get_parent()
    return result

func _wait_physics(frames := 3) -> void:
    for i in range(frames):
        await physics_frame

func _walker(at: Vector3) -> CharacterBody3D:
    var body := CharacterBody3D.new()
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = load("res://scripts/unit.gd").BODY_RADIUS # as wide as a resident
    capsule.height = 1.4
    collision.shape = capsule
    collision.position.y = 0.72
    body.add_child(collision)
    root.add_child(body)
    body.position = at
    return body

func _blocked(from: Vector3, to: Vector3) -> bool:
    var body := _walker(from)
    await _wait_physics()
    var hit := body.test_move(body.global_transform, to - from)
    body.free()
    return hit

func _climb(from: Vector3, to: Vector3) -> Vector3:
    var body := _walker(from)
    body.floor_max_angle = deg_to_rad(46.0)
    body.floor_snap_length = 0.2
    var direction := signf(to.x - from.x)
    for i in range(360):
        await physics_frame
        if (to.x - body.position.x) * direction <= 0.02:
            break
        body.velocity = Vector3(direction * 1.6, body.velocity.y - 9.8 / 60.0, 0.0)
        body.move_and_slide()
    var reached := body.position
    body.free()
    return reached

# Flood fill of everywhere a person can stand on one floor, starting at `start`.
func _reachable(house: Node3D, start: Vector3) -> Array:
    var space := house.get_world_3d().direct_space_state
    var capsule := CapsuleShape3D.new()
    capsule.radius = load("res://scripts/unit.gd").BODY_RADIUS
    capsule.height = 1.25
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = capsule
    var step := 0.1
    var seen := {Vector2i.ZERO: true}
    var queue: Array[Vector2i] = [Vector2i.ZERO]
    var cells: Array = []
    while not queue.is_empty() and cells.size() < 3000:
        var cell: Vector2i = queue.pop_back()
        var point := start + Vector3(cell.x * step, 0, cell.y * step)
        cells.append(point)
        for move in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
            var next: Vector2i = cell + move
            if seen.has(next):
                continue
            seen[next] = true
            var target := start + Vector3(next.x * step, 0, next.y * step)
            if absf(target.x) > 3.0 or absf(target.z) > 2.5:
                continue
            query.transform = Transform3D(Basis.IDENTITY, target + Vector3(0, 0.82, 0))
            var down := PhysicsRayQueryParameters3D.create(target + Vector3(0, 0.3, 0), target + Vector3(0, -0.45, 0))
            if space.intersect_shape(query, 1).is_empty() and not space.intersect_ray(down).is_empty():
                queue.append(next)
    return cells

func _near(cells: Array, point: Vector3) -> bool:
    return cells.any(func(c): return Vector2(c.x - point.x, c.z - point.z).length() < 0.16)

func _check_model(id: String, sizes: Dictionary) -> void:
    _check(ResourceLoader.exists(DIR + id + ".glb"), id + " model is imported")
    var model: Node3D = load(DIR + id + ".glb").instantiate()
    var bounds := AABB()
    var first := true
    var surfaces := 0
    var textured := 0
    var interior_triangles := 0
    var far := model.find_child("Far", true, false) as MeshInstance3D
    _check(far != null and far.mesh.get_surface_count() == 1, id + " has a one-surface distant stand-in")
    _check(int(report[id]["far_triangles"]) < int(report[id]["triangles"]) / 4, "%s stand-in is light (%d triangles)" % [id, int(report[id]["far_triangles"])])
    for node in model.find_children("*", "MeshInstance3D", true, false):
        if node == far:
            continue
        var mesh: Mesh = node.mesh
        var box := _relative(node, model) * mesh.get_aabb()
        bounds = box if first else bounds.merge(box)
        first = false
        for i in range(mesh.get_surface_count()):
            var material := mesh.surface_get_material(i) as BaseMaterial3D
            surfaces += 1
            if material != null and material.albedo_texture != null and material.normal_texture != null:
                textured += 1
            if str(node.get_parent().name) == "Interior":
                interior_triangles += mesh.surface_get_array_index_len(i) / 3
            if material != null and material.resource_name == "glass":
                _check(material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, id + " glass is see-through")
    _check(surfaces >= 6 and textured == surfaces, "%s: %d surfaces, all with albedo and normal textures" % [id, surfaces])
    for group in ["Shell", "Roof", "Interior"]:
        _check(model.find_child(group, true, false) != null, "%s has a %s group" % [id, group])
    _check(interior_triangles > 1500, "%s interior is real geometry (%d triangles)" % [id, interior_triangles])
    _check(bounds.size.x < 7.0 and bounds.size.z < 6.0 and bounds.size.y > 3.5 and bounds.size.y < 8.5, "%s size %s is house sized" % [id, bounds.size])
    _check(bounds.position.y > -0.4, id + " stands on the ground")
    _check(int(report[id]["triangles"]) > 5000 and int(report[id]["triangles"]) < 80000, "%s triangles %d within mobile budget" % [id, int(report[id]["triangles"])])
    print("METRICS %s: bytes=%d triangles=%d mesh_primitives=%d materials=%d embedded_images=%d embedded_image_bytes=%d" % [
        id, report[id]["bytes"], report[id]["triangles"], report[id]["mesh_primitives"], report[id]["materials"],
        report[id]["embedded_images"], report[id]["embedded_image_bytes"]])
    sizes[id] = bounds.size
    model.free()

# Doors, windows, rooms and stairs of one house standing alone on a flat floor.
func _check_house(id: String) -> void:
    var data: Dictionary = report[id]
    var ground := StaticBody3D.new()
    var ground_shape := CollisionShape3D.new()
    var slab := BoxShape3D.new()
    slab.size = Vector3(30, 1, 30)
    ground_shape.shape = slab
    ground.add_child(ground_shape)
    ground.position.y = -0.52
    root.add_child(ground)
    var house = load(BUILDING).new()
    house.model_id = id
    root.add_child(house)
    await _wait_physics()

    var shapes: Array = house.get_children().filter(func(n): return n is CollisionShape3D)
    var matching: bool = shapes.size() == data["collision"].size()
    if matching:
        for i in range(shapes.size()):
            var wanted: Dictionary = data["collision"][i]
            matching = matching and shapes[i].position.is_equal_approx(_vec(wanted["position"])) \
                and (shapes[i].shape as BoxShape3D).size.is_equal_approx(_vec(wanted["size"])) \
                and is_equal_approx(shapes[i].rotation.z, float(wanted["tilt"]))
    _check(house is StaticBody3D and matching, "%s: all %d collision boxes match the model data" % [id, data["collision"].size()])

    _check(house.doors.size() == data["doors"].size() and house.doors.size() >= 1, "%s has %d working doors" % [id, house.doors.size()])
    for entry in data["doors"]:
        var door_name := str(entry["name"])
        var body: Node3D = house.doors[door_name]["body"]
        var closed_center: Vector3 = body.to_global(_vec(entry["offset"]))
        _check(body.position.is_equal_approx(_vec(entry["hinge"])) and body.find_child(door_name, false, false) != null,
            "%s %s pivots on its hinge and carries its own mesh" % [id, door_name])
        # Only doorways a person fits through are walked; narrower ones are storage.
        var walkable: bool = float(entry["size"][0]) >= 0.7
        var foot := Vector3(closed_center.x, float(entry["hinge"][1]) - 0.08, closed_center.z)
        var outside := foot + Vector3(0, 0, 0.55)
        var inside := foot + Vector3(0, 0, -0.6)
        if bool(entry["upper"]):
            outside.z = closed_center.z + 0.34
        if walkable:
            _check(await _blocked(outside, inside), "%s %s blocks the doorway when closed" % [id, door_name])
        house.set_door_open(door_name, true, true)
        await _wait_physics()
        var open_center: Vector3 = body.to_global(_vec(entry["offset"]))
        _check(open_center.distance_to(closed_center) > 0.3 and open_center.z < closed_center.z,
            "%s %s swings into the house" % [id, door_name])
        if walkable:
            _check(not await _blocked(outside, inside), "%s %s can be walked through when open" % [id, door_name])
        house.set_door_open(door_name, false, true)
        await _wait_physics()
        _check(body.to_global(_vec(entry["offset"])).is_equal_approx(closed_center), "%s %s closes again" % [id, door_name])

    var panes := 0
    var space: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
    for window in data["windows"]:
        var query := PhysicsRayQueryParameters3D.create(_vec(window["outside"]), _vec(window["inside"]))
        var hit := space.intersect_ray(query)
        if not hit.is_empty() and hit["collider"] == house:
            panes += 1
    _check(panes == data["windows"].size() and panes >= 2, "%s: %d of %d windows are solid" % [id, panes, data["windows"].size()])

    for passage in data["passages"]:
        _check(not await _blocked(_vec(passage["from"]) + Vector3(0, 0.12, 0), _vec(passage["to"]) + Vector3(0, 0.12, 0)),
            "%s: room passage at %s is free" % [id, passage["from"]])
    _check(data["passages"].size() >= 1, id + " has connected rooms")
    for stair in data["stairs"]:
        var reached: Vector3 = await _climb(_vec(stair["from"]) + Vector3(0, 0.05, 0), _vec(stair["to"]))
        _check(reached.y > float(stair["to"][1]) - 0.25, "%s: stairs lead upstairs (reached %s)" % [id, reached])
        var down: Vector3 = await _climb(reached + Vector3(0, 0.02, 0), _vec(stair["from"]))
        _check(down.y < 0.45, "%s: stairs lead back down (reached %s)" % [id, down])
        var landing := Vector3(float(stair["to"][0]) + 0.1, float(stair["to"][1]), float(stair["to"][2]))
        var upstairs := _reachable(house, landing)
        for passage in data["passages"]:
            if float(passage["from"][1]) > 1.0:
                _check(_near(upstairs, _vec(passage["from"])) and _near(upstairs, _vec(passage["to"])),
                    "%s: both upper rooms are reachable from the stairs (%d spots)" % [id, upstairs.size()])
        var beside := Vector3(0.4, float(stair["to"][1]) + 0.05, float(stair["to"][2]) + 0.8)
        _check(await _blocked(beside, beside + Vector3(0, 0, -0.8)), id + ": a railing guards the stairwell")

    house.set_door_open("Door_0", true, true)
    var lamps: Array = house.get_children().filter(func(n): return n is OmniLight3D)
    _check(lamps.size() >= 2 and lamps.all(func(l): return l.visible), id + " interior is lit when opened")
    house.set_view_level(1)
    _check(not house.get_node("HouseModel").find_child("Roof", true, false).visible, id + " roof can be removed to look inside")
    house.set_view_level(0)
    house.free()
    ground.free()
    await _wait_physics()

func _new_world() -> Node:
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    for frame in range(5):
        await process_frame
    return world

func _placed(world: Node) -> Dictionary:
    var placed := {}
    for building in world.buildings:
        if building.get_node_or_null("HouseModel") != null:
            placed[placed.size()] = [building.model_id, building.position, building.rotation.y]
            var plot: int = world.LAYOUT.PLOTS.find(Vector2(building.position.x, building.position.z))
            _check(plot >= 0 and is_equal_approx(wrapf(building.rotation.y - world.LAYOUT.facing(plot), -PI, PI) + 1.0, 1.0), building.model_id + " turns its front to the street")
    return placed

func _picture(path: String, width: int) -> Image:
    for frame in range(4):
        await RenderingServer.frame_post_draw
    var image: Image = root.get_texture().get_image()
    image.convert(Image.FORMAT_RGB8)
    image.resize(width, width * 9 / 16)
    image.save_png(path)
    return image

func _run() -> void:
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(DIR + "houses.json"))
    _check(parsed is Dictionary, "houses.json is readable")
    report = parsed
    var sizes := {}
    for id in IDS:
        _check_model(id, sizes)
    var distinct := {}
    for id in sizes:
        distinct[sizes[id].snapped(Vector3.ONE * 0.1)] = true
    _check(distinct.size() == IDS.size(), "all five silhouettes have different dimensions")
    for id in IDS:
        await _check_house(id)

    var missing = load(BUILDING).new()
    missing.model_id = "missing"
    root.add_child(missing)
    _check(missing.get_node_or_null("HouseModel") == null and missing.get_node_or_null("CollisionShape3D") != null and not missing.has_interior,
        "an unknown model falls back to the procedural building")
    missing.free()

    _remove_save()
    var world = await _new_world()
    var placed := _placed(world)
    _check(placed.size() == 8 and IDS.all(func(id): return placed.values().any(func(v): return v[0] == id)), "all five house designs stand on eight plots")
    world._save_world_state(true)
    world.queue_free()
    await process_frame
    world = await _new_world()
    _check(_placed(world) == placed, "model ids, positions and rotations survive a reload")

    var level := true
    for building in world.buildings:
        if not building.has_interior:
            continue
        for dx in [-3.0, 0.0, 3.0]:
            for dz in [-2.5, 0.0, 2.5]:
                var point: Vector3 = building.position + Vector3(dx, 0, dz)
                level = level and absf(world._height_at(point.x, point.z) - building.position.y) < 0.02
    _check(level, "the ground is level under all five houses")

    var headless := DisplayServer.get_name() == "headless"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
    # A separate frame with all five houses; the HUD is hidden so it covers none.
    var overlays := world.find_children("*", "CanvasLayer", true, false)
    for overlay in overlays:
        overlay.visible = false
    # Distance fog is switched off for this one documentation frame only.
    var environment: Environment = world.find_children("*", "WorldEnvironment", true, false)[0].environment
    var fog := environment.fog_enabled
    environment.fog_enabled = false
    world.camera.look_at_from_position(Vector3(-2, 27, 42), Vector3(-2, 0, 9))
    if not headless:
        var village := await _picture("res://build/houses-village.png", 1280)
        print("RENDER INFO: draw_calls=%d primitives=%d texture_mem_mb=%.1f" % [
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
        village.resize(960, 540)
        print("VILLAGE_BASE64:", Marshalls.raw_to_base64(village.save_jpg_to_buffer(0.72)))

    environment.fog_enabled = fog
    var indoors := 0
    for unit in world.units:
        for building in world.buildings:
            if building.has_interior:
                var local: Vector3 = building.to_local(unit.global_position)
                if absf(local.x) < 1.9 and absf(local.z) < 1.5:
                    indoors += 1
    _check(indoors == 0, "no resident starts inside a house")

    # A real tap on a door, through the camera, opens it.
    var house = world.buildings.filter(func(b): return b.model_id == "cottage")[0]
    house.update_detail(house.global_position + Vector3(0, 200, 0), 30.0)
    _check(house.get_node("HouseModel").find_child("Far", true, false).visible and not house.get_node("HouseModel").find_child("Shell", true, false).visible, "a distant house switches to its stand-in")
    house.update_detail(house.global_position + Vector3(0, 8, 0), 30.0)
    _check(house.get_node("HouseModel").find_child("Shell", true, false).visible, "a near house shows full detail")
    var door_body: Node3D = house.doors["Door_0"]["body"]
    var door_point: Vector3 = door_body.to_global(_vec(report["cottage"]["doors"][0]["offset"]))
    world.camera.look_at_from_position(door_point + house.global_basis.z.normalized() * 5.0 + Vector3(0, 0.5, 0), door_point)
    await _wait_physics()
    await process_frame
    world._select_or_move(world.camera.unproject_position(door_point))
    _check(house.is_door_open("Door_0"), "tapping the cottage door opens it")

    if not headless:
        var sheet := Image.create(1280, 1440, false, Image.FORMAT_RGB8)
        var cell := 0
        var shown := {}
        for building in world.buildings:
            if not building.has_interior or shown.has(building.model_id):
                continue
            shown[building.model_id] = true
            for door_name in building.doors:
                building.set_door_open(door_name, true, true)
            building.set_view_level(2 if building.get_node("HouseModel").find_child("Upper", true, false) != null else 1)
            var centre: Vector3 = building.global_position + Vector3(0, 0.6, 0)
            var front: Vector3 = building.global_basis.z.normalized()
            world.camera.look_at_from_position(centre + front * 4.6 + Vector3(0, 6.2, 0), centre)
            var inside := await _picture("res://build/inside-%s.png" % building.model_id, 1280)
            inside.resize(640, 360)
            sheet.blit_rect(inside, Rect2i(0, 0, 640, 360), Vector2i((cell % 2) * 640, (cell / 2) * 360))
            cell += 1
            if building.view_level == 2: # also show the furnished upper storey
                building.set_view_level(1)
                var above: Vector3 = building.global_position + Vector3(0, 3.0, 0)
                world.camera.look_at_from_position(above + front * 3.6 + Vector3(0, 6.0, 0), above)
                var upper := await _picture("res://build/inside-%s-upper.png" % building.model_id, 1280)
                upper.resize(640, 360)
                sheet.blit_rect(upper, Rect2i(0, 0, 640, 360), Vector2i((cell % 2) * 640, (cell / 2) * 360))
                cell += 1
            building.set_view_level(0)
        # The last cell shows the doors themselves, standing open.
        var front_view: Vector3 = house.global_position + Vector3(0, 1.3, 0)
        world.camera.look_at_from_position(front_view + house.global_basis.z.normalized() * 6.0 + Vector3(1.0, 0.8, 0), front_view)
        var opened := await _picture("res://build/door-open.png", 1280)
        opened.resize(640, 360)
        sheet.blit_rect(opened, Rect2i(0, 0, 640, 360), Vector2i(640, 1080))
        sheet.save_png("res://build/houses-interiors.png")
        print("INSIDE_BASE64:", Marshalls.raw_to_base64(sheet.save_jpg_to_buffer(0.68)))
    world.queue_free()
    await process_frame
    _remove_save()
    print("HOUSE TESTS: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
