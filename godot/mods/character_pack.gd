extends RefCounted

const MAX_HEADER := 65536
const MAX_IMAGE := 4 * 1024 * 1024
const MAX_BYTES := 16 * 1024 * 1024
const MAX_PIXELS := 14 * 1024 * 1024
const MoveValidator := preload("res://mods/move_validator.gd")
static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://mods/template.json"))
const FORMAT := "bvn26.character.v1"

const FORMAT_V2 := "bvn26.character.v2"
const FORMAT_V3 := "bvn26.character.v3"
const SUPERS := ["必杀", "上必杀", "超必杀"]

var data: Dictionary
var id: String:
	get: return data.id
var display_name: String:
	get: return data.name
var icon: AtlasTexture
var atlas: Texture2D
var error := ""
var textures: Dictionary = {}
var sounds: Dictionary = {}
var _pixels := 0


func decode(bytes: PackedByteArray) -> bool:
	error = "Invalid package size"
	if bytes.size() < 4 or bytes.size() > MAX_BYTES:
		return false
	var length := bytes.decode_u32(0)
	var cursor := 4 + length
	if length > MAX_HEADER or bytes.size() < cursor + 33:
		return false
	if not _parse_header(bytes.slice(4, cursor).get_string_from_utf8()):
		return false
	textures.clear()
	sounds.clear()
	_pixels = 0
	if data.format != FORMAT_V3:
		atlas = _image(bytes.slice(cursor), true)
		if atlas == null:
			return false
	else:
		# Each entry is length-delimited. Names are lookup keys, never paths.
		for key in ["atlas.png"] + data.assets:
			error = "Invalid asset: " + key
			if cursor + 4 > bytes.size():
				return false
			var size := bytes.decode_u32(cursor)
			cursor += 4
			if size < 1 or size > MAX_IMAGE or cursor + size > bytes.size():
				return false
			var payload := bytes.slice(cursor, cursor + size)
			cursor += size
			if key.ends_with(".png"):
				var texture := _image(payload, key == "atlas.png")
				if texture == null:
					return false
				textures[key] = texture
			else:
				if size % 2 != 0 or size > 44100 * 10:
					return false
				var clip := AudioStreamWAV.new()
				clip.format = AudioStreamWAV.FORMAT_16_BITS
				clip.mix_rate = 22050
				clip.data = payload
				sounds[key] = clip
		if cursor != bytes.size():
			return false
		atlas = textures["atlas.png"]
		for art in data.get("cutins", {}).values():
			var sheet: Texture2D = textures[art[0]]
			if minf(sheet.get_width() / art[1], sheet.get_height() / art[2]) <= 2 * art[4]:
				return false
	icon = portrait()
	error = ""
	return true


func _image(png: PackedByteArray, main: bool) -> Texture2D:
	error = "Invalid PNG or image budget exceeded"
	if png.size() < 45 or png.size() > MAX_IMAGE or png.slice(0, 16).hex_encode() != "89504e470d0a1a0a0000000d49484452":
		return null
	var width := png.slice(16, 20).hex_encode().hex_to_int()
	var height := png.slice(20, 24).hex_encode().hex_to_int()
	var limit := 2048 if main else 4096
	if width < 4 or height < 4 or width > limit or height > limit:
		return null
	_pixels += width * height
	if _pixels > MAX_PIXELS:
		return null
	if main and _grid() == 8 and (width % 8 != 0 or width != height):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(png) != OK:
		return null
	return ImageTexture.create_from_image(image)


