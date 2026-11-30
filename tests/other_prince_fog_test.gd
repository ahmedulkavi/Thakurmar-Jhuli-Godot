extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game := load("res://scenes/main.tscn").instantiate() as Control
	root.add_child(game)
	current_scene = game
	var water: Node2D = game.forest.underwater
	var prince: ForestPrince = game.forest.player
	var boss: CharacterBody2D = water.boss
	var forest_water: Node2D = game.forest.fountain.get_node("FlowingWater")
	var palace_water: Node2D = game.forest.palace_fountain.get_node("FlowingWater")
	var forest_art: Sprite2D = game.forest.fountain.get_node("Art")
	var palace_art: Sprite2D = game.forest.palace_fountain.get_node("Art")
	for enemy in game.forest.enemies + game.forest.bats + water.enemies:
		enemy.set_physics_process(false)
	boss.set_physics_process(false)
	prince.god_mode = true
	prince.position = Vector2(boss.ENTRY_X - 60, prince.HALL_FLOOR_Y)
	prince.velocity = Vector2.ZERO
	await _frames(5)
	_check(water.can_enter() and water.fog_prompt.visible, "Fog offers entry on the dry hall floor")
	_check(not water.boss_illusion.visible, "Illusions stay hidden outside the encounter")
	_check(is_equal_approx(boss.humanity, 1.0) and not game.humanity_panel.is_visible_in_tree(), "Humanity starts full and stays hidden before fog entry")
	Input.action_press("move_right")
	await _frames(45)
	Input.action_release("move_right")
	_check(prince.position.x < boss.ENTRY_X and not boss.active, "Walking cannot bypass the fog or start the boss")
	var interact := InputEventAction.new()
	interact.action = "interact"
	interact.pressed = true
	game._input(interact)
	await _frames(3)
	_check(boss.active and prince.position.x > boss.ENTRY_X and not water.gate_collision.disabled, "Interact traverses the fog and seals combat")
	_check(game.humanity_panel.is_visible_in_tree() and is_equal_approx(game.humanity_bar.value, 1.0), "The Other Prince starts with a full humanity meter")
	_check(not water.traverse(), "An active encounter cannot traverse again")
	Input.action_press("move_left")
	await _frames(80)
	_check(prince.position.x > boss.ENTRY_X and boss.active, "Running left cannot retreat through the sealed gate")
	Input.action_press("jump")
	await _frames(60)
	Input.action_release("jump")
	Input.action_release("move_left")
	_check(prince.position.x > boss.ENTRY_X, "Jumping cannot bypass the fog")
	_check(water.boss_illusion.visible and water.illusion_line.text == "What is happening to you brother?", "The first line materializes above the fight")
	var illusion_position: Vector2 = water.boss_illusion.position
	await _frames(12)
	_check(water.boss_illusion.position.y < illusion_position.y and water.illusion_echo.text == water.illusion_line.text, "The illusion drifts upward with a ghosted echo")
	paused = true
	var illusion_time: float = water.illusion_elapsed
	await _frames(5)
	_check(water.illusion_elapsed == illusion_time, "Illusions hold while the game is paused")
	paused = false
	for index in range(1, water.BOSS_ILLUSION_LINES.size()):
		var at: float = water.BOSS_ILLUSION_DELAY + index * water.BOSS_ILLUSION_INTERVAL
		await _frames(ceili((at - 0.25 - water.illusion_elapsed) * 60.0))
		_check(not water.boss_illusion.visible, "The preceding line fades away")
		await _frames(60)
		_check(water.boss_illusion.visible and water.illusion_line.text == water.BOSS_ILLUSION_LINES[index], "Illusion %d appears in sequence" % (index + 1))
	boss.set_physics_process(true)
	await _frames(8)
	var humanity: float = boss.humanity
	_check(humanity < 1.0 and is_equal_approx(game.humanity_bar.value, humanity), "Combat time drains humanity and updates the HUD")
	paused = true
	await _frames(5)
	_check(is_equal_approx(boss.humanity, humanity), "Humanity holds while the game is paused")
	paused = false
	boss.set_physics_process(false)
	boss.state = &"prepare"
	boss.left = 0.12
	boss._physics_process(0.1)
	_check(boss.state == &"prepare", "A near-human windup still takes its usual time")
	boss._set_humanity(0.001)
	boss.left = 0.12
	boss._physics_process(0.1)
	_check(boss.humanity == 0.0 and game.humanity_bar.value == 0.0, "Humanity bottoms out at zero")
	_check(boss.state == &"swing" and boss.visual.scale.x > 1.0 and boss.urumi.scale == boss.visual.scale and boss.capsule.height > boss.BODY_HEIGHT, "The demon grows, including its hitbox and urumi, and winds up faster")
	boss._set_humanity(0.329)
	boss.take_damage(boss.MAX_HEALTH, prince.position)
	await _frames(3)
	_check(water.gate_collision.disabled, "Defeating the boss opens the gate")
	_check(not water.boss_illusion.visible, "Victory clears the floating dialogue")
	_check(not game.humanity_panel.is_visible_in_tree(), "Victory hides the humanity meter")
	_check(game.mode == &"playing" and not paused and not game.victory_screen.visible, "Victory keeps the game playable")
	_check(prince.demonic_form and prince.demonic_progress > 0.0 and prince.demonic_progress < 0.02, "Low humanity victory starts the prince's gradual transformation")
	_check(game.health_fill.bg_color != Color("c94b4b") and game.health_fill.bg_color != Color("390c19"), "The health bar begins darkening from red")
	Input.action_press("move_left")
	await _frames(45)
	Input.action_release("move_left")
	_check(prince.position.x < boss.ENTRY_X, "The opened gate allows return to the fountain")
	await _frames(ceili(prince.DEMONIC_TRANSITION_TIME * 30.0))
	var progress := prince.demonic_progress
	var mid_fill: Color = game.health_fill.bg_color
	_check(progress > 0.45 and progress < 0.65 and mid_fill == Color("c94b4b").lerp(Color("390c19"), progress), "The bar and prince share the same gradual transition")
	_check(prince.demonic_palette.get_shader_parameter(&"corruption") == progress, "The prince's palette has darkened partway")
	_check(forest_water.murk > 0.9 and forest_water.blood == 0.0 and palace_water.murk == forest_water.murk, "Both fountains are murky before the blood stage")
	_check(forest_art.material == palace_art.material and game.forest.fountain_palette.get_shader_parameter(&"corruption") == progress, "Both fountains decay alongside the prince")
	paused = true
	await _frames(5)
	_check(prince.demonic_progress == progress, "Pausing freezes the transformation")
	paused = false
	prince.god_mode = false
	prince.take_damage(10, prince.position + Vector2.RIGHT)
	_check(game.health_bar.value == prince.health and game.health_fill.bg_color == mid_fill, "Taking damage updates the fill level and preserves the current palette")
	prince.position = game.forest.PALACE_FOUNTAIN
	prince.velocity = Vector2.ZERO
	await _frames(20)
	_check(game.forest.try_rest(), "The palace fountain can be used after victory")
	await _frames(3)
	_check(water.gate_collision.disabled and boss.health == 0 and not boss.visible and not water.fog_prompt.visible and game.forest.castle.gate.disabled, "Resting preserves victory and keeps both gates open")
	game.forest.recover_at_fountain()
	await _frames(3)
	_check(water.gate_collision.disabled and not boss.active and boss.health == 0 and game.forest.castle.gate.disabled, "Checkpoint retry preserves victory and both open gates")
	_check(is_equal_approx(boss.humanity, 0.329), "Checkpoint retry preserves the defeated boss's final humanity")
	_check(prince.demonic_progress >= progress and prince.demonic_progress < 1.0 and game.health_bar.value == prince.MAX_HEALTH, "Checkpoint retry preserves the transformation and restores health")
	await _frames(ceili(prince.DEMONIC_TRANSITION_TIME * 30.0))
	_check(prince.demonic_progress == 1.0 and game.health_fill.bg_color.is_equal_approx(Color("390c19")), "The prince fully transforms and the health bar settles into reddish black")
	_check(forest_water.blood == 1.0 and palace_water.blood == 1.0 and game.forest.fountain_palette.get_shader_parameter(&"corruption") == 1.0, "Both fully ruined fountains flow with blood")
	game.restart_journey()
	await _frames(3)
	_check(water.gate_collision.disabled and boss.health == 0 and game.forest.castle.gate.disabled, "Manual restart preserves boss victory and open gates")
	prince.invulnerable_left = 0.0
	prince.take_damage(1000, prince.position + Vector2.RIGHT)
	_check(game.mode == &"defeated", "Player can die after boss 2 victory")
	game.restart_journey()
	await _frames(3)
	_check(water.gate_collision.disabled and boss.health == 0 and game.forest.castle.gate.disabled, "Death retry preserves boss 2 victory and open gates")
	game.forest.reset_journey()
	await _frames(3)
	_check(not water.gate_collision.disabled and not boss.active, "Restart clears combat and restores the gate")
	_check(not prince.demonic_form and prince.demonic_progress == 0.0 and game.health_fill.bg_color == Color("c94b4b"), "A new journey restores the normal prince and health bar")
	_check(forest_water.murk == 0.0 and palace_water.blood == 0.0 and game.forest.fountain_palette.get_shader_parameter(&"corruption") == 0.0, "A new journey restores the stonework and clear water")
	prince.position = Vector2(boss.ENTRY_X - 60, prince.HALL_FLOOR_Y)
	await _frames(5)
	_check(water.traverse(), "The gate permits a fresh encounter after reset")
	game.forest.checkpoint = game.forest.PALACE_FOUNTAIN
	game.forest.recover_at_fountain()
	await _frames(3)
	_check(not water.gate_collision.disabled and not boss.active and boss.health == boss.MAX_HEALTH, "Checkpoint retry resets an unfinished fight and reseals the fog")
	prince.position = Vector2(boss.ENTRY_X - 60, prince.HALL_FLOOR_Y)
	await _frames(5)
	_check(water.traverse(), "The fog can be traversed again after an unfinished fight")
	boss._set_humanity(0.33)
	boss.take_damage(boss.MAX_HEALTH, prince.position)
	await _frames(3)
	_check(not prince.demonic_form and game.health_fill.bg_color == Color("c94b4b"), "Exactly 33 percent humanity leaves the prince and health bar normal")
	_check(game.mode == &"playing" and not paused and water.gate_collision.disabled, "A victory at 33 percent also keeps the game playable")
	if failures.is_empty():
		print("PASS: Boss 2 fog entry, combat restriction, victory, and reset")
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame

func _check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	if not ok:
		failures.append(message)
