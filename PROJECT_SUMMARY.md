## Release 0.1.1.17 — 2026-12-12

- Moved the lockpick-only interaction target lower on the latch side of the prison door (x = 90% of the visible door width, y = 0.96 m); it no longer reuses the handle-height target.
- Increased the visible door to 1.80 m × 2.64 m and shifted it vertically to overlap the floor line and lintel by 21 mm each, and each side jamb by 30 mm. Physical blocker remains 1.738 m × 2.598 m and the doorway opening is unchanged.
- Removed the separate machete model attachment from the Stalker. The character model and animation clips remain intact; his hands are empty until the future electroshock prop is designed.
- Updated automated checks for keyhole alignment, door coverage and empty Stalker hands. CI pending; manual gameplay/device testing not performed.

## Release 0.1.1.16 — 2026-12-11

- Updated Dropbox flashlight and door GLBs are committed to the project. Verified counts: 47,140 flashlight triangles and 49,872 prison-door triangles; each uses one mesh primitive, one material and three embedded images.
- First-person flashlight is now 0.10 scale and lower/left in the view; the existing 9 m / 40° beam originates at its lens.
- Visible prison-door mesh is 1.752 m × 2.608 m, overlapping the jambs by 6 mm and lintel by 8 mm. Physical blocker remains 1.738 m × 2.598 m.
- Door is moved 1.5 cm toward the cell interior (+Z).
- Lockpick target is moved to the handle-side keyhole position on the room-facing surface and narrowed to a 7 cm radius.
- Godot 4.7.2 CI run #514 PASSED: resource import, regression validation, main-menu startup, gameplay-scene startup and complete-project packaging. Manual gameplay and Vega 8 performance tests remain pending. Manual gameplay/device testing remains pending.

## Release 0.1.1.15 — 2026-12-11

- New user-supplied prison door: `assets/imported_models/player_prison_door_v3/player_prison_door_v3.glb`; near-full doorway fit with 1 mm nominal side clearance and 2 mm top clearance, embedded materials preserved.
- New user-supplied flashlight: `assets/imported_models/new_flashlight/new_flashlight.glb`; first-person viewmodel reference and preload updated.
- Wardrobe base collision raised into the cabinet to provide a real interior landing surface for dropped props.
- Stalker approaches the wardrobe from the front, opens it, remains outside the physical shell and inspects the source of hidden noise before capture.

# Where He Keeps You — актуальное состояние (v0.1.1.17)

# PROJECT SUMMARY — Where He Keeps You

## Latest verified legacy build — v0.1.47 (2026-12-09)
## Current development version — v0.1.1.17 (CI pending; manual gameplay/device tests pending)
Base archive (0.1.35) SHA-256: 82c6c9b25cf08cfc113b24cebc8d6e8290a45eca40972853f3e769c2c21718cc.
Current project ZIP: https://github.com/idzelenski/wherehekeepsyou/archive/refs/heads/main.zip.
The previous patch introduced the user's 50k-triangle door and flashlight models. This patch further increases the visible door overlap, corrects the keyhole aim point and removes the Stalker's machete attachment. The wardrobe landing floor and hidden-noise investigation remain in place. Manual visual and Vega 8 performance testing remain unverified.
Repository: https://github.com/idzelenski/wherehekeepsyou
Branch main is the authoritative current project, not just a patch or ZIP pointer.

## Previous patch — 0.1.1.16
- Models: the latest Dropbox GLBs are committed under the existing paths; measured counts are 47,140 flashlight triangles and 49,872 door triangles.
- Flashlight: reduced to 0.10 scale, moved down/left and aligned the 9 m / 40° spotlight origin with the front lens; model shadows remain disabled.
- Prison door: visible mesh enlarged to 1.752 m × 2.608 m, overlapping both jambs by 6 mm and the lintel by 8 mm. Physical leaf/collider remains 1.738 m × 2.598 m with 1 mm side clearance.
- Door placement: shifted 1.5 cm toward the cell interior (+Z).
- Lockpick: moved the aim target to the handle-side keyhole on the room-facing surface and reduced its radius to 7 cm.
- Wardrobe: the interior landing collider remains in place; dropped items can settle inside the cabinet.
- Stalker: investigates hidden wardrobe noise by approaching the front, opening the leaf, stopping outside the cabinet and inspecting for 1.05 seconds before capture.
- Held items/UI: lower-right diagonal hand viewmodel retained; permanent crosshair behaviour retained. Godot 4.7.2 CI run #514 passed resource import, regression validation, main-menu startup, gameplay-scene startup and complete-project packaging. Manual gameplay/device testing remains pending.

## GitHub source synchronization — COMPLETE

