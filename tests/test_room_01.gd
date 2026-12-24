extends SceneTree
## Plays room 01 from start to goal through the real input actions.
## godot --headless --fixed-fps 60 --path . --script res://tests/test_room_01.gd
## Options after "--": test=<name> runs one test, so tests can run in parallel.
## shots=<folder> saves screenshots (needs a run without --headless).

const ROOM := "res://levels/room_01.tscn"
const TESTS: Array[String] = ["test_solution", "test_first_person", "test_free_ladder", "test_refunds", "test_gap_needs_parachute", "test_restart"]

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
	# Ladder: throw at the foot of the ledge, walk into it to climb, call Blob up.
	Input.action_press("aim")
	await _aim_at(Vector3(0.0, 0.0, -9.8))
	await _shot("2_aim")
	await _tap("throw_candy")
	Input.action_release("aim")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.LADDER), "blob becomes a ladder")
	_look_forward()
	Input.action_press("move_forward")
	check(await _until(func() -> bool: return room.kid.position.y > 3.0), "kid climbs the ladder")
	await _shot("3_ladder")
	check(await _until(func() -> bool: return room.kid.position.z < -11.5 and room.kid.is_on_floor()), "kid steps onto the ledge")
	_release_all()
	await _tap("call_blob")
	check(await _until(func() -> bool: return room.blob.is_on_floor() and room.blob.position.y > 4.0), "blob joins the kid on the ledge")

	# Hole: throw past the crate, then push the crate in.
	await _hold("move_forward", func() -> bool: return room.kid.position.z <= -14.0)
	await _tap("candy_hole")
	await _aim_at(Vector3(0.0, 4.0, -19.0))
	await _tap("throw_candy")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.HOLE), "blob becomes a hole")
	check(Vector2(room.blob.position.x, room.blob.position.z + 19.0).length() < 0.3, "candy lands where the camera points")
	_look_forward()
	var crate: Crate = room.get_node("Crate")
	await _hold("move_forward", func() -> bool: return crate.position.y < 4.2)
	check(await _until(func() -> bool: return crate.position.y < 1.0), "crate drops through the hole")
	await _wait(10)
	check((room.get_node("PressurePlate") as PressurePlate).is_pressed(), "crate holds the plate down")
	await _shot("4_hole")
	await _tap("call_blob")
	check(room.blob.state == Blob.State.FOLLOW and room.blob.position.y > 4.0, "blob closes the hole on the kid's side")

	# Parachute: drop it at the kid's feet beyond the gate and glide.
	await _hold("move_forward", func() -> bool: return room.kid.position.z <= -24.8)
	check(room.kid.position.z <= -24.7, "gate is open")
	await _wait(60)
	await _tap("candy_parachute")
	await _tap("drop_candy")
	check(await _until(func() -> bool: return room.kid.is_gliding), "blob becomes a parachute")
	Input.action_press("move_forward")
	await _until(func() -> bool: return room.kid.position.z < -30.0)
	await _shot("5_parachute")
	check(await _until(func() -> bool: return room.is_solved), "kid glides to the goal without needing to jump")
	await _shot("6_solved")


func test_first_person() -> void:
	var press := InputEventAction.new()
	press.action = "toggle_view"
	press.pressed = true
	room.view.set_process_unhandled_input(true)
	Input.parse_input_event(press)
	await _wait(5)
	room.view.set_process_unhandled_input(false)
	await _wait(55)
	check(room.view.is_first_person, "V switches to first person")
	check(room.view.camera.global_position.distance_to(room.kid.global_position) < 0.7, "camera sits at the kid's eyes")
	Input.action_press("aim")
	await _aim_at(Vector3(2.0, 0.0, -7.0))
	await _shot("7_first_person")
	await _tap("throw_candy")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.LADDER), "throwing works in first person")
	check(Vector2(room.blob.position.x - 2.0, room.blob.position.z + 7.0).length() < 0.3, "first-person throw lands where aimed")


func test_free_ladder() -> void:
	# A ladder with no wall beside it can be climbed to the top, and back down.
	await _aim_at(Vector3(0.0, 0.0, -5.0))
	await _tap("throw_candy")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.LADDER), "blob stands as a free ladder")
	_look_forward()
	Input.action_press("move_forward")
	check(await _until(func() -> bool: return room.kid.get_feet_y() > 4.4), "kid climbs a free ladder")
	Input.action_release("move_forward")
	await _wait(5)
	Input.action_press("move_back")
	check(await _until(func() -> bool: return room.kid.is_on_floor()), "kid comes back down")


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
	room.kid.position = Vector3(0.0, 4.6, -23.9)
	await _wait(3)
	Input.action_press("move_forward")
	await _until(func() -> bool: return room.kid.position.z < -26.0)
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Keep the real mouse from turning the camera when a window is open.
	room.view.set_process_unhandled_input(false)
	await _wait(10)


func _look_forward() -> void:
	room.view.yaw = 0.0
	room.view.pitch = deg_to_rad(-22.0)


## Turns the camera until the point is in the middle of the screen.
func _aim_at(point: Vector3) -> void:
	for i in 60:
		var direction := room.view.camera.global_position.direction_to(point)
		room.view.yaw = atan2(-direction.x, -direction.z)
		room.view.pitch = asin(direction.y)
		await physics_frame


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
