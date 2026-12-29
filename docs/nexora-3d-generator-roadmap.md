# NEXORA 3D Generator — incremental improvement roadmap

## Product decision
Do not attempt to train a foundation 3D model from scratch as the first milestone. Build a NEXORA asset-generation system around reusable procedural generators, modular kits, rig/animation templates, material libraries, and optional image-to-3D or multi-view reconstruction backends where suitable.

The generator is ours as an orchestrated pipeline: its asset schemas, recipes, parameters, validators, reference sets, feedback history, upgrade rules, and export/import tooling. It does not require us to own or train a giant neural network initially.

## What "training the generator and the assistant" means
- The assistant's model weights are not being fine-tuned by this repository or chat.
- We can persist project-specific knowledge in versioned files: accepted references, rejected results, visual criteria, prompts/recipes, parameters, rig contracts, and regression cases.
- Each user review becomes structured feedback. We update generator rules and test whether the next batch improves.
- Only reviewed and accepted outputs become positive reference examples. Bad prototypes remain regression cases so we can avoid repeating mistakes.

## The improvement cycle
1. Generate a small, repeatable baseline set.
2. Inspect the actual GLB in a viewer and later in Godot; record what is wrong.
3. Store scores (1–5) for silhouette, proportions, geometry, materials, deformation/topology, and engine readiness.
4. Change one meaningful generator component at a time.
5. Regenerate the same regression set with fixed seeds/settings.
6. Compare old and new outputs, including file integrity and visual review.
7. Promote the new generator version only if it improves without breaking existing assets.
8. Keep previous generator versions and assets available for rollback.

## Development order
### Stage A — stable foundation
- Stable asset IDs, manifest-based replacement, shared scale/origin/material rules.
- Quality tiers: blockout, standard, high, hero.
- Feedback registry and regression-set definition.

### Stage B — improve the existing generators
- Characters: shared base mesh, cleaner proportions and silhouette, modular clothing/armor/weapons, rig weights, unique animation clips.
- Vegetation: real branching structure, trunk taper, branch hierarchy, canopy clusters and leaf cards/meshes; avoid primitive-only tree outputs.
- Buildings: modular walls, openings, roofs, trims, material sets and interiors.
- Props: reusable scale classes, pivots, geometry profiles and material variants.

### Stage C — smart generation backends
- Compare available open-source and hosted image-to-3D/multi-view tools for each asset family.
- Use them as optional backends, not as the only generator. Retopology, cleanup, rigging, materials, LOD and engine validation remain part of our pipeline.
- Do not promise high-quality output until tests on our own reference set support it.

### Stage D — production integration
- Godot import tests, gameplay collision independent from visual mesh, LODs, texture budgets, mobile performance, asset versioning and rollback.

## Time estimate
These are planning ranges, not guarantees; actual speed depends on available compute, model/tool access, and how many assets are reviewed:
- 1–3 days: establish the feedback/registry loop and verify it.
- 1–3 weeks: noticeably improve one narrow family, such as humanoid blockout units or modular props.
- 4–8 weeks: develop repeatable pipelines for several core families with regular iteration.
- 2–4+ months: a useful multi-family generator with stable import, upgrade and regression workflows.
- 6–12+ months: potentially production-grade breadth and consistency, if we have sustained time, compute and reference review.

A truly original general-purpose neural 3D foundation model trained from scratch is a separate, much larger research effort and is not included in these estimates.

## Current scope and honest status
The existing character GLBs and simple environmental assets are blockouts/prototypes. The registry and roadmap define the improvement method; they do not magically improve the geometry by themselves. Visual review and Godot import validation remain outstanding.