### Imported model assets — 2026-12-09
The following three Dropbox ZIPs were successfully downloaded, verified, extracted and committed to main in `ac8cd58323f000029fe8f4b62c4b144766529e6c`:
- `assets/imported_models/starter_room_walls/starter_room_walls.glb` — 14,835,336 bytes.
- `assets/imported_models/first_room_door/first_room_door.glb` — 74,855,620 bytes, 2,000,000 triangles, 3 embedded 4096×4096 texture maps (base colour, normal, metallic-roughness).
- `assets/imported_models/flashlight/flashlight.glb` — 10,836,880 bytes.
Each source ZIP yielded exactly one GLB. The temporary import workflow deleted itself after the asset commit. All three models are now active: starter_room_walls.glb forms the four room walls, the prison-door GLB replaces the door leaf, and the flashlight GLB is attached to the first-person camera.

## Release 0.1.44
- Fixed the imported Stalker's Attack clip cleanup. The runtime now resolves the clip's owning AnimationLibrary and replaces the copied animation through the library's remove/add API, removing only Head/Chest tracks while keeping the rest of the attack.
- Restored the complete stalker.gd file from the previous valid commit after an invalid test write, then committed the focused correction as 674b0af6e6162cb09ec2b25285f462d8322e0cd0.
- Godot validation run #351 (48358897667) is testing this exact commit. No pass is claimed until the completed job result is inspected.
- No visual playthrough has been completed.

## Release 0.1.43
- Reduced each drawer's broad interaction box to 12 cm high, centred at the drawer face. The target still spans the full width/depth for side aiming but no longer covers the tray and its contents.
- The prison door keeps its original rust albedo texture but uses matte, non-metallic shading with the normal map disabled so it remains visible under the room's low ambient light.
- The three wall-side hinge plates are widened to bridge the jamb and imported leaf without changing the right-side pivot.
- Pressing E from inside the wardrobe bypasses any still-active prior cooldown; the ordinary one-second cooldown remains active for exterior open/close actions.
- Thrown items have locked rotation and zero bounce; they freeze after eight stable contact frames on a surface. Drawer-tray items retain the separate storage/freeze flow.
- Regression checks now cover the door material, permanent crosshair, immediate wardrobe exit and actual dropped-item settling. The first 0.1.43 run imported all assets and parsed scripts but reached a timing-sensitive wardrobe target-follow test; its sync wait now uses a physics frame and is being rerun.

### Release 0.1.41
- Restored plaster albedo detail on broad walls using low-frequency triplanar projection and no normal map; flashlight shadow rendering is disabled to eliminate distant shadow shimmer while preserving direct 3D lighting.
- The machete, held items and dropped item meshes no longer cast shadows.
- Dropped-item physics now use item-sized collision boxes, free rotation, realistic lighter mass/damping and a lower throw impulse; the lockpick no longer uses the generic tall fuse collider.
- Drawer-front aiming now keeps the drawer as the selected target when the lockpick sphere overlaps the outer panel; open-tray pickup remains possible from other directions.
- Drawer reward is freshly seeded per run and avoids repeating the previous slot on consecutive scene restarts in the same session.
- Stalker body and nav capsule radii reduced to fit narrow furniture gaps; route sampling checks the whole detour path and chase now has a stuck watchdog. A still-locked cell door is approached without collision jitter and remains inaccessible to the Stalker until the player unlocks it.
- Fixed duplicate/missing local declarations in `tools/validate_scripts.gd` and named the flashlight node `GrannyStyleFlashlight` for the regression suite.


### Release 0.1.42
- Trimmed broad plaster panels and the lintel so wall/ceiling and door-header joins meet without coplanar overlap.
- Rebuilt each drawer's solid collision block as an open tray with a physical floor and four thin walls. A storage Area3D waits for dropped rigid bodies to settle, then freezes and attaches them to the moving drawer so they do not jitter or escape behind the cabinet.
- A closed drawer always takes priority over its hidden lockpick. In an open tray, the lockpick wins only on a deliberate downward aim; drawer targeting resolves from inside the cabinet and through a stored rigid-body item.
- Added independent one-second cooldowns to each door, drawer and wardrobe.
- Stalker only waits at a locked door when the player is actually on the other side. Chase and search both recover around furniture, and a fresh sighting cancels stale detours.
- A capture drops the held object and removes its first-person visual immediately, before the jumpscare.
- Corrected the prison door to pivot at the right hinge, moved the keyhole to the opposite side of the panel and mirrored the opening angle. Fine-tuned the left north plaster panel to the imported GLB bounds.

Verification status: asset import and GDScript compilation passed on earlier CI revisions. The last headless validator run failed the north-panel/door gap assertion; the final panel-width adjustment and inside-drawer targeting update were committed after that run and remain unverified by a subsequent CI run. The game has not been visually playtested.

