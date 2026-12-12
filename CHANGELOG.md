## 0.1.1.17 — Keyhole target, sealed door edges and unarmed Stalker
- Corrected the dedicated lockpick target: it is now positioned lower on the latch side of the door (90% of visible leaf width, 0.96 m above its base), separately from the handle target. The keyhole-only raycast layer remains higher priority than the broad E interaction.
- Increased the visible door leaf to 1.80 m × 2.64 m while leaving the physical blocker and doorway aperture unchanged. The visual mesh now overlaps each jamb by 30 mm and extends 21 mm beyond both the floor line and lintel to conceal remaining daylight gaps.
- Removed the machete attachment and all runtime loading/placement logic from the Stalker. His original character mesh, skeleton and animations remain unchanged; he currently carries no weapon. A future electroshock device can be added separately.
- Updated regressions for the lower keyhole target, the larger visual overlap, and the Stalker's empty hands.
- Godot 4.7.2 validation and packaging are pending; manual in-game and target-hardware testing are not claimed.

## 0.1.1.16 — 50k models, compact flashlight and precise keyhole
- Replaced the ~2M-triangle flashlight and prison-door GLBs with the new Dropbox versions: 47,140 and 49,872 triangles respectively (verified from GLB index accessors). Both contain one mesh primitive, one material and three embedded images.
- Reduced the held flashlight from 0.17 to 0.10 scale, moved it lower/left, and moved the existing 9 m / 40° spotlight to the model's lens.
- Enlarged only the visible door leaf to 1.752 m × 2.608 m, overlapping the 1.74 m aperture by 6 mm at each side and 8 mm at the lintel. Physical collision stays 1.738 m × 2.598 m.
- Moved the door 1.5 cm toward the room (+Z).
- Repositioned the keyhole target to the right/lower handle-side location on the room-facing door surface and tightened its interaction sphere from 22 cm to 7 cm radius.
- Updated regression validation for model geometry, flashlight/beam placement, door fit/collision and direct keyhole aim.
- Godot 4.7.2 CI run #514 passed resource import, regression validation, main-menu startup, gameplay-scene startup and complete-project packaging. Manual gameplay/device checks remain pending.

## 0.1.1.15 — New prison door and flashlight, wardrobe drop and inspection
- Replaced the old first-room door with the user's `player_prison_door_v3.glb`; the 1.738 m × 2.598 m leaf is fitted inside the 1.74 m × 2.60 m doorway with only 1 mm nominal side and 2 mm top clearance.
- Replaced the first-person flashlight model with `new_flashlight.glb`; retained the existing 9 m / 40° light beam and disabled viewmodel mesh shadows.
- Added a solid interior floor collision to the wardrobe so dropped items land inside the cabinet and remain retrievable.
- The Stalker now navigates to a stand-off point at the wardrobe front, opens the real door, faces the cabinet and pauses for 1.05 seconds to inspect hidden-item noise before capture.
- Added regression tests for new model resources, full door fit, wardrobe base collision, an item dropped/settled inside the wardrobe, and Stalker sound detection.
- Both new models contain ~2 million triangles and three embedded maps; target-device performance is not yet verified.

## 0.1.1.13 — Stalker wall recovery, compact flashlight and first-person viewmodels
- Increased the Stalker's physical/navigation capsule to 42 cm and added safe contact-normal recovery for stationary wall snags. Chase/search recovery starts after 1.15 seconds without progress; patrol recovery starts after 1.8 seconds.
- Widened the cell doorway aperture to 1.74 m and the flat door leaf to 1.728 m, preserving 6 mm side clearances. Removed the three protruding square hinge plates and their screws while retaining the left-side pivot and lockpick interaction.
- Reduced the flashlight cone to 9 m / 40 degrees and softened its close fill; reduced the first-person model to 0.17 scale and moved it down-left, partly outside the screen. The visual lens and spotlight use the same slight inward angle.
- Moved held items to the lower-right at a 25-degree diagonal and changed the lockpick local angle for a consistent Granny-style silhouette.
- Hides the dot, outline and target ring on pause/end overlays and restores them on resume. Added automated regressions for all requested changes. Godot 4.7.2 CI run #48627689652 passed import, regressions, menu/game startup and packaging; manual visual/device testing remains pending.

## 0.1.1.12 — First-room door model replacement
- Imported the user's `first_room_door.glb` source from Dropbox. The inspected leaf is flat, with no folded side lips; the visible thickness projection belongs to the localized handle/lock on the right.
- The model contains 2,000,000 triangles and embeds 4K base-colour, normal and metallic-roughness textures. The Godot material override retains the embedded base-colour and normal maps while forcing matte, non-metallic, double-sided shading to avoid a black door in GL Compatibility.
- Updated the first-room door model path. Preserved the existing measured opening, leaf dimensions, left-side hinge pivot, lockpick/keyhole interaction, E interaction, blocker collision and wall-side hinge mounts.
- Added embedded-texture regression checks. CI run #48605610613 PASSED on commit 4f45b001de8e4fe0d1dce65e1c79a3621a7a6a6f: import, full regression suite, main-menu startup, gameplay-scene startup and complete project packaging. The Stalker capsule test now tolerates float32 rounding (2.0999999 m reads for a configured 2.1 m capsule); gameplay settings were not changed. Artifact #16433887608, 278,094,490 bytes; SHA-256 08ec9d6d9c6572a49d835ce51cc10fb9e7a1b39b65139bd4129bb09c4f07d1ac. No manual visual playthrough or target-device performance test is claimed.
- Version 0.1.1.12 = development / chapter 1 / room 1 / patch 12.

## 0.1.1.11 — Stalker wall clearance, flashlight, item hover and interaction pacing
- Increased the Stalker's physical collision capsule radius from 32 cm to 37 cm, matched the navigation/detour capsules to the physical 2.1 m body, and raised CharacterBody safe margin to 25 mm. Updated the wall regression to validate the actual capsule and world collision.
- Re-aimed the flashlight spotlight exactly along the camera's forward axis; it no longer points off to the side. Increased reach to 20 m, cone angle to 65 degrees, energy to 4.2 and softened edge attenuation to 0.55.
- Added a no-shadow close-range OmniLight fill tied to the flashlight toggle. It supplies extra nearby illumination, with a little more while inside the wardrobe, so close walls and the small wardrobe interior do not fall into near-blackness.
- Added a green translucent emissive overlay to 3D meshes belonging to an item while the reticle is aimed at it. The highlight is removed when the aim moves away.
- Open drawers now allow the item target to be queried from any approach angle. The drawer's large interaction box no longer wins merely because the camera is not angled sharply down; E picks up the lockpick when the ray reaches the item sphere, otherwise the drawer remains selectable.
- Removed the per-action one-second cooldown. The player tracks consecutive toggles on the same door/drawer/wardrobe: the first two are immediate; after the third, that exact mechanism gets a one-second cooldown. Changing to another mechanism or waiting five seconds resets the consecutive streak. Locked-door rattles do not count as successful toggles; wardrobe exit remains available.
- Added automated regressions for the Stalker capsule, spotlight/camera alignment and nearby fill, shallow-angle lockpick selection, hover material overlay, and the three-toggle cooldown.
- The replacement prison-door model from Dropbox is not included in this patch because the runtime could retrieve its metadata but not the ZIP bytes. It will be integrated after its model contents are accessible. No manual visual playthrough or device-specific performance test is claimed.
- Version 0.1.1.11 = development / chapter 1 / room 1 / patch 11.


