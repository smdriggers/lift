# Lift: Blender Build Brief

For: a Claude session driving Blender through Blender MCP.
Source: design conversations on 2026-12-07, brought up to date with the playable grey-box on 2026-12-08. See also `DESIGN.md` (game design), `IMPLEMENTATION.md` §5 (pipeline conventions: naming, marker empties, export paths, how art goes into the game) and `CLAUDE.md` ("Blender work").

## Where things stand
- The whole ship is already playable in Godot as a **procedural grey-box**: `game/scripts/ship/ship_greybox.gd` builds every space from the numbers in `game/scripts/ship/ship_dims.gd` and its own constants. The **control car** (with the chin-turret mount) is modelled: `blender/scripts/build_control_car.py` exports `game/assets/models/control_car.glb`, and Godot lays it over the grey-box car (see §1). The **engine gondola** (`build_engine_gondola.py`, §3), the **turret gun** (`build_turret_gun.py`, §6), the **keel corridor** (`build_keel.py`, §2), the **gondola struts and catwalks** (`build_gondola_rigging.py`), the **hull frame, upper catwalks and ladders** (`build_hull_internals.py`) and the **bomb bay** (`build_bomb_bay.py`, §4) are modelled too. Nothing else is yet.
- The grey-box also carries the gameplay: collision, ladders, stations, the crew's waypoint graph and where gas-cell holes are patched from. Art has to fit it (see "Fitting the grey-box" below).
- To look round the grey-box, run the game with `--solo --no-enemies --view=<name>` (views listed in `CLAUDE.md`), or press F2 in game for an outside orbit camera.

## The game, in one paragraph
A first-person, dieselpunk airship crew sim. Players walk around inside a war zeppelin, run between stations and fight aircraft and other airships over a world of floating islands. Everything below is for a walkable first-person interior. It will be imported into Godot 4.

