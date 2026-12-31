extends RefCounted
# The village plan in one place: plots, streets, river and fields. Terrain,
# roads and vegetation all read it, so nothing grows through a road or a house.

const HALF_SIZE := 128.0 # the world is 256 x 256 metres
const WATER_LEVEL := -0.65
const PLAZA := Rect2(-6.0, 4.0, 12.0, 8.0)

const PLOTS: Array[Vector2] = [
    Vector2(-10, -8), Vector2(-15, 0), Vector2(-18, 12), Vector2(15, -8),
    Vector2(0, 0), Vector2(8, 0), Vector2(13, 10), Vector2(0, 30),
    Vector2(-10, 22), Vector2(15, 22), Vector2(-18, 32), Vector2(18, 32),
]

const RIVER: Array[Vector2] = [
    Vector2(-135, -30), Vector2(-85, -19), Vector2(-48, -26), Vector2(-18, -21),
    Vector2(0, -20), Vector2(22, -22), Vector2(52, -17), Vector2(90, -30), Vector2(135, -24),
]

# name, width, paved, points. Every street starts from the square or another street.
const ROADS := [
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

# Cultivated ground: x, z, width, depth.
const FIELDS: Array[Rect2] = [
    Rect2(-31, 25, 9, 15), Rect2(22.5, 27, 10, 14), Rect2(-13, 35, 9, 9), Rect2(8, 37, 10, 10),
]
const ORCHARD := Rect2(21, -4, 12, 10)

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