## 0.1.1.10 — Door hinge, lockpick targeting, flashlight and item-drop corrections
- Dropped-item stabilization now confirms a real upward-facing surface immediately below the item before freezing; stale contact counts cannot freeze an item in mid-air.
- When replacing a held item, the previous item is released 0.32 m behind the hand to prevent two rigid bodies spawning in the same point; ordinary Q-drops still originate from the visible right hand.
- Corrected the HUD script typo so the round crosshair Panel parses and remains on the always-processing CanvasLayer.
- Moved the prison-door rotation pivot onto the visible left hinge edge; mirrored its swing angle to +92 degrees so the leaf opens around the actual hinge side. The fitted leaf remains centred in the measured opening.
- Put the keyhole sphere on dedicated collision layer 4. The player ray now checks this layer first while holding a lockpick, preventing the broad door interaction cylinder from masking the keyhole; the regression checks ten front/back/side/diagonal approaches.
- Reacquire the wardrobe interaction from the player's physical position if its stored reference is lost while hidden. The reticle and E exit target are validated before any E press.
- Increased flashlight reach to 18.5 m, widened its beam to 55 degrees and aligned the visible flashlight model with its inward-aimed spotlight so it reaches the right-hand item.
- Ordinary Q-drops now originate at the visible right-hand anchor and have zero initial velocity, falling under gravity. Emergency recovery raycasts only below the current item bottom and cannot lift an item onto an overhead surface.
- Stalker uses world collision layer/mask 1, 10 mm safe margin and eight slide iterations; an automated movement regression checks it stops at the north wall.
- GitHub Actions Godot 4.7.2 validation and complete ZIP packaging are running. No manual visual playthrough or device-specific performance test is claimed.
- Version 0.1.1.10 = development / chapter 1 / room 1 / patch 10.


- Removed the duplicate `_recover_dropped_item_to_surface()` declaration that caused Godot parse error at line 1617; kept the current-position raycast recovery implementation. All function names in `scripts/game.gd` were checked for duplicates.

## 0.1.1.9 — Door fit, wall contact and natural item drops
- Fitted the supplied prison-door GLB to the measured 1.628241 m opening: 1.608241 m leaf width, 10 mm side clearance, 2.58 m height, and matching visual/physical/interaction dimensions.
- Updated the lintel and hinge mount transforms from the same door dimensions. The door-fit regression now rejects the previous 9.6 cm gaps and checks each side's measured clearance.
- Increased the simple wall-box depth, overlapped the corner colliders, set a 10 mm CharacterBody safe margin and reduced the maximum slide iterations to six. Added a headless movement regression against the north wall; no imported 43k-vertex trimesh was reintroduced.
- Moved ordinary held items farther right from the left-hand flashlight. Increased the flashlight spotlight range from 13.5 m to 15 m without enabling its noisy shadow map.
- Removed the forward/upward drop impulse. Items now spawn at the hand position and fall vertically; settling freezes the real contact position, and emergency recovery raycasts below the item's current X/Z instead of snapping to an old predicted point.
- Added a headless regression that drops a lockpick onto a temporary solid platform and verifies its actual landing position.
- Automated Godot 4.7.2 validation and the complete project artifact are pending. Manual visual playthrough and target-device performance testing are not claimed.
- Version 0.1.1.9 = development / chapter 1 / room 1 / patch 9.


# CHANGELOG

## 0.1.1.8 — Wall contact, supplied prison-door albedo and item-floor physics
- Ordinary held items are positioned clearly on the right; the flashlight and beam remain on the left.
- The real imported prison-door GLB now binds its supplied rusty base-colour JPEG directly, rather than relying solely on the material reference returned by the GLB importer. The model remains the visible door.
- The permanent centre dot remains on its always-processing top CanvasLayer regardless of aim target.
- Player wall movement now allows eight slide iterations while retaining the approved 5 mm safe margin. The Stalker no longer pushes the player into wall corners; capture remains distance/attack driven.
- Dropped-item BoxShape margins are reduced to 5 mm for the thin lockpick/card shapes. The floor watchdog recovers on the first frame a body passes below its known landing surface or leaves room bounds. Settling/recovery freezes first, then clears velocities and sleeps the body.
- Added regression assertions for the explicit door texture, right-hand anchor, player/Stalker collision exception, crosshair persistence and safe dropped-item settling.
- GitHub Actions run #48518832211 PASSED on source commit 0c94f289cf67ef51e63dfec456231ffd1d2ac67b: Godot 4.7.2 resource import, regression validation, main-menu startup, gameplay-scene startup, packaging and artifact upload. Artifact 16390748346; 262,037,731 bytes; SHA-256 2b85e022b8e37bf5e5e92163541f255e1f8a83fddb9fd4d53009c98ca742193b. The downloaded ZIP passed integrity verification. No manual visual playthrough or device-specific performance test is claimed.

# CHANGELOG

## 0.1.1.7 — Rigid-body spawn synchronization
- Fixed the initialization order for thrown items: each RigidBody3D now enters the physics world only after its correct spawn transform and collision children are configured.
- The settling coroutine waits for the first physics frame before reading contact state, preventing stale contacts at world origin from freezing new drops at (0, 0, 0).
- Emergency recovery still uses the safe landing point calculated before the throw.
- GitHub Actions validation pending; no manual gameplay testing is claimed.


## 0.1.1.6 — Deterministic dropped-item recovery
- Fixed the regression where an item could fall through the floor and then be snapped to world origin. The recovery path now uses the safe landing position calculated before the throw and freezes the rigid body there.
- Retained right-hand ordinary item placement, left-hand flashlight, the supplied textured prison-door model, permanent crosshair, and low-cost wall collision from 0.1.1.5.
- GitHub Actions validation pending; no manual gameplay test is claimed.


## 0.1.1.5 — Hand positions, prison door, permanent crosshair and physics stability
- Returned all ordinary held props to the right-hand position; the flashlight and its beam stay on the left.
- Applied the GLB-embedded rust albedo directly to all surfaces of `player_prison_door.glb`, with matte double-sided shading. A textured safety leaf is used only if the real GLB cannot be loaded.
- Moved the centre dot to an always-processing CanvasLayer at the top of the UI stack; it stays visible when no interactable is targeted.
- Reduced normal player capsule radius to 0.32 m, capped slide iterations at four, and fixed wardrobe-exit code that restored the old wider radius. Throttled prompt ray checks and reduced Stalker detour sampling.
- Matched dropped-item collision footprints to the visible key, card and file models. Added a precomputed landing-point watchdog and excluded the dropped rigid body from its own recovery raycast.
- Strengthened automated checks for all five reported issues. Headless CI pending; manual gameplay/visual testing is not claimed.
- Runtime drop recovery now uses a dedicated `dropped_item_physics` group to identify the exact new rigid body; safe landing raycasts only use the clamped room-space candidate, preventing an out-of-bounds target from becoming the landing position.


