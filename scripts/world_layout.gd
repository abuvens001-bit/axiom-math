extends RefCounted
# The village plan in one place: plots, streets, river and fields. Terrain,
# roads and vegetation all read it, so nothing grows through a road or a house.
# Seed 0 is the hand-drawn village; every other seed generates a new one.

const HALF_SIZE := 128.0 # the world is 256 x 256 metres
const WATER_LEVEL := -0.65
const PLAZA := Rect2(-6.0, 4.0, 12.0, 8.0)

const DEFAULT_PLOTS: Array[Vector2] = [
    Vector2(-10, -8), Vector2(-15, 0), Vector2(-18, 12), Vector2(15, -8),
    Vector2(0, 0), Vector2(8, 0), Vector2(13, 10), Vector2(0, 30),
    Vector2(-10, 22), Vector2(15, 22), Vector2(-18, 32), Vector2(18, 32),
]
static var PLOTS: Array[Vector2] = DEFAULT_PLOTS.duplicate(true)

const DEFAULT_RIVER: Array[Vector2] = [
    Vector2(-135, -30), Vector2(-85, -19), Vector2(-48, -26), Vector2(-18, -21),
    Vector2(0, -20), Vector2(22, -22), Vector2(52, -17), Vector2(90, -30), Vector2(135, -24),
]
static var RIVER: Array[Vector2] = DEFAULT_RIVER.duplicate(true)

# name, width, paved, points. Every street starts from the square or another street.
const DEFAULT_ROADS := [
    ["HallApproach", 2.4, true, [Vector2(0, 2.2), Vector2(0, 4.0)]],
    ["MainStreet", 3.0, true, [Vector2(0, 12), Vector2(0, 19), Vector2(0, 26.5)]],
    ["WestLane", 2.2, false, [Vector2(-6, 8), Vector2(-12, 8.5), Vector2(-15.2, 11.5)]],
    ["EastMarketLane", 2.2, false, [Vector2(6, 8), Vector2(11, 8), Vector2(12.5, 7)]],
    ["EastResidentialLane", 1.8, false, [Vector2(11, 8), Vector2(12, 2.5), Vector2(14, -4.6)]],
    ["HomeLane", 1.8, false, [Vector2(-6, 8), Vector2(-6, 0), Vector2(-9, -4.2), Vector2(-13.5, -3), Vector2(-15, -2.6)]],
    ["WestWorkLane", 1.8, false, [Vector2(-12, 8.5), Vector2(-13.5, 17), Vector2(-10.5, 25.5), Vector2(-14, 30), Vector2(-15.5, 32)]],
    ["EastFarmLane", 1.8, false, [Vector2(0, 19), Vector2(8, 24), Vector2(12, 26), Vector2(15.5, 31)]],
    ["StableLane", 1.6, false, [Vector2(8, 24), Vector2(12.5, 21.8)]],
    ["NorthRoad", 2.8, false, [Vector2(-6, 8), Vector2(-5, -9), Vector2(0, -15), Vector2(0, -27), Vector2(-4, -50), Vector2(6, -90), Vector2(2, -128)]],
    ["SouthRoad", 2.8, false, [Vector2(0, 26.5), Vector2(4.5, 30), Vector2(4, 42), Vector2(-3, 70), Vector2(2, 128)]],
    ["ForestRoad", 2.0, false, [Vector2(-15.2, 11.5), Vector2(-28, 10), Vector2(-52, 16), Vector2(-90, 8), Vector2(-128, 14)]],
    ["HillRoad", 2.0, false, [Vector2(12.5, 7), Vector2(24, 8), Vector2(48, 2), Vector2(85, 12), Vector2(128, 6)]],
]
static var ROADS: Array = DEFAULT_ROADS.duplicate(true)

# Cultivated ground: x, z, width, depth.
const DEFAULT_FIELDS: Array[Rect2] = [
    Rect2(-31, 25, 9, 15), Rect2(22.5, 27, 10, 14), Rect2(-13, 35, 9, 9), Rect2(8, 37, 10, 10),
]
static var FIELDS: Array[Rect2] = DEFAULT_FIELDS.duplicate(true)
const DEFAULT_ORCHARD := Rect2(21, -4, 12, 10)
static var ORCHARD: Rect2 = DEFAULT_ORCHARD

