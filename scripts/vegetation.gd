extends RefCounted
# Trees, bushes, flowers, stones, fields and village details. Everything is
# low-poly vertex-coloured geometry drawn with MultiMesh in 64 m cells.

const LAYOUT = preload("res://scripts/world_layout.gd")
const CELL := 64.0

var terrain
var random := RandomNumberGenerator.new()
var material := StandardMaterial3D.new()
var cells := {} # [kind, cell] -> Array of [Transform3D, Color]
var meshes := {}
var instances: Array[MultiMeshInstance3D] = []
var prop_body: StaticBody3D

# kind: visible distance, casts a shadow
const KINDS := {
    "oak": [190.0, true], "birch": [190.0, true], "pine": [190.0, true], "fruit": [130.0, true],
    "bush": [95.0, true], "flowers": [52.0, false], "tuft": [50.0, false], "pebble": [55.0, false],
    "boulder": [130.0, true], "reeds": [85.0, false], "wheat": [90.0, false], "cabbage": [70.0, false],
    "fence": [90.0, false],
}

func build(world: Node3D, terrain_ref) -> void:
    terrain = terrain_ref
    random.seed = 90210
    material.vertex_color_use_as_albedo = true
    material.vertex_color_is_srgb = true
    material.roughness = 1.0
    material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    _make_meshes()
    _plant_forests()
    _plant_village_greenery()
    _plant_fields()
    prop_body = StaticBody3D.new()
    prop_body.name = "VillagePropColliders"
    world.add_child(prop_body)
    var root := Node3D.new()
    root.name = "Vegetation"
    world.add_child(root)
    for key in cells:
        _commit(root, key[0], key[1], cells[key])
    _village_details(world)

func set_quality(density: float, range_factor: float, shadows: bool) -> void:
    for instance in instances:
        var kind: String = instance.get_meta("kind")
        var total: int = instance.multimesh.instance_count
        var scaled := kind in ["oak", "birch", "pine", "bush", "flowers", "tuft", "pebble", "reeds"]
        instance.multimesh.visible_instance_count = int(ceil(total * density)) if scaled else total
        instance.visibility_range_end = float(KINDS[kind][0]) * range_factor
        instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and KINDS[kind][1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Removes plants where a new building goes up.
func clear_area(centre: Vector2, radius: float) -> void:
    for instance in instances:
        var multimesh := instance.multimesh
        for i in range(multimesh.instance_count):
            var transform := multimesh.get_instance_transform(i)
            var at := instance.position + transform.origin
            if Vector2(at.x, at.z).distance_to(centre) < radius:
                multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), transform.origin))

func _place(kind: String, p: Vector2, scale: float, tint := 0.12, yaw := -1.0) -> void:
    var cell := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
    var key := [kind, cell]
    if not cells.has(key):
        cells[key] = []
    var angle := yaw if yaw >= 0.0 else random.randf() * TAU
    var basis := Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale)
    var shade := 1.0 - random.randf() * tint
    cells[key].append([Transform3D(basis, Vector3(p.x, terrain.surface(p.x, p.y) - 0.04, p.y)),
        Color(shade, shade * (1.0 - random.randf() * tint * 0.5), shade)])

func _commit(root: Node3D, kind: String, cell: Vector2i, items: Array) -> void:
    var origin := Vector3((cell.x + 0.5) * CELL, 0.0, (cell.y + 0.5) * CELL)
    var multimesh := MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_colors = true
    multimesh.mesh = meshes[kind]
    multimesh.instance_count = items.size()
    for i in range(items.size()):
        var transform: Transform3D = items[i][0]
        transform.origin -= origin
        multimesh.set_instance_transform(i, transform)
        multimesh.set_instance_color(i, items[i][1])
    var instance := MultiMeshInstance3D.new()
    instance.name = "%s_%d_%d" % [kind, cell.x, cell.y]
    instance.multimesh = multimesh
    instance.position = origin
    instance.set_meta("kind", kind)
    instance.visibility_range_end = KINDS[kind][0]
    root.add_child(instance)
    instances.append(instance)

