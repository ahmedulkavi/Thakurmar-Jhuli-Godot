extends Node2D
## The tower beyond the Other Prince's hall. Coordinates are relative to its floor.

signal enemy_defeated(at: Vector2, value: int)

const START_X := preload("res://scripts/underwater_kingdom.gd").WORLD_END
const ENTRANCE_OVERLAP := 280.0
const WIDTH := 1480.0
const END_X := START_X + WIDTH
const FLOOR_Y := ForestPrince.HALL_FLOOR_Y
const HEIGHT := 2350.0
const CAMERA_TOP := FLOOR_Y - HEIGHT - 590.0
const FOUNTAIN := Vector2(START_X + 265.0, FLOOR_Y)
const BELL := Vector2(340, -HEIGHT)

const MASONRY = preload("res://assets/tidal-throne.png")
const TOWER_PAINTING = preload("res://assets/castle-tower.png")
const BELL_SHRINE = preload("res://assets/castle-summit-bell.png")
const GOLEM = preload("res://scripts/castle_golem.gd")
const LIFT = preload("res://scripts/castle_lift.gd")
const GLOW = preload("res://scenes/soft_glow.tres")
# Each landing stores its center x, height above the entrance, and deck width.
const LANDINGS := [
	Vector3(560, 90, 200), Vector3(780, 195, 210),
	Vector3(1010, 305, 230), Vector3(1200, 410, 210),
	Vector3(650, 620, 250),
	Vector3(530, 730, 240), Vector3(302, 830, 200),
	Vector3(338, 1160, 220), Vector3(558, 1260, 210),
	Vector3(1080, 1470, 250),
	Vector3(1210, 1570, 220), Vector3(1210, 1930, 220),
	Vector3(1000, 2030, 235), Vector3(770, 2140, 230),
	Vector3(540, 2245, 240), Vector3(395, HEIGHT, 650),
]

var player: ForestPrince
var gate: CollisionShape2D
var gate_art: Node2D
var gate_tween: Tween
var enemies: Array[CharacterBody2D] = []
var lifts: Array[AnimatableBody2D] = []
var ropes: Array[CastleRope] = []
var rope_prompts: Array[Label] = []
var bell_prompt: Label

func _ready() -> void:
	name = "CastleStage"
	position = Vector2(START_X, FLOOR_Y)
	_build_backdrop()
	var floor := _stone_body("CastleFloor", Vector2(WIDTH * 0.5 - 2.0, 180), Vector2(WIDTH + 4.0, 360))
	floor.add_child(_stone_art(Vector2(-WIDTH * 0.5 - 2.0, -180), WIDTH + 4.0, 170.0))
	_stone_body("EastWall", Vector2(WIDTH + 15, -HEIGHT * 0.5 - 210), Vector2(30, HEIGHT + 700))
	_stone_body("WestWallAboveEntrance", Vector2(-14, -HEIGHT * 0.5 - 414), Vector2(28, HEIGHT + 300))
	_build_entrance()
	var barrier := _stone_body("CastlePortcullis", Vector2(31, -132), Vector2(28, 264))
	gate = barrier.get_child(0) as CollisionShape2D
	var opening := Polygon2D.new()
	opening.polygon = PackedVector2Array([Vector2(-27, -132), Vector2(28, -132), Vector2(28, 132), Vector2(-27, 132)])
	opening.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	barrier.add_child(opening)
	gate_art = Node2D.new()
	for x in [-22.0, -7.0, 8.0, 23.0]:
		_add_block(gate_art, Rect2(x, -132, 5, 264), Color("9a6c51"))
	for y in [-104.0, -33.0, 38.0, 106.0]:
		_add_block(gate_art, Rect2(-23, y, 51, 6), Color("6c4a3d"))
	opening.add_child(gate_art)
	for landing in LANDINGS:
		_build_ledge(landing)
	_build_rope(Vector2(1040, -920), 3, -1.0)
	_build_rope(Vector2(710, -1765), 8, 1.0)
	_build_lift(140, -830, -1160)
	_build_lift(1390, -1570, -1930)
	for index in [2, 4, 8, 9, 13]:
		var landing: Vector3 = LANDINGS[index]
		_spawn_golem(landing)
	_build_bell()

