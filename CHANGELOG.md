# CHANGELOG

## 0.1.3 — Interaction prompts and sound-based enemy investigation
- Replaced the plus-shaped reticle with a small centered dot; it changes to mint when an interactable is targeted and disappears while hiding.
- Added a compact contextual prompt panel for items, locked/open doors, the fuse box, hiding spots and the powered exit.
- Centralized target detection so the prompt and the E interaction use the same camera ray.
- Added player movement-noise events: sprinting is loud, walking is audible nearby, and crouch-walking is quieter.
- Connected noise events to the Stalker; when it hears a noise outside a chase, it investigates the last known noise position.
- Added automated Godot 4.7.2 validation and game-scene startup checks for the new interactions and AI behavior.

## 0.1.2 — Fix Godot 4.7 parser error
- Fixed inferred local types in the Stalker visibility check: `to` and `direction` are explicitly `Vector3`; `distance` is explicitly `float`.
- Added a regression note for the Godot 4.7 error reported on Windows.
## 0.1.1 — Godot validation
- Added a Godot 4.7.2 headless check that loads all six GDScript files.
- Added startup smoke tests for the main menu and the gameplay scene.
- Confirmed all scripts parse and both scenes start successfully in the automated Godot 4.7.2 run.
- Added a CI-generated complete project ZIP so the distributable archive is built from the same commit as GitHub.

## 0.1.0 — Initial vertical slice
- Created the Godot 4.7 project and Russian setup guide.
- Added the main menu, difficulty selection, challenge modifiers and basic graphics settings.
- Added a procedural first-person level with a key/fuse/exit puzzle chain.
- Added player movement, sprint, crouch, flashlight, inventory and hiding interaction.
- Added the first Sitter/Caretaker enemy prototype with patrol, sight detection, nearby sprint detection and chase.
- Added pause, restart, return-to-menu and first escape/failure screens.
- Added stamina use/recovery, actual crouch camera/collider adjustment, and effects for several challenge modifiers.
- Added graphics-quality-dependent light budgets for lower-end GPUs.
- Added project summary and documented what is still not implemented.
