## Current release — v0.1.35 (2026-12-08)

**Authoritative project archive:** `Where-He-Keeps-You-Godot-0.1.35-rebuilt.zip`  
**SHA-256 of this session's rebuilt archive:** `9a03a3387ceaefe5af73a4c42df0f629711e8b58da0ef7adf68824da632d426c`  
**Incremental patch:** `PATCHES/0.1.35.patch` (0.1.34 → 0.1.35)

The 0.1.35 changes are restored in the rebuilt archive: accepted 0.1.30 positive-X prison-door transform with right-side keyhole and matching north-wall edges; broad-wall/ceiling plaster normal maps disabled and triplanar frequency reduced; wardrobe leaf opens to 90° and can be closed from outside; machete is seated at palm height, explicitly bound to the RightHand bone index, raised and shortened; regression checks cover these behaviors.

**Archive hash note:** the earlier release note supplied in chat named SHA-256 `82c6c9b25cf08cfc113b24cebc8d6e8290a45eca40972853f3e769c2c21718cc`. That exact ZIP was not present in this session, so it could not be re-verified or reproduced byte-for-byte. The rebuilt ZIP linked in this conversation has the SHA-256 above. Do not treat the two hashes as interchangeable.

**GitHub synchronization status:** `main` contains the 0.1.35 incremental patch and release note. The archive is the authoritative full project snapshot; do not infer that every binary asset in the archive is mirrored by the older repository tree. Always inspect this summary and the latest archive before reporting the current version.

# PROJECT SUMMARY — Where He Keeps You

## Identity
- Название: **Where He Keeps You**.
- GitHub: https://github.com/idzelenski/wherehekeepsyou
- Engine: Godot 4.7 / GDScript; GL Compatibility renderer.
- Target hardware: integrated Radeon Vega 8; keep models, textures and lighting efficient.
- Language: Russian UI.

## Incoming user-supplied models — staged, not yet integrated
- Source: user-provided Hunyuan3D ZIP archives, recovered from Dropbox via a temporary GitHub Actions artifact and extracted locally.
- Seven archives contain 13 GLB assets: antagonist; prison bed; toilet; sink; wardrobe body and separate door; cabinet body and six separate drawers; lockpick.
- GLB files contain embedded image textures. No new or painted textures were created.
- The antagonist asset is currently static: one mesh, no skin/skeleton and no animation clips. It must be rigged and animated before being used as the moving enemy.
- These source files are staged for integration; the active cell still uses its existing assets until scale, orientation, collisions, door pivot and rigging are validated.

## Current supplied assets — v0.1.24
- The active cell uses the user's supplied bed, toilet, sink, wardrobe body/door, six drawer instances, lockpick and antagonist model.
- The wardrobe is hollow, with one side-hinged door and three horizontal eye slits. Hidden-player movement, mouse look and flashlight remain enabled.
- The antagonist source had no rig; a 17-joint skin and Idle/Walk/Run/Attack clips were added to its GLB.
- The exit door is scaled to stay under the 2.60 m opening. Furniture collision and placement checks use the imported model bounds.
- Six independent drawers are created from one shared source mesh; exactly one contains the lockpick.

## Current development slice
The active map is **one prison cell only**. No previous house, corridor, upper floor, basement, attic, archive, kitchen, or exterior areas are instantiated.

### Cell architecture and atmosphere
- The imported Vinish.dev steel exit door has a fitted physical leaf and jambs. The adjacent north-wall plaster panels overlap its frame bounds slightly, eliminating visible daylight gaps.
- There is exactly one barred window, on the wall opposite the exit. Other wall faces use externally sourced ambientCG plaster/concrete textures.
- Ambient light is deliberately low; a weak central fixture and very weak local wall lights retain enough visibility without washing out the room. The transparent blood-pool decal is tinted deep red/near-black.
- Furniture is pressed close to the side walls while retaining a small clearance from wall collision; no large model is embedded in the wall.

### Furniture and interaction
- **Bed:** one imported Kenney bed. Its floor-standing collision box is calculated from the combined AABB of all imported bed meshes (frame, mattress and pillow) rather than guessed dimensions.
- **Toilet and sink:** separate imported Kenney models, on different sections of the east wall, with a visible gap and independent collision volumes.
- **Wardrobe:** imported antique Grab3D two-door wardrobe, CC0 1.0, with its worn finish and cobweb. Each of the two original leaves is independently hinged on an AnimatableBody3D and has its own fitted solid collision. The right-hand leaf is checked by a physical ray test.
  - E on the aimed wardrobe opens both leaves first. The player's capsule narrows before entry; the player then physically walks through the opening.
  - The player remains movable while hidden; their body remains physical. Aimed E from inside only opens the doors and does not teleport or push the player forward. The player exits by walking.
  - The Stalker opens the wardrobe only if it witnessed the player enter; otherwise it does not search that wardrobe.
- **Drawer chest:** imported CC0 TIER 65 chest. Four of its five imported drawer assemblies are active. Each drawer has its own physics body, moving component group and narrow ray-interaction Area3D. A point query must resolve to exactly one drawer. One randomly selected drawer contains the lockpick each run.
- **Blood and wall details:** externally sourced, licensed textures/decals and imported portrait only. No custom-painted or generated textures.

### Exit-door lock
- The broad door-panel E target gives a locked-door rattle before lockpicking. A separate exact keyhole target handles the lock.
- Holding right mouse while precisely aiming at the keyhole with the lockpick draws a circular progress arc around the reticle.
- Completing the hold unlocks the door but does not open it or disable its collision. E then opens and closes the door without needing another lockpick.

## Controls
- WASD — movement; mouse — look.
- Shift — sprint; Ctrl — crouch.
- X — flashlight on/off.
- F — temporary spectator free-fly mode. WASD + mouse to fly; Space/Ctrl vertical movement.
- E — open/close wardrobe; open/close drawers; open/close unlocked cell door.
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
- Door leaf, door jambs, both wardrobe leaves, wardrobe shell, bed, toilet, sink and drawer assemblies have physical collision.
- Four independent drawer interaction Areas are attached to the imported chest's actual drawer mesh groups; one random drawer spawns the lockpick once.
- Automated Godot 4.7.2 CI imports models and textures, loads scripts, starts menu/game scenes, validates the room layout, wall seams, furniture bounds, individual drawer aim targets, wardrobe entry/movement/exit and all related collisions before packaging the project.

## Asset licensing
- Grab3D Old Wardrobe: CC0 1.0.
- Kenney Furniture Kit bed, toilet and bathroom sink: CC0 1.0.
- InnerScene TIER 65 drawer chest: CC0 1.0.
- Vinish.dev prison wall, steel door, haunted portrait and Blind Stalker: CC BY 4.0; attribution recorded in ASSET_CREDITS.md.
- ambientCG surface textures and Free Game 3D Assets blood decal: CC0 1.0.
- Older wardrobe/louver models remain as legacy files but are not instantiated in the active cell.

## Next priorities
1. Inspect runtime prop scale and the room's horror lighting in the actual game window.
2. Refine the Stalker's approach and wardrobe investigation without changing the one-room scope.
3. Only after this room is approved, design and build the next room as a separate stage.

## Working constraints
- Use free/open-source assets; no paid resources.
- Do not create or paint replacement textures. Use externally sourced licensed textures/models/decals only.
- Preserve the one-room scope until the user approves the next room.
- Do not reintroduce previous map sections.
- Verify Godot 4.7.2 CI and provide a complete ZIP with the `Where_He_Keeps_You/` project folder directly inside it; never nest one ZIP inside another.
- At the end of each development update, update CHANGELOG.md and this file.
