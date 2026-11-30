extends Node2D
## Small moving highlights follow the painted spout and pool.

var elapsed := 0.0
var murk := 0.0
var blood := 0.0

func set_corruption(progress: float) -> void:
	murk = smoothstep(0.06, 0.54, progress)
	blood = smoothstep(0.66, 0.96, progress)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	var stream_color := Color(0.68, 1.0, 0.97, 0.44).lerp(Color(0.48, 0.46, 0.25, 0.25), murk)
	stream_color = stream_color.lerp(Color(0.95, 0.10, 0.16, 0.57), blood)
	var ripple_color := Color(0.68, 1.0, 0.94, 0.48).lerp(Color(0.48, 0.46, 0.25, 0.22), murk)
	ripple_color = ripple_color.lerp(Color(0.89, 0.075, 0.13, 0.60), blood)
	# Narrow, staggered highlights travel down the painted stream.
	for i in range(5):
		var x := -2.7 + float(i) * 1.4
		var phase := fposmod(elapsed * (22.0 + i * 2.2) + i * 7.3, 28.0)
		var y := -104.0 + phase
		var end_y := minf(y + 3.5 + float(i % 2), -74.0)
		draw_line(Vector2(x, y), Vector2(x + 0.5, end_y), stream_color, 0.8, true)
	# Low, elliptical ripples spread out where the stream meets the water.
	for i in range(2):
		var progress := fposmod(elapsed * 0.48 + float(i) * 0.5, 1.0)
		var radius := 2.0 + progress * 16.0
		var points := PackedVector2Array()
		for j in range(33):
			var angle := TAU * float(j) / 32.0
			points.append(Vector2(cos(angle) * radius, -73.0 + sin(angle) * radius * 0.20))
		draw_polyline(points, Color(ripple_color, ripple_color.a * (1.0 - progress)), 0.8, true)