### Mandatory repository workflow
- Every response that changes project files must commit all actual changes to GitHub main before ending the response.
- Verify the new commit on main and update summary.txt, PROJECT_SUMMARY.md and CHANGELOG.md.
- Any distributable ZIP must be generated from that same commit. Do not claim a package or test succeeded unless verified.
- Informational replies with no project changes do not create empty commits.

### Release 0.1.40
- Prison door is player-only until lockpick completion; Stalker can open it only when `can_stalker_open()` becomes true.
- Capture locks movement, mouse look and interactions before the jumpscare animation starts.
- Seen wardrobe entry forces the actual door leaf open before capture.
- Replaced animated sink/toilet water shaders with simple dark opaque rough materials and a basic translucent faucet stream.
- Machete blade axis reoriented forward and slightly down from the RightHand grip.
- Increased flashlight shadow bias and normal bias to reduce wall shadow acne/shimmer; validator expectations updated.


### Release 0.1.39
- Item-priority ray is checked before drawer interaction volumes, with six-direction lockpick regression coverage.
- Broad plaster albedo texture removed to prevent shimmer; north door side panels and lintel overlap the imported door edges slightly to eliminate seams.
- Machete blade now points down and slightly forward, with the grip moved into the right palm.
- Sink/toilet water now uses subtle animated murky-water shaders; faucet stream animates while active.
- Stalker can force open a locked door without consuming the player's lockpick, preventing patrol/chase from idling at the door.

### Release 0.1.38
- Lockpick uses an angle-independent spherical target volume and the secondary ray ignores drawer interaction areas and their moving physics bodies.
- Broad plaster uses non-triplanar projection; north wall panels and lintel are aligned to the shifted prison door edges to close visible seams.
- Machete grip position and blade angle adjusted at the antagonist's RightHand attachment.
- Sink and toilet water are dark, opaque and rough; the faucet stream follows the sink's on/off state.
- Stalker no longer freezes when reaching a locked door; pathfinding continues around the obstacle.
- Regression checks updated for these changes.

### Release 0.1.38
- Fixed GDScript type inference in `scripts/stalker.gd`: the locked-door interaction is explicitly typed as `Node3D`, and `to_door` as `Vector3`. This is a type-only parser fix; Stalker navigation behavior is unchanged.

### Release 0.1.36
- Added the missing `_toggle_flashlight()` method in `scripts/player_controller.gd`; X now toggles the existing 3D spotlight visibility. The flashlight parameters and lighting setup are unchanged.


## Identity
- Название: **Where He Keeps You**.
- GitHub: https://github.com/idzelenski/wherehekeepsyou
- Engine: Godot 4.7.2 / GDScript; GL Compatibility renderer.
- Target hardware: integrated Radeon Vega 8; avoid expensive dynamic lights and unnecessary runtime work.
- Language: Russian UI.

## Previous release — v0.1.38

- Restored the earlier 0.1.30 positive-scale prison-door transform and matching north-wall panel edges to avoid the black door appearance. Disabled the high-frequency plaster normal map on walls/ceiling and reduced texture projection frequency to remove ripple artifacts. Wardrobe opens to 90 degrees and can be closed from outside. Machete grip is reset to the right palm, the blade points upward, the RightHand bone index is explicit, and the model is shortened.

The active level remains **one prison cell only**. All nine user source archives are imported: antagonist, machete, dedicated prison door, bed, toilet, sink, wardrobe body/door, cabinet/drawer, and lockpick. Model geometry is no longer aggressively decimated; source textures are preserved from the original GLBs and no replacement textures are painted or generated. User models are rendered two-sided to avoid false gaps caused by back-face culling.

### Antagonist and capture
- The user's antagonist mesh receives a 17-joint skin and Idle/Walk/Run/Attack clips. The walking cycle uses a counter-swinging arm/leg gait, staggered knee flexion and toe lift. The Stalker uses a floor snap and a slight visual-grounding offset to keep the feet planted.
- The supplied machete is parented to the right-hand bone by both bone name and index; the grip centre is aligned to palm height, and the shortened blade is angled up and forward. The capture sequence adds a close-range forward lunge, visible scripted wind-up and downward strike before the impact/fall.
- Capture uses the supplied Attack arm/hand clip. Its Chest and Head tracks are removed to prevent upper-body/head wobble. The player is turned toward the antagonist, sees the weapon wind-up and downward strike, and only then falls on impact; there is no early full-screen fade.
- The antagonist follows patrol routes on every difficulty. Ghost difficulty disables player vision and chasing, not movement. A local-route watchdog forces a new direction before the enemy can idle for five seconds. If A* cannot produce a path around opened furniture, a collision-tested side detour is selected.
- Dropped items alert the enemy only when their rigid body physically contacts a surface. Sink and toilet sounds also trigger investigation.

