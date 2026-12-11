"""The whole ship in one Blender file, to look at: blender/ship.blend.

Links the collection from each asset's saved .blend (each build_<asset>.py saves one when run
with --export) and places it as in the game: the ship-space assets at the origin, an engine
gondola at each gondola's centre (layout "gondolas"; the port ones mirrored). Linked, not
copied: rebuild an asset and reopen ship.blend to see it. Nothing is exported from here; the
Godot ship scene (game/scenes/ship/ship.tscn) places the glbs itself.

The moving and placed parts (bomb bay, guns, station and keel props) are left out: the game
positions them.

Run headless: blender --background --factory-startup --python blender/scripts/build_ship_assembly.py
"""

import json
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_control_car as kit  # noqa: E402

# asset .blend -> its collection (each script's COLLECTION)
SHIP_SPACE = {
    "envelope": "Envelope",
    "keel": "Keel",
    "hull_internals": "HullInternals",
    "gas_cells": "GasCells",
    "control_car": "ControlCar",
    "gondola_rigging": "GondolaRigging",
}
GONDOLA = ("engine_gondola", "EngineGondola")


def link_collection(asset, name):
    path = os.path.join(kit.repo_root(), "blender", asset + ".blend")
    if not os.path.exists(path):
        print("missing", path, "(run build_%s.py -- --export)" % asset)
        return None
    with bpy.data.libraries.load(path, link=True) as (src, dst):
        dst.collections = [name] if name in src.collections else []
    return dst.collections[0] if dst.collections else None


def instance(coll, name, location=(0.0, 0.0, 0.0), mirror=False):
    ob = bpy.data.objects.new(name, None)
    ob.instance_type = "COLLECTION"
    ob.instance_collection = coll
    ob.location = location
    if mirror:
        ob.scale = (-1.0, 1.0, 1.0)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def build():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    for asset, name in SHIP_SPACE.items():
        coll = link_collection(asset, name)
        if coll is not None:
            instance(coll, name)
    gcoll = link_collection(*GONDOLA)
    with open(os.path.join(kit.repo_root(), "blender", "data", "ship_layout.json"), encoding="utf-8") as f:
        gondolas = json.load(f)["gondolas"]
    if gcoll is not None:
        for i, g in enumerate(gondolas):
            # The port gondolas are the starboard model mirrored (the game uses a mirrored
            # export, engine_gondola_port.glb, so its lettering reads right).
            instance(gcoll, "EngineGondola_%d" % i, kit.g2b(g["centre"]), mirror=g["side"] < 0.0)
    path = os.path.join(kit.repo_root(), "blender", "ship.blend")
    bpy.ops.wm.save_as_mainfile(filepath=path, compress=True, check_existing=False, relative_remap=True)
    print("saved", path)


if __name__ == "__main__":
    build()