func _parse_header(source: String) -> bool:
	error = "Invalid character manifest"
	var json := JSON.new()
	if json.parse(source) != OK or not json.data is Dictionary:
		return false
	var spec: Dictionary = json.data
	if spec.get("format") not in [FORMAT, FORMAT_V2, FORMAT_V3] or spec.get("template") != catalog.template:
		return false
	if not spec.get("id") is String or not spec.get("name") is String:
		return false
	if RegEx.create_from_string("^[a-z][a-z0-9_.-]{0,47}\\z").search(spec.id) == null:
		return false
	if spec.name.strip_edges().is_empty() or spec.name.length() > 16 or spec.name.contains("\n") or spec.name.contains("\r"):
		return false
	if not _integer(spec.get("size"), 32, 128):
		return false
	if not spec.get("poses") is Dictionary or not spec.poses.has("站立") or not spec.get("attacks") is Dictionary:
		return false
	var labels: Dictionary = catalog.actions
	var extended: bool = spec.format != FORMAT
	var keys := ["format", "template", "size", "id", "name", "poses", "attacks"]
	if extended:
		keys.append_array(["overlays", "portraits"])
	if spec.format == FORMAT_V3:
		keys.append_array(["assets", "moves", "hits", "grid", "cutins", "impact", "replace_effects", "mute_template"])
	for key in spec:
		if key not in keys:
			error = "Unsupported character field: " + key.left(32)
			return false
	var allowed: Dictionary = catalog.damage
	if spec.format == FORMAT_V3:
		var validator := MoveValidator.new()
		if not validator.validate(spec, labels, allowed):
			error = validator.error
			return false
	if extended:
		if not _validate_visuals(spec):
			return false
	for label in spec.poses:
		error = "Invalid pose: " + str(label).left(24)
		var cells: Variant = spec.poses[label]
		if not labels.has(label) or not cells is Array or cells.is_empty() or cells.size() > 64:
			return false
		for cell in cells:
			if not _integer(cell, 0, 63 if spec.get("grid", 8 if extended else 4) == 8 else 15):
				return false
	for key in spec.attacks:
		error = "Invalid attack: " + str(key).left(24)
		var attack: Variant = spec.attacks[key]
		if not allowed.has(key) or not attack is Dictionary:
			return false
		if attack.size() != 3 or not _integer(attack.get("damage"), 0, 500) or not _integer(attack.get("reach"), 0, 80):
			return false
		if attack.get("effect") not in ["spark", "ring", "beam", "none"]:
			return false
	data = spec
	error = ""
	return true


func _integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= low and value <= high and value == floor(value)


func _validate_visuals(spec: Dictionary) -> bool:
	var maximum := 63 if spec.get("grid", 8) == 8 else 15
	error = "Invalid portraits"
	var portraits: Variant = spec.get("portraits", {})
	if not portraits is Dictionary:
		return false
	for label in portraits:
		if label not in SUPERS or not _integer(portraits[label], 0, maximum):
			return false
	error = "Invalid overlays"
	var overlays: Variant = spec.get("overlays", {})
	if not overlays is Dictionary:
		return false
	for label in overlays:
		error = "Invalid overlays: " + str(label).left(24)
		var tracks: Variant = overlays[label]
		if not catalog.actions.has(label) or not spec.poses.has(label) or not tracks is Array or tracks.size() > 8:
			return false
		for track in tracks:
			if not track is Dictionary or track.size() != 6 or not _integer(track.get("start"), 0, mini(600, int(catalog.actions[label].frames) - 1)):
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
				if not _integer(cell, 0, maximum):
					return false
	return true


func _grid() -> int:
	return int(data.get("grid", 8 if data.format == FORMAT_V2 else 4))


func region(cell: int) -> Rect2:
	var grid := _grid()
	var size := atlas.get_size() / float(grid)
	return Rect2(Vector2(cell % grid, floori(cell / float(grid))) * size, size)


func portrait(label: String = "") -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = region(int(data.get("portraits", {}).get(label, data.poses["站立"][0])))
	if data.get("cutins", {}).has(label):
		var art: Array = data.cutins[label]
		texture.atlas = textures[art[0]]
		var size := texture.atlas.get_size() / Vector2(art[1], art[2])
		var cell := Vector2(int(art[3]) % int(art[1]), floori(art[3] / art[1]))
		texture.region = Rect2(cell * size, size).grow(-art[4])
	texture.filter_clip = true
	return texture
