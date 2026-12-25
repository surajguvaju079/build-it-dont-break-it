class_name AudioFeedback
extends Node
## Optional local cues. An absent clip stays silent and never blocks gameplay.
@export var cues: Dictionary[StringName, AudioStream] = {}
@export var enabled: bool = true
var voices: Array[AudioStreamPlayer] = []
var cursor: int = 0
var last_break_msec: int = -1000

func _ready() -> void:
	for i: int in 4:
		var player := AudioStreamPlayer.new()
		player.volume_db = -10
		add_child(player)
		voices.append(player)

func play(cue: StringName) -> void:
	if not enabled or not cues.has(cue) or voices.is_empty():
		return
	if cue == &"break":
		var now: int = Time.get_ticks_msec()
		if now - last_break_msec < 100:
			return
		last_break_msec = now
	var player: AudioStreamPlayer = voices[cursor]
	cursor = (cursor + 1) % voices.size()
	player.stream = cues[cue]
	player.play()

func stop() -> void:
	for player: AudioStreamPlayer in voices:
		player.stop()
	last_break_msec = -1000
