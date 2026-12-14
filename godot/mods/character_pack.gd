extends RefCounted

const MAX_HEADER := 65536
const MAX_IMAGE := 4 * 1024 * 1024
const MAX_BYTES := 4 + MAX_HEADER + MAX_IMAGE
const TEMPLATE := "res://generated/fighters/minren/"
const FORMAT := "bvn26.character.v1"

const FORMAT_V2 := "bvn26.character.v2"
const SUPERS := ["必杀", "上必杀", "超必杀"]

var data: Dictionary
var atlas: Texture2D
var error := ""


func load_example() -> bool:
	var path := "res://mods/naiwa/"
	if not _parse_header(FileAccess.get_file_as_string(path + "fighter.json")):
		return false
	atlas = load(path + "atlas.png")
	return atlas != null


func decode(bytes: PackedByteArray) -> bool:
	error = "Invalid package size"
	if bytes.size() < 4 or bytes.size() > MAX_BYTES:
		return false
	var length := bytes.decode_u32(0)
	if length > MAX_HEADER or bytes.size() < 4 + length + 33:
		return false
	if not _parse_header(bytes.slice(4, 4 + length).get_string_from_utf8()):
		return false
	var png := bytes.slice(4 + length)
	error = "Expected a PNG up to 2048 x 2048"
	if png.size() > MAX_IMAGE or png.slice(0, 16).hex_encode() != "89504e470d0a1a0a0000000d49484452":
		return false
	# Check big-endian IHDR dimensions before allowing the decoder to allocate.
	for offset in [16, 20]:
		var dimension := png.slice(offset, offset + 4).hex_encode().hex_to_int()
		if dimension < 4 or dimension > 2048:
			return false
	if data.format == FORMAT_V2:
		var width := png.slice(16, 20).hex_encode().hex_to_int()
		if width % 8 != 0 or png.slice(16, 20) != png.slice(20, 24):
			error = "Expected a square 8 x 8 atlas"
			return false
	var image := Image.new()
	if image.load_png_from_buffer(png) != OK:
		return false
	atlas = ImageTexture.create_from_image(image)
	error = ""
	return true


func _parse_header(source: String) -> bool:
	error = "Invalid character manifest"
	var json := JSON.new()
	if json.parse(source) != OK or not json.data is Dictionary:
		return false
	var spec: Dictionary = json.data
	if spec.get("format") not in [FORMAT, FORMAT_V2] or spec.get("template") != "minren":
		return false
	if not spec.get("id") is String or not spec.get("name") is String:
		return false
	if RegEx.create_from_string("^[a-z][a-z0-9_.-]{0,47}\\z").search(spec.id) == null:
		return false
	if spec.name.strip_edges().is_empty() or spec.name.length() > 16 or spec.name.contains("\n"):
		return false
	if not _integer(spec.get("size"), 32, 128):
		return false
	if not spec.get("poses") is Dictionary or not spec.poses.has("站立") or not spec.get("attacks") is Dictionary:
		return false
	var labels: Dictionary = {}
	for group: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(TEMPLATE + "fighter.json")).actions.values():
		labels.merge(group)
	var extended: bool = spec.format == FORMAT_V2
	if extended:
		if not _validate_visuals(spec):
			return false
	elif spec.has("overlays") or spec.has("portraits"):
		error = "Overlays and portraits require v2"
		return false
	for label in spec.poses:
		error = "Invalid pose: " + str(label).left(24)
		var cells: Variant = spec.poses[label]
		if not labels.has(label) or not cells is Array or cells.is_empty() or cells.size() > 64:
			return false
		for cell in cells:
			if not _integer(cell, 0, 63 if extended else 15):
				return false
	error = "Invalid character preset"
	if spec.get("style", "") not in ["", "naiwa"]:
		return false
	if typeof(spec.get("giant_hand", false)) != TYPE_BOOL or spec.get("cutin", "") not in ["", "naiwa"]:
		return false
	error = "Invalid laugh_actions"
	var laugh_actions: Variant = spec.get("laugh_actions", [])
	if not laugh_actions is Array or laugh_actions.size() > labels.size():
		return false
	for label in laugh_actions:
		if not label is String or not spec.poses.has(label):
			return false
	var allowed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEMPLATE + "combat.json")).attacks
	for key in spec.attacks:
		error = "Invalid attack: " + str(key).left(24)
		var attack: Variant = spec.attacks[key]
		if not allowed.has(key) or not attack is Dictionary:
			return false
		if not _integer(attack.get("damage"), 0, 500) or not _integer(attack.get("reach"), 0, 80):
			return false
		if attack.get("effect") not in ["spark", "ring", "beam", "none"]:
			return false
	data = spec
	error = ""
	return true


func _integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= low and value <= high and value == floor(value)


func _validate_visuals(spec: Dictionary) -> bool:
	error = "Use v1 for built-in character presets"
	for key in ["style", "cutin", "giant_hand", "laugh_actions"]:
		if spec.has(key):
			return false
	error = "Invalid portraits"
	var portraits: Variant = spec.get("portraits", {})
	if not portraits is Dictionary:
		return false
	for label in portraits:
		if label not in SUPERS or not _integer(portraits[label], 0, 63):
			return false
	error = "Invalid overlays"
	var overlays: Variant = spec.get("overlays", {})
	if not overlays is Dictionary:
		return false
	for label in overlays:
		error = "Invalid overlays: " + str(label).left(24)
		var tracks: Variant = overlays[label]
		if not spec.poses.has(label) or not tracks is Array or tracks.size() > 8:
			return false
		for track in tracks:
			if not track is Dictionary or not _integer(track.get("start"), 0, 600):
				return false
			if not _integer(track.get("step"), 1, 30) or not _integer(track.get("size"), 1, 256):
				return false
			for axis in ["x", "y"]:
				if not _integer(track.get(axis), -400, 400):
					return false
			var cells: Variant = track.get("cells")
			if not cells is Array or cells.is_empty() or cells.size() > 64:
				return false
			for cell in cells:
				if not _integer(cell, 0, 63):
					return false
	return true


func region(cell: int) -> Rect2:
	var grid := 8 if data.format == FORMAT_V2 else 4
	var size := atlas.get_size() / float(grid)
	return Rect2(Vector2(cell % grid, floori(cell / float(grid))) * size, size)


func portrait(label: String = "") -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = region(int(data.get("portraits", {}).get(label, data.poses["站立"][0])))
	texture.filter_clip = true
	return texture