## 0.1.1.4 — First-person hands, prison door, wall collision and dropped items
- Moved ordinary held items to the right hand side while keeping the flashlight alone on the left.
- Corrected the imported prison door's negative-X mirrored transform and applied the matte, double-sided rust material correction so the real supplied model remains visible.
- Promoted the permanent centre dot and target ring to a dedicated always-processing CanvasLayer.
- Replaced the detailed imported wall triangle-mesh collider with six simple static box colliders aligned to the room perimeter and door opening to reduce wall-edge snagging and collision cost.
- Kept the player safe margin small; replaced the detailed triangle-mesh collision that caused wall-edge catches.
- Thickened small dropped-item collision shapes, constrained body start/landing points to the room, and added immediate below-floor recovery before freezing.
- Added automated regressions for right-hand placement, positive door scale/material, crosshair canvas layer, box wall colliders and item drops beyond room bounds.
- Godot 4.7.2 validation and package run pending. Headless validation is not a manual visual playthrough.

## 0.1.1.3 — Flashlight, Stalker navigation and ceiling
- Shifted the first-person flashlight to the left and moved the beam origin with it.
- Reduced Stalker path-grid work by 57% (672 → 288 sampled cells), yielded between grid batches and throttled wall-contact route refreshes.
- Restored triplanar plaster mapping on the ceiling.
- Dropbox source archive `player_prison_door.zip` located; binary/materials could not be inspected through the available Dropbox file-content interface, so black-door cause remains pending.
- Added a note for future install-time asset caching; no new cache implementation yet.

# CHANGELOG

## 0.1.1.3 — Flashlight, supplied prison door, performance
- Moved flashlight model to the left hand and rotated the visual to face forward; kept spotlight aligned with the view.
- Switched prison door to the existing imported `player_prison_door.glb` asset.
- Added plaster texture to the ceiling.
- Reduced Stalker navigation grid to 672 samples, lowered route refresh frequency and softened collision movement to reduce CPU spikes and wall jitter.
- Persistent local resource/save caching is planned, not implemented in this patch.

# CHANGELOG

## 0.1.1.2 — Async loading validation fix
- Added an explicit loading-complete state and made the gameplay regression test wait for the asynchronous scene build before checking the prison room.
- Increased the headless game-scene smoke-test frame budget so it does not exit during the loading phase.

# CHANGELOG

## 0.1.1.2 — Loading screen and asynchronous resource preparation
### Added
- Gameplay loading screen with live percentage and current stage text.
- Background resource requests for room models, antagonist, flashlight and textures.
- Frame yields between major gameplay-scene construction stages so the loading screen can continue rendering.
### Performance target
- Full release goal: a complete run should load in no more than 5 seconds. Actual timing and crash-free gameplay still require testing on the target PC.

## 0.1.48 — CI verification
- GitHub Actions run #385 (`48399279117`) passed import, all regression tests, main-menu and gameplay startup, package and artifact upload.
- Archive: `Where-He-Keeps-You-Godot-0.1.47.zip`, SHA-256 `b2903e2cae5e95bdd900692151165ff5d4b7412cbe1df746241da3eb060bb2fc`.
- Headless CI only; manual visual playthrough remains pending.

## [0.1.48] — 2026-12-09

### Исправлено
- Настройки: гарантирована видимая панель со списком сложности и прокруткой.
- Дверь: усилена читаемость сохранённой ржавой текстуры при низком освещении.
- Игрок: уменьшен safe margin для плавного контакта со стенами.
- Спектатор: Смотритель переходит в idle; E подбирает предметы.
- Шкаф: предметы падают внутрь укрытия; шум от падения заставляет Смотрителя открыть дверцу.

### Проверки
- Добавлены headless-регрессии соответствующих сценариев.
- Godot 4.7.2 CI; ручной визуальный playtest не заявляется.

# 0.1.47 — Supplied starter-room walls integrated (2026-12-09)
- Integrated `starter_room_walls.glb` as the active four-wall shell. Preserved the supplied model material and texture; removed the overlapping generated plaster panels and separate window-wall visual.
- Fitted the wall shell to the existing 10.0 × 3.25 × 9.0 m room. Aligned the off-centre doorway (world X -1.475964 m, width 1.628241 m) with the prison door.
- Shifted the door leaf and hinge plates 5 cm to centre the leaf in the opening. Reworked the north-wall collision split and aligned the jamb/lintel colliders to the model aperture.
- Added regression checks for wall model presence, texture, room bounds, door clearance and collision alignment.
- Godot 4.7.2 CI run #378 (48377551146) passed import, all regressions, main-menu startup, game-scene startup, packaging and artifact upload.
- Artifact ID 16320643367; 261,914,036 bytes; SHA-256 `dac218482f407f68c9ddfaa1fb4e8ed21d50aff902ae15dd7b5db606b5141f82`. Downloaded ZIP matched the digest and passed integrity validation.
- Headless verification only; no manual visual playthrough or PC performance test is claimed.

---

# 0.1.46 — Verified release (2026-12-09)
- Corrected dropped-item settle ordering and verified the body remains motionless after freezing (0.0 m drift over 12 physics frames).
- Fixed wardrobe interaction from inside an open cabinet. The player now resolves the real door interaction from the active wardrobe group and physical cabinet bounds, rather than relying on a temporary reference that can be cleared during movement.
- Integrated the user-supplied prison-door GLB and first-person flashlight GLB. The supplied room-walls GLB remains imported but unattached because its doorway aperture is offset from the current entrance.
- GitHub Actions run #372 (48370407629) passed resource import, GDScript/layout/collision validation, main-menu startup, game-scene startup, packaging and artifact upload.
- Final package-label run #373 (48371984668) also passed every step. Artifact ID: 16316683674 (261,913,510 bytes), SHA-256 `316b271c708d5d4745a835cbe99a2acd63efef85ba9825b348316d5aaad5bbee`. The downloaded ZIP matched the digest and passed its integrity test.
- The earlier #372 artifact ID 16316842109 was superseded by the correctly labelled #373 artifact.
- Headless scene startup is verified; a visual playthrough and PC performance test are not claimed.

---

---

# Changelog

# Model integration update — 2026-12-09

## 0.1.45 — Imported door and flashlight integration
- Connected the imported prison-door GLB to the existing door pivot. Its measured bounds match the previous asset, so the current transform, interaction areas and collision dimensions remain unchanged.
- Added the imported flashlight mesh to the first-person camera as FlashlightVisual. The original 3D spotlight remains the beam source with energy 3.2, range 13.5, angle 42 degrees and shadows disabled.
- Added regression assertions for all three imported GLBs and the camera-attached flashlight visual.
- Kept the combined four-wall GLB in the asset library but did not overlay it on the live room: its door aperture does not align with the existing entrance. Integration requires a matching opening/room layout rather than hiding or distorting the mismatch.
- Removed an unconditional validator exit after the machete mesh-shadow check.
- Isolated the drawer close-animation regression from the gameplay cooldown without changing gameplay behavior.
- Godot validation run 48364373571 is testing commit b17c93720fdde0e4c83b9c01f6dc8b88fec50b60; final CI status must be checked before declaring this release verified.


## 0.1.44 — Dropbox model asset transfer
- Imported and committed three user-supplied GLB model assets to `assets/imported_models/`: starter room walls (14,835,336 bytes), player prison door (14,528,732 bytes) and flashlight (10,836,880 bytes).
- Verified each archive extracted exactly one GLB and the import workflow committed all three files. The temporary import workflow removed itself after success.
- Asset transfer is complete; active-scene integration is not yet complete and must follow inspection of each GLB's imported hierarchy, transforms, bounds and material setup.


