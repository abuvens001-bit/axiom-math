extends RefCounted
# Fairness: threats are sized from what the player really has.

const FIGHTER = preload("res://scripts/fighter.gd")
const BOSS_MIN_SOLDIERS := 6
const BOSS_COOLDOWN := 60 # ticks between great threats
const BOSS_SECONDS := 12.0 # how long the whole army needs to bring one down, unhurt
const MIN_DIFFICULTY := 0.75
const MAX_DIFFICULTY := 1.25

# frail: only help and discovery. guarded: small raids. ready: anything.
static func tier(view: Dictionary) -> String:
    if float(view.get("food_days", 0.0)) < 3.0 or float(view.get("recent_losses", 0.0)) > 0.4 or int(view.get("defenders", 0)) == 0:
        return "frail"
    return "ready" if int(view.get("soldiers", 0)) >= BOSS_MIN_SOLDIERS else "guarded"

static func boss_block(view: Dictionary) -> String:
    if str(view.get("telemetry", "")) != "complete":
        return "the world cannot be read fully"
    if int(view.get("soldiers", 0)) < BOSS_MIN_SOLDIERS:
        return "fewer than %d soldiers" % BOSS_MIN_SOLDIERS
    if tier(view) != "ready":
        return "the village is recovering"
    if float(view.get("food_days", 0.0)) < 5.0:
        return "supplies are low"
    if bool(view.get("under_attack", false)) or bool(view.get("boss_alive", false)):
        return "a threat is already active"
    if int(view.get("ticks_since_boss", BOSS_COOLDOWN)) < BOSS_COOLDOWN:
        return "too soon after the last great threat"
    return ""

# Never more than about half the army plus the towers.
static func raid_size(view: Dictionary, difficulty: float) -> int:
    var wanted := int(round(float(view.get("soldiers", 0)) * 0.5 * difficulty)) + int(view.get("towers", 0))
    return clampi(wanted, 1, mini(10, maxi(1, int(view.get("defenders", 0)))))

# A boss the present army can beat: its health follows the army's strength,
# and its blows are too weak to wear the army down first.
static func boss_numbers(view: Dictionary, difficulty: float) -> Dictionary:
    var scale := clampf(difficulty, MIN_DIFFICULTY, MAX_DIFFICULTY)
    return {
        "hp": snappedf(maxf(300.0, float(view.get("army_dps", 0.0)) * BOSS_SECONDS * scale), 1.0),
        "damage": clampf(float(view.get("army_hp", 0.0)) / 110.0 * scale, 4.0, 22.0),
        "slam": clampf(10.0 * scale, 8.0, 13.0),
    }

static func army_dps(soldiers: Array) -> float:
    var total := 0.0
    for soldier in soldiers:
        total += float(FIGHTER.TYPES[soldier.kind]["damage"]) * (0.7 + 0.3 * soldier.morale) / FIGHTER.ATTACK_SECONDS
    return total
