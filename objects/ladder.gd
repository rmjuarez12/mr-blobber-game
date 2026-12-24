class_name Ladder
extends Area3D
## Blob's ladder form. It stretches up, tips over, bounces and settles where its placement says.
## Once settled it is climbed if steep, or walked on if shallow.

signal settled

enum Phase { STRETCHING, TIPPING, SETTLED }

const KID_LAYER := 4
const WALKWAY_LAYER := 16
const STRETCH_TIME := 0.3
const START_ANGLE := deg_to_rad(2.0)
const START_SPEED := 0.5
const TIP_ACCELERATION := 11.0
const BOUNCE := 0.28
const REST_SPEED := 0.35

var placement: LadderPlacement

var _phase := Phase.STRETCHING
var _time := 0.0
var _tilt := 0.0
var _tilt_speed := 0.0
var _model := LadderModel.new()


func _ready() -> void:
	top_level = true
	collision_layer = 0
	collision_mask = KID_LAYER
	monitoring = false
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("f4f1ff")
	material.roughness = 0.25
	add_child(_model)
	_model.build(placement.length, material, true)
	_model.scale = Vector3(1.0, 0.1, 1.0)
	_apply_tilt()
	reset_physics_interpolation()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.STRETCHING:
			_stretch(delta)
		Phase.TIPPING:
			_tip(delta)


func is_settled() -> bool:
	return _phase == Phase.SETTLED


func is_climbable() -> bool:
	return is_settled() and not placement.is_walkable()


func get_top() -> Vector3:
	return placement.pivot if placement.angle > PI * 0.5 else placement.get_tip()


func get_bottom() -> Vector3:
	return placement.get_tip() if placement.angle > PI * 0.5 else placement.pivot


## Horizontal direction the kid pushes to climb up.
func get_climb_direction() -> Vector3:
	return placement.direction * (-1.0 if placement.angle > PI * 0.5 else 1.0)


func _stretch(delta: float) -> void:
	_time += delta
	var progress := minf(_time / STRETCH_TIME, 1.0)
	# Overshoots a little before reaching full height.
	var overshoot := progress - 1.0
	_model.scale.y = maxf(1.0 + 2.2 * overshoot ** 3 + 1.2 * overshoot ** 2, 0.1)
	if progress >= 1.0:
		_model.scale.y = 1.0
		_tilt = minf(START_ANGLE, placement.angle)
		_tilt_speed = START_SPEED
		_phase = Phase.TIPPING


func _tip(delta: float) -> void:
	_tilt_speed += TIP_ACCELERATION * maxf(sin(_tilt), 0.3) * delta
	_tilt += _tilt_speed * delta
	if _tilt >= placement.angle:
		_tilt = placement.angle
		if _tilt_speed < REST_SPEED:
			_settle()
		else:
			_squash(_tilt_speed)
			_tilt_speed *= -BOUNCE
	_apply_tilt()


func _apply_tilt() -> void:
	var origin := placement.start
	if placement.outcome == LadderPlacement.Outcome.HANG:
		# Slips forward to the edge as it falls past it.
		origin = origin.lerp(placement.pivot, smoothstep(deg_to_rad(45.0), deg_to_rad(90.0), _tilt))
	global_transform = LadderPlacement.get_transform_at(origin, placement.direction, _tilt)


func _squash(impact_speed: float) -> void:
	var amount := clampf(impact_speed * 0.04, 0.0, 0.15)
	_model.scale = Vector3(1.0 + amount, 1.0 - amount * 0.4, 1.0 - amount)
	create_tween().tween_property(_model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _settle() -> void:
	_phase = Phase.SETTLED
	if placement.is_walkable():
		_add_walkway()
	else:
		_add_climb_area()
	settled.emit()


func _add_walkway() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(LadderModel.WIDTH + LadderModel.THICKNESS, placement.length, 0.1)
	var shape := CollisionShape3D.new()
	shape.shape = box
	# The top face is level with the floor, so crates slide on without catching.
	var upper_side := signf(global_basis.z.y)
	shape.position = Vector3(0.0, placement.length * 0.5, -upper_side * (LadderPlacement.LIFT + 0.05))
	var body := StaticBody3D.new()
	body.collision_layer = WALKWAY_LAYER
	body.collision_mask = 0
	body.add_child(shape)
	add_child(body)


func _add_climb_area() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(LadderModel.WIDTH + 0.2, placement.length + 1.2, 1.3)
	var shape := CollisionShape3D.new()
	shape.shape = box
	# Cover the side the kid climbs on, which faces away from the wall.
	var kid_side := -signf(global_basis.z.dot(get_climb_direction()))
	shape.position = Vector3(0.0, placement.length * 0.5, kid_side * 0.45)
	add_child(shape)
	monitoring = true


func _on_body_entered(body: Node3D) -> void:
	if body is Kid:
		(body as Kid).ladder = self


func _on_body_exited(body: Node3D) -> void:
	if body is Kid and (body as Kid).ladder == self:
		(body as Kid).ladder = null
