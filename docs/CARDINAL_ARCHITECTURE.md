# CARDINAL

CARDINAL is the world administrator of NEXORA. It reads the world, chooses a
story that fits it, builds that story in the running game, watches how it goes
and remembers. It shapes circumstances only: NPCs keep their own minds and
states their own governments.

## Parts (`scripts/cardinal/`)

| File | Job |
|---|---|
| `cardinal.gd` | runtime: plan, act, observe, learn; stories, saving, report |
| `cardinal_observer.gd` | read-only telemetry |
| `cardinal_policy.gd` | fairness: village tier, raid size, boss numbers |
| `cardinal_gate.gd` | allow-listed operations with hard limits |
| `cardinal_world.gd` | carries operations out, journals them, undoes them |
| `cardinal_library.gd` | story, boss and name material |
| `cardinal_memory.gd` | outcomes, story weights, difficulty |
| `cardinal_site.gd` | ruins, shrines, camps, dungeons, hamlets, fortresses, cities |
| `cardinal_boss.gd` | the great enemy in combat |

## Fairness

- A village with no defenders, little food or heavy losses gets only help and discovery.
- Raids and camps never exceed the defenders.
- A boss needs six soldiers, supplies and no other attack. Its health follows the
  army's damage, its blows are capped, slams are announced, and it leaves after
  four minutes. A defeat costs a seventh of gold and food.
- The weakness can be discovered at a shrine before the fight.

## Learning

Bookkeeping, not a neural network. Each story's outcome changes how often it is
chosen. Fight outcomes move difficulty between 75% and 125%.

## Outside models

`suggest()` accepts only `{"arc": ..., "reason": ...}` for a story that already
fits the world. No network code and no model is included.

## Not done

Site buildings have no interiors and founded settlements have no residents or
economy of their own. Flagstone paths are visual. Bosses are built from blocks,
with no animation. Stories and boss parts come from a fixed library, combined by
seed, so CARDINAL does not invent new mechanics. Balance and speed have not been
tried on a phone.