func _free_spot(clearance: float, area: Rect2, max_slope := 0.6) -> Variant:
    var p := Vector2(random.randf_range(area.position.x, area.end.x), random.randf_range(area.position.y, area.end.y))
    if LAYOUT.is_reserved(p, clearance) or terrain.slope(p.x, p.y) > max_slope:
        return null
    return p

func _plant_forests() -> void:
    var groves := FastNoiseLite.new()
    groves.seed = 31
    groves.frequency = 0.028
    var world := Rect2(-124, -124, 248, 248)
    var village := Vector2(0, 12)
    for i in range(9000):
        var p = _free_spot(1.6, world, 0.75)
        if p == null:
            continue
        var away: float = p.distance_to(village)
        var density := groves.get_noise_2d(p.x, p.y) + smoothstep(30.0, 75.0, away) * 0.45 - 0.22
        if p.x * LAYOUT.FOREST_SIDE > 24.0: # the great forest
            density += 0.3
        density += float(LAYOUT.BIOMES[LAYOUT.BIOME]["trees"])
        if away < 34.0 or random.randf() > density:
            continue
        var height: float = terrain.surface(p.x, p.y)
        var kind := "pine" if height > 2.2 or p.y < -45.0 or random.randf() < float(LAYOUT.BIOMES[LAYOUT.BIOME]["pine"]) else ("birch" if groves.get_noise_2d(p.y, p.x) > 0.15 else "oak")
        _place(kind, p, random.randf_range(0.75, 1.35))
        if random.randf() < 0.35:
            var near: Vector2 = p + Vector2(random.randf_range(-2, 2), random.randf_range(-2, 2))
            if not LAYOUT.is_reserved(near, 0.6):
                _place("bush", near, random.randf_range(0.7, 1.2))
    # Undergrowth, meadows and stones everywhere, denser around the village.
    for spec in [["tuft", 2600, 0.3, 0.7, 1.3], ["flowers", 900, 0.4, 0.7, 1.2], ["bush", 420, 0.9, 0.6, 1.1], ["pebble", 900, 0.1, 0.5, 1.6], ["boulder", 120, 1.4, 0.7, 2.1]]:
        for i in range(spec[1]):
            var area := Rect2(-48, -46, 96, 104) if i % 3 != 0 else world
            var p = _free_spot(spec[2], area, 0.9)
            if p != null:
                _place(spec[0], p, random.randf_range(spec[3], spec[4]))
    # Rock outcrops mark where stone can be quarried.
    for site in LAYOUT.STONE_SITES:
        for k in range(46):
            var p: Vector2 = site + Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * 7.0
            if LAYOUT.road_distance(p) > 1.5 and LAYOUT.river_distance(p) > 4.0:
                _place("boulder" if k % 3 != 0 else "pebble", p, random.randf_range(1.6, 3.4) if k < 7 else random.randf_range(0.7, 1.6))
    # Reeds and stones along both river banks.
    for i in range(LAYOUT.RIVER.size() - 1):
        var a: Vector2 = LAYOUT.RIVER[i]
        var b: Vector2 = LAYOUT.RIVER[i + 1]
        var side := (b - a).orthogonal().normalized()
        for k in range(int(a.distance_to(b) * 1.6)):
            var p := a.lerp(b, random.randf()) + side * random.randf_range(2.6, 4.6) * (1.0 if random.randf() < 0.5 else -1.0)
            if absf(p.x) < 124.0 and LAYOUT.road_distance(p) > 1.0:
                _place("reeds" if random.randf() < 0.7 else "pebble", p, random.randf_range(0.7, 1.4))

