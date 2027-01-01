extends SceneTree

const UNIT_SCRIPT = preload("res://scripts/unit.gd")
const CONVERSATION_SCRIPT = preload("res://scripts/npc_conversation.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run_test")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run_test() -> void:
    var world := Node3D.new()
    world.name = "EmbodiedNpcTestWorld"
    root.add_child(world)
    await process_frame

    var floor_body := StaticBody3D.new()
    var floor_shape := CollisionShape3D.new()
    var floor_box := BoxShape3D.new()
    floor_box.size = Vector3(30.0, 1.0, 30.0)
    floor_shape.shape = floor_box
    floor_shape.position.y = -0.5
    floor_body.add_child(floor_shape)
    world.add_child(floor_body)

    var wall_body := StaticBody3D.new()
    var wall_shape := CollisionShape3D.new()
    var wall_box := BoxShape3D.new()
    wall_box.size = Vector3(2.5, 2.0, 0.5)
    wall_shape.shape = wall_box
    wall_shape.position.y = 1.0
    wall_shape.position.z = -2.4
    wall_body.add_child(wall_shape)
    world.add_child(wall_body)
    await physics_frame
    await physics_frame

    var npc := UNIT_SCRIPT.new() as CharacterBody3D
    npc.name = "EmbodiedTestNpc"
    world.add_child(npc)
    npc.global_position = Vector3.ZERO
    await physics_frame
    await physics_frame

    npc.set("current_poi_id", "work_garden")
    npc.set("npc_id", "conversation_test_a")
    npc.call("show_dialogue_line", "Проверка разговора")
    var bubble := npc.get_node_or_null("DialogueBubble") as Label3D
    _check(bubble != null and bubble.visible and bubble.text == "Проверка разговора", "NPC displays a visible world-space dialogue bubble")
    _check(bubble != null and bubble.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and bubble.width > 0.0, "long NPC dialogue lines wrap inside a readable world-space bubble")
    npc.call("pause_for_conversation", 2.0)
    npc.call("pause_for_conversation", 0.5)
    _check(float(npc.get("conversation_pause_remaining")) >= 2.0, "a shorter dialogue pause request cannot shorten an active conversation pause")
    npc.set_destination(npc.global_position + Vector3(8.0, 0.0, 0.0))
    var position_before_dialogue_pause := Vector2(npc.global_position.x, npc.global_position.z)
    await physics_frame
    var position_during_dialogue_pause := Vector2(npc.global_position.x, npc.global_position.z)
    _check(position_before_dialogue_pause.distance_to(position_during_dialogue_pause) < 0.01, "NPC horizontal movement is held while dialogue turns are being delivered")
    npc.set("has_destination", false)
    npc.set("conversation_pause_remaining", 0.0)
    npc.set("think_clock", 0.0)
    npc.set_destination(npc.global_position)
    npc.set("pending_learning_state", "daily_routine")
    npc.set("pending_learning_action", "return_home")
    await physics_frame
    var npc_brain: Variant = npc.get("brain")
    _check(float(npc_brain.gameplay_q.get("daily_routine|return_home", 0.0)) > 0.0, "reaching a real NPC goal feeds a positive outcome back into its role decision policy")

    var partner := UNIT_SCRIPT.new() as CharacterBody3D
    partner.name = "ConversationTestPartner"
    world.add_child(partner)
    await physics_frame
    partner.set("current_poi_id", "work_garden")
    partner.set("npc_id", "conversation_test_b")
    var conversation = CONVERSATION_SCRIPT.new(424242)
    var exchange: Dictionary = conversation.create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden"})
    _check(not exchange.is_empty(), "nearby NPCs produce a contextual dialogue exchange")
    _check(CONVERSATION_SCRIPT.new(424242).create_exchange(npc, npc, {"event":"daily_routine", "poi_id":"work_garden"}).is_empty(), "NPC conversation engine rejects self-talk")
    var saved_partner_id := str(partner.get("npc_id"))
    partner.set("npc_id", str(npc.get("npc_id")))
    _check(CONVERSATION_SCRIPT.new(424242).create_exchange(npc, partner, {"event":"daily_routine", "poi_id":"work_garden"}).is_empty(), "NPC conversation engine rejects duplicate participant identities")
    partner.set("npc_id", saved_partner_id)
    _check(str(exchange.get("topic", "")) == "урожае", "conversation topic follows the shared garden work location")
    _check(not str(exchange.get("speaker_line", "")).is_empty() and not str(exchange.get("listener_line", "")).is_empty(), "both NPCs receive a non-empty dialogue turn")
    var turns: Array = exchange.get("turns", [])
    _check(turns.size() >= 2 and turns.size() <= 4, "conversation has a bounded multi-turn structure")
    _check(int(turns[0].get("participant", -1)) == 0 and int(turns[1].get("participant", -1)) == 1, "dialogue alternates between the two participants")
    var all_lines_valid := true
    for turn in turns:
        if str(turn.get("line", "")).strip_edges().is_empty():
            all_lines_valid = false
    _check(all_lines_valid, "every generated conversational turn contains a valid line")
    _check(float(exchange.get("duration", 0.0)) > 0.0, "dialogue turns expose a positive pacing interval")
    _check(str(exchange.get("intent", "")) in ["question", "proposal", "self_disclosure", "observation"], "conversation classifies the opening speech act")
    _check(str(exchange.get("tone", "")) in ["warm", "neutral", "guarded", "tense", "playful"], "conversation exposes a relationship-aware emotional tone")
    _check(str(conversation.call("_classify_intent", "Давай проверим это вместе.")) == "proposal", "dialogue intent classifier recognizes a concrete suggestion")
    var repeat_exchange: Dictionary = CONVERSATION_SCRIPT.new(424242).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden"})
    _check(exchange == repeat_exchange, "seeded conversation generation is deterministic for reproducible tests")
    var brain_a: Variant = npc.get("brain")
    var brain_b: Variant = partner.get("brain")
    brain_a.remember("npc_dialogue", {"with": "conversation_test_b", "topic": "урожае", "line": "Мы уже обсуждали грядки."})
    var memory_exchange: Dictionary = CONVERSATION_SCRIPT.new(7).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden"})
    _check(str(memory_exchange.get("memory_reference", "")) == "урожае", "conversation engine retrieves a real shared topic from NPC long-term memory")
    var memory_referenced_in_speech := false
    for seed in range(1, 80):
        var recalled: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden"})
        if str(recalled.get("speaker_line", "")).contains("урожае"):
            memory_referenced_in_speech = true
            break
    _check(memory_referenced_in_speech, "NPC sometimes brings a remembered shared subject back into the actual spoken dialogue")
    brain_a.relationships["conversation_test_b"] = -0.8
    brain_b.relationships["conversation_test_a"] = -0.8
    brain_a.stress = 0.85
    brain_b.stress = 0.78
    var tense_exchange: Dictionary = CONVERSATION_SCRIPT.new(19).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden"})
    _check(bool(tense_exchange.get("tense", false)) and str(tense_exchange.get("tone", "")) == "tense", "high stress and mutual dislike produce a tense rather than automatically friendly exchange")
    brain_a.relationships["conversation_test_b"] = 0.0
    brain_b.relationships["conversation_test_a"] = 0.0
    brain_a.stress = 0.12
    brain_b.stress = 0.12
    brain_a.memories.clear()
    brain_b.memories.clear()
    brain_a.relationships["conversation_test_b"] = 0.82
    brain_b.relationships["conversation_test_a"] = 0.76
    var trusted_opener_seen := false
    var trusted_reply_seen := false
    for seed in range(1, 121):
        var trusted_exchange: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event":"daily_routine", "poi_id":"work_garden"})
        if str(trusted_exchange.get("relationship_state", "")) == "trusted":
            if str(trusted_exchange.get("speaker_line", "")).contains("снова встретились") or str(trusted_exchange.get("speaker_line", "")).contains("твоё мнение"):
                trusted_opener_seen = true
            if str(trusted_exchange.get("listener_line", "")).contains("тебе доверяю") or str(trusted_exchange.get("listener_line", "")).contains("выручил"):
                trusted_reply_seen = true
    _check(trusted_opener_seen, "trusted NPC pairs use warm relationship-specific opening lines")
    _check(trusted_reply_seen, "trusted NPC pairs respond with reciprocal trust and shared history")

    brain_a.relationships["conversation_test_b"] = -0.25
    brain_b.relationships["conversation_test_a"] = -0.28
    var guarded_opener_seen := false
    var guarded_reply_seen := false
    for seed in range(1, 121):
        var guarded_exchange: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event":"daily_routine", "poi_id":"work_garden"})
        if str(guarded_exchange.get("relationship_state", "")) == "guarded":
            if str(guarded_exchange.get("speaker_line", "")).contains("обсудим только") or str(guarded_exchange.get("speaker_line", "")).contains("не хочу спорить"):
                guarded_opener_seen = true
            if str(guarded_exchange.get("listener_line", "")).contains("не уверен") or str(guarded_exchange.get("listener_line", "")).contains("держаться дела"):
                guarded_reply_seen = true
    _check(guarded_opener_seen, "guarded NPC pairs keep conversational distance without automatically escalating into conflict")
    _check(guarded_reply_seen, "guarded NPC pairs use cautious, relationship-specific replies")

    brain_a.relationships["conversation_test_b"] = -0.82
    brain_b.relationships["conversation_test_a"] = -0.76
    var hostile_dialogue_seen := false
    for seed in range(1, 121):
        var hostile_exchange: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event":"daily_routine", "poi_id":"work_garden"})
        var hostile_line := str(hostile_exchange.get("speaker_line", ""))
        if str(hostile_exchange.get("relationship_state", "")) == "hostile" and (hostile_line.contains("нашу ссору") or hostile_line.contains("непросто общаться")):
            hostile_dialogue_seen = true
            break
    _check(hostile_dialogue_seen, "hostile NPC pairs can acknowledge unresolved conflict without always escalating")
    brain_a.relationships["conversation_test_b"] = 0.0
    brain_b.relationships["conversation_test_a"] = 0.0

    var strategy_original_curiosity_b := float(brain_b.personality.get("curiosity", 0.5))
    var strategy_original_discipline_b := float(brain_b.personality.get("discipline", 0.5))
    var strategy_original_sociability_b := float(brain_b.personality.get("sociability", 0.5))
    brain_b.personality["curiosity"] = 0.95
    _check(str(CONVERSATION_SCRIPT.new(31).call("_choose_response_strategy", "question", "new", brain_b)) == "investigate_question", "curious listeners choose to investigate rather than give an unsupported answer")
    brain_b.personality["discipline"] = 0.95
    _check(str(CONVERSATION_SCRIPT.new(32).call("_choose_response_strategy", "proposal", "new", brain_b)) == "evaluate_proposal", "disciplined listeners evaluate a proposal before accepting it")
    brain_b.personality["sociability"] = 0.95
    _check(str(CONVERSATION_SCRIPT.new(33).call("_choose_response_strategy", "self_disclosure", "new", brain_b)) == "empathize", "sociable listeners respond empathetically to personal disclosures")
    _check(str(CONVERSATION_SCRIPT.new(34).call("_choose_response_strategy", "observation", "hostile", brain_b)) == "challenge", "hostile relationships can produce a reasoned challenge instead of automatic agreement")
    _check(str(CONVERSATION_SCRIPT.new(35).call("_choose_response_strategy", "proposal", "trusted", brain_b)) == "accept_proposal", "trusted relationships make cooperative acceptance more likely")
    brain_b.personality["curiosity"] = strategy_original_curiosity_b
    brain_b.personality["discipline"] = strategy_original_discipline_b
    brain_b.personality["sociability"] = strategy_original_sociability_b

    brain_a.relationships["conversation_test_b"] = 0.82
    brain_b.relationships["conversation_test_a"] = 0.76
    var relationship_opener_kept_priority := false
    for seed in range(1, 121):
        var priority_exchange: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(
            npc,
            partner,
            {"event":"daily_routine", "poi_id":"work_garden", "speaker_activity":"tend_crops"}
        )
        var priority_line := str(priority_exchange.get("speaker_line", ""))
        if bool(priority_exchange.get("relationship_driven", false)) and (priority_line.contains("снова встретились") or priority_line.contains("твоё мнение")):
            relationship_opener_kept_priority = true
            break
    _check(relationship_opener_kept_priority, "relationship-specific opening lines are not overwritten by routine work chatter")
    brain_a.relationships["conversation_test_b"] = 0.0
    brain_b.relationships["conversation_test_a"] = 0.0

    var distinct_lines := {}
    for seed in range(1, 13):
        var varied: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden"})
        distinct_lines[str(varied.get("speaker_line", ""))] = true
    _check(distinct_lines.size() >= 3, "different deterministic seeds produce varied dialogue instead of one fixed exchange")
    npc.set("current_activity_action", "tend_crops")
    var activity_context_seen := false
    for seed in range(1, 80):
        var activity_exchange: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden", "speaker_activity": "tend_crops"})
        if str(activity_exchange.get("speaker_line", "")).contains("грядки"):
            activity_context_seen = true
            break
    _check(activity_context_seen, "NPC dialogue can draw directly from the speaker's current work activity")
    var listener_activity_seen := false
    for seed in range(1, 100):
        var listener_exchange: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden", "speaker_activity": "tend_crops", "listener_activity": "gather_and_cut_wood"})
        if str(listener_exchange.get("listener_line", "")).contains("древесиной"):
            listener_activity_seen = true
            break
    _check(listener_activity_seen, "the listener's reply can reflect their own different work task")
    var original_sociability_a := float(brain_a.personality.get("sociability", 0.5))
    var original_sociability_b := float(brain_b.personality.get("sociability", 0.5))
    brain_a.personality["sociability"] = 0.95
    brain_b.personality["sociability"] = 0.95
    var playful_exchange_seen := false
    for seed in range(1, 120):
        var playful: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(npc, partner, {"event": "daily_routine", "poi_id": "work_garden"})
        if bool(playful.get("humor", false)) and str(playful.get("tone", "")) == "playful":
            playful_exchange_seen = true
            break
    _check(playful_exchange_seen, "highly sociable, calm NPCs sometimes introduce a contextual joke")
    brain_a.personality["sociability"] = original_sociability_a
    brain_b.personality["sociability"] = original_sociability_b

    # Active world events must survive competing small-talk, personality and activity signals.
    brain_a.memories.clear()
    brain_b.memories.clear()
    brain_a.personality["sociability"] = 0.98
    brain_b.personality["sociability"] = 0.98
    var event_cases := [
        {"event":"neighbor_needs_help", "speaker_markers":["Соседям", "у соседей"], "reply_markers":["Кого именно", "Давай разделим"]},
        {"event":"weather_bad", "speaker_markers":["Погода быстро портится", "Ветер усиливается"], "reply_markers":["Сначала проверю", "перенести дела снаружи"]},
        {"event":"family_separated", "speaker_markers":["Семья давно", "не хватает близких"], "reply_markers":["Я попробую найти", "поможем им встретиться"]},
        {"event":"supplies_low", "speaker_markers":["Припасы заканчиваются", "следить за запасами"], "reply_markers":["Нужно проверить кладовую", "пересчитать запасы"]}
    ]
    for event_index in range(event_cases.size()):
        var event_case: Dictionary = event_cases[event_index]
        var event_exchange: Dictionary = CONVERSATION_SCRIPT.new(800 + event_index).create_exchange(
            npc,
            partner,
            {"event":event_case["event"], "poi_id":"work_garden", "speaker_activity":"tend_crops"}
        )
        _check(bool(event_exchange.get("event_driven", false)) and str(event_exchange.get("event", "")) == str(event_case["event"]), "active village event is preserved as the dialogue's primary context: " + str(event_case["event"]))
        var speaker_is_contextual := false
        for marker in event_case["speaker_markers"]:
            if str(event_exchange.get("speaker_line", "")).contains(str(marker)):
                speaker_is_contextual = true
                break
        _check(speaker_is_contextual, "NPC opens with a line about the actual world event: " + str(event_case["event"]))
        var listener_is_contextual := false
        for marker in event_case["reply_markers"]:
            if str(event_exchange.get("listener_line", "")).contains(str(marker)):
                listener_is_contextual = true
                break
        _check(listener_is_contextual, "listener responds with an event-specific answer: " + str(event_case["event"]))

    brain_a.memories.clear()
    brain_b.memories.clear()
    brain_a.remember("npc_dialogue", {"with":"conversation_test_b", "topic":"помощи", "line":"Мы помогали соседям.", "event":"neighbor_needs_help"})
    var past_event_recalled := false
    for seed in range(1, 100):
        var past_event_exchange: Dictionary = CONVERSATION_SCRIPT.new(seed).create_exchange(
            npc,
            partner,
            {"event":"daily_routine", "poi_id":"work_garden"}
        )
        if str(past_event_exchange.get("event_memory_reference", "")) == "neighbor_needs_help" and str(past_event_exchange.get("speaker_line", "")).contains("помогали соседям"):
            past_event_recalled = true
            break
    _check(past_event_recalled, "NPC can bring up a past world event remembered from a conversation with this exact partner")
    brain_a.memories.clear()
    brain_a.remember("npc_dialogue", {"with":"conversation_test_b", "event":"neighbor_needs_help"})
    for memory_index in range(9):
        brain_a.remember("npc_dialogue", {"with":"conversation_test_b", "event":"daily_routine"})
    _check(str(CONVERSATION_SCRIPT.new(902).call("_last_shared_event", brain_a, "conversation_test_b")).is_empty(), "old event memories expire after eight newer conversations with the same partner")
    var current_event_overrides_memory: Dictionary = CONVERSATION_SCRIPT.new(901).create_exchange(
        npc,
        partner,
        {"event":"weather_bad", "poi_id":"work_garden"}
    )
    var current_event_line := str(current_event_overrides_memory.get("speaker_line", ""))
    _check(bool(current_event_overrides_memory.get("event_driven", false)) and (current_event_line.contains("Погода быстро портится") or current_event_line.contains("Ветер усиливается")), "a live world event takes priority over a remembered past event")
    brain_a.personality["sociability"] = original_sociability_a
    brain_b.personality["sociability"] = original_sociability_b
    partner.global_position = Vector3(8.0, 0.0, 8.0)

    var perception: Dictionary = npc.call("_sense_navigation", Vector3.FORWARD)
    _check(bool(perception.get("forward", false)), "NPC physics ray detects the wall in its real 3D world")
    _check(not (bool(perception.get("left", false)) and bool(perception.get("right", false))), "at least one side probe identifies a traversable direction")

    npc.call("set_destination", Vector3(0.0, 0.0, -8.0))
    var minimum_x := npc.global_position.x
    var maximum_x := npc.global_position.x
    for frame in range(600):
        await physics_frame
        minimum_x = minf(minimum_x, npc.global_position.x)
        maximum_x = maxf(maximum_x, npc.global_position.x)
        if not bool(npc.get("has_destination")):
            break

    _check(minimum_x < -1.35 or maximum_x > 1.35, "NPC physically steers sideways instead of walking through the obstacle")
    _check(not bool(npc.get("has_destination")), "NPC reaches the destination using CharacterBody3D physics")
    var final_destination_distance := Vector2(npc.global_position.x, npc.global_position.z + 8.0).length()
    print("NPC_NAV_FINAL_DIAGNOSTIC: position=%s horizontal_distance=%.4f destination_active=%s" % [str(npc.global_position), final_destination_distance, str(bool(npc.get("has_destination")))])
    _check(final_destination_distance < 0.65, "NPC ends near the requested horizontal destination (distance=%.3f)" % final_destination_distance)
    var learned_brain: Variant = npc.get("brain")
    _check(learned_brain != null and not learned_brain.gameplay_q.is_empty(), "NPC records learning feedback from physical navigation outcomes")

    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
    var report := FileAccess.open("res://build/npc_embodied_report.json", FileAccess.WRITE)
    if report != null:
        report.store_string(JSON.stringify({
            "test": "godot_physics_obstacle_navigation",
            "checks": checks,
            "failures": failures,
            "minimum_x": minimum_x,
            "maximum_x": maximum_x,
            "final_position": {"x": npc.global_position.x, "y": npc.global_position.y, "z": npc.global_position.z},
            "destination_reached": not bool(npc.get("has_destination")),
            "renderer": "headless_physics_no_visual_device_claim"
        }, "\t"))
        report.close()

    print("NPC EMBODIED PHYSICS TEST: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
