extends Node2D

const Tether := preload("res://mods/tether.gd")
var config: Dictionary
var textures: Dictionary
var label := ""
var active := false
var attempted := false
var holding := false
var age := 0
var caught_at := 0
var catch_distance := 0.0
var caught_center := 0.0
var released := false


func _init() -> void:
	z_index = 4
	visible = false


func reach_at(frame: int) -> float:
	var path: Array = config.reach
	return lerpf(path[2], path[3], smoothstep(path[0], path[1], frame))


func area(frame: int) -> Rect2:
	var box: Array = config.box
	return Rect2(reach_at(frame) + box[0], box[1], box[2], box[3])


func contact(actor: FighterRuntime, target: FighterRuntime) -> Dictionary:
	if not active or attempted or age < config.open or age >= config.close or not target.allows_source_hit():
		return {}
	var body := target.instance_global_bounds("bdmn")
	var palm := actor.global_transform * area(age)
	if not body.has_area() or not SourceHitTest.intersects(body, palm):
		return {}
	return {"instance_name": "grip", "damage": config.damage[0], "impact_strength": 1,
		"horizontal_impulse": 0, "vertical_impulse": 0, "hitstun_ms": config.stun, "reaction_label": "被打"}


func catch_target(actor: FighterRuntime, target: FighterRuntime) -> void:
	attempted = true
	holding = target.action == "被打" and target.health > 0
	caught_at = age
	caught_center = reach_at(age)
	catch_distance = absf(target.source_x - actor.source_x)


func _pull() -> float:
	return smoothstep(caught_at + 2, config.release - 3, age)


func tick(actor: FighterRuntime, move: Dictionary) -> void:
	var was_active := active and label == actor.action
	label = actor.action
	active = move.has("grab") and not actor.sw
	visible = false
	if not active:
		holding = false
		return
	config = move.grab
	var target := actor.opponent
	var next_age := actor.current_source_frame() - int(actor.action_range(label).start_frame)
	if not was_active or next_age < age:
		attempted = false
		holding = false
		released = false
	age = next_age
	# A same-tick idle loop can supersede the hit before its first settlement.
	if holding and age == caught_at + 1 and target != null and target.action == "站立":
		attempted = false
	if holding and (target == null or target.action != "被打" or target.sw or target.health <= 0):
		holding = false
	if holding and actor._game_running():
		var x := actor.source_x + actor.facing * lerpf(catch_distance, config.pull, _pull())
		target.source_x = clampf(x, target._wall_min, target._wall_max)
		if age >= config.release:
			holding = false
			released = true
			actor.apply_attack_contact({"instance_name": "throw", "damage": config.damage[1], "impact_strength": 4,
				"vertical_impulse": config.impulse[1], "horizontal_impulse": config.impulse[0], "hitstun_ms": 0, "reaction_label": "击飞"}, target)
	visible = config.has("tether") and age < config.end
	queue_redraw()


func _draw() -> void:
	var retract := smoothstep(config.release + 2 if released else config.close, config.end, age)
	var pose := Tether.Pose.READY if age < config.open else Tether.Pose.REACH
	var art: Dictionary = config.tether
	var x := reach_at(age)
	var toss := 0.0
	if holding or released:
		var curl := smoothstep(caught_at, caught_at + 3, age)
		toss = smoothstep(config.release - 2, config.release + 2, age)
		x = lerpf(caught_center, catch_distance - 4, curl)
		x = lerpf(x, config.pull - 4, _pull()) + 24 * toss
		if curl >= 0.5:
			pose = Tether.Pose.HOLD
		if released:
			pose = Tether.Pose.RELEASE
	var center := Vector2(lerpf(22, x, smoothstep(0, config.open, age) * (1 - retract)), art.y - 10 * toss * (1 - retract))
	var growth := smoothstep(0, config.open, age) * (1 - retract)
	if not attempted and age < config.close:
		Tether.marker(self, area(age), age >= config.open, Color("ffbf42"))
	var width := lerpf(16, art.width, growth)
	center.x = maxf(center.x, width * (0.56 if pose == Tether.Pose.READY else 0.40))
	var stance := Tether.Stance.REST
	if age >= config.open / 2 and age < config.end - 4:
		stance = Tether.Stance.BRACE if age < config.open or (holding and _pull() > 0.15) else Tether.Stance.DRIVE
	Tether.draw(self, art, textures, center, width, pose, -0.22 * toss, stance)
