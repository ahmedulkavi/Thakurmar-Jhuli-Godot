class_name ForestLevel
extends Node2D

signal journey_complete
signal ladder_unlocked
signal essence_changed(amount: int)
signal essence_discovered
signal essence_collected
signal shakchunni_essence_collected

const CASTLE_STAGE = preload("res://scripts/castle_stage.gd")
const RUINS_STAGE = preload("res://scripts/river_ruins.gd")
const WORLD_WIDTH: float = CASTLE_STAGE.END_X
const FOREST_FLOOR_END: float = 9150.0
const GROUND_Y: float = 586.0
const START := Vector2(170.0, GROUND_Y)
const FOUNTAIN_X: float = 6670.0
const SWORD_PICKUP = preload("res://scripts/sword_pickup.gd")
const FOREST_ENEMY = preload("res://scripts/forest_enemy.gd")
const FOREST_BAT = preload("res://scripts/forest_bat.gd")
const MAGIC_AMULET = preload("res://scripts/magic_amulet.gd")
const PLATFORM_LOG = preload("res://assets/log.png")
const PLATFORM_SUPPORT = preload("res://assets/platform-root-support.png")
const FLOATING_ISLAND = preload("res://assets/floating-amulet-island.png")
const FOUNTAIN_TEXTURE = preload("res://assets/moss-fountain.png")
const RESTING_ARMED = preload("res://assets/prince-resting.png")
const RESTING_UNARMED = preload("res://assets/prince-resting-unarmed.png")
const STEEL_RESTING_ARMED = preload("res://assets/prince-steel-resting.png")
const STEEL_RESTING_UNARMED = preload("res://assets/prince-steel-resting-unarmed.png")
const HUNTER_RESTING = preload("res://assets/prince-hunter-resting.png")
const FOUNTAIN_WATER = preload("res://scripts/fountain_water.gd")
const FOUNTAIN_DECAY = preload("res://shaders/fountain_decay.gdshader")
const DISTANT_LEAVES = preload("res://scripts/distant_leaves.gd")
const ESSENCE_DROP = preload("res://scripts/essence_drop.gd")
const BOSS_ARENA = preload("res://scripts/boss_arena.gd")
const UNDERWATER_KINGDOM = preload("res://scripts/underwater_kingdom.gd")
const DEMONIC_VICTORY_THRESHOLD := 0.33
# Pixel bounds of the mossy walking surface, below the decorative foliage.
# Map both the art and collision from the same source-image coordinates.
const ISLAND_DECK := Rect2(70, 270, 1570, 70)
const SUPPORT_REGION := Rect2(24, 47, 1100, 1282)

@onready var player: ForestPrince = $Prince
@onready var camera: Camera2D = $Camera
var completed: bool = false
var sword_pickup: Area2D
var amulet_pickup: MagicAmulet
var amulet_island: StaticBody2D
var enemies: Array[CharacterBody2D] = []
var bats: Array[CharacterBody2D] = []
var ladder_guardians: Array[CharacterBody2D] = []
var platforms: Array[StaticBody2D] = []
var upper_platforms: Array[StaticBody2D] = []
var beyond_platforms: Array[StaticBody2D] = []
var ladder: ForestLadder
var boss_arena: Node2D
var underwater: Node2D
var castle: CASTLE_STAGE
var ruins: RUINS_STAGE
var fountain: Node2D
var fountain_prompt: Label
const PALACE_FOUNTAIN := Vector2(16900, ForestPrince.HALL_FLOOR_Y)
var palace_fountain: Node2D
var castle_fountain: Node2D
var fountain_palette: ShaderMaterial
var checkpoint := Vector2(FOUNTAIN_X, GROUND_Y)
var checkpoint_active := false
var essence := 0
var has_discovered_essence := false
var has_steel_stance := false
var has_hunter_stance := false
var has_shakchunni_essence := false
const STEEL_STANCE_PRICE := 200
const HUNTER_STANCE_PRICE := 200
const HEALING_AMULET_PRICE := 200
const ROYAL_LEVEL_2_PRICE := 200
const BLOOD_BLADE_PRICE := 200
var royal_level_2_unlocked := false
var blood_blade_unlocked := false
var essence_drops: Node2D
var drop_generation := 0

