# Lift — Game Design Document

Working title: **Lift**
Version: 1.0 (2026-12-07). This document replaces `zeppelin-crew-concept.md` as the source of truth for design.
Companion docs: `IMPLEMENTATION.md` (how we build it), `zeppelin-blender-brief.md` (art and modelling brief), `refs/` (reference images).

**Status tags** used below:
- **[Decided]**: agreed in design conversations. Change only by explicit decision.
- **[Proposed]**: a default filled in while writing this document. Treat it as the plan until someone overrules it.
- **[Open]**: not decided; needs a call before the feature is built.

---

## 1. Overview

### 1.1 Pitch [Decided]
A first-person crew simulation aboard a dieselpunk war zeppelin. You run between stations and work them with your own hands, while also managing the crew. It sits between UBOAT and Bomber Crew, and it's a step away from the studio's usual strategy and simulation games.

### 1.2 Design pillars
1. **The ship is the character.** One big, readable machine. Every system is visible, physical and reachable on foot.
2. **Hands on the controls.** Every station is something you operate in first person: wheels, levers, telegraphs, guns. No abstract menus for ship control.
3. **Distance is a cost.** The ship is full scale, so walking from the bridge to the tail takes time. Where you stand, and where your crew stands, matters.
4. **Coordination under pressure.** Systems pull on each other. Bombing changes buoyancy, damage changes lift, and engines need people. The fun comes from keeping everything balanced while under fire.
5. **Sky as spectacle.** Huge aerial vistas, floating islands and a fog floor below.

### 1.3 Platform and players
- First person, 3D. **[Decided]**
- Single player with AI crew, and online co-op mixing human players and AI crew. **[Decided]**
- PC first. **[Proposed]**
- Up to 4 human players per ship, with AI crew filling the remaining stations. **[Proposed]**

---

## 2. Setting [Decided]

- A fantastical dieselpunk world, not historical WWI.
- Floating island nations are at war. Zeppelins cross open sky between islands the way warships crossed the Channel in the 1800s and 1900s.
- The look is driven by big aerial skyscapes.
- **The fog floor:** an opaque layer of fog below the islands. Nobody can see through it. A ship that sinks into it has a limited time to climb back out (see 6.5).

---

## 3. Core loop

**[Decided]** in outline, **[Proposed]** in the details.

1. **Briefing:** choose the next story mission or an optional sortie.
2. **Prepare:** spend resources on upgrades, set the loadout (ordnance, ammunition, fuel, ballast) and assign crew to stations.
3. **Sortie:** fly, navigate, fight aircraft (and later airships), carry out bombing runs, and manage buoyancy and damage.
4. **Return:** debrief, collect rewards and repair.
5. Repeat until the campaign ends.

---

## 4. Player and crew

### 4.1 The player [Decided]
- First person. You move on foot through the ship's walkways, ladders and rooms.
- You can take over **any** station directly.
- You can't climb girders. Movement is limited to walkways, ladders and floors.

### 4.2 Solo play [Decided]
- The rest of the crew is AI.
- You are effectively the captain.

### 4.3 Co-op [Decided]
- Human players and AI crew can be mixed.
- There is **no designated captain**. Everyone can use every station, and players work out who does what between themselves, as in Barotrauma.
- Any player can give orders to the AI crew. **[Proposed]**

