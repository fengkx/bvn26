extends FighterRuntime

const CharacterPack := preload("res://mods/character_pack.gd")
const GiantHand := preload("res://mods/giant_hand.gd")
const Techniques := preload("res://mods/naiwa/techniques.gd")
const Voice := preload("res://mods/naiwa/voice.gd")
const Portraits := preload("res://mods/naiwa/portraits.gd")
var naiwa_style := false
var hand: GiantHand
var portraits: Dictionary = {}
var super_portrait: Texture2D
var pack: CharacterPack
var laugh_player: AudioStreamPlayer
var laugh_font: Font


func _ready() -> void:
	super_portrait = pack.portrait()
	if pack.data.get("cutin") == "naiwa":
		portraits = Portraits.create()
	elif pack.data.has("portraits"):
		for label in CharacterPack.SUPERS:
			portraits[label] = pack.portrait(label)
	naiwa_style = pack.data.get("style") == "naiwa"
	if naiwa_style or not pack.data.get("laugh_actions", []).is_empty():
		laugh_font = OnlineUserTextFont.with_cjk_fallback(ThemeDB.fallback_font)
		laugh_player = AudioStreamPlayer.new()
		laugh_player.stream = preload("res://mods/laugh.wav")
		laugh_player.volume_db = -4
		_sound_layer().add_child(laugh_player)
	if pack.data.get("giant_hand", false):
		hand = GiantHand.new()
		add_child(hand)
	super._ready()
	# _combat belongs to this fighter. Never patch the generated template on disk.
	for key in pack.data.attacks:
		_combat.attacks[key].damage = pack.data.attacks[key].damage
	if naiwa_style:
		_combat.attacks.sbs2.vertical_impulse = 2
		_combat.attacks.sbs2.horizontal_impulse = 14


func tick_mod() -> void:
	if naiwa_style:
		if timeline_playing and _game_running() and Techniques.QUICK_TRANSITIONS.has(action):
			var transitions: Dictionary = Techniques.QUICK_TRANSITIONS[action]
			var age := move_age()
			if transitions.has(age):
				source_goto_frame(_action_start + int(transitions[age]), true)
		# Keep the energy cost and banner, then bypass the template warps.
		if action == "超必杀" and move_age() == Techniques.DROP_START:
			goto_ai_label("超必杀2", true)
		elif action == "超必杀2" and move_age() == 36:
			goto_ai_label("站立", true)
	if hand != null:
		hand.tick(self)


func replaces_visual(service: String) -> bool:
	return naiwa_style and service in ["showdow", "addChildXG", "frame_child_effect"]


func route_impact(clip: String, point: Vector2, side: int, receiver: FighterRuntime, spawn: Callable) -> void:
	var packet: Dictionary = receiver.pending_hit_diagnostic.get("attack", {})
	if not packet.has("mod_contact") or clip.begins_with("XG_fy") or clip.begins_with("XG_mffy"):
		spawn.call(clip, point, side)
		return
	var effect := preload("res://mods/naiwa/impact.gd").new()
	effect.strike = packet.instance_name
	effect.direction = packet.mod_direction
	var sound_clip: String = {"XG_mfdj": "XG_qdj", "XG_kan": "XG_qdj", "XG_mfdjx": "XG_qdjx"}.get(clip, clip)
	spawn.call(sound_clip, packet.mod_contact, side, 0.0, effect)


func attack_contact(defender: FighterRuntime, source_receiver: bool = false) -> Dictionary:
	if hand != null and action == "招1":
		return hand.contact(self, defender)
	return super.attack_contact(defender, source_receiver)


func apply_attack_contact(attack: Dictionary, defender: FighterRuntime) -> void:
	if naiwa_style:
		attack = attack.duplicate()
		var body := defender.instance_global_bounds("bdmn")
		var overlap := body.intersection(source_projectile_target_bounds(attack.instance_name))
		var hit := overlap.get_center() if overlap.has_area() else body.get_center()
		if attack.instance_name == "cbsatm":
			hit.y = body.end.y
		attack.mod_contact = get_parent().to_local(hit)
		attack.mod_direction = facing
	super.apply_attack_contact(attack, defender)
	if hand != null and attack.instance_name == "grip":
		hand.catch_target(self, defender)


