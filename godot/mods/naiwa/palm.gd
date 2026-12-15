extends RefCounted

const HAND := preload("res://mods/naiwa/hand.png")
enum Pose { THUMB, REACH, FIST, RELEASE }
# Anchor each drawing at the palm, not the texture centre. The wrist follows
# the same arc even when the extended thumb changes the visible silhouette.
const CENTERS := [Vector2(0.65, 0.67), Vector2(0.49, 0.59), Vector2(0.63, 0.53), Vector2(0.5, 0.54)]
const BODY := preload("res://mods/naiwa/brace.png")
enum Stance { REST, BRACE, DRIVE, CROUCH }
const SHOULDERS := [Vector2(2, -32), Vector2(0, -32), Vector2(8, -30), Vector2(8, -25)]
const SEAM := 0.18
const WRIST_TOP := [0.575, 0.575, 0.405, 0.407]
const WRIST_BOTTOM := [0.824, 0.824, 0.695, 0.695]


static func draw(canvas: Node2D, center: Vector2, width: float, pose: Pose, angle: float, stance: Stance) -> void:
	var cell := HAND.get_size() / 2
	var tile := Vector2(pose % 2, floori(pose / 2.0))
	var pivot: Vector2 = CENTERS[pose]
	var shoulder: Vector2 = SHOULDERS[stance]
	var top := Vector2(SEAM, WRIST_TOP[pose])
	var bottom := Vector2(SEAM, WRIST_BOTTOM[pose])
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
		canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, HAND)
		canvas.draw_line(points[0], a, Color("714413"), 0.9, true)
		canvas.draw_line(points[3], b, Color("563310"), 1.1, true)
	var cut := Vector2(SEAM - 0.01, 0)
	var size := Vector2.ONE - cut
	canvas.draw_set_transform(center, angle)
	canvas.draw_texture_rect_region(HAND, Rect2((cut - pivot) * width, size * width), Rect2((tile + cut) * cell, size * cell))
	canvas.draw_set_transform(Vector2.ZERO)
	# Each cell shares the same foot baseline and scale.
	var frame := BODY.get_size() / Vector2(4, 1)
	canvas.draw_texture_rect_region(BODY, Rect2(-29, -66, 57, 76), Rect2(Vector2(stance * frame.x, 0), frame))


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
