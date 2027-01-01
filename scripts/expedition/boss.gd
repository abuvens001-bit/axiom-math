extends RefCounted
# The Ash Lord's mind: three phases that add attacks. It only decides; the
# expedition shows the warnings and applies the damage.

const PHASE_AT := [0.66, 0.33]
const NAMES := ["Пламя клинка", "Пробуждение пепла", "Небесный огонь"]
const BASE_HEALTH := 2000.0
const REACH := 5.0

var max_health := BASE_HEALTH
var health := BASE_HEALTH
var scale := 1.0
var phase := 1
var clock := 2.5
var turn := 0
var rng := RandomNumberGenerator.new()

func setup(difficulty: float, allies: int, value: int) -> void:
	scale = clampf(difficulty, 0.8, 1.5)
	max_health = BASE_HEALTH * scale * (1.0 + 0.12 * maxi(0, allies - 3))
	health = max_health
	phase = 1
	clock = 2.5
	turn = 0
	rng.seed = value

# Returns true when the blow starts a new phase.
func hurt(amount: float) -> bool:
	health = maxf(0.0, health - amount)
	var next := 1
	for limit in PHASE_AT:
		if health <= max_health * limit:
			next += 1
	if next > phase and health > 0.0:
		phase = next
		clock = 1.5
		turn = 0
		return true
	return false

# Warnings to place now: {at, radius, delay, damage}; "summon" lists creatures.
func think(delta: float, here: Vector2, hero: Vector2, arena: Vector2, arena_radius: float) -> Dictionary:
	var order := {"warnings": [], "summon": []}
	clock -= delta
	if clock > 0.0:
		return order
	clock = [3.2, 2.9, 2.2][phase - 1]
	turn += 1
	var hit := 30.0 * scale
	if here.distance_to(hero) < 8.0 and turn % 2 == 0:
		order["warnings"].append({"at": here, "radius": 7.5, "delay": 1.1, "damage": hit * 1.4})
	else:
		order["warnings"].append({"at": hero, "radius": 3.5, "delay": 1.2, "damage": hit})
	if phase >= 2:
		if turn % 4 == 1:
			order["summon"] = ["hound", "hound", "wisp"]
		for i in range(3):
			var at := hero + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.0, 11.0)
			order["warnings"].append({"at": at, "radius": 3.0, "delay": 1.5, "damage": hit * 0.8})
	if phase == 3:
		for i in range(7):
			var at := arena + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * arena_radius
			order["warnings"].append({"at": at, "radius": 4.0, "delay": 1.8, "damage": hit})
	return order
