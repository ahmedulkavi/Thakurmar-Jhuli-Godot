extends Node2D

signal enemy_defeated(at: Vector2, value: int)
signal naga_ring_collected

const CASTLE = preload("res://scripts/castle_stage.gd")
const CASTLE_DOOR := Vector2(CASTLE.START_X, CASTLE.FLOOR_Y) + CASTLE.BELL + Vector2.LEFT * 185.0
const EAST_DOOR := Vector2(15800, 380)
const SHRINE := Vector2(12850, 584)
const SHRINE_DECK := Vector3(SHRINE.x, SHRINE.y, 204)
const RING_DESCRIPTION := "Allows user to swim underwater"
const RING = preload("res://assets/naga-ring.png")
const LEDGE = preload("res://assets/ruins-ledge.png")
const ARCH = preload("res://assets/ruins-arch.png")
const DAIS = preload("res://assets/ruins-dais.png")
const AQUEDUCT = preload("res://assets/ruins-aqueduct.png")
const GLOW = preload("res://scenes/soft_glow.tres")
const BAT = preload("res://scripts/forest_bat.gd")

# Deck centers, walking heights, and widths, ordered from the forest to the castle.
const DECKS := [
	Vector3(9270, 520, 126), Vector3(9530, 472, 180), Vector3(9840, 420, 210),
	Vector3(10370, 210, 250), Vector3(10665, 295, 180), Vector3(10930, 385, 190),
	Vector3(11180, 450, 190), Vector3(11180, 170, 176),
	Vector3(11435, 221, 155), Vector3(11710, 335, 200),
	Vector3(12005, 250, 200), Vector3(12280, 187, 190),
	Vector3(12560, 245, 220), Vector3(12850, 320, 215),
	Vector3(13160, 233, 210), Vector3(13690, 23, 250), Vector3(13960, 179, 185),
	Vector3(14225, 245, 210), Vector3(14525, 324, 245),
	Vector3(14835, 258, 225), Vector3(15100, 325, 170),
	Vector3(15410, 410, 285), Vector3(EAST_DOOR.x, EAST_DOOR.y, 360),
]
const ROPE_APPROACHES := [2, 14]
const LADDER_APPROACH := 6
const SHRINE_APPROACH := 13

var player: ForestPrince
var enemies: Array[CharacterBody2D] = []
var ropes: Array[CastleRope] = []
var rope_prompts: Array[Label] = []
var ladder_prompts: Array[Label] = []
var castle_available := false
var shortcut_open := false
var has_naga_ring: bool:
	get:
		return player.has_naga_ring
var ring_display: Node2D
var east_gate: Node2D
var castle_gate: Node2D
var east_prompt: Label
var castle_prompt: Label
var ring_prompt: Label
var bank_prompt: Label
var clock := 0.0

func _ready() -> void:
	name = "RiverRuins"
	var widths := [1930.0, 2340.0, 2130.0]
	for i in range(widths.size()):
		var foot := Vector2(10415 + 2350 * i, 842 - (80 if i == 1 else 0))
		var arcade := _sprite(self, AQUEDUCT, foot, Vector2(widths[i], widths[i] * 0.48), -7)
		arcade.flip_h = i == 1
		arcade.modulate = Color("899c91") if i == 1 else Color("aebbb2")
	for i in range(DECKS.size()):
		var deck: Vector3 = DECKS[i]
		_build_deck(deck, i % 2 == 1)
	_build_deck(SHRINE_DECK, false)
	for index: int in ROPE_APPROACHES:
		var deck: Vector3 = DECKS[index]
		_build_rope(Vector2(deck.x + 160.0, deck.y - 505.0), Vector2(deck.x, deck.y))
	var ladder_base: Vector3 = DECKS[LADDER_APPROACH]
	var ladder_top: Vector3 = DECKS[LADDER_APPROACH + 1]
	_build_ladder(Vector2(ladder_top.x, ladder_top.y), ladder_base.y, false)
	_build_ladder(Vector2(SHRINE.x, DECKS[SHRINE_APPROACH].y), SHRINE.y, true)
	for at in [Vector2(9840, 420), Vector2(11435, 221), Vector2(12560, 245), Vector2(13960, 179), Vector2(15410, 410)]:
		var arch := _sprite(self, ARCH, at, Vector2(330, 322), -3)
		arch.modulate = Color("8faaa1")
	for at in [Vector2(11435, 131), Vector2(12820, 212), Vector2(14835, 158)]:
		var bat := BAT.new()
		bat.position = at
		bat.player = player
		bat.defeated.connect(enemy_defeated.emit)
		add_child(bat)
		enemies.append(bat)

	east_gate = _build_shortcut_door(EAST_DOOR)
	castle_gate = _build_shortcut_door(CASTLE_DOOR)
	east_prompt = _prompt(EAST_DOOR, "", 269)
	castle_prompt = _prompt(CASTLE_DOOR, "", 269)
	bank_prompt = _prompt(Vector2(9360, 650), "", 112)
	_set_shortcut_open(false)
	_build_shrine()