func _ready() -> void:
	# Extend the existing walkable forest into the sealed boss arena.
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(FOREST_FLOOR_END, 140)
	$Floor/Collision.shape = floor_shape
	$Floor.position.x = FOREST_FLOOR_END * 0.5
	$RightBoundary.position = Vector2(WORLD_WIDTH + 20.0, 850)
	$Ground.region_rect.size.x = FOREST_FLOOR_END / $Ground.scale.x
	camera.limit_right = int(WORLD_WIDTH)
	camera.limit_bottom = 1400
	camera.limit_top = int(CASTLE_STAGE.CAMERA_TOP)
	$Goal.monitoring = false
	$Goal.hide()
	_build_platforms()
	_build_amulet_island()
	_build_ladder()
	essence_drops = Node2D.new()
	essence_drops.name = "EssenceDrops"
	add_child(essence_drops)
	_build_combat()
	_build_fountain()
	palace_fountain = fountain.duplicate()
	palace_fountain.name = "PalaceFountain"
	palace_fountain.position = PALACE_FOUNTAIN
	add_child(palace_fountain)
	castle_fountain = fountain.duplicate()
	castle_fountain.name = "CastleFountain"
	castle_fountain.position = CASTLE_STAGE.FOUNTAIN
	add_child(castle_fountain)
	player.demonic_progress_changed.connect(_update_fountains)
	boss_arena = Node2D.new()
	boss_arena.set_script(BOSS_ARENA)
	boss_arena.player = player
	add_child(boss_arena)
	boss_arena.boss_defeated.connect(_on_boss_victory)
	underwater = Node2D.new()
	underwater.set_script(UNDERWATER_KINGDOM)
	underwater.player = player
	add_child(underwater)
	underwater.enemy_defeated.connect(_on_enemy_defeated)
	castle = CASTLE_STAGE.new()
	castle.player = player
	add_child(castle)
	castle.enemy_defeated.connect(_on_enemy_defeated)
	ruins = RUINS_STAGE.new()
	ruins.player = player
	add_child(ruins)
	ruins.enemy_defeated.connect(_on_enemy_defeated)
	underwater.boss.defeated.connect(_on_other_prince_defeated)
	underwater.boss.encounter_reset.connect(func() -> void:
		castle.set_open(false)
		ruins.set_castle_available(false)
	)
	reset_journey()
	_animate_atmosphere()

func _process(_delta: float) -> void:
	# The original camera places the prince left of centre for a view ahead.
	camera.position.x = clampf(player.position.x + 220.0, 640.0, WORLD_WIDTH - 640.0)
	var target_y := clampf(player.position.y + 150.0, 100.0, 360.0)
	if player.position.x >= ForestPrince.WATER_START_X:
		var descent := smoothstep(ForestPrince.WATER_START_X, ForestPrince.WATER_START_X + 360.0, player.position.x)
		target_y = lerpf(target_y, maxf(target_y, player.position.y - 95.0), descent)
	var hall_blend := smoothstep(ForestPrince.HALL_APPROACH_X, ForestPrince.DRY_HALL_X, player.position.x)
	camera.position.y = lerpf(minf(target_y, 1040.0), ForestPrince.HALL_FLOOR_Y - 275.0, hall_blend)
	if underwater.boss.health == 0:
		var doorway_blend := smoothstep(CASTLE_STAGE.START_X - CASTLE_STAGE.ENTRANCE_OVERLAP, CASTLE_STAGE.START_X + 400.0, player.position.x)
		var height := CASTLE_STAGE.FLOOR_Y - player.position.y
		var climb_blend := smoothstep(90.0, 310.0, height) if player.position.x >= CASTLE_STAGE.START_X else 0.0
		var castle_blend := maxf(doorway_blend, climb_blend)
		var castle_x := clampf(player.position.x, CASTLE_STAGE.START_X + 640.0, WORLD_WIDTH - 640.0)
		var summit_blend := smoothstep(CASTLE_STAGE.HEIGHT - 350.0, CASTLE_STAGE.HEIGHT, height)
		camera.position.x = lerpf(camera.position.x, castle_x, castle_blend)
		camera.position.y = lerpf(camera.position.y, player.position.y - lerpf(180.0, 230.0, summit_blend), castle_blend)
	if ruins.tracks_player():
		var surface_blend := 1.0 - smoothstep(535.0, ForestPrince.WATERLINE_Y, player.position.y)
		surface_blend *= smoothstep(RUINS_STAGE.DECKS[0].x, RUINS_STAGE.DECKS[1].x, player.position.x)
		var east_blend := smoothstep(RUINS_STAGE.EAST_DOOR.x - 440.0, RUINS_STAGE.EAST_DOOR.x, player.position.x)
		var ruins_x := player.position.x + lerpf(120.0, -180.0, east_blend)
		var ruins_y := maxf(player.position.y - 125.0, minf(260.0, player.position.y + 85.0))
		camera.position.x = lerpf(camera.position.x, ruins_x, surface_blend)
		camera.position.y = lerpf(camera.position.y, ruins_y, surface_blend)
	if fountain_prompt:
		fountain_prompt.visible = not player.is_resting and _near_fountain(fountain.position)
		var palace_prompt := palace_fountain.get_node("Prompt") as Label
		palace_prompt.visible = not player.is_resting and _near_fountain(PALACE_FOUNTAIN)
		palace_prompt.text = "E / RB  REST"
		fountain_prompt.text = "E / RB  REST"
		var castle_prompt := castle_fountain.get_node("Prompt") as Label
		castle_prompt.visible = not player.is_resting and _near_fountain(CASTLE_STAGE.FOUNTAIN)
	if not ladder.active and ladder_guardians.size() > 0 and ladder_guardians.all(func(bat: CharacterBody2D) -> bool: return bat.health <= 0):
		ladder.unlock()
		ladder_unlocked.emit()

