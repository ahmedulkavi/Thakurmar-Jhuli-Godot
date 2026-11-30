extends AnimatableBody2D
## A rope lift that departs on boarding and answers an occupied dock.

const DECK_WIDTH := 122.0
const SPEED := 190.0
const DOCK_REACH := 185.0
const SLOW_ZONE := 34.0
const REBOARD_DELAY := 0.08
var player: ForestPrince
var top: float
var bottom: float
var destination: float
var departure: float
var boarded := false
var time_off_deck := 0.0

func _ready() -> void:
	name = "RopeLift"
	destination = bottom
	departure = bottom
	collision_mask = 0
	add_to_group("landing_wood")
	var deck := RectangleShape2D.new()
	deck.size = Vector2(DECK_WIDTH, 16)
	var surface := CollisionShape2D.new()
	surface.shape = deck
	surface.position.y = 8
	surface.one_way_collision = true
	add_child(surface)

func reset_lift() -> void:
	destination = bottom
	departure = bottom
	boarded = false
	time_off_deck = 0.0
	# Move directly to the lower dock without imparting a ride velocity.
	sync_to_physics = false
	position.y = bottom
	sync_to_physics = true

func _physics_process(delta: float) -> void:
	if position.y != destination:
		var distance := minf(absf(position.y - departure), absf(position.y - destination))
		var speed := lerpf(SPEED * 0.4, SPEED, smoothstep(0.0, SLOW_ZONE, distance))
		position.y = move_toward(position.y, destination, speed * delta)
		queue_redraw()
		return
	if player.health <= 0 or player.is_resting:
		return
	var feet := player.global_position - global_position
	var other_dock := top if destination == bottom else bottom
	var riding := _player_is_riding()
	# Contact can flicker for a frame when the platform stops at a dock.
	time_off_deck = 0.0 if riding else time_off_deck + delta
	if time_off_deck >= REBOARD_DELAY:
		boarded = false
	if riding and not boarded:
		boarded = true
	elif not riding and player.is_on_floor() and absf(feet.x) < DOCK_REACH and absf(feet.y - (other_dock - position.y)) < 5.0:
		boarded = false
	else:
		return
	departure = position.y
	destination = other_dock

func _player_is_riding() -> bool:
	if not player.is_on_floor():
		return false
	for i in player.get_slide_collision_count():
		var contact := player.get_slide_collision(i)
		if contact.get_collider() == self and contact.get_normal().y < -0.7:
			return true
	return false

func _draw() -> void:
	var winch_y := top - position.y - 200
	for x in [-48.0, 48.0]:
		draw_line(Vector2(x, winch_y), Vector2(x, 7), Color("3b281f"), 5.0, true)
		draw_line(Vector2(x - 1, winch_y), Vector2(x - 1, 7), Color("a17b53"), 1.5, true)
	draw_rect(Rect2(-62, winch_y - 9, 124, 14), Color("5a3b31"))
	draw_rect(Rect2(-61, 0, DECK_WIDTH, 17), Color("6c4630"))
	draw_rect(Rect2(-61, 0, DECK_WIDTH, 4), Color("dcad76"))
	draw_rect(Rect2(-58, 17, 116, 5), Color("352c2a"))
	for x in [-49.0, -17.0, 17.0, 49.0]:
		draw_circle(Vector2(x, 10), 2.3, Color("c89b69"), true, -1.0, true)

