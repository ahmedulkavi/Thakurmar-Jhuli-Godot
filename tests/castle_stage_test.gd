extends SceneTree

const CASTLE = preload("res://scripts/castle_stage.gd")
const GOLEM = preload("res://scripts/castle_golem.gd")

var game: Control
var forest: ForestLevel
var prince: ForestPrince
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.restart_journey()
	forest = game.forest
	prince = forest.player
	var castle := forest.castle
	var boss: CharacterBody2D = forest.underwater.boss
	var golem := castle.enemies[0]
	_check(castle.enemies.all(func(enemy: CharacterBody2D) -> bool: return enemy is GOLEM), "The tower is guarded by stone golems")
	prince.position = golem.global_position + Vector2(-75, 0)
	await _frames(8)
	_check(golem.state == &"windup" and prince.health == prince.MAX_HEALTH, "The golem telegraphs its slam")
	await _frames(40)
	_check(golem.state == &"recover" and prince.health == prince.MAX_HEALTH - GOLEM.SLAM_DAMAGE, "The golem lands a damaging slam")
	prince.god_mode = true
	prince.equip_sword()
	prince.position = golem.global_position + Vector2(-75, 0)
	prince.velocity = Vector2.ZERO
	prince.facing = 1.0
	await _frames(5)
	prince.attack()
	await _frames(16)
	_check(golem.health == 0 and forest.essence_drops.get_child_count() == 1, "A sword strike can defeat the golem and drop Essence")
	castle.reset_stage()
	_check(golem.health == GOLEM.MAX_HEALTH and golem.position == golem.home, "Golems reset at their original landings")
	for enemy in castle.enemies:
		enemy.set_physics_process(false)
	boss.set_physics_process(false)
	prince.position = Vector2(CASTLE.START_X - 105.0, CASTLE.FLOOR_Y)
	Input.action_press("move_right")
	await _frames(48)
	_check(not castle.gate.disabled and prince.position.x < CASTLE.START_X + 18.0, "The castle gate blocks access before Boss 2 falls")
	boss.begin()
	boss.take_damage(boss.health, prince.position)
	var hall_camera_y := forest.camera.position.y
	await _frames(55)
	Input.action_release("move_right")
	await _frames(10)
	_check(castle.gate.disabled and prince.position.x > CASTLE.START_X + 165.0 and prince.is_on_floor(), "Defeating Boss 2 opens a continuous floor into the castle")
	_check(not castle.gate_art.visible and forest.camera.position.y > hall_camera_y, "The portcullis lifts and the camera blends into the tower")
	prince.position = CASTLE.FOUNTAIN
	await _frames(5)
	_interact()
	_check(forest.checkpoint == CASTLE.FOUNTAIN and prince.is_resting and boss.health == 0, "Castle fountain sets a checkpoint and preserves Boss 2 victory")
	game.rest_buttons[2].pressed.emit()
	forest.recover_at_fountain()
	await _frames(5)
	_check(prince.is_on_floor() and castle.gate.disabled and boss.health == 0, "Retry restores the player inside the open castle")

	prince.position = castle.to_global(Vector2(425, 0))
	await _frames(6)
	var previous := Vector3(425, 0, 0)
	for i in range(CASTLE.LANDINGS.size()):
		var landing: Vector3 = CASTLE.LANDINGS[i]
		if i in [7, 11]:
			var lift: AnimatableBody2D = castle.lifts[0 if i == 7 else 1]
			await _jump_to(previous, Vector3(lift.position.x, -lift.bottom, lift.DECK_WIDTH))
			await _frames(170)
			_check(absf(prince.position.y - (castle.position.y + lift.top)) < 5.0 and prince.is_on_floor(), "Lift %d carries the prince to the upper dock" % (1 if i == 7 else 2))
			previous = Vector3(lift.position.x, -lift.top, lift.DECK_WIDTH)
		if i in [4, 9]:
			await _swing_to(previous, castle.ropes[0 if i == 4 else 1])
		else:
			await _jump_to(previous, landing)
		if not _check(absf(prince.position.y - (castle.position.y - landing.y)) < 5.0 and prince.is_on_floor(), "The route reaches landing %d (x=%.1f, y=%.1f)" % [i + 1, prince.position.x - CASTLE.START_X, prince.position.y - CASTLE.FLOOR_Y]):
			break
		previous = landing

	_check(forest.camera.position.y < -1100.0, "The camera tracks vertical travel to the summit")
	await _walk_to(CASTLE.BELL.x)
	_interact()
	_check(forest.completed and game.mode == &"complete", "Ringing the summit bell presents the victory screen")
	game.restart_journey()
	await _frames(4)
	_check(not forest.completed and not castle.gate.disabled and boss.health == boss.MAX_HEALTH, "Starting a new journey resets the boss and castle gate")
	for lift in castle.lifts:
		_check(lift.position.y == lift.bottom, "A new journey returns the lift to its lower dock")
	_check(prince.swing_rope == null and castle.ropes.all(func(rope: CastleRope) -> bool: return not rope.occupied and is_zero_approx(rope.angle)), "A new journey resets both rope swings")
	boss.begin()
	boss.take_damage(boss.health, prince.position)
	var first_lift: AnimatableBody2D = castle.lifts[0]
	prince.position = castle.to_global(Vector2(258, first_lift.top))
	await _frames(6)
	await _frames(170)
	_check(first_lift.position.y == first_lift.top, "An empty lift comes to the occupied upper dock automatically")
	await _jump_to(Vector3(338, -first_lift.top, 220), Vector3(140, -first_lift.top, first_lift.DECK_WIDTH))
	await _frames(170)
	_check(absf(prince.position.y - (castle.position.y + first_lift.bottom)) < 5.0 and prince.is_on_floor(), "The lift carries a rider back down")
	await _frames(30)
	_check(first_lift.position.y == first_lift.bottom, "The lift stays docked until the rider gets off")
	await _jump_to(Vector3(140, -first_lift.bottom, first_lift.DECK_WIDTH), Vector3(302, -first_lift.bottom, 200))
	await _jump_to(Vector3(302, -first_lift.bottom, 200), Vector3(140, -first_lift.bottom, first_lift.DECK_WIDTH))
	await _frames(170)
	_check(absf(prince.position.y - (castle.position.y + first_lift.top)) < 5.0 and prince.is_on_floor(), "The lift departs again when the prince reboards")
	await _check_grab_heights(castle.ropes[0])
	print("Castle stage: %d failure(s)" % failures.size())
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _check_grab_heights(rope: CastleRope) -> void:
	var hand_offset := CastleRope.GRIP_OFFSET * Vector2(rope.crossing_direction, 1.0)
	for fraction: float in [0.05, 0.5, 0.95]:
		prince.reset_rope_swing()
		rope.angle = 0.35
		rope.angular_speed = -0.4
		var distance := fraction * rope.length
		prince.global_position = rope.point_at(distance) + rope.tangent() * 18.0 - hand_offset
		prince.velocity = Vector2.ZERO
		await _frames(2)
		_check(prince.swing_rope == rope and absf(rope.grip_distance - distance) < 5.0, "An angled rope catches the rider at %d%% of its length" % roundi(fraction * 100))
		await _frames(20)
		_check(prince.swing_rope == rope and (prince.global_position + hand_offset).distance_to(rope.point_at(distance)) < 5.0, "The hand stays at the caught height through the swing")
	var lower_grip := rope.grip_distance
	Input.action_press("move_up")
	await _frames(50)
	Input.action_release("move_up")
	_check(prince.swing_rope == rope and rope.grip_distance < lower_grip - 75.0, "Up climbs the rope while swinging")
	Input.action_press("move_down")
	await _frames(180)
	Input.action_release("move_down")
	_check(prince.swing_rope == rope and is_equal_approx(rope.grip_distance, rope.length), "Down descends to the end of the rope")
	Input.action_press("move_up")
	await _frames(180)
	Input.action_release("move_up")
	_check(prince.swing_rope == rope and is_zero_approx(rope.grip_distance), "Climbing stops at the anchor")
	var probe := CastleRope.new()
	var crests: Array[float] = []
	for distance: float in [0.0, 160.0, 320.0]:
		probe.reset_rope()
		probe.catch_rider(Vector2.ZERO, distance)
		var crest := 0.0
		for frame in range(240):
			probe.advance(1.0, 0.30, 1.0 / 60.0)
			crest = maxf(crest, probe.angle)
		crests.append(crest)
	_check(crests[0] < crests[1] and crests[1] < crests[2], "Swing arcs grow from the anchor through the middle to the bottom")
	probe.free()