## How to work
- **Running scripts:** if Blender MCP is in safe mode (no `exec`, `open` or `os`), run the build script headless instead: `blender --background --factory-startup --python blender/scripts/build_<asset>.py -- --export`. Then import the exported `.glb` into the live Blender through MCP to `look` at it.
- Build things as reusable Python scripts or Geometry Nodes setups, not one-off manual edits, so parts can be regenerated and tweaked.
- Make modular pieces: one girder family, one walkway family, and so on, repeated along the hull.
- **Girder family (the user's call, 2026-12-10):** one style over the whole ship. Each girder is a rolled aluminium beam, a thin channel with curled (lipped) edges, with a line of large round weight-reduction holes along its web; no small-hole lacing. Joints are braced with riveted aluminium knees, ends land on cleats, and long runs are spliced with riveted plates. The kit is `blender/scripts/girder_kit.py` (`beam`, `curved_beam`, `knee`, `cleat`, `splice`, `rivet`); the keel, hull frame, engine gondolas and the bridge all use it. The old lattice look was only a demonstration of how the frame fits together.
- Start with grey-box block-outs at correct scale. Detail comes later.
- Check your work with viewport screenshots as you go.
- Export as glTF for Godot. `--export` also saves `blender/<asset>.blend`; `build_ship_assembly.py` links them all into `blender/ship.blend` to see the whole ship. The scripts stay the source: a hand edit in a .blend is lost on the next build.
- **Materials:** take them from `blender/scripts/materials.py` (`MATS`), the one shared list. Add a new one there, not in the asset's script. Girders are matte, not polished.
- Work in meters: 1 ft = 0.3048 m.

## Fitting the grey-box [Proposed]
- **Art is visual only at first.** Godot keeps the grey-box's collision, ladders, stations, nav graph and hole points, and hides each grey-box space's visuals once its model lands. So a model must match the grey-box's walkable surfaces: floors, walkways, ladders, doorways and hatches where the table below puts them, within a few centimetres. Detail can go anywhere that isn't walked through.
- **If a size has to change,** change it in `ship_dims.gd` / `ship_greybox.gd` too, in the same change, and rerun `--autotest-nav` (every walked edge must still have floor under it).
- **Coordinates.** Godot ship space: origin on the centreline at the keel floor amidships, +Y up, −Z forward (the nose is at −103.65 m). In Blender, forward is +Y and up is +Z, so a Godot point (x, y, z) is Blender (x, −z, y). The glTF exporter maps it back.
- **Origins.** Unique spaces (control car, keel, envelope, turrets) export in ship space, origin at the ship origin, so they drop in at identity. Repeated modules (a keel bay, an engine gondola) export about their own origin, and Godot places each copy where the grey-box puts it.

## Grey-box dimensions (Godot ship space, metres)
| Part | Size and place |
|---|---|
| Hull | LZ 127 Graf Zeppelin (`refs/graf-zeppelin-plan.webp`): 236.6 m long, greatest radius 15.25 m (about 53 m forward of amidships; 15.0 m at z 0), axis 14.50 m above the keel floor amidships. Profile: `ShipDims.PROFILE`, measured off the plan's top view: a blunt nose, a long nearly parallel middle, a long tail cone to a point. The blender kit reads it from `blender/data/ship_layout.json`. The envelope ends in a clean circular cut at each tip, capped by the nose and tail turrets' glass domes. Plan station s (metres forward of main ring 0) is ship z = 99.2 − s. |
| Frame rings | 18 main rings at the plan's stations (−14.5, −2, 10, 20, 35 … 185 every 15 m, 195, 207.5, 215): z +113.7 aft to −115.8 forward, 10–15 m apart. 20-sided, 0.25 m inside the envelope, girders 0.22 m; longitudinals on every second side. |
| Gas cells | 17 (the plan's cells 0–16), one between each pair of rings, 1.6 m gap at each ring. Amidships: radius about 12.2 m. Cell bottoms 2.8 m above the keel floor. The cells at the ends stop short of the nose and tail turrets' platforms. Lifting gas 75,000 m³. |
| Keel corridor | z −103.0 to +101.0, following the hull bottom (floor 0.5 m above it; rises to 4.2 m forward, 9.4 m aft). It stops where the hull curves up too steeply (nose) or the tail cone narrows below 5.5 m radius (about ring 0). Triangular section 3.0 m wide by 2.8 m high, a 0.7 m plank, bays every 2.5 m. |
| Ring ladders | 14, at the main rings from z −95.8 to +89.2, 0.75 m off the centreline to starboard, keel floor to dorsal catwalk. Rungs every 0.3 m, 0.44 m wide. They also reach the side catwalks' cross-gangways. |
| Dorsal catwalk | 0.6 m wide (one plank), floor 2.2 m below the top of the hull (27.3 m up amidships), keel length. A handline at 1.0 m on the port side only (an invisible guard on starboard). Each ring ladder tops out on a landing beside the plank, out to 1.25 m from the centreline, as does the foot of the dorsal-gun ladder. |
| Side catwalks | Both flanks, floor 14.0 m up (0.5 m below the axis), 0.5 m wide, outer edge 0.4 m inside the envelope, z −96.8 to +90.2. No inner rail. A 0.6 m cross-gangway at every ring ladder, with a 0.8 m gap where the ladder passes. |
| Control car | Centre z −71.0, floor about 4.4 m below the keel floor amidships, hung 1.5 m below the hull bottom. 3.2 m wide, 9.0 m long, 2.4 m high. Bridge forward of a partition 0.5 m aft of centre; nav/comms aft. Shell: see §1 below. Hatch to the keel at its aft end, starboard, 0.75 m off the centreline (z −67.7 to −66.6). |
| Chin turret | Gun tub at z −80.5, radius 1.7 m, 2.7 m below the keel floor there, down a ladder through a hatch beside the walkway. |
| Engine gondolas | Four, 2.8 m wide, 2.6 m high, 8.5 m long, each midway between two main rings. Centres: (−11.39, −1.12, −33.3), (11.35, −1.07, −18.3), (−10.34, 0.23, 41.7), (9.56, 1.23, 56.7). Engines 0.6 × 1.1 × 2.8 m either side of the aisle, aft; gun window 1.9 m forward of centre, 1.4 m wide. A 0.8 m external catwalk from a door in the keel's side wall. |
| Nose and tail guns | Glazed domes: the envelope ends in a clean circular cut where the hull's radius is 1.9 m (z −117.1 forward, +115.0 aft; `ShipGreybox.end_turret_centre`), capped by a framed glass hemisphere of that radius on the hull axis, facing straight out along the ship, with a metal rim ring at the cut. Floors at the side catwalks' height (14.0 m), reached by a ladder from the keel's end (9.9 m tall forward, 4.7 m aft) and a 2.5 m railed platform that runs to the rim. |
| Dorsal gun | Forward end of the dorsal catwalk (z −100.5), platform 2.6 × 3.7 m on top of the envelope (26.0 m up), up a short ladder. |
| Fins | LZ 127's long, low cruciform fins: root from z +77.3 to the trailing edge at +102.3, leading edge swept out to the tip, which runs from +87.0 to +102.3 at 15.0 m from the axis. Rudders (top, bottom) and elevators (sides) 3.5 m long hinge on the trailing edge. Built by `build_fins.py` → `fins.glb`: an airfoil section 0.9 m thick at the root, rib tape, hinge fittings and control horns; each surface's origin is on its hinge line. |
| Bomb bay | See §4 below. |

## Overall ship (full scale, not reduced)
- The size and hull shape of LZ 127 Graf Zeppelin (`refs/graf-zeppelin-plan.webp`): 236.6 m long, 30.5 m in diameter. The interior layout started from the USS Shenandoah's.
- A rigid frame of triangular-section lattice girders (riveted, perforated metal), with 17 gas cells inside, held by netting.
- **Keel corridor:** a gangway along the bottom of the hull for the full length. This is the main route. Gas cells sit above it.
- **Along the keel:** fuel tanks, oil, water ballast bags, food lockers, sleeping berths, crew quarters and a speaking tube.
- **Gas cell valves** on top of the cells, used for venting.
- Gondolas hang below: the control car at the front and four engine gondolas (two on each side). There are no dedicated gun gondolas. They connect to the keel by ladders or shafts and by external catwalks.
- Players cannot climb girders. They stay on walkways, ladders and room floors.
- For reference: at a jogging pace of 6.6 ft/s, walking the full keel takes about 103 seconds. The long distance is intentional.

## Style (from references)
- Exposed structure and machinery everywhere. Things are functional and visible, not hidden behind panels.
- Lattice girders are the main visual motif, from the engine rooms to the hull interior.
- Materials: cool grey metal and aluminum, against warm brass, copper, leather and wood.
- Mood changes from front to back: a refined bridge (painted walls, curtains, a carpet runner), a lived-in comms area (leather seats, a canvas bunk, overhead pipes and tanks), and a raw, industrial engine room.
- Sparse, hard lighting with deep shadows inside the hull.
- **All gondolas should feel cramped.** Size them from the reference photos.

## Spaces

### 1. Control car (bridge + navigation + comms) — front gondola
- A streamlined, Airstream-like car: the lower edges curve round into the belly and the nose is rounded in plan. The bridge is glazed floor to ceiling, and the glass wraps round the curved lower edges and the nose so the crew can see down past their feet. Glazed ceiling panels over the front of the bridge. The Godot grey-box (`ShipGreybox._build_car_shell`) sets the sizes: 0.75 m lower radius, belly 0.35 m under the floor, nose rounded over 1.6 m to a narrow flat tip, 10% of the width, so it's almost a half circle in plan, like the reference cars.
- **Built (M7):** `build_control_car.py`. It keeps the floor-to-ceiling bridge glass and takes its styling from photos of real control cars (Graf Zeppelin and museum cars): dark-painted framing in panes about 0.5 m wide, lapped aluminium strakes with rivet rows on the solid parts, arched nav/comms windows between metal piers, a rubbing strake round the belly and a leather buffer under it. The bridge structure is the ship's one girder family (`girder_kit.py`; see How to work): a console ring at the sill and a head ring, posts with knees, diagonal braces, overhead beams and the wheel pedestals. The helm and elevator wheels are a wooden rim on a cast aluminium spider of I-section spokes, with turned grips, a brass-capped king spoke and a riveted hub (the part is `Wheel_body`: a `_wheel` suffix would import as a Godot vehicle wheel). The glass roof's frame is one grid with riveted plates at the crossings, and the roller blinds hang outboard of the girders, between them and the glass. The station parts (wheels, telegraphs, gas-valve and ballast panels, tube horns, the ship's telephone, and the engine-room telegraph repeaters in the gondolas) are modelled in `build_station_props.py` and shown by `ArtPart` nodes in each station's scene (`game/scenes/stations/`). **Detail pass (2026-12-10):** the car is split into `car_bridge.py`, `car_navcomms.py`, `car_turret.py` and `car_exterior.py` over the shared `detail_kit.py`, furnished and fitted out at the density of a WWII bomber-nose sim interior (IMPLEMENTATION.md §15). That density, not that style, is the bar for every other space. The bomber-nose image is `refs/detail-bomber-nose.webp`; `refs/detail-sub-engine-room.webp` and `refs/detail-sub-control-panel.webp` set the same bar: walls packed with gauges, handwheels, pipe runs, caged lamps and cabling. They're for density only; the style stays dieselpunk.
- The glazed bridge is the main view out and where the window-rain shader will be applied, so the glass must be separate meshes with their own material.
- Two rooms in one gondola: the bridge (helm and navigating) forward, and a separate nav/comms room aft of it.
- A ladder or shaft in the room leads up to the keel.
- **Fixtures:** a helm wheel, a separate side-facing elevator wheel for altitude, the gas-venting control (lever or similar), speaking tubes with horn mouthpieces, engine telegraph dials, a compass, fold-down chart tables, a radio operator's desk with a radio set and headphones, and curtained side windows.
- **Comms area details:** brown leather seats on tubular steel frames, a canvas bunk slung overhead on rope lacing, exposed pipes, valves and cylindrical tanks overhead, a gauge panel, riveted floor plates with access hatches, and a carrier-pigeon crate.
- **Size:** cramped. Gauge it from the bridge and comms reference photos.

### 2. Keel corridor
- **Built (M7):** `build_keel.py`, from the layout Godot dumps (IMPLEMENTATION.md §15): a perforated plank, boards beside it, lattice A-frames, longitudinals and wall diagonals with bracing wires, hatch coamings and lamp fittings. **Detail pass (2026-12-10):** `keel_detail.py` adds channel-section girders with gussets, the services along the keel (cable tray, fuel and water mains, control cables over sheaves, lighting conduit), frame fittings and caged lamps. The crew-quarters furniture, tanks and ballast bags are modelled in `build_keel_props.py`, and they're `ArtPart` nodes under `KeelBays` in `ship.tscn`. The gondola struts, catwalks and the openings in the envelope are `build_gondola_rigging.py`.
- A walkway one perforated-metal plank wide, with girders on both sides and gas cell fabric pressing in. There are no proper railings.
- Repeating bays. Build one bay as a module.
- **Crew quarters:** open bays beside the walkway inside the keel frame, with no walls: metal-frame cots, folding tables, and hammocks slung parallel to the walkway along its side. Tanks hang from the girders in the bays nearby. See `refs/keel-crew-quarters.jpg`.
- **Floor hatches:** the shafts down to the control car and the chin turret open beside the walkway on the starboard side, never across it, with the ladder rails standing up out of the hatch.
- **Ring ladders:** a rope ladder at every frame ring runs from the keel, in the gap between two gas cells, up to the dorsal catwalk. See `refs/hull-ring-ladders.jpg`.
- **Built (M7):** `build_hull_internals.py`: the frame rings, longitudinals and shear wires; the dorsal catwalk (one plank, a port handline); the side catwalks and cross-gangways; rope ring ladders; steel ladders and railed platforms for the nose and tail guns, and the dorsal gun position after `refs/dorsal-platform-photo.webp` (the envelope folded back round it, slatted crescents, a single wire). Detail pass: stanchions, wires with turnbuckles, toe boards and wire hangers on the nose and tail walkways, lamps on arms, ready-use ammunition racks, extinguishers and speaking tubes by the turrets; on the dorsal gun platform a bolted gun ring, a dogged and hinged hatch, a jackstay with a harness clip, a signal lamp, a coiled line and a kit bag; riveted glazing bars and a bolted rim on the domes; doped seam tapes over the outer cover's inside face.
- **Gas cells (M7):** `build_gas_cells.py` → `gas_cells.glb`. Each cell keeps the grey-box cylinder's size (from the layout dump), so hole patches still sit on it. The fabric pillows out between a diamond net of cord (1.6 m mesh) and rounds into flat ends with radial and ring cords. It's a patchwork of three close shades of goldbeater's skin, with old repair patches. Manoeuvring valves sit either side of the dorsal catwalk with their cords run forward; relief valves and a tied-off inflation sleeve hang underneath. The cell number is stencilled on the flanks, underneath and on both ends.
- **Dorsal catwalk:** a walkway along the top of the ship inside the envelope, above the cells, leading forward to the observation point and dorsal gun.
- **Side catwalks:** a narrow walkway along each flank at mid-height, between the cells and the envelope, its outer edge against the envelope and no rail on the inside. Narrow cross-gangways at the ring ladders join them, spanning the gap between two cells. See `refs/hull-catwalk.jpg` for the feel.
- **Nose and tail:** a ladder at each end of the keel climbs to a platform running out into a framed glass dome that caps the hull's tip, facing straight forward or aft.

### 3. Engine gondola (x4)
- **Built (M7):** `build_engine_gondola.py`, one starboard module mirrored for port (IMPLEMENTATION.md §15). Lattice ribs and stringers, a window band wrapping a glazed bow, two inline sixes with exhausts up through the roof to silencers, a shared gearbox with two clutch levers, throttles and tachometers, and a two-blade wooden prop that spins with the throttle. **Detail pass (2026-12-10):** `gondola_detail.py` fits out the engines, gearbox and room at the control car's density. Port gondolas use their own mirrored export, `engine_gondola_port.glb`, so the lettering reads. The engine telegraph and the gun are drawn by their stations; the struts and catwalk are `build_gondola_rigging.py`.
- **Two engines per gondola,** side by side, with a narrow center walkway between them.
- **Both engines drive one propeller** through a shared gearbox. Each engine has its own clutch, so either can be disconnected while the other keeps the prop turning. Model one large propeller per gondola, plus a visible gearbox and two clutch levers.
- Lattice girder walls and ribs, and a band of windows along the upper walls and across the front.
- **Engines:** inline engines with exhaust pipes curving up through the roof. Use blocky stand-ins first.
- Engine telegraph dials overhead, with a reply handle for acknowledging orders. Also hand levers (a throttle for each engine), a tachometer for each engine, small fuel/oil canisters, a plain metal seat, and brass and copper fittings.
- **Gun position:** one machine gun inside every engine gondola, at an open window in the outboard wall, with the gunner standing in the aisle. See `refs/engine-gondola-gunner-illustration.jpg`. The game uses the turret gun's model there for now.
- **Size:** cramped. Gauge it from the engine-room reference photo.
- Four in total, two on each side of the hull. The positions are staggered along the hull so that no gondola sits in another's prop wash.
- Reached by external catwalks.

### 4. Magazine and bomb bay — amidships
- A room in the keel corridor, inside the envelope (not a gondola). Its floor/belly opens to drop ordnance.
- **Layout** (`refs/bomb-bay-sketch.png`): the keel catwalk runs through the middle. Two bomb racks stand each side of it, port and starboard, one behind the other, on the hull bottom right behind the catwalk railings, so crew squeeze through between them: four racks in all. Each holds six bombs horizontally, two columns of three in a staggered stack (the outer column half a row higher, so the bombs nest), on a hold/release mechanism, for 24 bombs in the ship. Under the whole bay is one big pair of clamshell doors in the hull underside, spanning both racks and the catwalk and hinged at their outer edges. With them open, the catwalk crosses directly over open sky.
- **Bombs:** the standard bomb is a WW2-style general-purpose bomb, as in the inset photo of `refs/bomb-bay-sketch.png`: a cylindrical body with a rounded nose, a box-fin tail, olive paint with yellow bands, and lugs for the rack.
- **Advanced bomb (later):** after the 1916 Zeppelin high-explosive bomb (`refs/zeppelin-bomb-1916.webp`): a pear-shaped cast body, a ring tail and a carrying shackle.
- **Built (M7):** `build_bomb_bay.py`: the bomb, the racks with hanger bars, release units and sway braces, the clamshell doors and the opening's frame. Detailed on 2026-12-10: fuzes and stencils on the bomb, riveted angle-section racks, a door winch and actuators, and a bomb hoist. The railed catwalk over the bay is `build_keel.py`'s.
- The grey-box in Godot (`BombBay`, IMPLEMENTATION.md §14) sets the sizes: the bay is centred 5 m forward of amidships, with doors 4.2 m along the ship by 3.1 m across. Racks are about 1.1 m long, with bomb columns 0.64 and 0.92 m out from the centreline. The catwalk railings are 0.37 m out. Inner-column rows sit 0.2, 0.6 and 1.0 m above the keel floor, and the outer column 0.2 m higher. The bomb is 1.2 m long and 0.28 m across. The catwalk is railed across the bay, and the release panel stands at the bay's forward end.

### 5. Turrets
- **On the envelope:** a dorsal gun and observation point on top, plus guns at the nose and at the rear of the envelope. The dorsal gun is at the forward end of the dorsal catwalk, up a short ladder. The nose and tail guns are reached from the ends of the keel.
- **Dorsal platform look** (`refs/dorsal-platform-photo.webp`): a flat deck of corrugated grating let into the top of the envelope near the nose, rails on thin stanchions with wire, canvas windbreak flaps laced to the envelope either side, curved ring seats around the gun mounts, and the access hatch with its ladder at the platform's aft end.
- **Engine gondolas:** one gun inside each, at a side window (see above).
- Dedicated gun gondolas are deprecated.
- **Chin turret:** one turret forward of and above the bridge, poking down out of the keel just above the control gondola.

### 6. Turret gun (one invented design)
- **Built (M7):** `build_turret_gun.py`, three pivoted parts (mount, yoke, gun) that `TurretStation` slews and elevates. It has an anti-aircraft ring sight on the sight camera's line.
- Its look comes from the MG42 and the DP machine gun: a perforated barrel jacket, a flared cone muzzle, and stamped steel with some wood.
- Its size and heft come from the Browning M2: large and heavy, with spade grips, a pintle or ring mount, and a belt feed from an ammo box.

## Build order
1. ~~The control car interior, with its window glass as separate meshes ready for the rain shader in Godot.~~ Done (M7, `build_control_car.py`).
2. The girder and walkway module kit.
3. ~~The keel corridor bay.~~ Done (M7, `build_keel.py`, the whole keel rather than one bay), with the gondola connections (`build_gondola_rigging.py`).
4. ~~An engine gondola.~~ Done (M7, `build_engine_gondola.py`), with the turret gun (`build_turret_gun.py`).
5. Everything else.

## Not decided yet
- The magazine (ammo stores) layout.
- How art goes into the game beyond the visual-only first pass (for example, collision taken from the models with `-col` meshes) is **[Proposed]** above; ask before changing it.

## Reference images
See the `refs` folder in this repo.