static func segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
    var ab := b - a
    var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
    return p.distance_to(a + ab * t)

static func river_distance(p: Vector2) -> float:
    var best := 1000.0
    for i in range(RIVER.size() - 1):
        best = minf(best, segment_distance(p, RIVER[i], RIVER[i + 1]))
    return best

# Distance from the edge of the nearest street (negative on the street itself).
static func road_distance(p: Vector2) -> float:
    var best := 1000.0
    for road in ROADS:
        var points: Array = road[3]
        for i in range(points.size() - 1):
            best = minf(best, segment_distance(p, points[i], points[i + 1]) - float(road[1]) * 0.5)
    var nearest := Vector2(clampf(p.x, PLAZA.position.x, PLAZA.end.x), clampf(p.y, PLAZA.position.y, PLAZA.end.y))
    return minf(best, p.distance_to(nearest))

const BIOMES := {
    # hills: relief strength, trees: forest density, pine: share of conifers
    "temperate": {"title": "Умеренный край", "hills": 1.0, "trees": 0.0, "pine": 0.0,
        "grass": Color(0.17, 0.28, 0.08), "meadow": Color(0.30, 0.38, 0.12)},
    "forest": {"title": "Лесной край", "hills": 0.9, "trees": 0.22, "pine": 0.25,
        "grass": Color(0.11, 0.23, 0.08), "meadow": Color(0.20, 0.32, 0.11)},
    "highland": {"title": "Нагорье", "hills": 1.7, "trees": -0.08, "pine": 0.6,
        "grass": Color(0.20, 0.27, 0.12), "meadow": Color(0.34, 0.36, 0.20)},
    "steppe": {"title": "Степь", "hills": 0.65, "trees": -0.28, "pine": 0.0,
        "grass": Color(0.36, 0.33, 0.12), "meadow": Color(0.52, 0.44, 0.18)},
}

static var SEED := 0
static var BIOME := "temperate"
static var FOREST_SIDE := -1.0 # the woods lie west (-1) or east (+1) of the village
static var STONE_SITES: Array[Vector2] = [Vector2(46, -6), Vector2(58, 34)]
static var FACINGS: Array[float] = []

