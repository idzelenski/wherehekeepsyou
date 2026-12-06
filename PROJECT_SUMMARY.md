# PROJECT SUMMARY — Where He Keeps You

## Identity
- Название: **Where He Keeps You**.
- GitHub: `https://github.com/idzelenski/wherehekeepsyou`.
- Engine: Godot 4.7, GDScript.
- Renderer: GL Compatibility для более широкой совместимости со слабыми GPU.
- Visual target: единый мрачный low-poly horror — приглушённые материалы, простые геометрические формы и согласованный уровень детализации окружения и персонажей.
- Target hardware: старый Honor MagicBook с интегрированной Radeon Vega 8; ориентир около 60 FPS, но производительность не подтверждена реальными замерами.

## Game concept
Single-player survival horror от первого лица. Игрок исследует заброшенный загородный комплекс, решает цепочки предметных головоломок и скрывается от Смотрителя. Позднее планируется кооператив на двух игроков, дополнительные зоны, второй антагонист в отдельной зоне и несколько концовок.

## Current implementation
- The playable map includes the entrance hall, study, dining room, kitchen, archive, isolation cells and a new connected east wing. The east wing is arranged around a long corridor with branching rooms, rather than a chain of room-to-room connections. It adds an upper level with bedrooms, bathroom and locked room; a basement with generator, boiler, workshop and archive rooms; and an attic. Wide stair ramps connect the levels, with floor openings around the stairwells. The study has a working door, a desk/chair arrangement, bookcase, portraits, worn rug and blood stains. The dining room connects to the foyer and kitchen through working doors and uses a table, four chairs and wall sideboard; the kitchen has counters, island, fridge, stove and sink. The entrance hall has a runner, bench, console, wall portraits and localized stains; the lobby and archive have worn carpets and framed portraits, and the archive and one isolation cell contain localized blood traces; the exterior door opens onto an actual porch and path instead of empty space. The isolation block has three cell rooms and working cell doors.\n- The player now starts in the entrance hall, which connects to the original lobby through the vestibule door and to the study through a second interior door. The Stalker navigation grid now extends south far enough to pathfind into the entrance hall and study.
- The Stalker uses the ready-made Blind Stalker model (vinish.dev, CC BY 4.0) with its supplied Idle, Walk, Run, Attack, Roar and Die animations; attribution is listed in `ASSET_CREDITS.md`.
- Dropped and replaced held items use rigid-body physics from hand height. Rotation is locked during the short throw/settle phase, continuous collision detection is enabled, and the player/Stalker are excluded from dropped-item collisions to prevent jitter when an object spawns near the hand. Low-bounce materials and item-specific colliders remain in use. The one-item hand slot remains in place, including for keys.
- Doors use offset hinge pivots and AnimatableBody3D bodies synchronized with physics; their visible mesh and physical blocker rotate together around the side edge. Door swings are eased over 0.72 seconds; interaction is locked while a door is moving.
- Door blockers are padded across the full wall thickness and opening width; static wall collision is slightly larger than the render mesh, and the player capsule uses a larger safe margin to avoid clipping.
- Opening a door no longer disables its collider: the AnimatableBody3D leaf swings out of the doorway but remains a solid obstacle at its new position.
- Door interaction hitboxes are attached directly to the door leaf and closely match the visible panel, not the doorway opening.
- The central corridor is wider; adjoining walls and doors are aligned to the new width, and the corridor cabinet is moved out of the walking line.
- Interaction ray has a short, accurately aligned range, works from inside nearby collision Areas, and uses tighter item/fuse box/hiding spot hitboxes.
- Reticle has a white center dot plus a visibly larger bright-green outline ring while a valid interactable is targeted.
- Stalker uses a physics-tested A* grid around solid obstacles and rebuilds it after a door opens or closes. It can open unlocked doors itself, pauses for approximately 0.88 seconds while a door swings, and then resumes its route; doors requiring keys remain inaccessible until unlocked by the player. AStar path points are aligned to sampled cell centers, obstacle checks use the Stalker's body clearance, and unlocked door bodies are excluded from the navigation obstacle field so the Stalker can approach and operate them. Its visual is the ready-made Blind Stalker GLB by vinish.dev (CC BY 4.0), with imported Idle, Walk, Run, Attack, Roar and Die clips; patrol and chase states use its imported movement animations.
- Stalker movement now accelerates/decelerates smoothly and turns gradually; standard difficulty speed and sight range are reduced.
- When the Stalker loses line of sight, it searches the last known player position for a short time rather than following the player through walls.
- Small centered aiming dot; turns mint when the camera ray targets an interactable and is hidden while the player is inside a hiding spot.
- Contextual on-screen E prompts for items, locked/open doors, the fuse box, hiding spots and the exit.
- The E key and the prompt use the same camera ray result so the indicator matches the object that will receive the interaction.
- Item placement now selects among 81 curated layouts (three locations for each of the key, main fuse, archive pass and archive fuse); each location is validated against the access dependency chain. Initial collectibles and dropped items use downward physics rays to snap to a valid floor/table surface, rejecting overhead surfaces above the item's hand/spawn height and using a floor-level fallback instead of preserving stale height values.
- The player can hold exactly one item. Picking up another item drops the previous item into the world; Q drops the held item manually. A visible first-person model for each item type scales in/out on pickup/drop and bobs slightly with movement; it hides while the player is concealed. Dropped items can be collected again and their impact sound can attract the Stalker.
- A new optional archive wing connects to the west side of the corridor. The archive pass opens its entrance; a backup fuse found inside opens the inner vault, where the player can collect case file No. 17.
- Stalker now investigates player movement noises: sprinting has the largest hearing radius, walking is moderate and crouch-walking is quiet.
- Stalker visibility-check locals are explicitly typed (`Vector3` / `float`) to avoid Godot 4.7 parser inference errors when the target is dynamically typed.
- Главное меню с выбором сложности и дополнительными усложнениями.
- Графические настройки: качество, разрешение, полноэкранный режим, VSync.
- Одиночный режим; кооператив явно отмечен как следующий этап и пока отключён.
- Первый игровой участок из процедурной геометрии.
- WASD, мышь, бег, приседание, фонарик (X), взаимодействие; F temporarily toggles free-fly spectator mode (WASD + mouse, Space/Ctrl vertical movement).
- Инвентарь ключа и предохранителя.
- Цепочка: ключ → кладовая → предохранитель → щиток → выход.
- Укрытие в технической комнате.
- Смотритель: патруль, обнаружение по направлению взгляда, реакция на бег поблизости, преследование и поимка.
- Пауза, перезапуск, возврат в меню, экран победы/поражения.

