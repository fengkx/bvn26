extends RefCounted

const Palm := preload("res://mods/naiwa/palm.gd")
const GOLD := Color("ffc233")
const CREAM := Color("fff7ce")
const LOOK := preload("res://mods/naiwa/glance.png")
# Action-local source frames. Skip idle poses only, keeping hit windows,
# movement controllers, energy changes and combo inputs on their source frames.
const QUICK_TRANSITIONS := {
	"砍1": {1: 2},
	"砍2": {1: 2},
	"砍3": {1: 3},
	"砍4": {1: 2},
	"砍技1": {3: 10},
	"砍技2": {1: 4},
	"跳招": {2: 5},
	"招1": {2: 4, 26: 30},
	"招2": {3: 8, 17: 28, 35: 44},
	"招3": {2: 4},
}
const GLANCE := Rect2(14, -52, 166, 25)
const GLANCE_START := 11
const GLANCE_END := 15
const STARE := Rect2(14, -49, 294, 20)
const TUMBLE := preload("res://mods/naiwa/tumble.png")
const LANDING := Rect2(21, -60, 112, 60)
const DROP_START := 80
const IMPACT := 28
const VOICE := Rect2(0, -72, 124, 72)


static func hit_area(instance: String) -> Rect2:
	match instance:
		"bs3atm", "bsatm":
			return VOICE
		"sbsatm", "sbs2atm":
			return STARE
		"zh2atm":
			return GLANCE
		"cbsatm":
			return LANDING
	return Rect2()


static func render(body: FighterRuntime, age: int) -> void:
	match body.action:
		"必杀", "必杀1":
			var time := age if body.action == "必杀" else age + 34
			for i in 4:
				var phase := fmod(time + i * 6, 24) / 24.0
				var radius := (22 if time < 25 else 109) * phase + 9
				var tint := GOLD if i % 2 else CREAM
				tint.a = 1 - phase
				body.draw_arc(Vector2(6, -32), radius, -0.82, 0.82, 28, tint, 6 * tint.a, true)
		"招2", "上必杀":
			_gaze(body, age, body.action == "上必杀")
		"超必杀", "超必杀2":
			_frog_rain(body, age)
		"砍1", "砍2", "砍3", "砍4":
			var arc := 0.8 if body.action in ["砍1", "砍3"] else -0.8
			var angle := arc * (age / 5.0 - 1)
			body.draw_arc(Vector2(0, -25), 31, angle - 0.65, angle + 0.65, 16, GOLD, 4, true)


static func look_frame(age: int, long_range: bool) -> int:
	# Turn away, hold the blank profile, then move just the pupil.
	var turn := 12 if long_range else 2
	var glance := 70 if long_range else 10
	var recover := 119 if long_range else 29
	if age < turn or age >= recover + 5:
		return 0
	if age < turn + 3 or age >= recover + 2:
		return 1
	if age < glance or age >= recover:
		return 2
	return 3


static func _gaze(body: FighterRuntime, age: int, long_range: bool) -> void:
	var cell := LOOK.get_size() / Vector2(4, 1)
	var frame := look_frame(age, long_range)
	var size := cell * (66.0 / cell.y)
	var dst := Rect2(Vector2(-size.x * 0.5, -58), size)
	body.draw_texture_rect_region(LOOK, dst, Rect2(Vector2(frame * cell.x, 0), cell))
	if not long_range:
		if body.source_projectile_target_bounds("zh2atm").has_area():
			_glance_laser(body, age)
		return
	var active := body.source_projectile_target_bounds("sbsatm").has_area() or body.source_projectile_target_bounds("sbs2atm").has_area()
	if active or age <= 84:
		var tint := Color("d9ea72")
		Palm.marker(body, STARE, active, tint)
		_range_marks(body, STARE, tint, age, active)


static func _glance_laser(body: FighterRuntime, age: int) -> void:
	# The fourth pose's pupil sits slightly above the centre of the hit band.
	var eye := Vector2(0.4, -43.7)
	var start := Vector2(GLANCE.position.x, GLANCE.get_center().y)
	var end := Vector2(GLANCE.end.x, start.y)
	var pulse := 1.0 if age in [12, 13] else 0.72
	var green := Color("22ff74")
	for i in range(5, 0, -1):
		var radius := GLANCE.size.y * 0.1 * i
		var edge := Vector2.DOWN * radius
		var tint := Color(green, pulse * (0.74 if i == 1 else 0.48 / i))
		body.draw_colored_polygon(PackedVector2Array([
			eye, start - edge, end - edge - Vector2(7, 0), end,
			end + edge - Vector2(7, 0), start + edge,
		]), tint)
		body.draw_circle(eye, radius * 0.8, tint, true, -1, true)
	var core := Color("efffff")
	body.draw_line(eye, end, green, 3.4 * pulse, true)
	body.draw_line(eye, end, core, 1.5 * pulse, true)
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		var ray: Vector2 = axis * pulse * 3.7
		body.draw_line(eye - ray, eye + ray, core, 1, true)