## 0.1.44 — Stalker Attack animation library fix
- Corrected the runtime Attack clip cleanup to edit the owning AnimationLibrary, using its `remove_animation` and `add_animation` methods instead of nonexistent AnimationPlayer methods.
- The imported clip is duplicated and only Head/Chest tracks are removed; the rest of the attack animation remains intact.
- Restored the complete Stalker script from the previous valid commit, then committed the targeted fix.
- Godot validation run #351 is testing commit `674b0af6e6162cb09ec2b25285f462d8322e0cd0`; verification remains pending until CI completes.


## 0.1.43 — Door readability, wardrobe exit and dropped-item stability
- Narrowed the drawer interaction height to 12 cm while keeping the target centred on the drawer face; side aiming remains available and the open tray contents are no longer covered.
- Preserved the supplied prison door's original rust albedo texture while removing its fully metallic/normal-map response, which made it render almost black in the dim GL Compatibility scene.
- Widened the three wall-side hinge mounting plates so each reaches both the outside jamb and the imported door leaf; the right-hinge pivot and keyhole placement are unchanged.
- The wardrobe can now always be opened from inside, even during the one-second cooldown created by the previous hide/close action; normal anti-spam cooldowns remain active outside.
- Dropped rigid bodies no longer bounce or rotate; after eight stable contact frames on a surface, they freeze in place. Items inside drawers continue to use their separate tray-storage routine.
- Added regression checks for the door's retained albedo/matte material, permanent crosshair dot, immediate wardrobe exit, and a real dropped item settling on the floor.
- Sink/toilet water meshes and audio remain disabled; the existing regression checks confirm the controls do not spawn either.
- Verification note: the first CI run imported assets and parsed scripts, then exposed a timing issue in the wardrobe target-following regression check (AnimatableBody3D was inspected before the next physics sync). The check now waits for the physics frame; re-run pending. No visual playthrough is claimed.

## 0.1.42 — Drawer physics, interaction control and Stalker pursuit
- Removed coplanar intersections at the cell's ceiling/wall seam and above the door by trimming plaster panel geometry and aligning the lintel.
- Replaced each drawer's full solid collision block with an open tray made from a bottom and four thin walls. Added a tray storage sensor that waits for dropped items to settle, then freezes and attaches them to the drawer so opening/closing cannot jitter or eject them behind the cabinet.
- Reduced the lockpick pickup target and changed aiming priority: closed/open drawer interaction takes priority from the front and from inside, including when the ray first hits the moving drawer body or a rigid-body item stored in the tray; only a deliberate downward aim into an open tray selects the lockpick.
- Added independent one-second open/close cooldowns to each door, each drawer and the wardrobe.
- Stalker no longer stops at a locked door when the player remains on the same side. Chase and search recover around furniture; a fresh sighting cancels an outdated detour.
- Capture immediately drops the held item and removes its first-person visual before the jumpscare animation.
- Corrected the cell-door transform to use the right hinge, moved the keyhole to the opposite side of the leaf and mirrored its opening direction; fine-tuned the left north plaster panel to match the imported GLB bounds.
- Verification note: Godot asset import and script compilation passed on earlier CI revisions. The last headless validator run failed the north-panel/door gap assertion before the final panel-width and interior drawer-target corrections; those latest changes have not yet been rerun in CI. No visual playthrough is claimed.

## 0.1.41 — Wall texture, item physics and Stalker navigation
- Restored the plaster albedo texture on broad cell walls at low triplanar frequency; normal maps remain disabled. Disabled the flashlight shadow map to remove distant shadow shimmer while preserving the 3D spotlight beam.
- Disabled shadow casting on the machete, held items and dropped item visuals.
- Rebuilt dropped-item rigid-body settings: thin item-specific collision boxes (including a 1.4 cm-thick lockpick), free rotation, lighter masses and gentler damping/throw impulse so tools can settle on shelves instead of hovering above them.
- Drawer-front aiming now prefers the drawer interaction when the lockpick pickup sphere overlaps the outer front; item pickup remains available through the open tray from top/back/side angles.
- Added run-specific lockpick drawer seeding and prevents selecting the same drawer on consecutive scene restarts within the session.
- Reduced the Stalker's navigation and physical capsule radii, added collision-tested chase detours and a chase stuck watchdog, and makes it stop smoothly at a still-locked prison door instead of pushing/jittering against it.
- Updated validation checks for restored plaster, shadow-free items and the no-shadow flashlight. Fixed duplicate/missing local variables in the validator and named the flashlight node consistently with the test.


## 0.1.40 — Player-only prison lock, capture lock and visual cleanup
- Stalker can open the prison door only after the player has completed the lockpick; removed the force-open method.
- Capture immediately locks player movement, mouse look and interactions so wardrobe doors cannot be toggled during the jumpscare.
- If the Stalker sees the player enter a wardrobe, it opens the actual wardrobe leaf before completing the capture.
- Replaced animated ripple water with dark, opaque, highly rough stagnant water and a simple translucent faucet stream.
- Adjusted the machete blade axis to extend forward and slightly down from the right-hand grip.
- Increased flashlight shadow bias to reduce shadow-map shimmer on plaster walls; updated regression checks to the current flashlight, water, weapon and door-lock behavior.


## 0.1.39 — Lockpick, wall seams, machete, water and Stalker fixes
- Prioritize a dedicated item ray before broad drawer interaction areas, so the lockpick can be selected from any approach angle; added six-direction regression coverage.
- Removed the high-frequency plaster albedo on broad walls and ceiling to eliminate shimmer, and extended the north wall panels/lintel slightly over the imported door edges to close visible gaps.
- Rotated the machete blade downward and slightly forward and reseated its grip at the right palm.
- Added subtle animated murky water surfaces for the sink and toilet and a thin animated stream from the faucet while the tap is active.
- Added a Stalker-only forced door-opening action that does not consume the player's lockpick. Close-range opening ignores the current facing angle and pauses until the door animation completes, so Ghost patrol and higher-difficulty chase continue through the cell door.
- Updated regression checks for all-angle item selection, water shaders, wall joins, machete orientation and forced door opening.


## 0.1.38 — Interaction, environment and Stalker fixes
- Made the lockpick pickup collider spherical and excluded both drawer interaction areas and their moving physics bodies during the secondary item ray, so it can be selected from different angles.
- Removed triplanar projection from broad plaster surfaces to reduce visible shimmer/ripple; aligned the north wall panels to the shifted door edges and widened the lintel slightly to close seams.
- Re-seated the machete grip at the right palm and rotated the blade to a more upright forward angle.
- Replaced glossy near-black sink/toilet liquid with dark, opaque, highly rough murky water; added a visible faucet stream that appears only while the tap is running.
- Removed the locked-door early stop from Stalker movement so patrol/chase navigation can continue instead of freezing at the door.
- Updated regression checks for the new wall joins, grip transform, material projection and faucet stream state.


## 0.1.37 — Stalker door-distance type fix
- Explicitly cast the locked-door interaction node to `Node3D` and declare the door-distance vector as `Vector3`, resolving Godot's GDScript type-inference parse error without changing the Stalker's door approach behavior.


## 0.1.36 — Flashlight toggle parser fix
- Added the missing `PlayerController._toggle_flashlight()` method. The X input now toggles the existing 3D spotlight visibility; no light position, intensity, cone, shadows, or dust settings were changed.


