extends SceneTree
## Shared helpers for tests that play a room through the real input actions.
## Options after "--": test=<name> runs one test, so tests can run in parallel.
## shots=<folder> saves screenshots (needs a run without --headless).

var passed := 0
var failed := 0
var room: PuzzleLevel


func _initialize() -> void:
	# Losing focus releases held actions, so test windows never take it.
	root.unfocusable = true
	await process_frame
	if DisplayServer.get_name() != "headless":
		await create_timer(1.0).timeout
	var only := _get_option("test")
	for test in _get_tests():
		if only.is_empty() or only == test:
			await _load_room()
			await call(test)
			_release_all()
	if passed + failed == 0:
		check(false, "no test named " + only)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _get_room_path() -> String:
	return ""


func _get_tests() -> Array[String]:
	return []


func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
		print("ok    ", label)
	else:
		failed += 1
		printerr("FAIL  %s (kid %s, blob %s state %d)" % [label, room.kid.position, room.blob.position, room.blob.state] if is_instance_valid(room) else "FAIL  " + label)


func _load_room() -> void:
	change_scene_to_file(_get_room_path())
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


## Puts the kid and Blob somewhere else in the room.
func _start_at(kid_position: Vector3) -> void:
	room.kid.position = kid_position
	room.blob.position = kid_position + Vector3(1.0, -0.2, 1.0)
	await _wait(20)


## Aims, throws the selected candy, and waits for the ladder to settle.
## Also checks that it ended up where the ghost showed.
func _throw_ladder(point: Vector3) -> void:
	Input.action_press("aim")
	await _aim_at(point)
	var ghost := room.candy_aim.ladder_preview
	await _tap("throw_candy")
	Input.action_release("aim")
	check(await _until(_is_ladder_settled), "ladder settles")
	if _is_ladder_settled():
		var real := room.blob.get_ladder().placement
		check(ghost.outcome == real.outcome and ghost.get_tip().distance_to(real.get_tip()) < 0.3, "ladder lands where the ghost showed")
	_look_forward()


func _is_ladder_settled() -> bool:
	return room.blob.get_ladder() != null and room.blob.get_ladder().is_settled()