### Cell architecture and lighting
- The prison exit uses the user's separate rectangular steel door with the earlier 0.1.30 positive-X-scale transform and original imported material orientation. The north-wall plaster edges match that earlier door placement; the frame and opening are independent of the leaf mesh and have fitted collision.
- Wall and ceiling collision/visual panels meet without an open strip at the top. The window-wall painted surfaces use the same triplanar plaster texture/material as the other walls; bars, metal trim and glass keep their imported materials.
- All wall/ceiling fixtures and decorative lamp meshes are absent from the active cell. The prison door retains its original imported materials and positive-X-scale orientation, without a fake backing slab or forced material tint. High-frequency plaster normal mapping is disabled on broad walls/ceiling to prevent ripple artifacts; albedo texture detail remains. The first-person 3D spotlight uses 3.2 energy, 13.5 m range, a 42-degree cone and real surface shadows; no dust particles are used.

### Furniture and interaction
- **Bed:** enlarged to a full adult single-bed footprint, with collision derived from its imported mesh bounds.
- **Drawers:** exactly four real drawers. Each slides on its own physical body; its individual interaction volume covers the full front, back and side surfaces, is slightly taller, and remains separated vertically from adjacent drawers. Navigation is rebuilt after drawer movement so the antagonist can route around opened drawers. The cabinet side gap is minimized.
- Exactly one drawer is selected randomly at the start of each run and contains the lockpick as a child of its moving drawer assembly. The model is enlarged, raised slightly above the tray and given a local highlight so it is easy to spot. A secondary interaction ray ignores the broad drawer target so the lockpick can be selected and collected even while the all-side drawer target overlaps it.
- **Wardrobe:** hollow body with one separate hinged door. The E target is a child of the physical door leaf and moves with it; aiming at the empty doorway no longer closes the cabinet. The player physically enters/exits and can move/look while hidden.
- **Sink:** E toggles dirty water flow and its looping 3D sound. **Toilet:** E plays a dirty-water flush animation/sound, with a 10-second cooldown and dark stagnant water visible in the bowl.
- Dropped items retain real rigid-body physics. The Q action itself is silent; the noise is emitted once on first physical impact.

## Controls
- WASD — movement; mouse — look.
- Shift — sprint; Ctrl — crouch.
- X — flashlight on/off.
- F — temporary spectator free-fly mode only. WASD + mouse to fly; Space/Ctrl vertical movement.
- E — interact with drawers, sink, toilet, wardrobe door and unlocked cell door.
- Q — drop the held item. Enemy hears it only when it lands.
- Hold right mouse while precisely aiming at the keyhole with the lockpick — pick the lock.
- Esc — pause.

## Technical implementation and validation
- First-person CharacterBody3D controller, one-item hand slot, flashlight and temporary spectator free-fly.
- Stalker uses the imported animated model, physics collision and A* navigation.
- Interactions use camera raycasts against dedicated Area3D targets. Drawer targets are per-drawer and do not overlap vertically.
- Door leaf, jambs, wall/ceiling panels, wardrobe shell/door, bed, toilet, sink and drawer assemblies have physical collision.
- Automated Godot 4.7.2 CI imports every supplied GLB, parses scripts, runs scene startup and validates room layout, model bindings, enemy animations/weapon angle, sound triggers, ghost AI, flashlight/spectator bindings, drawer opening/lockpick storage and wardrobe target-following/physical entry/exit.
- The capture sequence follows the core Granny beat: forced face-to-face framing, a clearly visible scripted weapon wind-up and downward strike, impact flash and sharp camera recoil, then the player collapses. The imported arm/hand Attack clip is retained; head/chest sway is excluded.
- The final project archive contains the `Where_He_Keeps_You/` directory directly, not a nested ZIP. Godot runtime validation must be reported separately from archive integrity; do not claim a local editor launch unless actually performed.

## Asset policy
- Use free/open-source licensed assets only; no paid resources.
- Keep original user-supplied textures; do not generate or paint substitute textures.
- Retain the single-room scope until the user approves the cell.
- At the end of each development update, update CHANGELOG.md and this file.


## Update 0.1.43 — 2026-12-09
- Persistent 5 px crosshair dot, including hidden/wardrobe state.
- Hidden wardrobe interaction now resolves directly to the active wardrobe, avoiding unreliable close-range ray hits from inside.
- Dropped-item rigid bodies have locked rotation, stronger damping, and gentler initial throw velocity to prevent spinning/jitter after landing.
- Removed scripted sink/toilet water surfaces, faucet stream, and water audio. Interactable controls remain dry.
- The prison door's dark PBR response is corrected while preserving its supplied rust texture; a visual in-game check is still required. The replacement dresser shell asset is pending generation from the supplied prompt. The flashlight mesh is not yet integrated; its prompt is supplied separately.

