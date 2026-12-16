# CLAUDE.md — Lift

**Lift** is a first-person co-op crew sim aboard a full-scale dieselpunk war zeppelin, built in **Godot 4.7.2-stable** (installed at `C:/Users/smdri/Downloads/Godot_v4.7.2-stable_win64.exe/`; use the `_console.exe` there for CLI runs). Art is built in **Blender** through Blender MCP.

## Read first
- `DESIGN.md`: what the game is. It's the source of truth for design.
- `IMPLEMENTATION.md`: architecture, systems, pipeline, milestones and conventions. It's the source of truth for how we build.
- `zeppelin-blender-brief.md`: modelling brief for every space on the ship. Read it before any Blender work.
- `refs/`: reference images (Graf Zeppelin plan, Shenandoah cutaway, bridge, comms, engine gondola, keel catwalk, guns, rain on glass).
- `zeppelin-crew-concept.md` is the original brainstorm and is superseded. Don't take decisions from it.

## Status tags
Docs mark items **[Decided]**, **[Proposed]** or **[Open]**.
- Never change a [Decided] item without the user saying so.
- [Proposed] items are the working plan. Tell the user if you deviate from one.
- Ask before building anything that depends on an [Open] item.
- When the user makes a decision, update the relevant doc in the same change.

## Key decisions (summary)
- **Scale:** LZ 127 Graf Zeppelin's size and hull shape: 236.6 m long, 30.5 m in diameter (`refs/graf-zeppelin-plan.webp`). You can't climb girders; movement is on walkways, ladders and floors only.
- **Control car:** front gondola. The bridge is forward, with nav/comms in a separate room aft of it in the same gondola.
- **Chin turret:** pokes out of the keel forward of and above the control car.
- **Engine gondolas:** four, two per side. Each has two engines either side of a centre aisle, and a gun inside firing from an open side window.
- **Gas-cell access:** ladders at every frame ring from the keel to a dorsal catwalk inside the envelope. The dorsal catwalk leads forward to the observation point and dorsal gun. Holes are patched from the keel, the ladders or the dorsal catwalk.
- **Gun gondolas:** none. Dedicated gun gondolas are deprecated.
- **Bomb bay:** a room in the keel (not a gondola). Its doors open in the hull underside.
- **Combat:** the first milestone is anti-aircraft, using **physics ballistics**: simulated projectiles, leading, bullet drop, and ship velocity inherited by the bullets. Airship vs. airship comes later.
- **Multiplayer:** solo play has AI crew and the player is effectively captain. In co-op, players and AI mix and there's no designated captain.
- **Engine telegraphs:** an engine only follows the bridge's orders if someone is crewing its gondola.
- **AI crew (M4):** a waypoint nav graph (not a navmesh), host-simulated bots holding stations as occupant `-bot_id`, orders from the comms panel in nav/comms. The stand-ins are gone.
- **Death:** bots die permanently. Players respawn on the central keel, amidships.
- **Campaign (M6):** missions are `LevelList` in order; winning one opens the next, a loss costs nothing, won ones can be replayed. The host's save (`GameState`, `user://campaign.json`) decides. Between sorties you're at the inter-mission screen: the ship moored to a mast on a sky island (`scenes/menu/mooring.tscn`) behind the mission menu and debrief (DESIGN.md §9, IMPLEMENTATION.md §16).
- **Architecture:** the **ship-fixed reference frame**, to be validated in M0. The ship interior stays at the origin and the world moves around it (`IMPLEMENTATION.md` §3.1).

## Repo layout
- `game/`: the Godot project.
- `blender/scripts/`: Blender build scripts.
- `refs/`: reference images.
- Docs are at the root.

Full layout: `IMPLEMENTATION.md` §2.

## Code conventions
- Typed GDScript throughout.
- Naming: `snake_case` for files, functions and variables; `PascalCase` for classes and nodes.
- Gameplay numbers go in `Resource` data files, never hardcoded.
- Simulation logic (`game/scripts/sim/`) stays free of Node dependencies and has unit tests in `game/tests/` (`test_*.gd`, extending `TestCase`).
- Units are SI internally: meters, kilograms, seconds, radians.
- Build everything networked. Solo play is a host with no peers. Never add a separate single-player path.

