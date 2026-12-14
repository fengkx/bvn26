extends RefCounted

const TAUNT := preload("res://mods/naiwa/fan.wav")
const THROW := preload("res://mods/naiwa/power.wav")
const CHEER := preload("res://mods/naiwa/roll.wav")
const LAUGH := preload("res://mods/laugh.wav")
const ROAR := preload("res://mods/laugh_super.wav")

# One channel per fighter. Each key is an action-local frame, including follow-ups.
const CUES := {
	"开场": {0: TAUNT},
	"招1": {0: CHEER},
	"砍技2": {0: THROW},
	"招2": {0: TAUNT},
	"招3": {0: LAUGH},
	"必杀": {0: THROW},
	"必杀1": {0: LAUGH},
	"上必杀": {0: CHEER, 80: THROW},
	"超必杀": {0: LAUGH},
	"超必杀2": {0: ROAR},
	"胜利": {0: ROAR},
}


static func cue(move: String, age: int) -> AudioStream:
	return CUES.get(move, {}).get(age)