- Immediate wardrobe exit is no longer blocked by the previous interaction cooldown.
- Door material retains its rusty base-color texture but no longer uses full metallic/normal-map lighting that can render nearly black.
- Dropped props freeze after coming to rest on the floor; regression tests now exercise a real dropped prop.


## Dropbox model importer — 2026-12-09
- Added `.github/workflows/import-dropbox-models.yml` to download and extract the user's wall, prison-door and flashlight archives into `assets/imported_models/` and commit the files to `main`.
- First run downloaded the 516.2 MB Dropbox folder ZIP but stopped on its top-level `/` directory record. The safe extractor now skips root/empty directory records and rejects traversal paths and symlinks.
- Superseded by successful run 48360008165: all three archives were committed to assets/imported_models/ in commit ac8cd58323f000029fe8f4b62c4b144766529e6c. The temporary importer removed itself after success.


## Unreleased — Main menu redesign (2026-12-09)
- Rebuilt `scripts/main_menu.gd` as a two-page interface: atmospheric landing screen and a separate settings screen.
- Added a subtle animated dark shader background with vignette, film grain and restrained light fluctuation; gray-green restrained UI and minimal action buttons. The menu contains no antagonist image or story-revealing element.
- Preserved single-player launch, difficulty, all eight modifiers, graphics quality, resolution, fullscreen and VSync controls. No save-system schema or game-state architecture changes.
- Godot validation workflow run #348 is still running; no successful parse/start test or visual playthrough is claimed yet.


## Model integration — 2026-12-09
- Successfully imported three user-supplied GLBs: starter room walls, player prison door and first-person flashlight. The importer workflow completed successfully and removed itself.
- The replacement prison-door GLB is active in scripts/game.gd. Its measured mesh bounds match the previous door asset, preserving the existing scale, interaction areas and collision.
- The flashlight GLB is active as FlashlightVisual under the first-person camera in scripts/player_controller.gd. The existing SpotLight3D remains the beam source; its established beam settings are unchanged.
- At this earlier point the four-wall GLB had not yet been attached because its doorway was offset. This was resolved in v0.1.47 below; the floor and ceiling remain separate geometry.
- Added imported-asset and camera flashlight assertions to the validator. Removed an unconditional failure exit from the machete mesh-shadow validation loop.
- The drawer closing regression now clears the instance cooldown immediately before its close action and waits for the tween; gameplay cooldown is unchanged.
- Latest validation run 48364373571 tests commit b17c93720fdde0e4c83b9c01f6dc8b88fec50b60. Its status must be checked before claiming a complete pass. No visual playthrough is claimed.


## Dropped-item freeze follow-up — 2026-12-09
- Validation showed that RigidBody3D could retain its cached non-zero linear velocity when velocity was reset before setting freeze=true. Both settling paths now set kinematic freeze first, then clear linear and angular velocity, then set sleeping=true.
- Source commit: 6e5708111a2b1f4b6aad737cc684b1d83f831672. Validation run 48366096311 is currently testing this exact source commit.


## Current regression verification — 0.1.47 (2026-12-09)
- Wall integration source commits: game scene `7467b54f570a491e2b3d95b35deb2c3b9508bc98`; wall/door regression tests `395ec862d1b7e0b9b54c3bc2140c27677531eaec`; final door centring `fa8a59cdf1c0816bce8a5956e7fe408718126a41`; matching validator `d2bcf93b3d20efb498cda3fcb886527576de7597`.
- The active wall model fits the room bounds at 10.0 × 3.25 × 9.0 m. Door aperture centre X = -1.475964 m, width = 1.628241 m. The door leaf is centred within the opening; split wall collision, jambs and lintel align with the model.
- Godot 4.7.2 CI run #378 (48377551146) passed resource import, all script/layout/collision regression checks, main-menu startup, game-scene startup, project packaging and artifact upload.
- No manual visual playthrough or performance test on the user's PC is claimed.

Earlier workflow statuses in this document are historical; this section is the current source of truth.

## Verified release 0.1.46 — 2026-12-09
- Validated source commit: de8c467ebedbdcc0e03c30894741bf0a1845a6f8.
- GitHub Actions run #372 (48370407629) completed with success. Resource import, script/layout/collision regressions, main menu startup, game scene startup, packaging and artifact upload passed.
- Dropped-item regression: after settling, the rigid body remained frozen with 0.0 m position drift during the 12-frame observation window.
- Wardrobe regression: while physically inside an open cabinet, interaction resolves to that exact cabinet's WardrobeDoorInteraction, even when the temporary wardrobe_entry_clearance_spot reference is null.
- The imported player prison-door GLB and first-person flashlight GLB are connected to the active game. The combined starter-room walls GLB is included but intentionally not attached because its doorway aperture does not align with the current room entrance.
- Artifact from run #372: ID 16316842109, size 261,911,614 bytes. Its Actions name was still 0.1.43; the workflow was corrected to name the next verified package 0.1.46.
- CI verified headless startup only. No visual playthrough or performance test on the user's PC is claimed.