## 0.1.35 — Door restoration, wall stability, wardrobe interaction and machete grip
- Restored the earlier 0.1.30 prison-door transform with positive X scale and original imported material orientation; restored matching north-wall panel edges and hinge-side pivot.
- Disabled the high-frequency plaster normal map on broad wall/ceiling surfaces and reduced triplanar projection frequency to remove visible ripple/shimmer.
- Limited the wardrobe leaf to a 90-degree opening so it stands perpendicular to the cabinet; E now closes it from outside, while entering the cabinet still closes it for hiding.
- Re-seated the machete at the right-hand palm, raised the blade direction, explicitly set the RightHand bone index, and shortened the weapon to a more realistic scale.
- Updated regression checks for the machete transform and outside wardrobe closing.

## 0.1.34 — Room, door, lockpick and Stalker fixes

- Removed flashlight dust particles completely; retained the 3D spotlight.
- Restored the accepted 0.1.32 prison-door orientation and imported materials; removed the black-looking replacement backing slab and forced material tint.
- Shifted the leaf 5 cm left; extended the right plaster wall and collision jamb 5 cm to close the gap on the opposite side, while preserving the hinge-side clearance.
- Restored the earlier dim ambient-light balance and the proven plaster material without the experimental normal map.
- Assigned the lockpick to exactly one randomly selected drawer per run; opening other drawers no longer reveals or consumes the reward.
- Stopped the Stalker relative to the centre of the locked door leaf rather than its hinge pivot, eliminating repeated contact/pathfinding oscillation. Increased floor snap and lowered the visual model slightly to remove the hovering appearance.
- Moved the machete grip just outside the front surface of the palm, keeping the blade angled up and forward.
- Updated regression checks for the shifted door, wall edge and lockpick assignment.

## 0.1.33
- Reworked flashlight lighting to illuminate 3D surfaces, enabled shadows, added beam dust particles, and raised ambient visibility slightly.
- The first drawer searched reveals the single lockpick; enlarged its world model and improved its held position/visibility.
- Corrected the prison door transform/material response to prevent the imported leaf rendering as a black patch.
- Improved Stalker floor snapping, added a close-range lunge beat to the capture, and added a detour fallback around blocked furniture.
- Increased drawer interaction target height slightly.


## 0.1.32 — Capture strike, opposite-side hinges and interaction fixes
- Raised the machete grip another 11 cm in rig space (17.6 cm in world space) from 0.1.31; the blade direction and right-hand attachment remain unchanged.
- Moved the prison-door pivot, mirrored leaf and all three wall mounting plates to the opposite (right) side; moved the keyhole to the left, reversed the swing direction and adjusted the wall ends to preserve the same doorway width.
- Enlarged the lockpick model to 0.29 scale and expanded its pickup target/highlight so it is clearly visible inside the drawer selected for that run.
- Reworked capture timing with a scripted visible machete wind-up and downward strike; the impact flash and a sharp camera recoil now happen at the strike, immediately before the player collapses.
- Increased each drawer's vertical aim target without letting adjacent drawer targets overlap. Rebuild stalker navigation after drawer movement, and fall back to direct collision-sliding pursuit if the sampled path is blocked.
- Updated regression checks for the new hinge side, keyhole position and raised machete grip.

## 0.1.31 — Machete grip height correction
- Raised the machete grip by 15 cm in rig space (24 cm in world space at the antagonist model scale) from the accidentally lowered 0.1.30 position, restoring the hand-height placement. Blade direction, scale and hand attachment are unchanged.
- Updated the automated regression check to require the corrected grip position.


## 0.1.30 — Lockpick visibility, wall-mounted hinge plates and machete grip height
- Increased the lockpick model scale from 0.11 to 0.18 (about 21.5 cm long), raised it from the tray floor and added a very subtle local highlight so it is visible in the dark cell.
- Added a secondary interaction ray that ignores the four broad drawer targets and gives priority to the collectible inside a drawer. Opening drawers from any side remains unchanged.
- Removed the plaster gap filler that covered the hinge area. The left plaster panel now ends exactly at the existing jamb; three metal mounting leaves bridge the original hinge plates to the outside wall face. Door leaf, pivot and doorway width remain unchanged.
- Lowered the machete grip by 10.5 cm in rig space (about 16.8 cm in world space) while preserving the approved blade direction and right-hand attachment.
- Updated the automated regression checks for item selection through drawer targets, all three hinge mounts and the revised hand-grip height.

## 0.1.29 — Drawer access, hand grip, capture choreography and hinge seam
- Replaced the drawer's front-only target with a 3D reach volume that can be selected from the front, back, left or right. Its lower edge stays above the tray so it does not mask the lockpick.
- Recalculated the machete transform from the actual grip region in the supplied mesh, including its mesh scale and the antagonist model scale. The blade now points down and toward the player's side instead of backward.
- Kept the imported Attack arm/hand strike, removed its Chest and Head sway tracks, and shortened the transition into the strike so the antagonist's face stays level.
- Rebuilt the capture timing: the player is turned toward the antagonist, the weapon is raised and swung before the camera falls, and the screen only flashes briefly at impact instead of fading to black at the start.
- Enlarged and repositioned only the plaster filler between the left hinge edge and jamb. Door leaf dimensions, hinge pivot, doorway width and door placement are unchanged.
- Updated regression checks for all-side drawer targeting, tray clearance and the complete hinge-to-jamb filler.

## 0.1.28 — GDScript type annotation fix
- Added explicit `Node3D` and `Vector3` types in the jumpscare positioning code to resolve Godot parser inference errors.


## 0.1.27 — Regression correction and capture sequence
- Restored the drawer interaction target's original full-height/front depth and centred it on each drawer; kept four independent drawers and randomized lockpick placement. Drawer opening/closing tween and physical movement logic are unchanged.
- Reverted the prison door leaf, pivot, blocker and interaction positions to the previous doorway dimensions. The doorway is not narrowed and the leaf is not stretched or embedded in the wall; only a thin plaster filler covers the hinge-side slit.
- Repositioned the machete grip at the right-hand bone and oriented the blade diagonally down/forward, with the grip end aligned to the fist instead of offsetting the weapon away from the hand.
- Reworked capture: the player turns toward the Stalker, the Stalker is brought into the camera's forward view for the attack, and the screen fades during the sequence. The fade is cleared before the end-game panel appears.


## 0.1.26 — 2026-12-07
- Wardrobe interaction hitbox is parented to the actual moving door leaf, so aiming at the doorway no longer closes it.
- Machete is attached at the right-hand grip and angled down/forward rather than hanging away from the character.
- Lockpick drawer is chosen with a freshly randomized local RNG across all four drawers.
- Window wall uses the same triplanar plaster texture as the other walls; bars, metal trim and glass remain unchanged.
- Restored the earlier flashlight parameters and low ambient fill so the room remains faintly visible without the flashlight.
- Repositioned the prison door pivot onto the imported hinge axis to remove the hinge-side offset.
- The user-described animation choreography still needs to be matched against the exact specification; no unverified choreography is claimed in this build.