func _on_other_prince_defeated() -> void:
	castle.set_open(true)
	ruins.set_castle_available(true)
	if underwater.boss.humanity < DEMONIC_VICTORY_THRESHOLD:
		player.set_demonic_form(true)

func try_castle_interact() -> bool:
	if underwater.boss.health > 0 or player.is_resting:
		return false
	if not completed and castle.can_ring_bell():
		completed = true
		player.sound_requested.emit(&"summit_bell")
		journey_complete.emit()
		return true
	return false

func try_ruins_interact() -> bool:
	var previous := player.position
	if not ruins.try_interact():
		return false
	if player.position != previous:
		_process(0.0)
		camera.reset_smoothing()
	return true

func reset_journey() -> void:
	completed = false
	var boss_drop := get_node_or_null("ShakchunniEssence")
	if boss_drop:
		boss_drop.queue_free()
	if boss_arena:
		boss_arena.reset_encounter()
	checkpoint_active = false
	checkpoint = Vector2(FOUNTAIN_X, GROUND_Y)
	underwater.boss.reset_boss()
	ruins.reset_pickup()
	has_steel_stance = false
	has_hunter_stance = false
	has_shakchunni_essence = false
	royal_level_2_unlocked = false
	blood_blade_unlocked = false
	has_discovered_essence = false
	_set_essence(0)
	player.set_demonic_form(false)
	player.reset_to(START)
	sword_pickup.reset_pickup()
	amulet_pickup.reset_pickup()
	_reset_enemies()
	ladder.reset_ladder()
	camera.position = Vector2(640.0, 360.0)
	camera.reset_smoothing()
	$Goal/Sparkles.restart()

func _reset_enemies() -> void:
	# Pending and uncollected drops cannot survive an enemy respawn.
	drop_generation += 1
	if essence_drops:
		for drop in essence_drops.get_children():
			drop.claimed = true
			drop.queue_free()
	for enemy in enemies:
		enemy.reset_enemy()
	for bat in bats:
		bat.reset_enemy()
	if underwater:
		underwater.reset_enemies()
	if castle:
		castle.reset_stage()
	if ruins:
		ruins.reset_ropes()
		for bat in ruins.enemies:
			bat.reset_enemy()

func _set_essence(value: int) -> void:
	essence = maxi(0, value)
	essence_changed.emit(essence)

func purchase_steel_stance() -> bool:
	if not player.is_resting or has_steel_stance or (not player.god_mode and essence < STEEL_STANCE_PRICE):
		return false
	has_steel_stance = true
	if not player.god_mode:
		_set_essence(essence - STEEL_STANCE_PRICE)
	return true

func purchase_hunter_stance() -> bool:
	if not player.is_resting or has_hunter_stance or not has_shakchunni_essence or (not player.god_mode and essence < HUNTER_STANCE_PRICE):
		return false
	has_hunter_stance = true
	if not player.god_mode:
		_set_essence(essence - HUNTER_STANCE_PRICE)
	return true

func purchase_healing_amulet() -> bool:
	if not player.is_resting or player.has_amulet or (not player.god_mode and essence < HEALING_AMULET_PRICE):
		return false
	if not player.god_mode:
		_set_essence(essence - HEALING_AMULET_PRICE)
	player.equip_amulet()
	return true

