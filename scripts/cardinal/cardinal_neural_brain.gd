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
var baseline: Array = []
var ready := false

func load_weights(path: String = "user://cardinal_brain.json") -> bool:
    var chosen := path
    if not FileAccess.file_exists(chosen):
        chosen = "res://assets/cardinal/cardinal_brain.json"
    if not FileAccess.file_exists(chosen):
        _initialize_weights()
        return false
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(chosen))
    if not parsed is Dictionary or parsed.get("architecture", []) != [INPUTS, HIDDEN, ACTIONS]:
        _initialize_weights()
        return false
    if not (parsed.get("w1") is Array) or not (parsed.get("w2") is Array):
        _initialize_weights()
        return false
    if parsed.w1.size() != HIDDEN or parsed.w2.size() != ACTIONS:
        _initialize_weights()
        return false
    w1 = parsed.w1
    b1 = parsed.get("b1", [])
    w2 = parsed.w2
    b2 = parsed.get("b2", [])
    baseline = parsed.get("baseline", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
    trained_episodes = maxi(0, int(parsed.get("trained_episodes", 0)))
    ready = true
    return true

func _initialize_weights() -> void:
    w1 = []
    b1 = []
    w2 = []
    b2 = []
    baseline = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
    for h in range(HIDDEN):
        var row := []
        for i in range(INPUTS):
            row.append(float(((h * 17 + i * 13 + 3) % 29) - 14) * 0.003)
        w1.append(row)
        b1.append(0.0)
    for a in range(ACTIONS):
        var row := []
        for h in range(HIDDEN):
            row.append(float(((a * 19 + h * 7 + 5) % 31) - 15) * 0.003)
        w2.append(row)
        b2.append(0.0)
    ready = true

func features(seen: Dictionary) -> Array:
    return [
        clampf(float(seen.get("food_days", 0.0)) / 20.0, 0.0, 1.0),
        clampf(float(seen.get("soldiers", 0)) / 60.0, 0.0, 1.0),
        float(["frail", "guarded", "ready"].find(str(seen.get("tier", "frail"))) + 1) / 3.0,
        1.0 if bool(seen.get("under_attack", false)) else 0.0,
        clampf(float(seen.get("sites", 0)) / 20.0, 0.0, 1.0),
        1.0 if bool(seen.get("boss_allowed", false)) else 0.0,
        clampf(float(seen.get("recent_losses", 0.0)), 0.0, 1.0),
        1.0 if bool(seen.get("boss_alive", false)) or bool(seen.get("under_attack", false)) else 0.0
    ]

func scores(seen: Dictionary) -> Dictionary:
    var result := {}
    for id in ACTION_IDS:
        result[id] = 1.0
    if not ready:
        return result
    var x := features(seen)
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

# Online REINFORCE update from a completed real in-game CARDINAL event.
# reward: positive for a useful outcome, negative for failure/avoidable harm.
func learn(state: Array, action_id: String, reward: float) -> void:
    if not ready or state.size() != INPUTS or not ACTION_IDS.has(action_id):
        return
    var action := ACTION_IDS.find(action_id)
    var hidden := []
    for h in range(HIDDEN):
        var z := float(b1[h]) if h < b1.size() else 0.0
        for i in range(INPUTS):
            z += float(w1[h][i]) * float(state[i])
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
        return
    var probs := []
    for a in range(ACTIONS):
        probs.append(float(logits[a]) / total)
    var advantage := clampf(reward - float(baseline[action]), -2.0, 2.0)
    baseline[action] = lerpf(float(baseline[action]), reward, 0.01)
    var hidden_grad := []
    hidden_grad.resize(HIDDEN)
    hidden_grad.fill(0.0)
    var rate := 0.002
    for a in range(ACTIONS):
        var grad: float = (1.0 if a == action else 0.0) - float(probs[a])
        for h in range(HIDDEN):
            hidden_grad[h] += grad * float(w2[a][h])
            w2[a][h] = float(w2[a][h]) + rate * advantage * grad * hidden[h]
        b2[a] = float(b2[a]) + rate * advantage * grad
    for h in range(HIDDEN):
        var dz: float = hidden_grad[h] * (1.0 - hidden[h] * hidden[h])
        for i in range(INPUTS):
            w1[h][i] = float(w1[h][i]) + rate * advantage * dz * float(state[i])
        b1[h] = float(b1[h]) + rate * advantage * dz
    trained_episodes += 1
    _save_weights()

func _save_weights() -> void:
    var data := {"version": 1, "architecture": [INPUTS, HIDDEN, ACTIONS],
        "trained_episodes": trained_episodes, "w1": w1, "b1": b1,
        "w2": w2, "b2": b2, "baseline": baseline}
    var file := FileAccess.open("user://cardinal_brain.json", FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify(data))
        file.close()
