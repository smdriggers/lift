"""Every material the ship's art uses, in one place (IMPLEMENTATION.md §5.2).

name: (base colour (linear), metallic, roughness, emission strength, double sided).
build_control_car.make_materials() turns these into Principled BSDF materials; each build script
uses the ones it names. Keep the look simple PBR: the final look is done in Godot.
"""

MATS = {
    # name: (base colour, metallic, roughness, emission strength, double sided)
    "M_CarSkin": ((0.70, 0.71, 0.72), 0.75, 0.35, 0.0, False),
    "M_CarPaint": ((0.78, 0.74, 0.65), 0.0, 0.8, 0.0, False),
    "M_Brass": ((0.78, 0.6, 0.3), 0.85, 0.4, 0.0, False),
    "M_Frame": ((0.16, 0.18, 0.16), 0.5, 0.45, 0.0, False),
    "M_Alu": ((0.62, 0.63, 0.65), 0.8, 0.45, 0.0, False),
    "M_Wood": ((0.45, 0.3, 0.18), 0.0, 0.55, 0.0, False),
    "M_WoodDark": ((0.26, 0.16, 0.09), 0.0, 0.6, 0.0, False),
    "M_Carpet": ((0.38, 0.16, 0.13), 0.0, 1.0, 0.0, False),
    "M_CarpetBorder": ((0.62, 0.48, 0.22), 0.0, 1.0, 0.0, False),
    "M_FloorPlate": ((0.42, 0.43, 0.45), 0.8, 0.5, 0.0, False),
    "M_Seam": ((0.16, 0.16, 0.17), 0.6, 0.6, 0.0, False),
    "M_Steel": ((0.55, 0.57, 0.6), 0.7, 0.45, 0.0, False),
    "M_Leather": ((0.55, 0.3, 0.17), 0.0, 0.55, 0.0, False),
    "M_Canvas": ((0.85, 0.82, 0.72), 0.0, 1.0, 0.0, True),
    "M_Curtain": ((0.9, 0.88, 0.8), 0.0, 1.0, 0.0, True),
    "M_Gunmetal": ((0.18, 0.19, 0.2), 0.8, 0.4, 0.0, False),
    "M_DialFace": ((0.92, 0.9, 0.82), 0.0, 0.5, 0.0, False),
    "M_Rope": ((0.6, 0.5, 0.35), 0.0, 1.0, 0.0, False),
    "M_Paper": ((0.88, 0.84, 0.7), 0.0, 0.9, 0.0, True),
    "M_Bulb": ((1.0, 0.86, 0.62), 0.0, 0.4, 4.0, False),
    "M_Glass": ((0.75, 0.85, 0.95), 0.0, 0.05, 0.0, True),
    # Detail pass (detail_kit, build_station_props, car_navcomms).
    "M_Ink": ((0.04, 0.035, 0.03), 0.0, 0.6, 0.0, False),
    "M_BlackEnamel": ((0.045, 0.045, 0.05), 0.1, 0.35, 0.0, False),
    "M_RedEnamel": ((0.5, 0.06, 0.04), 0.0, 0.4, 0.0, False),
    "M_Bakelite": ((0.11, 0.07, 0.05), 0.0, 0.3, 0.0, False),
    "M_LampRed": ((1.0, 0.25, 0.1), 0.0, 0.3, 2.5, False),
    "M_LampGreen": ((0.35, 1.0, 0.4), 0.0, 0.3, 1.5, False),
    # An unlit indicator lens; BridgeInstruments lights it with a material override.
    "M_LampLens": ((0.22, 0.17, 0.12), 0.0, 0.15, 0.0, False),
    "M_Grille": ((0.3, 0.27, 0.2), 0.6, 0.5, 0.0, True),
    "M_Crackle": ((0.07, 0.07, 0.065), 0.2, 0.7, 0.0, False),
    "M_Valve": ((1.0, 0.55, 0.2), 0.0, 0.2, 1.2, False),
    "M_Wicker": ((0.6, 0.45, 0.25), 0.0, 0.9, 0.0, True),
    "M_Wool": ((0.3, 0.27, 0.22), 0.0, 1.0, 0.0, False),
    "M_Copper": ((0.72, 0.4, 0.25), 0.9, 0.35, 0.0, False),
    "M_Olive": ((0.29, 0.31, 0.2), 0.15, 0.7, 0.0, False),
    "M_GunSteel": ((0.13, 0.14, 0.15), 0.85, 0.38, 0.0, False),
    "M_GreenPaint": ((0.24, 0.29, 0.22), 0.1, 0.6, 0.0, False),
    # build_keel.py
    "M_KeelBoard": ((0.66, 0.62, 0.54), 0.0, 0.85, 0.0, False),
    "M_Wire": ((0.35, 0.36, 0.38), 0.8, 0.4, 0.0, False),
    # Lacquered duralumin girders: dull, no mirror shine (the user, 2026-12-10).
    "M_KeelAlu": ((0.6, 0.61, 0.62), 0.3, 0.8, 0.0, False),
    # build_hull_internals.py
    "M_DeckWood": ((0.5, 0.38, 0.25), 0.0, 0.75, 0.0, False),
    "M_Envelope": ((0.72, 0.73, 0.74), 0.3, 0.55, 0.0, False),
    # The doped tapes over the outer cover's seams, a shade darker than the grey-box envelope.
    "M_Tape": ((0.34, 0.34, 0.335), 0.3, 0.6, 0.0, True),
    # build_gondola_rigging.py
    "M_StrutPaint": ((0.55, 0.56, 0.55), 0.0, 0.7, 0.0, False),
    # build_engine_gondola.py
    "M_EngineCast": ((0.5, 0.5, 0.48), 0.55, 0.55, 0.0, False),
    "M_EngineBlack": ((0.09, 0.09, 0.09), 0.5, 0.5, 0.0, False),
    "M_Exhaust": ((0.32, 0.29, 0.26), 0.7, 0.7, 0.0, False),
    "M_PropWood": ((0.33, 0.19, 0.09), 0.0, 0.35, 0.0, False),
    "M_Red": ((0.55, 0.08, 0.06), 0.1, 0.5, 0.0, False),
    # build_gas_cells.py
    # Linear colours (glTF): about the grey-box's tan, sRGB (0.74, 0.68, 0.56), give or take a little.
    "M_CellSkinA": ((0.48, 0.39, 0.25), 0.0, 0.95, 0.0, False),
    "M_CellSkinB": ((0.45, 0.36, 0.225), 0.0, 0.95, 0.0, False),
    "M_CellSkinC": ((0.5, 0.415, 0.27), 0.0, 0.95, 0.0, False),
    "M_CellPatch": ((0.33, 0.25, 0.15), 0.0, 0.95, 0.0, False),
    "M_Cord": ((0.6, 0.55, 0.42), 0.0, 1.0, 0.0, False),
    "M_Stencil": ((0.34, 0.12, 0.08), 0.0, 0.9, 0.0, False),
    # build_bomb_bay.py
    "M_BombOlive": ((0.3, 0.34, 0.2), 0.3, 0.6, 0.0, False),
    "M_BombBand": ((0.85, 0.68, 0.12), 0.1, 0.6, 0.0, False),
    "M_RackSteel": ((0.24, 0.25, 0.26), 0.75, 0.45, 0.0, False),
    "M_BayDoor": ((0.66, 0.67, 0.68), 0.75, 0.38, 0.0, False),
    "M_Pad": ((0.25, 0.18, 0.12), 0.0, 0.8, 0.0, False),
    # build_turret_gun.py
    "M_GunParkerized": ((0.22, 0.22, 0.21), 0.6, 0.62, 0.0, False),
    "M_GunWood": ((0.36, 0.2, 0.1), 0.0, 0.5, 0.0, False),
    # build_keel_props.py
    "M_BagCanvas": ((0.5, 0.45, 0.33), 0.0, 0.85, 0.0, False),
    "M_TankPaint": ((0.6, 0.61, 0.58), 0.6, 0.4, 0.0, False),
    # build_mooring_tower.py (the inter-mission screen's mast: outdoors, so it keeps the fog)
    "M_RedOxide": ((0.3, 0.085, 0.045), 0.35, 0.7, 0.0, False),
    "M_Concrete": ((0.42, 0.4, 0.36), 0.0, 0.95, 0.0, False),
    "M_Tarpaper": ((0.07, 0.07, 0.075), 0.0, 0.85, 0.0, False),
}
