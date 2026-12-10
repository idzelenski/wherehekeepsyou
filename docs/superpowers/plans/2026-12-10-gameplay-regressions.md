# Gameplay Regression Fixes Implementation Plan

> Follow the existing Godot 4.7.2 project conventions and keep changes additive and narrowly scoped.

**Goal:** Correct the seven reported first-room gameplay defects and add behavioral regressions that catch them.

**Architecture:** Keep the existing procedural prison-room and character controllers. Fit the imported door leaf to the measured wall aperture and put its rotation pivot on the actual hinge edge; keep the existing Area3D interaction architecture but make the lockpick target two-sided. Make dropped props spawn at the held-item anchor and recover only to surfaces beneath their current position. Keep the HUD crosshair always active and circular. Make Stalker collision explicit and test real wall contacts.

**Tech Stack:** Godot 4.7.2, GDScript, CharacterBody3D, RigidBody3D, GitHub Actions.

## Global Constraints
- Keep the supplied GLB assets and current scene architecture.
- Keep the prison room dim; do not enable noisy real-time flashlight shadows.
- Do not reintroduce expensive concave collision for the wall shell.
- Preserve the left-hand flashlight and right-hand ordinary item arrangement.
- Update summary.txt and CHANGELOG.md with the final patch.
- Do not claim a visual playthrough or device performance test without evidence.

## Review Focus
- Door leaf, blocker, hinge, opening direction and keyhole must use one measured coordinate frame.
- Lockpick selection must work from both faces and oblique approaches.
- A hidden player must see an active reticle immediately without pressing E.
- A Q-drop must begin at the hand and must never be recovered onto a surface above its current position.
- Stalker capsule must stop at wall colliders while keeping lightweight wall boxes.

### Task 1: Regression coverage
**Files:** tools/validate_scripts.gd
- Add behavior checks for measured door width and left hinge; spherical two-sided lockpick target; crosshair while hidden and round dot; right-hand drop origin; below-only drop recovery; Stalker wall collision; flashlight range and cone.
- Run the Godot validator before production changes to record expected failures where possible.

### Task 2: Door geometry and lockpick targeting
**Files:** scripts/game.gd, tools/validate_scripts.gd
- Measure the wall aperture from the imported wall mesh.
- Resize the leaf/collider to leave approximately 10 mm on either side.
- Move the hinge pivot to the visual hinge edge and place the keyhole on the opposite handle side.
- Use a spherical keyhole trigger centered through the leaf thickness and validate four approach directions.

### Task 3: First-person visibility and crosshair
**Files:** scripts/player_controller.gd, scripts/game.gd, tools/validate_scripts.gd
- Move the ordinary item anchor fully into the visible right-hand area.
- Increase flashlight coverage without enabling shadows.
- Use circular panel styles for the center dot and its outline; keep the target ring active while hidden.

### Task 4: Dropped-item physics and Stalker collision
**Files:** scripts/player_controller.gd, scripts/game.gd, scripts/stalker.gd, tools/validate_scripts.gd
- Spawn dropped objects at HeldItemAnchor's global transform rather than the camera.
- Never allow emergency recovery to choose a surface above the object's current position.
- Explicitly enable the Stalker's world collision and increase slide handling; verify movement against actual wall bodies.

### Task 5: Release and verification
**Files:** CHANGELOG.md, summary.txt, RELEASES/, .github/workflows/godot-validation.yml
- Increment the patch version.
- Run import, regression validation, menu startup and game startup in GitHub Actions.
- Build a complete ZIP with exactly one root project folder and verify that the artifact belongs to the final main commit.