## Blender work (via Blender MCP)
- Start each session with `get_addon_status` and `get_scene_info`.
- Models must fit the playable layout: walkable surfaces, ladders and the nav graph follow `ship_greybox.gd` / `ship_dims.gd`, and the collision boxes in `ship.tscn` were placed from them. The dimensions table and coordinate mapping are in `zeppelin-blender-brief.md`; the rule is in `IMPLEMENTATION.md` §5.3.
- The ship is a real scene, `game/scenes/ship/ship.tscn`, and every part of it lives there, not in code: the art, the stations (instances of `game/scenes/stations/`), bomb bay, keel props, fins and control surfaces, lamps (`lamp.tscn`), engine fire effects, collision boxes and ladders (`IMPLEMENTATION.md` §5.3). A scene shows a mesh out of a glb with an `ArtPart` (`source` + `part`). `ShipGreybox` only computes the layout: if you move collision or a ladder in the editor, change its constant to match. Tune the lighting in the editor with `game/scenes/ship/ship_preview.tscn` and the Resources in `game/assets/data/`.
- Materials come from `blender/scripts/materials.py`. Each glb is prepared at import by `game/scripts/editor/ship_art_import.gd`; after re-exporting, run `--import`.
- Each build script's `--export` saves `blender/<asset>.blend`; `build_ship_assembly.py` links them into `blender/ship.blend`.
- The world round the ship is a level scene, `game/scenes/levels/halvard_raid.tscn` (`island_strike.tscn` is the old short one): the ship (at `ShipStart`, with every part open in the level's tree), time of day, sun, environment, fog floor, wind, islands (from `scenes/levels/parts/`), targets, airfields and fighter waves are nodes there; tune lighting by opening it in the editor (`IMPLEMENTATION.md` §15, levels; navigation and wind). The objective is 40 km out of sight, found with the chart table. Bombing every required target wins; losing the ship in the fog loses.
- Run `git lfs install` once before committing the first `.blend` (`.gitattributes` already routes `*.blend` and `*.glb` through LFS).
- Build with idempotent Python scripts saved in `blender/scripts/build_<asset>.py`, or with Geometry Nodes. Avoid one-off manual edits. If you prototype code through `execute_blender_code`, save the final version to the repo.
- Make modular kits, grey-box at the correct scale first, and work in meters.
- Use `look` often to check your work visually.
- Glass goes on separate `*_glass` meshes with material `M_Glass`, for the rain shader.
- Add marker empties for gameplay points: `STATION_<type>_<id>`, `LADDER_<id>`, `SPAWN_<id>`, `HITBOX_<component>_<id>`.
- Export glTF to `game/assets/models/`. Blender axes are forward = +Y, up = +Z.
- In bpy scripts, look up shader nodes by type, not name. Put material colors on the shader node inputs.
- Don't use `generate_3d`, `generate_image` or `generate_video` unless the user asks. They cost money or credits.

## Running things
Godot is the `_console.exe` in the install folder above. Run these from the repo root. Full list: `IMPLEMENTATION.md` §9 to §12.
- Tests: `<godot> --headless --path game -s res://tests/run_tests.gd`. They must pass before committing.
- After adding or renaming a `class_name`, rescan first: `<godot> --headless --path game --import`.
- Write the art layout with `--dump-layout` (then rerun the `blender/scripts/build_*.py` that use it). For a close-up anywhere, use the free camera: `-- --solo --camera-at=x,y,z --camera-look=x,y,z --autotest-shot=<png>` (ship space). Check visually with `-- --solo --view=<bridge|bridge_stbd|bridge_port|catwalk_N|nav|nav_aft|nav_port|nav_stbd|ladder|keel_aft|keel_mid|turret|gondola_N|gondola_walk_N|top_ladder|nose_ladder|tail_ladder|ladder_base|turret_ladder|dorsal|dorsal_gun|dorsal_gun_ladder|nose_walk|tail_walk|quarters|ballast_fwd|bomb_bay|bomb_bay_port|bomb_panel|bombsight|side_catwalk|side_gangway|nose_turret|tail_turret> --autotest-shot=<scratchpad png>`, then view the PNG.
- Check gunnery with `--solo --station=ChinTurret --autogun --autotest-gunnery=90` and the bridge with `--solo --autotest-bridge`.
- Check buoyancy, damage and the fog floor with `--solo --no-enemies --autotest-buoyancy`, `--solo --no-enemies --no-crew --autotest-damage` and `--solo --start-altitude=40 --fog-countdown=10 --autotest-fog`.
- Check crew and gondolas with `--solo --no-enemies --autotest-crew`, `--solo --no-enemies --autotest-gondola` and `--solo --no-enemies --autotest-gondola-crew` (AI gondola crew switching between gun, telegraph and repairs), engine damage with `--solo --no-enemies --autotest-engine`, turrets with `--solo --no-enemies --autotest-jam` and `--autotest-turret`, holes on cell faces and tops with `--solo --no-enemies --autotest-holes`, control surfaces with `--solo --no-enemies --no-crew --autotest-controls`, and trim with `--solo --no-enemies --autotest-trim`.
- Check AI crew with `--solo --no-enemies --autotest-nav`, `--autotest-comms`, `--autotest-dc`, `--autotest-botdeath`, `--autotest-helm`, and `--solo --no-enemies --no-crew --autotest-walk`. `--autotest-damage` also needs `--no-crew` (the riggers would patch its holes). `--no-crew` starts with no AI aboard.
- Check the bomb bay with `--solo --no-enemies --no-crew --autotest-bombs`, the bombsight with `--autotest-bombsight` (add `--debug-over-island` to drop onto an island) and target rings with `--autotest-target`, all with `--no-crew` (the AI aimer works the doors). Check the AI bomb aimer with `--solo --no-enemies --autotest-aimer`. `--camera=bay --debug-bay-doors` looks up at the open doors; `--debug-drop` (with `--debug-over-island`) drops a stick to watch fall and burst; `--camera=car` looks at the control car. `--camera=dorsal` looks down on the dorsal gun position; `--camera=nose` and `--camera=tail` look at the end turrets.
- Check differential thrust with `--solo --no-enemies --autotest-pivot`, and walking the dorsal catwalk with `--solo --no-enemies --no-crew --autotest-dorsal`.
- Check the chart table and wind with `--solo --no-enemies --autotest-chart` (add `--chart-shot=<scratchpad png>` to see the sheet; `--station=ChartTable` looks at it), and the airfields with `--solo --autotest-bases`.
- See a riddled envelope with `-- --solo --no-enemies --debug-bullet-holes=700` (bullet holes in the cover; cosmetic only).
- Watch a whole day's lighting in about four minutes with `-- --solo --no-enemies --level=day_cycle_test` (`--level=<name>` loads `game/scenes/levels/<name>.tscn`).
- Watch a mission's time of day and weather change with `-- --solo --no-enemies --sky-speed=30` (the levels' `TimeOfDay` nodes hold the rate and the weather limits).
- In-game debug keys: F1 turns enemy fighters on/off (host), F2 is an outside orbit camera (mouse orbits, wheel zooms), F3 hides the HUD. Keys still work a station from the orbit view. `--debug-orbit` starts in the orbit view. Check them with `--solo --autotest-debug`.
- Export a Windows build with `<godot> --headless --path game --export-release "Windows Desktop" ../build/windows/Lift.exe` (preset in `game/export_presets.cfg`; `build/` is git-ignored). Ship `Lift.exe` and `Lift.pck` together; host and joiners must run the same build.
- Export a Mac build with `<godot> --headless --path game --export-release "macOS" ../build/Lift-mac.zip`: a universal (Intel and Apple Silicon) `Lift.app`, ad-hoc signed and not notarized, so the first launch needs right-click > Open (or `xattr -cr Lift.app`). Apple Silicon needs ASTC textures, so the project imports them too (`import_etc2_astc`). Windows and Mac builds made from the same commit play together.
- Check the campaign with `-- --campaign-save=<scratchpad json> --no-enemies --autotest-campaign` (add `--campaign-shot=<png>`; never run it on the real save). Shoot the inter-mission screen with `-- --campaign-save=<json> --autotest-shot=<png> --shot-delay=12` and no `--solo` (`--mooring-time=S` moves along the orbit).
- Check networking with a headless `--host --bind=127.0.0.1 --autotest-host=10` plus `--join=127.0.0.1 --autotest-net=7 --autowalk`. Add the same `--port=N` to both if a game is already running.

## Workflow
- Remote: `origin` = https://github.com/smdriggers/lift.git, branch `main`.
- Commit and push only when the user asks.
- Once `.blend` files or large textures appear, track them with Git LFS.
- Keep the docs current. A design or architecture decision made in conversation belongs in `DESIGN.md` or `IMPLEMENTATION.md`.
