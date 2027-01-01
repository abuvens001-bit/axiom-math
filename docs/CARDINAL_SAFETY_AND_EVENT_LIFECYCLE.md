# CARDINAL Safety Core and Event Lifecycle

## Event lifecycle
CardinalEventRegistry validates event identity, limits active events, prevents concurrent major threats, advances staged events by world ticks, records outcomes and persists bounded history. It does not itself apply event effects. A future live event adapter must map stage changes to tested game systems and preserve player agency.

## Safety core
CardinalSafetyCore provides a second preflight after the action gate, refuses irreversible/global changes and requires complete telemetry for regional modifications. Its transaction journal stores a recovery snapshot and returns it on rollback. The actual world adapter must apply that returned state and verify restoration; this module does not pretend to perform the restoration itself.

## Execution contract
No world mutation should occur until:
1. a typed action passes CardinalActionGate;
2. CardinalSafetyCore preflight passes against a fresh world snapshot;
3. a recoverable before-state is captured;
4. the action is executed by a narrow game-owned adapter;
5. postconditions are checked;
6. the transaction is committed or rolled back.

## Current limitation
The registry and safety core are implemented as deterministic data systems. Actual in-game event effects, world snapshots, transaction application and rollback still require adapters to the live game scene and are not claimed as complete.
