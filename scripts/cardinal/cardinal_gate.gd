extends RefCounted
# The only door into the world: a short list of operations, each with hard limits.
# Nothing here can reach an NPC's mind or a state's government, because no
# operation for that exists.

const OPERATIONS := ["notice", "grant", "season", "wanderer", "site", "reshape", "raid", "camp_guards", "boss"]
const SITE_KINDS := ["ruin", "shrine", "camp", "obelisk", "hamlet", "fortress", "city", "dungeon"]
const FORBIDDEN := ["controls_npc_mind", "changes_state_governance", "script", "source_code", "command", "eval", "delete_world", "irreversible"]
const MAX_GRANT := 150
const MAX_SITES := 8
const MAX_LANDFORMS := 3
const MAX_RADIUS := 14.0
const MAX_HEIGHT := 3.0
const MAX_WANDERERS := 6
const MAX_RAIDERS := 10
const MIN_VILLAGE_DISTANCE := 42.0
const EDGE := 112.0

static func deny(reason: String) -> Dictionary:
    return {"ok": false, "reason": reason}

# Called when an action is planned and again when it is carried out.
static func check(action: Dictionary, view: Dictionary) -> Dictionary:
    for key in FORBIDDEN:
        if action.has(key):
            return deny("forbidden field: " + key)
    var op := str(action.get("op", ""))
    if not OPERATIONS.has(op):
        return deny("unknown operation")
    match op:
        "grant":
            for resource in action.get("amounts", {}):
                if not resource in ["gold", "wood", "food", "stone"] or absi(int(action["amounts"][resource])) > MAX_GRANT:
                    return deny("grant outside limits")
        "season":
            if absi(int(action.get("food", 0))) > 4 or int(action.get("ticks", 0)) < 1 or int(action.get("ticks", 0)) > 30:
                return deny("season outside limits")
        "wanderer":
            if int(view.get("wanderers", 0)) >= MAX_WANDERERS or int(view.get("population", 0)) >= 30:
                return deny("the village is full")
        "site":
            if not SITE_KINDS.has(str(action.get("kind", ""))):
                return deny("unknown site kind")
            if int(view.get("sites", 0)) >= MAX_SITES:
                return deny("too many sites")
            return _check_place(action.get("at"))
        "reshape":
            if int(view.get("landforms", 0)) >= MAX_LANDFORMS:
                return deny("too many landforms")
            if float(action.get("radius", 0.0)) <= 0.0 or float(action.get("radius", 0.0)) > MAX_RADIUS or absf(float(action.get("height", 0.0))) > MAX_HEIGHT:
                return deny("landform outside limits")
            return _check_place(action.get("at"))
        "raid", "camp_guards":
            var count := int(action.get("count", 0))
            if count < 1 or count > MAX_RAIDERS or count > int(view.get("defenders", 0)):
                return deny("more enemies than the defenders can meet")
            if op == "raid" and bool(view.get("under_attack", false)):
                return deny("an attack is already under way")
        "boss":
            if not bool(view.get("boss_allowed", false)):
                return deny(str(view.get("boss_block", "the world is not ready")))
    return {"ok": true, "reason": ""}

static func _check_place(at: Variant) -> Dictionary:
    if not at is Vector2 or not is_finite(at.x) or not is_finite(at.y):
        return deny("no place given")
    if absf(at.x) > EDGE or absf(at.y) > EDGE:
        return deny("outside the world")
    if at.length() < MIN_VILLAGE_DISTANCE:
        return deny("too close to the village")
    return {"ok": true, "reason": ""}
