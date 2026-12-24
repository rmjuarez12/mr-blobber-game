class_name CameraRig
extends Node3D
## Third-person camera that orbits a target, moves over the shoulder to aim,
## and can switch to first person for comparison.

signal view_changed(is_first_person: bool)

@export var target: Node3D
@export var mouse_sensitivity := 0.003
@export var stick_sensitivity := 2.8
@export var follow_rate := 20.0
@export var zoom_rate := 12.0
@export var min_pitch_degrees := -75.0
@export var max_pitch_degrees := 45.0
@export_group("Framing")
@export var orbit_distance := 5.5
@export var orbit_height := 1.0
@export var orbit_fov := 70.0
@export var aim_distance := 2.8
@export var aim_shoulder_offset := 0.7
@export var aim_fov := 58.0
@export var eye_height := 0.45

var yaw := 0.0
var pitch := deg_to_rad(-22.0)
var is_first_person := false

@onready var _arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	global_position = _get_focus()
	_arm.spring_length = orbit_distance


func _unhandled_input(event: InputEvent) -> void:
	var is_captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and is_captured:
		var motion := (event as InputEventMouseMotion).screen_relative * mouse_sensitivity
		_turn(-motion.x, -motion.y)
	elif event is InputEventMouseButton and event.is_pressed() and not is_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("toggle_view"):
		is_first_person = not is_first_person
		view_changed.emit(is_first_person)


func _process(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_turn(-look.x * stick_sensitivity * delta, -look.y * stick_sensitivity * delta)

	var distance := orbit_distance
	var shoulder := 0.0
	var fov := orbit_fov
	if is_first_person:
		distance = 0.0
	elif is_aiming():
		distance = aim_distance
		shoulder = aim_shoulder_offset
	if is_aiming():
		fov = aim_fov

	var zoom_weight := 1.0 - exp(-zoom_rate * delta)
	_arm.spring_length = lerpf(_arm.spring_length, distance, zoom_weight)
	_arm.position.x = lerpf(_arm.position.x, shoulder, zoom_weight)
	camera.fov = lerpf(camera.fov, fov, zoom_weight)
	rotation.y = yaw
	_arm.rotation.x = pitch
	# First person must not trail behind the head.
	var follow_weight := 1.0 if is_first_person else 1.0 - exp(-follow_rate * delta)
	global_position = global_position.lerp(_get_focus(), follow_weight)


func is_aiming() -> bool:
	return Input.is_action_pressed("aim")


func _turn(yaw_change: float, pitch_change: float) -> void:
	yaw = wrapf(yaw + yaw_change, -PI, PI)
	pitch = clampf(pitch + pitch_change, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))


func _get_focus() -> Vector3:
	var height := eye_height if is_first_person else orbit_height
	return target.get_global_transform_interpolated().origin + Vector3.UP * height