## 0.1.25 — User prison door, machete, precise drawers and full cell interaction pass
- Integrated the user's separate steel prison-door GLB and machete GLB. The door leaf pivots from its left edge; the lockpick keyhole target is on the right side. The machete is attached to the antagonist's right-hand bone and follows the strike animation.
- Removed aggressive vertex clustering from user GLB import so small geometry features and seams are not collapsed. Preserved original embedded textures and applied two-sided materials to supplied meshes to prevent back-face culling from looking like open holes.
- Refined the antagonist's grounded walk/run gait, reduced the capture distance to near-contact, added a close-up attack/fall/fade sequence, and retained a moving patrol on Ghost difficulty without player vision.
- Added a 4.7-second stationary watchdog that selects a nearby clear patrol direction, preventing the antagonist from remaining idle at one position for five seconds.
- Rebuilt the cabinet as exactly four independent drawers. Tight front-panel interaction areas move with each drawer and are vertically separated. Drawer meshes fill the cabinet width with minimal side gaps.
- The randomized lockpick is now a child of its actual moving drawer, placed on the tray floor. Closing the drawer carries it inside; reopening reveals the same lockpick rather than spawning a floating duplicate.
- Enlarged the prison bed and recalculated its collider from the imported mesh bounds.
- Dropped-item noise now triggers on the rigid body's first physical surface impact, not on Q press. The sink toggles dark dirty water and running-water audio; the toilet flushes dark water with a ten-second cooldown. Both sounds alert the antagonist.
- Corrected X/F separation: X toggles only the flashlight and F toggles only spectator mode. The flashlight is a narrow white first-person beam; wall/ceiling lamps and additional direct lights are absent from the cell.
- Replaced the cell's old exit door with the user's `player_prison_door` model. Matched window-wall plaster tint and closed the wall-to-ceiling visual/collision gap.
- Fixed the entrance-door interaction at oblique/open angles with a yaw-invariant aim volume; the exact keyhole still takes priority for lockpicking.
- Wardrobe interaction is attached to the actual door leaf; the opening itself is not a close target.
- Expanded automated Godot 4.7.2 regression checks for all supplied models, four drawer hitboxes, reward containment, enemy behavior, plumbing noise, flashlight controls, prison door orientation and architecture seams.


## 0.1.24 — User assets, single-door wardrobe and six-drawer cabinet
- Replaced placeholder/legacy furniture with the user's GLB models: full-size bed, separate toilet and sink, hollow wardrobe body plus one hinged door with three horizontal viewing slits, six individual drawer instances, and the supplied lockpick.
- Repositioned bed, wardrobe, cabinet, toilet and sink with clearance from visible plaster wall faces; the bed now has an adult single-bed footprint and a fitted collider derived from its mesh bounds.
- Resized the steel exit door to fit below the 2.60 m opening lintel and matched its blocking/interaction volumes to the visible door.
- Preserved physical entry into the wardrobe. Walking, mouse look and X flashlight toggle remain active while hidden; E opens the actual door without teleporting the player.
- One of six drawers is randomized as the lockpick reward. Each has its own moving physics body, fitted collision and raycast target. Identical source drawer meshes are instanced instead of stored six times.
- Added a 17-joint skin and Idle/Walk/Run/Attack clips to the supplied static antagonist mesh; Attack plays on capture.
- Optimized only original user-provided embedded JPEG textures and mesh density; no replacement textures were painted or generated.
- Added automated checks for model imports/animation clips, adult bed bounds, wall clearances, sanitary fixture sizes, door height, six independent drawers and hidden wardrobe controls.


## Unreleased — User-supplied model intake
- Recovered and verified all seven Dropbox source archives (about 279 MiB) through a temporary GitHub Actions transfer workflow; removed the temporary workflow after the transfer.
- Extracted and CRC-checked 13 GLB files: antagonist, bed, sink, toilet, wardrobe body/door, cabinet body, six independent drawer meshes, and lockpick. Embedded image textures are present in the GLB files.
- Structural inspection found the antagonist GLB is a single static mesh with no skin/skeleton and no animation clips. It needs a separate rigging/animation pass before it can replace the animated Stalker.
- The new models have been staged and inspected in the working environment, but have not yet replaced the active scene assets. Existing game code and room layout remain unchanged by this intake step.


## 0.1.23 — Prison-cell collision, layout and atmosphere pass
- Closed the visible gap around the imported steel exit door: the north-wall plaster panels now overlap the door-frame bounds slightly, and the jamb collision stays continuous.
- Replaced the modern three-door wardrobe with the imported antique two-door Grab3D wardrobe, including its original worn finish and cobweb detail. Each leaf is its own AnimatableBody3D with a fitted solid collision shape.
- The player can physically walk through the opened wardrobe doors. The capsule narrows before entry and stays physical; movement remains enabled inside. Aimed E from inside only opens both doors and never teleports or pushes the player. The player then walks out manually.
- Added real raycast checks for both closed wardrobe leaves, including the right-hand door, so neither can be passed through without opening it.
- Repositioned the wardrobe within a few centimetres of the east wall and the drawer chest within a few centimetres of the west wall, without embedding either model in the plaster.
- Replaced the wide drawer interaction volumes with tight targets attached to each moving assembly. Runtime point-query checks require every drawer target to resolve to exactly one drawer, preventing one reticle hit from opening a neighbour.
- Replaced the old approximate bed box with a collision volume calculated from the combined bounds of every imported bed mesh (frame, mattress and pillow), with only a small safety margin.
- Split the toilet and sink back into separate imported Kenney models, positioned on separate wall sections with a deliberate gap and individual non-overlapping collision volumes.
- Kept exactly one barred window, on the wall opposite the exit door. All other wall sections use externally sourced ambientCG plaster/concrete textures.
- Darkened the blood decal tint, reduced ambient fill and ceiling-light output, and kept the room's lighting local and restrained for a much darker horror mood.
- Added regression checks for wall/door seams, furniture wall clearance, exact bed bounds, sanitary fixture overlap, independent drawer targets, wardrobe movement/exit and both wardrobe door collisions.

## 0.1.22 — Imported prison cell assets and revised interactions
- Replaced visible cell wall sections with imported Vinish.dev prison wall models; the collision volumes remain independent and solid.
- Replaced the cell door with the imported steel prison door. A broad E target gives a locked-door rattle before lockpicking; the exact keyhole has its own right-click target.
- Added a circular progress arc around the reticle while holding right mouse on the keyhole. The lock unlocks only when the full hold completes; it does not open the leaf or disable its collision. E then opens and closes the unlocked door.
- Replaced the hand-built drawer cabinet with the imported CC0 TIER 65 chest. Four separate imported drawer assemblies move together on their own pivots; each opens and closes, and one randomly contains the lockpick.
- Replaced the custom wardrobe with an imported three-door wardrobe model. The player opens its center leaf, physically enters, then aims at and closes that leaf to hide; E opens it again to exit. The leaf has an AnimatableBody3D collision shape and the eye grille uses an external CC0 louver texture at eye height.
- Replaced the separate small toilet and wall-intersecting sink with one imported steel toilet/sink unit and a fitted collision volume. The cell now has one imported bed only.
- Replaced the hand-built blood pool with a CC0 transparent blood decal, and added a licensed haunted portrait model. No hand-painted or generated textures are used for these details.
- Added regression checks for imported prison assets, the four real drawer assemblies, door/jamb collision, wardrobe leaf collision and required external textures.

## 0.1.21 — Single prison-cell prototype
- Removed the previous multi-room house, all floors, corridors, stairs and old map-generation code from the active game. The playable scene now contains only one prison cell.
- Added a CC0 imported single bed, toilet and sink; added a functional wardrobe with eye slits and a randomized four-drawer cabinet.
- Exactly one of the four drawers contains a lockpick on each run. The prison door can only be opened by aiming at its small keyhole and holding right mouse with the lockpick.
- Added dirty, worn plaster and concrete floor textures (ambientCG CC0), damp grime, blood stains, debris, stained bedding and a weak caged ceiling light.
- Spectator mode now removes player collision, suppresses all movement/drop noise, and makes the Stalker ignore the player completely, including touch/capture.
- The Stalker can open the wardrobe only if it witnessed the player enter it; otherwise the closed wardrobe remains a safe hiding place.
- Updated automated validation to check the single-room-only layout, imported props, texture files, exactly four drawers/one lockpick, keyhole interaction and spectator immunity.

