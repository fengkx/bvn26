extends Node2D

const Palm := preload("res://mods/naiwa/palm.gd")
const OPEN := 6
const CLOSE := 14
const RELEASE := 23
const END := 32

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


static func reach_at(frame: int) -> float:
	return lerpf(39, 78, smoothstep(5, 12, frame))


static func palm_area(frame: int) -> Rect2:
	return Rect2(reach_at(frame) - 16, -46, 50, 39)


func contact(actor: FighterRuntime, target: FighterRuntime) -> Dictionary:
	if not active or attempted or age < OPEN or age >= CLOSE or not target.allows_source_hit():
		return {}
	var body := target.instance_global_bounds("bdmn")
	var palm := actor.global_transform * palm_area(age)
	if not body.has_area() or not SourceHitTest.intersects(body, palm):
		return {}
	return {"instance_name": "grip", "damage": 24, "impact_strength": 1,
		"horizontal_impulse": 0, "vertical_impulse": 0, "hitstun_ms": 700, "reaction_label": "被打"}


func catch_target(actor: FighterRuntime, target: FighterRuntime) -> void:
	attempted = true
	holding = target.action == "被打" and target.health > 0
	caught_at = age
	caught_center = reach_at(age)
	catch_distance = absf(target.source_x - actor.source_x)


func _pull() -> float:
	return smoothstep(caught_at + 2, RELEASE - 3, age)


func tick(actor: FighterRuntime) -> void:
	var was_active := active
	active = actor.action == "招1" and not actor.sw
	visible = active
	if not active:
		holding = false
		return
	var target := actor.opponent
	var next_age := actor.current_source_frame() - int(actor.action_range("招1").start_frame)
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
		var x := actor.source_x + actor.facing * lerpf(catch_distance, 44, _pull())
		target.source_x = clampf(x, target._wall_min, target._wall_max)
		if age >= RELEASE:
			holding = false
			released = true
			actor.apply_attack_contact({"instance_name": "throw", "damage": 88, "impact_strength": 4,
				"vertical_impulse": 12, "horizontal_impulse": 11, "hitstun_ms": 0, "reaction_label": "击飞"}, target)
	visible = age < END
	queue_redraw()


func _draw() -> void:
	var retract := smoothstep(RELEASE + 2 if released else CLOSE, END, age)
	var pose := Palm.Pose.THUMB if age < OPEN else Palm.Pose.REACH
	var x := reach_at(age)
	var toss := 0.0
	if holding or released:
		var curl := smoothstep(caught_at, caught_at + 3, age)
		toss = smoothstep(RELEASE - 2, RELEASE + 2, age)
		x = lerpf(caught_center, catch_distance - 4, curl)
		x = lerpf(x, 40, _pull()) + 24 * toss
		if curl >= 0.5:
			pose = Palm.Pose.FIST
		if released:
			pose = Palm.Pose.RELEASE
	var center := Vector2(lerpf(22, x, smoothstep(0, 5, age) * (1 - retract)), -26 - 10 * toss * (1 - retract))
	var growth := smoothstep(0, OPEN, age) * (1 - retract)
	if not attempted and age < CLOSE:
		Palm.marker(self, palm_area(age), age >= OPEN, Color("ffbf42"))
	var width := 16 + 54 * growth
	center.x = maxf(center.x, width * (0.56 if pose == Palm.Pose.THUMB else 0.40))
	var stance := Palm.Stance.REST
	if age >= 3 and age < 28:
		stance = Palm.Stance.BRACE if age < OPEN or (holding and _pull() > 0.15) else Palm.Stance.DRIVE
	Palm.draw(self, center, width, pose, -0.22 * toss, stance)
