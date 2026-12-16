# Lift — Implementation Plan

Version: 1.0 (2026-12-07). How we build what `DESIGN.md` describes. When the two disagree, `DESIGN.md` wins on *what* to build and this document wins on *how*.

Status tags are the same as in `DESIGN.md`: **[Decided]**, **[Proposed]**, **[Open]**.

---

## 1. Tech stack

| Area | Choice | Status |
|---|---|---|
| Engine | Godot **4.7.2-stable** (the version installed on the dev machine) | Decided |
| Language | GDScript, with static typing everywhere | Proposed |
| Physics | Jolt (Godot's built-in Jolt integration) | Proposed |
| Networking | Godot high-level multiplayer (`MultiplayerAPI`, ENet), networked from day one | Decided |
| Art tool | Blender, driven through Blender MCP with scripted / Geometry Nodes builds | Decided |
| Asset format | glTF 2.0 (`.glb`) from Blender into Godot | Decided |
| Tests | A small built-in runner (`game/tests/run_tests.gd`) for pure-logic tests; switch to gdUnit4 if it outgrows that | Proposed |
| Version control | Git, GitHub `smdriggers/lift`, branch `main` | Decided |

Pinned Godot version: **4.7.2-stable** **[Decided]**. Local install: `C:/Users/smdri/Downloads/Godot_v4.7.2-stable_win64.exe/`. Use `Godot_v4.7.2-stable_win64_console.exe` for headless and CLI runs. Upgrade only by explicit decision.

---

## 2. Repository layout [Proposed]

```
lift/
├── CLAUDE.md               # Instructions for Claude sessions
├── DESIGN.md               # Game design (source of truth for what)
├── IMPLEMENTATION.md       # This file (source of truth for how)
├── zeppelin-blender-brief.md
├── zeppelin-crew-concept.md   # Superseded by DESIGN.md; kept for history
├── refs/                   # Reference images
├── blender/
│   ├── scripts/            # Python build scripts (Blender MCP, or headless with --background);
│   │                       # materials.py is the shared material list
│   ├── data/               # ship_layout.json, written by --dump-layout for the build scripts
│   ├── <asset>.blend       # Saved by each build_<asset>.py on --export (LFS)
│   └── ship.blend          # The whole ship, linked from the asset .blends (build_ship_assembly.py)
└── game/                   # The Godot project (project.godot lives here)
    ├── assets/
    │   ├── models/         # Exported .glb from blender/
    │   ├── materials/      # glass.tres, cover_inner.tres (set on import), lamp_halo.tres
    │   ├── data/           # Tunable Resources: lighting.tres, sky.tres, sky_environment.tres,
    │   │                   # gun_turret/gun_window/gun_dome.tres (each turret's GunData)
    │   ├── shaders/        # e.g. window_rain.gdshader
    │   └── audio/
    ├── scenes/
    │   ├── ship/           # ship.tscn (the ship), lamp.tscn (a ShipLamp), ship_preview.tscn
    │   │                   # (editor-only lit preview)
    │   ├── stations/       # One scene per station type (ship_wheel, telegraph, turret, ...),
    │   │                   # instanced in ship.tscn
    │   ├── player/
    │   ├── crew/
    │   ├── enemies/
    │   ├── world/          # Sky, islands, fog floor
    │   ├── levels/         # One scene per mission (and parts/ for islands, airfields, ...)
    │   ├── menu/           # mooring.tscn: the inter-mission screen's backdrop
    │   └── ui/
    ├── scripts/
    │   ├── sim/            # Pure logic: buoyancy, ballistics, no Node deps
    │   ├── ship/
    │   ├── editor/         # Editor-only: ship_art_import.gd (post-import for every glb)
    │   ├── stations/
    │   ├── net/
    │   ├── ai/
    │   └── autoload/
    └── tests/              # Unit tests: test_*.gd, run by run_tests.gd
```

**Large files:** `.blend` files and big textures should go in Git LFS once they appear. Set up `.gitattributes` for LFS before committing the first `.blend`.

---

## 3. Core architecture

### 3.1 The ship-fixed reference frame [Decided: validate in M0]
**The problem:** players walk around inside a 237 m ship that moves at up to 27 m/s, turns and pitches. Moving-platform character controllers jitter and fight the physics engine at that speed and scale. The world is also large, and 32-bit float precision degrades far from the origin.

**The approach:** the ship never moves.
- The ship's interior (colliders, stations, players, AI crew) sits at the scene origin with an identity transform. Everything inside the ship is simulated in **ship space**, which is static. That gives stable character physics and simple networking.
- The ship's real pose in the world (position, yaw, pitch, roll) is a value held by the `ShipMotion` simulation.
- The **outside world** (sky, islands, fog floor, enemies, projectiles) sits under a `World` node. Each frame that node is given the **inverse** of the ship's pose, so the world moves around the ship. This is also a floating origin for free.
- Gameplay logic for things outside the ship (ballistics, enemy AI) runs in **world space** and is converted at the boundary. Helpers live in `ShipFrame` (`world_to_ship`, `ship_to_world`, and the same for directions and velocities).
- Pitch and roll: the interior is static, so gravity inside the ship stays straight "down" in ship space. Ship pitch and roll appear visually as the world tilting outside. If that feels wrong, gravity for players can be tilted slightly to follow the ship's real attitude. **[Open]**: decide during the M0 spike.

**The M0 spike must confirm:** stable walking and ladders while the ship flies and turns; that firing from a turret looks right; and that it reads well over the network.

**Fallback** if the spike fails: the ship is an `AnimatableBody3D` moved in `_physics_process`, players are `CharacterBody3D` using platform velocity, and the world uses periodic origin shifting.

### 3.2 Simulation split
Keep simulation logic in plain classes (`RefCounted` / static functions in `scripts/sim/`) with no scene-tree dependencies. Nodes are thin adapters around them. This makes the systems unit-testable and keeps them deterministic for networking.

| Sim class | Responsibility |
|---|---|
| `BuoyancySim` | Gas per cell, leaks, venting, ballast, mass budget, net lift → vertical force |
| `ShipMotion` | Integrates the ship's world pose from engine thrust, rudder, elevator and buoyancy |
| `Ballistics` | Projectile integration (gravity plus drag), swept hit tests |
| `EngineSim` | Per-engine throttle, clutch, RPM, damage → thrust per gondola |
| `DamageModel` | Hit location → component damage, leaks, fires |

### 3.3 Autoloads [Proposed]
- `Net`: session hosting and joining, peer list, authority helpers.
- `GameState`: campaign progress, crew roster, upgrades, save and load. **Built (M6, §16):** campaign progress and its save; the roster and upgrades are still to come.
- `Events`: a global signal bus for cross-system events (`gas_cell_holed`, `engine_order_changed`, `enemy_killed`, …).
- `Settings`: player options, including the lead-assist reticle toggle.

---

## 4. Systems

### 4.1 Player controller
- A `CharacterBody3D` in ship space. Movement covers walking and running.
- Ladders are `Area3D` volumes that switch the player to climbing mode.
- **No girder climbing:** walkable collision exists only on walkways, ladders and floors. Girders get collision, but are never walkable surfaces (keep them steep or flagged non-walkable).
- An interaction ray picks out `Interactable` nodes.

### 4.2 Stations
- A `Station` base scene/class extends `Interactable`.
  - It holds an `occupant` (a player or an AI crew member, or nobody).
  - `enter(occupant)` / `exit()` handle the station's camera and input handover.
  - `handle_input(action)` is called for a player occupant; `ai_tick(delta)` is called for an AI occupant.
- Station types: `HelmStation`, `ElevatorStation`, `VentStation`, `BallastStation`, `TelegraphStation`, `EngineStation`, `TurretStation`, `BombAimStation`, `BombRackStation`, `NavStation`, `RadioStation`, `CommsPanel`.
- Each physical control (wheel, lever, telegraph handle) animates from the networked station state, so everyone sees the same thing.
- Station positions come from **marker empties** in the Blender export (see 5.2). Until the import script exists, stations come from the grey-box (§5.3).

### 4.3 Ballistics [Decided]
- Projectiles are **not** rigid bodies. Each is a lightweight data record (position, velocity, owner, type) held in a `ProjectileManager` that steps them every physics tick:
  - `v += (gravity + drag(v)) * dt`; `p_next = p + v * dt`.
  - A swept ray from `p` to `p_next` (`PhysicsDirectSpaceState3D.intersect_ray`) handles hits, so fast rounds never tunnel through targets.
- Spawn velocity = muzzle velocity along the barrel + **the ship's world velocity at the muzzle**.
- **Wind (2026-12-12):** drag acts on the round's velocity through the air, `v - wind` (`Ballistics.step_velocity(..., wind)`). Ship, fighters, rounds and bombs are all carried by the same wind, so gunnery relative to the air is unchanged, and bombs drift downwind as they fall (the bombsight's `BombsightSim.predict_impact` allows for it). See §15, navigation and wind.
- Rendering: one `MultiMeshInstance3D` for tracers and bullets. Impact effects are pooled.
- Tunables live in a `GunData` resource (`muzzle_velocity`, `drag_coefficient`, `rate_of_fire`, `dispersion`, `tracer_interval`, `heat_per_shot`, `ammo_per_box`).
- Unit tests check that the trajectory matches the analytic solution when drag is zero.

### 4.4 Buoyancy and ship motion [Proposed]
- `BuoyancySim` state:
  - **Per cell:** `gas_volume`, `max_volume`, `holes[]`.
  - **Global:** `ballast_bags[]`, `fuel_mass`, `ordnance_mass`, `ammo_mass`, `crew_mass`, `structure_mass`.
- Each tick it computes leaks, auto-venting above pressure height, and `net_lift = Σ gas_volume * lift_per_m3(altitude) − total_mass * g`.
- `ShipMotion` adds dynamic lift (elevator angle × airspeed²), thrust from `EngineSim`, and drag. Vertical drag is strong, so altitude changes feel slow and heavy.
- All constants live in a `ShipData` resource, so balancing happens in the inspector.

### 4.5 Engines and telegraphs [Decided]
- The bridge `TelegraphStation` writes `ordered_setting[gondola]`.
- The gondola's `EngineStation` shows the order, and its occupant acknowledges it with the reply handle and sets each engine's throttle and clutch.
- **An unmanned gondola holds its last throttle setting** and doesn't respond to new orders. This rule is from the design, so the sim has to enforce it.
- **[Proposed]** `EngineSim.CREW_PRESENT`: someone is in the gondola (`Game.anyone_in_gondola`, inside its box) but not at the reply handle. New orders wait, and the throttle keeps ramping to the setting already acknowledged.

### 4.6 AI crew [Proposed, built in M4: see §13]
- ~~A `NavigationRegion3D` baked over the walkable surfaces in ship space. Ladders are `NavigationLink3D`s.~~ **Deviation (M4):** a **waypoint graph** (`ShipNavGraph`, AStar3D, Node-free and unit-tested) instead of a navmesh. The walkable ship is narrow planks, long vertical ladders and hatches, which a graph describes exactly; a navmesh would fight the 0.7 m plank and the ladders. `ShipNavBuilder` builds it once from the same numbers `ShipGreybox` builds with, and `--autotest-nav` checks it against the real colliders (floor under every walked edge, no wall across one).
- Edges are WALK, CLIMB (ladders) or JUMP (a short gap to hop). Nothing uses JUMP since the keel hatches moved beside the walkway (§13).
- An AI crew member (`CrewBot`) is a host-simulated kinematic `Node3D` moved along the graph by `CrewWalker` (Node-free), not a `CharacterBody3D`. Its pose replicates; clients smooth it.
- **Orders:** the comms panel (`CommsStation`) submits `{bot, post}` to the host, which carries it out. Bots take stations as occupant `-bot_id` (players use their positive peer id).
- **AI gunner:** the turret's own gun loop runs on the host with AI inputs: the analytic lead (`Ballistics.lead_direction`) plus a random aim error re-rolled every 2 s (`CrewData.gunner_*`).
- **AI at the engines:** a bot-crewed gondola answers the telegraph after `EngineSim.ack_delay`, as the M3 stand-ins did.
- **Gondola crew** (DESIGN.md §4.4, 2026-12-11): a bot is assigned to a gondola (`CrewBot.assign_gondola`, comms post `@gondola_N`) and picks its job every `CrewData.gondola_check_interval` s (`CrewBot._gondola_pick`): an engine fire first; then stay on the gun (or go back to it from a fire) while `TurretStation.fighter_in_field` (a live fighter within `gunner_range` and inside the mount's yaw and pitch limits); else an unanswered order (at `Engine_N`), a repair below `CrewData.gondola_repair_below` (carried on to full unless a fighter enters the free gun's arc), the gun (`GondolaGun_N`), or standing by at the engines. Engine work is the same hold-E job a rigger does (`EngineDamage.work_point`) and takes the job claim. Gondola mates split the jobs by claim.
- AI gunners only pick targets inside their mount's field of fire (`TurretStation.in_field_of_fire`).

### 4.7 Enemy aircraft [Proposed]
- An enemy plane is a `Node3D` in world space, moved by a simple arcade flight model (speed, turn rate, climb rate), not a full aerodynamic sim.
- **Behaviour state machine:** `Approach → Commit → Strafe → BreakOff → Reposition`. During a strafe it fires its own `Ballistics` projectiles at a target point on the ship.
- **Damage:** hit points plus components (engine on fire → smoke trail; pilot hit → uncontrolled fall).
- **Spawning:** a `WaveDirector` sends the level's waves: the `FighterWave` nodes under its `Waves` node (§15, levels). It also runs the level's airfields (`FighterBase` nodes, `FighterBaseSim`): each scrambles a squadron from its island when the ship comes in range, until it's spent or bombed (§15, navigation and wind).

### 4.8 Bomb bay [Proposed]
- ~~Each bomb is a rigid body once it's dropped (few are in the air at once, and they don't need swept hits).~~ **Built differently (M5):** a dropped bomb is a light record in WORLD space, like a round (gravity plus quadratic drag), flown by every peer from the host's release RPC. It hits island tops or the fog floor with a swept test. A rigid body would need the physics world to move with the ship-fixed frame.
- Racks hold bombs (`BombBaySim`, Node-free). Release removes their mass from `BuoyancySim` straight away.
- The bomb-bay doors are an animated part of the hull. ~~With collision updated to match.~~ They have no collision: the catwalk is railed across the bay, so nobody can reach them.

### 4.9 Damage
- Hits are resolved against `Hitbox` areas tagged with a component id: a gas cell, an engine, a turret, a control surface or a crew member.
- `DamageModel` turns a hit into a state change, such as adding a hole to a cell or reducing an engine's health, and raises an `Events` signal.
- Patching and repair are `Interactable`s that appear at each damage site.
- **Gas-cell holes [Decided]:** a hole sits near its true hit position. Its patch point is reachable from the keel (cell bottoms), a ring ladder (cell end faces) or the dorsal catwalk (cell tops), DESIGN.md §5.3 and §6.4.
- **Death [Decided]:** an AI crew member who dies is removed from the roster for good. A player who dies respawns at the `SPAWN_keel_central` marker amidships after a tunable delay.

### 4.10 World [Proposed]
- **Fog and the ship:** environment fog is for the world outside. Anything aboard the ship uses materials with fog disabled, so the interior never fogs over. New ship materials must do the same.
- **Sky [Decided: cloud shader]:** a sky shader (`assets/shaders/sky.gdshader`) and a raymarched volumetric cloud layer (`assets/shaders/clouds.gdshader`), both lit from the host's sky state. See §15 (lighting). Godot's volumetric fog was rejected for clouds: it only reaches a short way from the camera, and the clouds have to be seen for kilometres.
- **Islands:** imported meshes placed in world space. For distant islands, swap in impostors or reduced LODs. For now they're grey-box scenes in `scenes/levels/parts/` (`island.tscn`, `islet.tscn`), placed, scaled and turned in the level.
- **Fog floor:** an altitude plane drawn with a fog volume and shader. `FogFloor` checks the ship's lowest point against the plane and drives the countdown.
- **Window rain:** a `window_rain.gdshader` applied to the glass meshes in the control car.

---

## 5. Art pipeline (Blender → Godot)

### 5.1 Rules [Decided]
Taken from `zeppelin-blender-brief.md`:
- Build with reusable Python scripts or Geometry Nodes. Avoid one-off manual edits.
- Make modular kits (girders, walkways, bays) that repeat along the hull.
- Grey-box at the correct scale first, then add detail.
- Work in meters (1 ft = 0.3048 m).
- Check your work with viewport screenshots as you go.
- Export to glTF.

