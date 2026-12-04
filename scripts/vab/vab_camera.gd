class_name VABCamera
extends Node3D
## Camera rig for the assembly pad.
##
## The rig pivot sits at the middle of the stack; the Camera3D rides on the rig's
## +Z axis and looks back at the pivot. All targets are eased, so touch input
## feels smooth even at 30 fps on an iPad.
##
## Two projections are available:
## * 3D - a free orbit around the vehicle, one finger drag plus pinch / wheel,
## * 2D - a flat side elevation in orthographic projection, the way a
##   blueprint-style builder presents a stack. Dragging moves the view up and
##   down the vehicle and pinching zooms, but the vehicle stays square-on.

@export var min_distance: float = 14.0
@export var max_distance: float = 300.0
@export var orbit_speed: float = 0.22
@export var pitch_speed: float = 0.16
## Orthographic view height as a multiple of the camera distance.
@export var ortho_scale: float = 1.25

var yaw_deg: float = 32.0
var pitch_deg: float = 14.0
var distance: float = 60.0
var focus_height: float = 20.0
## True while the 2D elevation is active.
var is_2d: bool = false

var _target_yaw: float = 32.0
var _target_pitch: float = 14.0
var _target_distance: float = 60.0
var _target_height: float = 20.0
var _saved_yaw: float = 32.0
var _saved_pitch: float = 14.0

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


## Switches between the orbiting 3D view and the square-on 2D elevation.
func set_2d(value: bool) -> void:
	if is_2d == value:
		return
	is_2d = value
	if is_2d:
		_saved_yaw = _target_yaw
		_saved_pitch = _target_pitch
		_target_yaw = 0.0
		_target_pitch = 0.0
	else:
		_target_yaw = _saved_yaw
		_target_pitch = _saved_pitch


func toggle_2d() -> void:
	set_2d(not is_2d)


## One-finger drag: orbit in 3D, pan up and down the stack in 2D.
func orbit(screen_delta: Vector2) -> void:
	if is_2d:
		pan(-screen_delta.y * distance * 0.0022)
		return
	_target_yaw -= screen_delta.x * orbit_speed
	_target_pitch = clampf(_target_pitch + screen_delta.y * pitch_speed, -8.0, 78.0)


## Pinch or wheel zoom. `factor` below 1 moves closer.
func zoom(factor: float) -> void:
	_target_distance = clampf(_target_distance * factor, min_distance, max_distance)


## Vertical pan of the focus point, in meters.
func pan(amount: float) -> void:
	_target_height = clampf(_target_height + amount, 0.5, 220.0)


## Frames a stack of `stack_height` meters with `radius` meters of girth.
func frame(stack_height: float, radius: float) -> void:
	var height: float = clampf(stack_height, 4.0, 220.0)
	_target_height = height * 0.5
	_target_distance = clampf(maxf(height * 1.25, radius * 8.0), min_distance, max_distance)


func _apply() -> void:
	position = Vector3(0.0, focus_height, 0.0)
	if is_2d:
		rotation = Vector3.ZERO
		if camera != null:
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = maxf(distance * ortho_scale, 1.0)
	else:
		rotation = Vector3(-deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0)
		if camera != null:
			camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	if camera != null:
		camera.position = Vector3(0.0, 0.0, distance)
