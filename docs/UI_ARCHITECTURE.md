# NEXORA EMPIRES — Hybrid Adaptive UI Architecture

Status: Stage 2 foundation. The adaptive Empire HUD and a basic shared-world player controller are implemented on this feature branch. Full combat, character progression, inventory, diplomacy and the broader screens remain planned and are not claimed as complete.

## Product direction

- Style: Hybrid — restrained, readable strategy layout with an imperial-fantasy visual language.
- Layout: Adaptive — responds to viewport size, aspect ratio, input device and active gameplay mode.
- Density: Adaptive — persistent essentials stay visible; secondary information is contextual or opened on demand.
- Game identity: a connected RPG + RTS + kingdom simulator. The player is both a person/knight in the world and the ruler of a growing civilization.
- Character camera/control choice: BOTH first-person and third-person are supported, with an in-game camera switch. Third-person is the default exploration/combat presentation; first-person is an equally supported immersive perspective. The camera choice is independent of the Knight/Empire gameplay mode.
- Mobile is the primary interaction target. Desktop keyboard/mouse remains supported.
- No merge to main, release, deployment or public build without explicit owner approval.

## Global interaction principles

1. Keep the 3D world visible; avoid full-screen overlays during active play unless the player explicitly opens a full-screen screen.
2. Every critical touch action has a large touch target (minimum 48 logical px; aim for 56 on primary actions).
3. Do not rely on hover, right-click or keyboard-only actions. Every desktop action has a touch equivalent.
4. Use contextual panels: select an entity first, then show only actions relevant to that entity and current mode.
5. Separate presentation from game state. UI reads authoritative values from game/services and emits commands; it must not own resources, health, inventory or unit state.
6. Mode changes must not reset the world, camera state, selection, orders or save data.
7. Show clear feedback for success, failure, disabled actions and insufficient resources.
8. Respect safe areas, aspect ratio, UI scale and text scaling. Panels must not cover the central interaction point.
9. Pause or queue gameplay input while a modal screen is open. UI taps must never also issue world movement or attacks.
10. Keep effects inexpensive for mid-range Android hardware; avoid expensive blur, large animated backgrounds and unnecessary per-frame UI rebuilding.

## Adaptive layout rules

### Wide landscape (large phone/tablet/desktop)
- Persistent top status strip.
- Optional left objectives/event rail.
- Optional right minimap/context rail.
- Bottom action dock.
- World remains the largest visual region.
- Desktop may show more labels and secondary values without changing action hierarchy.

### Phone landscape
- Compact top strip with abbreviated resource values and expandable details.
- Bottom dock limited to the four or five most-used actions.
- Minimap collapses to a small tappable preview.
- Left/right rails remain hidden until opened or an event requires attention.
- Context panel opens as a compact side sheet, not a full-screen takeover.

### Phone portrait
- World remains visible in a central viewport where practical.
- Resource strip becomes a compact summary.
- Primary actions use a bottom navigation/action tray.
- Secondary panels open as full-height sheets with a clear close/back action.
- Long management screens may use full-screen layouts; returning restores the previous world context.

### Density behavior
- Essential: health/status in Knight mode; key resources and population in Empire mode; active objective; mode identity.
- Contextual: selected-unit commands, building details, NPC dialogue actions, boss information and construction requirements.
- Expanded: full resource ledger, detailed stats, research tree, diplomacy, inventory and map filters.

## Mode model

The game has two control modes inside one persistent world session. The active mode selects which input/camera layer is active; it does not create a second world or replace the authoritative simulation.

### Knight mode — personal RPG

#### Camera and character-control perspectives (BOTH)
- Third-person and first-person are supported perspectives for the same player character, not separate characters or game modes.
- Provide a clearly reachable camera toggle in Knight mode and a matching setting in Controls/Camera settings.
- Switching perspective preserves player world position, orientation where feasible, health, stamina, equipment, inventory, active quest, target/interaction context and current movement/combat state. Do not reload the scene or reset the character.
- Third-person is the default recommended view for navigation, spatial awareness, mounted travel and broad combat readability.
- First-person provides immersive exploration and close interaction. It must use the same authoritative movement, combat, inventory and interaction systems rather than a separate simplified controller.
- Camera collision/obstruction handling, sensitivity, inversion, field of view and camera-relative movement need explicit settings. Avoid camera clipping through terrain/buildings and avoid abrupt camera jumps.
- Combat actions and interaction reach must be consistent across perspectives; perspective must not grant hidden range or damage advantages.
- Touch layout keeps movement/look zones and action buttons in the same ergonomic regions when switching camera. Desktop supports a configurable key/button and mouse input.
- The UI must show the active perspective unobtrusively and must not confuse camera switching with the Knight/Empire mode switch.

