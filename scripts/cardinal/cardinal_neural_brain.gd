extends RefCounted
# Small trainable MLP policy: 8 world-state inputs -> 12 tanh units -> 7 event actions.
# Weights are produced by tools/cardinal_brain and loaded as JSON.
const INPUTS := 8
const HIDDEN := 12
const ACTIONS := 7
const ACTION_IDS := ["relief", "refugees", "ruins", "neighbours", "drought", "bandits", "darkness"]
var w1: Array = []
var b1: Array = []
var w2: Array = []
var b2: Array = []
var trained_episodes := 0
var ready := false

func load_weights(path: String = "user://cardinal_brain.json") -> bool:
    var chosen := path
    if not FileAccess.file_exists(chosen):
        chosen = "res://assets/cardinal/cardinal_brain.json"
    if not FileAccess.file_exists(chosen):
        return false
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(chosen))
    if not parsed is Dictionary or parsed.get("architecture", []) != [INPUTS, HIDDEN, ACTIONS]:
        return false
    if not parsed.get("w1") is Array or not parsed.get("w2") is Array:
        return false
    if parsed.w1.size() != HIDDEN or parsed.w2.size() != ACTIONS:
        return false
    w1 = parsed.w1
    b1 = parsed.get("b1", [])
    w2 = parsed.w2
    b2 = parsed.get("b2", [])
    trained_episodes = maxi(0, int(parsed.get("trained_episodes", 0)))
    ready = true
    return true

func _features(seen: Dictionary) -> Array:
    return [
        clampf(float(seen.get("food_days", 0.0)) / 20.0, 0.0, 1.0),
        clampf(float(seen.get("soldiers", 0)) / 60.0, 0.0, 1.0),
        float(["frail", "guarded", "ready"].find(str(seen.get("tier", "frail"))) + 1) / 3.0,
        1.0 if bool(seen.get("under_attack", false)) else 0.0,
        clampf(float(seen.get("sites", 0)) / 20.0, 0.0, 1.0),
        1.0 if bool(seen.get("boss_allowed", false)) else 0.0,
        clampf(float(seen.get("recent_losses", 0.0)), 0.0, 1.0),
        1.0 if bool(seen.get("boss_alive", false)) else 0.0
    ]

func scores(seen: Dictionary) -> Dictionary:
    var result := {}
    for id in ACTION_IDS:
        result[id] = 1.0
    if not ready:
        return result
    var x := _features(seen)
    var hidden := []
    for h in range(HIDDEN):
        var z := float(b1[h]) if h < b1.size() else 0.0
        for i in range(INPUTS):
            z += float(w1[h][i]) * x[i]
        hidden.append(tanh(z))
    var logits := []
    var max_logit := -INF
    for a in range(ACTIONS):
        var z := float(b2[a]) if a < b2.size() else 0.0
        for h in range(HIDDEN):
            z += float(w2[a][h]) * hidden[h]
        logits.append(z)
        max_logit = maxf(max_logit, z)
    var total := 0.0
    for a in range(ACTIONS):
        logits[a] = exp(clampf(logits[a] - max_logit, -30.0, 30.0))
        total += logits[a]
    if total <= 0.0:
        return result
    for a in range(ACTIONS):
        result[ACTION_IDS[a]] = maxf(0.05, float(logits[a]) / total * ACTIONS)
    return result
