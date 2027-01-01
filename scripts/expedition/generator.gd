extends RefCounted
# Terrain of the whole world as pure functions of the seed and a position, so
# nothing has to be stored and neighbouring chunks always agree.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const ARENA_DISTANCE := 3800.0
const ARENA_RADIUS := 32.0
const CAMP_DISTANCE := 3650.0
const FLAT_BLEND := 30.0

var world_seed := 0
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var flats: Array = [] # {centre, radius, height}

func setup(value: int) -> void:
	world_seed = value
	hills.seed = value
	hills.frequency = 0.004
	detail.seed = value + 1
	detail.frequency = 0.035
	flats = []
	for spot in [[arena_centre(), ARENA_RADIUS + 6.0], [camp_centre(), 16.0]]:
		var centre: Vector2 = spot[0]
		flats.append({"centre": centre, "radius": spot[1], "height": _wild_height(centre.x, centre.y)})

func arena_centre() -> Vector2:
	return REGIONS.point(0, ARENA_DISTANCE)

func camp_centre() -> Vector2:
	return REGIONS.point(0, CAMP_DISTANCE)

func height(x: float, z: float) -> float:
	var result := _wild_height(x, z)
	for flat in flats:
		var distance: float = Vector2(x, z).distance_to(flat["centre"])
		if distance < float(flat["radius"]) + FLAT_BLEND:
			var t := smoothstep(float(flat["radius"]), float(flat["radius"]) + FLAT_BLEND, distance)
			result = lerpf(float(flat["height"]), result, t)
	return result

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
