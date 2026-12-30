# NEXORA NPC Verification Matrix

This matrix turns the reusable NPC blueprint into observable acceptance checks. It is a test plan, not a report of tests already executed.

## Test principles

- Every test states its setup, action, expected result, and diagnostic output.
- Prefer deterministic seeds and a controllable simulation clock.
- Assert behavior and state transitions, not implementation-specific private fields.
- Keep unit, integration, soak, and Android tests separate so failures are attributable.
- Never turn a failing test into a warning or skip merely to make CI pass.

## A. Identity and profile

| ID | Scenario | Expected result |
|---|---|---|
| ID-01 | Spawn with a valid profile | Stable ID and profile version are assigned |
| ID-02 | Spawn with missing required profile data | Spawn is rejected with a clear validation error |
| ID-03 | Load an older supported profile version | Explicit migration produces valid current data |
| ID-04 | Two NPCs use the same profile | Shared configuration is read-only; mutable state is independent |
| ID-05 | Optional visual asset is missing | NPC remains valid and uses a safe visual fallback |

## B. Embodiment and locomotion

| ID | Scenario | Expected result |
|---|---|---|
| BODY-01 | Spawn on valid terrain | Actor is grounded and collision is active |
| BODY-02 | Request a reachable destination | Actor moves and reports actual displacement |
| BODY-03 | Request an unreachable destination | Navigation returns a bounded failure, not an infinite retry |
| BODY-04 | Place an obstacle in the path | Actor avoids it or reports blocked/stuck state |
| BODY-05 | Remove movement intent | Actor decelerates/stops according to controller rules |
| BODY-06 | Use an empty/missing mesh | Bounds and rendering fallback do not crash gameplay |
| BODY-07 | Rotate while moving | Facing follows locomotion intent without abrupt invalid transforms |

## C. Perception and decision-making

| ID | Scenario | Expected result |
|---|---|---|
| BRAIN-01 | Present one valid high-priority goal | Goal is considered and selected |
| BRAIN-02 | Present an action with unmet preconditions | Action is rejected with a reason code |
| BRAIN-03 | Present equal-scored candidates with fixed seed | Tie-breaking is reproducible |
| BRAIN-04 | Add a safety/emergency event | Emergency override interrupts lower-priority work |
| BRAIN-05 | Remove a target during an action | Action transitions to interrupted/failed safely |
| BRAIN-06 | Exhaust the decision budget | NPC defers lower-priority reconsideration without invalid state |

## D. Needs, schedule, and autonomy

| ID | Scenario | Expected result |
|---|---|---|
| NEED-01 | Advance simulation time | Needs change within configured bounds |
| NEED-02 | Apply recovery activity | Only configured needs and outcomes change |
| SCHED-01 | Enter mandatory sleep/meal/work window | Required activity becomes eligible |
| SCHED-02 | Leave mandatory window | NPC can select autonomous free-time activities |
| SCHED-03 | Trigger emergency during routine | Emergency takes precedence and routine can resume later |
| SCHED-04 | Save/load during a schedule window | Schedule phase and remaining timing are preserved |

## E. Capabilities and professions

| ID | Scenario | Expected result |
|---|---|---|
| CAP-01 | Attach a capability with satisfied dependencies | Capability registers once |
| CAP-02 | Attach a capability with missing dependencies | Validation reports the missing dependency |
| CAP-03 | Spawn two professions from one base profile | Both share core behavior and retain distinct allowed actions |
| CAP-04 | Change profession through supported transition | Profile/state migration is explicit and valid |
| CAP-05 | Remove an optional capability | Core NPC remains operational |

## F. Interaction and outcomes

| ID | Scenario | Expected result |
|---|---|---|
| INT-01 | Valid interaction between two NPCs | Both participants receive the defined outcome |
| INT-02 | Repeat a cooldown-limited interaction | Duplicate reward is rejected |
| INT-03 | Interrupt interaction midway | Partial effects are not incorrectly committed |
| INT-04 | Save/load during interaction | Resume or cancellation follows documented lifecycle |
| INT-05 | Repeat the same event delivery | Outcome is applied exactly once where idempotency is required |

## G. Persistence and learning

| ID | Scenario | Expected result |
|---|---|---|
| SAVE-01 | Save and load a baseline NPC | Identity, needs, profile, skills, and schedule are preserved |
| SAVE-02 | Load malformed save data | Safe rejection or documented recovery; no silent corruption |
| SAVE-03 | Load save with unknown optional field | Version policy is followed without crashing |
| LEARN-01 | Apply bounded positive/negative feedback | Learning update stays within configured bounds |
| LEARN-02 | Repeat reward-farming pattern | Anti-farming rules prevent unbounded reward accumulation |
| LEARN-03 | Run same seeded training twice | Comparable deterministic summary metrics are produced |

## H. Scale and soak

Run each population tier with fixed scenario, seed, duration, device/runtime details, and logging level.

| Tier | Purpose | Required measurements |
|---|---|---|
| 10 NPCs | Functional baseline | decision latency, navigation failures, state validity |
| 50 NPCs | Small settlement | frame-time distribution, CPU time, memory |
| 100 NPCs | Settlement load | update budget, perception cost, navigation cost |
| 500 NPCs | Stress profile | deferred update count, worst-case frame time, memory |
| 1,000 NPCs | Upper-bound experiment | stable simulation progress, bounded queues, failure count |

A training run with many episodes is not a substitute for concurrent population testing. Report the actual number of simultaneously active actors.

## I. Android acceptance

- Install and launch on a real supported Android device.
- Verify touch movement, selection, camera, and interaction.
- Measure cold start, memory use, frame-time percentiles, and thermal behavior over a defined soak period.
- Verify low-quality settings reduce visual cost without disabling gameplay correctness.
- Confirm no editor-only or desktop-only dependency is required at runtime.
- Re-run a small NPC scenario after graphics/performance changes.

## J. CI reporting template

For every validation run, publish:
- commit SHA and Godot/Rust/Android toolchain versions;
- test IDs executed and total pass/fail/skip counts;
- random seed and simulation duration;
- active NPC count (distinguish concurrent NPCs from training episodes);
- frame-time and memory measurements where relevant;
- failure reason, relevant log excerpt, and artifact links.

## Release gate

A milestone is accepted only when all required tests for that milestone pass, no required test is silently skipped, reports are attached, and the Android build remains valid. A green unrelated job does not compensate for a failed required job.
