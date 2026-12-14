class_name Island
extends Node3D

## A floating island in a level (IMPLEMENTATION.md §15, levels). The node sits at the middle of
## the island's flat top; its children are its look (rock, grass, buildings, a BombTarget).
## Bombs land on the top: a disc of `radius` at this node's height.

## Radius of the flat top that bombs land on (m). Keep it matching the grass cap's.
@export var radius: float = 150.0
## Its name on the chart (DESIGN.md §6.6). Islands with no name aren't charted.
@export var display_name: String = ""