static func _range_marks(body: FighterRuntime, area: Rect2, tint: Color, age: int, active: bool) -> void:
	# The marks sit on the actual top and bottom edges. Keep a gap between
	# them and the pupil, even on the first frame of the turn.
	var strength := 1.0 if active else 0.55 + 0.13 * sin(age * 0.28)
	body.draw_rect(area, Color(tint, 0.18 if active else 0.045))
	for corner in [area.position, Vector2(area.end.x, area.position.y), Vector2(area.position.x, area.end.y), area.end]:
		var inward: Vector2 = (area.get_center() - corner).sign()
		var points := PackedVector2Array([corner + Vector2(9 * inward.x, 0), corner, corner + Vector2(0, 5 * inward.y)])
		body.draw_polyline(points, Color(0.14, 0.08, 0.02, strength), 3.5, true)
		body.draw_polyline(points, Color(CREAM if active else tint, strength), 1.8, true)
	var count := maxi(3, roundi(area.size.x / 24))
	for i in range(1, count):
		var x := area.position.x + area.size.x * i / count
		for y in [area.position.y, area.end.y]:
			var length := 3.5 if active else 1.0
			body.draw_line(Vector2(x - length, y), Vector2(x + length, y), Color(tint, strength), 1.6)


static func _frog_rain(body: FighterRuntime, age: int) -> void:
	var time := age - DROP_START if body.action == "超必杀" else age
	var active := body.source_projectile_target_bounds("cbsatm").has_area()
	if time >= -23 and time <= IMPACT + 3:
		Palm.marker(body, LANDING, active, GOLD)
	# The far rows are still in the air when the front row hits. Use the
	# action clock so every tumble stops with the native impact freeze.
	var fade := 1.0 - smoothstep(IMPACT + 3, 36, time)
	for row in 4:
		var count := 6 - row
		for index in count:
			var seed := row * 7 + index * 3
			var lane := (index + 0.5) / count
			var x := LANDING.position.x + lane * LANDING.size.x
			var depth := row / 3.0
			var start := -50 + 10 * row + (seed * 5) % 13
			if time < start:
				continue
			var t := clampf(float(time - start) / (IMPACT - start), 0, 1)
			var size := lerpf(19, 47, depth) * lerpf(0.52, 1.0, t)
			var height := 0.0
			if row < 3:
				height = (3 - row) * 39 + 16 + sin(seed * 1.8) * 17
				x += (lane - 0.5) * 106 - 31 + sin(seed * 1.2) * 15
			elif index == 1:
				size *= 1.48
			var y := lerpf(-213 + sin(seed) * 17, -height - size * 0.45, t * lerpf(1.0, t, depth))
			x += (1 - t) * (sin(seed * 1.7) * 62 + (lane - 0.5) * 70)
			var spin := (time - start + seed) / 3.0
			var pose := floori(spin) % 8
			if row == 3:
				pose = clampi(floori(t * 8 + (index - 1) * (1 - t) * 3), 0, 7)
			var tilt := sin(seed + t * 5) * 0.31
			var tint := Color.WHITE.lerp(Color("caddff"), (1 - depth) * 0.5)
			tint.a = fade * (0.65 + 0.35 * depth)
			_draw_tumble(body, Vector2(x, y), size, pose, tilt, tint)
	body.draw_set_transform(Vector2.ZERO)


static func _draw_tumble(body: FighterRuntime, point: Vector2, extent: float, pose: int, tilt: float, tint: Color) -> void:
	var cell := TUMBLE.get_size() / Vector2(4, 2)
	var offset := Vector2(pose % 4, floori(pose / 4.0)) * cell
	var size := Vector2.ONE * extent
	body.draw_set_transform(point, tilt)
	body.draw_texture_rect_region(TUMBLE, Rect2(-size * 0.5, size), Rect2(offset, cell).grow(-2), tint)


static func trace(body: FighterRuntime, area: Rect2) -> void:
	# Use the actual active bounds, including mirrored reach and moving attacks.
	var edge := Vector2(area.end.x - 2, area.get_center().y)
	var radius := area.size.y * 0.5
	var curve := PackedVector2Array()
	for i in 13:
		var t := i / 6.0 - 1
		curve.append(edge + Vector2(-t * t * minf(14, area.size.x * 0.45), t * radius))
	body.draw_polyline(curve, GOLD, 3, true)
	body.draw_polyline(curve, CREAM, 1, true)