## Final package verification — 0.1.46 — 2026-12-09
- Gameplay source commit validated: de8c467ebedbdcc0e03c30894741bf0a1845a6f8.
- Final package-metadata commit: e5a4bd43061a4cbf406512b0ba478f15e722f79a.
- GitHub Actions run #373 (48371984668) completed successfully: resource import, GDScript/layout/collision regression suite, main menu startup, game scene startup, packaging and artifact upload passed.
- Final artifact: `Where-He-Keeps-You-Godot-0.1.46.zip`; artifact ID 16316683674; size 261,913,510 bytes.
- SHA-256: `316b271c708d5d4745a835cbe99a2acd63efef85ba9825b348316d5aaad5bbee`. The downloaded ZIP matched this digest and passed the archive integrity test.
- The archive contains the three imported GLBs. The prison door and flashlight are in the active scene; the starter-room walls remain unattached pending a geometric fit to the existing entrance.
- Headless CI only; no manual visual playthrough or device-specific performance test is claimed.


## Final package verification — 0.1.47 — 2026-12-09
- Final package/workflow commit: `44f5c6e389da56fbeeff644443508a650eb1b075`.
- GitHub Actions run #378 completed successfully; all test, startup and package steps passed.
- Artifact: `Where-He-Keeps-You-Godot-0.1.47.zip`; ID `16320643367`; size 261,914,036 bytes.
- SHA-256: `dac218482f407f68c9ddfaa1fb4e8ed21d50aff902ae15dd7b5db606b5141f82`. Local download matched the digest and passed ZIP integrity validation.
- ZIP includes all three GLBs and the active wall integration scripts. Verification remains headless CI; no manual playthrough is claimed.


## Update 0.1.48

- Исправлено отображение настроек и доступность выбора сложности.
- Материал импортированной двери теперь сохраняет ржавую текстуру и дополнен матовым/тёплым заполнением для читаемости в тёмной камере.
- Снижен safe_margin игрока для устранения подёргиваний при скольжении вдоль стен.
- Анимация Смотрителя корректно переходит в idle в режиме спектатора.
- В режиме спектатора работает E-подбор предметов.
- Выбрасывание предмета из шкафа запускает контролируемое падение внутри укрытия, без горизонтального броска сквозь стенку.
- Смотритель реагирует на шум из шкафа и открывает дверцу, даже если не видел вход игрока.
- Добавлены headless-регрессии этих случаев. Проверка выполняется Actions на Godot 4.7.2; ручная визуальная проверка остаётся за локальным запуском.

Старое имя архива v0.1.47 было заменено новой схемой: `Where He Keeps You v0.1.1.2.zip`.


## Final verification — 0.1.48
- Current validated source commit: `21c0339a9fdd26abdde1bf591dcbe18ec8cf8048`.
- GitHub Actions run #385 (`48399279117`) passed every step: Godot resource import, complete regression suite, main menu startup, gameplay scene startup, project packaging and artifact upload.
- CI artifact #16332974165; 261,921,434 bytes. That was the historical legacy filename; current archive naming follows `Where He Keeps You v0.x.y.z.zip`.
- Local archive SHA-256: `b2903e2cae5e95bdd900692151165ff5d4b7412cbe1df746241da3eb060bb2fc`; ZIP integrity check passed.
- Validation is headless. No manual visual playthrough is claimed.


## 2026-12-10 — стены, предметы, дверь, спектатор, главное меню
- Удалены отдельные периметральные коробчатые коллайдеры стен. Для единой импортированной оболочки `starter_room_walls` создаётся статическая concave collision из тех же треугольников и transform, что у видимой сетки.
- Дверь заменена на пользовательскую `assets/models/user_prison_door.glb`; размер подгоняется по AABB, материалы не перекрашиваются.
- Предметы после броска получают меньший импульс; шкафной бросок направлен вниз; добавлен surface-recovery fallback после ожидания контакта.
- Спектатор использует общий обработчик E и получает обычные действия взаимодействия, включая открытие интерактивных объектов.
- Главное меню: процедурная 3D-камера, мерцающая лампа, лёгкое движение камеры, редкие события без скримеров, сгенерированный звуковой дрон, canvas shader, hover-реакция и плавный переход в игру.
- Сложности, модификаторы, настройки графики и `user://where_he_keeps_you.cfg` оставлены через существующий GameState API. Внешние 3D/звуковые ресурсы не добавлялись; единственный внешний ресурс — Special Elite TTF с Apache 2.0 и вложенной лицензией.

- Follow-up after CI: add the supplied door to the scene before measuring its AABB; update regression tests to require one concave collision on the imported wall shell and forbid the obsolete box-wall layer.