static func nearest_road_point(point: Vector2) -> Vector2:
    var best := Vector2.ZERO
    var best_distance := 1.0e9
    for road in ROADS:
        var points: Array = road[3]
        for i in range(points.size() - 1):
            var a: Vector2 = points[i]
            var ab: Vector2 = points[i + 1] - a
            var near := a + ab * clampf((point - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
            if near.distance_to(point) < best_distance:
                best_distance = near.distance_to(point)
                best = near
    return best

static func in_forest(p: Vector2) -> bool:
    return p.x * FOREST_SIDE > 26.0

static func stone_distance(p: Vector2) -> float:
    var best := 1.0e9
    for site in STONE_SITES:
        best = minf(best, p.distance_to(site))
    return best

# Builds the plan for a world. The same seed always gives the same world.
static func generate(world_seed: int) -> void:
    SEED = world_seed
    PLOTS = DEFAULT_PLOTS.duplicate()
    RIVER = DEFAULT_RIVER.duplicate()
    ROADS = DEFAULT_ROADS.duplicate(true)
    FIELDS = DEFAULT_FIELDS.duplicate()
    ORCHARD = DEFAULT_ORCHARD
    BIOME = "temperate"
    FOREST_SIDE = -1.0
    STONE_SITES = [Vector2(46, -6), Vector2(58, 34)]
    FACINGS = []
    if world_seed == 0:
        return
    var random := RandomNumberGenerator.new()
    random.seed = world_seed
    BIOME = BIOMES.keys()[random.randi() % BIOMES.size()]
    FOREST_SIDE = 1.0 if random.randf() < 0.5 else -1.0
    _generate_river(random)
    _generate_main_roads(random)
    _generate_plots(random)
    _generate_fields(random)
    STONE_SITES = []
    for i in range(2 + random.randi() % 2):
        for attempt in range(40):
            var site := Vector2(-FOREST_SIDE * random.randf_range(36.0, 78.0), random.randf_range(-4.0, 62.0))
            if road_distance(site) > 9.0 and stone_distance(site) > 24.0:
                STONE_SITES.append(site)
                break
    if STONE_SITES.is_empty():
        STONE_SITES = [Vector2(-FOREST_SIDE * 55.0, 40.0)]

static func _generate_river(random: RandomNumberGenerator) -> void:
    var base := random.randf_range(-27.0, -22.0)
    RIVER = []
    for x in [-135.0, -92.0, -55.0, -28.0, 0.0, 28.0, 55.0, 92.0, 135.0]:
        var wander := 3.0 if absf(x) < 40.0 else 12.0
        RIVER.append(Vector2(x, base + random.randf_range(-wander, wander)))

static func _generate_main_roads(random: RandomNumberGenerator) -> void:
    var north := random.randf_range(-7.0, 7.0)
    var south := random.randf_range(-8.0, 8.0)
    var west := random.randf_range(-2.0, 18.0)
    var east := random.randf_range(-2.0, 18.0)
    var bridge := RIVER[4].y
    ROADS = [
        ["HallApproach", 2.4, true, [Vector2(0, 2.2), Vector2(0, 4.0)]],
        ["MainStreet", 3.0, true, [Vector2(0, 12), Vector2(0, 19), Vector2(random.randf_range(-2.0, 2.0), 27)]],
        ["WestLane", 2.6, false, [Vector2(-6, 8), Vector2(-19, lerpf(8.0, west, 0.5)), Vector2(-36, west)]],
        ["EastMarketLane", 2.6, false, [Vector2(6, 8), Vector2(19, lerpf(8.0, east, 0.5)), Vector2(36, east)]],
        ["ForestRoad" if FOREST_SIDE < 0.0 else "HillRoad", 2.0, false, [Vector2(-36, west), Vector2(-68, west + random.randf_range(-12.0, 12.0)), Vector2(-128, west + random.randf_range(-20.0, 20.0))]],
        ["HillRoad" if FOREST_SIDE < 0.0 else "ForestRoad", 2.0, false, [Vector2(36, east), Vector2(68, east + random.randf_range(-12.0, 12.0)), Vector2(128, east + random.randf_range(-20.0, 20.0))]],
        ["NorthRoad", 2.8, false, [Vector2(-6, 8), Vector2(-5.5, -9), Vector2(0, bridge + 7.0), Vector2(0, bridge - 7.0), Vector2(north, bridge - 28.0), Vector2(north * -1.3, -92), Vector2(north, -128)]],
    ]
    var end: Vector2 = ROADS[1][3][2]
    ROADS.append(["SouthRoad", 2.8, false, [end, Vector2(south, 46), Vector2(-south, 76), Vector2(south * 0.5, 128)]])

# Houses go on free ground beside the streets, each joined to them by its own lane.
static func _generate_plots(random: RandomNumberGenerator) -> void:
    PLOTS = []
    PLOTS.resize(DEFAULT_PLOTS.size())
    FACINGS = []
    FACINGS.resize(DEFAULT_PLOTS.size())
    PLOTS[4] = Vector2.ZERO # the hall always faces the square
    FACINGS[4] = 0.0
    var placed: Array[Vector2] = [Vector2.ZERO]
    for index in range(PLOTS.size()):
        if index == 4:
            continue
        var best := Vector2.ZERO
        var best_score := 1.0e9
        var spacing := 9.0
        for attempt in range(3000):
            if attempt % 500 == 499:
                if best_score < 1.0e9:
                    break
                spacing = maxf(8.0, spacing - 0.3)
            var spot := Vector2(random.randf_range(-42.0, 42.0), random.randf_range(-15.0, 50.0))
            if not _plot_fits(spot, placed, spacing):
                continue
            # Villages grow from the middle outwards, but not as a neat ring.
            var score := spot.distance_to(Vector2(0, 10)) + random.randf_range(0.0, 14.0)
            if score < best_score:
                best_score = score
                best = spot
        PLOTS[index] = best
        placed.append(best)
        var toward := nearest_road_point(best) - best
        var yaw := clampf(atan2(toward.x, toward.y), -PI * 0.5, PI * 0.5)
        FACINGS[index] = yaw
        var door := best + Vector2(sin(yaw), cos(yaw)) * 4.4
        var join := nearest_road_point(door)
        if door.distance_to(join) > 0.8:
            ROADS.append(["Lane%d" % index, 1.6, false, [door, join]])

static func _plot_fits(spot: Vector2, placed: Array[Vector2], spacing: float) -> bool:
    for other in placed:
        if spot.distance_to(other) < spacing:
            return false
    var beside := road_distance(spot)
    if beside < 4.3 or beside > 13.0 or river_distance(spot) < 8.5:
        return false
    var toward := nearest_road_point(spot) - spot
    var yaw := clampf(atan2(toward.x, toward.y), -PI * 0.5, PI * 0.5)
    var door := spot + Vector2(sin(yaw), cos(yaw)) * 4.4
    var join := nearest_road_point(door)
    for other in placed:
        if segment_distance(other, door, join) < 4.2 or other.distance_to(door) < 4.6:
            return false
    return river_distance(door) > 5.0

# Farm land lies on open ground towards the outskirts, within reach of water.
static func _generate_fields(random: RandomNumberGenerator) -> void:
    FIELDS = []
    ORCHARD = Rect2()
    for attempt in range(1500):
        if FIELDS.size() >= 4 and ORCHARD.size.x > 0.0:
            break
        var size := Vector2(random.randf_range(8.0, 11.0), random.randf_range(9.0, 14.0))
        var area := Rect2(Vector2(random.randf_range(-52.0, 42.0), random.randf_range(-12.0, 58.0)), size)
        var reach := size.length() * 0.5 + 1.0
        var centre := area.get_center()
        if road_distance(centre) < reach * 0.8 or river_distance(centre) < reach + 4.0 or centre.distance_to(Vector2(0, 8)) < 20.0:
            continue
        var free := true
        for plot in PLOTS:
            free = free and not area.grow(4.5).has_point(plot)
        for other in FIELDS:
            free = free and not area.grow(2.0).intersects(other)
        if ORCHARD.size.x > 0.0:
            free = free and not area.grow(2.0).intersects(ORCHARD)
        if not free:
            continue
        if FIELDS.size() < 4:
            FIELDS.append(area)
        else:
            ORCHARD = area

# Turns a new building towards the closest street.
static func facing_point(point: Vector2) -> float:
    var best := point + Vector2(0, 1)
    var best_distance := 1000.0
    for road in ROADS:
        var points: Array = road[3]
        for i in range(points.size() - 1):
            var a: Vector2 = points[i]
            var ab: Vector2 = points[i + 1] - a
            var near := a + ab * clampf((point - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
            if near.distance_to(point) < best_distance:
                best_distance = near.distance_to(point)
                best = near
    return atan2(best.x - point.x, best.y - point.y)

# Houses turn their front to the closest street, but never their back to the camera.
static func facing(index: int) -> float:
    if index < FACINGS.size():
        return FACINGS[index]
    var plot := PLOTS[index]
    if index == 4 or index == 5 or index == 7:
        return 0.0
    var best := plot + Vector2(0, 1)
    var best_distance := 1000.0
    for road in ROADS:
        var points: Array = road[3]
        for i in range(points.size() - 1):
            var a: Vector2 = points[i]
            var ab: Vector2 = points[i + 1] - a
            var t := clampf((plot - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
            var near := a + ab * t
            if near.distance_to(plot) < best_distance:
                best_distance = near.distance_to(plot)
                best = near
    var to_road := best - plot
    return clampf(atan2(to_road.x, to_road.y), -PI * 0.5, PI * 0.5)

static func front_of(index: int, metres: float) -> Vector2:
    var yaw := facing(index)
    return PLOTS[index] + Vector2(sin(yaw), cos(yaw)) * metres

# True where nothing may be planted: streets, plots, doorsteps, river and fields.
static func is_reserved(p: Vector2, clearance: float) -> bool:
    if road_distance(p) < clearance or river_distance(p) < 3.6 + clearance:
        return true
    for i in range(PLOTS.size()):
        if p.distance_to(PLOTS[i]) < 4.2 + clearance or p.distance_to(front_of(i, 4.5)) < 1.6 + clearance:
            return true
    for field in FIELDS:
        if field.grow(clearance).has_point(p):
            return true
    return false
