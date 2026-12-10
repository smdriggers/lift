# Art polish list

These are the user's notes from the fine-tooth-comb pass over the models. **Collect only.** Don't start any item until the user says go. When an item is done, mark it done and move its decisions into `zeppelin-blender-brief.md` / `IMPLEMENTATION.md`.

## 1. Girders: simpler built-up construction
**Done (2026-12-10):** girder_kit.py: rolled lipped channels with round holes, knees, cleats and splices, in the keel, hull frame, gondolas and bridge.
- **Problem:** the hull girders look too complex. The lattice frame rings, longitudinals and their junctions near the hub read as a dense tangle of chords, zigzag diagonals and gussets (screenshot from inside the hull, looking up at a frame ring by a gas cell).
- **Reference:** `refs/girder-section-photo.png`, a real zeppelin girder section.
  - It shows how the members fit together, **not the shape to copy** (user, 2026-12-10). Don't turn every girder into a box.
- **Members:** each structural member (a ring segment, a longitudinal, a strut, a diagonal) is a rolled aluminium beam.
  - Thin sheet with curled (flanged) edges.
  - Weight-reduction holes, simple large ones in a line along it. Skip the photo's smaller holes.
- **Joints:** where members meet, riveted aluminium knees (gusset plates with rows of rivets) brace the joint.
- **Simpler than now:** fewer, plainer members meeting cleanly at joints, in place of the current dense chord-and-zigzag lattice.
- **Where:**
  - `keel_detail.lattice`, shared by `build_hull_internals.py` (frame rings, longitudinals, catwalk stringers), `build_keel.py`, `build_bomb_bay.py` and `platform_detail.py`
  - the gondolas' own `lattice_girder` / `lattice_rib` in `build_engine_gondola.py`
- **Uniform across the ship** (user, 2026-12-10): every lattice girder uses this one style: hull frame, keel, bomb bay, platforms and the gondolas. Replace the gondolas' own `lattice_girder` / `lattice_rib` with the shared builder, not a lookalike.
- Check the face counts: it should come out lighter than the current lattice.

## 2. Engine gondola: gauge board clips through the counter
**Done (2026-12-10):** board narrowed to 0.66 x 0.5 m clear of the frames; capillaries end in a gland plate on the counter.
- **Problem:** the engine-room gauge board (OIL / WATER / FUEL / REVS, beside the telegraph repeater) runs down into the tool-locker top under it. Its bottom edge and the copper pipes under it poke through the counter (screenshot, gondola interior).
- **Where:** `gondola_detail.build_interior`.
  - The board is centred at `FY + 1.22` and is 0.56 m tall, so its bottom edge is at `FY + 0.94`.
  - The copper capillaries run down to `FY + 0.86`, which is likely below the locker top.
  - Fix: raise the board, or stand it on the counter, and end the pipes at the counter or route them behind it.
- **While there:** the board's label reads "ENGINE ROOM  No. 2" in every gondola. The art is shared, so either drop the number or give each gondola its own plate.

## 3. Keel: wall fittings clip through the girders (telephones, extinguishers)
**Done (2026-12-10):** fittings on stand-off brackets clear of the leaning A-frame legs; the extinguisher stands in a floor cup.
- **Problem:** the keel's wall telephone (black box, brass "KEEL n" plate, handset on a cradle) has a lattice girder running diagonally straight through it (screenshot, keel walkway, port side).
- **Where:** `keel_detail.phone_point`, called from `build_keel.py` on the port side every sixth bay.
  - It mounts on the A-frame leg (`leg_point(..., 0.4, inset=0.2)`), and its box reaches 0.09 m back from there. That puts it where the side wall's lattice diagonal crosses the leg, and maybe the leg's own chords too.
  - Fix: stand it off the leg on a bracket or backing board clear of the diagonal, or put it in a bay half where the diagonal runs the other way.
- **Extinguishers too (confirmed, second screenshot):** a red "FIRE" extinguisher has a girder running diagonally through its cylinder. The keel's extinguishers are fixed to the legs the same way (`keel_detail.extinguisher`: `leg_point(..., 0.24, inset=0.2)`, the bottle 0.2 m below that, a bracket back to the leg).
  - Fix them together with the phones.
  - The extinguishers on the nose and tail walkways (`build_hull_internals`, by the turrets) and in the gondolas (`gondola_detail`) are placed differently. Check those as well.
