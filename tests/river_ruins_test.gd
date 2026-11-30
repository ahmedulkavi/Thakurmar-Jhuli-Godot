extends SceneTree
## --headless --path . --fixed-fps 60 --script res://tests/river_ruins_test.gd

const RUINS = preload("res://scripts/river_ruins.gd")
const SHORE := Vector3(9070, ForestLevel.GROUND_Y, 170)

var game: Control
var player: ForestPrince
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.restart_journey()
	var forest: ForestLevel = game.forest
	var ruins := forest.ruins
	var shakchunni: CharacterBody2D = forest.boss_arena.boss
	var boss: CharacterBody2D = forest.underwater.boss
	player = forest.player
	player.god_mode = true
	shakchunni.set_physics_process(false)
	boss.set_physics_process(false)
	for enemy in ruins.enemies + forest.castle.enemies:
		enemy.set_physics_process(false)
	_check(ruins.enemies.size() == 3 and ruins.enemies.all(func(enemy: CharacterBody2D) -> bool: return enemy is RUINS.BAT), "The ruins contain three bats")

	await _place(Vector2(10200, 420))
	await _frames(60)
	_check(player.health == 0 and player.drowned and not player.in_water and game.mode == &"defeated", "Falling through a gap in the ruins before getting the ring is fatal")
	game.restart_journey()
	await _place(RUINS.CASTLE_DOOR)
	_interact()
	_check(not ruins.shortcut_open, "The shortcut cannot be opened before Boss 2")
	await _place(Vector2(SHORE.x, SHORE.y))
	await _hop(SHORE, RUINS.DECKS[0])
	_check(not _on_deck(RUINS.DECKS[0]), "Shakchunni's barrier blocks the first ruins landing")
	shakchunni.begin()
	shakchunni.take_damage(shakchunni.health, player.position)
	await _frames(105)
	_close_reveal()
	await _place(Vector2(SHORE.x, SHORE.y))
	await _hop(SHORE, RUINS.DECKS[0])
	_check(_on_deck(RUINS.DECKS[0]) and boss.health > 0, "The forest jumps directly into the ruins after Shakchunni")

	for i in range(1, RUINS.SHRINE_APPROACH + 1):
		await _cross(i, ruins)
		if not _check(_on_deck(RUINS.DECKS[i]), "The entrance route reaches deck %d at %s" % [i, player.position]):
			break
	_check(not player.in_water and player.position.y < ForestPrince.WATERLINE_Y, "The platforming route stays above the river")
	await _walk_to(RUINS.SHRINE.x)
	_check(not ruins.ring_display.visible, "The ring stays hidden above the shrine")
	await _climb(&"move_down", RUINS.SHRINE_DECK)
	_check(_on_deck(RUINS.SHRINE_DECK) and ruins.ring_display.visible, "The ladder descends into the hidden ring alcove")
	_interact()
	_check(ruins.has_naga_ring and not ruins.ring_display.visible and game.mode == &"item_reveal", "Taking the Naga Ring opens its reveal and removes the pickup")
	_check(game.reveal_copy.text == "Allows user to swim underwater" and game.reveal_art.texture == RUINS.RING, "The reveal shows the serpent art and requested description")
	_close_reveal()
	game.pause_journey()
	game.menu_items["naga_ring"].grab_focus()
	_check(game.menu_items["naga_ring"].visible and game.menu_item_description.text == RUINS.RING_DESCRIPTION, "The Naga Ring and its description appear in inventory")
	game.resume_journey()
	await _climb(&"move_up", RUINS.DECKS[RUINS.SHRINE_APPROACH])
	for i in range(RUINS.SHRINE_APPROACH + 1, RUINS.DECKS.size()):
		await _cross(i, ruins)
		if not _check(_on_deck(RUINS.DECKS[i]), "The eastward route reaches deck %d at %s" % [i, player.position]):
			break
	await _walk_to(RUINS.EAST_DOOR.x)
	_interact()
	_check(player.position.distance_to(RUINS.EAST_DOOR) < 25 and ruins.east_gate.visible, "The locked gate blocks access from the ruins")
	boss.begin()
	boss.take_damage(boss.health, player.position)
	_interact()
	_check(player.position.distance_to(RUINS.EAST_DOOR) < 25 and not ruins.shortcut_open, "Defeating Boss 2 leaves the ruins side locked")

	await _place(Vector2(10200, 420))
	await _frames(60)
	_check(player.health > 0 and not player.in_water and player.is_on_floor() and absf(player.position.y - ForestPrince.SHALLOWS_Y) < 2.0, "The same gap lands on the shallow bed after taking the ring")
	Input.action_press(&"move_down")
	await _frames(30)
	_check(not player.in_water and player.is_on_floor(), "Dive input in the ruins cannot reach the kingdom")
	Input.action_press(&"jump")
	await _frames(20)
	_check(player.position.y < ForestPrince.WATERLINE_Y - 45.0 and not player.in_water, "The prince can jump from the shallows")
	Input.action_release(&"move_down")
	Input.action_release(&"jump")
	await _place(Vector2(ForestPrince.SHALLOWS_END_X - 140.0, ForestPrince.SHALLOWS_Y))
	Input.action_press(&"move_right")
	await _frames(100)
	Input.action_release(&"move_right")
	_check(player.position.x < ForestPrince.SHALLOWS_END_X and not player.in_water and player.is_on_floor(), "The sealed east end keeps the shallows separate from the palace")
	await _place(Vector2(9580.0, ForestPrince.SHALLOWS_Y))
	Input.action_press(&"move_left")
	await _frames(65)
	Input.action_release(&"move_left")
	_check(player.is_on_floor() and not player.in_water and player.position.x < ForestPrince.SHALLOWS_START_X, "The western shallows lead back up onto the bank")
	Input.action_press(&"move_right")
	for frame in range(80):
		await _frames(1)
		if player.in_water:
			break
	Input.action_release(&"move_right")
	_check(player.in_water and player.position.x < ForestPrince.SHALLOWS_START_X, "Returning west to the riverbank opens the deep-water route")

	await _place(RUINS.CASTLE_DOOR)
	_check(player.is_on_floor() and RUINS.CASTLE_DOOR.x < forest.castle.to_global(forest.castle.BELL).x, "The castle door is on the summit floor left of the bell")
	_interact()
	_check(ruins.shortcut_open and not ruins.castle_gate.visible and not ruins.east_gate.visible and player.position.distance_to(RUINS.CASTLE_DOOR) < 5, "The castle interaction opens both sides of the shortcut")
	_interact()
	await _frames(4)
	_check(player.position.distance_to(RUINS.EAST_DOOR + Vector2.LEFT * 100) < 5 and player.is_on_floor(), "The summit shortcut leads to the right of the ruins")
	await _walk_to(RUINS.EAST_DOOR.x)
	_interact()
	await _frames(4)
	_check(player.position.distance_to(RUINS.CASTLE_DOOR + Vector2.RIGHT * 86) < 5 and player.is_on_floor(), "The opened shortcut returns to the castle summit")

	forest.recover_at_fountain()
	_check(ruins.has_naga_ring and not ruins.ring_display.visible and ruins.shortcut_open, "A checkpoint retry preserves the ring and shortcut")
	game.restart_journey()
	_check(not ruins.has_naga_ring and not ruins.shortcut_open and ruins.east_gate.visible, "A fresh journey resets the ring and shortcut")
	print("River ruins: %d failure(s)" % failures)
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)