- Spectator lockpicking: right-click hold/update теперь выполняется до spectator early-return; отмычка работает в обоих режимах одинаково.

- Display title uses the distressed Special Elite TTF from Google Fonts (Apache 2.0; license bundled beside the font). Russian UI remains on the system font for full Cyrillic coverage. The title has rare, very brief position glitches.

- The `fast_stalker` modifier is displayed as neutral «Ускоренное преследование» so the menu does not name the antagonist; the GameState key is unchanged.

- Final GitHub Actions run #391 (`48475913867`) passed: import, script/layout/collision validation, main menu startup, game scene startup, packaging and artifact upload. Manual visual gameplay testing was not performed.


## Loading and performance — v0.1.1.2
- Added a visible loading overlay with stage text and percentage.
- Heavy imported GLB and texture resources are requested through Godot's threaded resource loader; scene construction yields between major room-building stages.
- Full-release loading target: 5 seconds maximum. This is a target, not yet a measured result.
- Version format: game.chapter.room.patch. Current version: 0.1.1.2. Archive filename: Where He Keeps You v0.1.1.2.zip; project folder name remains Where_He_Keeps_You.

- Patch 0.1.1.2: updated the headless regression test to wait for the async gameplay loader, preventing false failures caused by inspecting the room before construction completed.


Godot 4.7.2 GitHub Actions run #396 (`48491297092`) PASSED on commit `8ee5ed0abe29eee6e2a683ed4e1c4c1fa3e12333`: resource import, regression validation, main-menu startup, gameplay-scene startup, packaging and upload. Artifact `16374238738` (262,026,701 bytes), SHA-256 `3262cd3adcafa170d882d048e206168fdfaec47edcfb1318846e087826cf5fd2`. Headless CI does not prove manual visual/gameplay behaviour or the 5-second target.


## 0.1.1.3 — Flashlight, supplied prison door, low-end optimization
- Flashlight visual moved to the left hand and rotated so its lens faces forward; spotlight remains view-aligned.
- Prison door switched to existing imported Dropbox asset `assets/imported_models/player_prison_door/player_prison_door.glb`.
- Ceiling receives plaster texture with triplanar mapping.
- Stalker navigation sampling reduced from 5,200 to 672 cells, path refresh slowed, movement acceleration and max slide iterations reduced.
- Persistent local resource/save caching is planned, not included in this patch.


## 0.1.1.3 — stability and presentation
- First-person flashlight shifted further left; beam origin follows the model position.
- Stalker navigation grid reduced to 18×16 cells (from 28×24), with larger 0.62 m cells and frame yields during grid construction.
- Wall-contact navigation refresh is throttled rather than forced every physics frame to prevent repeated direction changes.
- Ceiling plaster uses triplanar mapping again.
- Dropbox contains `/Where He Keeps You Models/player_prison_door.zip`; the runtime path already targets `assets/imported_models/player_prison_door/player_prison_door.glb`. The source archive's binary could not be inspected with the available Dropbox extraction interface, so no unsupported material repair was applied.
- Future install-time asset caching is planned; settings/saves remain in `user://`.


## Development update — v0.1.1.4
- Ordinary held items now sit on the right side of the first-person view; the flashlight remains on the left.
- Fixed the player prison door model transform by using positive X scale. The active door now receives the dedicated matte-material correction, retaining the original rust albedo while removing the metallic/normal response that rendered it black and disabling back-face culling.
- The small centre reticle and target ring use a dedicated always-processing CanvasLayer at layer 90, above the normal HUD and jumpscare layer.
- Replaced the imported 43k-vertex wall trimesh collision with six simple box colliders aligned to the wall boundaries and door aperture. This eliminates complex per-triangle collision along the player's wall path. The player retains a small safe margin; the high-cost triangle-mesh collision was the replaced snag source.
- Dropped props use thicker collision boxes and stronger continuous collision handling. Spawn/recovery positions are constrained to the room, bodies start above their landing surface, and a fall-through watchdog returns any escaped body to an upward-facing surface before freezing it.
- Regression coverage updated for hand side, door material/transform, persistent crosshair layer, box-only wall collision, and a deliberately out-of-room item drop.
- Version 0.1.1.4 = development / chapter 1 / room 1 / patch 4.
- Verification is pending until the new GitHub Actions run completes; no manual visual playthrough is claimed.


