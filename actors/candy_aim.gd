class_name CandyAim
extends Node3D
## Works out the throw that lands where the camera points, and previews it while aiming.

const WORLD_MASK := 1
const STEP := 1.0 / 60.0
const MAX_STEPS := 150
const DOT_EVERY_STEPS := 4
const MIN_DOT_DISTANCE := 1.5
const HAND_OFFSET := Vector3(0.0, 0.4, 0.0)

@export var kid: Kid
@export var view: CameraRig
@export var max_range := 9.0
@export var throw_speed := 9.0

var ladder_length := 4.8
## Where the ladder would end up, or null if that is not being previewed.
var ladder_preview: LadderPlacement = null

var _dots := MultiMeshInstance3D.new()
var _marker := MeshInstance3D.new()
var _material := StandardMaterial3D.new()
var _ghost := LadderModel.new()
var _ghost_material := StandardMaterial3D.new()
var _ghost_length := 0.0
var _kind := Candy.Kind.LADDER


func _ready() -> void:
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dot := SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	_dots.multimesh = MultiMesh.new()
	_dots.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_dots.multimesh.mesh = dot
	_dots.multimesh.instance_count = ceili(float(MAX_STEPS) / DOT_EVERY_STEPS)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.32
	ring.outer_radius = 0.42
	_marker.mesh = ring
	for instance: GeometryInstance3D in [_dots, _marker]:
		instance.material_override = _material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(_ghost)
	hide()


func _physics_process(_delta: float) -> void:
	visible = view.is_aiming()
	if visible:
		_draw_preview()


func set_kind(kind: Candy.Kind) -> void:
	_kind = kind
	_material.albedo_color = Candy.COLORS[kind]


func get_origin() -> Vector3:
	return kid.global_position + HAND_OFFSET


func get_throw_velocity() -> Vector3:
	var offset := _find_target() - get_origin()
	var steps := roundf(clampf(offset.length() / throw_speed, 0.35, 1.0) / STEP)
	var time := steps * STEP
	# Matches how Candy adds gravity once per physics step before moving.
	return offset / time + Vector3.UP * Candy.GRAVITY * (time + STEP) * 0.5


func _find_target() -> Vector3:
	var origin := get_origin()
	var forward := -view.camera.global_basis.z
	# Start level with the kid, so nothing between the camera and the kid is hit.
	var start := view.camera.global_position
	start += forward * maxf((kid.global_position - start).dot(forward), 0.0)
	var hit := _cast_ray(start, start + forward * 40.0)
	var target: Vector3 = start + forward * 40.0 if hit.is_empty() else hit["position"]
	var horizontal := Vector3(target.x - origin.x, 0.0, target.z - origin.z)
	if horizontal.length() <= max_range:
		return target
	var limited := origin + horizontal.limit_length(max_range)
	var ground := _cast_ray(limited, limited + Vector3.DOWN * 30.0)
	return limited if ground.is_empty() else ground["position"]


func _draw_preview() -> void:
	var point := get_origin()
	var velocity := get_throw_velocity()
	var dot_count := 0
	var landing := {}
	for step in MAX_STEPS:
		velocity.y -= Candy.GRAVITY * STEP
		var next := point + velocity * STEP
		# Reach ahead by the candy's radius. Without it, a step that ends exactly
		# on the floor can miss it, and the next one starts underneath.
		landing = _cast_ray(point, next + velocity.normalized() * Candy.RADIUS)
		if not landing.is_empty():
			break
		point = next
		# Dots right next to a first-person camera would cover the view.
		var is_clear := point.distance_to(view.camera.global_position) > MIN_DOT_DISTANCE
		if step % DOT_EVERY_STEPS == 0 and is_clear:
			_dots.multimesh.set_instance_transform(dot_count, Transform3D(Basis.IDENTITY, point))
			dot_count += 1
	# Candy that hits a wall drops straight down.
	if not landing.is_empty() and (landing["normal"] as Vector3).y < 0.7:
		var beside_wall: Vector3 = landing["position"] + landing["normal"] * Candy.RADIUS
		landing = _cast_ray(beside_wall, beside_wall + Vector3.DOWN * 30.0)
	_dots.multimesh.visible_instance_count = dot_count
	_marker.visible = not landing.is_empty()
	if _marker.visible:
		_marker.global_position = landing["position"] + Vector3.UP * 0.04
	_update_ghost(landing)


func _update_ghost(landing: Dictionary) -> void:
	ladder_preview = null
	_ghost.visible = _kind == Candy.Kind.LADDER and not landing.is_empty()
	if not _ghost.visible:
		return
	ladder_preview = LadderPlacement.solve(
		get_world_3d().direct_space_state, landing["position"], get_throw_velocity(), ladder_length)
	if not is_equal_approx(_ghost_length, ladder_preview.length):
		_ghost_length = ladder_preview.length
		_ghost.build(_ghost_length, _ghost_material, false)
	_ghost.global_transform = ladder_preview.get_final_transform()
	var is_useless := ladder_preview.outcome == LadderPlacement.Outcome.FLAT
	_ghost_material.albedo_color = Color(1.0, 0.25, 0.25, 0.4) if is_useless else Color(0.5, 1.0, 0.65, 0.5)


func _cast_ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK))