func _plant_village_greenery() -> void:
    # Shade trees at chosen corners, hedges and flowers between the plots.
    for spot in [Vector2(-7.5, 14.5), Vector2(7.5, 15), Vector2(-4.5, 20), Vector2(5, 19), Vector2(-21, 4),
            Vector2(-23, 20), Vector2(21, 14), Vector2(-4.5, -13), Vector2(6, -11), Vector2(-20, -15),
            Vector2(-25, -6), Vector2(23, -13), Vector2(-7, 40), Vector2(19, 45), Vector2(-24, 45)]:
        if not LAYOUT.is_reserved(spot, 0.3):
            _place("oak" if spot.x < 8.0 else "birch", spot, random.randf_range(0.8, 1.05))
    for x in range(int(LAYOUT.ORCHARD.position.x), int(LAYOUT.ORCHARD.end.x), 4):
        for z in range(int(LAYOUT.ORCHARD.position.y), int(LAYOUT.ORCHARD.end.y), 4):
            var spot := Vector2(x + 1.0, z + 1.0)
            if not LAYOUT.is_reserved(spot, 0.4):
                _place("fruit", spot, random.randf_range(0.85, 1.05))
    for i in range(LAYOUT.PLOTS.size()):
        var yaw: float = LAYOUT.facing(i)
        var front := Vector2(sin(yaw), cos(yaw))
        var right := Vector2(front.y, -front.x)
        for side in [-1.0, 1.0]:
            for k in range(3):
                var p: Vector2 = LAYOUT.PLOTS[i] + right * side * (3.4 + random.randf() * 0.5) + front * (1.6 - k * 1.3)
                if LAYOUT.road_distance(p) > 0.5:
                    _place("bush" if k == 2 else "flowers", p, random.randf_range(0.55, 0.85))

func _plant_fields() -> void:
    for f in range(LAYOUT.FIELDS.size()):
        var field: Rect2 = LAYOUT.FIELDS[f]
        var kind := "wheat" if f % 2 == 0 else "cabbage"
        var x := field.position.x + 0.6
        while x < field.end.x - 0.4:
            var z := field.position.y + 0.6
            while z < field.end.y - 0.4:
                if LAYOUT.road_distance(Vector2(x, z)) > 0.4:
                    _place(kind, Vector2(x + random.randf_range(-0.1, 0.1), z), random.randf_range(0.85, 1.15))
                z += 0.75 if kind == "wheat" else 0.9
            x += 1.0
        var corners := [field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y)]
        for c in range(4):
            var a: Vector2 = corners[c]
            var b: Vector2 = corners[(c + 1) % 4]
            var count := int(a.distance_to(b) / 2.0)
            var direction := (b - a).normalized()
            for k in range(count):
                var p := a.lerp(b, (k + 0.5) / count)
                if (c != 0 or k != count / 2) and LAYOUT.road_distance(p) > 0.9: # leave a gate
                    _place("fence", p, a.distance_to(b) / count / 2.0, 0.08, fposmod(-direction.angle(), TAU))

# ---------------------------------------------------------------- meshes
var _tool: SurfaceTool

func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
    var normal := (c - a).cross(b - a).normalized()
    for v in [a, b, c]:
        _tool.set_color(color)
        _tool.set_normal(normal)
        _tool.add_vertex(v)

# Winds a face of a closed shape so that it looks away from the given inner point.
func _face(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
    if (c - a).cross(b - a).dot((a + b + c) / 3.0 - inside) < 0.0:
        _tri(a, c, b, color)
    else:
        _tri(a, b, c, color)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, color: Color) -> void:
    _face(a, b, c, inside, color)
    _face(a, c, d, inside, color)

