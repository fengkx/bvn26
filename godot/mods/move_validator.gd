extends RefCounted

# The packer reads the same bounded field definitions. Only the schema chooses
# which types to walk; input data cannot request methods or resources.
static var fields: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://mods/fields.json"))
var spec: Dictionary
var actions: Dictionary
var error := ""


func _valid(value: Variant, rule: Variant) -> bool:
	if rule is Array:
		if not value is Array or value.size() != rule.size():
			return false
		for i in rule.size():
			if not _valid(value[i], rule[i]):
				return false
		return true
	if rule is Dictionary:
		if rule.has("list"):
			if not value is Array or value.is_empty() or value.size() > 64:
				return false
			for item in value:
				if not _valid(item, rule.list):
					return false
			return true
		if not value is Dictionary:
			return false
		for key in value:
			if key.ends_with("?") or (not rule.has(key) and not rule.has(key + "?")):
				return false
		for key in rule:
			var name: String = key.trim_suffix("?")
			if not value.has(name) and key.ends_with("?"):
				continue
			if not _valid(value.get(name), rule[key]):
				return false
		return true
	if fields.has(rule):
		return _valid(value, fields[rule])
	if rule.contains(":"):
		var bounds: PackedStringArray = rule.split(":")
		return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= int(bounds[0]) and value <= int(bounds[1]) and value == floor(value)
	if rule == "bool":
		return value is bool
	if not value is String:
		return false
	match rule:
		"png", "wav": return value.ends_with("." + rule) and value in spec.assets
		"area": return spec.get("hits", {}).get(value, {}).has("box")
		"action": return actions.has(value)
		"color": return value.length() == 6 and Color.html_is_valid(value)
		"text": return value.length() in range(1, 9)
	return value in rule.split("|")


func _length(label: String) -> int:
	return int(actions[label].frames)


func _overlaps_hit(id: String, window: Array) -> bool:
	# Catalog endpoints are inclusive. Pack windows exclude their end.
	for hit in actions[window[0]].hits:
		if id == hit[0] and window[1] <= hit[2] and window[2] > hit[1]:
			return true
	return false


func _valid_move(label: String, move: Dictionary) -> bool:
	var frames := _length(label)
	var last := -1
	for step in move.get("skip", []):
		if step[0] <= last or step[0] >= step[1] or step[1] >= frames:
			return false
		last = step[1]
	if move.has("transition"):
		var link: Array = move.transition
		if link[0] >= frames or (link[1] != "站立" and (not spec.poses.has(link[1]) or actions[link[1]].start <= actions[label].start)):
			return false
	for cue in move.get("audio", []):
		if cue[0] >= frames:
			return false
	if move.has("sprite"):
		last = -1
		for key in move.sprite.keys:
			if key[0] <= last or key[0] >= frames or key[1] >= move.sprite.columns:
				return false
			last = key[0]
	if move.has("shower"):
		var fx: Dictionary = move.shower
		if fx.rows > fx.count or fx.end <= fx.impact + 3:
			return false
	if move.has("grab"):
		var g: Dictionary = move.grab
		return g.open < g.close and g.close < g.release and g.release < g.end and g.end <= frames and g.reach[0] < g.reach[1]
	return true


func validate(data: Dictionary, labels: Dictionary, attacks: Dictionary) -> bool:
	spec = data
	actions = labels
	error = "Invalid character assets"
	if not _valid(spec.get("grid"), "4:8") or int(spec.grid) not in [4, 8]:
		return false
	if not spec.get("assets") is Array or spec.assets.size() > 24:
		return false
	var names := {"atlas.png": true}
	var pattern := RegEx.create_from_string("^[a-zA-Z0-9_-]{1,48}\\.(png|wav)\\z")
	for name in spec.assets:
		if not name is String or pattern.search(name) == null or names.has(name):
			return false
		names[name] = true
	if not _valid(spec.get("impact", "none"), "impact") or not spec.get("mute_template", false) is bool or not spec.get("replace_effects", false) is bool:
		return false
	for section in ["hits", "moves", "cutins"]:
		if not spec.get(section, {}) is Dictionary:
			return false
	for label in spec.get("cutins", {}):
		error = "Invalid cutin: " + label
		var art: Variant = spec.cutins[label]
		if label not in ["必杀", "上必杀", "超必杀"] or not _valid(art, "cutin") or art[3] >= art[1] * art[2]:
			return false
	for id in spec.get("hits", {}):
		error = "Invalid hit: " + id
		var hit: Variant = spec.hits[id]
		if not attacks.has(id) or not _valid(hit, "hit"):
			return false
		if hit.has("window"):
			var window: Array = hit.window
			if window[1] >= window[2] or window[2] > _length(window[0]) or not _overlaps_hit(id, window):
				error = "Invalid hit window: %s / %s" % [id, window[0]]
				return false
	for label in spec.get("moves", {}):
		error = "Invalid move: " + label
		var move: Variant = spec.moves[label]
		if not actions.has(label) or not spec.poses.has(label) or not _valid(move, "move") or not _valid_move(label, move):
			return false
	return true
