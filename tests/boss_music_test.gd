extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var arena: Node2D = game.forest.boss_arena
	var prince: ForestPrince = game.forest.player
	prince.position = Vector2(arena.FOG_X - 60, game.forest.GROUND_Y)
	prince.velocity = Vector2.ZERO
	for i in range(8):
		await physics_frame
		await process_frame
	_check(game.music_player.playing and not game.boss_music_player.playing, "Forest music plays before the fog")
	_check(arena.traverse(), "Entering the fog starts the encounter")
	_check(game.boss_music_player.playing and game.boss_music_active, "Boss music starts on entry")
	var track := game.boss_music_player.stream as AudioStreamOggVorbis
	_check(track != null and track.loop, "Boss music is configured to loop")
	game.boss_music_player.seek(track.get_length() - 0.2)
	await create_timer(1.3, true).timeout
	_check(game.boss_music_player.playing and game.boss_music_player.get_playback_position() < 2.5, "Boss music loops")
	_check(not game.music_player.playing, "Forest music fades out in the arena")
	arena.reset_encounter()
	await create_timer(1.3, true).timeout
	_check(game.music_player.playing and not game.boss_music_player.playing, "Encounter reset restores forest music")
	prince.position = Vector2(arena.FOG_X - 60, game.forest.GROUND_Y)
	prince.velocity = Vector2.ZERO
	for i in range(8):
		await physics_frame
		await process_frame
	_check(arena.traverse(), "Boss music can start again on retry")
	arena.boss.take_damage(100, prince.global_position)
	await create_timer(1.3, true).timeout
	_check(game.music_player.playing and not game.boss_music_player.playing, "Defeating Shakchunni restores forest music")
	game.restart_journey()
	var kingdom: Node2D = game.forest.underwater
	var rival: CharacterBody2D = kingdom.boss
	prince.god_mode = true
	prince.has_naga_ring = true
	prince.in_water = true
	prince.position = Vector2(ForestPrince.WATER_START_X + 1000, ForestPrince.WATER_SURFACE_FEET + 100)
	prince.velocity = Vector2.ZERO
	await create_timer(1.3, true).timeout
	var underwater: AudioStreamPlayer = game.underwater_music_player
	var underwater_track := underwater.stream as AudioStreamOggVorbis
	_check(underwater.playing and underwater_track.loop and not game.music_player.playing, "Entering the kingdom crossfades to its loop")
	underwater.seek(underwater_track.get_length() - 0.2)
	rival.set_physics_process(false)
	prince.position = Vector2(rival.ENTRY_X - 60, ForestPrince.HALL_FLOOR_Y - 24)
	prince.velocity = Vector2.ZERO
	await create_timer(0.8, true).timeout
	_check(underwater.playing and underwater.get_playback_position() < 2.0, "The kingdom music loops and continues in the dry hall")
	_check(kingdom.traverse(), "Entering the palace fog starts the Other Prince encounter")
	var other_prince: AudioStreamPlayer = game.other_prince_music_player
	var other_prince_track := other_prince.stream as AudioStreamOggVorbis
	_check(other_prince.playing and other_prince_track.loop and not game.boss_music_player.playing, "The Other Prince plays a dedicated loop")
	other_prince.seek(other_prince_track.get_length() - 0.2)
	await create_timer(1.3, true).timeout
	_check(other_prince.playing and other_prince.get_playback_position() < 2.5 and not underwater.playing, "The Other Prince music loops and the kingdom music fades out")
	rival.take_damage(rival.MAX_HEALTH, prince.position)
	await create_timer(1.3, true).timeout
	_check(underwater.playing and not other_prince.playing, "Defeating the Other Prince restores the kingdom music")
	game.restart_journey()
	await create_timer(1.3, true).timeout
	_check(game.music_player.playing and not underwater.playing, "Restarting in the forest restores forest music")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _check(condition: bool, label: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + label)
	if not condition:
		failures += 1
