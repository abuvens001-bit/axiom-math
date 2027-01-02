extends RefCounted
# Terrain of the whole world as pure functions of the seed and a position, so
# nothing has to be stored and neighbouring chunks always agree.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const SITES = preload("res://scripts/expedition/ashen/sites.gd")
const ARENA_DISTANCE := 1100.0 # a minute and a half on horseback
const ARENA_RADIUS := 32.0
const CAMP_DISTANCE := 950.0
const FLAT_BLEND := 30.0
# The village stands on its own 256 m square at the middle of the world.
const HOME_HALF := 128.0
const HOME_BLEND := 64.0

var home: Callable # the village's own ground height, when there is a village

var world_seed := 0
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var flats: Array = [] # {centre, radius, height}
var rivers := FastNoiseLite.new()
# Lava lakes as offsets from the arena; the first one is fed by the waterfall.
const LAKES := [[Vector2(85, 108), 11.0], [Vector2(-75, 105), 15.0], [Vector2(125, -55), 13.0], [Vector2(-255, -110), 22.0]]

func setup(value: int) -> void:
	world_seed = value
	hills.seed = value
	hills.frequency = 0.004
	detail.seed = value + 1
	detail.frequency = 0.035
	rivers.seed = value + 2
	rivers.frequency = 0.0055
	flats = []
	var spots: Array = [[arena_centre(), ARENA_RADIUS + 6.0], [camp_centre(), 16.0]] + SITES.flat_spots(arena_centre())
	for index in range(1, REGIONS.LIST.size()):
		spots.append([arena_centre(index), ARENA_RADIUS + 6.0])
	for spot in spots:
		var centre: Vector2 = spot[0]
		flats.append({"centre": centre, "radius": spot[1], "height": _wild_height(centre.x, centre.y)})

func arena_centre(index: int = 0) -> Vector2:
	return REGIONS.point(index, ARENA_DISTANCE)

func camp_centre() -> Vector2:
	return REGIONS.point(0, CAMP_DISTANCE)

# How much of a lava river is here: 0 on firm ground, 1 in the middle.
func lava(x: float, z: float) -> float:
	var distance := sqrt(x * x + z * z)
	if distance < REGIONS.HOME_RADIUS + 300.0 or REGIONS.index_at(x, z) != 0:
		return 0.0
	var amount := 1.0 - smoothstep(0.022, 0.07, absf(rivers.get_noise_2d(x, z)))
	for lake in LAKES:
		var reach: float = lake[1]
		var away := Vector2(x, z).distance_to(arena_centre() + (lake[0] as Vector2))
		amount = maxf(amount, 1.0 - smoothstep(reach * 0.75, reach * 1.2, away + rivers.get_noise_2d(x * 9.0, z * 9.0) * 4.0))
	if amount <= 0.0:
		return 0.0
	# Rivers fade out before the borders and around every built place.
	var turn := absf(wrapf(atan2(z, x) + PI / 2.0, -PI, PI))
	amount *= smoothstep(REGIONS.sector() * 0.5, REGIONS.sector() * 0.4, turn)
	for flat in flats:
		amount *= smoothstep(float(flat["radius"]) + 4.0, float(flat["radius"]) + 22.0, Vector2(x, z).distance_to(flat["centre"]))
	var on_road := Geometry2D.get_closest_point_to_segment(Vector2(x, z), camp_centre(), arena_centre())
	return amount * smoothstep(20.0, 45.0, Vector2(x, z).distance_to(on_road))

func height(x: float, z: float) -> float:
	var result := _wild_height(x, z) - lava(x, z) * 1.4
	for flat in flats:
		var distance: float = Vector2(x, z).distance_to(flat["centre"])
		if distance < float(flat["radius"]) + FLAT_BLEND:
			var t := smoothstep(float(flat["radius"]), float(flat["radius"]) + FLAT_BLEND, distance)
			result = lerpf(float(flat["height"]), result, t)
	var reach := maxf(absf(x), absf(z))
	if home.is_valid() and reach < HOME_HALF + HOME_BLEND:
		# Inside the square it is the village's ground; around it the two meet.
		var edge: float = home.call(clampf(x, -HOME_HALF, HOME_HALF), clampf(z, -HOME_HALF, HOME_HALF))
		return lerpf(edge, result, smoothstep(HOME_HALF, HOME_HALF + HOME_BLEND, reach))
	return result

func in_village(x: float, z: float, margin: float = 0.0) -> bool:
	return home.is_valid() and maxf(absf(x), absf(z)) < HOME_HALF + margin

# Blends the two regions that meet at this point, and the home lands.
func _shape(x: float, z: float) -> Dictionary:
	var distance := sqrt(x * x + z * z)
	var turn := wrapf(atan2(z, x) + PI / 2.0, 0.0, TAU) / REGIONS.sector()
	var first := int(floor(turn)) % REGIONS.LIST.size()
	var second := (first + 1) % REGIONS.LIST.size()
	var t := smoothstep(0.42, 0.58, turn - floor(turn))
	var a: Dictionary = REGIONS.LIST[first]
	var b: Dictionary = REGIONS.LIST[second]
	var wild := smoothstep(REGIONS.HOME_RADIUS - 200.0, REGIONS.HOME_RADIUS + 200.0, distance)
	return {
		"height": lerpf(4.0, lerpf(a["height"], b["height"], t), wild),
		"ridge": lerpf(0.0, lerpf(a["ridge"], b["ridge"], t), wild),
		"colour": Color(0.27, 0.45, 0.2).lerp((a["colour"] as Color).lerp(b["colour"], t), wild),
		"high": Color(0.45, 0.55, 0.3).lerp((a["high"] as Color).lerp(b["high"], t), wild),
	}

func _wild_height(x: float, z: float) -> float:
	var shape := _shape(x, z)
	var rolling := hills.get_noise_2d(x, z)
	var ridged := 1.0 - absf(hills.get_noise_2d(x * 2.0 + 977.0, z * 2.0)) * 2.0
	var base := lerpf(rolling, ridged * 0.7, float(shape["ridge"]))
	var land := base * float(shape["height"]) + detail.get_noise_2d(x, z) * 0.7
	# The sea begins at the edge of the world.
	var edge := maxf(absf(x), absf(z))
	return lerpf(land, -12.0, smoothstep(REGIONS.HALF - 400.0, REGIONS.HALF, edge))

func colour(x: float, z: float, at_height: float) -> Color:
	var shape := _shape(x, z)
	var amount := clampf(at_height / maxf(float(shape["height"]), 1.0) + detail.get_noise_2d(x * 3.0, z * 3.0), 0.0, 1.0)
	return (shape["colour"] as Color).lerp(shape["high"], amount)

func in_arena(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(arena_centre()) < ARENA_RADIUS

# How much of a region's own look is at this point: none at its borders, so two
# neighbouring ground materials always meet in the same plain colour.
func region_weight(x: float, z: float, index: int) -> float:
	var middle := REGIONS.direction(index).angle()
	var turn := absf(wrapf(atan2(z, x) - middle, -PI, PI))
	var inside := smoothstep(REGIONS.sector() * 0.5, REGIONS.sector() * 0.38, turn)
	return inside * smoothstep(REGIONS.HOME_RADIUS, REGIONS.HOME_RADIUS + 400.0, Vector2(x, z).length())

func ash_weight(x: float, z: float) -> float:
	return region_weight(x, z, 0)
