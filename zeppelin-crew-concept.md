# Lift — Concept Notes

> **Superseded by `DESIGN.md`.** Kept for history; do not take decisions from this file.

Status: Early concept, from a brainstorm on 2026-12-07. Working title: **Lift**.

## Pitch
A first-person crew simulation set aboard a dieselpunk war zeppelin. It's a change from the studio's usual strategy and simulation games. It sits somewhere between UBOAT and Bomber Crew: you work the stations yourself, and you also manage the crew.

## Setting
- A fantastical, dieselpunk world, not actual WWI.
- Floating island nations at war. Zeppelins cross the open sky between islands, much as British and French warships crossed the Channel in the 1800s and 1900s.
- The focus is on striking aerial skyscape vistas.
- Below the islands is a fog floor you can't see through. If you sink into it, you have a limited time to climb back out.

## Combat
- **First milestone: zeppelin vs. aircraft.** A point-and-shoot, physics-based shooter. Projectiles are simulated, so players must lead moving targets and allow for bullet drop.
- **Later:** larger guns for zeppelin vs. zeppelin combat.
- Bombing runs.

## Player & Crew
- First person. You run between stations and can take over any station directly.
- Solo play: AI crew. In solo you are effectively the captain.
- Multiplayer: co-op players and AI crew can be mixed. There is no designated captain. Everyone can use every station, and the crew sorts out what needs doing, as in Barotrauma.
- Orders go out through the zeppelin's internal comm system.
- AI crew stay at the station you assign them and do that station's job until you move them.

## Stations
- Gun turrets: on the envelope (top post reached by ladder, nose, rear), a chin turret poking out of the keel forward of and above the control gondola, and one aft gun on each engine gondola. Dedicated gun gondolas are deprecated for now.
- Magazine and bomb bay (amidships): a room in the keel, inside the envelope, that opens to drop ordnance. Not a gondola.
- Gas bags: mainly patching, like boarding up holes in Sea of Thieves.
- Four engine gondolas, two on each side, reached by external catwalks.
- Control car (front gondola): the bridge / operations and steering at the very front, with the gas-release (venting) control. Navigation & comms is a separate room aft of the bridge in the same gondola.

## Buoyancy System
- Losing gas makes the ship sink.
- You have a finite amount of ballast to drop before you start sinking.
- Dropping bombs sheds weight, so someone has to release gas at the right moment to stay near neutral buoyancy. The bomb bay and the helm have to coordinate.

## Ship Layout
- A small, fixed interior of rooms connected by walkways. You can't climb the girders.
- Internal catwalks run the length of the ship, with external catwalks out to the engine and gun gondolas.
- Ladder up to the top observation/gun post.
- Magazine and bomb bay amidships in the keel; the control car at the nose, with the bridge forward and nav/comms aft in the same gondola.

## Structure
- A campaign, chosen to keep scope limited.
- A mostly linear main story, plus some optional sorties to choose from.
- The zeppelin gets upgraded between missions: guns, engines, armor, gas capacity, bomb bay, and so on.

## Tech
- Engine: Godot (4) is considered fine for first-person 3D and co-op networking at this scale.

## Open Questions
- Combat specifics against enemy airships (after the anti-aircraft milestone).
- Station and crew details beyond the above.
