# Lift: Blender Build Brief

For: a Claude session driving Blender through Blender MCP.
Source: design conversations on 2026-12-07. See also `DESIGN.md` (game design) and `IMPLEMENTATION.md` §5 (pipeline conventions: naming, marker empties, export paths).

## The game, in one paragraph
A first-person, dieselpunk airship crew sim. Players walk around inside a war zeppelin, run between stations and fight aircraft and other airships over a world of floating islands. Everything below is for a walkable first-person interior. It will be imported into Godot 4.

## How to work
- Build things as reusable Python scripts or Geometry Nodes setups, not one-off manual edits, so parts can be regenerated and tweaked.
- Make modular pieces: one girder family, one walkway family, and so on, repeated along the hull.
- Start with grey-box block-outs at correct scale. Detail comes later.
- Check your work with viewport screenshots as you go.
- Export as glTF for Godot.
- Work in meters: 1 ft = 0.3048 m.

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
- A streamlined, Airstream-like car: the lower edges curve round into the belly and the nose is rounded in plan. The bridge is glazed floor to ceiling, and the glass wraps round the curved lower edges and the nose so the crew can see down past their feet. Glazed ceiling panels over the front of the bridge. The Godot grey-box (`ShipGreybox._build_car_shell`) sets the sizes: 0.75 m lower radius, belly 0.35 m under the floor, nose rounded over 1.6 m to 55% width.
- The glazed bridge is the main view out and where the window-rain shader will be applied, so the glass must be separate meshes with their own material.
- Two rooms in one gondola: the bridge (helm and navigating) forward, and a separate nav/comms room aft of it.
- A ladder or shaft in the room leads up to the keel.
- **Fixtures:** a helm wheel, a separate side-facing elevator wheel for altitude, the gas-venting control (lever or similar), speaking tubes with horn mouthpieces, engine telegraph dials, a compass, fold-down chart tables, a radio operator's desk with a radio set and headphones, and curtained side windows.
- **Comms area details:** brown leather seats on tubular steel frames, a canvas bunk slung overhead on rope lacing, exposed pipes, valves and cylindrical tanks overhead, a gauge panel, riveted floor plates with access hatches, and a carrier-pigeon crate.
- **Size:** cramped. Gauge it from the bridge and comms reference photos.

### 2. Keel corridor
- A walkway one perforated-metal plank wide, with girders on both sides and gas cell fabric pressing in. There are no proper railings.
- Repeating bays. Build one bay as a module.
- **Crew quarters:** open bays beside the walkway inside the keel frame, with no walls: metal-frame cots, folding tables, and hammocks slung parallel to the walkway along its side. Tanks hang from the girders in the bays nearby. See `refs/keel-crew-quarters.jpg`.
- **Floor hatches:** the shafts down to the control car and the chin turret open beside the walkway on the starboard side, never across it, with the ladder rails standing up out of the hatch.
- **Ring ladders:** a ladder at every frame ring runs from the keel, in the gap between two gas cells, up to the dorsal catwalk. See `refs/hull-ring-ladders.jpg`.
- **Dorsal catwalk:** a walkway along the top of the ship inside the envelope, above the cells, leading forward to the observation point and dorsal gun.

### 3. Engine gondola (x4)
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
- The grey-box in Godot (`BombBay`, IMPLEMENTATION.md §14) sets the sizes: the bay is centred 5 m forward of amidships, with doors 4.2 m along the ship by 3.1 m across. Racks are about 1.1 m long, with bomb columns 0.64 and 0.92 m out from the centreline. The catwalk railings are 0.37 m out. Inner-column rows sit 0.2, 0.6 and 1.0 m above the keel floor, and the outer column 0.2 m higher. The bomb is 1.2 m long and 0.28 m across. The catwalk is railed across the bay, and the release panel stands at the bay's forward end.

### 5. Turrets
- **On the envelope:** a dorsal gun and observation point on top, plus guns at the nose and at the rear of the envelope. The dorsal gun is at the forward end of the dorsal catwalk, up a short ladder. The nose and tail guns are reached from the ends of the keel.
- **Dorsal platform look** (`refs/dorsal-platform-photo.webp`): a flat deck of corrugated grating let into the top of the envelope near the nose, rails on thin stanchions with wire, canvas windbreak flaps laced to the envelope either side, curved ring seats around the gun mounts, and the access hatch with its ladder at the platform's aft end.
- **Engine gondolas:** one gun inside each, at a side window (see above).
- Dedicated gun gondolas are deprecated.
- **Chin turret:** one turret forward of and above the bridge, poking down out of the keel just above the control gondola.

### 6. Turret gun (one invented design)
- Its look comes from the MG42 and the DP machine gun: a perforated barrel jacket, a flared cone muzzle, and stamped steel with some wood.
- Its size and heft come from the Browning M2: large and heavy, with spade grips, a pintle or ring mount, and a belt feed from an ammo box.

## Build order
1. The control car interior, with its window glass as separate meshes ready for the rain shader in Godot.
2. The girder and walkway module kit.
3. The keel corridor bay.
4. An engine gondola.
5. Everything else.

## Not decided yet
- The magazine (ammo stores) layout.

## Reference images
See the `refs` folder in this repo.
