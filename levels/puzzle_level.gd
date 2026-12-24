class_name PuzzleLevel
extends Node3D
## Connects the kid, the blob and the candy supply, and handles winning and restarting.

const CANDY_SCENE := preload("res://objects/candy.tscn")
const FALL_LIMIT_Y := -10.0

## The room to go to after this one. Empty if this is the last.
@export_file("*.tscn") var next_level := ""

var is_solved := false

var _candy: Candy = null

@onready var kid: Kid = $Kid
@onready var blob: Blob = $Blob
@onready var view: CameraRig = $CameraRig
@onready var candy_aim: CandyAim = $CandyAim
@onready var pouch: CandyPouch = $CandyPouch
@onready var hud: Hud = $Hud


func _ready() -> void:
	blob.candy_eaten.connect(_on_candy_eaten)
	blob.candy_refused.connect(_on_candy_refused)
	pouch.changed.connect(_update_hud)
	view.view_changed.connect(_on_view_changed)
	candy_aim.ladder_length = blob.ladder_length
	_update_hud()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		restart()
		return
	if is_solved and not next_level.is_empty() and Input.is_action_just_pressed("next_level"):
		get_tree().change_scene_to_file.call_deferred(next_level)
		return
	if Input.is_action_just_pressed("candy_ladder"):
		pouch.select(Candy.Kind.LADDER)
	if Input.is_action_just_pressed("candy_hole"):
		pouch.select(Candy.Kind.HOLE)
	if Input.is_action_just_pressed("candy_parachute"):
		pouch.select(Candy.Kind.PARACHUTE)
	if Input.is_action_just_pressed("candy_next"):
		pouch.select_next()
	if Input.is_action_just_pressed("throw_candy"):
		_throw_candy(candy_aim.get_throw_velocity())
	if Input.is_action_just_pressed("drop_candy"):
		_throw_candy(Vector3.ZERO)
	if Input.is_action_just_pressed("call_blob"):
		_call_blob()

	if kid.global_position.y < FALL_LIMIT_Y:
		restart()
	if blob.global_position.y < FALL_LIMIT_Y:
		blob.return_to_safe_ground()


func restart() -> void:
	get_tree().reload_current_scene.call_deferred()


func _throw_candy(throw_velocity: Vector3) -> void:
	if _candy != null:
		hud.show_message("Blob is already after a candy.")
		return
	if blob.is_transformed():
		hud.show_message("Call Blob back first.")
		return
	if not pouch.take_selected():
		hud.show_message("No more of that candy.")
		return
	_candy = CANDY_SCENE.instantiate()
	_candy.kind = pouch.selected
	_candy.position = candy_aim.get_origin()
	_candy.velocity = throw_velocity
	var flat_velocity := Vector3(throw_velocity.x, 0.0, throw_velocity.z)
	# Dropped candy counts as thrown the way the camera faces.
	_candy.throw_direction = Vector3.FORWARD.rotated(Vector3.UP, view.yaw) if flat_velocity.is_zero_approx() else flat_velocity
	add_child(_candy)
	blob.seek(_candy)


func _call_blob() -> void:
	if _candy != null:
		blob.stop_seeking()
		_return_candy()
		return
	hud.show_message(blob.change_back())


func _return_candy() -> void:
	pouch.give_back(_candy.kind)
	_remove_candy()


func _remove_candy() -> void:
	_candy.queue_free()
	_candy = null


func _update_hud() -> void:
	hud.show_pouch(pouch)
	candy_aim.set_kind(pouch.selected)


func _on_view_changed(is_first_person: bool) -> void:
	kid.set_model_visible(not is_first_person)


func _on_candy_eaten(_eaten: Candy) -> void:
	_remove_candy()
	hud.show_message("")


func _on_candy_refused(_refused: Candy, reason: String) -> void:
	_return_candy()
	hud.show_message(reason)


func _on_hazard_body_entered(body: Node3D) -> void:
	if body == kid:
		restart()
	elif body == blob:
		blob.return_to_safe_ground.call_deferred()


func _on_goal_body_entered(body: Node3D) -> void:
	if body == kid:
		is_solved = true
		hud.show_message("Solved! Press R to play again." if next_level.is_empty() else "Solved! Press Enter for the next room.")