func purchase_skill(skill: StringName) -> bool:
	if not player.is_resting:
		return false
	var price := 0
	match skill:
		&"royal_2":
			if royal_level_2_unlocked:
				return false
			price = ROYAL_LEVEL_2_PRICE
		&"blood_blade":
			if blood_blade_unlocked or not royal_level_2_unlocked or not player.has_blood_amulet:
				return false
			price = BLOOD_BLADE_PRICE
		_:
			return false
	if not player.god_mode and essence < price:
		return false
	if not player.god_mode:
		_set_essence(essence - price)
	if skill == &"royal_2":
		royal_level_2_unlocked = true
	else:
		blood_blade_unlocked = true
	return true

func _on_enemy_defeated(at: Vector2, value: int) -> void:
	# Spawn outside physics callbacks, and discard stale spawns after a reset.
	_spawn_essence.call_deferred(at, value, drop_generation)

func _spawn_essence(at: Vector2, value: int, generation: int) -> void:
	if generation != drop_generation or value <= 0:
		return
	var drop := CharacterBody2D.new()
	drop.set_script(ESSENCE_DROP)
	drop.amount = value
	drop.position = at
	drop.collected.connect(_on_essence_collected)
	essence_drops.add_child(drop)

func _on_essence_collected(value: int) -> void:
	_set_essence(essence + value)
	if not has_discovered_essence:
		has_discovered_essence = true
		essence_discovered.emit()
	else:
		essence_collected.emit()

func _near_fountain(at: Vector2 = Vector2(FOUNTAIN_X, GROUND_Y)) -> bool:
	return player.health > 0 and player.is_on_floor() and absf(player.position.x - at.x) < 115.0 and absf(player.position.y - at.y) < 5.0

func try_rest() -> bool:
	var at := PALACE_FOUNTAIN if _near_fountain(PALACE_FOUNTAIN) else fountain.position
	if underwater.boss.health <= 0 and _near_fountain(CASTLE_STAGE.FOUNTAIN):
		at = CASTLE_STAGE.FOUNTAIN
	if not _near_fountain(at) or player.is_climbing or player.is_resting:
		return false
	checkpoint_active = true
	checkpoint = at
	_reset_at_checkpoint()
	var rest_texture: Texture2D = HUNTER_RESTING if player.stance == &"hunter" else (STEEL_RESTING_ARMED if player.has_sword else STEEL_RESTING_UNARMED) if player.stance == &"steel" else (RESTING_ARMED if player.has_sword else RESTING_UNARMED)
	player.begin_resting(checkpoint + Vector2.LEFT * 38.0, rest_texture)
	return true

func recover_at_fountain() -> void:
	completed = false
	var boss_drop := get_node_or_null("ShakchunniEssence")
	if boss_drop:
		boss_drop.queue_free()
	if not boss_arena.beaten:
		boss_arena.reset_encounter()
	_reset_at_checkpoint()
	player.recover_at_checkpoint(checkpoint + Vector2.LEFT * 38.0)
	camera.position = Vector2(minf(checkpoint.x + 220.0, WORLD_WIDTH - 640.0), ForestPrince.HALL_FLOOR_Y - 275.0 if checkpoint == PALACE_FOUNTAIN else 360.0)
	if checkpoint == CASTLE_STAGE.FOUNTAIN:
		_process(0.0)
	camera.reset_smoothing()

func _reset_at_checkpoint() -> void:
	if underwater.boss.health > 0:
		underwater.boss.reset_boss()
	_reset_enemies()

func _build_fountain() -> void:
	fountain = Node2D.new()
	fountain.name = "RestFountain"
	fountain.position = Vector2(FOUNTAIN_X, GROUND_Y)
	add_child(fountain)
	var art := Sprite2D.new()
	art.name = "Art"
	art.texture = FOUNTAIN_TEXTURE
	fountain_palette = ShaderMaterial.new()
	fountain_palette.shader = FOUNTAIN_DECAY
	art.material = fountain_palette
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var bounds := art.texture.get_image().get_used_rect()
	art.region_enabled = true
	art.region_rect = bounds
	var factor := 300.0 / float(bounds.size.x)
	art.scale = Vector2.ONE * factor
	art.position.y = -float(bounds.size.y) * factor * 0.5
	art.z_index = -1
	fountain.add_child(art)
	var water := Node2D.new()
	water.name = "FlowingWater"
	water.set_script(FOUNTAIN_WATER)
	fountain.add_child(water)
	fountain_prompt = Label.new()
	fountain_prompt.name = "Prompt"
	fountain_prompt.position = Vector2(-240, -float(bounds.size.y) * factor - 35)
	fountain_prompt.size = Vector2(480, 24)
	fountain_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fountain_prompt.add_theme_font_size_override("font_size", 12)
	fountain_prompt.add_theme_color_override("font_color", Color("d6ebd3"))
	fountain_prompt.add_theme_constant_override("outline_size", 4)
	fountain_prompt.add_theme_color_override("font_outline_color", Color("122d2d"))
	fountain_prompt.hide()
	fountain.add_child(fountain_prompt)

