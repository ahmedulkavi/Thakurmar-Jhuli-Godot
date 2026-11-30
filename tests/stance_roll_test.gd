extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game := load("res://scenes/main.tscn").instantiate() as Control
	root.add_child(game)
	var prince: ForestPrince = game.forest.player
	await _frames(5)
	var previous_window := 0.0
	for stance in [&"steel", &"royal", &"hunter"]:
		prince.has_sword = stance != &"steel"
		prince.set_stance(stance)
		prince.facing = 1.0
		prince.position.x = 260.0
		prince._set_stamina(100)
		Input.action_press("move_left")
		_button(JOY_BUTTON_B, true)
		await _frames(2)
		_check(prince.position.x < 260 and prince.facing == -1.0, "%s turns and rolls in the held direction" % stance)
		_check(prince.combat_visual.art.rotation == 0.0 and prince.combat_visual.art.visible, "%s uses painted roll frames" % stance)
		_check(prince.invulnerable_left > previous_window, "%s increases protection" % stance)
		previous_window = prince.invulnerable_left
		_check(not prince.take_damage(8, Vector2.ZERO), "%s evades hits during roll startup" % stance)
		Input.action_release("move_left")
		_button(JOY_BUTTON_B, false)
		await _frames(40)
		_check(prince.roll_left == 0 and prince.invulnerable_left == 0, "%s protection expires" % stance)
		var start_x := prince.position.x
		_check(prince.roll(), "%s can roll with neutral input" % stance)
		await _frames(3)
		_check(prince.position.x < start_x, "%s defaults to forward" % stance)
		await _frames(40)
	prince.has_amulet = true
	prince.health = 50
	prince._set_magic(50)
	_button(JOY_BUTTON_Y, true)
	await _frames(60)
	_check(prince.health == 80 and prince.roll_left == 0, "Holding Triangle heals in Hunter")
	_button(JOY_BUTTON_Y, false)
	game.pause_journey()
	_button(JOY_BUTTON_DPAD_DOWN, true)
	await _frames(1)
	_button(JOY_BUTTON_DPAD_DOWN, false)
	_button(JOY_BUTTON_DPAD_LEFT, true)
	await _frames(1)
	_check(game.menu_restart.has_focus(), "Controller can focus Restart")
	_button(JOY_BUTTON_DPAD_LEFT, false)
	_button(JOY_BUTTON_A, true)
	await _frames(2)
	_check(game.mode == &"playing" and prince.health == 100, "Selecting Restart resets the journey")
	_button(JOY_BUTTON_A, false)
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: stance rolls, healing and pause restart")
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _button(index: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