## Development update — v0.1.1.5
- Ordinary held items now sit on the right side of the view; only the flashlight remains on the left.
- The supplied prison door GLB uses its explicit rust albedo with a readable matte material; a textured emergency visual prevents an empty doorway if import fails.
- The white centre dot sits on an always-processing top CanvasLayer and no longer depends on a target being under the crosshair.
- Player wall clearance was improved: normal capsule radius is 0.32 m, slide iterations are capped at four, and wardrobe-exit paths now restore the same radius. Prompt ray checks are throttled; Stalker detour collision samples are reduced.
- Dropped-item collision boxes match their visible size. A watchdog uses the precomputed landing centre and excludes the item itself during floor-ray recovery.
- Headless regression checks cover the right-hand item/left-hand flashlight split, door albedo, permanent crosshair, wall sliding and dropped-item floor contact. GitHub Actions validation is pending; no manual visual playthrough is claimed.
- Version 0.1.1.5 = development / chapter 1 / room 1 / patch 5.

## 0.1.1.5 follow-up — dropped-item bounds

- Runtime drop recovery now uses a dedicated `dropped_item_physics` group to identify the exact new rigid body; safe landing raycasts only use the clamped room-space candidate, preventing an out-of-bounds target from becoming the landing position.


## Patch 0.1.1.6 — dropped-item recovery
- Recovery uses the safe landing point precomputed before the throw. If collision detection misses the floor, the item is returned to that exact floor/furniture position and frozen instead of being placed from a second raycast that can produce an incorrect position.
- This fixes the failure observed in the 0.1.1.5 regression run: intended target (4.45, 0.18, 0) but recovered body at (0, 0, 0).
- GitHub Actions validation is pending. Manual testing in Godot on the target laptop is still required.


## Patch 0.1.1.7 — rigid-body creation order
- Dropped-item rigid bodies are fully configured off-tree and enter the physics server at their final spawn transform. The settle monitor waits for the first physics frame before reading contact data, preventing stale origin contacts from freezing objects at world origin.
- The precomputed safe landing point remains the fallback if a body tunnels through or misses the intended surface.
- CI validation pending; manual gameplay test is still required.


## Patch 0.1.1.8 — wall contact, supplied door albedo and dropped-item stability

- Ordinary held items are positioned clearly on the right; the flashlight and beam remain on the left.
- The real imported prison-door GLB now binds its supplied rusty base-colour JPEG directly, rather than relying solely on the material reference returned by the GLB importer. The model remains the visible door.
- The permanent centre dot remains on its always-processing top CanvasLayer regardless of aim target.
- Player wall movement now allows eight slide iterations while retaining the approved 5 mm safe margin. The Stalker no longer pushes the player into wall corners; capture remains distance/attack driven.
- Dropped-item BoxShape margins are reduced to 5 mm for the thin lockpick/card shapes. The floor watchdog recovers on the first frame a body passes below its known landing surface or leaves room bounds. Settling/recovery freezes first, then clears velocities and sleeps the body.
- Added regression assertions for the explicit door texture, right-hand anchor, player/Stalker collision exception, crosshair persistence and safe dropped-item settling.
- GitHub Actions run #48518832211 PASSED on source commit 0c94f289cf67ef51e63dfec456231ffd1d2ac67b: Godot 4.7.2 resource import, regression validation, main-menu startup, gameplay-scene startup, packaging and artifact upload. Artifact 16390748346; 262,037,731 bytes; SHA-256 2b85e022b8e37bf5e5e92163541f255e1f8a83fddb9fd4d53009c98ca742193b. The downloaded ZIP passed integrity verification. No manual visual playthrough or device-specific performance test is claimed.


## Development update — v0.1.1.12
- Replaced the first-room cell-door visual with `assets/imported_models/first_room_door/first_room_door.glb`. Geometry inspection confirms a flat leaf without folded side edges; only the right-side handle/lock protrudes from the sheet.
- Preserved the door's existing 1.608241 m width, 2.58 m height, 10 mm side clearances, left hinge pivot, keyhole/lockpick and E interaction targets, and physical blocker.
- The GLB embeds 4K albedo, normal and metallic-roughness textures. Runtime material handling now retains the imported albedo/normal maps and forces matte non-metallic double-sided shading for GL Compatibility.
- Godot 4.7.2 CI run #48605610613 passed all automated steps: resource import, full regression validation, main-menu startup, gameplay-scene startup and ZIP packaging/upload. The Stalker test uses a small tolerance for float32 rounding; its physical dimensions and movement settings are unchanged. Manual in-game and target-hardware testing are not claimed.


## Development patch 0.1.1.14
- Stalker wall clearance: collision/navigation capsule radius increased to 0.44 m.
- Cell door fit: leaf width 1.736 m and height 2.596 m inside the existing 1.74 m × 2.60 m opening.
- Right-hand viewmodel anchor moved inward/upward to keep held items visible on screen.
- Wardrobe item drops start higher with stronger damping so they settle inside the cabinet; Stalker waits 0.70 s after opening the wardrobe to inspect the noise source.
- Regression validator updated. Godot 4.7.2 CI pending; manual playthrough and target-hardware testing not performed.
