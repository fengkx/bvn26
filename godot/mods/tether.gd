extends RefCounted

enum Pose { READY, REACH, HOLD, RELEASE }
enum Stance { REST, BRACE, DRIVE, CROUCH }


static func draw(canvas: Node2D, art: Dictionary, textures: Dictionary, center: Vector2, width: float, pose: Pose, angle: float, stance: Stance) -> void:
	var tip: Texture2D = textures[art.tip]
	var base: Texture2D = textures[art.base]
	var seam: float = art.seam / 1000.0
	var cell := tip.get_size() / 2
	var tile := Vector2(pose % 2, floori(pose / 2.0))
	var pivot := Vector2(art.pivot[pose][0], art.pivot[pose][1]) / 1000.0
	var shoulder := Vector2(art.anchors[stance][0], art.anchors[stance][1])
	var top := Vector2(seam, art.edges[pose][0] / 1000.0)
	var bottom := Vector2(seam, art.edges[pose][1] / 1000.0)
	var a := center + ((top - pivot) * width).rotated(angle)
	var b := center + ((bottom - pivot) * width).rotated(angle)
	# Continue the wrist shading up to the far shoulder, behind the torso.
	var axis := (a + b) * 0.5 - shoulder
	if axis.x > 0:
		var normal := axis.normalized().orthogonal() * 5
		var inset := Vector2(0.07, 0)
		var points := PackedVector2Array([shoulder + normal, a, b, shoulder - normal])
		var uv := PackedVector2Array()
		for point in [top - inset, top, bottom, bottom - inset]:
			uv.append((tile + point) * 0.5)
		canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, tip)
		canvas.draw_line(points[0], a, Color("714413"), 0.9, true)
		canvas.draw_line(points[3], b, Color("563310"), 1.1, true)
	var cut := Vector2(seam - 0.01, 0)
	var size := Vector2.ONE - cut
	canvas.draw_set_transform(center, angle)
	canvas.draw_texture_rect_region(tip, Rect2((cut - pivot) * width, size * width), Rect2((tile + cut) * cell, size * cell))
	canvas.draw_set_transform(Vector2.ZERO)
	# Each cell shares the same foot baseline and scale.
	var frame := base.get_size() / Vector2(4, 1)
	canvas.draw_texture_rect_region(base, Rect2(art.rect[0], art.rect[1], art.rect[2], art.rect[3]), Rect2(Vector2(stance * frame.x, 0), frame))


static func marker(canvas: Node2D, area: Rect2, active: bool, color: Color) -> void:
	var a := Vector2(area.position.x, 0)
	var b := Vector2(area.end.x, 0)
	var tint := Color(color, 1.0 if active else 0.75)
	canvas.draw_line(a, b, Color("422110"), 3)
	canvas.draw_line(a, b, tint, 1.6)
	for side in [-1, 1]:
		var point := a if side < 0 else b
		var tip := Vector2(side * 4, 0)
		canvas.draw_colored_polygon(PackedVector2Array([point, point - tip + Vector2(0, -6), point + Vector2(0, -10)]), tint)
		if active:
			canvas.draw_line(point, point + Vector2(0, -13), Color.WHITE, 1.5)