### 5.2 Conventions [Proposed]
- **Scripts:** in `blender/scripts/`, one per asset, named `build_<asset>.py`. Each is idempotent: it clears its own collection and rebuilds it from parameters at the top of the file.
- **Exports:** to `game/assets/models/<asset>.glb`.
- **Axes:** in Blender, ship forward = +Y, up = +Z. The glTF exporter (+Y up) maps Blender +Y to −Z, which is Godot's forward.
- **Godot import suffixes:** `-col` (mesh plus trimesh collision), `-colonly` (collision only), `-convcolonly` (convex collision only), `-navmesh` where needed.
- **Glass:** glass meshes are separate objects named `*_glass` with a material named `M_Glass`, so the rain shader can be swapped in on import.
- **Materials:** every material is defined once, in `blender/scripts/materials.py` (`MATS`). Build scripts don't add their own copies. Girders (M_KeelAlu, M_StrutPaint) are matte (the user, 2026-12-10).
- **Saved .blend files:** each `build_<asset>.py` run with `-- --export` also saves `blender/<asset>.blend`, so the asset can be opened and looked at without rerunning the script. `build_ship_assembly.py` links them all into `blender/ship.blend`, placed as in the game. The scripts are still the source; edits made by hand in a .blend are lost on the next build.
- **Import script [Proposed]:** `game/scripts/editor/ship_art_import.gd` (an `EditorScenePostImport`, set as `import_script/path` in each glb's `.import`) prepares the art once, at import: fog off on the ship's materials, M_Glass swapped for `assets/materials/glass.tres` with shadows off, the engine prop on `NO_LAMP_LAYER`, and the envelope's `EnvelopeInner` (the inside face, `cover_inner.tres`). Nothing about the art is decided at load. It doesn't read the marker empties yet.
- **Marker empties:** empties named `STATION_<type>_<id>`, `LADDER_<id>`, `SPAWN_<id>` and `HITBOX_<component>_<id>`. A Godot import script (`EditorScenePostImport`) turns these into station, ladder, spawn and hitbox nodes.
- **Shading:** materials are simple PBR, with color on the Principled BSDF inputs. The final look is done in Godot.

### 5.3 Fitting the grey-box [Proposed]
- The grey-box layout (`ShipGreybox`, sizes in `ShipDims`) is where the numbers come from: the nav graph, hole points and the layout the Blender scripts build to. The collision, ladders and stations it used to build are now nodes in `ship.tscn` (below), placed where it put them.
- **The ship scene (deviation, the user, 2026-12-10):** the ship is moving into a real scene, `game/scenes/ship/ship.tscn`, in checked stages, so it can be seen and worked on in the editor. The scene is the source of truth for whatever has moved into it, and the code that made it is deleted.
  - **Stage 1 (done):** everything visual. The glb instances (envelope, keel, hull internals, gas cells, car, rigging, the four engine gondolas), `Lighting`, and `NavCommsProbe`.
  - **Stage 2 and 3 (done, 2026-12-10, the user: "every part of the ship and everything attached to it should exist as parts in the scene"):** every part of the ship is a node in `ship.tscn`, and the code that built it is gone:
    - **Stations:** 27 instances of the per-type scenes in `scenes/stations/` (wheel, telegraph, engine controls, gas valves, ballast panel, speaking tube, comms panel, turret, bomb release, bombsight). Each scene holds its station script, its parts (`ArtPart` meshes, needles, levers, `Interact` area) and is placed and named as before, so networking still addresses `/root/Main/Game/Ship/<Name>`. Per-instance values (`display_name`, telegraph `side`, engine `index`, a turret's `gun`, a tube's `is_tube`) are exported overrides. `ShipGreybox` finds them among its children (`_find_stations`).
    - **`BombBay`** (racks, doors, the template bombs), **`KeelBays`** (ballast bags, fuel tanks, quarters), **`ControlSurfaces`** (the fins, and the rudders and elevators under `Hinge_*` pivots, from `fins.glb`; the cable quadrants and their hold-E areas), **`EngineDamage`** (each gondola's `Fire_i`, `Smoke_i`, `FireLight_i` and `EngineBlock_i_k` repair volumes).
    - **Lamps:** 60 instances of `scenes/ship/lamp.tscn` under `Lighting`: a `ShipLamp` with its `Light` and the light's `Halo`.
    - **Collision:** one `Collision` StaticBody3D of box shapes (`Box_NNNN`), editable in the editor.
    - **Ladders:** `Ladders/Ladder_N`, each a `Ladder` (`scripts/ship/ladder.gd`, an Area3D with `facing` and `top` exports) with its shape.
    - **`ArtPart`** (`scripts/ship/art_part.gd`, `@tool`) is how a scene shows one mesh out of a glb: pick the `source` glb and the `part` name in the inspector. It isn't saved with the mesh, so a re-export shows up without re-baking.
    - **Still made in code:** the `MultiplayerSynchronizer`s (network plumbing), the nav graph, the spawn point, and what appears in play (holes and patches, falling bombs, tracers). `ShipGreybox` now only computes the layout: the numbers `--dump-layout` writes for Blender, and the gameplay queries (`gondola_centre`, `engine_blocks`, `end_port`, `keel_side_clear`, `debug_view`, ...). Its constants must still match the scene: if you move collision or a ladder in the editor, change the matching constant too, then check with `--autotest-nav` and the views.
  - Add or move a lamp in the editor: a `ShipLamp` under `Lighting`, with its `kind`. Run `--dump-layout` and rebuild the keel and hull-internals art if it is a keel, dorsal or side lamp, so the fixture follows.
- So models match the grey-box's walkable surfaces. A size that has to change is changed in the grey-box code in the same change, then checked with `--autotest-nav` and the views.
- Unique spaces export in ship space (origin at the ship origin). Repeated modules (keel bay, engine gondola) export about their own origin and are placed by the grey-box.
- The marker empties (§5.2) are still named as planned, but nothing reads them yet: the `EditorScenePostImport` script isn't written. Until it is, they're for checking a model against the grey-box.
- `zeppelin-blender-brief.md` has the dimensions table and the coordinate mapping (Godot (x, y, z) = Blender (x, −z, y)).
- Git LFS: `.gitattributes` tracks `*.blend`, `*.glb` and big image formats through LFS. Run `git lfs install` once per clone.

### 5.4 Build order [Decided]
1. Control car interior: the bridge forward and nav/comms aft, with the glass as separate meshes. Include the chin turret mount above it.
2. The girder and walkway module kit.
3. The keel corridor bay module.
4. An engine gondola.
5. Everything else: hull envelope, bomb bay, top, nose and tail turrets, gas cells.

---

## 6. Networking [Decided]

- **Topology:** listen server. One player hosts and is the authority.
- **Host-authoritative:** ship motion, buoyancy, engines, damage, AI crew, enemies, and the hit results of every projectile.
- **Client-predicted:** the local player's own movement, reconciled against the host's state.
- **Stations:** a client sends station inputs (wheel deltas, lever positions, fire button). The host applies them and replicates the station state.
- **Projectiles:** the host simulates hits. Fire events are replicated with a seed and the muzzle state, so clients spawn identical **cosmetic** tracers locally instead of replicating every bullet.
- **Ship pose:** replicated at a fixed rate and interpolated. Because of the ship-fixed frame (3.1), this only moves the world around clients; it never moves their characters.
- Use `MultiplayerSynchronizer` for low-rate state, and RPCs for events.
- **Build networked from M0.** Solo play is a host with no other peers. There is never a separate single-player code path.

---

## 7. Milestones

| # | Name | Goal / exit criteria |
|---|---|---|
| **M0** | Foundations | Godot project in `game/`, version pinned. Ship-fixed frame spike: walk around a grey-box keel and control car while the ship flies and turns through a test sky. Two peers on LAN walking together. Unit tests running. **Done (2026-12-07), see §9.** |
| **M1** | Anti-aircraft slice | Control car blockout with helm and telegraphs; one turret with physics ballistics (lead + drop, ship velocity inherited); fighters doing strafe runs; plane damage and kills; tracers; a basic HUD. **Is shooting planes fun?** **Done (2026-12-08), see §10.** |
| **M2** | Buoyancy & damage | `BuoyancySim` + `ShipMotion` fully wired. Venting, ballast and gauges. Gas cell holes and patching. Fog floor countdown and ship loss. **Done (2026-12-08), see §11.** |
| **M3** | Full ship greybox | Girder kit, keel bays along the full length, four engine gondolas with external catwalks, all 8 turrets, ladders, bomb bay room. Engine telegraph loop working. Ring ladders and the dorsal catwalk to the dorsal gun. Side catwalks (DESIGN.md §5.3), added after M5. **In progress, see §12.** |
| **M4** | AI crew | ~~Navmesh~~ Waypoint nav graph, crew orders over comms, AI at the engines, AI gunners, patching and resupply tasks. Solo play is viable. **In progress, see §13.** |
| **M5** | Bombing | Bomb bay doors, racks, bombsight, ground targets. Weight loss in buoyancy forces coordination with the bridge. **In progress, see §14:** bay, racks, doors, release panel, bombsight, AI bomb aimer and target rings done; reloading from a magazine and bomb damage to come. |
| **M6** | Campaign shell | Mission data, briefing, debrief, upgrades, save and load, crew roster. **In progress, see §16:** mission progression, save, the inter-mission screen and debrief done; upgrades and roster to come. |
| **M7** | Art pass | Final modelling and materials for the control car, engine gondolas and keel. Lighting, rain shader, audio. **Started, see §15:** control car done. |
| **M8** | Airship combat | Heavy guns and enemy airships (design first). |

Get each milestone playable before starting the next. Work out the remaining M0 tasks with the user before starting. **[Open]**

---

## 8. Coding conventions [Proposed]

- **Typing:** typed GDScript everywhere (`var speed: float`, `func f(x: int) -> void`). Enable "untyped declaration" warnings as errors.
- **Naming:**
  - `snake_case` for files, functions and variables.
  - `PascalCase` for `class_name` and nodes.
  - `UPPER_SNAKE` for constants.
- **Tunables:** gameplay numbers go in `Resource` data files (`GunData`, `ShipData`, `EnemyData`, `MissionData`), never as magic numbers in code.
- **Pure sim:** code in `scripts/sim/` has no Node dependencies and must have unit tests.
- **Signals over polling:** use signals for events across systems. Use the `Events` autoload only for events that really are global.
- **Units:** meters, kilograms, seconds and radians internally. Convert to feet or knots only in UI if needed.
- **Commits:** small and focused. The message says *why*.

---

## 9. M0 status (2026-12-07) — complete

Branch `m0-foundations`. Everything here is a grey-box spike.

**Built**
- Godot 4.7.2 project in `game/`, with Jolt physics, Forward+ and typed-GDScript warnings set as errors.
- `ShipMotion` (`scripts/sim/`): throttle, rudder and elevator drive the ship's world pose. There's no buoyancy yet; that's M2.
- `ShipFrame`: conversions between ship space and world space, including the muzzle velocity that projectiles inherit from the ship.
- `ShipController`: the host simulates and replicates the ship's pose, and clients smooth it. In M0 the host flies the ship with debug keys or an autopilot; there's no helm station yet.
- `TestWorld`: the root of the level scene (§15, levels): its islands, sun and fog floor, plus the clouds. Each frame they're placed with the inverse of the ship's pose, which is the ship-fixed frame from §3.1.
- `ShipGreybox`, built procedurally:
  - **Hull:** envelope, frame rings and gas cells.
  - **Keel corridor:** the full length, following the hull curve.
  - **Control car:** the bridge forward and nav/comms aft, with glass as separate `*_glass` meshes.
  - **Shaft and ladder:** from the car up to the keel.
  - **Visual only:** the chin turret and the four engine gondolas (two per side).
- `Player`: walking, sprinting, jumping and ladders. It runs in ship space and its movement is authoritative on the owning peer.
- `Net` autoload: solo (an offline peer that acts as host), host and join. Players are spawned by `MultiplayerSpawner`.

**Verified**
- 16 unit tests pass.
- Two headless peers over loopback: the client sees both players and the moving ship, and the host sees the client walk.
- Scripted ladder climb (car to keel) and descent (keel to car) both work.
- Screenshots from outside, the bridge, nav/comms, the keel and the hatch all look correct.

**M0 shortcuts to revisit**
- Player movement is owner-authoritative, with no host reconciliation yet (§6).
- There's no gravity tilt with ship pitch (§3.1 [Open]). Interior gravity is always ship-down.
- Players don't collide with each other.
- The fabric cover beside the keel plank is walkable.
- The world isn't rebased to keep coordinates small; the ship's world position grows without bound. That's fine at test-sky scale but needs rebasing before long sorties.
- Hand-off of ship controls goes through debug keys, not stations. Stations arrive in M1.

### Commands
Run these from the repo root. `$GODOT` is `C:/Users/smdri/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`.
- Unit tests: `$GODOT --headless --path game -s res://tests/run_tests.gd`
- Play (menu): `$GODOT --path game`
- Solo at a viewpoint: `$GODOT --path game -- --solo --view=bridge` (the views are `bridge`, `nav`, `ladder`, `ladder_base` and `keel_aft`)
- LAN test:
  - Host: `$GODOT --headless --path game -- --host --bind=127.0.0.1 --autotest-host=10`
  - Client: `$GODOT --headless --path game -- --join=127.0.0.1 --autotest-net=7 --autowalk`
- Screenshot: `... -- --solo --view=bridge --autotest-shot=C:/path/shot.png`

---

## 10. M1 status (2026-12-08)

Branch `m1-anti-aircraft`. Everything is still grey-box, and the numbers are first-pass tuning.

**Built**
- **Stations** (`scripts/stations/`): a base `Station` with replicated occupancy and state. The occupant's input goes to the host through `submit()`. Press E to take or leave a station.
  - **Bridge:** helm wheel (A/D, C centres), elevator wheel (W/S), and port and starboard engine telegraphs (W/S step the order, and a needle shows the gondola's acknowledgement).
  - **Chin turret:** reached by its own ladder from the keel. The mouse aims and the mount slews at a limited rate. LMB fires, RMB zooms, R reloads. There's a 100-round box and the gun overheats.
- **`EngineSim`** (`scripts/sim/`): the telegraph order, then the gondola's acknowledgement after a delay, then the throttle ramps. Until AI crew arrive in M3/M4 every gondola counts as crewed by a stand-in. Autopilot (P) flies the ship until someone takes the helm.
- **`Ballistics`** (`scripts/sim/`): quadratic drag, gravity, swept hit tests and a lead solver. Rounds inherit the ship's velocity.
- **`ProjectileManager`:** the firing peer simulates its round and broadcasts it, and every peer simulates every round for tracers. Hits are applied only on the host. Enemy rounds hit-test the hull in ship space.
- **`Fighter` and `WaveDirector`:** fighters make approach, attack and break runs, lead their shots, and have hit parts (engine, pilot, wings). Engine hits can set them on fire. ~~Wave N sends N+1 fighters, up to 6.~~ The waves now come from the level (§15, levels).
- **FX and HUD:** tracers and puffs (smoke, sparks, flashes, explosions) drawn with MultiMesh. The HUD shows a ring sight, hit and kill markers, and an optional lead-assist diamond (L).
- **Data:** `GunData` holds the gun numbers, including the enemy fighter gun.

**Verified**
- 29 unit tests pass.
- Solo autogun: 3 kills in 90 s.
- Networked: a client crewing the turret gets kills on the host's fighters, and the host sees them.
- Bridge: the telegraphs reach full ahead with all four gondolas acknowledging, the ship accelerates from 0.2 to 18.7 m/s, and the helm turns it 18° to starboard.
- Screenshots of the bridge, the turret sight, the turret pit and the outside view look correct.

**M1 shortcuts to revisit**
- Hull hits are only counted. There's no ship damage model yet (M2).
- Gondola crew are stand-ins. "Uncrewed gondolas ignore the telegraph" is implemented in `EngineSim` but unused until there's crew.
- The sky is still the M0 test sky. The volumetric cloud decision (§4.10) is deferred to the art pass.
- Players can't be hurt yet.

### M1 commands
In addition to the M0 commands:
- Crew the turret: `$GODOT --path game -- --solo --station=ChinTurret`. The other stations are `Helm`, `Elevator`, `Telegraph_Port` and `Telegraph_Starboard`. `--view=turret` frames the turret pit.
- No fighters: add `--no-enemies`.
- Gunnery autotest: `$GODOT --headless --path game -- --solo --station=ChinTurret --autogun --autotest-gunnery=90`
- Bridge autotest: `$GODOT --headless --path game -- --solo --autotest-bridge`
- Networked gunnery: the host runs `--host --bind=127.0.0.1 --autotest-host=60` and the client runs `--join=127.0.0.1 --station=ChinTurret --autogun --autotest-gunnery=50`

---

## 11. M2 status (2026-12-08)

Branch `m2-buoyancy-damage`. Still grey-box; every number is a starting tunable in a `Resource`.

**Built**
- **`BuoyancySim`** (`scripts/sim/`, unit-tested): 17 gas cells (LZ 127's), sized from the hull and its ring spacing and scaled to LZ 127's 75,000 m³ of lifting gas. `structure_mass` went from 35 t to 48.6 t with the rescale, so the ship weighs off at the same fraction of its capacity.
  - Gas is tracked per cell as *standard volume* (sea-level m³), so its lift is constant until the cells are full. Above that, the **pressure height**, the cells vent automatically: a soft ceiling.
  - Masses: structure, crew, ammo, fuel (burned with throttle), ordnance, and 8 × 900 kg water-ballast bags.
  - Gas valves, hole leaks (rate × hole area × fill), patching.
  - The ground crew's **weigh-off** makes the ship neutral at its start altitude (600 m, 91% full, pressure height about 1,540 m).
  - Gas is stored in float64: in float32, per-tick leaks next to a cell's 2,900 m³ lost about 10% to rounding.
- **Vertical motion:** `ShipMotion` turns net static lift into a buoyant climb or sink against strong quadratic drag and a 40 t added air mass. One ballast bag's worth of lift climbs at about 2.8 m/s after half a minute. The elevator's pitch-along-the-nose climb (M0) is kept on top as the dynamic-lift term.
- **Bridge, starboard side:**
  - `GasValveStation`: a W/S lever, plus a gauge panel with altimeter, variometer, static lift and gas.
  - `BallastStation`: A/D choose a bag, W drops it, and a water level shows for each bag. S sends the engines' recovered water into the chosen bag (2026-12-11, below). **2026-12-13:** W on a draining bag shuts its valve (`BuoyancySim.stop_ballast`, submitted as `{"stop": bag}`), keeping the rest; `BuoyancyData.ballast_drain_rate` went from 300 to 100 kg/s so a bag takes 9 s and a tap lets out part of one. An empty bag's valve shuts itself. `ShipController.net_ballast_open` replicates which valves are open: the toggle is thrown down while a bag drains (or is spent) and flat once shut, and the HUD marks it DROPPING. `--autotest-buoyancy` also drops part of bag 3 from the keys.
- **Gas cell damage:** enemy rounds that hit the envelope hole the cell they strike (`GasDamage`, host-authoritative, replicated). A hit within 4 m of an open hole in the same cell enlarges that hole instead of making a new one.
- **Patching:** every hole has a **patch point on the underside of its cell, reachable from the keel walkway** (see DESIGN.md §6.4). Hold E on it for 2.5 s. A patch stops the leak, but lost gas stays lost.
- **Fog floor:**
  - `FogFloorSim` (unit-tested) checks the greybox's lowest points against the fog. The 60 s clock runs down in the fog and recovers at 1 s/s once clear.
  - At zero the ship is lost and the host stops the waves. What happens next is still **[Open]**.
  - Inside the fog, visibility closes in. The HUD shows the countdown and the loss banner.
  - Fog applies **outside the ship only**. Ship materials (`GreyboxBuilder.make_material`, which defaults to `fog = false`) ignore fog, so gondolas, the keel and the stations stay readable in the fog band and inside the fog floor. World materials (islands, clouds, fighters), the hull envelope, the glass, tracers and effects still fog. Gauge captions use `TextMesh`, not `Label3D`, so they can opt out too.
- **HUD:** a "Lift" line showing altitude, climb, static lift, gas, ballast, pressure height, leaks and fog clearance.

**Verified**
- 43 unit tests pass.
- Buoyancy: dropping two bags gave +1,805 kg of static lift and a 3.5 m/s climb. Fifteen seconds of venting took off 687 kg, against an expected 689.
- Damage: three envelope hits made two holes, which leaked. Patching them from the keel, through the real look-and-hold-E path, stopped the leak. It works solo and as a client patching holes the host made.
- Fog: the ship sank into the fog, was lost when its clock ran out, and the waves stopped.
- M1 regressions still pass: gunnery, bridge, and LAN join and walk.
- In 2 minutes of autogun combat the ship takes about 30 holes leaking about 10 kg/s and sinks at about 2 m/s unless someone patches or drops ballast.

**M2 shortcuts to revisit**
- ~~**All patch points are on the keel line**~~ (fixed in M3: ring ladders and the dorsal catwalk, §12). Was a stopgap. Every hole is moved to the underside of its cell above the keel walkway, and holes beyond the keel's ends are clamped to those ends. The target design (DESIGN.md §5.3 and §6.4) keeps each hole where it was hit and adds side and dorsal catwalks to reach it. When that's built:
  - `GasDamage.patch_point_for()` picks the nearest catwalk point to the hit.
  - `BuoyancySim` already stores the true hit position per hole.
- ~~Ballast and gas have no trim effect~~: done in M3 (§12, trim).
- The bridge has no dedicated trim or lift gauge beyond the four dials on the gas-valve panel.
- ~~Holes don't affect other systems yet~~: engines, turrets and control surfaces take damage since M3 (§12).
- The fog floor is a flat plane at y = 0 with a density ramp: no volumetric fog, no ambience change.

### M2 commands
- Buoyancy autotest: `$GODOT --headless --path game -- --solo --no-enemies --autotest-buoyancy`
- Damage autotest: `$GODOT --headless --path game -- --solo --no-enemies --autotest-damage`. As a networked client, the host adds `--debug-holes`.
- Fog autotest: `$GODOT --headless --path game -- --solo --start-altitude=40 --fog-countdown=10 --autotest-fog`
- Views: `bridge_stbd` (gas valves and ballast) and `keel_mid` (where `--debug-holes` puts its holes). For example: `-- --solo --no-enemies --debug-holes --view=keel_mid --pitch=40`
- Start near the fog: `--start-altitude=60`

---

## 12. M3 status (2026-12-08, in progress)

Branch `m3-ship-crew`, stacked on `m2-buoyancy-damage`. The mechanics of the full ship come first; the girder kit and the art come later.

**Built**
- **Crew health** (`PlayerVitals`, `PlayerData`):
  - Health is host-authoritative, on its own synchronizer owned by the host.
  - Enemy rounds hit crew outside the hull: the control car, turrets, gondolas and catwalks. Inside the hull, the envelope stops the round first.
  - A killed crew member drops their station, sees a countdown, and respawns at full health on the keel amidships after 8 s (DESIGN.md §4.4 [Decided]).
- **Engine gondolas** are walkable rooms:
  - Reached through a door in the keel's side wall and down a railed external catwalk.
  - Inside: the **`EngineStation`** forward; the gun at an open window in the outboard wall (forward half, `GunData.window_gun()`: ±75° of yaw, so it only covers its own side); two engine blocks aft of the door either side of a 1 m centre aisle. Both blocks share one engine health in `EngineDamageSim`, and either one takes the hold-E jobs.
  - The `EngineStation` has a telegraph repeater showing the bridge's order, a reply handle (W/S) and a tachometer.
- **Telegraph loop with crew** (`EngineSim` crew modes):
  - A gondola a player is crewing answers only when they move its reply handle.
  - ~~A gondola nobody is crewing uses a **stand-in** that answers by itself after the delay.~~ Replaced in M4: AI crew answer after the delay, and an uncrewed gondola holds its throttle (§13).
  - ~~With `--no-standins`, an uncrewed gondola holds its last throttle.~~ The flag is gone; that is now always the rule.
- **All 8 guns are crewable** (`TurretStation`):
  - **Chin:** M1.
  - **Four gondola window guns:** inside each gondola.
  - **Dorsal gun (`TopTurret`):** a railed platform on the hull's back at the forward end of the dorsal catwalk, up a short ladder from the catwalk.
  - **Nose and tail:** ladders from the ends of the keel to platforms at the side catwalks' height, running out into framed glass domes that cap the hull's tips, where the envelope is cut off cleanly (`end_turret_centre`, `_end_turret`; art: `build_end_turrets` in `build_hull_internals.py`, glazing on `EndTurret_*_glass`). The guns use `GunData.dome_gun()`: 85° of traverse and ±60° of elevation, so the sight camera behind the breech stays inside the dome (swung further, it ended up outside the glass and saw the whole ship through it, washed out). Views `nose_turret`, `tail_turret`; outside, `--camera=nose|tail`.
- **Hold-E jobs:** one interaction for every repair. A collider carries meta `hold` (a node with `hold_available`, `hold_time`, `hold_prompt` and `hold_done`) and `hold_id`. The player holds E on it until the time runs out, and the HUD shows the prompt and a progress bar. Gas-cell patching now uses it.
- **Engine damage** (`EngineDamageSim`, `EngineDamageData`, `EngineDamage`), from DESIGN.md §8 [Proposed]:
  - Enemy rounds that hit a gondola's box damage its engine (4 per hit). The box is checked before the hull, so the nearer of the two takes the round.
  - Power falls from 100% to 40% as health drops, then the engine stops at zero. EngineSim thrust is throttle × power, and the tachometer shows it.
  - Below 60% health, each hit has a 12% chance of starting a fire. Fire costs 3 health a second until it is put out, or until the engine burns out.
  - At the engine block: hold E for 3 s to put out a fire, then 3 s per repair step (+25 health). No repair while it burns.
  - **Deviation from DESIGN.md §8:** there's no extinguisher or repair kit to carry yet. Both are a hold-E at the engine until crew items exist.
  - Fire shows as particles, smoke and a flickering light in the gondola. The HUD status lists each engine's health and any fire.
- **Turret jams** (`GunJamSim`, `GunData`), from DESIGN.md §8 [Proposed]:
  - Each shot may jam the gun: 0.05% a shot when cold, rising with heat squared to 0.6% at full heat. That's a jam every few boxes of sustained fire.
  - A jammed gun won't fire. The gunner holds R for 1.5 s to work the charging handle; letting go starts over.
  - The jam is part of the turret's replicated state, so the next gunner inherits it.
- **Turret damage:** enemy rounds within 0.35 m of a gun's receiver damage its mount (10 per hit). At zero the gun is disabled and won't fire. To repair it, leave the gun, look at it and hold E: 3 s per step, +34 health. A damaged, empty mount offers the repair instead of the station.
- **Ring ladders and the dorsal catwalk** (DESIGN.md §5.3 [Decided]):
  - A ladder at every main ring inside the keel's length (14 of the 18 rings), from the keel up between two gas cells to the dorsal catwalk, about 21 m amidships. A ring is skipped where it would clash with a floor hatch. A ladder moves to the port side where a starboard gondola door is in the way.
  - The dorsal catwalk runs the keel's length inside the envelope, 2.2 m under the top of the hull, 2.2 m wide and railed. Each ring ladder comes up through a hole in it.
  - The gas cells are drawn smaller to make room: a 1.6 m gap at each ring, and their tops just under the catwalk. Gas volumes are unchanged.
- **Hole patch points** (DESIGN.md §6.4 [Decided], `GasDamage.patch_for`): hits more than 0.55 of the hull radius below the axis are patched from the keel as before. Hits above that band go on top of the cell, beside the dorsal catwalk. Hits between go on the cell's end face beside the nearer ring ladder, at about the height of the hit. If neither ring has a ladder, the hole falls back to the keel. In a 2-minute fight: 27 keel, 23 ladder and 6 dorsal holes.
- **Control surfaces** (`ControlSurfaceSim`, `ControlSurfaceData`, `ControlSurfaces`), from DESIGN.md §8 [Proposed]:
  - Four cruciform tail fins from z 78 to 96, each with a 3.5 m hinged surface that deflects with the rudder or elevator the ship is actually getting. Top and bottom carry the rudder, the sides the elevator. They're Blender art (`build_fins.py` → `fins.glb`: an airfoil section with rib tape, the surfaces hinged on their trailing edge with fittings and control horns), outside the hull and fogged like the envelope. Each surface turns on its `Hinge_*` node in `ship.tscn`.
  - A round that hits a fin costs its surface 5 health. Authority (the share of the wheel's input that reaches `ShipMotion`) falls from 100% to 30% as health drops, then to nothing when the surface is shot away.
  - Repair from inside the hull: hold E at the rudder or elevator cable quadrant, at the aft end of the keel on the port side. 3 s per step, +25 health. The quadrants are real devices (the user, 2026-12-14; `blender/scripts/build_cable_quadrants.py` -> `cable_quadrants.glb`, `Quadrant_rudder` and `Quadrant_elevator` in `ControlSurfaces`): each a bolted steel portal or pair of uprights carrying an axle, a graduated brass sector with the control cable round its groove and off to a cable box on a stand, an engraved name plate and a red tensioner lever. The red pointer over the scale turns with the surface (`ControlSurfaces.POINTER_SWING`). No signs or lights; the aim volumes are bigger.
  - **Damage look** (the user, 2026-12-14; `ControlSurfaceFx`, `scripts/ship/control_surface_fx.gd`, `fabric_hole.gdshader`, one per fin under its `Hinge_*`): driven only by the replicated surface health. Each hit torn through the fabric is a ragged hole on both faces (at spots fixed by the fin and the hit number, so every peer agrees, and repair closes them a step at a time), and loose rags stream off the trailing edge, more as it gets worse, fluttering harder at speed. At zero the fabric is hidden and the bare framework (spar, ribs, trailing member, braces) shows with every rag streaming. The top and bottom rudders share one health (and so one look), as do the two elevators. Check with `--no-crew --debug-fin-hits=N` (N hits on the rudder and the elevator; 20 shoots them away; the riggers would repair them, hence `--no-crew`).
  - The HUD status lists both surfaces.
- **Trim** (`BuoyancySim.trim_moment`, `trim_deg`; `ShipMotion.trim_pitch`), DESIGN.md §6.3 [Proposed]:
  - Each gas cell's lift and each ballast bag's weight acts at its place along the ship. Other masses count as centred. The moment is measured from the weigh-off, so the ship starts level.
  - 60,000 kg·m makes one degree of trim, capped at 12°. Trim adds to the elevator's target pitch, so with forward speed it also climbs or dives.
  - The ballast bags hang at z −82, −72, −52, −42 (forward) and 42, 52, 72, 82 (aft). The ballast station labels each one fwd or aft.
  - The gas-valve panel has a TRIM gauge (needle up = level, ±10° full scale), and the HUD shows trim from 0.5°.
- **Keel bays** (`KeelBays`, its props are nodes in `ship.tscn`), open to the walkway (DESIGN.md §5.2):
  - The eight water ballast bags hang at their `BuoyancyData` positions, on alternate sides. Each shrinks as it drains, so the crew can see which are spent.
  - Fuel tanks hang in pairs in the bays just outside the keel's side walls, under the gas cells.
  - Crew quarters from z 10.5 to 27.5: low cots or a folding table along both sides of the walkway, with hammocks slung above them parallel to it (`refs/keel-crew-quarters.jpg`).
  - Nothing goes where it would block a door, ladder or hatch (`ShipGreybox.keel_side_clear`).
- **Ladders:** pushing towards the rungs only climbs, so you can't drift off a ladder that has nothing behind it. At the top you step off. Ladders up from the keel sit beside the walkway (x = 0.75), and the keel's side wall is cut to 0.8 m there.

**Verified**
- 66 unit tests pass.
- Controls: 22 rounds down through the top fin shot the rudder away (the autopilot's 0.6 rudder became 0), leaving the elevator untouched. Repaired at the cable quadrant, the full 0.6 came back.
- In a 2-minute fight from the tail turret the fins took no damage: they're thin and mostly seen edge-on. Tunable through `ControlSurfaceData.damage_per_hit`.
- Holes: a flank hit and a top hit were patched from ring ladder 9 and from the dorsal catwalk. This test is host-only: clients can't create holes, and the client's patch path is covered by the damage test.
- Climbs: ring ladder 9 from the keel onto the dorsal catwalk, and the dorsal-gun ladder onto its platform. All four gondola walks still reach the gondolas.
- Engine: 12 rounds fired up into gondola 2 took it to 52% health (71% power) without touching the others. Set alight, it burned; the player put it out and repaired it to 100% from the engine block.
- Combat runs (2 minutes, solo, one gunner) ended with engines at 100/80/100/88% in one, and 48/92/OUT/96% in another, where an unattended fire burned engine 3 out. Nobody fights fires in solo play until the M4 AI crew, so this is harsh for now.
- Jam: the chin gun jammed on its first shot, wouldn't fire, and fired again after 1.5 s of holding R. Passes solo and as a network client.
- Turret: 12 rounds onto the top turret disabled it; a gunner couldn't fire it; repaired from the mount with hold-E. Passes solo and as a network client.
- Turret mounts are small targets: in 90-second fights no gun took damage. Tunable through `mount_hit_radius`.
- Crew: the chin-turret gunner, solo and as a network client, was killed by 14 rounds, lost the station, and respawned on the keel at full health.
- Gondola: walked from the keel down the catwalk into gondola 1 and took the engine controls. The stand-in at gondola 3 answered FLANK by itself; ours waited until the reply handle moved, then spooled to full throttle.
- Climbs: autowalk climbs the top, nose and tail ladders onto their platforms.
- Gunnery autotest passes from the chin, a gondola roof gun, and the top, nose and tail turrets.
- All M1 and M2 autotests and the LAN test still pass.

**Still to do for M3**
- The girder and walkway kit (the art pass). Keel bay contents are grey-box: more bay types (food and ammo lockers, water tanks, the speaking tube) can follow the same pattern.
- ~~The bomb bay room. Its layout is **[Open]**, waiting on the user's sketches.~~ Built in M5 (§14).
- ~~Side catwalks: later, timing not set (DESIGN.md §5.3).~~ Built (2026-12-08):
  - `ShipGreybox._build_side_catwalks`, sizes in `ShipDims` (`side_catwalk_y`, `side_catwalk_x`, `side_catwalk_extent`). Floor 0.5 m below the hull axis, 0.5 m wide, outer edge 0.4 m in from the envelope, from a metre before the first ring ladder to a metre past the last. An invisible wall stands at the envelope side; the inside is open.
  - A 0.6 m cross-gangway at every ring ladder, at the same height, with a 0.8 m gap where the ladder passes. Players strafe off the ladder onto it.
  - Nav graph: each ring ladder is split at catwalk height, with a step-off point either side and a chain of points along each flank (`ShipNavBuilder._side_catwalks`).
  - Holes: hits within 20% of the radius of the axis are patched from the side catwalk (`GasDamage.Kind.SIDE`), on the cell's flank 1.3 m above the catwalk floor. `--autotest-holes` and `--autotest-dc` each include one.
  - Views `side_catwalk` and `side_gangway`.
- Gondola walls, glass and rails are grey-box.
- ~~Known quirk: walking forward along the keel into the turret-pit hatch drops you onto its ladder.~~ Fixed in M4: the hatches sit beside the walkway (§13).

### M3 commands
- Trim: `$GODOT --headless --path game -- --solo --no-enemies --autotest-trim`. Dropping the four forward bags trims the ship 3.7° nose up.
- Control surfaces: `$GODOT --headless --path game -- --solo --no-enemies --autotest-controls`.
- Holes on cell faces and tops: `$GODOT --headless --path game -- --solo --no-enemies --autotest-holes`.
- Views: `dorsal` (on the dorsal catwalk amidships), `dorsal_gun_ladder`, `quarters` (looking forward along the crew quarters) and `ballast_fwd`. `top_ladder` is now the foot of ring ladder 9.
- Jams: `$GODOT --headless --path game -- --solo --no-enemies --autotest-jam`. Turret damage and repair: `--autotest-turret`. Both also work as a client joining a host.
- Engine damage loop: `$GODOT --headless --path game -- --solo --no-enemies --autotest-engine`. `--debug-engine-fire` sets engine 1 alight after 1 s (pair it with `--view=gondola_0`).
- Crew death: `$GODOT --headless --path game -- --solo --no-enemies --autotest-crew`. It also works as a client joining a host.
- Gondola loop: `$GODOT --headless --path game -- --solo --no-enemies --autotest-gondola`. Since M4 the "stand-in" at gondola 3 is the AI engineer.
- Stations: `--station=` takes `Engine_0..3`, `GondolaGun_0..3`, `TopTurret`, `NoseTurret` or `TailTurret`.
- Views:
  - `gondola_N`: inside gondola N.
  - `gondola_walk_N`: on the keel at the catwalk door.
  - `top_ladder`, `nose_ladder`, `tail_ladder`: at the foot of each turret ladder.
- Check a climb with `--view=top_ladder --autowalk --report-after=22`.

---

## 13. M4 status (2026-12-08, in progress)

Branch `m3-ship-crew` (M4 work continues on it). AI crew for solo play, per DESIGN.md §4.2 and §4.4.

**Built**
- **Keel hatches moved beside the walkway** (user decision, 2026-12-08): the control-car and chin-turret hatches were centred on the keel and took the whole walkway, so the keel couldn't be walked without jumping them. Both now sit on the starboard side at x = 0.75, like the ring ladders, and the centre plank runs past them unbroken. The car's roof hatch, shaft and ladder moved with them (the pigeon crate went to port), and so did the turret pit's. The keel's sloped wall is cut low over each hatch and for 1 m aft of it, where a climber steps off, since there's no headroom that far out otherwise. Each hatch ladder's grab zone is a 0.35 m slot beside its rungs, so you take it already under the opening.
- **Nav graph** (`ShipNavGraph`, `ShipNavBuilder`; see §4.6 for the deviation from a navmesh): 321 points covering the keel, the control car (through the roof hatch and the partition door), the turret pit, the four gondola catwalks and aisles, the nose and tail ladders and platforms, all 17 ring ladders, the dorsal catwalk and the dorsal-gun ladder. Every station's stand point hangs off it. `attach_point` splits an edge to stop part-way, for example halfway up a ring ladder to patch a cell face.
- **Crew bots** (`CrewBot`, `CrewWalker`, `CrewData`): host-simulated, run at 4.5 m/s on errands (a player sprints at 6), climb at 1.6 m/s like players. Named, in khaki overalls and a peaked cap. Spawned through a `MultiplayerSpawner` like the fighters.
- **Default solo crew** (`CrewData.default_posts`) [Proposed], at their posts when the host starts: four gondola crew (one per gondola, starting on its gun; see §4.6), two gunners (chin and dorsal), a helmsman, an elevator man, a bomb aimer and three riggers on damage control: twelve in all (M5). `--no-crew` starts with none.
- **Stand-ins removed** (DESIGN.md §4.4): a gondola with a bot answers after the delay, with a player only when they move the reply handle, and with nobody it holds its throttle.
- **Taking over from a bot:** E on a bot-crewed station takes it ("Take over ..."). The bot steps aside to the nearest nav point, stands by, and retakes the post when you leave: it keeps its job until moved.
- **AI gunners:** see §4.6. A bot at a shot-out mount repairs it itself at a player's pace; a player can lend a hand on a bot-crewed mount.
- **Comms panel** (`CommsStation`) at the radio desk in nav/comms: W/S picks a crew member, A/D a post (every station outside the gondolas, "crew gondola N", "damage control", or "stand by on the keel"), Space sends. The HUD draws the roster with each bot's task. Sending a bot to a post another bot holds swaps the two (a gondola crew member's replacement takes over the gondola).
- **Damage control** (`Game.damage_jobs`, `CrewBot._dc_step`): every hold-E job system lists its jobs and where a worker stands (`bot_jobs()`). A bot on damage control takes the most urgent unclaimed job (fires, then gas leaks, engine repair, control cables, empty gun mounts; nearest first), walks there and works it for the same hold time a player would. Claims stop two bots taking one job. With nothing to do it stands by on the keel.
- **Speaking tubes** (`CommsStation.make_tube`): the same order panel at six more points: the bridge (port side by the partition, replacing the decorative horn), four along the keel on the port side (z −47, −1.5, 32, 62; the amidships one moved from −5 when the bomb bay went in) and one on the dorsal catwalk (z −5). Each is a brass horn on a pipe hung from the girders, over the walkway. Comms points aren't posts, so bots can't be sent to them.
- **Bridge standing orders and the AI helmsman** (`HelmsmanSim`, `WheelStation.order`): the panel has two more rows under the crew, a course for the helm (A/D in 10° steps) and an altitude for the elevator (50 m steps). Each wheel keeps its standing order, replicated. An AI at the helm steers for the course and an AI at the elevator wheel holds the altitude, turning the wheel no faster than a player can. An AI that takes a wheel with no order holds what the ship is doing. A player or bot at the helm switches the autopilot off as before.
- **Bot deaths** (DESIGN.md §4.5 [Decided]): bots have 100 health and enemy rounds hit them like players (crew outside the hull). A killed bot drops its post and job, lies for 8 s, then is removed for good. The HUD status counts AI crew and lists the lost. There's no replacement yet: the roster is M6.

**Verified**
- 78 unit tests pass (nav graph, walker, helmsman: holds a new heading within 2° and climbs 100 m without overshooting 15 m).
- Nav: all 19 stations reachable from the keel spawn; floor under every walked edge; no walls across any. The longest trip (tail to nose turret) is 113 m.
- Walk: five bots sent from amidships reached and crewed the nose turret, the dorsal gun, gondola 4's engine, the helm and the tail turret (slowest trip 32 s).
- Comms: the chin gunner went to the free nose turret; the gondola 2 engineer sent to the dorsal gun swapped with its gunner.
- Gondola crew (2026-12-11): gondola 2's bot starts on its gun; for a FLANK order it went to the engine controls, answered, and was back on the gun while the engines spooled up with nobody at the handle. It left the engine alone at 80% health, repaired it from 40% to full, then went back to the gun. With a fighter held in the gun's arc it stayed on the gun for 8 s and let a new order wait; when the engine caught fire it left the gun, put the fire out and went back, the order still waiting; it answered once the fighter was gone.
- Damage control: the two riggers patched a keel, a ladder-face and a dorsal hole, put out an engine fire, then repaired the engine and the rudder, in 57 s of game time.
- Bot death: 14 rounds killed the chin gunner, which freed the turret, was listed lost and was removed. The crew went from 8 to 7.
- In a 90 s fight the two bot gunners alone shot down 2 fighters. The two riggers can't keep up with heavy damage (32 of 47 holes still open after 90 s), so solo play wants the player's help or more riggers.
- Network: a joining client sees all 8 bots, 6 at their posts. All M1 to M3 autotests pass. `--autotest-damage` and `--autotest-walk` now need `--no-crew`, since the riggers patch the test's holes and the default crew holds the walk test's posts.

**Still to do for M4**
- Resupply tasks (DESIGN.md §4.4 [Proposed]): there's no ammo supply to fetch yet.
- ~~The default solo crew has no helmsman: the autopilot circles until you take the helm or send someone there.~~ The twelve-strong crew (M5, §14) includes a helmsman.
- AI gunners all have the same skill.
- A bot killed on a ladder stays where it died; no falling.

### M4 commands
- Nav graph check: `$GODOT --headless --path game -- --solo --no-enemies --autotest-nav`.
- Hatch ladders: `--solo --no-enemies --no-crew --view=ladder_base --autowalk --report-after=8` climbs from the car onto the keel; `--view=turret_ladder` does the same from the chin-turret tub.
- Bots walking to stations: `--solo --no-enemies --no-crew --autotest-walk`.
- Comms orders: `--solo --no-enemies --autotest-comms`.
- Gondola crew: `--solo --no-enemies --autotest-gondola-crew`. See the panel with `--solo --view=nav --station=Comms`.
- Damage control: `--solo --no-enemies --autotest-dc`.
- Bot death: `--solo --no-enemies --autotest-botdeath`.
- Speaking tube and helmsman: `--solo --no-enemies --autotest-helm`. From the amidships keel tube the riggers were sent to the helm and elevator (manned 18 s later), then a 60° turn and an 80 m climb were ordered; the ship settled on both by itself. See a tube with `--view=keel_mid --station=Tube_Keel_2`.
- `--no-crew` starts with no AI aboard (every station free). `--station=Comms` takes the comms panel.

## 14. M5 status (2026-12-08, in progress)

**Built**
- **Bomb bay** (`BombBay`, DESIGN.md §7.5): amidships in the keel, centred at z −5, just forward of the spawn point.
  - The keel catwalk runs straight through. Over the bay it loses its floor covers and side walls (and the keel frames, except at the bay's ends) and is railed at the plank's edges.
  - Four racks, two a side one behind the other, stand on the hull bottom right behind the railings, inside the keel's triangle. They're solid, and the catwalk between them is 0.69 m clear, so crew squeeze through. Each holds six WW2-style bombs (rounded nose, box fins, yellow band), two columns of three, nose forward. The stack is staggered: the outer column sits 0.2 m (half a row) higher, so the bombs nest.
  - One pair of clamshell doors (4.2 × 3.1 m, two of the envelope's panels across) fills a hole cut in the envelope. They're hinged at their outer edges and swing down 95° in 3 s. The frame's bottom longitudinal over the opening is left out.
- **Rack state** (`BombBaySim`, `BombData`): 24 slots, a door position, and a queue for sticks. Bombs leave bottom row first, alternating port and starboard, 0.35 s apart in a stick. Nothing releases unless the doors are fully open; closing them cancels the rest of a stick.
- **Bomb release panel** (`BombReleaseStation`, the station "BombRelease"): on the catwalk just forward of the doors.
  - S works the door lever; A/D choose Single, Stick of 6 or Salvo; W releases.
  - A lamp per bomb shows what's aboard.
  - The host owns the sim and replicates the loaded slots and the lever.
  - It isn't a comms post. The AI bomb aimer works the doors and drops from the bombsight instead (below).
- **Weight:** the ship is weighed off with a full load (24 × 113 kg = 2.7 t, `BuoyancySim.ordnance_mass`, placed at the bay for trim). Each bomb's weight leaves the moment it drops.
- **Falling bombs:** the host broadcasts each drop (slot, world position, ship velocity). Every peer flies the bomb, nose following its velocity, until it strikes an island top (`TestWorld.island_tops`) or the fog floor, where it bursts (`WorldFx.bomb_burst`).
- **Bombsight** (`BombsightStation`, `BombsightSim`): beside the release panel (user decision, 2026-12-10): forward of the doors on the port side of the catwalk, 0.8 m forward of the panel, so the aimer can step from one to the other. It used to stand aft of the doors on the starboard side.
  - Its view is an eyepiece (`assets/shaders/bombsight_lens.gdshader`): the screen is black but for a round lens. Barrel distortion bunches the view toward the rim, the rim darkens, and dark graduated crosshairs are etched across the middle (ticks every tenth of the radius, long ones every half).
  - The sight camera hangs under the hull (25° field of view) and swings so the crosshairs sit where a bomb let go now would land, with forward kept at the top. The landing point is the first island top under the ship the bomb would fall inside, else the fog floor.
  - `BombsightSim.predict_impact` steps the same gravity-and-drag model as the falling bombs, from the next bomb's slot with the ship's velocity.
  - W drops one bomb, S a stick, Space works the doors, all through the release panel's rules. It's a comms post: a bot posted there is the AI bomb aimer (below).
- **Target rings** (`TestWorld.targets`, `Game.net_targets_struck`, DESIGN.md §7.5): four concentric red-and-white discs, 30 m radius (`BombData.target_radius`), on every island. ~~The test sky now has just five islands.~~ Targets are now `BombTarget` nodes in the level (§15, levels). The host checks each bomb's landing point against the rings and replicates which are struck; struck rings turn black and the status line counts them.
- **AI bomb aimer** (`BombsightStation._physics_process`, `BombData` aimer settings): a bot at the sight opens the doors when an unstruck ring comes within 1.5 km and shuts them when none is left. It only moves the lever when that changes, so a player at the release panel can still override it. It drops one bomb when the crosshairs are within 60% of a ring's radius of its centre, then leaves that ring alone until the bomb has landed plus 2 s. The bombsight is now a comms post; the release panel still isn't.
- **Twelve crew:** the default crew gains a helmsman, an elevator man, the bomb aimer and a third rigger. With a helmsman aboard the autopilot is off from the start and the ship holds its heading. `--autotest-bombs`, `--autotest-bombsight`, `--autotest-target` and `--autotest-controls` now need `--no-crew` (the aimer works the doors; the controls test needs the autopilot's rudder).
- **Differential thrust** (`EngineSim.differential`, `ShipMotion.differential`): the thrust split between port and starboard gondolas (-1..1) adds a turn rate of up to `ShipData.max_differential_yaw_rate_deg` (3°/s) at any speed, building up with `differential_yaw_response` (0.5/s). Before this only the summed throttle reached the motion, so splitting the engines did nothing. Checked by `--solo --no-enemies --autotest-pivot` (port Astern, starboard Flank: 34° to port in 20 s).
- **Debug keys** (`DebugTools`, `scripts/ui/debug_tools.gd`), listed on the status line: F1 turns enemy fighters on/off (host only; off also clears the sky), F2 is an outside orbit camera in ship space (mouse orbits, wheel zooms, the player stands still meanwhile), F3 hides the HUD. `--debug-orbit` starts in the orbit view; `--autotest-debug` checks all three.
- **Streamlined control car** (`ShipGreybox._build_car_shell`): a generated shell replaces the box walls.
  - In cross-section the straight sides curve round (0.75 m radius) into a flat belly 0.35 m under the floor. The nose is rounded in plan over 1.6 m, down to 10% of the width at a flat glazed tip: almost a half circle (was 55%; rounder to match the reference cars in M7). The engine telegraphs moved 0.55 m aft, to 1.0 m behind the tip, to stay inside the curve.
  - The bridge is glass all round (mesh `Bridge_glass`), floor to ceiling, round the curved lower edges, across the nose and over the forward 2 m of roof. Brass mullions follow the curve about every metre.
  - Nav/comms is metal (`ControlCarShell`) with its band of windows. The floor narrows through the nose. Collision is invisible walls following the plan, plus a roof over the glazed part.
  - `--camera=car` looks at it from off the port bow.
- The amidships keel speaking tube moved from z −5 to −1.5, out of the bay.

**Verified**
- 91 unit tests pass (8 for the racks and doors, 1 for dropping ordnance, 4 for the landing-point prediction).
- Bombs: shut doors held a release. The doors opened in 3 s. A single and then a stick of six dropped, and ordnance aboard went 2712 → 2599 → 1921 kg. All 7 bombs burst in the fog floor about 10 s after release, from 600 m. The doors then shut.
- Every M1 to M4 autotest and the LAN test still pass.

**Still to do for M5**
- ~~Bombsight station~~ (done: reticle only, DESIGN.md §7.5); ~~ground targets~~ (target rings for now; mission targets with M6); ~~an AI bomb aimer~~ (done).
- Reloading the racks from the magazine; the magazine itself.
- Falling bombs only hit island tops and the fog floor, not island sides or buildings, and do no damage yet.

### M5 commands
- Bombs: `$GODOT --headless --path game -- --solo --no-enemies --autotest-bombs`.
- Bombsight: `--solo --no-enemies --autotest-bombsight`. From the sight: doors opened, one bomb dropped from 600 m, and it landed 0.01 m from the reticle 11.3 s later. Over an island (`--debug-over-island` parks the ship 400 m above the nearest one) it landed on the island top, 0.01 m from the crosshairs. Look through it with `--station=Bombsight --debug-bay-doors`.
- AI bomb aimer: `--solo --no-enemies --autotest-aimer`. With the ship parked over ring 0, the default crew's aimer opened the doors and struck the ring with one bomb.
- Target rings: `--solo --no-enemies --autotest-target`. The ship was lined up from the bombsight 400 m over ring 0 and dropped one bomb, which landed 0.1 m from the ring's centre and struck it (1/5). `--debug-over-island` now parks the ship over ring 0's island.
- Views: `--view=bomb_bay` (forward end of the catwalk, looking aft) and `--view=bomb_bay_port` (facing the port racks). `--camera=bay` is a fixed camera under the bay. `--debug-bay-doors` opens the doors after 0.5 s. Take the panel with `--station=BombRelease`.

---

## 15. M7 status (2026-12-08, in progress)

**Done**
- **Control car model** (build order item 1, §5.4): `blender/scripts/build_control_car.py` builds the bridge, nav/comms, the hatch shaft and ladder up to the keel, the hangers, and the chin-turret mount (tub, hangers, shaft, ladder). It exports `game/assets/models/control_car.glb` in ship space.
  - The script copies the `ShipDims` and `ShipGreybox` numbers it needs at the top, so keep them in step. Geometry is written in Godot ship space and converted to Blender as it goes.
  - Objects: `ControlCar_shell` (solidified 5 cm outward, `M_CarSkin` outside and `M_CarPaint` inside), `Bridge_glass` and `NavComms_glass` (`M_Glass`), `ControlCar_frames`, `ControlCar_trim` (plating, rivets, fender), `ControlCar_floor`, `ControlCar_interior`, `ControlCar_shaft` and `ChinTurret_mount`. Marker empties sit at each station and ladder.
  - Styling comes from photos of real control cars: dark framing in panes about 0.5 m wide, lapped strakes with rivet rows, arched nav/comms windows with wood trim inside, a belly rubbing strake and a leather buffer under the car. The bridge stays glazed floor to ceiling (DESIGN.md §5.2).
  - **Perforated aluminium girders** (`Part.perf_web` / `Part.girder`: a web with real round lightening holes between two flanges), after photos of the Graf Zeppelin's control room. They're laid out as a real frame in which every member ends on a node:
    - Two rings follow the glazing: the console ring (lower chord, f + 0.91, with a shelf on top) and the head ring (upper chord, f + 2.1).
    - Both rings are bracketed to the window frames at every frame station. Girder posts carry the console ring off the floor there.
    - Diagonals only join nodes on neighbouring frames: console to head ring in the side bays, a V in the nose, and one under the port console.
    - Three overhead beams sit on head-ring nodes at ZF + 1.6, 2.6 and 3.6, with gussets, and hang from the roof ribs.
    - The repeater dials bolt to the forward beam. The gas-valve pull chains hang from a bar bracketed off the middle beam, between the starboard panels.
    - The helm pedestal is tied forward to the console ring.
    - The helm and elevator pedestals are box girders. All of it is in `ControlCar_girders`, material `M_Alu`.
  - The upper edges of the roof are rounded (0.3 m). Nothing walks there, so the grey-box collision stays square.
  - The interactive parts drawn by the stations (wheels, telegraphs, gas-valve and ballast panels, tube horns, comms board, turret gun) aren't modelled.
- **In Godot:** the car is a `ControlCarArt` instance in `ship.tscn` (§5.3). Its colliders, ladders and stations are nodes in `ship.tscn` too (§5.3). The import script turns fog off on its materials and gives `M_Glass` the game's glass material, where the window-rain shader will go (§5.2).
- The nose is rounder (§14, streamlined control car). The engine telegraphs moved to 1.0 m behind the tip.
- **Turret gun model** (brief §6): `blender/scripts/build_turret_gun.py` exports `game/assets/models/turret_gun.glb`, used by every `TurretStation` (chin, dorsal, nose, tail and the four gondola guns).
  - Three objects about their own pivots: `Gun_mount` (pintle post, base flange, gussets) at the station origin, `Gun_yaw` (swivel collar, yoke, trunnions, travel lock) and `Gun_pitch` (the gun) at the yaw pivot 1.3 m up. `TurretStation._attach_model` reparents them onto the station, its `Yaw` and its `Pitch` nodes, so the slew and elevation are unchanged. Without the `.glb` it draws the grey-box gun.
  - The look: a riveted stamped receiver with a hinged top cover, Browning-style back plate, spade grips and butterfly trigger, an MG42-style slotted cooling jacket with a carry handle, cooling rings, and a DP-style flared cone flash hider 2.0 m ahead of the trunnions (where `Muzzle` is). A belt runs from the olive ammo box into the feed tray. An anti-aircraft ring sight and bead foresight sit on the sight camera's line (0.34 m above the bore).
- **Engine gondola model** (build order item 4, brief §3): `blender/scripts/build_engine_gondola.py` exports `game/assets/models/engine_gondola.glb`, one module for all four.
  - Built as a starboard gondola about its centre. `ShipGreybox._build_engine_gondolas` places a copy at each `gondola_centre(i)` and mirrors it (`scale.x = -1`) for the port ones. The grey-box room's visuals are off when the model is there; its collision, struts, catwalk and stations stay.
  - The shell: a rounded section with a band of windows along both walls that wraps round a glazed, rounded bow, and a tail cone round the propeller shaft. The gun window and the catwalk door are open gaps in it. It's solidified 4 cm outward (`M_CarSkin` outside, `M_CarPaint` inside). Glass is `EngineGondola_glass`.
  - Structure (`EngineGondola_frames`): lattice (Warren-truss) ribs at every frame station, which also frame the gun window and the door, lattice stringers at knee, sill and window-head height along both walls, and a lattice keelson under the roof. Lattice rather than perforated here, after the engine-car photo, and it costs a third of the faces.
  - Two inline six-cylinder engines in the grey-box blocks: crankcase and sump on floor bearers, cylinders with water jackets and heads, pushrods, an overhead camshaft cover and water rail, the intake manifold and two carburettors on the aisle side, magnetos and a water pump at the front, flywheel and clutch housings at the back. Each engine's exhaust stubs feed a manifold that rises at the forward end, curves up through the roof (copper bands at the joints) and runs aft to a silencer on the roof.
  - The shared gearbox at the aft wall takes both clutch shafts into a tower that drives the propeller shaft, with a clutch lever per engine. Each engine has a throttle lever on a quadrant and a tachometer over its forward end. An oil tank sits above the gearbox.
  - Fittings: chevron grating down the aisle between the engines, checker plate elsewhere, forward cabinets either side of the engine telegraph, a gauge board and speaking tube, a fold-down metal seat, fuel and oil cans, ammo boxes by the gun, a leather pad on the gun-window sill and a rolled canvas shutter, a fire extinguisher, grab rails at the door, fuel lines, caged lamps. Outside: strut fittings, a roof walkway strip, rubbing strakes and a leather buffer under the belly.
  - `EngineGondola_prop` is a separate object at the hub: a laminated two-blade wooden propeller with brass-sheathed tips, 2.3 m radius. `ShipGreybox._process` spins each one with its gondola's replicated throttle (`ShipController.engine_throttle`, up to 5 rev/s, backwards when astern), so clients see it too.
  - The struts up to the hull and the catwalk are `build_gondola_rigging.py` (below).
  - Both scripts import the control car script as their helper kit (`Part`, `girder`, materials); its build only runs when it's the main script.
- **Layout dump.** The keel and the gondola connections curve with the hull and are cut by hatches, doors, ladder shafts and the bomb bay, all worked out in `ShipGreybox`. So the Blender scripts don't copy that logic: `ShipGreybox.layout` records it as the grey-box is built (keel segments with their hatch / door / shaft / bomb-bay flags, keel lamps and ends, each gondola's hangers and catwalk ends), and `--dump-layout` writes it to `blender/data/ship_layout.json` and quits. Rerun it, then the scripts, whenever the grey-box changes.
- **Keel model** (build order item 3, brief §2): `blender/scripts/build_keel.py` exports `game/assets/models/keel.glb` in ship space, in chunks about 20 m long (`Keel_00`...) so Godot can cull them, plus `Keel_lamps` and `Keel_ends`.
  - Per segment: the walkway plank (a perforated aluminium plate, three rows of holes, solid riveted edge strips with turned-down flanges, its top at the keel floor), boards across the floor beside it (the grey-box's cover), a brass coaming round each floor hatch and a sill plate at each gondola door.
  - Structure, after `refs/keel-crew-quarters.jpg`: lattice A-frames (legs, apex gusset, a floor beam under the boards) on the 2.5 m bay grid and at hatch edges, lattice posts at the gondola door edges, lattice longitudinals at both base corners and under the apex, and in each side wall a lattice diagonal (alternating, as in the grey-box) and a pair of crossed bracing wires. None across a gondola door; only the base girder beside a ladder shaft.
  - Caged lamp fittings hang from the apex at the grey-box's lamps. The ends are canvas bulkheads on a lattice frame.
  - Over the bomb bay: the plank railed both sides (stanchions, two brass rails and a kick rail), the base and ridge girders, and A-frames only at the bay's ends.
  - About 180,000 faces. Looking down the keel (`keel_mid`) runs at 21.7 ms a frame on the Intel integrated GPU; the bridge is still about 27 ms.
- **Gondola connections** (`blender/scripts/build_gondola_rigging.py` → `gondola_rigging.glb`, ship space, one object per gondola):
  - Suspension: fore and aft, a streamlined (teardrop-section) strut from the hull to the roof's centre line, where the grey-box strut was, and an outboard strut from higher on the hull to the roof's outer edge. Crossed bracing wires between each pair and between fore and aft, drag wires to the gondola's ends, and fittings at the hull and the roof.
  - The catwalk: a deck with anti-slip cleats on two lattice stringers, stanchions both sides with a brass handrail at 1.0 m and a mid wire, and hanger wires up to the hull.
  - **Opening in the envelope:** near the keel the hull's underside is almost flat, so the catwalk leaves through the belly about 0.6 m out from the keel door, and a walker's head clears the envelope about 3 m further out. `ShipGreybox._envelope_door` works that out (where the stringers, 0.4 m under the deck, and a head, 2.2 m over it, cross the envelope) and `_build_envelope` leaves that stretch out, with extra cuts all the way round so there are no cracks. The rigging script puts a steel coaming round it on the hull.
  - With the model, the grey-box struts and catwalk are visuals-off; the catwalk's deck and rail collision stay.
- **Hull internals** (`blender/scripts/build_hull_internals.py` → `hull_internals.glb`, ship space, from the layout dump, which now also records the frame rings, every ladder, the gun platforms, the dorsal and side catwalk segments, the cross-gangways and their lamps):
  - The frame: each main ring a lattice girder with gussets at its joints, lattice longitudinals on every second side, crossed shear wires in the panels (none under the keel, over the dorsal walkway, over the bomb-bay doors or where a gondola catwalk leaves the hull).
  - The dorsal catwalk's invisible guards stand a body's radius (`ShipGreybox.PLAYER_RADIUS`, 0.3 m) out from the plank's edges: the plank is barely wider than a capsule, and guards at its edges left too little room to walk. `--autotest-dorsal` walks it forward past several landings.
  - The dorsal catwalk (minimal, after `refs/hull-catwalk.jpg`): one perforated plank on a single lattice girder, hung from the rings on wires; a wire handline on thin stanchions, port side only; cleated plates for the ladder landings; lamps hung on wires from the hull.
  - The dorsal gun position (after `refs/dorsal-platform-photo.webp`): a deck of fine steel slats with a canvas skirt down to the envelope, so it reads as let in; the envelope's fabric folded back round the opening, a soft roll along each side highest at the forward corners and dying away aft, with a rope along its crest, and a low lip across the front; a single wire on thin stanchions round the open sides; slatted standing crescents round the gun and aft to port; a centre board; the hatch coaming with its lid thrown open aft. `--camera=dorsal` looks at it from above and aft.
  - The side catwalks: a cleated aluminium plank on a lattice stringer under its outer edge, bracketed to the hull, no inner rail; lamps on arms from the hull. The cross-gangways: a cleated plank on two lattice stringers, hung from the ring above by wires carrying a rope handline.
  - The ring ladders are rope ladders (DESIGN.md §5.3): wooden rungs lashed between two ropes, shackled at the keel and lashed to the dorsal catwalk. The dorsal-gun, nose and tail ladders are steel. The gun platforms: slatted decks with a brass coaming round the ladder hole, stanchions, a top rail and two wires; 
  - About 165,000 faces in 93 objects (chunked for culling). With the model `ShipGreybox` turns the grey-box frame rings and longitudinals, catwalks, ladders and platforms visuals-off; their collision and the ladder areas stay. The gas cells stay grey-box.
- **Bomb bay** (`blender/scripts/build_bomb_bay.py` → `bomb_bay.glb`, from the layout's `bomb_bay` entry). In `ship.tscn`, `BombBay` holds its parts as `ArtPart`s: the racks and frame, the doors under the `BayDoor_Port` / `BayDoor_Starboard` pivots, and a `Bomb_NN` per slot. A falling bomb is a copy of `Bomb_00` (`make_bomb()`), taken off the interior layer so it fogs.
  - The bomb: ogive nose with a fuze, parallel body, tapered tail with four fins and a box ring, a yellow band, a suspension lug.
  - The racks: steel uprights, top frame and bracing, and over each station a hanger bar, release unit, shackle and two pairs of padded sway braces.
  - The doors: four lapped skin strakes with rivet rows, ribs inside, hinge knuckles. The frame: skirts up to the hull, coamings, hinge rails and actuator rods.
  - The racks' collision boxes are unchanged.
- **Wheels** (`WheelStation._build`): the helm and elevator wheels are aluminium now: a rim, a web with eight lightening holes (`WheelStation.perforated_ring`), three spokes, and a wooden knob on the rim that shows how far the wheel is turned. Same size as before.

**Verified**
- 109 unit tests pass (including `test_sky_lighting` and `test_lightning_sim`). `--autotest-fog`, `--autotest-net` and `--autotest-host` pass with the sky changes. `--autotest-nav` (561 points, nothing unreachable, no walked edge without floor), `--autotest-bridge` and `--autotest-helm` pass.
- The views `bridge`, `bridge_stbd`, `nav`, `ladder`, `ladder_base` and `turret`, and `--camera=car`, look right.
- Gondola and gun pass (2026-12-09): the views `gondola_0` (port, mirrored) and `gondola_1` (starboard) and `--camera=gondola` look right.
- **Detail pass, control car (2026-12-10, the user's call: "real actual models with plenty of detail"):** the target is the *density* of a WWII bomber-nose sim interior (exposed frames and rivets, equipment boxes covered in knobs, toggles, placards and screws, cable and pipe runs, upholstery), in Lift's own style (cream paint, brass, wood, leather, aluminium). Textures and the grade stay out for now; this is modelling.
  - `blender/scripts/detail_kit.py`: the shared detail helpers (rounded boxes with a crowned face for cushions, lathes along any axis, tori, bent tubes, hex bolts, dome rivets, bolt rings, perforated discs, extruded text, dial gauges with ticks and numbers, knobs, handwheels, valves, flanges, wire mesh). Later spaces should reuse it.
  - The car script is split by space: `car_bridge.py` (helm and elevator stands with gearboxes and cables, compass binnacle, elevator instrument board, repeaters, pull chains, clock, chart, speaking tube, blinds, partition panels), `car_navcomms.py` (radio desk with receiver, transmitter and power units, chart table, chairs, bunk, water tank, pipe runs, gauge board, pigeon crate, wainscot, curtains, fittings), `car_turret.py` (the steel ladder kit, the shaft trunk and hatch lid, the chin-turret tub with treadplate, coaming roll, frames, ammunition racks and telephone, streamlined hangers) and `car_exterior.py` (hanger struts with clevis ends, handling rails, navigation lamps, drip mouldings, venturis, roof vents, trailing-aerial fairlead and roof aerial, landing lamp, outside thermometer, builder's plate, belly plating). New object: `ControlCar_exterior`. The car is about 650k triangles.
  - **Station props** (`build_station_props.py` → `game/assets/models/station_props.glb`): telegraphs (body, handle, needle), the wheels, the gauge, the gas-valve and ballast panels and their levers, the speaking-tube horn and the ship's telephone, each modelled about its own pivot. Each station scene shows them as `ArtPart`s (pick the part in the inspector); the moving parts (handles, needles, levers, toggles) are named nodes the station code turns. The grey-box fallbacks are gone.
  - `build_turret_gun.py` is redone at the same density (stamped receiver with rivets, top cover with hinge and latch, belt of modelled rounds and links, spent-case bag, spade grips, slotted jacket, finned barrel, cast yoke, gusseted pintle with a foot ring).
  - New views: `nav_aft`, `nav_port`, `nav_stbd` and `bridge_port`.
- **Detail pass, gondolas, keel and bomb bay (2026-12-10), same bar:**
  - **Engine gondola** (`gondola_detail.py`, used by `build_engine_gondola.py`): the engines (ribbed crankcase and finned sump, jacketed cylinders with heads, rocker covers, pushrods, twin plugs and leads, flanged exhaust stubs into a lagged manifold and a banded roof silencer, magnetos, water pump and header tank, carburettors with float bowls and a throttle quadrant, a tachometer facing the aisle, a maker's plate), the gearbox and clutch quadrants, the oil tank, and the room (lockers, gauge board, speaking tube, folding seat, fuel cans, ammunition, workbench, grab rails, fuel lines, caged lamps), plus the roof radiator, walkway, rubbing strakes and buffer outside.
  - **Port gondola:** port gondolas now load their own model, `engine_gondola_port.glb`: the starboard build mirrored in Blender by `detail_kit.mirror_part`, which reflects each piece of lettering back so it still reads. `ShipGreybox` uses it for port gondolas (no negative scale) and spins port props the other way. It falls back to the old flip if the file is missing.
  - **Gondola rigging** (`build_gondola_rigging.py`): bracing wires with thimble eyes and brass turnbuckles, forged strut ends with forks and pins, doubler plates at the hull fittings, deck cleats, turned stanchions and a brass handrail on the catwalks.
  - **Keel** (`keel_detail.py`, used by `build_keel.py`):
    - The lattice is now channel chords with flat-bar lacing and a gusset at every node, and the A-frame joints are riveted. Every girder built with `lattice` gets this, the gondola catwalks included.
    - Services run the length of the keel: a cable tray with junction boxes on the starboard side, and the fuel and water mains with clips, flanges and a drain cock on the port side. Under the ridge are four control cables over sheaves at every frame, with tags, and the lighting conduit.
    - Fittings on the frames: frame numbers at the main rings (metres from the stern), extinguishers, telephones, first-aid boxes and placards. The lamps are caged bulbs.
    - About 660k faces in 13 chunks (`keel.glb`, 56 MB).
  - **Keel bays' contents** (`build_keel_props.py` → `keel_props.glb`): a folding cot with a blanket, pillow, kit bag and boots; a folding table and bench with mugs, cards and a flask; a hammock with spreaders and ropes; a ballast bag (gores, bands, net, filler, dump valve, stencil, chain sling); a riveted fuel tank (straps, filler, vent, sight gauge, outlet cock, stencils).
    - The props are `ArtPart`s under `KeelBays` in `ship.tscn`, each at its old position, turning the port ones half round rather than mirroring them so the stencils read. The box colliders are unchanged.
    - Each ballast bag is pivoted at its top, so it shrinks up into its sling as it drains.
  - **Bomb bay** (`build_bomb_bay.py`): the bomb gets an armed vane fuze and safety pin, weld seams, a filling plug, stencils, a tail fuze, a braced box tail and a riveted lug. The racks are angle-section, with bolted feet, riveted joints, release units with manual levers and harness leads, sway braces with screw adjusters, rack numbers and station tags. The doors have riveted laps, angle ribs and gussets. The frame has a stiffened skirt, hinge brackets with pins, screw-jack telescopic actuators, a door winch with a handwheel and position plate, and a bomb hoist (runway beam, trolley, chain block).
  - **Hull internals** (`build_hull_internals.py`): the frame picks up the keel's girder sections. The ring joints are riveted gussets with wire lugs, and the shear wires and gangway hangers have turnbuckles. The dorsal catwalk has turned stanchions in bolted sockets and a rope handline. The side-catwalk brackets are angle sections with riveted joints and hull pads. The rope ladders have turned rungs, marline lashings and spliced eyes shackled to padeyes. The steel ladders use the car's ladder kit, and the lamps are caged bulbs on a flex. About 550k faces (`hull_internals.glb`, 45 MB).
  - **Gas cells:** `build_gas_cells.py` → `gas_cells.glb`, instanced by `ShipGreybox` in place of the grey-box cylinders (`layout["gas_cells"]` gives each cell's ends, axis and radius). The skin is a welded grid split along a diamond net, so it pillows between the cords; the cords are low ridges along the creases. About 350k faces, 18 MB.
  - **Platforms and domes:** `platform_detail.py` (ammo racks, signal lamp, speaking tube, hatch, jackstay, rope coil, kit bag, gun ring) detail the dorsal gun platform, the nose and tail walkways and the domes.
  - **Outer cover:** seam tapes on the envelope's inside face (`layout["envelope"]` gives the doorways to leave clear).
  - **New views:** `dorsal_gun`, `nose_walk` and `tail_walk`.
  - **Bomb-bay stations and chains:** the bomb release panel and the bombsight are station props now (`BombRelease_body`, `_lever`, `_selector`, `Bombsight_body` in `build_station_props.py`).
    - **Release panel:** a rack diagram with a bezel round each bomb lamp, a mode dial whose knob turns with the chosen mode, the door lever on a notched quadrant, a guarded release button, master and lamp-test switches, an instruction plate and a handset.
    - **Bombsight:** a floor collar and sighting tube, a gimballed head with an eyepiece and brow pad, range and drift drums, spirit levels and a stopwatch.
    - **Chains:** `detail_kit.chain` builds real chains from interlocking oval links, each turned 90° to the last, and can hang them in a sag. The bomb hoist (stowed overhead) and the ballast-bag slings use it.
    - **New views:** `bomb_panel` and `bombsight`.
  - **Engine telegraph repeaters** (2026-12-10): the engine station in each gondola is a station prop now (`EngineTel_body`, `_order`, `_handle` in `build_station_props.py`).
    - **Repeater:** a cast foot, a black-enamelled column with brass collars and an inspection door with an "ANSWER EVERY ORDER" plate. The dial spans `EngineStation.setting_angle`'s 240°, with notches in the bezel for the reply handle's spring catch. It has a red order pointer, a hooded dial lamp, and the order cable up to the roof.
    - **Around it:** an order bell on the starboard side, and the tachometer on a bracket to port with its flexible drive down to the floor. The tachometer moved from starboard to port because it covered the REVS gauge on the gondola's own engine board. An engine log on a clipboard hangs below it.
  - **Build speed:** `Part._solid` now turns an unwelded part's faces outward once, in `finish()`, instead of on every solid. `recalc_face_normals` walks the whole mesh, so per-solid calls made builds quadratic: the detailed keel built in about 7 s instead of more than 15 minutes.
- Keel and connections (2026-12-09): the views `keel_mid`, `quarters`, `gondola_walk_1` and the new `catwalk_1` look right. 109 unit tests and `--autotest-nav`, `-gondola`, `-walk`, `-bombs`, `-dc`, `-damage`, `-holes`, `-net`/`-host` pass.
- **Fog wash-out fixed (2026-12-10):** Godot's height fog depends only on how far a surface is below `fog_height`, not on its distance from the camera. With the fog ceiling 120 m above the fog floor, flying low or sinking washed out the room you were standing in. `TestWorld` now keeps `fog_height` at least 2 m below the camera, so height fog only greys what's below you. Inside the fog floor the distance fog closes in at `IN_FOG_DENSITY` 0.06 (was 0.12): nothing past about 50 m shows, but instruments a few metres away stay readable (DESIGN.md §6.5).
- **Known: "7 RIDs of type Texture were leaked" at exit** (since the lighting pass). It comes from the nav/comms room's `ReflectionProbe` (`ShipGreybox`, the `NavCommsProbe`): without it the warning goes. The probe's reflection atlas belongs to the 3D world's scenario and Godot 4.7.2 frees it after the rendering device has shut down. Freeing the probe on exit, switching it to update always and swapping in a fresh `World3D` on exit don't help, and 4.7 has no call to release a scenario's atlas. It's harmless: it happens only at shutdown, once per run. Fix by removing the probe (losing its box-projected reflections in nav/comms) or with a Godot update.
- **Rescale to LZ 127 (2026-12-09, the user's call):** `ShipDims` now holds the Graf Zeppelin's size (236.6 × 30.5 m) and an outline table (`PROFILE`) measured off `refs/graf-zeppelin-plan.webp` (Hermite-interpolated); the blender kit reads the same table from the layout dump instead of keeping a copy. Rings come from the plan's ring stations (`RING_STATIONS`, non-uniform), so `frame_spacing()` is gone: use `cell_length(i)`. The keel also stops where the tail cone narrows under `KEEL_MIN_RADIUS`. Hand-placed positions moved with the new length (control car −71, gondolas midway between rings, bomb bay −6, quarters, fuel tanks, ballast bags, speaking tubes). The nose and tail guns sit in framed glass domes capping the hull's tips, where the envelope ends in a clean circular cut at 1.9 m radius (`ShipGreybox.end_turret_centre`, `_end_turret`), reached by platforms at the side catwalks' height; the gas cells are drawn short of those platforms. The fins are LZ 127's outline (`build_fins.py`, from the layout's `fins` entry). LZ 127's axial corridor was built and then dropped (tunnelling the cells for it rendered badly, and it wasn't wanted).
- **Fine-tooth-comb polish pass (2026-12-10, `art-polish-list.md`):** the user's review list, worked through item by item (item 4, ballast release, deferred: a hidden outlet below is fine for now).
  - **One girder family** (`girder_kit.py`, the brief's How to work): rolled lipped-channel beams with a line of round holes (`_cell_outline` keeps the hole rings clean on shallow cells), riveted knees, cleats and splices. It replaces the lattice in the keel, the hull frame (rings 0.24 m, longitudinals 0.18 m, cleated into the rings), the engine gondolas and the bridge.
  - **Gameplay-side moves:** the nose and tail ladders sit `ShipGreybox.END_LADDER_INSET` (0.5 m) in from the keel's ends, aft of (or forward of) the keel's end A-frame leg, which carries them on brackets. The dorsal gun's ladder faces forward (you climb looking at the gun and step forward onto the platform), with its landing aft of the rungs; the nav graph steps off forward of the hole. `_envelope_openings()` cuts the cover over the control car hatch, the chin turret hatch and the dorsal hatch (in `layout["envelope"]["doors"]`). The chin turret's hangers moved clear of its shaft. The fuel tanks' positions are `KeelBays.FUEL_TANK_X` / `FUEL_TANK_LIFT` and go to the layout as `fuel_tanks`.
  - **Art fixes:** fuel tanks in cradles on bearers from the keel with a post to the hull, strapped, and fed to the port main (starboard tanks under the floor); keel fittings on stand-off brackets clear of the leaning legs; the gondola gauge board narrowed clear of the frames; platform lamps every 8 m, alternating sides; the nav/comms radio cables stepped over the cornice; a hatch trunk down through the envelope from the dorsal hatch (riveted lip, the cover clamped by a bolted frame, a caged lamp, grab hoops); the bridge glass-roof frame as one grid; the blinds rehung between the glass and the girders; the binnacle's quadrant spheres dropped; new helm and elevator wheels.
  - **`Wheel_wheel` never loaded:** Godot's glTF importer reads a `_wheel` (or `-wheel`) node-name suffix as a `VehicleWheel3D`, so the mesh was never found and both wheels drew their grey-box fallback. The part is `Wheel_body` now. Avoid the importer's suffixes (`_col`, `_noimp`, `_rigid`, `_vehicle`, `_wheel`, `_navmesh`, `_occ`, `_loop`, …) in exported part names.
  - **Free camera:** `--camera-at=x,y,z --camera-look=x,y,z` (ship space) for close-up checks without adding a view.
- Hull internals and bomb bay (2026-12-09): the views `dorsal`, `side_catwalk`, `side_gangway`, `top_ladder`, `bomb_bay`, `bomb_bay_port` and `--camera=bay --debug-bay-doors` look right. 109 unit tests and every autotest pass (nav, gondola, walk, bombs, bombsight, aimer, target, crew, botdeath, dc, damage, holes, bridge, fog, net/host). Frame times: keel 20.4 ms, dorsal 18.5 ms, side catwalk 17.9 ms, bomb bay 20.0 ms, bridge 25.6 ms. Two test fixes:
  - `--autotest-aimer` had failed since the lighting pass: it lines the ship up from `display_pose`, which only follows the motion on a rendered frame, and the test runs before the first ones, so its three corrections stacked and parked the ship 2.5 km off. It now moves `display_pose` with the ship.
  - `--autotest-crew` checked that the turret's occupant was 0 just after the gunner died, but an AI gunner can take it over within that time; it now checks that the dead player let go of it.

**Still to do for M7**
- The detail pass is done over every space. What's left is polish where play-testing shows it's thin.
- Model size: the detailed glbs total about 205 MB with the gas cells (keel 56 MB, hull internals 45 MB, car 25 MB). If load times or LFS bandwidth suffer, mesh compression on export (Draco or meshopt) or instancing the repeated parts (rivets, lamps, lattice bays) would cut that.
- The window-rain shader on `M_Glass`; audio (thunder with the lightning).
- **Directional shadow cost (found in the lighting pass, not fixed):** the sun's or moon's shadow cascades redraw the whole dense ship every frame, about 10 M shadow primitives in a gondola view. This is because the world (the island MultiMesh) moves through them. Splitting the island buildings into smaller MultiMeshes, or keeping the islands out of the sun's shadow casters near the ship, should cut most of that.

**Lighting (M7, first pass)**
- **Sky state [Decided range, DESIGN.md §10.1]:** `Game.net_sky` = (hour 0-24, cloud cover 0-1, storm 0-1). The host sets it and it replicates with the other `net_` properties, so every peer lights the same sky. In play the host runs the clock and the weather on (the level's `TimeOfDay`, Levels below) and moves `net_sky` in steps of `Game.SKY_STEP` (0.003), so the sky isn't re-lit (which rebuilds its radiance) or re-sent every frame.
- **`SkyLighting`** (`scripts/sim/sky_lighting.gd`, tested in `test_sky_lighting.gd`) is a pure model that turns the state into everything the look needs:
  - the sun's path: rising in the east (+X), south (+Z) at midday, setting in the west, with the moon taking over at night
  - light colour, strength and shadow softness
  - sky colours, the sunset glow, the sun's disc and the stars
  - exposure, fog colour and density, the fog floor's colour, and the clouds' number and colour
  
  Its tunable values are in `SkyData` (`scripts/data/sky_data.gd`).
- **`TestWorld.apply_sky`** applies it to the sun (a `DirectionalLight3D` in world space), the sky fill lights (`SkyFill`, below), the sky shader, the fog, the fog floor and the clouds. `sky.gdshader` gets directions in world space; `environment.sky_rotation` keeps them right as the ship turns (checked at heading 270).
- **Environment** (`Game._make_environment`):
  - AgX tonemapping, so the bright sky and polished metal don't clip to white.
  - **No ambient light [Decided] (the user, 2026-12-11):** `ambient_light_source` is Disabled in `sky_environment.tres`. Setting the energy to 0 isn't enough: with the source left on Sky, Godot still added sky light at energy 0. Environment ambient isn't blocked by the hull, so it lit the inside of the envelope like the outside; a try with interior `ReflectionProbe` ambient zones leaked at their edges and was dropped. The sky fill lights below replace it. SSAO gives contact shadows and SSIL light bounced off floors and walls.
  - **Sky fill lights [Decided] (the user, 2026-12-11):** `SkyFill` (`scripts/world/sky_fill.gd`, a node in each level and in `ship_preview.tscn`) holds four `DirectionalLight3D`s, North, East, South and West, `elevation_degrees` (15) above the horizon. They're fixed to the world, so the light on the ship shifts as it turns. Each takes the sky's colour in its direction (horizon to zenith, plus the sunrise and sunset glow, as `sky.gdshader` draws it), so the sunward side is warmer and they fade with the sky at night. `energy` (0.35) scales all four. They cast soft shadows (orthogonal, 150 m, blur 4) and have specular 0, so only the sun and the lamps make highlights. Because they cast shadows, the sky lights only what it can reach: windowed rooms and gondolas get side light through their windows, open decks get it all round, and anything closed off (the inside of the envelope) stays dark except for the lamps and the glow through the cover. Godot shares one directional shadow atlas between them and the sun. Cost: about 7 ms a frame on the Intel integrated GPU (about 39 ms a frame in a gondola against 32 ms without them, 47 ms in the keel against 39 ms). Checked at dawn, morning, sunset, dusk, night, overcast and storm, and at four headings.
  - Gentle glow.
  - **Auto-exposure** (the user, 2026-12-11): `assets/data/camera_exposure.tres` (`CameraAttributesPractical`) on the level's and the ship preview's `WorldEnvironment` (`camera_attributes`). The eye adapts to the average brightness of the view: `auto_exposure_scale` is the brightness it aims for (0.3), `auto_exposure_speed` how fast it adapts (1.0), `auto_exposure_min_sensitivity` (160) caps how far it brightens a dark view and `auto_exposure_max_sensitivity` (400) how far it darkens a bright one (Godot turns each into a luminance at 0.00125 per ISO). Tuned against the old fixed exposure at midday and night: the gondola and bridge come out about 15% brighter, the keel and the side catwalks 25-30% (still dark), the sunlit outside and the dorsal deck about 15% darker. The time-of-day exposure (`SkyData` day, night and storm exposure, `tonemap_exposure`) still applies on top.
  - 2x MSAA in `project.godot`.
  - **No SDFGI [Decided]:** tried and dropped. On the dev machine (Intel integrated graphics, 1600×900, default settings) it added about 7.5–8 ms GPU per frame inside the ship (+20%) and 3 ms outside, with hitches up to ~240 ms as the camera moved. It also leaked sky light through the zero-thickness envelope onto the girders and blew the envelope out white from outside. Environment ambient and sky reflections aren't occluded by the hull, so ambient is off and sky reflections stay off; the interiors are lit by the sun, the sky fill lights through the windows, and the lamps.
- **Sun shadows:** the first cascade covers about 6 m, so girders and window frames cast sharp shadows. Glass meshes (`*_glass` and the grey-box `glass` key) cast no shadows, to let the light in. The hull shades the control car except when the sun is low, as on the real ships, so the bridge gets direct sun at dawn and dusk.
- **Volumetric clouds** (`CloudLayer`, `scripts/world/cloud_layer.gd`, running `clouds.gdshader`):
  - It's a full-screen quad that raymarches a cloud slab in world space (`cloud_base` to `cloud_top`).
  - The shapes come from seamless noise textures: Perlin for shape, inverted cellular for detail, and a 2D weather map for where clouds tower.
  - The march stops at the scene's depth, so the ship, islands and fog floor hide the clouds behind them. It draws before other transparents, so the bridge glass shows them.
  - Lighting: the sun or moon (a five-tap march toward the light, Henyey-Greenstein phase, powder), ambient from the sky, and lightning.
  - Distant clouds fade into the horizon haze.
  - Steps grow with distance and are jittered with interleaved gradient noise.
  - The wind drift is local to each peer, so it's visual only.
  - At low cover the clouds are scattered cumulus that the ship flies among (base 420 m). At full overcast and in storms the base rises to 850-950 m, so the clouds are a ceiling over the ship, not a fog round it, and storm clouds tower to 3.4 km.
  - Cost: about 2.7 ms a frame (28.6 ms without, 31.3 ms with) on the Intel integrated GPU this was built on. `--no-clouds` turns them off to compare.
- **Night sky** (`sky.gdshader`): two layers of jittered stars with their own brightness and colour, the Milky Way (a noisy band with dark lanes and extra faint stars), and the moon. The moon has a disc with a phase (`SkyData.moon_phase`), maria and a halo. The night sky dims toward the horizon. The sky shader doesn't use `TIME`, so its radiance only rebuilds when the sky changes.
- **Lightning:**
  - `LightningSim` (pure, tested) decides when and where strikes land. It only runs in storms of 0.45 or more, with a mean interval of 25 s falling to 5 s in a full storm, 0.6-6 km from the ship.
  - The host steps it and calls `Game._rpc_lightning` on every peer.
  - `LightningFx` (`scripts/world/lightning_fx.gd`) draws the strike: a jagged ribbon bolt with branches from the cloud base to the fog floor, flickering in three pulses over about 0.35 s. It also lights the clouds round the strike, briefly brightens the sky, and adds a shadow-casting light from the strike's direction that lights the ship's interior.
  - There's no thunder yet (audio is still to come).
- **Lamps:** the control car's lamps are warm. The nav/comms lamp casts shadows, and a `ReflectionProbe` (box-projected, updated once) covers the nav room. At night the lamps light the interior.

**Lighting (M7, interior pass, 2026-12-10)**
- **Reference:** the user's mood target is a U-boat control room from the game Wolfpack, for lighting only. It shows caged warm-white bulbs with a soft halo, small pools of light that fall off fast, and dark shadows that stay readable. DESIGN.md §10.1 ("sparse, hard lighting with deep shadows inside the hull") still governs.
- **`ShipLighting`** (`scripts/ship/ship_lighting.gd`, the `Lighting` node in `ship.tscn`) owns the ship's lamps and the light inside the hull. Its values are in `LightingData` (`scripts/data/lighting_data.gd`), saved as `assets/data/lighting.tres`, and every lamp kind sets its energy, range and shadows there.
  - Each lamp is a `ShipLamp` node in the scene (`scripts/ship/ship_lamp.gd`, `@tool`) at its fixture's mount, with a `kind` and an `energy_scale`. It's an instance of `scenes/ship/lamp.tscn`: the `ShipLamp`, its `Light` (an `OmniLight3D`) and the light's `Halo` sprite (`assets/materials/lamp_halo.tres`, `assets/shaders/lamp_halo.gdshader`), which adds glow and haze round the bulb and hides itself per pixel behind anything in front of the bulb. Caged lamps (keel, dorsal, side catwalks, gondolas) put the light `caged_bulb_drop` below their mount, inside the bulb, so the lamp's cap shades the ceiling. The layout still records the mount, so the art doesn't move.
  - The lamps are warm white, fall off faster than inverse-square (`omni_attenuation` 1.4) and cast hard shadows (no bulb size). Only lamps within `shadow_distance` (16 m) of the camera render a shadow, and lamps past 70 m fade out.
  - Each engine gondola now has two real lamps at its caged-lamp art. Before, it was black at night.
  - **Daylight dimming:** the lamps in rooms with windows (gondolas, bridge, nav/comms; `LightingData.windowed`) dim by day, as if outshone by the sky through the windows: their light and halo go to `day_dim` (0.3 in `lighting.tres`) of their night energy in full daylight, following `SkyLighting.daylight`, so they come up through dusk. `SkyApply` sets `ShipLamp.daylight` for every lamp.
  - **Gun-platform lamps:** the nose and tail platforms' arm-mounted lamps (the art's `caged_lamp_arm`) each have a real light, kind `platform` (`LightingData.platform_lamp`; they're not in the layout, since the art script places those fixtures itself from the platform's rails). Two per platform, `Lamp_platform_56` to `59` in `ship.tscn`. Before this they were bulbs and halos with no light behind them, so the walkway out to the guns was dark.
  - **Tuning in the editor:** open `scenes/ship/ship_preview.tscn`. It holds `ship.tscn` with its own `Sun` and `WorldEnvironment` nodes (`ShipPreview`, `@tool`). Setting `hour`, `clouds` or `storm` in the inspector lights it as the game would; hand edits to the sun stay until one of those changes again. The lamps follow `lighting.tres` live; the sky and the daylight through the cover follow `sky.tres` (`SkyData`); the sky's fill is the preview's `SkyFill` node (the game uses the level's); SSAO, SSIL, glow and tonemapping are `sky_environment.tres`. To watch a whole day go by in play, run `scenes/levels/day_cycle_test.tscn` (Levels, below). The game and the preview both apply the sky through `SkyApply` (`scripts/world/sky_apply.gd`), so they match.
- **Inside the hull [Proposed]:** no special treatment. The sun lights the whole ship, inside and out, and the cover's shadow shades the interior; what light gets in comes through the fabric (`cover_inner.gdshader`), the windows and openings, and the lamps. There's no ambient light (environment ambient and sky reflections aren't blocked by the hull); the sky's light comes from the shadowed `SkyFill` lights.
  - **Render layers:** layer 4 (`NO_LAMP_LAYER`) holds moving things the lamps leave alone (the engine props). Layer 5 (`WORLD_LAYER`, set by `Game` on the world and each fighter) holds the world outside the ship. Lamps use `LAMP_MASK`, which leaves out both. Layer 6 (`EXTERIOR_LAYER`, set by `ship_art_import.gd`) holds what's on the outside of the hull: the cover's outer face and the gondola rigging. Layer 7 (`HULL_INTERIOR_LAYER`, set by `ship_art_import.gd`, on its own) holds the art inside the cover: the keel, keel props, gas cells, frames, ladders, side and dorsal catwalks, seam tapes, and the bay's frame, racks and bombs. It all lies in the cover's shadow, so the sun and the sky fill lights leave it out of their shadow casters (`shadow_caster_mask` = `ShipLighting.SKY_CASTER_MASK`, set on those lights in the scenes). A mesh casts if any of its layers is in the mask, so these meshes must not also be on layer 1. That halved the triangles drawn per frame (16.9 M to 7.8 M in a gondola, 22.7 M to 11.2 M in the keel) and saved 2–3 ms on the integrated GPU.
  - **Sun shadow pancaking:** the sun's `directional_shadow_pancake_size` is 40 (Godot's default is 20). The cover's top is 30–40 m from the keel; with a smaller pancake it was flattened in the near split, and PCSS read the flattened blocker as no blocker, so the sun leaked into the keel. A low sun in line with the ship gives longer paths through the hull, so the leak could come back near dawn and dusk.
  - **The cover:** the envelope is Blender art (`build_envelope.py`, `envelope.glb`, with its doors and bay cut out from the layout). Its mesh draws only the outside face. `EnvelopeInner` (the same mesh, added by the import script, culled the other way, `assets/shaders/cover_inner.gdshader`) draws the inside. The envelope's import has LODs off: with them, the seam tapes on the inside showed through from a distance. It glows where a directional light (the sun or moon, and the sky fill lights) falls on the outside, so the lit side of the hull shines faintly through the fabric. How much comes through is the material's `transmission` (`assets/materials/cover_inner.tres`): (0.11, 0.09, 0.06) since 2026-12-11, toned down twice from the shader's default (0.26, 0.21, 0.14) at the user's call, which lit a flank brightly when a low sun hit it square on. The cover is shaped by the frame (grab bag, below): it touches the hull outline only at the main rings' corners and lies up to about 0.4 m inside it mid-panel between rings, so anything placed at the true radius pokes through it. The seam tapes are placed on the cover itself (`build_envelope.cover_point`), and the gondola rigging's plates, lugs and strut ends stand wholly outside it (`build_gondola_rigging.py`).
  - **Bullet holes (the user, 2026-12-11; DESIGN.md §6.4):** `BulletHoles` (`scripts/ship/bullet_holes.gd`, `@tool`), a node in `ship.tscn`, tuned in `assets/data/bullet_holes.tres` (`BulletHoleData`). The host adds a hole for every envelope hit (`Game.register_ship_hit`; `ProjectileManager._ship_hit` now closes in on where the round crossed the envelope) and replicates them all as `net_holes`, 4 bytes each (`BulletHoleGeometry.pack`), so a player joining late gets them. Holes past `max_holes` (4000) aren't added. Each hole is drawn in three MultiMeshes, one draw each whatever the count:
    - a dark dot just outside the cover (`bullet_hole_outside.gdshader`);
    - a glow just inside it that always faces the camera (`bullet_hole_glow.gdshader`): the sun's or moon's light where the hole faces it (`sun_glow`), plus the sky's fill light nearest the way it faces (`sky_glow`, weighted towards the nearest `SkyFill` light);
    - for a hole facing the sun, a beam (`bullet_hole_beam.gdshader`): a thin additive tube along the sun's direction, brightest down its middle and fading with distance. It's not a light. Its length is a ray: `BulletHoleGeometry.beam_length` stops it at the first gas cell (cylinders, as the cells are drawn) or where it would leave the hull, and a physics ray (`beam_collision_mask`) at the first walkway, floor or ladder. No shadow map is involved.
    - The glows, dots and beams never draw smaller than `min_angle` on screen (dimmed to make up), so distant ones don't sparkle.
    - Spotlights (no shadows, `LAMP_MASK`, distance fade) light the patch where a beam lands, for the sun-facing holes whose patch is within `light_distance` (25 m) of the camera, nearest first, at most `max_lights` (64). They're reassigned every 0.15 s.
    - **Following the light:** every physics frame it reads the level's `Sun` (which carries the moon at night) and `SkyFill` lights in ship space. When the light has turned more than `reaim_degrees` relative to the ship (the ship turns, or the sun moves) or its colours change, it re-aims and re-colours every hole, `holes_per_frame` (64) per frame. A full re-aim of 700 holes costs about 17 ms of CPU, so about 1.6 ms a frame while it runs. After a 34° turn every beam had followed within 1.5 s.
    - **Cost** (700 holes, integrated GPU): about 1 ms on the dorsal catwalk and less elsewhere, within the noise (about 340 beams, up to 64 spotlights).
    - **In the editor:** select `Ship/BulletHoles` in a level (or `ship.tscn`) and set `preview_holes` to scatter that many; they follow the scene's `Sun` and `SkyFill`, and the spotlights follow the editor camera. Walkways don't stop beams in the editor (no physics ray there).
  - **Lamp shadow caching:** Godot keeps an omni light's shadow map until a shadow-casting object paired with the light moves. Pairing goes by the light's `light_cull_mask`, not its `shadow_caster_mask`. Because the world moves round the ship every frame, and `World/IslandBuildings` is one MultiMesh whose bounds (kilometres across) take in the ship, every lamp shadow was redrawing every frame. That cost about 10 ms in a gondola at night on the integrated GPU. Keeping the world and the props out of the lamps' cull mask brought it down to about 2 ms. Anything new that moves every frame near a lamp needs the same treatment.
  - **The sun, moon and lightning don't light the interior layer** (`OUTSIDE_LIGHT_MASK`). The hull is closed, and shadow bias let girders hugging the cover catch the sun. Lamps outside the hull (gondolas, car, turret shaft) likewise neither light nor are shadowed by the interior layers.

**Grab bag (the user's list, 2026-12-11)**
- **Working bridge dials:** the moving parts of the car's instruments are separate objects in `control_car.glb`, each built about its own pivot (`car_bridge.MOVING`; `build_control_car.py` places them, so the glb node's transform is the pivot). `BridgeInstruments` (`scripts/ship/bridge_instruments.gd`, a node in `ship.tscn`) turns them about their local z from the replicated ship state, easing like a damped movement:
  - heading: the binnacle compass card and the repeater compass card on the forward beam;
  - airspeed (mph, 0-80), the altimeter (hundreds of metres) and the variometer (±6 m/s) on the elevator man's board, and the inclinometer bubble (pitch, ±15°), now along the top of the board, clear of the wheel rim;
  - rudder (a red/green P-0-S dial between the compass and airspeed repeaters) and elevator (DN-0-UP, where the board's gas-temperature dial was): `net_rudder` / `net_elevator`, so a damaged surface shows less than the wheel;
  - the engine board: a tachometer per gondola outboard of the repeaters (|throttle|), and a lamp over each, amber when the engine is damaged, flashing red while it burns, steady red when it's out.
  - `detail_kit.dial_gauge(..., needle=False, labels=...)` draws a dial without its needle; `dial_needle` draws the needle on its own.
- **Clearer bomb drop:** a falling bomb trails pale smoke and shows a bright spotting flare at its tail (`BombData` "Look": `trail_interval`, `trail_life`, `tail_flare`). The burst has a white flash, a longer fireball, a ring of dust and a smoke column that rises for 10-15 s (`WorldFx` puffs can have a steady `lift`). `--debug-drop` drops a stick to look at.
- **Controls from the F2 orbit view:** the player keeps its input and physics while the orbit camera is up, so the keys still work a station (or walk); the orbit camera keeps the mouse. Entering or leaving a station doesn't take the view back (`Player._take_view`). `--autotest-debug` works a free bridge station from the orbit view.
- **Refillable ballast (DESIGN.md §6.2):** `BuoyancySim.fill_bag` takes the exhaust condensers' water, `BuoyancyData.water_recovery_at_full` (3 kg/s) × mean |throttle|, until the bag is full. Choosing a bag to fill shuts its release valve; releasing the bag being filled, or choosing it again, stops the fill. Replicated as `ShipController.net_fill_bag`; the panel's toggle for the filling bag stands pushed up, and the HUD says "refilling bag N". `--autotest-buoyancy` refills bag 1 from the panel.
- **Envelope shape:** the cover follows the frame. Round the hull it's flat between the main rings' corners (`ShipDims.RING_SIDES`, 20), touching the hull outline at the corners; between two rings it sags inward in the middle of each panel between longitudinals, up to `BulletHoleGeometry.COVER_SAG` (0.2 m at full radius); the facets fade out past the end rings to meet the round domes. `BulletHoleGeometry.cover_radius` is the one definition: bullet holes sit on it and their light leaves the hull through it, and `--dump-layout` writes its numbers (`envelope` `sag`, `facet_fade`, `max_radius`) for `build_envelope.py` (`cover_radius`, 4 points per ring side, a row at every ring and 10 between, normals creased at the corners) and the seam tapes in `build_hull_internals.py`.

**Levels (the user, 2026-12-10)**
- A level is a scene in `game/scenes/levels/`, and everything in it is a node you can select and edit. `Game` instances it as `World` (`Game.level_path`, `halvard_raid.tscn` unless `--level=<name>` picks `scenes/levels/<name>.tscn`); every peer must load the same one. The first was **`island_strike.tscn`** (still there: one island 2.6 km ahead, handy for quick bombing checks with `--level=island_strike`):
  - `ShipStart` (Marker3D): where the ship starts, at that height, heading along the marker's -Z. `--start-altitude` and `--start-heading` still override it. The `Ship` (`ship.tscn`) sits under it, so the editor shows the ship in the level, lit by its sun and sky. Its children are editable in the level (Editable Children), so every part of the ship is in the level's tree: a change made there is kept by the level as an override and applies in play; a change for every level goes in `ship.tscn`. In play `Game` takes that ship out and puts it under itself at the origin, where it stays while the world moves round it (§3.1).
  - `TimeOfDay` (`@tool`): `hour`, `clouds` and `storm`. The game starts the sky there (`--time`, `--clouds` and `--storm` override it). In the editor, changing one lights the level and the ship as the game would at that time and weather. `seconds_per_hour` (0 by default: the hour holds still) makes the host run the clock in play, in real seconds per sky hour; `net_sky` carries it to every peer. The debug line on the HUD shows the sky time, cloud cover and storm.
  - **Changing weather (the user, 2026-12-16; DESIGN.md §10.1):** tick `weather_changes` on the level's `TimeOfDay` and the host runs a `WeatherSim` (Node-free, unit-tested). It holds the weather for `hold_seconds`, eases over `change_seconds` to a new mix drawn from `clouds_range` and `storm_range`, and holds again. Storms are drawn with heavy cloud. It starts at `clouds` and `storm` (brought inside the ranges), or anywhere in them with `random_start`, and is seeded differently each sortie. `--clouds` and `--storm` hold theirs still; `--sky-speed=N` runs clock and weather N times faster. Campaign levels [Proposed]:

    | Level | Starts | Seconds per sky hour | Cloud cover | Storm |
    |---|---|---|---|---|
    | `halvard_raid` | 14:00 | 420 | 0.10-0.85 | 0-0.50 |
    | `kestrel_pass` | 09:00 | 480 | 0.25-0.65 | 0-0.10 |
    | `black_harbour` | 01:00 | 720 | 0.15-0.65 | 0-0.15 |
    | `long_grey` | 15:00 | 600 | 0.80-1.00 | 0.35-0.85 |

    `island_strike` (and `day_cycle_test`) keep fixed weather.
  - `Sun` (DirectionalLight3D) and `WorldEnvironment` (`assets/data/sky_environment.tres`, shared with `ship_preview.tscn`). In play, the time of day and weather set the sun's direction, colour and energy and the sky, fog and exposure (`SkyApply`); the rest is as set in the scene.
  - `FogFloor`: shows the fog floor. The height the sim uses is `TestWorld.FOG_FLOOR_Y`.
  - `Island` (`Island`, with `radius` for bombs to land on) with its rock, grass and buildings, and its `Target` (`BombTarget`: its ring meshes; the widest sets the radius, `struck_material` shows a hit).
  - `Waves`: `FighterWave` nodes (`fighters`, `delay`, `distance`), sent in order. Each comes its `delay` after the one before is shot down.
- **`day_cycle_test.tscn`** is a lighting test: it inherits `island_strike.tscn` and only changes `TimeOfDay` (`hour` 5, `seconds_per_hour` 10, so sunrise to sunset takes two minutes and a whole day four). Run it with `--solo --no-enemies --level=day_cycle_test`.
- The root's script, `TestWorld`, finds these and adds the clouds and lightning. Islands and targets are found by type, anywhere in the level.
- **Win and loss:** the host sets `Game.net_outcome` (replicated): `WON` when every required target is struck (`BombTarget.required`; a level with none required needs them all), `LOST` when the ship is lost in the fog. Either way the waves stop, and the HUD shows the banner. What comes next is DESIGN.md §6.5 [Open].
- The editor's first look at a new or changed scene can print "Parameter "scenario" is null", once per mesh. It comes from the editor making the scene's thumbnail; reopening is clean.

**Navigation and wind (the user, 2026-12-12; DESIGN.md §6.6)**
- **The default level is `halvard_raid.tscn`.** The ship starts heading 070. The objective, Halvard, is 40 km out on 075, out of sight. On the way: Gull Rock (6 km, 060, a lighthouse), Fort Harrow (an airfield, 14 km, 095), The Needle (18 km, 070, a rock spire), Kessel (an optional target, 24 km, 055), North and South Sister (about 30 km, 072) and Brandt Field (an airfield, 33 km, 085). A patrol of two fighters comes 20 s in; the airfields send the rest. Wind from 300° at 7 m/s, veering ±20° and gusting ±2.5 m/s over 15 minutes.
- **Level parts** (`scenes/levels/parts/`): `island.tscn` (rock, grass, buildings), `islet.tscn` (a bare rock), `target_rings.tscn` (a `BombTarget`; untick `required` for an optional one) and `airfield.tscn` (a `FighterBase` with a runway, hangars and its own optional target). Put them in a level, scale and turn them, and give each `Island` a `display_name` to chart it. `Island.display_name` and `TestWorld.chart_title` feed the chart. `BombTarget.radius()` now includes the island's scale.
- **Wind:** the level's `Wind` node (`from_deg`, `speed`, `veer_deg`, `gust`, `period`) makes a `WindSim` (Node-free, unit-tested): a direction and speed that swing on two incommensurate sines. The host's `ShipController` sets `ShipMotion.wind` each tick. `ShipMotion.get_velocity()` is over the ground (air velocity plus wind); `get_air_velocity()` is through the air. `ShipController.net_wind` replicates it. **Storms (the user, 2026-12-16):** `Game` gives the host's `ShipController` the current storm level, and `WindSim` adds `storm_speed` (7 m/s) to the mean, squall gusts of ±`storm_gust` (4 m/s, 47 s and faster) and a swing of ±`storm_veer_deg` (15°, 71 s and faster), all scaled by `storm_share` (nothing up to storm 0.15, all of it at 1). The three are on the level's `Wind` node under "In a storm"; 0 turns one off. `speed()` is now airspeed (the airspeed dial); `ground_speed()` and `ground_track_deg()` are over the ground. Fighters fly through the air and are carried by it (`Fighter.velocity` is air velocity; `net_velocity` is over the ground, which turret leads use). Rounds, bombs and the bombsight use it in their drag (§4.3). The clouds drift with it.
- **Bridge wind indicators** (`car_bridge.py` `build_wind_indicators`, `BridgeInstruments`): on the forward beam either side of the rudder indicator. WIND FROM: a card that turns with the heading (`Bridge_wind_card`) under a red arrow (`Bridge_needle_wind_dir`) set to `wind_arrow_angle(from, heading)`, so it points at the wind's direction on the card. WIND MPH: 0-40 (`Bridge_needle_wind_speed`).
- **Chart table** (`scenes/stations/chart_table.tscn`, `ChartTableStation`, in `ship.tscn` as `ChartTable` on the starboard table in nav/comms). The `Sheet` quad (0.86 × 0.55 m) shows a `SubViewport` (2048 × 1310) drawn by `ChartView`. It redraws at 4 Hz, and only when the camera is within 9 m (every frame for the operator). `ChartTrack` (Node-free, unit-tested) does the arithmetic: the area the sheet covers (the level's islands, targets, airfields and departure plus 5 km, at the sheet's shape), world↔sheet, bearings and distances, and the track. The host samples the ship's position every second and pencils a point every 150 m (thinning the old half past 1500). `net_track` is (x, z, sortie time); time ticks every 5 minutes come from `ChartTrack.time_ticks`. The operator looks straight down through `ChartCamera`. The mouse moves the rule, left click lays a course (`net_course`, replicated), right click rubs it out, and Space sends the course to the helm (`WheelStation.set_order`, as the comms panel does). The chart table isn't a post for AI crew (there's no AI navigator). The car's painted chart, dividers and the rule on the sheet are gone from `car_navcomms.py`: the rule and a pencil lie in the aft strip, and the weights hold two corners.
- **Weather and night effects (the user, 2026-12-14):**
  - **Visibility (the user, 2026-12-14):** an island must be seen from 1 km in any weather. `SkyLighting` caps the distance fog's density so at `SkyData.min_visibility` (1000 m) at least `visibility_floor` (0.6) of what's there comes through; that is about 0.0005, which only trims the storm (it would have been 0.001), and there's a unit test over every cloud and storm mix. Mission fog (the fog floor) is separate.
  - **Rain** (`RainFx`, `scripts/world/rain_fx.gd`, `rain.gdshader`, a child of `Game` in ship space): 5,000 thin streaks in a 44 m box round the camera, all moved on the GPU. A streak lies along the rain's velocity past the ship (wind and a 9 m/s fall, minus the ship's velocity, turned into ship space), so a fast ship drags it nearly flat. Streaks inside the envelope and the cabins (control car, engine gondolas) are hidden in the shader, so only the view out is wet. It rains from storm 0.2 and is heaviest at 0.75 (`STORM_START`, `STORM_FULL`), so `long_grey` (storm 0.35-0.85) always has some rain and `halvard_raid` gets it when a heavy spell comes in. The window-rain shader on `M_Glass` is still to do.
  - **Searchlights** (`Searchlight`, `scripts/world/searchlight.gd`, `scenes/levels/parts/searchlight.tscn`): every `Island` with a `BombTarget` under it adds `searchlights` (2) of them on the rim of its top at runtime. A lamp on a pedestal with a `SpotLight3D` (world layer only) and a 3 km cone `Beam` (`searchlight_beam.gdshader`, additive, soft edged). It sweeps the sky, swings onto the ship within `track_range` (3.5 km) and fades out by day (`ShipLamp.daylight`), so they show at dusk, at night and in the storm. Set an island's `searchlights` to 0 for none.
  - **Tracers:** every enemy round has a 1 in `tracer_interval` (2) chance of being a tracer. They are red-orange (3.5, 0.25, 0.08, a little thicker than ours), ours yellow-white. HDR green and blue are kept low because the tonemapper washed the old (5, 1.2, 0.8) out to cream.
- **Fog floor plane:** `TestWorld` keeps the `FogFloor` plane under the ship, so it never runs out on a long leg.

**More levels (the user, 2026-12-13).** Each is a scene in `scenes/levels/`, played with `--level=<name>` (there's no level menu yet; `halvard_raid` stays the default). They share `halvard_raid`'s ship, lighting and fog floor, and their islands come from `parts/`.
- **`kestrel_pass.tscn`, level 2:** morning, light cloud. Two required targets 2.3 km apart (Corran Light and Corran Wharf, 22 km out on 266 and 271), start heading 270. A stubborn headwind: from 270 at 13 m/s, veer 5°, gust 1 m/s, so at full ahead the ship makes good about 14 m/s. Three timed patrols of 8 fighters each (the first at 5 min, the second 8 min and the third 14 min after the one before is down, so about 13 and 27 min in if each is dealt with quickly). No airfields.
- **`black_harbour.tscn`, level 3:** night (01:00). One objective, Ashgrove, 30 km out on 118, start heading 120. Five airfields spread along the route (7 to 26 km), each scrambling from 10 km with squadrons of 3 or 4, six sorties, rearming in 60 s, so they're hard to slip past; bombing their optional targets stops them. Beacon lamps (`OmniLight3D`) mark airfields, the target and a lit skymark. Light changeful winds: 3.5 m/s from 200, veer 75°, gust 2.5 m/s, 4-minute period. No timed waves.
- **`long_grey.tscn`, level 4:** 15:00, starting at cloud 0.9 and storm 0.55 and staying overcast and stormy (dark, misty, lightning and rain: see Weather and night effects below; fog is capped so islands show from 1 km). One target, Greywater, 72 km out on 48, start heading 48. Seven timed waves (2, 2, 3, 3, 4, 4, 5 fighters) plus two airfields (Harlan 28 km, Pellam 55 km), skymarks every 8 to 10 km. Wind from 20 at 6 m/s before the storm's share, which adds about 1.5 to 6 m/s over its storm range.
- **Level select:** the start menu has a level picker (`LevelList`, `scripts/data/level_list.gd`: the four levels in order, with a line on each; add a level there to list it). Solo and Host play the one picked; `--level=NAME` still overrides it and can load any scene in `scenes/levels/`. A joiner has no choice: its game is built for the default level, the host's `Game.net_level` replicates, and on a mismatch the joiner leaves, rebuilds for the host's level (`Game.level_mismatch`, `Main._on_level_mismatch`) and rejoins, a second or so at the start. ~~The start menu's level picker~~ is replaced by the inter-mission screen (§16): `LevelList` is the campaign's mission order.
- **Pause and exit menu** (`PauseMenu`, `scripts/ui/pause_menu.gd`, a child of `Game`): Esc (which used to just free the mouse) opens it, Esc or Resume closes it, with Return to menu and Quit game. Solo, or hosting with nobody else connected, opening it pauses the whole tree (the menu runs in `PROCESS_MODE_ALWAYS`); it unpauses if a peer joins. With other players aboard it is only an overlay and the ship keeps flying. Return to menu goes through `Main._back_to_menu`, which drops a host's joiners (they get "Host closed the session"). When the sortie ends (`net_outcome`), it opens by itself 5 s later on every peer with the result and a Keep flying button instead of Resume. `--autotest-pause` checks the solo pause; `--debug-pause` opens it for a screenshot.
- **Chart zoom:** at the chart table the mouse wheel zooms about the rule (up to 8x, `ChartTableStation.net_zoom`, replicated); zoomed in, pushing the rule past the sheet's edge slides the sheet. The grid, scale bar and heading adapt (`ChartTrack.view_rect`, `grid_step`).
- Tune any of it in the editor: waves under `Waves`, airfields' `squadron`, `sorties`, `scramble_range`, `rearm_time`, the `Wind` node, and `TimeOfDay`.

### M7 commands
- `--autotest-chart` (with `--no-enemies`; add `--chart-shot=<png>` for a picture of the sheet): from the chart table, flies 5 min at 8× speed and checks the track is pencilled and ends at the ship. It lays a course to the objective, passes it to the AI helm, flies 4 min, and checks the helm holds it and the wind sets her off her heading.
- `--autotest-bases`: the first airfield stays quiet out of range and scrambles its squadron from the island at 6 km. Once its airfield is bombed it sends no more, even after its rearm time. Striking it (optional) doesn't win; striking the objective does.
- `--debug-bullet-holes=N` (host): N bullet holes scattered over the envelope's cover after 1 s (cosmetic only), to look at a riddled ship. `--autotest-gunnery` and `--autotest-net` report how many holes there are.
- `--debug-drop` (host): open the bomb-bay doors, then drop a stick of 6 at 4 s, to look at falling bombs and their bursts (with `--debug-over-island` they land on the target).
- `--debug-lightning` (host): one strike ahead of the ship after 1.5 s, held lit, for screenshots. `--no-clouds`: no volumetric clouds.
- Frame cost: `--autotest-shot` prints the CPU and GPU render time, draw calls, objects and triangles. `--perf-off=a,b,...` switches features off 2 s in to measure each one (`main.gd` `_perf_off`: ssil, ssao, glow, fog, msaa, smaa, clouds, sun_shadow, sun_2splits, sun_pcss, sun_casters0, filter_low, filter_hard, fills, fill_shadow, fill_blur, lamp_shadow, lamps, halos, world, scale75, scale50, fsr75).
- Sky and weather (host): `--time=H` (0-24), `--clouds=C` and `--storm=S` (0-1), e.g. `--solo --view=bridge --time=17.7 --start-heading=270` for a sunset ahead, `--time=23` for night, `--time=14 --clouds=1 --storm=1` for a storm. `--start-heading=D` sets the compass heading at the start. `--sky-speed=N` runs the clock and the changing weather N times faster. `--autotest-net` prints the client's received `sky=`.
- `--camera=gondola`: a fixed camera off the bow of starboard engine gondola 2. `--view=catwalk_N`: halfway down gondola N's catwalk, looking back up at the keel.
- `--dump-layout`: write `blender/data/ship_layout.json` for the keel, rigging, hull-internals and bomb-bay scripts, then quit (`$GODOT --headless --path game -- --solo --no-enemies --dump-layout`). Then `build_keel.py` and `build_gondola_rigging.py` with `-- --export`.
- Build and export the gondola and gun the same way: `build_engine_gondola.py` and `build_turret_gun.py`, each with `-- --export`.
- Build and export the car: `blender --background --factory-startup --python blender/scripts/build_control_car.py -- --export`, then `$GODOT --headless --path game --import`. Blender MCP's safe mode blocks `exec` and `open`, so the script runs headless. Import the `.glb` into the live Blender through MCP to look at it.
- Build the cover the same way: `build_envelope.py -- --export` (after `--dump-layout`), then `build_hull_internals.py -- --export` so the seam tapes follow it. Every build script's `--export` also saves `blender/<asset>.blend`; then `blender --background --factory-startup --python blender/scripts/build_ship_assembly.py` relinks them into `blender/ship.blend`.
- After a glb is re-exported, `$GODOT --headless --path game --import` reruns the import script on it; `ship.tscn` picks it up as it is (the instances are linked).

---

## 16. M6 status (2026-12-14, in progress)

**Mission progression and the inter-mission screen** (DESIGN.md §9.1, §9.2, the user, 2026-12-14).
- **Rules** (`CampaignProgress`, `scripts/sim/campaign_progress.gd`, tests in `test_campaign_progress.gd`): the missions are `LevelList.ENTRIES` in order, by scene name. The first is open from the start; winning one opens the next. A loss counts a sortie and changes nothing else. Won missions stay open to replay. `to_dict`/`from_dict` save it, dropping ids no longer in the list and bad entries, so an old or damaged save still loads.
- **Save** (`GameState` autoload, `scripts/autoload/game_state.gd`): `user://campaign.json` (`--campaign-save=PATH` for another file). `record_sortie` saves at once, so a win counts even if the game is closed straight after. `last_debrief` (not saved) holds the last sortie's `Game.debrief()` for the screen you come back to. `reset_campaign` starts over (the Reset campaign button, after a confirmation).
- **What counts:** only a sortie started from the inter-mission screen (`Main.fly_mission`) by a solo player or a host. `Game.sortie_ended` fires once on every peer when `net_outcome` is decided; `Main._on_sortie_ended` records it on the host only. Joiners' saves don't change (DESIGN.md §9.1: the host's save decides). Command-line starts (`--solo`, `--level`, every autotest) never touch the save.
- **The screen** (`CampaignMenu`, `scripts/ui/campaign_menu.gd`, built by `Main`): the missions with WON / NEXT / OPEN / LOCKED, the chosen mission's briefing (`LevelList` blurb; a locked one only says which to win first), Fly solo and Host co-op (disabled while locked), Join a host, Reset campaign, Quit, and a debrief panel bottom right: result, time aloft, fighters downed, hits taken, crew lost (named), objectives struck, and any mission the win opened. Leaving a sortie (the pause menu's Return to the mooring, a lost connection, the host closing) comes back here with the debrief and the next mission chosen. A sortie left within 10 s of starting gets no debrief.
- **The backdrop** (`scenes/menu/mooring.tscn`, `MooringBackdrop`, `scripts/world/mooring_backdrop.gd`): a sky island (`parts/island.tscn`; its two tall buildings are hidden by the script, `hidden_on_island`, as scene overrides of them were lost on export) 300 m up, the mooring mast near its rim, and the ship (`ship.tscn`) riding at it. The mast (`build_mooring_tower.py` → `mooring_tower.glb`, no import script, so it keeps the fog) is red-oxide lattice on concrete piers, 38.5 m to the yoke, with a lift shaft, caged ladder, railed platform and a winch house. Its `Mast_Head` part turns with the ship; its yoke rings the nose dome's rim, which puts the ship's origin at `SHIP_IN_MAST` in mast space. She swings slowly either side of the wind (`swing_degrees`, `swing_period`) and pitches and bobs a little about her nose. The camera orbits once in 5 min about a point along the ship (`orbit_*`, `view_shift` keeps her clear of the menu). Three olive patrol planes (`Fighter.build_model`) fly banked circuits round it. Sun, sky fill, environment (its own copy), clouds and fog floor are lit from `hour` (17.3), `clouds` and `storm` through `SkyLighting`, in the editor too. The ship's inside (keel, internals, gas cells, bomb bay, lamps) is hidden (`hidden_inside`), which roughly halves the draw calls. The backdrop is freed while a sortie is flown.
- **Still to come (M6):** upgrades and a currency, loadout, the crew roster, optional sorties, a shared co-op lobby at the mooring.

### M6 commands
- `--campaign-save=<scratch json> --no-enemies --autotest-campaign`: resets that save; a locked mission won't fly; flying the first and striking every target wins it, opens the second and saves; Return to the mooring lands on the screen with the debrief and the second mission chosen. Add `--campaign-shot=<png>` for a picture of that screen. Refuses to run without `--campaign-save`.
- The screen alone: `-- --campaign-save=<json> --autotest-shot=<png> --shot-delay=12` (no `--solo`), and `--mooring-time=S` to start S seconds into the backdrop's loop (the orbit is 300 s).
- Build the mast: `blender --background --factory-startup --python blender/scripts/build_mooring_tower.py -- --export`, then `$GODOT --headless --path game --import`.
