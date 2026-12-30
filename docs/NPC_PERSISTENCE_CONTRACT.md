# NPC Persistence Contract

Status: proposed implementation contract; documentation only. This document does not imply that runtime save/load is implemented.

Related: [NPC Architecture](NPC_ARCHITECTURE.md), [NPC Master Blueprint](NEXORA_NPC_MASTER_BLUEPRINT.md).

## 1. Goal

Saving and loading an NPC must preserve the same individual, not create a replacement with a similar role. Persistence must be independent of transient Godot scene nodes and safe across supported game updates.

The first implementation should support a round trip for one resident, then a small village, before adding more memory or simulation data.

## 2. Persistence boundaries

Persist authoritative gameplay state:

- **Identity:** stable npc_id, archetype/profile key and profile schema version.
- **Affiliation:** settlement/faction/household identifiers, where those systems exist.
- **Role and skills:** current profession/responsibility and learned skill values.
- **Condition and needs:** health/condition plus hunger, energy, social need, curiosity, stress and morale where supported.
- **Personality:** persistent trait values, not temporary decision scores.
- **Schedule:** schedule key/version and durable deviations or current obligation.
- **World placement:** world/region identifier, position, orientation and a safe recovery location.
- **Relationships:** stable target NPC IDs and bounded relationship values, only for relationships supported by the current game.
- **Memory:** only explicitly supported, bounded, serializable memory records. Do not serialize arbitrary objects or scene references.
- **Inventory/resources:** stable item identifiers and quantities, once inventory is authoritative.

Recompute transient data after load: perception results, nearby actor lists, navigation paths, raycast hits, physics contacts, current candidate-action scores, animation blend values, temporary UI state and node instance IDs.

## 3. Suggested record shape

The following JSON-like example is a target schema, not a current runtime format:

    {
      "schema_version": 1,
      "npc_id": "settlement_01:resident_0007",
      "archetype_id": "village_family",
      "profile_version": 1,
      "world_id": "starter_village",
      "saved_at_world_tick": 18420,
      "identity": {
        "display_name": "Resident 7",
        "faction_id": "village_01",
        "household_id": "household_03"
      },
      "role": {
        "profession_id": "resident",
        "duty_id": "none"
      },
      "transform": {
        "position": [12.0, 0.0, -4.0],
        "yaw": 1.2,
        "fallback_spawn_id": "village_square"
      },
      "needs": {
        "hunger": 0.35,
        "energy": 0.8,
        "social": 0.55,
        "curiosity": 0.4,
        "stress": 0.1,
        "morale": 0.7
      },
      "personality": {},
      "skills": {},
      "schedule": {
        "template_id": "resident_default",
        "template_version": 1,
        "active_obligation_id": "none"
      },
      "relationships": [],
      "memories": [],
      "inventory": []
    }

Use stable IDs and explicit units/ranges in the actual schema. Empty objects/arrays are extension points, not evidence that those systems are implemented.

## 4. Validation rules

Reject or safely quarantine a record when:

- npc_id, archetype_id or world_id is missing or malformed;
- the same npc_id appears more than once in a save;
- required numeric values are NaN/infinite or outside documented bounds;
- arrays/strings exceed configured size limits;
- referenced profiles, factions, households or items cannot be resolved;
- the schema version is newer than the loader supports.

Optional unknown fields may be ignored only when the schema version explicitly permits forward-compatible reading. Never silently invent a new identity when an existing NPC record is invalid.

## 5. Load lifecycle

1. Read and validate the save envelope and schema version.
2. Resolve the NPC profile and apply a documented migration if needed.
3. Spawn the shared actor through the NPC factory using the stable ID and validated profile.
4. Restore persistent state through explicit setters or state services.
5. Resolve relationships in a second pass, after all NPC identities have been registered.
6. Rebuild perception and navigation from the loaded world; do not restore stale paths or physics contacts.
7. Validate the actor's position. If it is outside valid terrain or inside blocked geometry, move it to its recorded safe fallback and log the recovery.
8. Resume schedule/autonomy from the saved world tick, applying emergency and safety overrides before ordinary goals.

A load failure for one NPC should not corrupt the entire village save. Report the failed ID and reason, and apply a documented recovery policy.

## 6. Save integrity and interruption safety

- Write to a temporary file first, validate the written data, then replace the previous save using the safest atomic-rename strategy available on the target platform.
- Keep a last-known-good backup until the new save is confirmed.
- Include a format/version marker and integrity checksum where practical.
- Never store access tokens, passwords or unrelated personal data in game saves.
- Avoid network dependencies; local Android storage is the baseline.
- Bound save frequency and memory-history size to avoid frame spikes and unbounded file growth.

## 7. Memory and relationship limits

Memory must be intentionally bounded. Each memory record should have a stable type, world tick, participants by stable ID, compact factual payload and importance/decay metadata. Store only events needed by gameplay. Do not persist raw chat transcripts, arbitrary node paths or references to freed objects.

Relationship records should be keyed by the other NPC's stable ID, not array position or node instance ID. Missing relationship targets should be skipped with a diagnostic, not rebound to a different resident.

The first persistence milestone should save/load only the memory and relationship fields that already exist and have tests. Full durable social memory remains a separate feature milestone.

## 8. Migration policy

- Increment schema_version only when the serialized contract changes incompatibly.
- Keep migrations as pure transformations from version N to N+1 where possible.
- Test each migration with a small fixture from the previous version.
- Preserve npc_id across every migration.
- Unknown future versions must fail safely without overwriting the original save.
- Profile version changes and save schema changes are separate concerns.

## 9. Required tests

### Unit tests
- valid record round trip preserves stable identity and supported fields;
- missing required fields and invalid numeric values are rejected;
- duplicate NPC IDs are detected;
- unknown optional fields follow the documented compatibility rule;
- old schema fixtures migrate without changing identity;
- unsupported future schema is not overwritten.

### Integration tests
- spawn -> act -> save -> unload -> load -> resume preserves supported state;
- a village save restores all residents with unique IDs;
- relationships resolve correctly when target NPCs load later;
- missing optional profile assets do not prevent actor restoration;
- invalid saved position uses the safe fallback;
- one corrupt NPC record does not silently replace other residents.

### Android checks
- save/load works with Android app storage permissions and paths;
- interrupted writes leave a recoverable previous save;
- serialization cost and file size are measured on representative village populations;
- no desktop-only filesystem assumptions are introduced.

## 10. Implementation sequence

1. Inspect the actual current NPC fields and mark each as persistent, derived or unsupported.
2. Define a typed save-data resource/dictionary contract and validation function.
3. Add isolated serialization tests using fixtures; do not connect to the main game yet.
4. Implement one-NPC save/load round trip.
5. Add two-pass relationship restoration.
6. Add village-level save/load and Android storage validation.
7. Only then consider bounded episodic/social memory persistence.

Acceptance requires focused tests and the full relevant Godot/Rust/Android CI suite to pass. Do not weaken existing checks to make persistence pass.