## 0.1.18 — Multi-level corridor wing and test controls
- Added a connected east wing built around a long corridor with separate rooms branching off both sides; the old isolation block now opens into it.
- Added upper-floor bedrooms, bathroom and locked room, a basement service corridor with generator/boiler/workshop/archive rooms, and an attic level.
- Added broad walkable stair ramps and split floor slabs around stairwells to avoid overlapping floors.
- Added X to toggle the flashlight and F to toggle a temporary free-fly spectator mode for map inspection (WASD + mouse, Space/Ctrl vertical movement).
- Stabilized dropped items by locking uncontrolled rotation, enabling continuous collision detection and excluding the player and Stalker from dropped-item collisions, preventing hand/body overlap jitter.
- Fixed CI packaging so the downloaded artifact is a ZIP containing the `Where_He_Keeps_You/` project folder directly, with no nested project ZIP.


## 0.1.17 — Flat project folder in artifact
- Corrected the artifact upload path so the downloaded ZIP contains `Where_He_Keeps_You/` directly, with project files inside it. No nested project ZIP.


## 0.1.16 — Correct project archive structure
- Fixed the GitHub Actions artifact packaging: the downloaded artifact now contains the `Where_He_Keeps_You/` project folder directly, instead of a ZIP file nested inside the artifact ZIP.
- No gameplay or map changes in this packaging-only release.


## 0.1.15 — Reliable obstacle navigation and clear kitchen access
- Corrected the AStarGrid2D half-cell offset so path waypoints align with the same cell centers used for obstacle sampling.
- Increased the Stalker's navigation clearance to match its physical capsule, enabled partial paths, and refreshes the route immediately after wall contact.
- Unlocked doors are no longer treated as permanent navigation walls: the Stalker can route toward them, stop for the door animation, and then continue; locked doors remain obstacles.
- Moved the dining sideboard away from the kitchen door swing and shifted the kitchen island to leave a clear entry lane.
- Lowered the exterior yard ground to avoid coplanar overlap with the front walkway and porch approach.
- Added regression checks for obstacle detours, route continuity through unlocked doors, kitchen clearance and the exterior floor height.
- Kept surface texturing deferred; this update is geometry, collision and navigation only.


## 0.1.14 — Physical item drops, Stalker door handling and house expansion
- Replaced scripted drop animation with rigid-body physics; dropped keys use a wide, thin collider, high angular damping and low bounce so they settle naturally instead of balancing on their tip.
- Added Stalker door awareness: it approaches eligible closed doors, pauses for 0.88 seconds while the door swings open, then resumes navigation. Locked doors remain locked until their required item has been used.
- Extended A* navigation westward and added a connected dining room and kitchen with a deliberate furniture layout and new door connections.
- Removed the coplanar overlap between the original floor and the entrance/study floors to eliminate floor z-fighting.
- Kept the environment geometry-first; final textures are deferred until the planned art pass.
- The distributable ZIP contains one `Where_He_Keeps_You/` project folder directly at its root.


## 0.1.13 — Main-house study, exterior approach and horror atmosphere
- Added a connected private study beside the entrance hall, with a working door, coherent desk/chair arrangement, bookcase, aged carpet, disturbing portraits and restrained blood stains.
- Reworked the entrance hall as a deliberate foyer layout: runner carpet, bench, console, chair, wall portraits and localized blood stains. Added matching worn carpets, portraits and restrained environmental blood traces in the lobby, archive and one isolation cell.
- Added a covered front porch, a step and a fenced approach outside the former exterior door so it no longer opens into empty space.
- Extended Stalker navigation to cover the full entrance hall and study rather than clamping the player target to the old map edge.
- Increased the no-shadow ambient point-light budget moderately for low-end settings to illuminate the new playable spaces without expensive dynamic shadows.


## 0.1.12 — Entrance hall and natural item throws
- Removed the exaggerated multi-axis spin from dropped and replaced items.
- Throw rotation now uses one restrained continuous tumble around a single axis, relative to the item's starting orientation.
- Removed the forced upright rotation at the end of the throw; the item keeps its landing orientation instead of visibly snapping.
- Kept the hand-height throw arc, temporary pickup lock and one-item inventory behavior.\n- Added a connected entrance hall south of the original lobby, with two working doors, imported furniture and lighting.\n- Moved the player start into the entrance hall; the original key/fuse puzzle and isolation/archive routes remain in place.

# CHANGELOG

## 0.1.11 — Licensed horror creature, throwing items and isolation wing
- Replaced the previous zombie placeholder with the ready-made Blind Stalker character from vinish.dev. The imported GLB is downloaded in CI, stored in the repository, and retains its six supplied Idle, Walk, Run, Attack, Roar and Die clips. Its CC BY 4.0 credit and license are recorded in `ASSET_CREDITS.md`.
- Added a visible throw arc and in-flight spin whenever the held item is dropped with Q or replaced by picking up another item. The old item travels from hand height to the detected floor/table surface; its pickup volume follows the flight and becomes interactable on landing. Keys use the same flow as every other item.
- Expanded the map with an isolation block connected to the east corridor: three cell rooms, openable cell doors, imported furniture, lighting and navigation coverage for the new wing. Entry and cell doors swing into the isolation side.
- Extended automated validation for the six imported creature animations, item throw origin and the enlarged navigation region. Updated the downloadable project archive to 0.1.11.

## 0.1.10 — Horror visual pass and wall-mounted fusebox
- Replaced the bright, cartoon-like zombie mesh with a custom dark low-poly Caretaker silhouette: hunched torso, narrow bone mask, dim recessed eyes, elongated arms and hooked fingers. The model uses the same restrained low-poly visual language as the environment props and avoids bright toy-like colors.
- Repositioned the fusebox onto the inside face of the utility room's east wall, rotated its interaction volume and panel to face into the room, and added a wall mounting plate. It is no longer placed in the middle of the room.
- Kept the existing Stalker AI, collision capsule, interaction logic and room layout unchanged.
- Bumped the automated validation artifact to version 0.1.10.

## 0.1.9 — Imported models, grounded items and smooth doors
- Added smooth 0.72-second door swings. Door leaf collision stays enabled through the animation and remains solid when the door is open.
- Added CC0 Kenney 3D assets: a fully rigged zombie for the Stalker, furniture, storage props, books, a radio, wall lamps and an archive keycard. Included the matching Graveyard Kit texture atlas so the zombie retains its original material.
- Replaced most primitive furniture visuals with real 3D models while preserving simplified collision boxes and the existing room layout.
- Replaced the Stalker's capsule placeholder visuals with the animated zombie model; idle, walk and sprint animations follow its AI state.
- Fixed floating collectibles: initial items and dropped items now raycast to the nearest valid floor/table surface and align their mesh and pickup volume to that surface.
- Added visible first-person item models for the key, fuses, archive card and case file, with pickup/drop scaling and subtle movement bob; the hand model is hidden while hiding.
- Added automated checks for GLB imports and zombie animations, first-person item visuals on the live gameplay player, five collectible spawns, and realistic hand-height drops to the floor and desk top (ignoring the ceiling).
- Grounded the fuse mesh to its actual 0.328 m model height so it rests on the surface instead of floating above it. Regression bounds account for the generated floor's real 0.02 m top surface.
- Updated the build workflow to package the complete 0.1.9 project and validate model imports before gameplay tests.


