extends RefCounted

const Custom := preload("res://mods/mod_fighter.gd")
const Banner := preload("res://mods/super_banner.gd")

# Freeze both slots before asynchronous downloads. Arcade reuses the same
# selection across stages, while direct and diagnostic spawns default to stock.
var _packs: Array


func _init(selected: Array = [null, null]) -> void:
	_packs = selected.duplicate()


static func available(game: Control) -> bool:
	return not game.presentation_only and game.input_recording_path.is_empty() \
		and not game.match_input.playback and not game.get_meta("online_modal_open", false)


static func local_mode(game: Control) -> bool:
	return available(game) and game.session.modo in [1, 2, 3, 4]


static func can_pick(game: Control) -> bool:
	return local_mode(game) and game.session.root_label == "选人画面" and game.character_selection.phase == 0


func resolve_labels(selected: Array, lookup: Callable) -> Array:
	var labels := selected.duplicate()
	for i in 2:
		if _packs[i] != null:
			labels[i] = lookup.call("fighters", _packs[i].data.template)
	return labels


func portraits() -> Array:
	return _packs.map(func(pack): return pack.icon if pack != null else null)


func create_fighter(slot: int) -> FighterRuntime:
	if _packs[slot] == null:
		return FighterRuntime.new()
	var fighter := Custom.new()
	fighter.pack = _packs[slot]
	return fighter


static func bind_battle(fighters: Array[FighterRuntime], hud: HealthHud, banner: Banner, spawn: Callable) -> void:
	banner.actors.clear()
	for i in 2:
		var receiver := fighters[1 - i]
		var attacker := fighters[i]
		# The victim emits the signal, but the attacker supplies the impact.
		if attacker is Custom:
			receiver.hit_effect_requested.connect(attacker.route_impact.bind(receiver, spawn))
			hud.portrait_textures[i] = attacker.default_portrait
			banner.actors["face_p%d" % (i + 1)] = attacker
		else:
			receiver.hit_effect_requested.connect(spawn)


static func is_custom(actor: FighterRuntime) -> bool:
	return actor is Custom


static func has_custom_fighter(first: FighterRuntime, second: FighterRuntime) -> bool:
	return first is Custom or second is Custom


static func replaces_visual(actor: FighterRuntime, service: String) -> bool:
	return actor is Custom and actor.replaces_visual(service)


static func after_callbacks(fighters: Array) -> void:
	for actor in fighters:
		if actor is Custom:
			actor.tick_mod()
