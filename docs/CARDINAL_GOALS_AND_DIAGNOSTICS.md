# CARDINAL Goal Planning and Diagnostics

## Goal planner
CardinalGoalPlanner stores a small set of long-horizon world-level goals. It prioritises recovery when supplies or stability are low, otherwise exploration, and only creates threat-preparation goals when the shared threat policy permits escalation. Goal domains are allow-listed; NPC control and state governance are excluded.

## Diagnostics
CardinalDiagnostics turns a runtime report into a readable explanation containing world tick, population, player count, threat capacity, readiness, resilience, policy reason and proposal details. It explicitly reports that the current foundation does not execute world mutations.

## Learning and planning boundary
Goal prioritisation is currently deterministic and evidence-informed through the shared policy. It is not an LLM planner or neural model. Future generative planning may propose goals, but it must use the same domain allow-list, capacity limits and validation path.
