class_name Ladder
extends Area3D

## The grab volume of a ladder (a node in ship.tscn; the ladder you see is the Blender art). A
## player inside it climbs: W goes up (down when looking down), and near the top they step off
## the way the ladder faces (Player).

## The way a climber faces on this ladder (towards the rungs), ship space.
@export var facing: Vector3 = Vector3.FORWARD
## Ship-space height of the ladder's top, where a climber steps off.
@export var top: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		(body as Player).ladder_entered(self)


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		(body as Player).ladder_exited(self)
