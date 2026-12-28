extends SceneTree

const LocalRoster := preload("res://mods/local_roster.gd")
const Pack := preload("res://mods/character_pack.gd")
const Custom := preload("res://mods/mod_fighter.gd")
const Impact := preload("res://mods/mod_impact.gd")


func _initialize() -> void:
	_run.call_deferred()


func _select_mods(menu: CharacterSelection, first: bool, second: bool) -> void:
	for step in 4:
		menu.repeats = [100, 100]
		menu.tick({"right": first}, {"right": second and step < 2})
	for step in 4:
		menu.repeats = [100, 100]
		menu.tick({"up": first}, {"up": second})


func _check_roster(picker, menu: CharacterSelection) -> void:
	var raw := FileAccess.get_file_as_bytes("res://../examples/starbot.bvnchar")
	assert(picker.import_bytes(raw))
	assert(not picker.import_bytes(raw))
	await process_frame
	await process_frame
	var star: Pack = picker.packs.back()
	assert(star.data.id == "demo.starbot" and menu.cards.size() == menu.available.fighters.size() + 3)
	assert(star.portrait("必杀").region == Rect2(0, 256, 128, 128))
	assert(star.portrait("上必杀").region.position.x == 128)
	var track: Dictionary = star.data.overlays["砍1"][0]
	for age in [3, 4, 5, 6, 7]:
		assert(Custom.overlay_cell(track, age) == [-1, 19, 20, 21, -1][age - 3])
	for bad in [{"portraits": {"必杀": 64}}, {"overlays": {"砍1": [null]}}, {"style": "naiwa"}]:
		var spec := star.data.duplicate(true)
		spec.merge(bad, true)
		assert(not Pack.new()._parse_header(JSON.stringify(spec)))
	var broken := star.data.duplicate(true)
	broken.overlays["砍1"][0].step = 0
	assert(not Pack.new()._parse_header(JSON.stringify(broken)))
	for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = menu._cards.back().position + Vector2(23, 23)
			event.button_index = button
			event.pressed = pressed
			root.push_input(event, true)
	assert(menu.mods == [star, star])
	menu.repeats = [100, 100]
	menu.tick({"down": true}, {"down": true})
	assert(menu.mods == [null, null])
	menu.reset(3)
	_select_mods(menu, true, true)
	assert(menu.mods == [picker.packs[0], picker.packs[1]])
	assert(menu._cursors[0].visible and menu._cursors[0].position == menu._cards[menu.selected[0]].position)
	menu.repeats = [100, 100]
	menu.tick({"left": true}, {"right": true})
	assert(menu.mods == [picker.packs[1], picker.packs[0]])
	menu.repeats = [100, 100]
	menu.tick({"down": true}, {"down": true})
	assert(menu.mods == [null, null])


func _check_custom_only(picker, menu: CharacterSelection, base_cards: Array) -> void:
	var raw := FileAccess.get_file_as_bytes("res://../examples/starbot.bvnchar")
	var pack_list := []
	assert(picker.capacity() == 8)
	for i in picker.capacity():
		var pack := Pack.new()
		assert(pack.decode(raw))
		pack.data.id = "user.custom%d" % i
		pack_list.append(pack)
	picker.activate(pack_list)
	assert(menu.cards.size() == 48)
	for index in 8:
		var card: Dictionary = menu.cards[40 + index]
		assert(card.grid[1] == 0 and card.pack == pack_list[index])
		if index > 0:
			assert(card.grid[0] < menu.cards[39 + index].grid[0])
	assert(menu.cards[40].grid[0] == 13)
	assert(menu.cards.slice(0, 40) == base_cards)
	var cells := {}
	for card in menu.cards:
		var cell := Vector2i(card.grid[0], card.grid[1])
		assert(not cells.has(cell))
		cells[cell] = true
	menu.pick_at(menu._cards.back().position + Vector2(23, 23), 0)
	assert(menu.mods[0] == pack_list.back())
	picker.activate([pack_list.back()])
	assert(menu.selected[0] == 40 and menu.mods[0] == pack_list.back())
	assert(menu.cards[40].id == "user.custom7")
	picker.activate([])
	assert(menu.cards == base_cards and menu.mods == [null, null])


