extends RefCounted

const Tether := preload("res://mods/tether.gd")
const GOLD := Color("ffc233")
const CREAM := Color("fff7ce")


static func rect(box: Array) -> Rect2:
	return Rect2(box[0], box[1], box[2], box[3])


static func render(body: Node2D, move: Dictionary, age: int) -> void:
	if move.has("sprite"):
		var sprite: Dictionary = move.sprite
		var sheet: Texture2D = body.pack.textures[sprite.image]
		var cell := sheet.get_size() / Vector2(sprite.columns, 1)
		var index := 0
		for key in sprite.keys:
			if age < key[0]:
				break
			index = int(key[1])
		body.draw_texture_rect_region(sheet, rect(sprite.rect), Rect2(Vector2(index * cell.x, 0), cell))
	if move.has("wave"):
		var wave: Array = move.wave
		var time := age + int(wave[0])
		for i in 4:
			var phase := fmod(time + i * 6, 24) / 24.0
			var radius: float = (wave[4] if time < wave[3] else wave[5]) * phase + 9
			var tint := GOLD if i % 2 else CREAM
			tint.a = 1 - phase
			body.draw_arc(Vector2(wave[1], wave[2]), radius, -0.82, 0.82, 28, tint, 6 * tint.a, true)
	if move.has("swing"):
		var angle := float(move.swing) * 0.8 * (age / 5.0 - 1)
		body.draw_arc(Vector2(0, -25), 31, angle - 0.65, angle + 0.65, 16, GOLD, 4, true)
	if move.has("beam"):
		var beam: Dictionary = move.beam
		if body.source_projectile_target_bounds(beam.hit + "atm").has_area():
			var hit: Dictionary = body.pack.data.hits[beam.hit]
			var elapsed := age - int(hit.get("window", ["", 0])[1])
			_beam(body, rect(hit.box), Vector2(beam.origin[0], beam.origin[1]), Color(beam.color), elapsed)
	if move.has("marker"):
		var marker: Dictionary = move.marker
		var active := false
		for id in marker.hits:
			if body.source_projectile_target_bounds(id + "atm").has_area():
				active = true
		if active or age <= marker.until:
			var area := rect(body.pack.data.hits[marker.hits[0]].box)
			var tint := Color(marker.color)
			Tether.marker(body, area, active, tint)
			_range_marks(body, area, tint, age, active)
	if move.has("shower"):
		var fx: Dictionary = move.shower
		_shower(body, age + int(fx.offset), fx, rect(body.pack.data.hits[fx.hit].box), body.pack.textures[fx.image])


static func _beam(body: Node2D, area: Rect2, eye: Vector2, green: Color, elapsed: int) -> void:
	var start := Vector2(area.position.x, area.get_center().y)
	var end := Vector2(area.end.x, start.y)
	var pulse := 1.0 if elapsed in [1, 2] else 0.72
	for i in range(5, 0, -1):
		var radius := area.size.y * 0.1 * i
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


static func _shower(body: Node2D, time: int, fx: Dictionary, area: Rect2, sheet: Texture2D) -> void:
	var active: bool = body.source_projectile_target_bounds(fx.hit + "atm").has_area()
	var impact := int(fx.impact)
	var front := int(fx.rows) - 1
	var cells := int(fx.columns * fx.lines)
	if time >= -23 and time <= impact + 3:
		Tether.marker(body, area, active, GOLD)
	# The far rows are still in the air when the front row hits. Use the
	# action clock so every tumble stops with the native impact freeze.
	var fade := 1.0 - smoothstep(impact + 3, fx.end, time)
	for row in int(fx.rows):
		var count := int(fx.count) - row
		for index in count:
			var seed := row * 7 + index * 3
			var lane := (index + 0.5) / count
			var x := area.position.x + lane * area.size.x
			var depth := float(row) / maxi(1, front) if front else 1.0
			var start := -50 + roundi(30 * depth) + (seed * 5) % 13
			if time < start:
				continue
			var t := clampf(float(time - start) / (impact - start), 0, 1)
			var size := lerpf(fx.size[0], fx.size[1], depth) * lerpf(0.52, 1.0, t)
			var height := 0.0
			if row < front:
				height = (front - row) * 39 + 16 + sin(seed * 1.8) * 17
				x += (lane - 0.5) * 106 - 31 + sin(seed * 1.2) * 15
			elif index == 1:
				size *= 1.48
			var y := lerpf(-float(fx.height) + sin(seed) * 17, -height - size * 0.45, t * lerpf(1.0, t, depth))
			x += (1 - t) * (sin(seed * 1.7) * 62 + (lane - 0.5) * 70)
			var spin := (time - start + seed) / 3.0
			var pose := floori(spin) % cells
			if row == front:
				pose = clampi(floori(t * cells + (index - 1) * (1 - t) * 3), 0, cells - 1)
			var tilt := sin(seed + t * 5) * 0.31
			var tint := Color.WHITE.lerp(Color("caddff"), (1 - depth) * 0.5)
			tint.a = fade * (0.65 + 0.35 * depth)
			_draw_particle(body, sheet, fx, Vector2(x, y), size, pose, tilt, tint)
	body.draw_set_transform(Vector2.ZERO)


static func _draw_particle(body: Node2D, sheet: Texture2D, fx: Dictionary, point: Vector2, extent: float, pose: int, tilt: float, tint: Color) -> void:
	var cell := sheet.get_size() / Vector2(fx.columns, fx.lines)
	var offset := Vector2(pose % int(fx.columns), floori(pose / float(fx.columns))) * cell
	var size := Vector2.ONE * extent
	body.draw_set_transform(point, tilt)
	body.draw_texture_rect_region(sheet, Rect2(-size * 0.5, size), Rect2(offset, cell).grow(-2), tint)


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