- **Ties in with item 1:** the new girders change where the members are, so place these fittings after that, against the new geometry. The "NO SMOKING" placards and first-aid boxes go on the legs the same way, in the same rotation, so check them too.

## 4. Keel: water ballast bags have no release (deferred)
- **Problem:** nothing shows how the bridge's ballast toggles empty a bag.
  - Each bag has a brass dump valve at the bottom, with a short lever and a ring for a pull cord, but nothing is attached to the ring.
  - The water has no way out of the ship.
- **How the real ships did it:** each bag's bottom valve was pulled open by a wire cable from a toggle on the control car's ballast board, and the water drained out through the hull bottom. That matches our bridge toggles (one per bag, and the bag shrinks as it drains).
- **To add** (`build_keel_props.build_bag` / `build_bag_sling`, placed by `KeelBays._build_ballast_bags`):
  1. A release wire from the valve lever, over a pulley or two, up to the control-cable run under the keel's ridge (`keel_detail.services`), which already leads forward to the car.
  2. A short canvas drain sleeve from the valve down to a grommeted, reinforced outlet in the outer cover below the bag.
- **Decided (user, 2026-12-10): deferred.** No hand release. A drain hole hidden somewhere below the bag is fine for now, so the release wire and drain sleeve aren't needed yet. Leave this item until the user brings it back.

## 5. Keel: fuel tank pipes and hangers connect to nothing
**Done (2026-12-10):** tanks in cradles on bearers from the keel, a post to the hull, strapped; port tanks feed the main direct, starboard ones under the floor.
- **Problem:** the tank's fittings end in mid-air (screenshot, fuel tank outside the keel wall):
  - the hanger rods
  - the copper vent pipe
  - the copper feed line from the bottom cock
