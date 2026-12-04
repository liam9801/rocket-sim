class_name VABCamera
extends Node3D
## Orbit camera rig for the VAB.
##
## The rig pivot sits at the middle of the stack; the Camera3D rides on the
## rig's +Z axis and looks back at the pivot. All targets are eased, so touch
## input feels smooth even at 30 fps on an iPad.

@export var min_distance: float = 12.0
@export var max_distance: float = 170.0
@export var orbit_speed: float = 0.22
@export var pitch_speed: float = 0.16

var yaw_deg: float = 32.0
var pitch_deg: float = 14.0
var distance: float = 60.0
var focus_height: float = 20.0

var _target_yaw: float = 32.0
var _target_pitch: float = 14.0
var _target_distance: float = 60.0
var _target_height: float = 20.0

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	_apply()


func _process(delta: float) -> void:
	var t: float = clampf(delta * 10.0, 0.0, 1.0)
	yaw_deg = lerpf(yaw_deg, _target_yaw, t)
	pitch_deg = lerpf(pitch_deg, _target_pitch, t)
	distance = lerpf(distance, _target_distance, t)
	focus_height = lerpf(focus_height, _target_height, t)
	_apply()


## One-finger drag: yaw around the stack and pitch up/down.
func orbit(screen_delta: Vector2) -> void:
	_target_yaw -= screen_delta.x * orbit_speed
	_target_pitch = clampf(_target_pitch + screen_delta.y * pitch_speed, -8.0, 78.0)


## Pinch or wheel zoom. `factor` below 1 moves closer.
func zoom(factor: float) -> void:
	_target_distance = clampf(_target_distance * factor, min_distance, max_distance)


## Vertical pan of the focus point, in meters.
func pan(amount: float) -> void:
	_target_height = clampf(_target_height + amount, 0.5, 95.0)


## Frames a stack of `stack_height` meters with `radius` meters of girth.
func frame(stack_height: float, radius: float) -> void:
	var height: float = clampf(stack_height, 4.0, 120.0)
	_target_height = height * 0.5
	_target_distance = clampf(maxf(height * 1.05, radius * 9.0), min_distance, max_distance)


func _apply() -> void:
	position = Vector3(0.0, focus_height, 0.0)
	rotation = Vector3(-deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0)
	if camera != null:
		camera.position = Vector3(0.0, 0.0, distance)
