extends Node

const Pack := preload("res://mods/character_pack.gd")
const BUILTIN_DIR := "res://mods/builtin/"
var bundled: Dictionary = {}

var picker
var window
var callback
var library: Dictionary = {}
var draft: Dictionary = {}
var editing := false
var last_state := ""
var last_phase := "initial"


func _ready() -> void:
	picker = get_parent()
	window = JavaScriptBridge.get_interface("window")
	callback = JavaScriptBridge.create_callback(_command)
	window.bvnModsRegister(callback, Pack.MAX_BYTES, picker.capacity())


func _exit_tree() -> void:
	if window != null:
		window.bvnModsRegister(null, 0, 0)
	callback = null


func _phase() -> String:
	var game = picker.game
	if not is_instance_valid(game) or not game.is_physics_processing() or game.match_input.playback \
			or not game.input_recording_path.is_empty() or game.get_meta("online_modal_open", false):
		return ""
	if game.session.root_label == "MENU" and game.title_menu.pending_item.is_empty():
		return "menu"
	if not game.local_mods_allowed():
		return ""
	if game.session.root_label == "选人画面":
		return "fighter" if game.character_selection.phase == 0 else "helper"
	if game.session.root_label == "地图":
		return "map"
	return ""


func _process(_delta: float) -> void:
	var phase := _phase()
	if phase == last_phase and phase in ["", "menu"]:
		return
	last_phase = phase
	var state := {"phase": phase}
	if phase == "fighter":
		state.enabled = picker.game.character_selection.enabled
		state.editable = picker.game.character_selection.can_edit_mods()
	var signature := JSON.stringify(state)
	if signature == last_state:
		return
	last_state = signature
	window.bvnModsState(signature)


func _describe(pack: Pack) -> Dictionary:
	var image := pack.atlas.get_image().get_region(Rect2i(pack.portrait().region))
	image.resize(96, 96, Image.INTERPOLATE_BILINEAR)
	return {"id": pack.data.id, "name": pack.data.name, "builtin": bundled.get(pack.data.id) == pack,
		"portrait": Marshalls.raw_to_base64(image.save_png_to_buffer())}


func _reply(error := "", data: Variant = null) -> void:
	window.bvnModsReply(error, JSON.stringify(data))


func _command(args: Array) -> void:
	if args.is_empty() or not args[0] is String:
		return
	var request = JSON.parse_string(args[0])
	if not request is Dictionary:
		return
	var phase := _phase()
	if request.get("action") == "cancel":
		editing = false
		draft.clear()
		_reply()
		return
	if phase != "menu" and (phase != "fighter" or not picker.game.character_selection.can_edit_mods()):
		_reply("请在主菜单或确认角色前管理 Mod")
		return
	if request.get("action") == "open":
		draft = library.duplicate()
		if bundled.is_empty() and DirAccess.dir_exists_absolute(BUILTIN_DIR):
			for file in DirAccess.get_files_at(BUILTIN_DIR):
				if file.ends_with(".bvnchar") and bundled.size() < picker.MAX_PACKS:
					var pack := Pack.new()
					if pack.decode(FileAccess.get_file_as_bytes(BUILTIN_DIR + file)):
						bundled[pack.data.id] = pack
		draft.merge(bundled)
		editing = true
		_reply("", draft.values().map(_describe))
		return
	if not editing:
		_reply("请重新打开角色 Mod")
		return
	match request.get("action"):
		"import":
			if args.size() != 2 or not JavaScriptBridge.is_js_buffer(args[1]):
				_reply("无法读取本地文件")
				return
			var pack := Pack.new()
			if not pack.decode(JavaScriptBridge.js_buffer_to_packed_byte_array(args[1])):
				_reply("角色包无效，请检查版本、配置和 PNG 图集")
			elif draft.has(pack.data.id) and draft[pack.data.id] != bundled.get(pack.data.id):
				_reply("已有相同 ID 的角色，请先移除旧版")
			elif not bundled.has(pack.data.id) and draft.size() - bundled.size() >= picker.MAX_PACKS:
				_reply("本地列表已满，请先移除一个角色")
			else:
				draft[pack.data.id] = pack
				_reply("", _describe(pack))
		"remove":
			var id = request.get("id")
			if bundled.has(id):
				draft[id] = bundled[id]
				_reply("", _describe(draft[id]))
			else:
				draft.erase(id)
				_reply()
		"apply":
			_apply(request)
		_:
			_reply("未知操作")


func _apply(request: Dictionary) -> void:
	var ids = request.get("ids")
	if not ids is Array or ids.size() > picker.capacity():
		_reply("最多同时加载 %d 个角色" % picker.capacity())
		return
	var active := []
	for id in ids:
		if not draft.has(id) or active.has(draft[id]):
			_reply("角色列表有变化，请重试")
			return
		active.append(draft[id])
	library = draft.duplicate()
	draft.clear()
	editing = false
	picker.activate(active)
	last_state = ""
	_reply()