func _check_local_modes(game, pack: Pack) -> void:
	var menu: CharacterSelection = game.character_selection
	for mode in [2, 4, 1]:
		game._goto_menu()
		game._goto_character_selection(mode)
		assert(LocalRoster.can_pick(game) and menu.can_edit_mods())
		assert(menu.cards.size() == 43)
		for phase in 2:
			assert(menu.phase == phase)
			for slot in (1 if mode == 1 else 2):
				assert(menu.enabled[slot])
				if phase == 0:
					menu.pick_at(menu._cards.back().position + Vector2(23, 23), slot)
					assert(menu.mods[slot] == pack)
				menu.pick_at(menu._cards[menu.selected[slot]].position + Vector2(23, 23), slot)
				assert(not menu.enabled[slot] and not menu.can_edit_mods())
				await create_timer(0.62).timeout
		if mode == 1:
			while is_instance_valid(game._pack_screen):
				await process_frame
			assert(game.naruto is Custom and game.naruto.pack == pack)
			game.arcade.stage += 1
			await game._start_arcade_stage()
			assert(not game.ichigo is Custom)
		else:
			assert(game.session.root_label == "地图")
			await game._on_map_confirmed(game.map_selection.selected_stage())
			assert(game.ichigo is Custom and game.ichigo.pack == pack)
		assert(game.naruto is Custom and game.naruto.pack == pack)
		for frame in 5:
			game._physics_process(1.0 / 30)
		print("LOCAL_MOD_MODE_OK ", mode)


func _check_portable_moves() -> void:
	# Reuse an unrelated v2 atlas with no sound, tether or external artwork.
	var raw := FileAccess.get_file_as_bytes("res://../examples/starbot.bvnchar")
	var start := 4 + raw.decode_u32(0)
	var png := raw.slice(start)
	var spec: Dictionary = JSON.parse_string(raw.slice(4, start).get_string_from_utf8())
	spec.merge({"grid": 8, "assets": [], "hits": {"k1": {"box": [0, -30, 80, 20]}},
		"moves": {"砍1": {"skip": [[1, 3]], "beam": {"hit": "k1", "origin": [4, -20], "color": "44ddff"}}}})
	spec.format = Pack.FORMAT_V3
	var header := JSON.stringify(spec).to_utf8_buffer()
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, header.size())
	bytes.append_array(header)
	bytes.resize(bytes.size() + 4)
	bytes.encode_u32(bytes.size() - 4, png.size())
	bytes.append_array(png)
	var pack := Pack.new()
	assert(pack.decode(bytes), pack.error)
	assert(pack.sounds.is_empty() and pack.textures.size() == 1)
	assert(pack.data.moves["砍1"].beam.hit == "k1")
	for bad in [{"hits": {"k1": {"window": ["招2", 9, 13]}}},
			{"hits": {"k1": {"window": ["砍1", 0, 4]}}},
			{"assets": ["../other.wav"]}, {"assets": ["script.gd"]},
			{"hits": {"k1": {"box": [0, -1, 0, 12]}}}, {"moves": {"砍1": {"skip": [[4, 2]]}}},
			{"moves": {"砍1": {"audio": [[0, "missing.wav"]]}}}, {"moves": {"砍1": {"script": "run"}}}]:
		var invalid := spec.duplicate(true)
		invalid.merge(bad, true)
		assert(not Pack.new()._parse_header(JSON.stringify(invalid)))


func _check_selection_snapshot(game, pack: Pack) -> void:
	var selected := [pack, null]
	var roster := LocalRoster.new(selected)
	selected[0] = null
	var ids := [pack.id, "一护"]
	assert(roster.resolve_labels(ids, game._selection_id_for_resource) == ["鸣人", "一护"])
	assert(ids[0] == pack.id and roster.portraits() == [pack.icon, null])
	assert(LocalRoster.can_pick(game))
	game.set_meta("online_modal_open", true)
	assert(not LocalRoster.can_pick(game))
	game.remove_meta("online_modal_open")
	game.input_recording_path = "user://sample.json"
	assert(not LocalRoster.available(game))
	game.input_recording_path = ""
	game.match_input.playback = true
	assert(not LocalRoster.available(game))
	game.match_input.playback = false


