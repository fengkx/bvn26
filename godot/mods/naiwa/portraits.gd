extends RefCounted

const SHEET := preload("res://mods/naiwa/supers.png")


static func create() -> Dictionary:
	var laugh := AtlasTexture.new()
	laugh.atlas = SHEET
	laugh.region = Rect2(Vector2.ZERO, SHEET.get_size() / 2).grow(-6)
	laugh.filter_clip = true
	return {
		"必杀": laugh,
		"上必杀": preload("res://mods/naiwa/stare.png"),
		"超必杀": preload("res://mods/naiwa/sky.png"),
	}