func set_open(is_open: bool) -> void:
	gate.set_deferred("disabled", is_open)
	if gate_tween:
		gate_tween.kill()
	gate_art.show()
	if is_open:
		gate_tween = create_tween()
		gate_tween.tween_property(gate_art, "position:y", -264.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		gate_tween.tween_callback(gate_art.hide)
	else:
		gate_art.position.y = 0.0

func can_ring_bell() -> bool:
	var offset := player.global_position - to_global(BELL)
	return player.health > 0 and player.is_on_floor() and absf(offset.x) < 74.0 and absf(offset.y) < 5.0

func reset_stage() -> void:
	player.reset_rope_swing()
	for rope in ropes:
		rope.reset_rope()
	for enemy in enemies:
		enemy.reset_enemy()
	for lift in lifts:
		lift.reset_lift()

func _process(_delta: float) -> void:
	bell_prompt.visible = can_ring_bell()
	for i in range(ropes.size()):
		var prompt := rope_prompts[i]
		var rope := ropes[i]
		var on_rope := player.swing_rope == rope
		prompt.position.y = rope.position.y + (245.0 if on_rope else 355.0)
		prompt.visible = player.health > 0 and (on_rope or player.global_position.distance_to(prompt.global_position + Vector2(170, 130)) < 170.0)
		prompt.text = "A / D swing · Up / Down climb · Jump to release" if on_rope else "Jump toward the rope to grab"

func _build_rope(anchor: Vector2, takeoff_index: int, direction: float) -> void:
	var rope := CastleRope.new()
	rope.name = "CastleSwingRope"
	rope.position = anchor
	rope.crossing_direction = direction
	add_child(rope, true)
	ropes.append(rope)
	player.ropes.append(rope)
	var deck: Vector3 = LANDINGS[takeoff_index]
	var prompt := Label.new()
	prompt.position.x = deck.x + deck.z * 0.27 * direction - 170
	prompt.size = Vector2(340, 26)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 16)
	prompt.add_theme_color_override("font_color", Color("ffe3ac"))
	prompt.add_theme_constant_override("outline_size", 5)
	prompt.z_index = 3
	add_child(prompt)
	rope_prompts.append(prompt)

func _build_ledge(landing: Vector3) -> void:
	var ledge := _stone_body("CastleLanding", Vector2(landing.x, -landing.y + 10), Vector2(landing.z, 20), true)
	ledge.add_child(_stone_art(Vector2(-landing.z * 0.5, -10), landing.z, 54.0))
	for offset in [-0.34, 0.34]:
		var bracket := Sprite2D.new()
		bracket.texture = MASONRY
		bracket.centered = false
		bracket.region_enabled = true
		bracket.region_rect = Rect2(1485, 508, 46, 118)
		bracket.position = Vector2(landing.z * offset - 15, 29)
		bracket.scale = Vector2(0.7, 0.36)
		bracket.modulate = Color("9c8983")
		bracket.z_index = -1
		ledge.add_child(bracket)

func _stone_body(body_name: String, at: Vector2, size: Vector2, one_way := false) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = body_name
	body.position = at
	body.collision_mask = 0
	body.add_to_group("landing_stone")
	var bounds := RectangleShape2D.new()
	bounds.size = size
	var shape := CollisionShape2D.new()
	shape.shape = bounds
	shape.one_way_collision = one_way
	body.add_child(shape)
	add_child(body, true)
	return body

func _stone_art(at: Vector2, width: float, height: float) -> Node2D:
	var deck := Node2D.new()
	deck.position = at
	var tiles := ceili(width / 270.0)
	var tile_width := width / tiles
	for i in range(tiles):
		var tile := Sprite2D.new()
		tile.texture = MASONRY
		tile.centered = false
		tile.position.x = i * tile_width
		tile.region_enabled = true
		tile.region_rect = Rect2(780 + (i % 3) * 154, 628, minf(tile_width, 270), 85)
		tile.scale.y = height / 85.0
		tile.modulate = Color("b9a99c")
		deck.add_child(tile)
	return deck

func _build_lift(x: float, bottom: float, top: float) -> void:
	var lift := LIFT.new()
	lift.player = player
	lift.bottom = bottom
	lift.top = top
	lift.position = Vector2(x, bottom)
	add_child(lift, true)
	lifts.append(lift)

func _spawn_golem(landing: Vector3) -> void:
	var enemy := GOLEM.new()
	enemy.name = "CastleGolem"
	enemy.position = Vector2(landing.x, -landing.y)
	enemy.patrol_radius = landing.z * 0.5 - 35.0
	enemy.player = player
	enemy.defeated.connect(enemy_defeated.emit)
	add_child(enemy, true)
	enemies.append(enemy)