func _close_reveal() -> void:
	if game.mode == &"item_reveal":
		game.reveal_tween.kill()
		game._finish_item_reveal()

func _on_deck(deck: Vector3) -> bool:
	return player.is_on_floor() and absf(player.position.y - deck.y) < 5 and absf(player.position.x - deck.x) < deck.z * 0.5

func _cross(next: int, ruins: Node2D) -> void:
	var from: Vector3 = RUINS.DECKS[next - 1]
	var to: Vector3 = RUINS.DECKS[next]
	var rope_index := RUINS.ROPE_APPROACHES.find(next - 1)
	if rope_index >= 0:
		await _swing(from, ruins.ropes[rope_index])
	elif next - 1 == RUINS.LADDER_APPROACH:
		await _walk_to(to.x)
		await _climb(&"move_up", to)
	else:
		await _hop(from, to)

func _climb(action: StringName, to: Vector3) -> void:
	Input.action_press(action)
	for frame in range(115):
		await _frames(1)
		if _on_deck(to) and not player.is_climbing:
			break
	Input.action_release(action)
	await _frames(5)

func _swing(from: Vector3, rope: CastleRope) -> void:
	await _walk_to(from.x + from.z * 0.5 - 48.0)
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	await _frames(1)
	Input.action_release(&"jump")
	for frame in range(60):
		await _frames(1)
		if player.swing_rope == rope and rope.angle >= 0.43:
			break
	_check(player.swing_rope == rope and rope.angle >= 0.43, "Jumping to the rope builds enough swing to release")
	Input.action_press(&"jump")
	await _frames(1)
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	for frame in range(75):
		await _frames(1)
		if player.is_on_floor():
			break

func _hop(from: Vector3, to: Vector3) -> void:
	var direction := signf(to.x - from.x)
	var move := &"move_left" if direction < 0 else &"move_right"
	await _walk_to(from.x + direction * (from.z * 0.5 - 35))
	var landing_x := to.x - direction * (to.z * 0.5 - 36)
	Input.action_press(move)
	Input.action_press(&"jump")
	for frame in range(60):
		if (landing_x - player.position.x) * direction <= 0:
			Input.action_release(move)
		if frame > 15 and _on_deck(to):
			break
		await _frames(1)
	Input.action_release(&"jump")
	Input.action_release(move)
	await _frames(8)

func _walk_to(x: float) -> void:
	var direction := signf(x - player.position.x)
	var move := &"move_left" if direction < 0 else &"move_right"
	if absf(x - player.position.x) <= 17:
		return
	Input.action_press(move)
	for frame in range(120):
		if (x - player.position.x) * direction < 17:
			break
		await _frames(1)
	Input.action_release(move)
	await _frames(8)

func _place(at: Vector2) -> void:
	player.position = at + Vector2.UP * 2
	player.velocity = Vector2.ZERO
	await _frames(6)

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
		failures += 1
	print(("PASS: " if condition else "FAIL: ") + description)
	return condition
