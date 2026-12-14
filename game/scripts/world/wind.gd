class_name Wind
extends Node

## The level's wind (DESIGN.md §6.6). It carries everything in the air: the ship, fighters,
## rounds and bombs, and the clouds. The host runs it (WindSim) from the sortie's start and every
## peer gets it through ShipController.net_wind. The bridge's wind indicator shows it.

## Where the wind blows from, degrees (0 north = world -Z, 90 east = +X).
@export_range(0.0, 360.0, 1.0) var from_deg: float = 290.0
## Mean wind speed, m/s (1 m/s is about 2.2 mph).
@export_range(0.0, 30.0, 0.1) var speed: float = 7.0
## How far the direction swings either side of from_deg over a sortie, degrees.
@export_range(0.0, 90.0, 1.0) var veer_deg: float = 20.0
## How far the speed gusts above and below the mean, m/s.
@export_range(0.0, 15.0, 0.1) var gust: float = 2.5
## Seconds for the slowest swing of direction and speed.
@export var period: float = 900.0


func sim() -> WindSim:
	return WindSim.new(from_deg, speed, veer_deg, gust, period)
