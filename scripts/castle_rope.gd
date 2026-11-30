class_name CastleRope
extends Node2D
## Angle is measured from vertical, positive toward the right.

const TARGET_ARC := 1.18
const DRIVE := 9.0
const PIVOT_GRAVITY := 1800.0
const GRIP_OFFSET := Vector2(22, -133)
const CLIMB_SPEED := 135.0
const CLIMB_ACCELERATION := 700.0

var length := 320.0
var crossing_direction := 1.0
var angle := 0.0
var angular_speed := 0.0
var occupied := false
var grip_distance := 0.0
var climb_speed := 0.0

func _ready() -> void:
	z_index = 1

func _physics_process(delta: float) -> void:
	if not occupied and (absf(angle) > 0.001 or absf(angular_speed) > 0.001):
		advance(0.0, 3.4, delta)

func along_rope() -> Vector2:
	return Vector2(sin(angle), cos(angle))

func nearest_grip_distance(hand: Vector2) -> float:
	return clampf(to_local(hand).dot(along_rope()), 0.0, length)

func point_at(distance: float) -> Vector2:
	return to_global(along_rope() * distance)

func tangent() -> Vector2:
	return Vector2(cos(angle), -sin(angle))

func catch_rider(incoming: Vector2, distance: float) -> void:
	occupied = true
	grip_distance = distance
	climb_speed = 0.0
	angular_speed = clampf(incoming.dot(tangent()) / maxf(distance, 1.0), -2.6, 2.6)

func grip_velocity() -> Vector2:
	return tangent() * angular_speed * grip_distance + along_rope() * climb_speed

func climb(direction: float, delta: float) -> void:
	climb_speed = move_toward(climb_speed, direction * CLIMB_SPEED, CLIMB_ACCELERATION * delta)
	var next_distance := grip_distance + climb_speed * delta
	grip_distance = clampf(next_distance, 0.0, length)
	if next_distance != grip_distance:
		climb_speed = 0.0

func swing_arc() -> float:
	return lerpf(0.25, TARGET_ARC, clampf(grip_distance / length, 0.0, 1.0)) if occupied else TARGET_ARC

func advance(direction: float, damping: float, delta: float) -> void:
	var gravity := PIVOT_GRAVITY / length
	var target_arc := swing_arc()
	var height_scale := target_arc / TARGET_ARC
	var rider_damping := damping + (1.0 - height_scale) * 2.0
	# Ease off the pump once momentum can carry the rider to the crest.
	var energy_left := gravity * (cos(angle) - cos(target_arc)) - 0.5 * angular_speed * angular_speed
	var pump := direction * DRIVE * height_scale
	if direction * angular_speed >= 0.0:
		pump *= smoothstep(0.0, 1.1, energy_left)
	# Let gravity complete each turn, even with the stick held outward.
	pump *= 1.0 - smoothstep(target_arc * 0.46, target_arc, angle * signf(direction))
	if direction * angular_speed < 0.0 and direction * angle > 0.0:
		pump = 0.0
	angular_speed += (pump - sin(angle) * gravity - angular_speed * rider_damping) * delta
	angle += angular_speed * delta
	queue_redraw()

func reset_rope() -> void:
	occupied = false
	angle = 0.0
	angular_speed = 0.0
	grip_distance = 0.0
	climb_speed = 0.0
	queue_redraw()

func _draw() -> void:
	var end := along_rope() * length
	var side := tangent()
	var along := end.normalized()
	var wall := Vector2(-crossing_direction * 315.0, 0.0)
	var brace := Vector2(wall.x * 0.58, 0.0)
	draw_line(brace, wall + Vector2(0, -90), Color("382e2a"), 17.0, true)
	draw_line(brace, wall + Vector2(0, -90), Color("6c5440"), 5.0, true)
	draw_line(Vector2(-wall.x * 0.06, -8), wall + Vector2(0, -8), Color("3d3029"), 22.0, true)
	draw_line(Vector2(-wall.x * 0.06, -15), wall + Vector2(0, -15), Color("8a6d50"), 3.0, true)
	for bolt_x in [brace.x, wall.x * 0.89]:
		draw_circle(Vector2(bolt_x, -7), 3.5, Color("ac967d"), true, -1.0, true)
	draw_circle(Vector2.ZERO, 13.0, Color("342b2a"), true, -1.0, true)
	draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 24, Color("a58862"), 2.0, true)
	draw_line(Vector2.ZERO, end, Color("33241e"), 10.0, true)
	draw_line(Vector2.ZERO, end, Color("a27a50"), 6.0, true)
	for i in range(1, int(length / 8.0)):
		var band := along * (i * 8.0)
		draw_line(band - side * 3.0, band + side * 3.0 + along * 3.0, Color("cfac79"), 1.4, true)
	draw_circle(end, 9.0, Color("3e2b23"), true, -1.0, true)
	draw_arc(end, 6.0, 0.0, TAU, 16, Color("d9b787"), 2.5, true)