Persistent HUD:
- Player status: health, stamina and relevant temporary effects.
- Compact compass/objective marker.
- Context prompt for the nearest interactable object.
- Quick slots for equipped weapon/tool and usable items.
- Minimal quest/event notification.

Contextual controls:
- Move/look controls appropriate to the chosen perspective: third-person camera orbit or first-person look, with consistent character movement semantics.
- Primary attack, secondary action/block and interact.
- Dodge/jump only when those abilities exist in the controller.
- Mount/dismount only when mounted travel exists.
- Context actions for NPCs, doors, loot, workstations, settlements and encounter objects.

Full-screen/large panels:
- Character and equipment.
- Inventory and item details.
- Quest journal and dialogue history.
- World map, discovered places and travel markers.
- Skills/progression.

Important implementation gate: do not display active health, stamina, weapon or ability controls until a real player-character controller and authoritative player-state model exist. Do not label an RTS soldier as the player's knight.

### Empire mode — civilization/RTS

Persistent HUD:
- Gold, wood, stone and food; population and settlement/empire level when available.
- Active alerts/objective.
- Minimap/world map entry point.
- Bottom action dock: Build, Army, Economy, Research, Map.
- Save/load access under pause/system menu rather than competing with primary actions.

Contextual controls:
- Selected unit/group: move, stop, defend, gather, interact and formation actions only when implemented.
- Selected building: inspect, assign workers, upgrade, pause production and demolish only when implemented.
- Selected territory/settlement: claim, diplomacy, trade and defense actions only when implemented.
- Building placement: category, selected blueprint, cost, terrain suitability, rotate, confirm and cancel. Never charge resources before successful validation.

Full-screen/large panels:
- Building catalogue and building details.
- Army roster and unit details.
- Economy/production ledger.
- Research/technology tree.
- Diplomacy and independent settlements.
- Empire map with territories, biomes, routes and discovered boss regions.
- Save/load, settings and accessibility.

## Seamless hybrid world runtime contract

- One world scene owns terrain, buildings, units, the player character, boss encounters, economy timer and world state. Knight/Empire switching must never instantiate a second world or reload the main scene.
- Empire mode activates the strategic camera and RTS input. Knight mode activates the same player character and its selected first-/third-person camera. Switching modes only changes control routing and active camera.
- The player character remains in the shared scene while Empire mode is active; it is not despawned, respawned or teleported when switching.
- The economy timer and world entities continue to exist during Knight mode. Pausing the world is a separate explicit pause action, not an automatic side effect of changing perspective or control mode.
- Selected units, their orders, buildings, resources and the player's position are retained across mode changes. Camera perspective is independent of Empire/Knight mode.
- The camera toggle changes perspective for the same character without changing its transform, inventory/state or world membership.
- UI controls are routed only to the active control layer. The strategy click-to-select/move handler is ignored while Knight mode is active; the character controller ignores movement input while Empire mode is active.
- Current implementation is a foundation: one shared scene, one basic capsule-based player controller, WASD/arrow and on-screen directional movement, mouse/touch-drag look, and first-/third-person camera switching. Character animation, combat, health/stamina, interaction, mounted movement and touch-look ergonomics remain future work.

## Shared screens and services

- Main menu / world selection / continue.
- Pause and settings.
- Shared world map and journal.
- Notifications and event history.
- Help/controls reference.
- Save/load and confirmation dialogs.
- Shared item/inventory data where the RPG and empire systems overlap.

UI modules should be small and independently testable:
- UI root / layout coordinator: viewport, safe-area and mode layout.
- Theme tokens: imperial palette, spacing, typography, borders and icon sizing.
- HUD presenter: maps authoritative game state into labels/bars.
- Context presenter: maps current selection/interactable into available actions.
- Navigation controller: opens/closes screens and preserves previous context.
- Input router: prevents UI events from leaking into world input.
- Accessibility settings: UI scale, text scale, contrast and control hints.

