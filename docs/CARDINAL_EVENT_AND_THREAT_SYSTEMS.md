# CARDINAL Event, Threat and Boss Intelligence

## World observation
CardinalWorldObserver is a read-only adapter for the existing NEXORA game node. It gathers available economy stock, buildings, population, military, defensive structures, research and rival-state data. Telemetry is explicitly marked partial where the game does not yet expose loss history or active event records. It must never infer that missing telemetry means a safe world.

## Event intelligence
CardinalEventIntelligence proposes structured event specifications with contextual titles, stages, objectives, counterplay and bounded consequences. It is proposal-only: a game-owned event runtime must validate and execute it. Event IDs are stable within a world tick interval to prevent repetition.

## Threat director
CardinalThreatDirector uses the shared conservative policy. It only proposes a major darkness arc when supplies, stability, military readiness and threat concurrency permit it. The arc contains warning, regional pressure and confrontation stages, a preparation window, retreat option and regional impact cap.

## Boss designer
CardinalBossDesigner produces data-only specifications for three initial archetypes. Stats scale conservatively with the policy threat level. Every specification includes abilities, a discoverable weakness, counterplay, phase count and reward tier. A future factory must map these specifications to real tested scenes, animations, hitboxes and combat logic.

## Limits
These modules do not yet spawn bosses, change terrain, create settlements or schedule live events. They must be connected through a typed game adapter that validates current world state at execution time. The event and boss specifications are not evidence of completed gameplay content until integration tests launch them in the actual game.