# Thin double-sided leaves are lit like the ground they grow from.
func _blade(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
    for v in [a, b, c]:
        _tool.set_color(color)
        _tool.set_normal(Vector3.UP)
        _tool.add_vertex(v)

func _box(centre: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
    var h := size * 0.5
    var p: Array[Vector3] = []
    for y in [-1, 1]:
        for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
            p.append(centre + basis * Vector3(c.x * h.x, y * h.y, c.y * h.z))
    _quad(p[4], p[5], p[6], p[7], centre, color.lightened(0.1))
    _quad(p[0], p[1], p[2], p[3], centre, color.darkened(0.25))
    for i in range(4):
        _quad(p[i], p[(i + 1) % 4], p[(i + 1) % 4 + 4], p[i + 4], centre, color.darkened(0.06 * (i % 2)))

# A closed cone or prism: radius r0 at the bottom, r1 at the top.
func _cone(base: Vector3, height: float, r0: float, r1: float, sides: int, color: Color) -> void:
    for i in range(sides):
        var a := TAU * i / sides
        var b := TAU * (i + 1) / sides
        var p0 := base + Vector3(cos(a) * r0, 0, sin(a) * r0)
        var p1 := base + Vector3(cos(b) * r0, 0, sin(b) * r0)
        var p2 := base + Vector3(cos(b) * r1, height, sin(b) * r1)
        var p3 := base + Vector3(cos(a) * r1, height, sin(a) * r1)
        var shade := color.darkened(0.1 * absf(sin(a)))
        var inside := base + Vector3(0, height * 0.35, 0)
        if r1 > 0.001:
            _quad(p0, p1, p2, p3, inside, shade)
            _face(base + Vector3(0, height, 0), p3, p2, inside, color.lightened(0.08))
        else:
            _face(p0, p1, base + Vector3(0, height, 0), inside, shade)

# A lumpy ball made from an octahedron split once: 32 triangles.
func _blob(centre: Vector3, radius: Vector3, color: Color, seed_value: int, lumps := 0.22) -> void:
    var jitter := func(v: Vector3) -> Vector3:
        var n := v.normalized()
        var wobble := 1.0 + lumps * sin(n.x * 7.1 + seed_value) * cos(n.z * 5.3 + n.y * 6.7 + seed_value)
        return centre + n * radius * wobble
    var axes := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
    for i in range(4):
        for pole in [Vector3.UP, Vector3.DOWN]:
            var a: Vector3 = axes[i]
            var b: Vector3 = axes[(i + 1) % 4]
            var ab := (a + b) * 0.5
            var ap: Vector3 = (a + pole) * 0.5
            var bp: Vector3 = (b + pole) * 0.5
            for tri in [[a, ab, ap], [ab, b, bp], [ap, bp, pole], [ab, bp, ap]]:
                var height: float = (tri[0].y + tri[1].y + tri[2].y) / 3.0
                var shade := color.lightened(maxf(height, 0.0) * 0.22).darkened(maxf(-height, 0.0) * 0.3)
                _face(jitter.call(tri[0]), jitter.call(tri[1]), jitter.call(tri[2]), centre, shade)

func _begin() -> void:
    _tool = SurfaceTool.new()
    _tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func _end(kind: String) -> void:
    _tool.set_material(material)
    meshes[kind] = _tool.commit()

func _make_meshes() -> void:
    var bark := Color(0.34, 0.23, 0.14)
    var leaf := Color(0.24, 0.45, 0.17)
    _begin()
    _cone(Vector3.ZERO, 2.1, 0.26, 0.16, 6, bark)
    _blob(Vector3(0, 3.0, 0), Vector3(1.55, 1.25, 1.5), leaf, 1)
    _blob(Vector3(0.8, 2.5, 0.35), Vector3(0.9, 0.75, 0.9), leaf.darkened(0.08), 2)
    _blob(Vector3(-0.7, 3.5, -0.3), Vector3(0.95, 0.8, 0.95), leaf.lightened(0.06), 3)
    _end("oak")
    _begin()
    _cone(Vector3.ZERO, 3.0, 0.15, 0.08, 5, Color(0.86, 0.85, 0.79))
    for k in range(4):
        _box(Vector3(0, 0.6 + k * 0.55, 0), Vector3(0.27 - k * 0.025, 0.06, 0.27 - k * 0.025), Color(0.22, 0.2, 0.18))
    _blob(Vector3(0, 3.6, 0), Vector3(0.95, 1.35, 0.95), Color(0.45, 0.62, 0.24), 4)
    _blob(Vector3(0.45, 2.9, 0.2), Vector3(0.6, 0.7, 0.6), Color(0.42, 0.58, 0.22), 5)
    _end("birch")
    _begin()
    _cone(Vector3.ZERO, 1.0, 0.2, 0.15, 5, bark.darkened(0.2))
    for k in range(3):
        _cone(Vector3(0, 0.7 + k * 1.05, 0), 1.8 - k * 0.15, 1.35 - k * 0.3, 0.0, 8, Color(0.13, 0.31, 0.18).lightened(k * 0.04))
    _end("pine")
    _begin()
    _cone(Vector3.ZERO, 1.1, 0.14, 0.1, 5, bark)
    _blob(Vector3(0, 1.75, 0), Vector3(1.05, 0.85, 1.05), Color(0.3, 0.5, 0.18), 6)
    for k in range(9):
        var a := k * 2.4
        _blob(Vector3(cos(a) * 0.95, 1.55 + 0.35 * sin(k * 1.7), sin(a) * 0.95), Vector3.ONE * 0.1, Color(0.82, 0.2, 0.12), k, 0.0)
    _end("fruit")
    _begin()
    _blob(Vector3(0, 0.34, 0), Vector3(0.55, 0.45, 0.55), Color(0.22, 0.4, 0.15), 7)
    _blob(Vector3(0.38, 0.24, 0.2), Vector3(0.34, 0.3, 0.34), Color(0.28, 0.46, 0.17), 8)
    _end("bush")
    _begin()
    var petals := [Color(0.95, 0.85, 0.25), Color(0.92, 0.92, 0.95), Color(0.72, 0.35, 0.75), Color(0.9, 0.35, 0.3)]
    for k in range(9):
        var a := k * 2.39
        var p := Vector3(cos(a), 0, sin(a)) * (0.09 * sqrt(float(k)) + 0.05)
        var h := 0.2 + 0.1 * fposmod(k * 0.37, 1.0)
        _blade(p + Vector3(-0.015, 0, 0), p + Vector3(0.015, 0, 0), p + Vector3(0, h, 0), Color(0.25, 0.45, 0.15))
        _cone(p + Vector3(0, h - 0.02, 0), 0.06, 0.06, 0.0, 4, petals[k % 4])
    _end("flowers")
    _begin()
    for k in range(7):
        var a := k * 2.39
        var p := Vector3(cos(a), 0, sin(a)) * (0.04 * k)
        var side := Vector3(sin(a), 0, -cos(a)) * 0.04
        _blade(p - side, p + side, p + Vector3(cos(a) * 0.12, 0.26 + 0.03 * (k % 3), sin(a) * 0.12), Color(0.3, 0.46, 0.13).lightened(0.05 * (k % 3)))
    _end("tuft")
    _begin()
    _blob(Vector3(0, 0.03, 0), Vector3(0.16, 0.09, 0.13), Color(0.55, 0.53, 0.48), 9, 0.3)
    _blob(Vector3(0.22, 0.02, 0.09), Vector3(0.08, 0.05, 0.08), Color(0.48, 0.46, 0.42), 10, 0.3)
    _end("pebble")
    _begin()
    _blob(Vector3(0, 0.18, 0), Vector3(0.6, 0.42, 0.48), Color(0.45, 0.44, 0.4), 11, 0.35)
    _end("boulder")
    _begin()
    for k in range(9):
        var a := k * 2.39
        var p := Vector3(cos(a), 0, sin(a)) * (0.05 * k)
        var tip := p + Vector3(cos(a) * 0.1, 0.8 + 0.08 * (k % 4), sin(a) * 0.1)
        _blade(p + Vector3(-0.02, 0, 0), p + Vector3(0.02, 0, 0), tip, Color(0.42, 0.52, 0.22))
        if k % 3 == 0:
            _box(tip, Vector3(0.05, 0.16, 0.05), Color(0.35, 0.22, 0.12))
    _end("reeds")
    _begin()
    for k in range(10):
        var p := Vector3(fposmod(k * 0.31, 0.6) - 0.3, 0, fposmod(k * 0.47, 0.6) - 0.3)
        _blade(p + Vector3(-0.015, 0, 0), p + Vector3(0.015, 0, 0), p + Vector3(0.02, 0.62, 0), Color(0.62, 0.56, 0.22))
        _box(p + Vector3(0.025, 0.68, 0), Vector3(0.06, 0.18, 0.06), Color(0.86, 0.68, 0.26))
    _end("wheat")
    _begin()
    _blob(Vector3(0, 0.14, 0), Vector3(0.2, 0.17, 0.2), Color(0.45, 0.62, 0.3), 12)
    for k in range(4):
        var a := k * PI * 0.5 + 0.4
        _blade(Vector3(0, 0.03, 0), Vector3(cos(a - 0.5) * 0.34, 0.16, sin(a - 0.5) * 0.34), Vector3(cos(a + 0.5) * 0.34, 0.16, sin(a + 0.5) * 0.34), Color(0.25, 0.45, 0.18))
    _end("cabbage")
    _begin()
    var rail := Color(0.45, 0.31, 0.18)
    for x in [-0.95, 0.0, 0.95]:
        _box(Vector3(x, 0.42, 0), Vector3(0.12, 0.92, 0.12), rail.darkened(0.15))
    for y in [0.38, 0.7]:
        _box(Vector3(0, y, 0), Vector3(2.0, 0.09, 0.06), rail)
    _end("fence")

# ---------------------------------------------------------------- village details
func _village_details(world: Node3D) -> void:
    var wood := Color(0.47, 0.31, 0.17)
    var dark := Color(0.28, 0.18, 0.1)
    var stone := Color(0.56, 0.54, 0.49)
    _begin()
    var at := func(p: Vector2) -> Vector3: return Vector3(p.x, terrain.surface(p.x, p.y), p.y)
    # The well on the square.
    var well: Vector3 = at.call(Vector2(-4.0, 9.8))
    for k in range(12):
        var a := TAU * k / 12.0
        _box(well + Vector3(cos(a) * 0.78, 0.35, sin(a) * 0.78), Vector3(0.44, 0.7, 0.24), stone.darkened(0.1 * (k % 3)), Basis(Vector3.UP, -a + PI * 0.5))
    _cone(well + Vector3(0, 0.05, 0), 0.5, 0.66, 0.66, 12, Color(0.12, 0.22, 0.3))
    for x in [-0.85, 0.85]:
        _box(well + Vector3(x, 1.25, 0), Vector3(0.13, 1.9, 0.13), dark)
    _box(well + Vector3(0, 1.75, 0), Vector3(1.75, 0.09, 0.09), wood)
    for side in [-1.0, 1.0]:
        _box(well + Vector3(0, 2.4, side * 0.33), Vector3(2.2, 0.08, 0.85), Color(0.55, 0.22, 0.16), Basis(Vector3.RIGHT, side * 0.62))
    _collider(well, 0.95, 1.4)
    # Two market stalls with striped awnings and goods.
    for stall_spec in [[Vector2(4.4, 5.6), Color(0.75, 0.2, 0.16)], [Vector2(4.4, 10.4), Color(0.18, 0.36, 0.62)]]:
        var base: Vector3 = at.call(stall_spec[0])
        _box(base + Vector3(0, 0.72, 0), Vector3(1.9, 0.12, 0.95), wood)
        for x in [-0.9, 0.9]:
            for z in [-0.45, 0.45]:
                _box(base + Vector3(x, 1.0, z), Vector3(0.09, 2.0, 0.09), dark)
        for k in range(6):
            _box(base + Vector3(-0.875 + k * 0.35, 2.05, 0.05), Vector3(0.35, 0.06, 1.3), stall_spec[1] if k % 2 == 0 else Color(0.92, 0.88, 0.76), Basis(Vector3.RIGHT, 0.18))
        for k in range(7):
            _blob(base + Vector3(-0.72 + k * 0.24, 0.88, 0.1 * (k % 2)), Vector3.ONE * 0.11, [Color(0.85, 0.3, 0.15), Color(0.9, 0.75, 0.2), Color(0.4, 0.6, 0.2)][k % 3], k, 0.1)
        _collider(base, 1.0, 2.0)
    # Barrels and crates beside working buildings.
    for p in [Vector2(-3.4, 2.7), Vector2(3.3, 2.9), Vector2(-14.2, 13.8), Vector2(-14.6, 14.6), Vector2(10.4, 12.8), Vector2(11.2, 13.2), Vector2(2.9, 27.6), Vector2(-3.0, 28.0)]:
        if not _prop_fits(p):
            continue
        var base: Vector3 = at.call(p)
        if random.randf() < 0.6:
            _cone(base, 0.36, 0.27, 0.32, 9, wood)
            _cone(base + Vector3(0, 0.36, 0), 0.36, 0.32, 0.27, 9, wood)
            for y in [0.14, 0.58]:
                _cone(base + Vector3(0, y, 0), 0.05, 0.325, 0.325, 9, Color(0.2, 0.2, 0.22))
        else:
            _box(base + Vector3(0, 0.28, 0), Vector3(0.56, 0.56, 0.56), wood.lightened(0.1), Basis(Vector3.UP, random.randf()))
    # Lamp posts along the streets.
    for p in [Vector2(-1.9, 14), Vector2(1.9, 20), Vector2(-1.9, 25), Vector2(-6.6, 4.4), Vector2(6.6, 4.4), Vector2(-6.6, 11.6), Vector2(6.6, 11.6)]:
        if not _prop_fits(p):
            continue
        var base: Vector3 = at.call(p)
        _box(base + Vector3(0, 1.15, 0), Vector3(0.12, 2.3, 0.12), dark)
        _box(base + Vector3(0, 2.42, 0), Vector3(0.28, 0.32, 0.28), Color(1.0, 0.8, 0.35))
        _cone(base + Vector3(0, 2.58, 0), 0.22, 0.26, 0.0, 4, dark)
    # Hay stacks, a cart and the woodyard's log piles.
    for p in [Vector2(-21, 27), Vector2(-20.5, 37.5), Vector2(21, 24.5), Vector2(20.5, 39)]:
        if not _prop_fits(p):
            continue
        var base: Vector3 = at.call(p)
        _cone(base, 0.8, 0.95, 0.8, 10, Color(0.82, 0.65, 0.24))
        _cone(base + Vector3(0, 0.8, 0), 0.75, 0.86, 0.0, 10, Color(0.88, 0.71, 0.3))
        _collider(base, 0.9, 1.4)
    if _prop_fits(Vector2(-3.6, 17.0)):
        var cart: Vector3 = at.call(Vector2(-3.6, 17.0))
        _box(cart + Vector3(0, 0.6, 0), Vector3(1.0, 0.12, 1.7), wood)
        for x in [-0.5, 0.5]:
            _box(cart + Vector3(x, 0.82, 0), Vector3(0.08, 0.36, 1.7), dark)
        for x in [-0.66, 0.66]:
            for k in range(8):
                var a := TAU * k / 8.0
                _box(cart + Vector3(x, 0.42 + sin(a) * 0.37, 0.25 + cos(a) * 0.37), Vector3(0.09, 0.09, 0.32), dark, Basis(Vector3.RIGHT, a - PI * 0.5 + PI))
            _box(cart + Vector3(x, 0.42, 0.25), Vector3(0.06, 0.74, 0.07), wood)
            _box(cart + Vector3(x, 0.42, 0.25), Vector3(0.06, 0.07, 0.74), wood)
        _box(cart + Vector3(0, 0.55, -1.35), Vector3(0.1, 0.08, 1.2), dark)
        _collider(cart, 0.8, 1.0)
    for base_spot in [Vector2(-23.5, 9.5), Vector2(-23.5, 14.5)]:
        if not _prop_fits(base_spot):
            continue
        var base: Vector3 = at.call(base_spot)
        for row in range(3):
            for k in range(5 - row):
                _box(base + Vector3(0, 0.18 + row * 0.28, -0.6 + k * 0.3 + row * 0.15), Vector3(1.8, 0.27, 0.27), Color(0.45, 0.3, 0.17).darkened(0.08 * ((k + row) % 3)))
        _collider(base, 1.0, 0.9)
    # A wooden bridge wherever a street crosses the river.
    for road in LAYOUT.ROADS:
        var points: Array = road[3]
        for i in range(points.size() - 1):
            for k in range(LAYOUT.RIVER.size() - 1):
                var crossing = Geometry2D.segment_intersects_segment(points[i], points[i + 1], LAYOUT.RIVER[k], LAYOUT.RIVER[k + 1])
                if crossing != null:
                    _bridge(crossing, (points[i + 1] - points[i]).normalized(), maxf(float(road[1]) + 0.4, 3.2))
    _tool.set_material(material)
    var details := MeshInstance3D.new()
    details.name = "VillageDetails"
    details.mesh = _tool.commit()
    world.add_child(details)

func _prop_fits(p: Vector2) -> bool:
    if LAYOUT.SEED == 0:
        return true
    for plot in LAYOUT.PLOTS:
        if p.distance_to(plot) < 3.8:
            return false
    return LAYOUT.river_distance(p) > 5.0 and LAYOUT.road_distance(p) > 0.3

func _bridge(centre: Vector2, along: Vector2, width: float) -> void:
    var wood := Color(0.47, 0.31, 0.17)
    var dark := Color(0.28, 0.18, 0.1)
    var turn := Basis(Vector3.UP, atan2(along.x, along.y))
    var first := centre - along * 4.6
    var last := centre + along * 4.6
    var deck_y: float = maxf(terrain.surface(first.x, first.y), terrain.surface(last.x, last.y)) + 0.12
    var middle := Vector3(centre.x, deck_y, centre.y)
    for k in range(20):
        _box(middle + turn * Vector3(0, 0, -4.56 + k * 0.48), Vector3(width, 0.14, 0.44), wood.darkened(0.06 * (k % 3)), turn)
    for x in [-width * 0.5 + 0.05, width * 0.5 - 0.05]:
        _box(middle + turn * Vector3(x, 0.75, 0), Vector3(0.12, 0.12, 9.4), dark, turn)
        for k in range(6):
            _box(middle + turn * Vector3(x, -0.4, -4.4 + k * 1.76), Vector3(0.18, 2.4, 0.18), dark, turn)
    var deck := CollisionShape3D.new()
    var deck_shape := BoxShape3D.new()
    deck_shape.size = Vector3(width, 0.14, 9.6)
    deck.shape = deck_shape
    deck.transform = Transform3D(turn, middle)
    prop_body.add_child(deck)

func _collider(base: Vector3, radius: float, height: float) -> void:
    var collision := CollisionShape3D.new()
    var shape := CylinderShape3D.new()
    shape.radius = radius
    shape.height = height
    collision.shape = shape
    collision.position = base + Vector3(0, height * 0.5, 0)
    prop_body.add_child(collision)
