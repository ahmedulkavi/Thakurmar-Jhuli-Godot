extends CharacterBody2D
## A stone sentinel that pursues on its landing and telegraphs a heavy slam.

signal defeated(at: Vector2, value: int)

const MAX_HEALTH := 6
const ESSENCE_VALUE := 40
const SLAM_DAMAGE := 32
const SLAM_REACH := 105.0
const WINDUP_TIME := 0.58
const RECOVERY_TIME := 0.78
const BREAK_TIME := 0.48
const GOLEM_ATLAS = preload("res://assets/castle-golem.png")
const WALK_ATLAS = preload("res://assets/castle-golem-walk.png")
const POSE_CELL := Vector2(724, 724)
const POSE_SCALE := 0.196
const POSE_ORIGINS := [Vector2(330, 708), Vector2(301, 708), Vector2(257, 709)]
const WALK_CELL := Vector2(543, 724)
const WALK_SCALE := 0.206
const WALK_ORIGINS := [Vector2(269, 666), Vector2(258, 671), Vector2(271, 666), Vector2(275, 670)]
const WALK_FRAME_DISTANCE := 11.0

var player: ForestPrince
var patrol_radius: float
var home: Vector2
var health := MAX_HEALTH
var state: StringName = &"idle"
var state_time := 0.0
var walk_distance := 0.0
var facing := -1.0
var hurt_time := 0.0

func _ready() -> void:
	home = position
	collision_layer = 4
	collision_mask = 1
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group("combat_targets")
	var body := CollisionShape2D.new()
	var bounds := RectangleShape2D.new()
	bounds.size = Vector2(68, 99)
	body.shape = bounds
	body.position.y = -bounds.size.y * 0.5
	add_child(body)

func _physics_process(delta: float) -> void:
	state_time += delta
	hurt_time = maxf(0.0, hurt_time - delta)
	if health <= 0:
		if state_time >= BREAK_TIME:
			hide()
		queue_redraw()
		return
	var offset := player.global_position - global_position
	velocity.y = minf(velocity.y + 1800.0 * delta, 1000.0)
	velocity.x = 0.0
	match state:
		&"windup":
			if state_time >= WINDUP_TIME:
				_set_state(&"recover")
				if absf(offset.y) < 48.0 and offset.x * facing >= -20.0 and absf(offset.x) <= SLAM_REACH:
					player.take_damage(SLAM_DAMAGE, global_position, self)
		&"recover":
			if state_time >= RECOVERY_TIME:
				_set_state(&"idle")
		_:
			_track_player(offset, delta)
	var before_x := position.x
	move_and_slide()
	walk_distance += absf(position.x - before_x)
	queue_redraw()

func _track_player(offset: Vector2, delta: float) -> void:
	if not is_on_floor():
		return
	var in_range := player.health > 0 and absf(offset.x) < 280.0 and absf(offset.y) < 62.0
	if in_range and absf(offset.x) < SLAM_REACH - 12.0 and absf(offset.y) < 48.0:
		if absf(offset.x) > 1.0:
			facing = signf(offset.x)
		_set_state(&"windup")
		return
	var target_x := clampf(position.x + offset.x, home.x - patrol_radius, home.x + patrol_radius) if in_range else home.x
	var step := target_x - position.x
	if absf(step) > 1.0:
		facing = signf(step)
		velocity.x = facing * minf(76.0, absf(step) / delta)

func _set_state(next: StringName) -> void:
	state = next
	state_time = 0.0

func take_damage(amount: int, _source: Vector2) -> void:
	if health <= 0 or amount <= 0 or get_tree().paused:
		return
	health = maxi(0, health - amount)
	hurt_time = 0.16
	if health == 0:
		_set_state(&"broken")
		velocity = Vector2.ZERO
		set_deferred("collision_layer", 0)
		defeated.emit(global_position + Vector2(0, -46), ESSENCE_VALUE)

func reset_enemy() -> void:
	position = home
	health = MAX_HEALTH
	velocity = Vector2.ZERO
	hurt_time = 0.0
	walk_distance = 0.0
	facing = -1.0
	_set_state(&"idle")
	set_deferred("collision_layer", 4)
	show()
	queue_redraw()

func _draw() -> void:
	var windup := smoothstep(0.0, WINDUP_TIME, state_time) if state == &"windup" else 0.0
	var impact := 1.0 - smoothstep(0.0, 0.42, state_time) if state == &"recover" else 0.0
	var crumble := clampf(state_time / BREAK_TIME, 0.0, 1.0) if health == 0 else 0.0
	var tint := Color(1.10, 1.08, 1.05).lerp(Color(1.45, 0.95, 0.72), maxf(windup * 0.45, hurt_time / 0.16))
	tint.a = 1.0 - crumble
	var pose := 1 if state == &"windup" and state_time >= 0.08 else 0
	if (state == &"recover" and state_time < 0.33) or health == 0:
		pose = 2
	var atlas := GOLEM_ATLAS
	var cell := POSE_CELL
	var origin: Vector2 = POSE_ORIGINS[pose]
	var frame := pose
	var scale_factor := Vector2(1.0 + crumble * 0.16, 1.0 - crumble * 0.65) * POSE_SCALE
	if pose == 0 and absf(velocity.x) > 1.0:
		atlas = WALK_ATLAS
		cell = WALK_CELL
		frame = int(walk_distance / WALK_FRAME_DISTANCE) % WALK_ORIGINS.size()
		origin = WALK_ORIGINS[frame]
		scale_factor = Vector2.ONE * WALK_SCALE
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	draw_texture_rect_region(
		atlas,
		Rect2(-origin * scale_factor, cell * scale_factor),
		Rect2(Vector2(frame * cell.x, 0), cell),
		tint
	)
	if impact > 0.0:
		for i in range(5):
			draw_circle(Vector2(53 + i * 10.0 + (1.0 - impact) * 14.0, -sin(i + 1.0) * 6.0 - (1.0 - impact) * 22.0), (2.5 + i % 2) * impact, Color(0.76, 0.61, 0.45, impact), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if health > 0 and health < MAX_HEALTH:
		var bar_y := -149.0 if pose == 1 else -129.0
		draw_rect(Rect2(-23, bar_y, 46, 5), Color("262025"))
		draw_rect(Rect2(-23, bar_y, 46.0 * health / MAX_HEALTH, 5), Color("c27053"))
