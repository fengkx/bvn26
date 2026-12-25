extends FighterRuntime

const CharacterPack := preload("res://mods/character_pack.gd")
const Grab := preload("res://mods/grab.gd")
const Effects := preload("res://mods/move_effects.gd")
const Impact := preload("res://mods/mod_impact.gd")
var grab: Grab
var portraits: Dictionary = {}
var super_portrait: Texture2D
var default_portrait: Texture2D
var pack: CharacterPack
var voice: AudioStreamPlayer
var caption_font: Font
var moves: Dictionary = {}
var hit_specs: Dictionary = {}


func _ready() -> void:
	moves = pack.data.get("moves", {})
	hit_specs = pack.data.get("hits", {})
	default_portrait = pack.portrait()
	super_portrait = default_portrait
	for label in CharacterPack.SUPERS:
		if pack.data.get("portraits", {}).has(label) or pack.data.get("cutins", {}).has(label):
			portraits[label] = pack.portrait(label)
	if not pack.sounds.is_empty():
		voice = AudioStreamPlayer.new()
		voice.volume_db = -4
		_sound_layer().add_child(voice)
	for move in moves.values():
		if move.has("text") and caption_font == null:
			caption_font = OnlineUserTextFont.with_cjk_fallback(ThemeDB.fallback_font)
		if move.has("grab") and grab == null:
			grab = Grab.new()
			grab.textures = pack.textures
			add_child(grab)
	super._ready()
	for key in pack.data.attacks:
		_combat.attacks[key].damage = pack.data.attacks[key].damage
	for key in hit_specs:
		if hit_specs[key].has("impulse"):
			_combat.attacks[key].horizontal_impulse = hit_specs[key].impulse[0]
			_combat.attacks[key].vertical_impulse = hit_specs[key].impulse[1]


func tick_mod() -> void:
	var move: Dictionary = moves.get(action, {})
	if timeline_playing and _game_running():
		for step in move.get("skip", []):
			if move_age() == step[0]:
				source_goto_frame(_action_start + int(step[1]), true)
				break
	if move.has("transition") and move_age() == move.transition[0]:
		goto_ai_label(move.transition[1], true)
	if grab != null:
		grab.tick(self, moves.get(action, {}))


func replaces_visual(service: String) -> bool:
	return pack.data.get("replace_effects", false) and service in ["showdow", "addChildXG", "frame_child_effect"]


func route_impact(clip: String, point: Vector2, side: int, receiver: FighterRuntime, spawn: Callable) -> void:
	var packet: Dictionary = receiver.pending_hit_diagnostic.get("attack", {})
	if not packet.has("mod_contact") or clip.begins_with("XG_fy") or clip.begins_with("XG_mffy"):
		spawn.call(clip, point, side)
		return
	var effect := Impact.new()
	effect.style = packet.mod_impact
	effect.color_hex = packet.mod_color
	effect.strike = packet.instance_name
	effect.direction = packet.mod_direction
	var sound_clip: String = {"XG_mfdj": "XG_qdj", "XG_kan": "XG_qdj", "XG_mfdjx": "XG_qdjx"}.get(clip, clip)
	spawn.call(sound_clip, packet.mod_contact, side, 0.0, effect)


func attack_contact(defender: FighterRuntime, source_receiver: bool = false) -> Dictionary:
	if moves.get(action, {}).has("grab"):
		return grab.contact(self, defender) if grab.label == action else {}
	return super.attack_contact(defender, source_receiver)


func apply_attack_contact(attack: Dictionary, defender: FighterRuntime) -> void:
	var spec: Dictionary = hit_specs.get(attack.instance_name.trim_suffix("atm"), {})
	if attack.instance_name == "throw" and grab != null:
		spec = grab.config
	var style: String = spec.get("impact", pack.data.get("impact", "none"))
	if style != "none":
		attack = attack.duplicate()
		var body := defender.instance_global_bounds("bdmn")
		var overlap := body.intersection(source_projectile_target_bounds(attack.instance_name))
		var hit := overlap.get_center() if overlap.has_area() else body.get_center()
		if style == "shock":
			hit.y = body.end.y
		attack.mod_contact = get_parent().to_local(hit)
		attack.mod_direction = facing
		attack.mod_impact = style
		attack.mod_color = spec.get("color", "64ff97" if style == "flash" else "ffaf26")
	super.apply_attack_contact(attack, defender)
	if grab != null and attack.instance_name == "grip":
		grab.catch_target(self, defender)


func source_projectile_target_bounds(source_name: String) -> Rect2:
	if source_name == "grip" and grab != null and grab.active:
		return global_transform * grab.area(grab.age)
	var bounds := super.source_projectile_target_bounds(source_name)
	if not bounds.has_area() or not source_name.ends_with("atm"):
		return bounds
	var key := source_name.trim_suffix("atm")
	var hit: Dictionary = hit_specs.get(key, {})
	if hit.get("disabled", false):
		return Rect2()
	if hit.has("window"):
		var window: Array = hit.window
		if action != window[0] or move_age() < window[1] or move_age() >= window[2]:
			return Rect2()
	if hit.has("box"):
		return global_transform * Effects.rect(hit.box)
	var reach := float(pack.data.attacks.get(key, {}).get("reach", 0)) * absf(global_scale.x)
	bounds.size.x += reach
	if facing < 0:
		bounds.position.x -= reach
	return bounds