func _update_fountains(progress: float) -> void:
	fountain_palette.set_shader_parameter(&"corruption", progress)
	for site in [fountain, palace_fountain, castle_fountain]:
		var water := site.get_node("FlowingWater") as FOUNTAIN_WATER
		water.set_corruption(progress)

func _on_boss_victory() -> void:
	if has_shakchunni_essence:
		return
	has_shakchunni_essence = true
	shakchunni_essence_collected.emit()

func _build_combat() -> void:
	sword_pickup = Area2D.new()
	sword_pickup.name = "SwordPickup"
	sword_pickup.set_script(SWORD_PICKUP)
	sword_pickup.position = Vector2(450, 466)
	add_child(sword_pickup)
	for x in [3010.0, 3310.0, 3850.0, 4570.0, 5270.0, 5900.0]:
		var enemy := CharacterBody2D.new()
		enemy.set_script(FOREST_ENEMY)
		enemy.position = Vector2(x, GROUND_Y)
		enemy.player = player
		enemy.defeated.connect(_on_enemy_defeated)
		add_child(enemy)
		enemies.append(enemy)
	var bat_positions := [Vector2(1990, 450), Vector2(2300, 285), Vector2(2590, 450), Vector2(4090, 340), Vector2(5010, 340), Vector2(5770, 400)]
	for at in bat_positions:
		var bat := CharacterBody2D.new()
		bat.set_script(FOREST_BAT)
		bat.position = at
		bat.player = player
		bat.defeated.connect(_on_enemy_defeated)
		bat.is_ladder_guardian = bats.size() < 3
		add_child(bat)
		bats.append(bat)
		if bat.is_ladder_guardian:
			ladder_guardians.append(bat)

func _build_platforms() -> void:
	# One-way branches form a reachable staircase without blocking the ground path.
	for at in [Vector2(1980, 510), Vector2(2130, 420), Vector2(2280, 330), Vector2(2430, 420), Vector2(2580, 450)]:
		platforms.append(_make_branch(at))
	# The raised route is part of the forest; the bat-gated ladder grants access.
	var upper_positions := [Vector2(1960, -55), Vector2(2280, 20), Vector2(2590, -50), Vector2(2820, -100)]
	for i in range(upper_positions.size()):
		var width := 360.0 if i == 1 else 150.0
		# Upper decks stand on distant pillars, rooted below the ground art.
		# They pass behind the lower route instead of ending on its branches.
		var platform := _make_branch(upper_positions[i], GROUND_Y + 40.0, width, true)
		upper_platforms.append(platform)
	# Two branch staircases and a shorter final ascent provide alternate paths
	# above the ground enemies in the newly opened forest.
	for at in [Vector2(3820, 510), Vector2(3970, 420), Vector2(4120, 330), Vector2(4270, 420), Vector2(4420, 510), Vector2(4770, 510), Vector2(4920, 420), Vector2(5070, 330), Vector2(5220, 420), Vector2(5370, 510), Vector2(5680, 500), Vector2(5830, 410), Vector2(5980, 320)]:
		beyond_platforms.append(_make_branch(at))
	# Familiar solid terrain makes the lower path require jumps as well.
	for obstacle in [["Log", 4200.0], ["Root", 4780.0], ["Rocks", 5530.0]]:
		var copy := get_node(obstacle[0]).duplicate() as StaticBody2D
		copy.name = "Beyond" + obstacle[0]
		copy.position.x = obstacle[1]
		add_child(copy)

