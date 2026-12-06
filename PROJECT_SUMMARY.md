# PROJECT SUMMARY — Where He Keeps You

## Identity
- Название: **Where He Keeps You**.
- GitHub: https://github.com/idzelenski/wherehekeepsyou
- Engine: Godot 4.7 / GDScript; GL Compatibility renderer.
- Target hardware: integrated Radeon Vega 8; keep geometry, textures and lighting efficient.
- Language: Russian UI.

## Current development slice
The active game map is deliberately reduced to **one playable prison cell**. No previous house, corridor, upper floor, basement, attic, archive, kitchen, or exterior geometry is instantiated or retained as active map-generation code.

The cell contains:
- A single bed, using a CC0 Kenney GLB with worn mattress/pillow details.
- A dirty toilet and a sink, using CC0 Kenney GLBs.
- A custom functional wardrobe: E opens it, the player steps inside, the door closes, and three narrow viewing slits remain. The player can leave with E. The Stalker opens the wardrobe only if it saw the player enter; otherwise it does not search that wardrobe.
- A four-drawer cabinet. Drawers open individually with E. Exactly one randomly selected drawer contains the lockpick per run.
- A locked prison door with a small keyhole. The player must hold the lockpick and aim precisely at the keyhole while holding right mouse for 1.65 seconds. Releasing the button or moving the aim away cancels the attempt.
- Dirty plaster wall texture, worn concrete floor texture, damp grime, localized blood stains, floor debris, stained bedding and a weak caged ceiling light. Environment textures are CC0 ambientCG assets.
- The Blind Stalker character from vinish.dev (CC BY 4.0), with its supplied animation clips.

## Controls
- WASD — movement; mouse — look.
- Shift — sprint; Ctrl — crouch.
- X — flashlight on/off.
- F — temporary spectator free-fly mode. WASD + mouse to fly; Space/Ctrl vertical movement.
- E — open/close wardrobe; open drawers; leave wardrobe.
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
- Door lockpicking is bound to the exact keyhole Area3D, not the door panel or doorway.
- Four drawer interactions are independent; one random drawer spawns the lockpick.
- Wardrobe entry stores whether the Stalker had line of sight at that moment; only a witnessed entry can be discovered.
- Automated Godot 4.7.2 CI imports assets, loads scripts, starts menu/game scenes, validates the room layout and packages the project.

## Asset licensing
- Kenney Furniture Kit bed, toilet and bathroom sink: CC0 1.0, no attribution required.
- ambientCG Plaster007, Concrete021, WoodFloor003, Concrete036 and Fabric022: CC0 1.0.
- Blind Stalker by vinish.dev: CC BY 4.0; attribution recorded in ASSET_CREDITS.md.
- Quaternius and earlier furniture assets remain in the repository but are not used by the current one-room scene.

## Next priorities
1. Verify the cell's actual proportions, prop scale, door/keyhole alignment and hiding animation in-game.
2. Refine the Stalker's approach, wardrobe investigation and room patrol.
3. Improve the prison furniture and grime decals without expanding the map.
4. Only after this room is approved, design and build the next room as a separate stage.

## Working constraints
- Use free/open-source assets and remain within free tooling.
- Preserve the one-room scope until the user approves the next room.
- Do not reintroduce previous map sections.
- Verify Godot 4.7.2 CI and provide a complete ZIP with the `Where_He_Keeps_You/` project folder directly inside it; never nest one ZIP inside another.
- At the end of each development update, update CHANGELOG.md and this file.