## Map and story scope
- The current playable scene is still an early greybox gameplay slice, now expanded with the entrance hall, study, porch, archive and isolation wing; it is not yet the complete country house or campaign.
- It is not the final map and does not represent the full story. The planned full location remains the abandoned country complex with the main house and multiple distinct areas; the planned campaign includes additional puzzle chains, the isolated wing/second threat and multiple endings.
- The full layout, art, second zone, story reveals, co-op and endings are not yet built.

## Known limitations / not yet implemented
- Automated headless validation on Godot 4.7.2 passed: all six GDScript files loaded, the main menu started, and the gameplay scene started. The project still needs visual/input testing on the user's Windows PC.
- No multiplayer/networking yet.
- Dropped items now use rigid-body physics with low-bounce materials and item-specific collision shapes; the key's flat profile and angular damping prevent tip-balancing.
- The environment still uses a greybox structure with imported furniture props; final surface textures are intentionally deferred until the later art pass; the new isolation block is an early playable expansion, not the finished facility. The exterior approach ground is lowered beneath the walkway to prevent coplanar floor overlap; the dining sideboard and kitchen island are placed clear of the kitchen doorway.
- The Blind Stalker is a detailed pre-made imported character, but its proportions, facing and perceived scariness still need final visual tuning in the actual game.
- Voice acting, music and a full set of environmental/interaction sound effects are not yet integrated.
- Stalker navigation uses a coarse grid with automated checks for routing around a solid obstacle and moving through unlocked doors; tight corners and more complex furniture clusters still need hands-on playtesting.
- The current main and archive item chains use 81 curated, dependency-validated layouts; any future zones will need their own spawn catalogue and access validation.
- Of the optional modifiers, dark night, faster Stalker, no-hints display, locked hiding and one-life retry lock currently have effects; fewer items, random traps and time limit are menu placeholders for a later pass.
- No save/load, full campaign, or final endings yet.

## Next priorities
1. Extend the corridor-based layout into the remaining west and central parts of the house; refine stairwell transitions and test the Stalker's multi-floor navigation.
2. Add environmental ambience and sounds for doors, footsteps, item throws and interactions.
3. Tune the imported Blind Stalker model scale, facing, animations and attack after visual testing on Windows.
4. Finish remaining difficulty modifiers and improve Stalker search behavior.
5. Add co-op for two players, capture/rescue flow and cooperative interactions.
6. Add several endings and campaign progression.

- The downloadable GitHub Actions artifact must contain the `Where_He_Keeps_You/` project folder directly at its root, with the project files inside it; do not upload a pre-zipped project that creates a ZIP inside the artifact ZIP.
- Build geometry and gameplay first; defer full texture work until a later art pass.

## Working constraints
- Keep the project inside free/open-source tooling; avoid paid dependencies/assets.
- Preserve working systems when adding new features.
- Verify syntax and execution before claiming a successful test. Godot 4.7.2 headless checks are automated in GitHub Actions; visual performance on the target laptop is not yet measured.
- At the end of each development update, keep `CHANGELOG.md` and this file current and provide a complete ZIP matching the latest GitHub commit.
