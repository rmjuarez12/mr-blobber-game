extends "res://tests/room_test.gd"
## godot --headless --fixed-fps 60 --path . --script res://tests/test_room_02.gd


func _get_room_path() -> String:
	return "res://levels/room_02.tscn"


func _get_tests() -> Array[String]:
	return ["test_solution", "test_too_far_from_ledge", "test_falls_flat", "test_crate_needs_bridge", "test_blob_follows_after_ramp", "test_preview_never_vanishes"]


func test_solution() -> void:
	# Bridge the gap and push the crate across it onto the plate.
	Input.action_press("aim")
	await _aim_at(Vector3(-2.5, 0.0, -7.5))
	await _shot("r2_1_ghost")
	await _throw_ladder(Vector3(-2.5, 0.0, -7.5))
	check(room.blob.get_ladder().placement.outcome == LadderPlacement.Outcome.BRIDGE, "ladder bridges the gap")
	var crate: Crate = room.get_node("Crate")
	await _hold("move_left", func() -> bool: return room.kid.position.x < -2.2)
	Input.action_press("move_forward")
	await _until(func() -> bool: return crate.position.z < -9.7)
	await _shot("r2_2_bridge")
	await _until(func() -> bool: return crate.position.z < -13.6)
	Input.action_release("move_forward")
	await _wait(12)
	check(crate.position.y > 0.4 and crate.position.z < -13.5, "crate crosses the bridge")
	check((room.get_node("PressurePlate") as PressurePlate).is_pressed(), "crate holds the plate down")
	await _tap("call_blob")
	check(await _until(func() -> bool: return room.blob.is_on_floor() and room.blob.position.z < -11.5), "blob comes back on the kid's side")

	# Walk around the crate and through the gate.
	await _hold("move_right", func() -> bool: return room.kid.position.x > -0.4)
	await _hold("move_forward", func() -> bool: return room.kid.position.z < -18.5)
	check(room.kid.position.z < -18.0, "gate is open")
	await _wait(60)

	# Spikes keep the ladder away from the wall, so it has to lean.
	await _throw_ladder(Vector3(0.0, 0.0, -22.0))
	check(room.blob.get_ladder().placement.outcome == LadderPlacement.Outcome.LEAN, "ladder leans on the ledge")
	Input.action_press("move_forward")
	await _until(func() -> bool: return room.kid.position.y > 2.5)
	await _shot("r2_3_lean")
	check(await _until(func() -> bool: return room.is_solved), "kid climbs to the goal")
	await _shot("r2_4_solved")


func test_too_far_from_ledge() -> void:
	await _start_at(Vector3(0.0, 0.6, -18.4))
	await _throw_ladder(Vector3(0.0, 0.0, -20.6))
	Input.action_press("move_forward")
	await _until(func() -> bool: return room.kid.position.y > 4.5, 300)
	check(room.kid.position.y < 4.5, "a ladder placed too far away does not reach the ledge")


func test_falls_flat() -> void:
	await _tap("throw_candy")
	check(room.pouch.counts[Candy.Kind.LADDER] == 1, "throwing uses a candy")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.LADDER), "blob stands up")
	check(await _until(func() -> bool: return room.blob.state == Blob.State.FOLLOW), "blob falls flat and turns back")
	check(room.pouch.counts[Candy.Kind.LADDER] == 2, "the candy is returned")


func test_crate_needs_bridge() -> void:
	var crate: Crate = room.get_node("Crate")
	await _hold("move_left", func() -> bool: return room.kid.position.x < -2.2)
	Input.action_press("move_forward")
	check(await _until(func() -> bool: return crate.position.y < -1.0), "without a bridge the crate falls into the gap")


func test_blob_follows_after_ramp() -> void:
	# Walk up a shallow ladder and jump to the ledge from its end, across the spikes.
	await _start_at(Vector3(0.0, 0.6, -18.4))
	await _throw_ladder(Vector3(0.0, 0.0, -20.2))
	check(room.blob.get_ladder().placement.is_walkable(), "ladder is a ramp to walk on")
	Input.action_press("move_forward")
	await _until(func() -> bool: return room.kid.position.z < -23.5)
	Input.action_press("jump")
	check(await _until(func() -> bool: return room.kid.is_on_floor() and room.kid.position.y > 4.5), "kid jumps from the ramp to the ledge")
	_release_all()
	await _tap("call_blob")
	check(await _until(func() -> bool: return room.blob.is_on_floor() and room.blob.position.y > 4.3, 360), "blob climbs up to the kid")
	await _shot("r2_5_reunited")


func test_preview_never_vanishes() -> void:
	await _start_at(Vector3(0.0, 0.6, -18.4))
	Input.action_press("aim")
	await _aim_at(Vector3(0.0, 0.0, -19.6))
	var missing := 0
	var samples := 400
	for i in samples:
		var point := Vector3(0.0, 0.0, lerpf(-19.6, -22.2, float(i) / samples))
		room.view.pitch = asin(room.view.camera.global_position.direction_to(point).y)
		await _wait(1)
		if room.candy_aim.ladder_preview == null:
			missing += 1
	check(missing == 0, "ghost shows at every aim point (%d of %d missing)" % [missing, samples])
