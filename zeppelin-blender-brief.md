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
- Start with grey-box block-outs at correct scale. Detail comes later.
- Check your work with viewport screenshots as you go.
- Export as glTF for Godot.
- Work in meters: 1 ft = 0.3048 m.

## Fitting the grey-box [Proposed]
- **Art is visual only at first.** Godot keeps the grey-box's collision, ladders, stations, nav graph and hole points, and hides each grey-box space's visuals once its model lands. So a model must match the grey-box's walkable surfaces: floors, walkways, ladders, doorways and hatches where the table below puts them, within a few centimetres. Detail can go anywhere that isn't walked through.
- **If a size has to change,** change it in `ship_dims.gd` / `ship_greybox.gd` too, in the same change, and rerun `--autotest-nav` (every walked edge must still have floor under it).
- **Coordinates.** Godot ship space: origin on the centreline at the keel floor amidships, +Y up, −Z forward (the nose is at −103.65 m). In Blender, forward is +Y and up is +Z, so a Godot point (x, y, z) is Blender (x, −z, y). The glTF exporter maps it back.
- **Origins.** Unique spaces (control car, keel, envelope, turrets) export in ship space, origin at the ship origin, so they drop in at identity. Repeated modules (a keel bay, an engine gondola) export about their own origin, and Godot places each copy where the grey-box puts it.

## Grey-box dimensions (Godot ship space, metres)
| Part | Size and place |
|---|---|
| Hull | 207.3 m long, radius 12.0 m, axis 11.5 m above the keel floor amidships. Profile: radius = 12 × (4u(1−u))^0.45, u = 0 at the nose to 1 at the tail. Gun ports cut 2 m in from each tip. |
| Frame rings | 21 rings, 9.57 m apart, from z −95.65 to +95.65. 20-sided, 0.25 m inside the envelope, girders 0.22 m; longitudinals on every second side. |
| Gas cells | 20, one between each pair of rings, 1.6 m gap between cells at each ring. Amidships: radius 9.15 m, axis 12.0 m up. Cell bottoms 2.8 m above the keel floor. |
| Keel corridor | z −96.5 to +96.5, following the hull bottom (floor 0.5 m above it; rises to 7.2 m at the ends). Triangular section 3.0 m wide by 2.8 m high, a 0.7 m plank, bays every 2.5 m. |
| Ring ladders | 18, at frame rings, 0.75 m off the centreline (starboard, except port at z −19.1), keel floor to dorsal catwalk. Rungs every 0.3 m, 0.44 m wide. |
| Dorsal catwalk | 0.6 m wide (one plank), floor 2.2 m below the top of the hull (21.3 m up amidships), keel length. A handline at 1.0 m on the port side only (an invisible guard on starboard). Each ring ladder tops out on a landing beside the plank, out to 1.25 m from the centreline, as does the foot of the dorsal-gun ladder. |
| Side catwalks | Both flanks, floor 11.0 m up (0.5 m below the axis), 0.5 m wide, outer edge 0.4 m inside the envelope, z −87.1 to +87.1. No inner rail. A 0.6 m cross-gangway at every ring ladder, with a 0.8 m gap where the ladder passes. |
| Control car | Centre z −62.0, floor 2.33 m below the keel floor amidships, hung 1.5 m below the hull bottom. 3.2 m wide, 9.0 m long, 2.4 m high. Bridge forward of a partition 0.5 m aft of centre; nav/comms aft. Shell: see §1 below. Hatch to the keel at its aft end, starboard, 0.75 m off the centreline (z −58.7 to −57.6). |
| Chin turret | Gun tub at z −71.5, radius 1.7 m, floor 0.33 m above the keel floor amidships (2.7 m below the keel floor there), down a ladder through a hatch beside the walkway. |
| Engine gondolas | Four, 2.8 m wide, 2.6 m high, 8.5 m long. Centres: (−9.10, −1.19, −30), (9.26, −1.40, −20), (−9.00, −1.05, 35), (8.73, −0.71, 45). Engines 0.6 × 1.1 × 2.8 m either side of the aisle, aft; gun window 1.9 m forward of centre, 1.4 m wide. A 0.8 m external catwalk from a door in the keel's side wall. |
| Nose and tail guns | Platforms 3.05 m above the keel's ends, 2.4 m wide, up a short ladder, running out to the gun ports. |
| Dorsal gun | Forward end of the dorsal catwalk (z −94), platform 2.6 × 3.7 m on top of the envelope (17.1 m up), up a short ladder. |
| Bomb bay | See §4 below. |