- **Where:** `build_keel_props.build_fuel_tank`, a single prop placed by `KeelBays._build_fuel_tanks` at x = ±2.1 just outside each keel wall, at six stations along the ship. It's built once at fixed offsets and doesn't know its surroundings:
  - **Hanger rods:** they run to fixed points (x ±0.55, 0.95 m above the tank's centre), not to a girder.
  - **Vent pipe:** stops 0.45 m above the tank. It should run up to a vent, or to a vent line out through the cover.
  - **Feed line:** turns inboard and stops after 0.5 m. It should go through the keel wall into the fuel main. The main runs on the port side only (`keel_detail.services`, `FUEL_Y`), so the starboard tanks need a crossover, or a main of their own.
- **Fix:** attach the end points per tank, from the layout:
  - the hangers to the actual frame or longitudinal above
  - the feed line into the main
  - the vent up to the gas-cell bay or a hull vent

  That probably means building the tank's connections in `build_keel.py` / `keel_detail` (where the girder and main positions are known), not in the standalone prop.
- **Ties in with item 1:** the hangers' girder points move with the new girders.

## 6. Passages down to the chin turret and the control car are blocked
**Done (2026-12-10):** the cover is cut over the car, chin turret and dorsal hatches (_envelope_openings); the turret hangers moved clear of the shaft.
- **Problem:** looking down the hatch from the keel, the shaft to the chin turret is closed off by the envelope, and one of the turret's supports stands in the middle of it (screenshot, keel hatch looking down).
- **Envelope:** `ShipGreybox._build_envelope` only leaves the skin out for the bomb bay and the four gondola doorways. It makes no opening where the turret shaft goes through the hull bottom (hatch x 0.75 ± 0.4, z `turret_z` + 0.5 to + 1.5).
  - Fix: add the shaft's footprint as another cut-out, and list it in `layout["envelope"]` so the seam tapes (`build_hull_internals.build_envelope_seams`) avoid it.
  - **Control car too (confirmed, user screenshot):** the hatch shaft from the keel down to the control car is closed off by the envelope the same way (hatch x 0.75 ± 0.4, `hatch_z0` to `hatch_z1`). Cut both shafts out in the same change, and the dorsal gun hatch (item 15).
- **Support in the passage:** the tub hangs on four struts from its rim at 45°, 135°, 225° and 315° up to the hull at 1 m radius.
  - The aft-starboard one (45°) tops out at x 0.71, z `turret_z` + 0.91: inside the shaft. Its clevis and the brace wires to it cross the opening too.
  - This happens in the art (`car_turret.py`, the "Hangers from the rim" loop) and in the grey-box (`ShipGreybox._build_turret_pit`, the visual strut).
  - Fix: swing that hanger's top point (or the whole set) clear of the shaft, and route its brace wires round it. Then check you can climb the ladder without passing through anything, using the `turret_ladder` view and a look up from the tub.

## 7. Nose ladder: a girder runs through it
**Done (2026-12-10):** nose and tail ladders moved to END_LADDER_INSET 0.5 m, bracketed to the keel's end A-frame leg.
- **Problem:** the forward ladder, from the keel's forward end up to the nose platform, is cut through by a big diagonal girder crossing between its rails and through the rungs (screenshot halfway up, and the `nose_ladder` view from its foot).
- **User's fix:** move the ladder just aft of that girder, and use the girder as its support (brackets from the rails back to the girder).
- **Where:** gameplay sets the ladder's place, not just art. `ShipGreybox` puts it at `keel_extent().x + 0.4` on `SHAFT_SIDE`, and the same position drives:
  - its shaft entry in `_shafts`
  - the keel's wall cut there
  - the `nose_ladder` view
  - `end_port()` / the nose walkway's start
  - the nav graph

  The art reads it from the layout dump (`layout["ladders"]`).
- **So:**
  - Find the girder: probably the keel's end frame or the first main ring.
  - Move the ladder's z to just aft of it.
  - Check the top still lands on the nose platform.
  - Re-dump the layout and rebuild the art.
  - Run `--autotest-nav` (the nav graph routes through the ladder) and `--autotest-walk`.
- **Check the tail ladder too** (`keel_extent().y - 0.4`, the mirror of this one) for the same problem.
- **Ties in with item 1:** the new girder style changes this girder's shape, so set the brackets against the new geometry.

## 8. Nose and tail walkways: too many lamps
**Done (2026-12-10):** platform lamps every 8 m, alternating sides.
- **Problem:** the end walkways out to the domes are lined with caged lamps on both sides, about every 3.6 m. They read as a string of lights, not working lamps (screenshot, walkway looking out to the dome).
- **Where:** `build_hull_internals.py`, the nose/tail platform railings. In "Lamps on arms off every third stanchion", `pd.caged_lamp_arm` goes on every third post, on both long sides.
- **Fix:** far fewer, for example:
  - one lamp at the walkway's inboard end and one by the dome
  - or one every ~8–10 m, alternating sides

  Pick the spacing to match the keel and side catwalks, so lighting density is consistent through the ship.
- **Also check:** the walkways' lamp arms are art only. If any real `OmniLight3D`s are tied to them, thin those out the same way.

## 9. Nav/comms: radio cables clip through the window-head rail and the ceiling cove
**Done (2026-12-10):** the cable bundle steps in over the cornice and climbs clear of the ceiling's curve.
- **Problem (minor):** the radio set's three-cable bundle runs up the window pier to the junction box on the ceiling. On the way it passes through the wooden rail over the windows, and through the curved cove where the wall meets the ceiling (screenshot, nav/comms room, port side).
- **Where:** `car_navcomms.py`, "Cables: a bundle from the back of the set, up the window pier".
  - The run goes straight up at a fixed `wx = -wall_x(F + 1.5, 0.03)`.
  - The wall's profile isn't straight that high: the window-head rail stands proud of it, and the cove curves in towards the ceiling.
- **Fix:**
  - Step the bundle out over the rail, or pass it through a notch or grommet in the rail.
  - Then follow the cove's curve (`wall_x` at each height) up to the junction box instead of a straight line.
  - Add a cleat or two where it bends.

## 10. Bridge: the perforated girders need attention
**Done (2026-12-10):** rebuilt in the one girder family (item 1).
- **Problem:** the girders round the bridge (screenshot, bridge, port side under the console) don't meet as built structure:
  - **Members run through each other.** The diagonal under the console runs through the middle post and into the next one. The upper diagonal crosses through the console ring girder.
  - **No joints.** Members just overlap where they meet, with no knees or gusset plates and no rivets.
  - **Holes in the wrong places.** The lightening holes run right to the cut ends (half holes) and carry on behind the members crossing them.
- **Where:** `build_control_car.build_bridge_girders`, using `Part.girder` (a perforated I-girder).
  - The console ring and head ring.
  - The posts from the floor to the console ring at each frame station.
  - The diagonals:
    - side bays, console ring to head ring
    - the V in the nose
    - "under the console on the port side", from the floor at `ZF + 2.6` up to the ring at `ZF + 3.6`: its foot lands on the post at `ZF + 2.6`
  - The overhead beams.
- **Fix:**
  - Lay the members out so they meet at nodes and don't pass through each other: diagonals end at a post or ring node, not mid-member.
  - Put riveted aluminium knees at every joint, as in item 1.
  - Keep the holes a solid margin clear of the ends and of any joint.
- **Decided (user, 2026-12-10):** the bridge switches to the item 1 built-up girder, so the whole ship has one girder style. Lay it out so every member ends at a joint, with knees at each. Update the brief, which still describes the bridge's perforated I-girders.

## 11. Bridge: helm and elevator wheels, and the compass binnacle
**Done (2026-12-10):** new wheel (Wheel_body: the old Wheel_wheel name imported as a vehicle wheel, so the art never showed); quadrant spheres dropped.
- **Wheels:** the user says the helm and elevator wheels both need attention. Both stations use the one `Wheel_wheel` prop (`build_station_props.build_wheel`): an aluminium rim, a perforated web disc with radial ribs, eight turned grips and a brass hub. In the screenshot (taking over the helm) it reads crude:
  - The web is so solid it looks like a holed plate, not a spoked wheel.
  - The rim is a fat smooth tube.
  - The grip in front of you looks like a plain oversized dark cylinder stuck on the rim.

  **User's answer (2026-12-10):** they haven't had the detail pass the rest of the ship has had. Bring them up to that level from the references (`refs/detail-*.webp`, `refs/bridge-*.jpg`): real wheel construction, turned and fitted parts, fastenings, wear.
- **Binnacle spheres:** the red and green balls either side of the compass read as two orbs floating in the air (`car_bridge.py`, "Quadrant spheres either side").
  - They're the binnacle's compensating spheres, sitting on the ends of thin flat brass arms off the column top, with nothing round them that says what they are.
  - Real binnacles carry them on solid brackets bolted to a binnacle housing, at the bowl's height.
- **Decided (user, 2026-12-10):** drop the spheres and their arms.

## 12. Bridge: the glass-roof frame bars don't join up
**Done (2026-12-10):** one grid: filled joints, a bar closing the glass at GLASS_END, the centreline flush, riveted plates at the crossings.
- **Problem:** looking up through the bridge's glass roof, the dark frame bars meet badly (screenshot):
  - The curved bar round the roof edge is broken into separate pieces with gaps.
  - The longitudinal centre bar lies across the transverse rib instead of joining it, and stops short.
  - The U-shaped frame where the glass roof ends doesn't meet the curved bars either side of it.
- **Where:** `build_control_car.build_frames`.
  - **Roof ribs:** the per-station `section()` polylines. Aft of `GLASS_END` the flat roof points are dropped, which leaves the U.
  - **Curved edge bar:** the stringer at `(W - UPPER_RADIUS, ROOF)`, a `polyline(..., joints=False)`, so it has open gaps at every kink.
  - **Centre bar:** `fr.strut((0, ROOF + o, ZF), (0, ROOF + o, GLASS_END))`, a separate box laid on top.
- **Fix:**
  - Build the roof frame as one connected grid: the ribs, the edge stringers and the centreline meeting at shared nodes, with mitred or filled joints (turn on `joints` for the stringers).
  - Close the U into the edge stringers at `GLASS_END`.
  - Set the centre bar flush with the ribs, not on top of them.
  - Same frame-bar style as the side mullions, with a small riveted plate at each crossing.

## 13. Bridge: the drawn sun blind clips through the girders
**Done (2026-12-10):** rolls tucked into the roof curve above the head ring; canvas drops between the glass and the girders.
- **Problem:** a pulled-down roller blind on the bridge's side glazing has a horizontal girder through it, and a vertical brass rod through it too. Its bottom batten sinks behind the panel below (screenshot, looking at the side glass over a station panel).
- **Where:** `car_bridge.build_blinds`.
  - Each blind is a flat canvas face hung straight down at `shell_x_at(F + 2.22) - 0.07`, from the roll at `F + 2.22` to its batten (two blinds are drawn: port bay 3 to `F + 1.6`, starboard bay 0 to `F + 1.75`).
  - That plane cuts through things between the glass and the room: the head-ring girder (`HEAD_Y`), the brackets from the rings out to the window frame, and the rods or pipes standing in those bays.
  - Straight down also ignores the glass curving in at the bottom.
- **Fix:**
  - Hang the blinds outboard of everything: in the gap between the glazing and the ring girders, following the glass's lean.
  - Or mount the roll inboard of the head ring and stop the blind above whatever is below.
  - Either way, check every bay a blind can be drawn in, and keep the batten clear of the station panels.

## 14. Dorsal gun ladder: its landing is on the wrong side
**Done (2026-12-10):** the ladder faces forward; the landing runs aft from under the rungs; nav steps off forward of the hole.
- **Problem:** the short ladder from the dorsal catwalk up to the dorsal gun and observation position has its bottom landing on the wrong side: the landing platform is behind the ladder, not where you step off the catwalk onto the rungs (screenshot from the dorsal catwalk, looking up the ladder).
- **Where (gameplay, not just art):**
  - `ShipGreybox._build_hull_turrets` puts the ladder at `dorsal_gun_z` on `SHAFT_SIDE` (x 0.75), facing `Vector3.BACK` (you climb from its aft side).
  - The dorsal catwalk code adds its landing as `(dorsal_gun_z - 0.2, dorsal_gun_z + 1.2, SHAFT_SIDE)`, beside the plank. It goes into `layout["dorsal_landings"]`, which `build_hull_internals.py` draws.
  - The ring ladders use the same pattern, but their landings start 0.45 m aft of the ladder; this one starts 0.2 m forward of it.
- **Fix:** work out which way the climber really comes at it.
  - From the catwalk, stepping out sideways onto the landing, then climbing: is the ladder's climbing face (and its `_shaft_ladder` facing) toward the landing?
  - Then turn the ladder, or move the landing, so you step off the catwalk onto the landing and face the rungs.
  - Re-dump the layout, rebuild `hull_internals`, and run `--autotest-dorsal` and `--autotest-nav`. The AI dorsal gunner climbs this ladder.

## 15. Dorsal gun ladder: no hatch at the top, only envelope
**Done (2026-12-10):** hatch trunk with a riveted lip, the cover clamped to it, a caged lamp and grab hoops.
- **Problem:** climbing the ladder up to the dorsal gun, the top of the ladder runs into the inside of the envelope. There's no visible hatch or opening to climb out through (screenshot near the top of the ladder, looking up).
- **Where:**
  - **No opening in the cover:** `ShipGreybox._build_envelope` makes no cut-out here, the same problem as item 6.
  - **No hatch from below:** the gun platform's art has a hatch (`platform_detail.hatch` in `build_hull_internals.py`, dorsal gun platform), but it's built for the view from above. From inside there's no trunk or coaming down to the ladder top.
- **Fix:**
  - Cut the cover open over the ladder's top (add it to item 6's list of shaft cut-outs, so all the passages through the cover are fixed in one change).
  - Build a short hatch trunk from the platform's hatch down through the cover to the ladder's head: a framed coaming with a riveted lip, the open lid visible above, and grab handles at the top of the rails.
  - Check it from the `dorsal_gun_ladder` view (looking up) and the `dorsal_gun` view (looking down).

