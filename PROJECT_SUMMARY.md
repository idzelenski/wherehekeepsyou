# PROJECT SUMMARY — Where He Keeps You

## Identity
- Название: **Where He Keeps You**.
- GitHub: https://github.com/idzelenski/wherehekeepsyou
- Engine: Godot 4.7 / GDScript; GL Compatibility renderer.
- Target hardware: integrated Radeon Vega 8; keep models, textures and lighting efficient.
- Language: Russian UI.

## Current development slice
The active map is **one prison cell only**. No previous house, corridor, upper floor, basement, attic, archive, kitchen, or exterior areas are instantiated.

The cell now uses imported, licensed assets for visible walls, the steel door, furniture and horror details:
- Imported Vinish.dev cell-block wall sections with separate wall collision volumes.
- Imported Kenney single bed (only one bed in the scene) with a fitted floor-standing collision volume.
- One imported steel toilet/sink combination, placed clear of the walls and with a fitted collision volume.
- Imported CC0 three-door wardrobe. The center door is hinged on an AnimatableBody3D and remains physically solid while it swings. The player opens the door, walks inside, then aims at the door and presses E to close it and hide. To leave, aim at the same leaf and press E to open it. The center panel is replaced with an imported CC0 louvered utility-door leaf. Its angled blades form a real 12 cm through-opening centered at 1.62 m, aligned with the player camera; the collision volume continues to block the door leaf itself.
- Imported CC0 TIER 65 drawer chest. Four of its five imported drawer assemblies are active; each group of component meshes moves together as one drawer. E toggles each drawer open/closed. Exactly one of the four active drawers randomly contains the lockpick each run.
- Imported Vinish.dev steel cell door with solid moving-door collision and collision-only door jambs. A broad E target prompts on the door; pressing E while locked only rattles it. The exact keyhole target is separate.
- Holding right mouse while precisely aiming at the keyhole with the lockpick draws a circular progress arc around the reticle. Completing the hold unlocks the door but does not open it or disable its collision. E then opens and closes the door without needing another lockpick.
- External CC0 transparent blood-pool decal, eye-level louver PBR texture, ambientCG plaster/concrete/wood/fabric textures, and an imported haunted portrait.
- The Blind Stalker character from vinish.dev (CC BY 4.0), with its supplied animation clips.

## Controls
- WASD — movement; mouse — look.
- Shift — sprint; Ctrl — crouch.
- X — flashlight on/off.
- F — temporary spectator free-fly mode. WASD + mouse to fly; Space/Ctrl vertical movement.
- E — open/close wardrobe; close/open drawers; open/close unlocked cell door.
- Hold right mouse while precisely aiming at the keyhole with the lockpick — pick the lock.
- Esc — pause.

## Spectator guarantees
- Player collision layer and mask are disabled, and the player body collider is disabled.
- The Stalker does not see, chase, hear, collide with, or capture the spectator player.
- Entering spectator mode resets an active chase and suppresses player movement/drop noise.

## Technical implementation
- First-person CharacterBody3D controller, one-item hand slot, flashlight and temporary spectator free-fly.
- Stalker uses its imported animated model, physics collision and A* navigation.
- Interactions use short camera raycasts against dedicated Area3D targets.
- Lockpicking target is an exact keyhole Area3D. A separate door-panel Area3D handles E prompts and open/close interaction.
- Door leaf, door jambs, wardrobe shell, hinged wardrobe leaf, bed, toilet/sink and drawer chest have physical collision.
- Four independent drawer interaction Areas are attached to the imported chest's actual drawer mesh groups; one random drawer spawns the lockpick once.
- Wardrobe entry stores whether the Stalker saw the player pass through its entry trigger; only witnessed entry can be discovered.
- Automated Godot 4.7.2 CI imports models and textures, loads scripts, starts menu/game scenes, validates room layout/interactions/collision and packages the project.

## Asset licensing
- Kenney Furniture Kit bed and lamps: CC0 1.0.
- InnerScene wardrobe, TIER 65 chest and louvered utility door: CC0 1.0.
- Vinish.dev prison kit walls, cell door, toilet/sink and haunted portrait: CC BY 4.0; attribution recorded in ASSET_CREDITS.md.
- Free Game 3D Assets blood decal: CC0 1.0.
- ambientCG Plaster007, Concrete021, WoodFloor003, Concrete036 and Fabric022: CC0 1.0.
- Blind Stalker by vinish.dev: CC BY 4.0.
- Quaternius and earlier models remain in the repository but are not used in the active one-room cell.

## Next priorities
1. Inspect runtime alignment of the imported model meshes and their collision shapes in the actual game window.
2. Refine the Stalker's approach and wardrobe investigation without changing the one-room scope.
3. Only after this room is approved, design and build the next room as a separate stage.

## Working constraints
- Use free/open-source assets; no paid resources.
- Do not create or paint replacement textures. Use externally sourced licensed textures/models/decals only.
- Preserve the one-room scope until the user approves the next room.
- Do not reintroduce previous map sections.
- Verify Godot 4.7.2 CI and provide a complete ZIP with the `Where_He_Keeps_You/` project folder directly inside it; never nest one ZIP inside another.
- At the end of each development update, update CHANGELOG.md and this file.