func _run() -> void:
	_check_portable_moves()
	var raw := FileAccess.get_file_as_bytes("res://mods/builtin/naiwa.bvnchar")
	var decoded := Pack.new()
	assert(decoded.decode(raw), decoded.error)
	assert(decoded.data.format == Pack.FORMAT_V3)
	assert(decoded.sounds.size() == 5 and decoded.textures.size() == 8)
	assert(not Pack.new().decode(raw.slice(0, raw.size() - 1)))
	assert(not Pack.new().decode(raw.slice(0, 20)))
	var invalid := raw.duplicate()
	invalid.encode_u32(4 + raw.decode_u32(0), 0xffffffff)
	assert(not Pack.new().decode(invalid))
	for bad in [{"style": "res://other.gd"}, {"cutin": "other"}, {"giant_hand": 1}, {"laugh_actions": ["missing"]}, {"poses": {"站立": [16]}}, {"id": "../bad"}, {"template": "user://evil"}, {"attacks": {"k1": {}}}]:
		var header := decoded.data.duplicate(true)
		header.merge(bad, true)
		assert(not Pack.new()._parse_header(JSON.stringify(header)))
	var surface := preload("res://render_surface.tscn").instantiate()
	root.add_child(surface)
	var game = surface.game
	game.set_physics_process(false)
	game._goto_character_selection(3)
	await process_frame
	await process_frame
	_check_selection_snapshot(game, decoded)
	var picker = surface.mod_picker
	assert(picker.visible and picker.packs.is_empty())
	var base_cards: Array = game.character_selection.cards.duplicate(true)
	_check_custom_only(picker, game.character_selection, base_cards)
	assert(picker.import_bytes(raw))
	assert(not picker.import_bytes(raw))
	var grid: CharacterSelection = game.character_selection
	assert(base_cards.size() == 40 and grid.available.helpers.size() == 26)
	assert(grid.cards.size() == base_cards.size() + 1)
	assert(grid.cards.slice(0, base_cards.size()) == base_cards)
	_select_mods(grid, true, false)
	assert(grid.mods[0] != null)
	var loaded: Array = picker.packs
	picker.activate([])
	assert(grid.cards == base_cards and grid.mods == [null, null])
	assert(grid.fighters == ["一护", "鸣人"])
	picker.activate(loaded)
	var header_size := raw.decode_u32(0)
	var alternate := decoded.data.duplicate(true)
	alternate.id = "example.other"
	alternate.hits.zh2.box = [7, -60, 210, 32]
	alternate.hits.zh2.window = ["招2", 12, 16]
	alternate.moves["招2"].skip = [[2, 7]]
	alternate.moves["招2"].audio = [[0, "power.wav"]]
	alternate.moves["招1"].grab.damage = [12, 41]
	var header_bytes := JSON.stringify(alternate).to_utf8_buffer()
	var other := raw.slice(0, 4)
	other.encode_u32(0, header_bytes.size())
	other.append_array(header_bytes)
	other.append_array(raw.slice(4 + header_size))
	assert(picker.import_bytes(other))
	await _check_roster(picker, game.character_selection)
	game._goto_character_selection(3)
	assert(picker.packs.back().data.id == "demo.starbot")
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = game.character_selection._cards[-3].position + Vector2(23, 23)
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click, true)
	assert(game.character_selection.mods[0] != null)
	var menu: CharacterSelection = game.character_selection
	menu.tick({"confirm": true}, {"confirm": true})
	await create_timer(0.65).timeout
	assert(menu.phase == 1)
	menu.tick({"confirm": true}, {"confirm": true})
	await create_timer(0.65).timeout
	assert(game.session.root_label == "地图")
	assert(game._pending_roster.portraits() == [picker.packs[0].icon, null])
	assert(not game.arm_input_recording("user://test.json").is_empty())
	await game._on_map_confirmed(game.map_selection.selected_stage())
	assert(game.naruto is Custom and not game.ichigo is Custom)
	for frame in 900:
		game._physics_process(1.0 / 30)
		await process_frame
		if not game.battle_intro.active:
			break
	assert(not game.battle_intro.active)
	var custom: Custom = game.naruto
	var original: FighterRuntime = game.ichigo
	assert(custom.action == "站立")
	assert(custom._combat.attacks.k1.damage == 38)
	var before: float = original.health
	custom.source_x = original.source_x - 44
	var key := InputEventKey.new()
	key.keycode = KEY_J
	key.physical_keycode = KEY_J
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	assert(custom.hit_effect_requested.is_connected(game._spawn_hit_effect))
	assert(not original.hit_effect_requested.is_connected(game._spawn_hit_effect))
	var impact_seen := false
	var hit := false
	for frame in 26:
		game._physics_process(1.0 / 30)
		await process_frame
		for fx in game.game_world.get_children():
			if fx is Impact:
				assert(fx.strike == "k1atm" and not fx._preview.visible)
				impact_seen = true
		if frame == 2:
			key.pressed = false
			Input.parse_input_event(key)
			Input.flush_buffered_events()
		if custom.current_source_frame() == 174:
			assert(custom.pose_cell() == 8)
			assert(custom.source_projectile_target_bounds("k1atm").size.x > custom.instance_global_bounds("k1atm").size.x)
			hit = true
	print("MOD_HIT ", hit, " hp=", original.health, " before=", before)
	assert(hit and impact_seen and original.health == before - 38)
	var native_cutins := {}
	for event in custom._combat.super_events:
		if event.has("face_label") and event.action not in custom.disabled_actions:
			native_cutins[event.action] = true
	assert(native_cutins.size() == 3)
	assert(custom.portraits.size() == native_cutins.size())
	assert(custom.portraits.has_all(native_cutins.keys()))
	var cells := {}
	for portrait in custom.portraits.values():
		var cell := [portrait.atlas, portrait.region] if portrait is AtlasTexture else [portrait]
		assert(not cells.has(cell))
		cells[cell] = true
	assert(game.ts_face.actors.face_p1 == custom)
	custom.source_x = original.source_x - 90
	var controls := {}
	for button in preload("res://keyboard_input_source.gd").BUTTONS:
		controls[button] = false
	var grab := controls.duplicate()
	grab.ranged = true
	var shape := Custom.Grab.new()
	shape.config = custom.moves["招1"].grab
	assert(shape.area(6).end.x < 80)
	assert(shape.area(12).end.x == 112)
	shape.free()
	game.diagnostic_input_provider = func(slot, _tick):
		return grab if slot == "p1" else controls
	var pulled := false
	for frame in 45:
		if frame == 5:
			grab.merge(controls, true)
		game._physics_process(1.0 / 30)
		await process_frame
		if custom.grab.holding:
			assert(custom.action == "招1")
			assert(custom.voice.stream == custom.pack.sounds["roll.wav"])
			pulled = pulled or original.source_x - custom.source_x < 60
	assert(pulled and not custom.grab.active and original.health == before - 38 - 112)
	for frame in 45:
		game._physics_process(1.0 / 30)
	for distance in [235, 150]:
		custom.source_x = 320
		original.source_x = 320 + distance
		grab.merge({"down": true, "ranged": true}, true)
		var hp := original.health
		var active_frames: Array[int] = []
		var recovered := -1
		for frame in 85:
			if frame == 5:
				grab.merge(controls, true)
			game._physics_process(1.0 / 30)
			if custom.source_projectile_target_bounds("zh2atm").has_area():
				active_frames.append(frame)
			if not active_frames.is_empty() and recovered < 0 and custom.action == "站立":
				recovered = frame
		assert(active_frames.size() == 4 and active_frames[0] <= 9)
		assert(recovered > active_frames.back() and recovered <= 25)
		assert(original.health == hp - (105 if distance == 150 else 0))
	for distance in [210, 76]:
		custom.energy = 300
		custom.source_x = 320
		original.source_x = 320 + distance
		grab.merge({"down": true, "special": true}, true)
		var landed := false
		var hp := original.health
		for frame in 155:
			if frame == 5:
				grab.merge(controls, true)
			game._physics_process(1.0 / 30)
			if custom.action == "超必杀2":
				var landing := custom.source_projectile_target_bounds("cbsatm")
				if custom.move_age() < 28:
					assert(not landing.has_area() and original.health == hp)
				if custom.move_age() == 28:
					landed = true
					assert(landing == custom.global_transform * Rect2(21, -60, 112, 60))
				assert(absf(custom.source_x - 320) < 1)
			assert(custom.action != "击飞")
		assert(landed and custom.action == "站立")
		assert(original.health == hp - (460 if distance == 76 else 0))
	game.diagnostic_input_provider = Callable()
	game._goto_character_selection(3)
	_select_mods(menu, false, true)
	game._on_characters_confirmed(["鸣人", "一护"], ["魂", "鼬"])
	assert(game.ichigo is Custom and game.ichigo.pack.data.id == "example.other")
	assert(game.naruto._combat.attacks.k1.damage != 38)
	assert(game.ichigo.hit_effect_requested.is_connected(game._spawn_hit_effect))
	assert(not game.naruto.hit_effect_requested.is_connected(game._spawn_hit_effect))
	assert(game.naruto._combat.attacks.sbs2.vertical_impulse == 1)
	assert(game.ichigo._combat.attacks.sbs2.vertical_impulse == 2)
	var variant: Custom = game.ichigo
	variant.start_action("招2")
	assert(variant.voice.stream == variant.pack.sounds["power.wav"])
	var origin := int(variant.action_range("招2").start_frame)
	variant.play_source_frame(origin + 2)
	variant.tick_mod()
	assert(variant.move_age() == 7)
	variant.play_source_frame(origin + 11)
	assert(not variant.source_projectile_target_bounds("zh2atm").has_area())
	variant.play_source_frame(origin + 12)
	assert(variant.source_projectile_target_bounds("zh2atm") == variant.global_transform * Rect2(7, -60, 210, 32))
	assert(variant.moves["招1"].grab.damage == [12.0, 41.0])
	game._goto_character_selection(3)
	_select_mods(menu, true, true)
	menu.repeats[1] = 100
	menu.tick({}, {"right": true})
	game._on_characters_confirmed(["鸣人", "一护"], ["魂", "鼬"])
	assert(game.naruto is Custom and game.ichigo is Custom)
	var right: Custom = game.ichigo
	assert(right.pack.data.id == "example.naiwa")
	for move in ["开场", "招1", "招2", "招3", "上必杀", "超必杀"]:
		right.start_action(move)
		assert(right.voice.stream == right.pack.sounds[right.moves[move].audio[0][1]])
		assert(right.last_sound_ids.is_empty() and right.last_nested_sound_ids.is_empty())
	assert(not right._start_sound_player({}, "blocked.mp3", true, "nested"))
	right.start_action("招2")
	for age in [10, 11, 14, 15]:
		right.play_source_frame(int(right.action_range("招2").start_frame) + age)
		var zone := right.source_projectile_target_bounds("zh2atm")
		assert(zone.has_area() == (age in [11, 14]))
		if zone.has_area():
			assert(zone == right.global_transform * Rect2(14, -52, 166, 25))
	right.start_action("上必杀")
	right.play_source_frame(696)
	assert(right.source_projectile_target_bounds("sbsatm") == right.global_transform * Rect2(14, -49, 294, 20))
	right.play_source_frame(721)
	assert(not right.source_projectile_target_bounds("sbsatm").has_area())

	for sample in [["砍1", 174, 8], ["砍技12", 291, 9], ["砍技2", 338, 10],
			["招1", 390, 0], ["招2", 429, 11], ["招3", 478, 13], ["必杀", 533, 8], ["必杀", 536, 13]]:
		right.start_action(sample[0])
		if sample[0] == "招3":
			assert(right.voice.playing)
		right.play_source_frame(sample[1])
		assert(right.pose_cell() == sample[2], str(sample))
		assert(game.naruto.action == "站立")
		await process_frame
	game.naruto.health -= 10
	assert(game.naruto.health != game.ichigo.health)
	game._replace_selected_actors(["鸣人", "一护"], ["魂", "鼬"])
	assert(game.ts_face.actors.is_empty())
	for fighter in [game.naruto, game.ichigo]:
		assert(not fighter is Custom)
		assert(fighter.hit_effect_requested.is_connected(game._spawn_hit_effect))
		assert(fighter.hit_effect_requested.get_connections().size() == 1)
	assert(game.naruto._combat.attacks.sbs2.vertical_impulse == 1)
	game._goto_character_selection(3)
	for slot in 2:
		menu.pick_at(menu._cards.back().position + Vector2(23, 23), slot)
	game._on_characters_confirmed(["鸣人", "一护"], ["魂", "鼬"])
	assert(game.naruto is Custom and game.ichigo is Custom)
	assert(game.naruto._combat.attacks.k1.damage == 25)
	assert(game.naruto.moves.is_empty() and game.naruto.grab == null)
	game.naruto.start_action("必杀")
	assert(game.naruto.super_portrait.region.position == Vector2(0, 256))
	game.naruto.start_action("砍1")
	game.naruto.play_source_frame(174)
	await process_frame
	assert(game.naruto.pose_cell() == 8)
	await _check_local_modes(game, picker.packs.back())
	game._goto_menu()
	for player in game.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await process_frame
	await process_frame
	surface.queue_free()
	await create_timer(0.35).timeout
	await process_frame
	print("CHARACTER_MOD_SMOKE_OK")
	quit()
