extends HitEffectRuntime

# Reuse the game's hit-stop clock and audio lifetime, never its magic-orb artwork.
var strike: String
var direction: int
var heavy := false


func configure(clip: String, point: Vector2, side: int, offset: float = 0.0) -> void:
	super.configure(clip, point, side, offset)
	_preview.visible = false
	scale.x = direction
	heavy = clip in ["XG_qdjx", "XG_mfdjx"]
	# Random placement would detach the impact from the contact point.
	_events = _events.filter(func(event): return event.op != "random_offset")


func advance_effect() -> void:
	super.advance_effect()
	queue_redraw()


func _draw() -> void:
	var t := (effect_frame - 1) / (13.0 if heavy else 6.0)
	if t >= 1:
		return
	if strike == "cbsatm":
		for i in 3:
			var radius := (35 + i * 18) * (1 + t)
			draw_arc(Vector2.ZERO, radius, PI, TAU, 36, Color(1, 0.55, 0.13, 1 - t), 4, true)
	var up := strike in ["kj21atm", "kj2atm", "zh3atm", "throw"]
	var down := strike in ["tzatm", "tkatm", "cbsatm"]
	if strike in ["zh2atm", "sbsatm", "sbs2atm"]:
		_gaze_hit(t)
		return
	var tint := Color("ffaf26")
	var power := 1.65 if heavy else 1.0
	for i in 7:
		var a := (i - 3) * 0.34
		var ray := Vector2.RIGHT.rotated(a - PI / 2 if up else a)
		if down:
			ray = Vector2.RIGHT.rotated(-0.18 - i * 0.46)
		var start := ray * (2 + t * 22) * power
		var end := ray * (14 + (i % 3) * 5 + t * 25) * power
		var edge := ray.orthogonal() * 2.8 * (1 - t)
		var color := Color(tint if i % 2 else Color("fff6cc"), 1 - t)
		draw_colored_polygon(PackedVector2Array([start + edge, end, start - edge]), color)
	if down:
		for side in [-1, 1]:
			draw_line(Vector2.ZERO, Vector2(side * (24 + 40 * t), 0), Color(tint, 1 - t), 3, true)


func _gaze_hit(t: float) -> void:
	var tint := Color("64ff97") if strike == "zh2atm" else Color("ccff77")
	var weight := 1.35 if heavy else 1.0
	var fade := 1 - t
	# A contact spark and an expanding shock on the defender, never on a miss.
	if t < 0.38:
		draw_circle(Vector2.ZERO, 8 * weight * (1 - t), Color(1, 1, 0.94, fade))
	for i in 8:
		var axis := Vector2.RIGHT.rotated(0.28 + i * TAU / 8)
		var root := axis * (3 + 14 * t) * weight
		var tip := axis * (14 + 10 * (i % 2) + 12 * t) * weight
		var wing := axis.orthogonal() * (3.2 * fade)
		draw_colored_polygon(PackedVector2Array([root - wing, tip, root + wing]), Color(tint, fade))
	if heavy:
		for side in [0.0, PI]:
			draw_arc(Vector2.ZERO, 12 + 35 * t, side - 1.04, side + 1.04, 24, Color(tint, fade), 3 * fade, true)
	for i in [-1, 0, 1]:
		var base := Vector2(7 * i, -16 - 5 * t)
		var tip := base + Vector2(7 * i, -11 - 6 * (1 - absi(i))) * (1 + t)
		draw_line(base, tip, Color(0.2, 0.08, 0, fade), 4, true)
		draw_line(base, tip, Color(1, 0.95, 0.64, fade), 2, true)