### 4.4 AI crew [Decided]
- Orders are issued through the ship's **internal comm system**.
- An AI crew member goes to the station you assign and keeps doing that station's job until you move them. Engine gondola crew are the exception: they're assigned to a whole gondola (below).
- **[Decided]** ~~Until AI crew exist (M4), an engine gondola nobody is crewing is worked by a stand-in.~~ Since M4 the stand-ins are gone: a gondola crewed by AI answers telegraph orders after a short delay, a gondola a player is crewing answers only when that player moves the reply handle, and an uncrewed gondola holds its throttle (6.1).
- **[Decided]** (2026-12-11) AI crew in an engine gondola are assigned to the gondola, not to one of its stations. They take on its jobs as needed: answer the telegraph when an order is unanswered, fix the engine when it falls below a set health, and otherwise man the gun. They never leave the gun while a fighter is in its field of fire, except to put out an engine fire (the user's call, 2026-12-11). **[Proposed]** The details:
  - Order of jobs: put out an engine fire, answer the telegraph, repair the engine, man the gun, stand by in the aisle.
  - Repairs start below 60% health. Once started they go on to full health, unless a fighter comes into the gun's arc while nobody is on the gun.
  - Two crew in one gondola split the jobs. A job a player is already doing (at the engine controls or the gun) is left to them.
  - A fire beats the gun. Everything else (an order, a repair) waits until the gun's arc is clear. Once the fire is out they go straight back to the gun if a fighter is still in its arc.
  - Someone in the gondola but away from the reply handle keeps the engines running up to the setting already answered. A new order still waits for someone at the handle (6.1).
- **[Proposed]** The main comms panel is at the radio operator's desk in the nav/comms room. It lists the AI crew with what each is doing; you pick a crew member and a post. Posts are any station outside the engine gondolas, "crew gondola N", "damage control" or "stand by on the keel". Sending someone to a post another AI holds swaps the two.
- **[Proposed]** Speaking tubes are on the bridge, at four points along the keel and on the dorsal catwalk. Each gives the same orders as the main panel.
- **[Proposed]** The bridge's standing orders are part of the panel: a course for the helm and an altitude for the elevator. An AI at the helm or elevator wheel steers for them, so the captain can leave the bridge.
- **[Proposed]** A player can take over any station an AI is crewing. The AI steps aside, stands by and takes the station back when the player leaves.
- **[Proposed]** AI on damage control take the most urgent job first: fires, then gas-cell holes, engine repairs, control cables, then unmanned gun mounts. They work each job as long as a player would.
- ~~**[Proposed]** Solo play starts with eight AI crew at their posts: an engineer in each of the four gondolas, gunners at the chin turret and the dorsal gun, and two riggers on damage control.~~ **[Decided]** Solo play starts with twelve AI crew. **[Proposed]** Their posts: one crew member in each of the four gondolas (engines and gun), gunners at the chin turret and the dorsal gun, a helmsman, an elevator man, a bomb aimer at the bombsight, and three riggers on damage control.
- **[Proposed]** An AI bomb aimer opens the bay doors when an unstruck target comes within 1.5 km and shuts them when none is left in range. It drops one bomb whenever the crosshairs sit on a target, then waits for that bomb to land before trying the same target again. Lining up the run is the bridge's job.
- **[Proposed]** Orders can be given from the bridge's main comms panel and from any speaking-tube point on the ship. Each order is a station assignment ("Jensen → Engine Gondola 2 Port"). A few task orders cover the cases a station doesn't: "patch gas cells in section X", "resupply turret Y".
- **[Proposed]** AI crew walk the ship like players do, so a reassignment takes real travel time.
- **[Proposed]** At turrets, AI gunners have a skill level that sets how well they lead targets. They are noticeably worse than a good human gunner.

### 4.5 Crew members and death
- **[Proposed]** A named crew roster that carries across the campaign.
- **[Proposed]** Crew can be wounded. A wounded crew member leaves their station and has to be treated or rest.
- **[Decided]** AI crew (bots) can die. A dead bot is gone for good and has to be replaced from the roster. (M4: killed bots are listed as lost; replacement comes with the roster in M6.)
- **[Decided]** Players don't die permanently. A downed or killed player respawns on the central keel, amidships. The respawn delay is a tunable. **[Proposed]**

---

## 5. The ship

### 5.1 Scale and frame [Decided]
- **LZ 127 Graf Zeppelin's size and hull shape** (the user's call, 2026-12-09, replacing the Shenandoah's 207 × 24 m): **236.6 m long and 30.5 m in diameter**, at full scale, after `refs/graf-zeppelin-plan.webp`. A blunt nose, a long nearly parallel middle, a long tail cone, and long low cruciform fins. The interior layout (keel, gondolas, control car, catwalks) keeps its own plan, stretched to the new length.
- A rigid frame of triangular lattice girders: LZ 127's main rings, 10–15 m apart, hold 17 gas cells in netting.
- **No axial corridor:** LZ 127's walkway through the cells along the hull's axis was tried and dropped (the user's call, 2026-12-09).
- **Keel corridor:** a one-plank-wide gangway along the bottom of the hull, the full length of the ship. It's the main route through the ship. **[Decided]** Floor hatches down to the control car and the chin turret open beside the gangway, never across it, so the keel can be walked end to end. Along it are fuel tanks, oil, water ballast bags, food lockers, berths, crew quarters and speaking tubes.
- Walking the whole keel at a jog (6.6 ft/s) takes about 102 seconds. That's intentional.
- **[Proposed]** Sprinting is 6 m/s, so the keel takes about half a minute at a run.

### 5.2 Spaces and stations

| Space | Location | Stations / contents | Status |
|---|---|---|---|
| **Control car: bridge** | Front gondola, forward room. **[Decided]** Streamlined, Airstream-like: the lower edges curve round into the belly and the nose is rounded in plan, almost a half circle, like the real cars in the reference photos. The bridge is glazed floor to ceiling, and the glass wraps round the curved lower edges and the nose, so you can see down past your feet while lining up a bombing run. | Helm (rudder) wheel, elevator (altitude) wheel, gas-venting control, ballast release, engine telegraphs, compass, speaking tubes | Decided (ballast release here: Proposed) |
| **Control car: nav & comms** | Front gondola, separate room aft of the bridge | Chart table (a station, 6.6), radio operator's desk and set, gauge panel, pigeon crate | Decided |
| **Chin turret** | Pokes out of the keel forward of and above the control gondola | 1 turret gun | Decided |
| **Keel corridor** | Full length, bottom of hull | Main walkway, tanks, ballast bags, berths, quarters. Crew quarters are open bays beside the walkway inside the keel frame: cots, folding tables, and hammocks slung parallel to the walkway along its side (`refs/keel-crew-quarters.jpg`) | Decided |
| **Magazine & bomb bay** | Amidships, a room in the keel inside the envelope (not a gondola) | Bomb racks, bomb-bay doors in the hull underside, ammo stores | Decided |
| **Engine gondolas ×4** | Two per side, staggered so none sits in another's prop wash | Two engines, one either side of a centre aisle, driving one propeller through a shared gearbox; per-engine clutch, throttle and tachometer; telegraph repeater with reply handle overhead; 1 gun inside, firing out of an open side window (`refs/engine-gondola-interior.jpg`, `refs/engine-gondola-gunner-illustration.jpg`) | Decided |
| **Dorsal gun / observation point** | Top of the envelope, at the forward end of the dorsal catwalk | 1 turret gun on a railed platform; reached along the dorsal catwalk and up a short ladder through the envelope | Decided |
| **Nose turret** | Nose of the envelope | 1 turret gun; reached by catwalks inside the hull | Decided |
| **Tail turret** | Rear of the envelope | 1 turret gun; reached by catwalks inside the hull | Decided |
| **Gas cells ×~20** | Above the keel | Patchable fabric, a vent valve on top of each cell. Reached from the keel (undersides), the ring ladders (end faces) and the dorsal catwalk (tops), 5.3 | Decided |

There are no dedicated gun gondolas. **[Decided]** (deprecated)

**Prototype layout [Proposed]** (M3 grey-box):
- **Engine gondolas:** the engine controls (repeater and reply handle) are at the forward wall. The two engines sit aft of amidships, either side of the centre aisle. The gun is in the forward half, at an open window in the outboard wall, so it covers that side of the ship. A door amidships on the inboard side opens onto the catwalk. The gun keeps the turret gun's model for now. **[Decided]**
- **Nose and tail turrets:** glazed domes in the spirit of a Lancaster's or B-17's tail turret (the user's call, 2026-12-09): the envelope ends in a clean circular cut at each tip, capped by a framed glass hemisphere facing straight forward (nose) or straight aft (tail). A platform at the side catwalks' height runs from a ladder at the keel's end into each dome. Each gun covers its dome's hemisphere (85° either side, 60° up or down) and can't swing back into the ship.
- **Dorsal gun:** a railed platform on the hull's back at the forward end of the dorsal catwalk, reached by a short ladder up from the catwalk.

**Gun count:** 8 guns (chin, dorsal, nose, tail, and one inside each of the 4 engine gondolas).

### 5.3 Traversal [Decided]
- Internal catwalks run the length of the ship. External catwalks lead out to the engine gondolas.
- A ladder or shaft connects the control car to the keel.
- **Ring ladders [Decided]:** a ladder runs up at each frame ring, in the gap between two gas cells, from the keel to the dorsal catwalk (`refs/hull-ring-ladders.jpg`). They're rope ladders: wooden rungs lashed between two hemp ropes, held taut from the keel to the catwalk, so they climb like any other ladder (the user's call, 2026-12-09). From a ladder you can reach the end faces of the cells either side of it, at any height.
- **Dorsal catwalk [Decided]:** runs along the top of the ship inside the envelope, above the cells. It goes forward to the observation point and dorsal gun, which sit on top of the envelope up a short ladder. It's minimal (the user's call, 2026-12-09): a single 0.6 m plank with a handline on one side only, and the ring ladders come up beside it onto small landings.
- **Dorsal gun position:** after `refs/dorsal-platform-photo.webp`: a slatted deck let into the envelope's back, the envelope's fabric folded back round the opening, a single low wire round the open sides, slatted standing crescents and the ladder's hatch at the aft end.
- **Side catwalks [Decided]:** a narrow catwalk (0.5 m) along each flank at mid-height, between the cells and the envelope. Its outer edge is against the envelope (just inside the frame rings); there's no rail on the inside, over the drop beside the cells. **[Proposed]** A narrow cross-gangway at every ring ladder spans the gap between two cells from flank to flank; you step off the ladder onto it sideways. Holes square on the flanks are patched from the side catwalks.

### 5.4 Mood along the ship [Decided]
Refined at the front (bridge: painted walls, curtains, carpet runner). Lived-in in the middle (comms: leather seats, canvas bunk, overhead pipes). Raw and industrial at the engines. See `zeppelin-blender-brief.md`.

---

## 6. Flight and buoyancy

### 6.1 Steering and speed [Proposed, except where marked]
- **Helm wheel** (bridge) controls the rudder, which sets the turn rate. A full-scale ship turns slowly and turns are planned ahead.
- **Elevator wheel** (bridge, side-facing) pitches the ship. With forward speed, pitch adds or removes dynamic lift, so you can climb or dive without changing buoyancy.
- **Engine telegraphs [Decided]:** the bridge sets an order for each gondola (Stop, Slow, Half, Full, Flank, and Astern). The order shows on the gondola's repeater. The gondola crew acknowledges it with the reply handle and sets the throttles. **An engine only follows an order if someone is crewing it.** This is the central link between the bridge and the engine crews. **[Proposed]** Answering a new order needs someone at the reply handle. Once it's answered, the engines keep running up to that setting while anyone is in the gondola, so its crew can go back to the gun.
- **[Proposed] Steering on the engines:** thrust split across the ship turns her. With one side at Flank and the other Astern she pivots towards the side going astern at about 3°/s, twice the rudder's best, even when stopped (the rudder needs airspeed). Uneven thrust from a damaged engine pulls her round a little too, so the helm has to hold against it.
- Top speed is about 60 mph (27 m/s) at full power on all four gondolas. That's the Shenandoah's normal speed, and it's a starting tunable. **[Decided]** Keep it at 60 mph (the user, 2026-12-12).

### 6.2 Buoyancy [Decided]
- Losing gas makes the ship sink.
- Ballast is limited. Dropping it is how you climb back to neutral.
- **Refilling ballast (the user, 2026-12-11):** condensers on the engine exhausts recover water while the engines run, and the bridge ballast panel sends it into one chosen bag. It's slow (about five minutes per bag with every engine at full power), scales with throttle and stops when the engines do, so dropping ballast is still a real choice. **[Decided]**; the rate is **[Proposed]**.
- Dropping bombs sheds weight. Someone has to release gas at the right time to stay near neutral buoyancy. **The bomb bay and the bridge have to coordinate.**

### 6.3 Buoyancy model [Proposed]
- **Net lift** = (sum of gas lift across all cells) − (total mass). Total mass covers structure, fuel, oil, ballast, ordnance, ammo and crew.
- Net lift drives vertical acceleration, with strong vertical drag so changes feel heavy and slow.
- **Dynamic lift** from the elevator and forward speed is added on top.
- **Venting** (bridge control) opens the cell valves and reduces lift. It's quick to do and permanent for the sortie.
- **Ballast release** (bridge toggles, one per ballast bag) drops water. It increases net lift and is limited. The same panel picks the bag the condensers refill.
- **Part-bag drops (the user, 2026-12-13):** opening a bag's valve starts it draining, and the same key shuts it again, keeping what's left, so ballast can go a fraction of a bag at a time. **[Decided]**. A full bag drains in about 9 s (100 kg/s) so there's time to stop it. **[Proposed]**
- **Fuel burn** slowly lightens the ship over a sortie.
- **Pressure height:** above a set altitude the cells vent automatically. This creates a soft ceiling and makes climbing cost gas.
- The bridge shows an altimeter, a variometer (rate of climb) and a trim/lift gauge so the state can be read at a glance.
- **Trim:** the ship is weighed off level. Lift lost from cells at one end, or ballast dropped from one end, tilts it. Four ballast bags hang forward and four aft, so which bag you drop matters. The elevator works on top of the trim and can correct it, at the cost of some of its range.

### 6.4 Gas cell damage [Decided]
- Gas cells take damage as holes. Patching works like boarding up holes in Sea of Thieves.
- **[Proposed]** Each hole leaks at a rate set by its size. A patch stops the leak but doesn't restore lost gas. Gas can only be refilled between missions.
- **[Decided]** Bullet holes leak slowly (the user's call, 2026-12-09): historically, holes in the gas cells weren't what brought most zeppelins down. A riddled ship loses lift over minutes, not seconds; fire, engines and control damage are the faster threats.
- **[Proposed]** Hits close together enlarge one hole rather than making many.
- **[Decided]** A hole stays roughly where it was hit, so leaks are spread around the ship and a crew has to move to reach them. Holes high on the ship take longer to reach. That's part of the difficulty.
  - **Bottom of the cell:** patched from the keel walkway.
  - **Sides:** the hole is on the cell's interior end face, next to the nearest ring ladder, at about the height of the hit. Patched from the ladder.
  - **Top:** patched from the dorsal catwalk.
- **[Decided]** Bullet holes in the outer cover (the user, 2026-12-11): every round that hits the envelope leaves a hole in the cover for the rest of the mission, so you can see how riddled the ship gets over a fight (a full mission leaves about 250 holes in two minutes and several hundred by the end). They're cosmetic: the leak is the gas cell's hole, and patching a cell doesn't mend the cover. From outside a hole is a small dark dot. From inside it glows with the light outside it, and a hole facing the sun lets in a thin beam of sunlight that lands as a small bright patch on the gas cell or walkway in its way. The beams follow the sun as the ship turns and the day goes on.

### 6.5 Fog floor [Decided in concept; details Proposed]
- Below the islands is a fog layer you can't see through.
- When the ship's lowest point enters the fog, a **countdown** starts (about 60 s, tunable). Climb out before it ends.
- **[Proposed]** Once clear of the fog the clock recovers at 1 s per second, so dipping in and out repeatedly still runs it down.
- **[Decided]** If the countdown runs out, the ship is lost and the mission fails (the user, 2026-12-10). Inside the fog visibility is near zero, instruments are what you fly by, and the ambience turns threatening.
- **[Decided]** After a loss (the user, 2026-12-14): no penalty for now. The mission stays playable and is simply tried again; nothing else in the campaign changes (9).

### 6.6 Navigation and wind
**[Decided]** (the user, 2026-12-12):
- **Targets are out of sight.** A mission's target island is well beyond visibility at the start, about 40 km away (about 25 minutes at 60 mph). Several islands lie on the way. They serve as **skymarks** to navigate by, as **bases for squadrons of enemy fighters** (7.4), or as **additional targets**.
- **The chart table** in the nav/comms room is how the crew finds the way. The chart is marked automatically with the ship's path so far. Someone reads courses off it and calls out new headings to the helm.
- **Wind** pushes the ship off her heading, so the track on the chart drifts from where she's pointed and has to be corrected.
- **A wind indicator on the bridge** shows the wind's speed and direction. A real airship can't feel the wind she's carried in, so this is a game convenience.

**[Proposed]** details:
- The chart covers the mission area, north up. It shows each island with its name, the targets (the objective marked as such), known enemy airfields, the departure point, a compass rose, a 5 km grid and a scale bar. Struck targets are crossed out.
- The track is pencilled in as the ship flies: her path over the ground, with a tick and the time every five minutes. Her present position and heading are marked.
- At the table, the mouse moves a parallel rule from the ship's position. The table reads off the course (true degrees) and distance to where it points, and the time at the present ground speed. A click lays that course on the chart for everyone in the room to see, and a right click rubs it out. Space also passes the laid course to the helm as its standing order (4.4), so in solo you can steer from the chart without crossing to the comms panel.
- Wind is set per level: a direction and speed that veer and gust slowly over a sortie. It carries everything in the air the same way, including the ship, fighters, rounds in flight and falling bombs, so gunnery is unchanged relative to the air and bombs drift downwind as they fall (the bombsight allows for it). The clouds drift with it.
- The bridge's wind indicator is a compass card that turns with the ship's head, like the steering repeater, with an arrow on the card pointing where the wind comes from. Read against the card it gives the true direction; read against the lubber mark it tells the helm which bow or quarter the wind is on. A second dial beside it shows the wind speed in mph.

---

## 7. Combat

### 7.1 Milestone focus [Decided]
1. **First: zeppelin vs. aircraft.** A point-and-shoot, physics-based shooter.
2. **Later:** larger guns for zeppelin vs. zeppelin.
3. Bombing runs (7.5).

### 7.2 Gunnery [Decided]
- Bullets are simulated physical projectiles, not hitscan.
- Players have to **lead** moving targets and allow for **bullet drop**.

**[Decided] details:**
- Projectiles **inherit the ship's velocity**. Shooting from a moving zeppelin feels different depending on which way the gun faces.
- Muzzle velocity is tuned for gameplay rather than realism, starting around 450–600 m/s. At that speed both lead and drop matter at typical ranges (100–800 m). Example: at 500 m/s and 600 m range, flight time is about 1.2 s and drop is about 7 m.
- Light air drag, so bullets slow and drop more at range.
- Tracers every N rounds, so players can correct their aim by eye.
- **No lead indicator by default.** An optional assist reticle is offered as an accessibility setting.
- **Ammunition [Proposed]:** each turret has a ready box. Reloading a belt takes time. Ready boxes are resupplied from the magazine by hand (a crew task). Firing too long overheats the barrel.

### 7.3 Turret gun [Decided]
One invented design:
- **Look:** taken from the MG42 and the DP: a perforated barrel jacket, a flared cone muzzle, stamped steel with some wood.
- **Size and handling:** taken from the Browning M2: large and heavy, spade grips, a pintle or ring mount, belt-fed from an ammo box.
- **[Proposed]** Each mount has limited traverse and elevation arcs, set by where it sits on the ship. Together the 8 guns cover all directions, but no single gun does.

### 7.4 Enemy aircraft [Proposed]
- **Fighters:** fast and agile. They make strafing runs aimed at gas cells, gondolas and turret crews, then break off and line up again.
- **Bombers/torpedo planes** (later): slower and tougher. They make level runs over the ship.
- **Plane damage:** hit points plus a few component hits (engine on fire and smoking, pilot hit). Kills should read clearly: smoke trail, a spinning fall, debris.
- **Attack-run structure:** approach, commit, strafe, break. Every attack has a predictable window when a gunner can punish it, so good leading pays off.
- Enemies arrive in waves set by the mission. ~~**[Decided]** The first level sends three waves of fighters (the user, 2026-12-10), each a while after the one before is shot down; then no more.~~
- **[Decided]** Fighters are based on islands along the way (the user, 2026-12-12). A base scrambles its squadron when the ship passes within range. Bombing the base's airfield stops it sending any more. **[Proposed]** A base sends 3 fighters when the ship comes within 8 km, and another squadron 90 s after one is shot down while she's still in range, up to 3 squadrons. Fighters take off from the island and climb to meet the ship, so the gunners can see them coming. A level can still send timed waves too, such as a patrol early in the sortie.

### 7.5 Bombing [Decided in outline]
- The bomb bay is a room in the keel. Its doors open in the hull underside to drop ordnance.
- ~~The detailed layout will come from the user's rough sketches.~~ **Layout [Decided], from the user's sketch** (`refs/bomb-bay-sketch.png`), in cross-section:
  - The keel catwalk runs straight through the bomb bay, between two bomb racks.
  - Tall racks stand each side of the keel, port and starboard, on the hull bottom and rising beside the keel. Each holds its bombs stacked on a hold/release mechanism.
  - ~~Each rack has its own bomb-bay doors.~~ **[Decided]** One big pair of clamshell doors in the hull underside spans both racks and the keel catwalk. Hinged at their outer edges, they swing down and open, so with the doors open the catwalk crosses directly over open sky.
- **[Decided]** Four racks: two on each side of the keel catwalk. Each holds six bombs, so the ship carries 24.
- **[Decided]** Each side's two racks stand one behind the other along the bay. Each rack holds its six bombs in two columns of three, hanging horizontally with the nose forward. **[Decided]** The stack is staggered: the outer column sits half a row higher than the inner one, so the bombs nest.
- **[Decided]** The standard bomb is WW2-style, as in the sketch's inset photo: a cylindrical general-purpose bomb with a rounded nose, a box-fin tail and painted bands, hung horizontally on the rack.
- **[Decided]** The pear-shaped 1916 Zeppelin bomb (`refs/zeppelin-bomb-1916.webp`: cast body, ring tail, carrying shackle) comes later as an advanced bomb type.
- Dropping bombs lightens the ship (6.2).
- **[Proposed]** Bay and controls, as built (IMPLEMENTATION.md §14):
  - The bay sits amidships in the keel, just forward of the spawn point (doors about 4.2 m long by 3.1 m wide). The catwalk is railed on both sides where it crosses the bay.
  - **[Decided]** The racks crowd the catwalk: they stand right behind its railings, so crew squeeze through between the bombs (about 0.7 m clear).
  - The bomb release panel stands on the catwalk at the bay's forward end. It works the door lever and releases a single bomb, a stick of six, or a salvo of everything left.
  - Bombs only leave with the doors fully open; closing them stops a stick. Bombs go bottom row first, alternating port and starboard.
  - The standard bomb is 250 lb (113 kg), so a full load is about 2.7 t. Each bomb's weight leaves the ship the moment it drops.
  - ~~No AI bomb aimer yet.~~ A bot can be posted to the bombsight (the AI bomb aimer, §4); the release panel isn't a post.
- **[Proposed]**
  - ~~A bombsight station in the bomb-bay floor: the bomb aimer guides the ship over the target by calling corrections to the bridge.~~ **[Decided]** The bombsight is only an aiming reticle: looking down through the hull floor, it marks where a bomb dropped now is expected to land. **[Decided]** It's an eye-to-lens view: black but for a round lens with a little fisheye toward the edge and graduated crosshairs, and the landing zone is what you see under the crosshairs. Lining the ship up is left to the crew talking to the bridge. Built as the station "Bombsight"; **[Decided]** it stands beside the release panel, just forward of the doors (user decision, 2026-12-10; IMPLEMENTATION.md §14).
  - **[Proposed]** Ground targets, for now: painted red-and-white target rings (outer ring 30 m in radius). ~~The test sky has only five islands, all within 4 km of the start, and every one has a target ring.~~ ~~**[Decided]** The first level (the user, 2026-12-10) has one island with one target ring, ahead of the ship.~~ **[Decided]** The target is about 40 km away, out of sight (6.6, the user, 2026-12-12). **[Proposed]** The objective's rings are required. Airfields and other additional targets are optional and don't count towards winning. Bombing every required target wins the mission; losing the ship in the fog loses it (§6.5). A bomb landing inside a ring strikes it; the ring turns black and the status line counts struck rings.
  - Bombs are loaded onto the racks from the magazine before or during a sortie.
  - A release can be a single bomb or a stick.

### 7.6 Airship vs. airship [Open, later milestone]
Larger guns and enemy airships with their own crews and gas cells. To be designed after the anti-aircraft milestone.

---

## 8. Damage and repair [Proposed]

| System | Damage effect | Repair |
|---|---|---|
| Gas cells | Holes leak lift | Patch in place |
| Engines | Lose power; can catch fire | Repair kit at the engine; extinguisher for fire |
| Turrets | Jam or get disabled | Clear the jam / repair at the mount |
| Control surfaces | Rudder or elevator loses authority | Repair from internal catwalks |
| Crew | Wounded | Treated at the crew quarters / medical locker. **[Open]** Deferred: the user isn't sure wounds belong in the game. Crew just have health, die and respawn for now. |

Damage is located: a hit damages the part it struck.

---

## 9. Campaign and progression [Decided]

- A campaign, to keep scope limited.
- A mostly linear main story, plus optional sorties to choose from.
- **Upgrades between missions:** guns, engines, armor, gas capacity, bomb bay, and more.
- **[Proposed]** One currency or resource earned from missions and spent on upgrades and repairs. The upgrade tree is **[Open]**.

### 9.1 Mission progression [Decided] (the user, 2026-12-14)
- The story missions are played in order. The first is open from the start; **winning a mission unlocks the next**. Losing one costs nothing: it stays open to try again.
- Missions already won can be replayed. A **Reset campaign** button starts the campaign over.
- Progress is saved on the machine that hosts. In co-op **the host's save decides** what can be flown; joiners join the host's sortie as before, and after it everyone returns to their own campaign screen. A shared lobby between missions is for later.

### 9.2 The inter-mission screen [Decided] (the user, 2026-12-14)
- Between missions the crew is at the **mooring**: the zeppelin rides at a mooring tower on a sky island like those in the missions, nose to the mast. The camera slowly orbits the tower, and a couple of friendly patrol planes circle about.
- Over it, a menu: the missions with each one's state (won, open or locked), the chosen mission's briefing, the debrief of the last sortie (result, fighters downed, hits taken, crew lost, targets struck), and Fly solo / Host co-op.
- Upgrades, loadout, crew roster and currency come later (M6).

---

## 10. Art and audio

### 10.1 Art direction [Decided]
- Exposed structure and machinery everywhere, functional and visible. Lattice girders are the main motif.
- Materials: cool grey metal and aluminum against warm brass, copper, leather and wood.
- Sparse, hard lighting with deep shadows inside the hull.
- **Sky and weather [Decided]:** the sky outside ranges across the whole day and every weather: night, dawn, midday and brilliant sunsets; cloudless to fully overcast; clear to stormy. Lighting must work in all of them, and at night the ship's own lamps carry the interior.
- **Weather and time of day in play [Decided] (the user, 2026-12-16):** both change during a mission. Time advances steadily. The weather fluctuates within limits set per mission, so a mission can be themed (narrow limits: a night raid, a long storm) or left to vary naturally (wide limits). **[Proposed]** Weather comes in spells: it holds for 2-5 minutes, then eases over 1-2.5 minutes to a new mix, different every sortie. A sky hour takes 7-12 real minutes, depending on the mission.
- **Storms affect the wind [Decided] (the user, 2026-12-16).** **[Proposed]** As a storm builds, the level's wind blows harder and less steadily: a full storm adds 7 m/s, with squalls gusting a further ±4 m/s and swinging the direction ±15° over a minute or so.
- All gondolas feel cramped.
- Rain on the control car glass (a dedicated shader; the glass is separate meshes).
- Full brief: `zeppelin-blender-brief.md`. References: `refs/`.

### 10.2 Audio [Proposed]
- Engines are the heartbeat of the ship. Their sound tells you engine state from a distance.
- Creaking girders and wind through the hull.
- Muffled gunfire carried through the frame.
- Internal comms with a speaking-tube filter on the voices.

---

## 11. Open questions
- Number of human players per ship (4 proposed).
- ~~What follows a ship loss.~~ Decided: try the mission again, no penalty (9.1).
- ~~Detailed magazine and bomb bay layout (sketches to come).~~ Bomb bay decided (7.5). The magazine (ammo stores) is still to come.
- Upgrade tree contents.
- Enemy roster beyond fighters.
- Airship vs. airship design (heavy guns, enemy crews).
- Story, factions and setting names.
- ~~Weather and time of day in play: does a sortie pick them, do they change during it.~~ They change during it (10.1). Storms strengthen the wind (10.1). Still open: any other effect on flight, visibility or combat (storm turbulence, lightning strikes on the ship, night gunnery).