func _process(delta: float) -> void:
	east_prompt.visible = _near(EAST_DOOR)
	castle_prompt.visible = castle_available and _near(CASTLE_DOOR)
	ring_prompt.visible = _near(SHRINE)
	ring_prompt.text = "DEEP WATER  ·  WEST AT THE BANK" if has_naga_ring else "E / RB  TAKE NAGA RING"
	bank_prompt.visible = player.health > 0 and not player.in_water and player.position.x > 9215.0 and player.position.x < ForestPrince.SHALLOWS_START_X and player.position.y > 565.0
	bank_prompt.text = "RIVERBANK  ·  DEEP WATER" if has_naga_ring else "FIND THE NAGA RING IN THE RUINS"
	for i in range(ropes.size()):
		var prompt := rope_prompts[i]
		var approach: Vector3 = DECKS[ROPE_APPROACHES[i]]
		var on_rope := player.swing_rope == ropes[i]
		prompt.visible = player.health > 0 and (on_rope or _near(Vector2(approach.x, approach.y)))
		prompt.text = "A / D SWING · UP / DOWN CLIMB · JUMP TO RELEASE" if on_rope else "JUMP TOWARD THE ROPE"
	for prompt in ladder_prompts:
		prompt.visible = _near(prompt.position + Vector2(160.0, 160.0))
	if not has_naga_ring:
		ring_display.visible = player.position.y > SHRINE.y - 140.0 and absf(player.position.x - SHRINE.x) < 230.0
		clock += delta
		ring_display.position.y = sin(clock * 2.3) * 5.0

func try_interact() -> bool:
	if castle_available and _near(CASTLE_DOOR):
		if shortcut_open:
			_arrive(EAST_DOOR + Vector2.LEFT * 100.0)
		else:
			_set_shortcut_open(true)
	elif shortcut_open and _near(EAST_DOOR):
		_arrive(CASTLE_DOOR + Vector2.RIGHT * 86.0)
	elif not has_naga_ring and _near(SHRINE):
		player.has_naga_ring = true
		ring_display.hide()
		ring_prompt.hide()
		naga_ring_collected.emit()
	else:
		return false
	return true

func set_castle_available(available: bool) -> void:
	castle_available = available
	if not available:
		_set_shortcut_open(false)

func _set_shortcut_open(open: bool) -> void:
	shortcut_open = open
	east_gate.visible = not open
	castle_gate.visible = not open
	east_prompt.text = "E / RB  ENTER CASTLE" if open else "OPENS FROM THE CASTLE SIDE"
	castle_prompt.text = "E / RB  ENTER RUINS" if open else "E / RB  OPEN RUINS SHORTCUT"

func reset_pickup() -> void:
	player.has_naga_ring = false
	ring_display.hide()

func reset_ropes() -> void:
	for rope in ropes:
		rope.reset_rope()

func tracks_player() -> bool:
	return player.position.x >= DECKS[0].x and player.position.x <= EAST_DOOR.x + 220.0 and player.position.y < ForestPrince.WATERLINE_Y

func _arrive(at: Vector2) -> void:
	player.position = at
	player.velocity = Vector2.ZERO
	player.buffer_left = 0.0
	player.coyote_left = 0.0

func _near(at: Vector2) -> bool:
	var offset := player.position - at
	return player.health > 0 and player.is_on_floor() and not player.is_resting and absf(offset.x) < 72.0 and absf(offset.y) < 5.0

