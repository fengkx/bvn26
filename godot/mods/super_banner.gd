extends TimelinePreview

var actors: Dictionary = {}
var _slot := ""


func _render_placement(
	placement: Dictionary, parent_transform: Transform2D, parent_alpha: float,
	parent_depth: int, timeline_frame: int, clip_age: int = 0,
	parent_rgb_mul: Color = Color.WHITE, parent_rgb_add: Color = Color(0, 0, 0, 0),
	clip_masks: Array = [], inherited_blend: int = 1, visual_clip: Dictionary = {},
	direct_to_stage: bool = true
) -> void:
	var key := str(placement.get("name", ""))
	if key == "face" and actors.has(_slot):
		# Keep the original slot's motion, mirror and lifetime, including the empty idle frame.
		var sprite := Sprite2D.new()
		sprite.texture = actors[_slot].super_portrait
		sprite.transform = parent_transform * _placement_transform(placement)
		sprite.scale *= 90.0 / sprite.texture.get_height()
		sprite.modulate.a = parent_alpha
		add_child(sprite)
		return
	var previous := _slot
	if key in ["face_p1", "face_p2"]:
		_slot = key
	super._render_placement(placement, parent_transform, parent_alpha, parent_depth,
			timeline_frame, clip_age, parent_rgb_mul, parent_rgb_add,
			clip_masks, inherited_blend, visual_clip, direct_to_stage)
	_slot = previous
