extends SceneTree
## Plays room 01 from start to goal through the real input actions.
## godot --headless --fixed-fps 60 --path . --script res://tests/test_room_01.gd
## Options after "--": test=<name> runs one test, so tests can run in parallel.
## shots=<folder> saves screenshots (needs a run without --headless).

const ROOM := "res://levels/room_01.tscn"
const TESTS: Array[String] = ["test_solution", "test_refunds", "test_gap_needs_parachute", "test_restart"]

var passed := 0
var failed := 0
var room: PuzzleLevel


func _initialize() -> void:
	await process_frame
	var only := _get_option("test")
	for test in TESTS:
		if only.is_empty() or only == test:
			await _load_room()
			await call(test)
			_release_all()
	if passed + failed == 0:
		check(false, "no test named " + only)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_solution() -> void:
	await _shot("1_start")
	# Ladder: throw at the ledge, climb it, step off, call Blob up.
	await _hold("move_right", func() -> bool: return room.kid.position.x >= 130.0)
	await _tap("throw_candy")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.LADDER), "blob becomes a ladder")
	await _hold("move_right", func() -> bool: return room.kid.position.x >= room.blob.position.x - 4.0)
	Input.action_press("climb_up")
	check(await _until(func() -> bool: return room.kid.position.y < 402.0), "kid climbs the ladder")
	await _shot("2_ladder")
	Input.action_press("move_right")
	check(await _until(func() -> bool: return room.kid.position.x > 270.0 and room.kid.is_on_floor()), "kid steps onto the ledge")
	_release_all()
	await _tap("call_blob")
	check(await _until(func() -> bool: return room.blob.is_on_floor() and room.blob.position.y < 430.0), "blob joins the kid on the ledge")

	# Hole: throw past the crate, then push the crate in.
	await _hold("move_right", func() -> bool: return room.kid.position.x >= 380.0)
	await _tap("candy_hole")
	await _tap("throw_candy")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.HOLE), "blob becomes a hole")
	var crate: Crate = room.get_node("Crate")
	await _hold("move_right", func() -> bool: return crate.position.y > 420.0)
	check(await _until(func() -> bool: return crate.position.y > 575.0), "crate drops through the hole")
	await _wait(10)
	check((room.get_node("PressurePlate") as PressurePlate).is_pressed(), "crate holds the plate down")
	await _shot("3_hole")
	await _tap("call_blob")
	check(room.blob.state == Blob.State.FOLLOW and room.blob.position.y < 430.0, "blob closes the hole on the kid's side")

	# Parachute: drop it at the kid's feet, walk through the gate and glide.
	await _hold("move_right", func() -> bool: return room.kid.position.x >= 725.0)
	check(room.kid.position.x >= 720.0, "gate is open")
	await _wait(60)
	await _tap("candy_parachute")
	Input.action_press("climb_down")
	await _tap("throw_candy")
	Input.action_release("climb_down")
	check(await _until(func() -> bool: return room.kid.is_gliding), "blob becomes a parachute")
	Input.action_press("move_right")
	await _until(func() -> bool: return room.kid.position.x > 755.0)
	Input.action_press("jump")
	await _until(func() -> bool: return room.kid.position.x > 900.0)
	await _shot("4_parachute")
	check(await _until(func() -> bool: return room.is_solved), "kid glides to the goal")
	await _shot("5_solved")


func test_refunds() -> void:
	await _tap("candy_hole")
	await _tap("throw_candy")
	check(room.pouch.counts[Candy.Kind.HOLE] == 0, "throwing uses a candy")
	check(await _until(func() -> bool: return room.pouch.counts[Candy.Kind.HOLE] == 1), "hole on thick ground is refunded")
	await _tap("throw_candy")
	await _tap("call_blob")
	check(room.pouch.counts[Candy.Kind.HOLE] == 1, "calling Blob takes back an uneaten candy")


func test_gap_needs_parachute() -> void:
	# Track the room by id: it is freed when the level restarts.
	var first_room_id := room.get_instance_id()
	room.kid.position = Vector2(720.0, 406.0)
	await _wait(3)
	Input.action_press("move_right")
	await _until(func() -> bool: return room.kid.position.x > 765.0)
	Input.action_press("jump")
	var restarted := await _until(func() -> bool: return _is_gone_or_solved(first_room_id))
	check(restarted and not is_instance_id_valid(first_room_id), "a plain running jump lands in the spikes and restarts")


func test_restart() -> void:
	var first_room_id := room.get_instance_id()
	await _tap("restart")
	check(await _until(func() -> bool: return not is_instance_id_valid(first_room_id)), "restart reloads the room")


func _is_gone_or_solved(room_id: int) -> bool:
	return not is_instance_id_valid(room_id) or (instance_from_id(room_id) as PuzzleLevel).is_solved


func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
		print("ok    ", label)
	else:
		failed += 1
		printerr("FAIL  %s (kid %s, blob %s state %d)" % [label, room.kid.position, room.blob.position, room.blob.state] if is_instance_valid(room) else "FAIL  " + label)


func _load_room() -> void:
	change_scene_to_file(ROOM)
	await _wait(3)
	room = current_scene as PuzzleLevel
	await _wait(10)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _until(condition: Callable, max_frames := 600) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await physics_frame
	return false


func _hold(action: String, condition: Callable) -> void:
	Input.action_press(action)
	await _until(condition)
	Input.action_release(action)
	await _wait(12)


func _tap(action: String) -> void:
	await physics_frame
	Input.action_press(action)
	await _wait(2)
	Input.action_release(action)
	await _wait(2)


func _release_all() -> void:
	for action in InputMap.get_actions():
		Input.action_release(action)


func _get_option(option: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(option + "="):
			return argument.trim_prefix(option + "=")
	return ""


func _shot(label: String) -> void:
	var folder := _get_option("shots")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