func _build_rope(anchor: Vector2, approach: Vector2) -> void:
	var rope := CastleRope.new()
	rope.name = "RuinsSwingRope"
	rope.position = anchor
	add_child(rope, true)
	ropes.append(rope)
	player.ropes.append(rope)
	rope_prompts.append(_prompt(approach + Vector2(65, 0), "", 180))

func _build_ladder(top: Vector2, bottom_y: float, descend: bool) -> void:
	var ladder := ForestLadder.new()
	ladder.position = top
	ladder.height = bottom_y - top.y
	ladder.permanent = true
	add_child(ladder)
	player.ladders.append(ladder)
	var prompt_at := top if descend else Vector2(top.x, bottom_y)
	var message := "S / DOWN  DESCEND" if descend else "W / UP  CLIMB"
	ladder_prompts.append(_prompt(prompt_at, message, 160))

func _build_deck(deck: Vector3, mirrored: bool) -> void:
	var body := StaticBody2D.new()
	body.name = "MossyLanding"
	body.position = Vector2(deck.x, deck.y)
	body.collision_mask = 0
	body.add_to_group("landing_stone")
	var bounds := RectangleShape2D.new()
	bounds.size = Vector2(deck.z, 20)
	var shape := CollisionShape2D.new()
	shape.shape = bounds
	shape.position.y = 10.0
	shape.one_way_collision = true
	body.add_child(shape)
	add_child(body, true)
	if body.position == SHRINE:
		_sprite(body, DAIS, Vector2(0, 108), Vector2(236, 113), 1)
	else:
		var art := _sprite(body, LEDGE, Vector2(0, deck.z * 0.283), Vector2(deck.z * 1.06, deck.z * 0.37), 1)
		art.flip_h = mirrored

func _build_shortcut_door(at: Vector2) -> Node2D:
	var recess := Polygon2D.new()
	recess.position = at
	recess.z_index = -2
	recess.color = Color("10211e")
	recess.polygon = PackedVector2Array([
		Vector2(-42, -6), Vector2(-42, -148), Vector2(-23, -177), Vector2(14, -209),
		Vector2(47, -180), Vector2(62, -147), Vector2(62, -6),
	])
	add_child(recess)
	var bars := Node2D.new()
	recess.add_child(bars)
	for x in [-28, -7, 14, 35, 56]:
		var bar := Line2D.new()
		bar.width = 5.0
		bar.default_color = Color("6f7560")
		bar.points = PackedVector2Array([Vector2(x, -175.0 + absf(x - 14) * 0.65), Vector2(x, -7)])
		bars.add_child(bar)
	var crossbar := Line2D.new()
	crossbar.width = 8.0
	crossbar.default_color = Color("777764")
	crossbar.points = PackedVector2Array([Vector2(-41, -87), Vector2(62, -87)])
	bars.add_child(crossbar)
	_sprite(self, ARCH, at, Vector2(260, 254), -1)
	return bars

func _build_shrine() -> void:
	var alcove := _sprite(self, ARCH, SHRINE + Vector2(0, 12), Vector2(456, 443), -2)
	alcove.modulate = Color("b5c5a2")
	ring_display = Node2D.new()
	ring_display.name = "NagaRing"
	add_child(ring_display)
	var aura := _sprite(ring_display, GLOW, SHRINE + Vector2(0, 69), Vector2(220, 220), 1)
	aura.modulate = Color(0.85, 0.97, 0.47, 0.45)
	_sprite(ring_display, RING, SHRINE + Vector2(0, -9), Vector2(47, 54), 3)
	ring_prompt = _prompt(SHRINE, "E / RB  TAKE NAGA RING", 149)

func _sprite(parent: Node2D, texture: Texture2D, foot: Vector2, extent: Vector2, layer: int) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = texture
	art.scale = extent / texture.get_size()
	art.position = foot - Vector2(0, extent.y * 0.5)
	art.z_index = layer
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(art)
	return art

func _prompt(at: Vector2, message: String, height: float) -> Label:
	var label := Label.new()
	label.text = message
	label.position = at - Vector2(160, height)
	label.size.x = 320.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("e3ebc4"))
	label.add_theme_color_override("font_outline_color", Color("142b26"))
	label.add_theme_constant_override("outline_size", 5)
	label.z_index = 6
	label.hide()
	add_child(label)
	return label