func _build_amulet_island() -> void:
	amulet_island = StaticBody2D.new()
	amulet_island.add_to_group("landing_grass")
	amulet_island.name = "AmuletIsland"
	amulet_island.position = Vector2(3170, -125)
	amulet_island.collision_layer = 8
	amulet_island.collision_mask = 0
	var scale_to_width := 320.0 / float(FLOATING_ISLAND.get_width())
	var art_origin := Vector2(-160, -7)
	var deck := Rect2(art_origin + ISLAND_DECK.position * scale_to_width, ISLAND_DECK.size * scale_to_width)
	var collision := CollisionShape2D.new()
	collision.name = "DeckCollision"
	var shape := RectangleShape2D.new()
	shape.size = deck.size
	collision.shape = shape
	collision.position = deck.get_center()
	collision.one_way_collision = true
	amulet_island.add_child(collision)
	var art := Sprite2D.new()
	art.texture = FLOATING_ISLAND
	art.centered = false
	art.scale = Vector2.ONE * scale_to_width
	art.position = art_origin
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.z_index = 1
	amulet_island.add_child(art)
	add_child(amulet_island)
	amulet_pickup = MagicAmulet.new()
	amulet_pickup.name = "MagicAmulet"
	amulet_pickup.position = amulet_island.position + Vector2(0, deck.position.y)
	add_child(amulet_pickup)

func _make_branch(at: Vector2, support_base_y: float = GROUND_Y, width: float = 150.0, distant_pillar: bool = false) -> StaticBody2D:
	var branch := StaticBody2D.new()
	branch.add_to_group("landing_wood")
	branch.position = at
	# Keep one-way platforms out of wall/sight rays used by ground enemies.
	branch.collision_layer = 8
	branch.collision_mask = 0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 12)
	collision.shape = shape
	collision.position.y = 6
	collision.one_way_collision = true
	branch.add_child(collision)
	# Foreground roots and background pillars occupy separate depth layers.
	var support_offsets := [-125.0, 125.0] if width > 200.0 else [0.0]
	var support_width := 145.0 if distant_pillar else 170.0
	var support_height := support_base_y - at.y + (-7.0 if distant_pillar else 5.0)
	for offset in support_offsets:
		var support := Sprite2D.new()
		support.name = "BackgroundPillar" if distant_pillar else "RootSupport"
		support.texture = PLATFORM_SUPPORT
		support.region_enabled = true
		support.region_rect = SUPPORT_REGION
		support.centered = false
		support.position = Vector2(offset - support_width * 0.5, 7)
		support.scale = Vector2(support_width / SUPPORT_REGION.size.x, support_height / SUPPORT_REGION.size.y)
		support.flip_h = (platforms.size() + upper_platforms.size()) % 2 == 1
		support.z_index = -7 if distant_pillar else -3
		if distant_pillar:
			# Cooler, quieter pillars recede behind the warm foreground roots.
			support.modulate = Color(0.62, 0.78, 0.79)
		branch.add_child(support)
	var log_count := 3 if width > 200.0 else 1
	for i in range(log_count):
		var art := Sprite2D.new()
		art.texture = PLATFORM_LOG
		art.scale = Vector2(150.0 / 464.0, 0.27)
		# Overlap the logs so the raised deck has a continuous walkable surface.
		art.position = Vector2((i - (log_count - 1) * 0.5) * 112.0, 4)
		art.z_index = 1
		branch.add_child(art)
	add_child(branch)
	return branch

func _build_ladder() -> void:
	ladder = ForestLadder.new()
	ladder.position = Vector2(2280, ForestLadder.TOP_Y)
	add_child(ladder)
	player.ladders.append(ladder)

func _animate_atmosphere() -> void:
	var leaves := Node2D.new()
	leaves.name = "DistantLeaves"
	leaves.z_index = 1
	leaves.set_script(DISTANT_LEAVES)
	$MiddleForest.add_child(leaves)
	for i in range(14):
		var mist := Sprite2D.new()
		mist.texture = preload("res://scenes/soft_glow.tres")
		mist.position = Vector2(i * 500.0 + 80.0, 530.0 + (i % 2) * 24.0)
		mist.scale = Vector2(5.3, 0.625)
		mist.modulate = Color(0.64, 0.92, 0.84, 0.045)
		mist.z_index = -1
		add_child(mist)
		var drift := create_tween().set_loops().set_parallel(true)
		drift.tween_property(mist, "position:x", mist.position.x + 70.0, 5.5 + i * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.tween_property(mist, "modulate:a", 0.08, 5.5 + i * 0.35)
		drift.chain().tween_property(mist, "position:x", mist.position.x, 5.5 + i * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.parallel().tween_property(mist, "modulate:a", 0.045, 5.5 + i * 0.35)
