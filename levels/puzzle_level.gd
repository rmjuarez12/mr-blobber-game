class_name PuzzleLevel
extends Node2D
## Connects the kid, the blob and the candy supply, and handles winning and restarting.

const CANDY_SCENE := preload("res://objects/candy.tscn")
const FALL_LIMIT_Y := 760.0

@export var throw_velocity := Vector2(220.0, -260.0)

var is_solved := false

var _candy: Candy = null

@onready var kid: Kid = $Kid
@onready var blob: Blob = $Blob
@onready var pouch: CandyPouch = $CandyPouch
@onready var hud: Hud = $Hud


func _ready() -> void:
	blob.candy_eaten.connect(_on_candy_eaten)
	blob.candy_refused.connect(_on_candy_refused)
	pouch.changed.connect(_update_hud)
	_update_hud()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		restart()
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
		_throw_candy()
	if Input.is_action_just_pressed("call_blob"):
		_call_blob()

	if kid.global_position.y > FALL_LIMIT_Y:
		restart()
	if blob.global_position.y > FALL_LIMIT_Y:
		blob.return_to_safe_ground()


func restart() -> void:
	get_tree().reload_current_scene.call_deferred()


func _throw_candy() -> void:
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
	_candy.position = kid.position + Vector2(0.0, -8.0)
	# Holding down drops the candy at the kid's feet.
	if not Input.is_action_pressed("climb_down"):
		_candy.velocity = Vector2(throw_velocity.x * kid.facing, throw_velocity.y)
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


func _on_candy_eaten(_eaten: Candy) -> void:
	_remove_candy()
	hud.show_message("")


func _on_candy_refused(_refused: Candy, reason: String) -> void:
	_return_candy()
	hud.show_message(reason)


func _on_hazard_body_entered(body: Node2D) -> void:
	if body == kid:
		restart()
	elif body == blob:
		blob.return_to_safe_ground.call_deferred()


func _on_goal_body_entered(body: Node2D) -> void:
	if body == kid:
		is_solved = true
		hud.show_message("Solved! Press R to play again.")