func _start_sound_player(
	event: Dictionary, sound_file: String, use_source_volume: bool = true, event_identity: String = "root"
) -> bool:
	# Both nested clips and the controller can request audio outside the root timeline.
	if pack.data.get("mute_template", false):
		return false
	return super._start_sound_player(event, sound_file, use_source_volume, event_identity)


func _play_start_sounds() -> void:
	if action in CharacterPack.SUPERS:
		super_portrait = portraits.get(action, default_portrait)
	if not play_timeline_sounds or _sound_played_frame == _current_frame:
		return
	for cue in moves.get(action, {}).get("audio", []):
		if cue[0] == move_age():
			voice.stream = pack.sounds[cue[1]]
			voice.play()
	if pack.data.get("mute_template", false):
		_sound_played_frame = _current_frame
		last_sound_ids.clear()
		return
	super._play_start_sounds()


func materialize_display() -> void:
	# Keep the timeline and its callbacks alive without instantiating its artwork.
	queue_redraw()


func move_age() -> int:
	return _current_frame - _action_start


func pose_cell() -> int:
	var poses: Dictionary = pack.data.poses
	var cells: Array = poses.get(action, poses["站立"])
	var frames := maxi(1, _action_end - _action_start + 1)
	var phase := float(_current_frame - _action_start) / frames
	return int(cells[clampi(floori(phase * cells.size()), 0, cells.size() - 1)])


static func overlay_cell(track: Dictionary, age: int) -> int:
	var elapsed := age - int(track.start)
	if elapsed < 0:
		return -1
	var index := floori(elapsed / float(track.step))
	return int(track.cells[index]) if index < track.cells.size() else -1


func _draw() -> void:
	if grab != null and grab.visible and action == grab.label:
		return
	var move: Dictionary = moves.get(action, {})
	var extent := float(pack.data.size)
	if not move.has("sprite"):
		draw_texture_rect_region(pack.atlas, Rect2(-extent / 2, -extent, extent, extent), pack.region(pose_cell()))
	Effects.render(self, move, move_age())
	for track: Dictionary in pack.data.get("overlays", {}).get(action, []):
		var cell := overlay_cell(track, move_age())
		if cell >= 0:
			var size := Vector2.ONE * float(track.size)
			var center := Vector2(track.x, track.y)
			draw_texture_rect_region(pack.atlas, Rect2(center - size / 2, size), pack.region(cell))
	if move.has("text"):
		_draw_caption(extent, move.text)
	for instance in _ordered_attack_instances():
		var bounds := source_projectile_target_bounds(instance)
		if not bounds.has_area():
			continue
		if pack.data.get("replace_effects", false):
			if move.get("trace", true):
				Effects.trace(self, global_transform.affine_inverse() * bounds)
			continue
		var target := to_local(bounds.get_center())
		var spec: Dictionary = pack.data.attacks.get(instance.trim_suffix("atm"), {})
		var radius := clampf(bounds.size.x / 2, 6, 38)
		match spec.get("effect", "spark"):
			"beam":
				var eye := Vector2(extent * 0.24, -extent * 0.66)
				draw_line(eye, target, Color("6df035"), 5)
				draw_line(eye, target, Color.WHITE, 1.5)
				draw_circle(target, 6, Color("9aff41"))
			"ring":
				for ring in 3:
					draw_arc(target, radius + 7 * ring, 0, TAU, 40, Color(1, 0.75, 0.16, 1 - ring * 0.28), 2)
			"spark":
				for i in 8:
					var direction := Vector2.RIGHT.rotated(i * TAU / 8.0)
					draw_line(target + direction * 3, target + direction * radius, Color("ffcf38"), 2)


func _draw_caption(extent: float, caption: String) -> void:
	# Tie the ripples to the action clock so that hit stop freezes them too.
	var origin := Vector2(0, -extent * 0.65)
	for i in 3:
		var age := _current_frame - _action_start - i * 5
		if age < 0:
			continue
		var phase := (age % 18) / 18.0
		var gold := Color(1.0, 0.79, 0.19, 1.0 - phase)
		var point := origin + Vector2(0.58 + phase, -0.28 - 0.36 * i - 0.48 * phase) * extent
		draw_set_transform(point, 0.15 * facing, Vector2(facing, 1))
		draw_string_outline(caption_font, Vector2.ZERO, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0.23, 0.08, 0, gold.a))
		draw_string(caption_font, Vector2.ZERO, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, gold)
	draw_set_transform(Vector2.ZERO)