func _jump_to(from: Vector3, to: Vector3) -> void:
	var x := prince.position.x - CASTLE.START_X
	var direction := signf(to.x - x)
	if from.z > 0.0 and absf(to.x - from.x) >= 100:
		await _walk_to(from.x + direction * (from.z * 0.5 - 36.0))
	var move := &"move_right" if direction > 0.0 else &"move_left"
	Input.action_press(move)
	Input.action_press("jump")
	for frame in range(60):
		var local := forest.castle.to_local(prince.position)
		if absf(local.x - to.x) < 15.0 or (to.x - local.x) * direction < 0.0:
			Input.action_release(move)
		if frame > 15 and prince.is_on_floor() and absf(local.y + to.y) < 5.0:
			break
		await _frames(1)
	Input.action_release("jump")
	Input.action_release(move)
	await _frames(8)

func _swing_to(from: Vector3, rope: CastleRope) -> void:
	var direction := rope.crossing_direction
	var move := &"move_right" if direction > 0.0 else &"move_left"
	await _walk_to(from.x + direction * (from.z * 0.5 - 48.0))
	_check(prince.is_on_floor() and not rope.occupied, "Approaching the rope on foot leaves it free")
	Input.action_press(move)
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("jump")
	_check(prince.swing_rope == null, "The jump button is released before reaching the rope")
	for frame in range(30):
		await _frames(1)
		if prince.swing_rope == rope:
			break
	_check(prince.swing_rope == rope and rope.occupied, "A short jump from farther back catches the rope automatically")
	for frame in range(30):
		await _frames(1)
		if rope.angle * direction >= 0.43:
			break
	_check(prince.swing_rope == rope and rope.angle * direction >= 0.43, "Holding across the shaft builds swing momentum")
	if direction > 0.0:
		for frame in range(90):
			if rope.angular_speed * direction <= 0.0:
				break
			await _frames(1)
		_check(prince.swing_rope == rope and rope.angular_speed * direction < 0.0 and rope.angle * direction > 0.8, "Held input allows the swing to turn naturally at its crest")
	Input.action_press("jump")
	await _frames(1)
	_check(prince.swing_rope == null and not rope.occupied and prince.velocity.x * direction > prince.speed and prince.velocity.y < 0.0, "Jump releases the rope into a rising arc")
	Input.action_release("jump")
	Input.action_release(move)
	for frame in range(70):
		await _frames(1)
		if prince.is_on_floor():
			break

func _walk_to(x: float) -> void:
	var direction := signf(CASTLE.START_X + x - prince.position.x)
	var move := &"move_right" if direction > 0.0 else &"move_left"
	Input.action_press(move)
	for frame in range(120):
		if (CASTLE.START_X + x - prince.position.x) * direction < 15.0:
			break
		await _frames(1)
	Input.action_release(move)
	await _frames(8)

func _interact() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	Input.parse_input_event(event)
	event = InputEventAction.new()
	event.action = &"interact"
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame

func _check(condition: bool, description: String) -> bool:
	if not condition:
		failures.append(description)
	print(("PASS: " if condition else "FAIL: ") + description)
	return condition
