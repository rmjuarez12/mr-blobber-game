extends "res://tests/room_test.gd"
## godot --headless --fixed-fps 60 --path . --script res://tests/test_room_01.gd


func _get_room_path() -> String:
	return "res://levels/room_01.tscn"


func _get_tests() -> Array[String]:
	return ["test_solution", "test_first_person", "test_hanging_ladder", "test_refunds", "test_gap_needs_parachute", "test_restart", "test_next_room", "test_blob_climbs_wall"]


func test_solution() -> void:
	await _shot("1_start")
	# Ladder: throw at the foot of the ledge, walk into it to climb, call Blob up.
	await _throw_ladder(Vector3(0.0, 0.0, -9.0))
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


func test_hanging_ladder() -> void:
	# The pit is too wide to bridge, so Blob swings down over the edge.
	await _start_at(Vector3(0.0, 4.6, -24.2))
	await _throw_ladder(Vector3(0.0, 4.0, -25.6))
	check(room.blob.get_ladder().placement.outcome == LadderPlacement.Outcome.HANG, "ladder hangs over the edge")
	await _shot("8_hang")
	Input.action_press("move_forward")
	check(await _until(func() -> bool: return room.kid.position.y < 2.0), "kid climbs down over the edge")
	Input.action_release("move_forward")
	await _wait(30)
	check(room.kid.position.y > 1.0, "kid holds on to the ladder")
	Input.action_press("move_back")
	check(await _until(func() -> bool: return room.kid.is_on_floor() and room.kid.position.y > 4.5), "kid climbs back up")


func test_next_room() -> void:
	await _tap("next_level")
	await _wait(5)
	check(current_scene.name == "Room01", "the next room stays locked until this one is solved")
	room.kid.position = (room.get_node("Goal") as Node3D).position
	check(await _until(func() -> bool: return room.is_solved), "touching the goal solves the room")
	await _tap("next_level")
	check(await _until(func() -> bool: return current_scene != null and current_scene.name == "Room02"), "Enter opens the next room")


func test_blob_climbs_wall() -> void:
	# Kid well back on the ledge, then right at its edge.
	for kid_z: float in [-13.0, -10.4]:
		room.kid.position = Vector3(0.0, 4.6, kid_z)
		room.blob.position = Vector3(1.0, 0.4, -6.0)
		check(await _until(func() -> bool: return room.blob.state == Blob.State.CLIMBING), "blob climbs when the kid is on the ledge")
		await _shot("9_blob_climbs")
		check(await _until(_is_blob_on_ledge, 300), "blob reaches the ledge")
	# With the kid on his level, he must leave walls alone.
	room.kid.position = Vector3(4.6, 0.6, -9.6)
	room.blob.position = Vector3(-4.0, 0.4, -9.0)
	check(not await _until(func() -> bool: return room.blob.state == Blob.State.CLIMBING, 180), "blob does not climb without a reason")


func _is_blob_on_ledge() -> bool:
	return room.blob.is_on_floor() and room.blob.position.y > 4.3