func source_projectile_target_bounds(source_name: String) -> Rect2:
	if hand != null and action == "招1" and source_name == "zh1atm":
		return Rect2()
	if naiwa_style:
		if source_name == "grip" and hand != null:
			return global_transform * GiantHand.palm_area(hand.age)
		if source_name == "zh2atm":
			var age := move_age()
			if action != "招2" or age < Techniques.GLANCE_START or age >= Techniques.GLANCE_END:
				return Rect2()
		if source_name in ["cbs1atm", "cbs2atm", "cbs3atm"]:
			return Rect2()
	var bounds := super.source_projectile_target_bounds(source_name)
	if bounds.has_area() and source_name.ends_with("atm"):
		if naiwa_style:
			var area := Techniques.hit_area(source_name)
			if area.has_area():
				return global_transform * area
		var spec: Dictionary = pack.data.attacks.get(source_name.trim_suffix("atm"), {})
		var reach := float(spec.get("reach", 0)) * absf(global_scale.x)
		bounds.size.x += reach
		if facing < 0:
			bounds.position.x -= reach
	return bounds


func _start_sound_player(
	event: Dictionary, sound_file: String, use_source_volume: bool = true, event_identity: String = "root"
) -> bool:
	# Both nested clips and the controller can request audio outside the root timeline.
	if naiwa_style:
		return false
	return super._start_sound_player(event, sound_file, use_source_volume, event_identity)


func _play_start_sounds() -> void:
	if portraits.has(action):
		super_portrait = portraits[action]
	if not play_timeline_sounds or _sound_played_frame == _current_frame:
		return
	if naiwa_style:
		_sound_played_frame = _current_frame
		last_sound_ids.clear()
		var clip := Voice.cue(action, move_age())
		if clip != null:
			laugh_player.stream = clip
			laugh_player.play()
		return
	if laugh_player != null and action in pack.data.get("laugh_actions", []) and move_age() == 0:
		if action != "超必杀2" or not laugh_player.playing:
			laugh_player.stream = Voice.ROAR if action in ["上必杀", "超必杀"] else Voice.LAUGH
			laugh_player.play()
	super._play_start_sounds()


func materialize_display() -> void:
	# Keep the timeline and its callbacks alive without instantiating its artwork.
	queue_redraw()


func move_age() -> int:
	return _current_frame - _action_start


func pose_cell() -> int:
	if hand != null and action == "招1":
		return 0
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
	if hand != null and hand.visible and action == "招1":
		return
	if naiwa_style and action in ["招2", "上必杀"]:
		Techniques.render(self, move_age())
		return
	var extent := float(pack.data.size)
	draw_texture_rect_region(pack.atlas, Rect2(-extent / 2, -extent, extent, extent), pack.region(pose_cell()))
	for track: Dictionary in pack.data.get("overlays", {}).get(action, []):
		var cell := overlay_cell(track, move_age())
		if cell >= 0:
			var size := Vector2.ONE * float(track.size)
			var center := Vector2(track.x, track.y)
			draw_texture_rect_region(pack.atlas, Rect2(center - size / 2, size), pack.region(cell))
	if laugh_player != null and action in pack.data.get("laugh_actions", []):
		_draw_laugh(extent)
	if naiwa_style:
		Techniques.render(self, move_age())
	for instance in _ordered_attack_instances():
		var bounds := source_projectile_target_bounds(instance)
		if not bounds.has_area():
			continue
		if naiwa_style:
			if action not in ["招2", "超必杀", "超必杀2", "上必杀"]:
				Techniques.trace(self, global_transform.affine_inverse() * bounds)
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


func _draw_laugh(extent: float) -> void:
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
		draw_string_outline(laugh_font, Vector2.ZERO, "哈", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0.23, 0.08, 0, gold.a))
		draw_string(laugh_font, Vector2.ZERO, "哈", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, gold)
	draw_set_transform(Vector2.ZERO)
