extends HBoxContainer

const CharacterPack := preload("res://mods/character_pack.gd")
const MAX_PACKS := 8
var game: Control
var packs: Array = []
var upload: Button
var dialog: FileDialog
var notice: Label


func _ready() -> void:
	visible = false
	if OS.has_feature("web"):
		add_child(preload("res://mods/web_mods.gd").new())
		set_process(false)
		return
	position = Vector2(6, 5)
	size = Vector2(118, 28)
	z_index = 300
	add_theme_constant_override("separation", 2)
	var font := OnlineUserTextFont.with_cjk_fallback(ThemeDB.fallback_font)
	upload = _button()
	upload.add_theme_font_override("font", font)
	upload.text = "+ 导入 .bvnchar"
	upload.size_flags_horizontal = Control.SIZE_FILL
	upload.custom_minimum_size.x = 118
	upload.pressed.connect(_choose_file)
	notice = Label.new()
	notice.position = Vector2(8, 36)
	notice.add_theme_font_override("font", font)
	notice.add_theme_color_override("font_outline_color", Color.BLACK)
	notice.add_theme_constant_override("outline_size", 4)
	notice.add_theme_font_size_override("font_size", 13)
	notice.top_level = true
	add_child(notice)


func _button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.add_theme_font_size_override("font_size", 14)
	add_child(button)
	return button


func _process(_delta: float) -> void:
	visible = is_instance_valid(game) and game.can_pick_mods()


func available_packs() -> Array:
	return packs if game.can_pick_mods() else []


func capacity() -> int:
	return mini(MAX_PACKS, game.character_selection.mod_slots().size())


func activate(active: Array) -> void:
	packs = active
	if game.can_pick_mods():
		game.character_selection.refresh_mods()


func pick_at(event: InputEventMouseButton) -> void:
	if game.presentation_only or game.get_meta("online_modal_open", false) or packs.is_empty() or not event.pressed or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if game.session.modo != 3 or game.match_input.playback or not game.input_recording_path.is_empty():
		return
	if game.session.root_label == "选人画面":
		var menu: CharacterSelection = game.character_selection
		var player := 1 if event.button_index == MOUSE_BUTTON_RIGHT or not menu.enabled[0] else 0
		menu.pick_at(event.position, player)
	elif game.session.root_label == "地图":
		var maps: MapSelection = game.map_selection
		if not maps.enabled:
			return
		var rect: Array = maps.spec.card_rect
		for index in maps.spec.cards.size():
			var card: Dictionary = maps.spec.cards[index]
			var origin := Vector2(card.position[0] + rect[0], card.position[1] + rect[1])
			if Rect2(origin, Vector2(rect[2], rect[3])).has_point(event.position):
				if maps.selected_index == index:
					maps.repeat_count = int(maps.spec.repeat_frames)
					maps.tick({"confirm": true})
				else:
					maps._select_grid(Vector2i(card.grid[0], card.grid[1]))
				return


func _choose_file() -> void:
	if dialog == null:
		dialog = FileDialog.new()
		dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		dialog.access = FileDialog.ACCESS_FILESYSTEM
		dialog.add_filter("*.bvnchar", "BVN character")
		dialog.file_selected.connect(_read_file)
		add_child(dialog)
	dialog.popup_centered_ratio(0.8)


func _read_file(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > CharacterPack.MAX_BYTES:
		notice.text = "无法读取文件或文件过大"
		return
	import_bytes(file.get_buffer(file.get_length()))


func import_bytes(bytes: PackedByteArray) -> bool:
	var pack := CharacterPack.new()
	if not pack.decode(bytes):
		notice.text = pack.error
		return false
	for existing in packs:
		if existing.data.id == pack.data.id:
			notice.text = "该角色已加载  " + pack.data.id
			return false
	if packs.size() >= capacity():
		notice.text = "角色数量已达上限，重启可清空导入记录"
		return false
	activate(packs + [pack])
	notice.text = "已导入 %s，左键选 P1，右键选 P2" % pack.data.id
	return true