func _build_backdrop() -> void:
	var background := Node2D.new()
	background.name = "TowerBackdrop"
	background.z_index = -4
	add_child(background)
	var bounds := Rect2(0, -HEIGHT - 610, WIDTH, HEIGHT + 830)
	_add_block(background, bounds, Color("13141f"))
	var painting := Polygon2D.new()
	painting.texture = TOWER_PAINTING
	var left := -ENTRANCE_OVERLAP
	var top := bounds.position.y
	var bottom := bounds.end.y
	painting.polygon = PackedVector2Array([
		Vector2(left, top), Vector2(0, top), Vector2(WIDTH, top),
		bounds.end, Vector2(0, bottom), Vector2.ZERO, Vector2(left, 0)
	])
	painting.polygons = [PackedInt32Array([0, 1, 5, 6]), PackedInt32Array([1, 2, 3, 4])]
	var size := TOWER_PAINTING.get_size()
	var feather := size.x * ENTRANCE_OVERLAP / (WIDTH + ENTRANCE_OVERLAP)
	var floor_uv := size.y * -top / bounds.size.y
	painting.uv = PackedVector2Array([
		Vector2.ZERO, Vector2(feather, 0), Vector2(size.x, 0),
		size, Vector2(feather, size.y), Vector2(feather, floor_uv), Vector2(0, floor_uv)
	])
	var clear := Color(1, 1, 1, 0)
	painting.vertex_colors = PackedColorArray([clear, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, clear])
	painting.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background.add_child(painting)
	# Warm lamps draw the eye to each change of direction and both lift docks.
	for at in [Vector2(73, -155), Vector2(1190, -470), Vector2(210, -925), Vector2(250, -1260), Vector2(1290, -1655), Vector2(1290, -2030), BELL + Vector2(-100, -116), BELL + Vector2(100, -116)]:
		_add_lamp(background, at)

func _build_entrance() -> void:
	var arch := Node2D.new()
	arch.name = "CastleEntrance"
	arch.position.x = 31.0
	arch.z_index = 1
	add_child(arch)
	for side in [-1, 1]:
		var x: float = 112 * side - 22
		for row in range(4):
			var y := -48.0 * (row + 1)
			var block := Sprite2D.new()
			block.texture = MASONRY
			block.centered = false
			block.region_enabled = true
			block.region_rect = Rect2(1486, 530 + (row % 2) * 49, 44, 48)
			block.position = Vector2(x, y)
			block.modulate = Color("b7a296").lightened(row * 0.035)
			arch.add_child(block)
		_add_lamp(arch, Vector2(138 * side, -158))
	for i in range(9):
		var start := PI + i * PI / 9.0 + 0.012
		var end := PI + (i + 1) * PI / 9.0 - 0.012
		var center := Vector2(0, -191)
		var a := Vector2.from_angle(start)
		var b := Vector2.from_angle(end)
		var stone := Polygon2D.new()
		stone.polygon = PackedVector2Array([center + a * 91, center + a * 135, center + b * 135, center + b * 91])
		stone.texture = MASONRY
		var sample_x := 790.0 + (i % 3) * 47.0
		stone.uv = PackedVector2Array([Vector2(sample_x, 668), Vector2(sample_x, 628), Vector2(sample_x + 44, 628), Vector2(sample_x + 44, 668)])
		stone.color = Color("c6b2a4").lightened(0.13 if i == 4 else 0.0)
		arch.add_child(stone)

func _add_lamp(parent: Node2D, at: Vector2) -> void:
	var light := Sprite2D.new()
	light.texture = GLOW
	light.position = at
	light.scale = Vector2(1.0, 1.3)
	light.modulate = Color(0.93, 0.46, 0.20, 0.38)
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = blend
	parent.add_child(light)
	_add_block(parent, Rect2(at + Vector2(-10, 3), Vector2(20, 5)), Color("986344"))
	_add_block(parent, Rect2(at + Vector2(-3, -6), Vector2(6, 11)), Color("ffcf83"))

func _build_bell() -> void:
	var shrine := Node2D.new()
	shrine.name = "SummitBell"
	shrine.position = BELL
	add_child(shrine)
	var bell := Sprite2D.new()
	bell.texture = BELL_SHRINE
	bell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bell.scale = Vector2.ONE * (218.0 / BELL_SHRINE.get_height())
	bell.position.y = -109.0
	shrine.add_child(bell)
	bell_prompt = Label.new()
	bell_prompt.text = "E / RB  RING THE SUMMIT BELL"
	bell_prompt.position = Vector2(-180, -255)
	bell_prompt.size = Vector2(360, 28)
	bell_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bell_prompt.add_theme_font_size_override("font_size", 15)
	bell_prompt.add_theme_color_override("font_color", Color("ffe3ac"))
	bell_prompt.add_theme_constant_override("outline_size", 5)
	shrine.add_child(bell_prompt)
	bell_prompt.hide()

func _add_block(parent: Node2D, rect: Rect2, color: Color) -> void:
	var panel := Polygon2D.new()
	panel.position = rect.position
	panel.polygon = PackedVector2Array([Vector2.ZERO, Vector2(rect.size.x, 0), rect.size, Vector2(0, rect.size.y)])
	panel.color = color
	parent.add_child(panel)
