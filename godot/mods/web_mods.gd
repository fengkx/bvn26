extends Node

const Pack := preload("res://mods/character_pack.gd")
const BUILTIN := "example.naiwa"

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
	if game.session.modo != 3:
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
	var signature := JSON.stringify(state)
	if signature == last_state:
		return
	last_state = signature
	window.bvnModsState(signature)


func _describe(pack: Pack) -> Dictionary:
	var image := pack.atlas.get_image().get_region(Rect2i(pack.portrait().region))
	image.resize(96, 96, Image.INTERPOLATE_BILINEAR)
	return {"id": pack.data.id, "name": pack.data.name, "builtin": pack.data.id == BUILTIN,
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
	if phase != "menu" and (phase != "fighter" or picker.game.character_selection.enabled != [true, true]):
		_reply("请在主菜单或双方确认角色前管理 Mod")
		return
	if request.get("action") == "open":
		draft = library.duplicate()
		if not draft.has(BUILTIN):
			var example := Pack.new()
			if example.load_example():
				draft[BUILTIN] = example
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
			elif pack.data.id == BUILTIN or draft.has(pack.data.id):
				_reply("已有相同 ID 的角色，请先移除旧版")
			elif draft.size() > picker.MAX_PACKS:
				_reply("本地列表已满，请先移除一个角色")
			else:
				draft[pack.data.id] = pack
				_reply("", _describe(pack))
		"remove":
			if request.get("id") != BUILTIN:
				draft.erase(request.get("id"))
			_reply()
		"apply":
			_apply(request, phase)
		_:
			_reply("未知操作")


func _apply(request: Dictionary, phase: String) -> void:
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
	if phase == "menu" and request.get("enter") == true and not active.is_empty():
		picker.game._goto_character_selection(3)
	last_state = ""
	_reply()