## Overall ship (full scale, not reduced)
- Based on the USS Shenandoah's layout. Length is 680 ft (about 207 m), diameter is 79 ft (about 24 m).
- A rigid frame of triangular-section lattice girders (riveted, perforated metal), with about 20 gas cells inside, held by netting.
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
- **Built (M7):** `build_control_car.py`. It keeps the floor-to-ceiling bridge glass and takes its styling from photos of real control cars (Graf Zeppelin and museum cars): dark-painted framing in panes about 0.5 m wide, lapped aluminium strakes with rivet rows on the solid parts, arched nav/comms windows between metal piers, a rubbing strake round the belly and a leather buffer under it. The bridge structure is **perforated aluminium girders** (round lightening holes between flanges, as in the Graf Zeppelin's control room): a console ring at the sill, diagonal braces, overhead beams and the wheel pedestals. The wheels have the same perforated web. Reuse `Part.girder` for the girder kit (build order item 2). The station-drawn parts (wheels, telegraphs, gas-valve and ballast panels, tube horns, the comms board, the turret gun) aren't modelled; they stay as the stations draw them.
- The glazed bridge is the main view out and where the window-rain shader will be applied, so the glass must be separate meshes with their own material.
- Two rooms in one gondola: the bridge (helm and navigating) forward, and a separate nav/comms room aft of it.
- A ladder or shaft in the room leads up to the keel.
- **Fixtures:** a helm wheel, a separate side-facing elevator wheel for altitude, the gas-venting control (lever or similar), speaking tubes with horn mouthpieces, engine telegraph dials, a compass, fold-down chart tables, a radio operator's desk with a radio set and headphones, and curtained side windows.
- **Comms area details:** brown leather seats on tubular steel frames, a canvas bunk slung overhead on rope lacing, exposed pipes, valves and cylindrical tanks overhead, a gauge panel, riveted floor plates with access hatches, and a carrier-pigeon crate.
- **Size:** cramped. Gauge it from the bridge and comms reference photos.

### 2. Keel corridor
- **Built (M7):** `build_keel.py`, from the layout Godot dumps (IMPLEMENTATION.md §15): a perforated plank, boards beside it, lattice A-frames, longitudinals and wall diagonals with bracing wires, hatch coamings and lamp fittings. The crew-quarters furniture, tanks and ballast bags are still the grey-box's (`KeelBays`). The gondola struts, catwalks and the openings in the envelope are `build_gondola_rigging.py`.
- A walkway one perforated-metal plank wide, with girders on both sides and gas cell fabric pressing in. There are no proper railings.
- Repeating bays. Build one bay as a module.
- **Crew quarters:** open bays beside the walkway inside the keel frame, with no walls: metal-frame cots, folding tables, and hammocks slung parallel to the walkway along its side. Tanks hang from the girders in the bays nearby. See `refs/keel-crew-quarters.jpg`.
- **Floor hatches:** the shafts down to the control car and the chin turret open beside the walkway on the starboard side, never across it, with the ladder rails standing up out of the hatch.
- **Ring ladders:** a rope ladder at every frame ring runs from the keel, in the gap between two gas cells, up to the dorsal catwalk. See `refs/hull-ring-ladders.jpg`.
- **Built (M7):** `build_hull_internals.py`: the frame rings, longitudinals and shear wires; the dorsal catwalk (one plank, a port handline); the side catwalks and cross-gangways; rope ring ladders; steel ladders and railed platforms for the nose and tail guns, and the dorsal gun position after `refs/dorsal-platform-photo.webp` (the envelope folded back round it, slatted crescents, a single wire). The gas cells are still grey-box.
- **Dorsal catwalk:** a walkway along the top of the ship inside the envelope, above the cells, leading forward to the observation point and dorsal gun.
- **Side catwalks:** a narrow walkway along each flank at mid-height, between the cells and the envelope, its outer edge against the envelope and no rail on the inside. Narrow cross-gangways at the ring ladders join them, spanning the gap between two cells. See `refs/hull-catwalk.jpg` for the feel.
- **Nose and tail:** a short ladder at each end of the keel climbs to a platform running out to the gun port in the hull's tip.

### 3. Engine gondola (x4)
- **Built (M7):** `build_engine_gondola.py`, one starboard module mirrored for port (IMPLEMENTATION.md §15). Lattice ribs and stringers, a window band wrapping a glazed bow, two inline sixes with exhausts up through the roof to silencers, a shared gearbox with two clutch levers, throttles and tachometers, and a two-blade wooden prop that spins with the throttle. The engine telegraph and the gun are drawn by their stations; the struts and catwalk are `build_gondola_rigging.py`.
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
- **Built (M7):** `build_bomb_bay.py`: the bomb, the racks with hanger bars, release units and sway braces, the clamshell doors and the opening's frame. The railed catwalk over the bay is `build_keel.py`'s.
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