Suggested future scene/script boundaries (names are proposals, not existing files):
- scenes/ui/game_ui.tscn
- scripts/ui/game_ui.gd
- scripts/ui/hud/empire_hud.gd
- scripts/ui/hud/knight_hud.gd
- scripts/ui/panels/context_panel.gd
- scripts/ui/panels/build_menu.gd
- scripts/ui/panels/army_panel.gd
- scripts/ui/panels/character_panel.gd
- scripts/ui/navigation/ui_navigation.gd
- scripts/ui/theme/ui_theme.gd

## Visual system

- Base surfaces: deep charcoal / midnight slate with restrained parchment surfaces for readable data-heavy panels.
- Accent: muted imperial gold for primary actions and selection; biome/rarity colors are reserved for semantic meaning.
- Text: high-contrast warm white on dark surfaces; dark ink on parchment surfaces.
- Borders: thin, low-contrast metallic lines; avoid excessive ornament and glowing outlines.
- Buttons: clear icon + short label for primary actions; icons alone only when universally recognizable and accompanied by accessible tooltips/labels.
- Feedback: distinct selected, pressed, disabled, warning and success states.
- Avoid decorative UI that competes with the world or reduces touch target size.

## Implementation stages and acceptance gates

### Stage 1 — Architecture baseline (this branch's first commit)
- Document both modes, shared screens, adaptive rules, input contract and implementation gates.
- Confirm the spec distinguishes planned features from existing prototype functionality.
- Validation: repository tree and documentation review; Godot CI should remain green.

### Stage 2 — UI foundation and adaptive Empire HUD
- Introduce a dedicated UI root, theme tokens and responsive containers.
- Replace hard-coded absolute-position prototype controls with anchored/container-based UI.
- Keep currently working actions: build random (temporary prototype action), save, load, boss-region spawn, selection/movement hints.
- Keep HUD resource values synchronized with existing game state.
- Add tests for mode-independent HUD state, resource refresh and UI/world input isolation.
- Acceptance: import, targeted tests and headless main-scene launch pass; no existing gameplay action regresses.

### Stage 3 — Knight-mode HUD shell
- Build the Knight HUD only after a real player-character controller and player-state model are introduced.
- Wire health/stamina/equipment/interactions to real data; do not use placeholder fake values.
- Implement both first-person and third-person perspectives for the same character, plus a camera toggle and settings. This is separate from the Knight/Empire mode switch.
- Acceptance: real movement/interact/combat state drives the HUD; touch and desktop input do not conflict.

### Stage 5 — Shared contextual panels
- Building details/catalogue, army panel, character/inventory, quest journal and world map.
- Each panel is connected to a real service/data model before being marked functional.
- Acceptance: open/close, back navigation, state preservation, input isolation and relevant service tests pass.

### Stage 6 — Accessibility and device QA
- Test portrait/landscape, narrow/wide viewports, UI scaling and text scaling.
- Test touch target sizes, keyboard/mouse equivalents, safe areas and modal input blocking.
- Profile on a real Android device before claiming mobile performance.
- Acceptance: no clipped primary controls; no hover-only critical action; no false claims of device validation.

## Test matrix

| Area | Required checks |
|---|---|
| Layout | narrow phone, wide phone, tablet/desktop; portrait and landscape |
| Scaling | UI scale and text scale preserve readable labels and tappable controls |
| Input isolation | UI click does not select/move/attack in the 3D world |
| Mode switching | switching Knight/Empire mode preserves world, selection, camera and authoritative game state |
| Camera switching | first-/third-person toggle preserves player state, equipment, active task and interaction/combat continuity |
| State binding | resource/status labels update after build, income, save and load |
| Context actions | only implemented and currently valid actions are enabled |
| Navigation | open, close, back, nested panel and return-to-world behavior |
| Performance | no unnecessary per-frame tree rebuild; real-device profiling before release |

## Current prototype limitations relevant to UI

- The current scene is a strategy prototype with a top-down camera and simple units.
- The existing HUD is a small resource label plus prototype buttons.
- The existing units are not a player-controlled knight.
- No player-character controller, character health/stamina, inventory, dialogue system or knight combat loop is currently present. Neither first-person nor third-person playable character control is implemented yet.
- Therefore Stage 2 can deliver a functional adaptive Empire HUD; Knight HUD and both camera perspectives remain design contracts until the player-character systems exist.