## 0.1.8 — Solid open doors and one-item hand slot
- Fixed open door leaves: opening now rotates the synchronized AnimatableBody3D but never disables its collision; the doorway clears while the physical leaf remains solid in its swung position.
- Added a one-item hand slot. Picking up another item drops the previous one back into the world instead of carrying several at once.
- Added Q to drop the held item; dropped objects can be picked up again.
- Dropping/replacing an item emits a sound event at the drop location so the Stalker can investigate it.
- Added an item-drop spawn resolver that places dropped objects on the nearest surface below the player.
- Updated interaction prompts and HUD to show the held item and explain when a pickup will replace it.
- Added regression checks for the open door's retained leaf collision, free doorway clearance, Q binding, one-item replacement, world drops and noise emission.
- Updated the build workflow to package the complete 0.1.8 project.

## 0.1.7 — Collision rebuild and archive wing
- Replaced swinging door StaticBody3D leaves with AnimatableBody3D bodies synchronized to physics; enlarged hidden blockers cover the doorway width and wall thickness.
- Added small collision padding to solid walls and increased the player's capsule radius/safe margin to prevent clipping through wall seams.
- Door collision changes are deferred safely during physics input; Stalker navigation refreshes when a door changes state.
- Added a connected archive wing with an access-pass door, a second locked archive vault, randomized backup-fuse placement and collectible case file No. 17.
- Expanded the dependency-checked item catalogue to 81 valid combinations (three locations for each of four collectibles).
- Added automated runtime physics regression tests for all five doors, plus a test confirming that an opened door no longer blocks passage.
- Updated the build workflow to package the complete 0.1.7 project.

## 0.1.6 — Solvability-checked randomized item layouts
- Added a curated catalogue of nine layouts from three safe key locations and three fuse locations inside the key-locked storage room.
- The key can only spawn in the starting area; the fuse can only spawn behind the storage door that consumes that key.
- Each new game selects a random layout from the catalogue after validating its locations and dependency chain; restarting a run selects again.
- Updated the objective text so it remains accurate when the key is not on the lobby desk.
- Added Godot regression tests for all nine combinations, unique layout IDs, all three spawn points per item and repeated random selections.
- The CI package now carries the exact 0.1.6 version in its ZIP and artifact name.

## 0.1.5 — Wider corridors, precise door targeting and smoother Stalker
- Widened the central corridor by moving both corridor walls outward and realigning the adjoining room walls and doors.
- Moved the corridor cabinet against the wall to clear the player's route.
- Attached each door's interaction Area3D to its hinged leaf; its hitbox now matches the visible door panel and rotates with the door, rather than covering the doorway.
- Reduced Stalker speed and sight range on the standard difficulties to give the player more room to react.
- Added acceleration/deceleration and smoothed turning to remove abrupt direction changes.
- Added a short last-seen memory: after losing sight, the Stalker investigates the last known position instead of tracking the player through walls.
- Updated the build notes and next development priorities.

## 0.1.4 — Interaction collision and door hinge fixes; Stalker navigation
- Rebuilt all doors around an offset hinge pivot: door meshes and collision shapes now swing from a side edge rather than rotating around their center.
- Adjusted the opening direction so corridor doors swing toward the corridor and the main exit swings inward.
- Reduced interaction hitboxes for items, the fuse box and the hiding cabinet to more closely match their visible meshes.
- Narrowed and aligned door interaction hitboxes with the actual door panels.
- Enabled ray hits when the player camera is already inside an interaction area; shortened the interaction ray slightly to make aiming more precise.
- Reworked the reticle into a crisp white center point with a larger bright-green outline ring while targeting a valid interactable.
- Added grid-based A* pathfinding for the Stalker around solid walls and furniture; the grid is refreshed when a door changes state.
- Updated the build notes to clarify that the current room is a greybox test slice, not the complete map or story.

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


## 0.1.42 — 2026-12-09
- Keep the small crosshair dot visible at all times.
- Make wardrobe exit interaction reliable while inside the cabinet.
- Stabilize dropped props by disabling rigid-body rotation and increasing damping.
- Remove sink/toilet water visuals and water audio.

## 0.1.45 — Dropped-item freeze correction
- Corrected settle-state ordering for thrown items: set the RigidBody3D kinematic freeze first, then clear cached linear and angular velocity and mark the body sleeping. This addresses the velocity retained by Godot when the previous code zeroed velocities before freezing.
- Added post-settle physics diagnostics while validating this change. Gameplay throw impulse, collision shapes and normal item interactions remain unchanged.
- Validation run 48366096311 is checking source commit 6e5708111a2b1f4b6aad737cc684b1d83f831672; final status still pending.


## [0.1.49] - 2026-12-10
### Fixed
- Removed the offset second wall-collision layer; collision is generated from the imported starter-room shell.
- Improved dropped-item throw stability and added a surface recovery fallback, including wardrobe drops.
- Spectator mode now uses the regular interaction dispatcher.
- Switched the prison door to the supplied `user_prison_door.glb` and retained its original materials.
### Changed
- Rebuilt the main menu with procedural 3D cell visuals, flickering light, subtle camera motion, rare ambient events, generated drone audio, lightweight film post-processing and slow fade transition.
- No antagonist image, silhouette, name, external sound or plugin is used in the menu.
### Validation
- GitHub Actions run #391 (`48475913867`) passed import, validation, main-menu startup, game-scene startup, packaging and artifact upload. Manual visual testing remains pending.

### Validation follow-up
- Fixed door-bound calculation ordering and updated collision regression checks for the new single-shell architecture.

- Spectator mode also retains the normal right-click lockpick hold interaction.

### Assets
- Added Special Elite Regular (Astigmatic, Apache 2.0) for the English title; bundled `assets/fonts/SpecialElite-LICENSE.txt`.

- Renamed the menu label for `fast_stalker` to «Ускоренное преследование» without changing its setting key.

- Corrected the menu regression check for the plain-text font license file.


### Validation
- GitHub Actions run #396 (`48491297092`) passed all steps: import, regression validation, main menu, gameplay scene, package and artifact upload.
- Artifact: `Where He Keeps You v0.1.1.2`, ID `16374238738`; SHA-256 `3262cd3adcafa170d882d048e206168fdfaec47edcfb1318846e087826cf5fd2`.
- The async loading completion state is now awaited by the regression test. Manual testing on the user's PC remains necessary; the 5-second full-release goal is not yet measured.

- The dropped-item headless test now identifies each rigid body by its own item title and exact landing target metadata, eliminating false positives from older physics bodies in the same scene.


## 0.1.1.14 — Stalker wall clearance, door fit and wardrobe item drops
- Increased Stalker capsule radius to 44 cm to keep the visible model clear of wall surfaces.
- Increased door leaf to 1.736 m × 2.596 m, leaving approximately 2 mm around the 1.74 m × 2.60 m opening.
- Moved the right-hand held-item anchor inward/upward so the held item remains visible in first person.
- Raised hidden wardrobe item spawn height, strengthened gentle-drop damping, and extended the Stalker's post-opening inspection pause to 0.70 seconds.
- Updated regression checks. CI pending; no manual visual/device test claimed.
