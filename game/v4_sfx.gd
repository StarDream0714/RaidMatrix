extends Node
## V4 音频：真实 WAV 安全加载（未导入时回退 load_from_file）+ 12 路并发池 + 五声音阶连弹。

const DIR := "res://assets/v4_sfx/"
const NAMES: Array[String] = ["bounce", "fire_small", "fire_core", "charge_bumper", "split_prism", "shatter", "overload",
	"thermal", "infuse", "poison_tick", "explosion", "shield_clang", "fuse_upgrade", "boss_break"]
const GAPS := {"bounce":35, "fire_small":45, "fire_core":60, "charge_bumper":50, "split_prism":50, "shatter":70,
	"overload":70, "thermal":70, "infuse":60, "poison_tick":80, "explosion":80, "shield_clang":60,
	"fuse_upgrade":80, "boss_break":80}
const PENTATONIC: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
const POOL_SIZE := 12

var players: Array[AudioStreamPlayer] = []
var streams: Dictionary = {}
var last_play: Dictionary = {}

func _ready() -> void:
	for key in NAMES:
		var path := DIR + key + ".wav"
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			var resource := load(path)
			if resource is AudioStream: stream = resource as AudioStream
		if stream == null and FileAccess.file_exists(path):
			stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
		if stream != null: streams[key] = stream
	for _index in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.volume_db = -8.0
		add_child(player)
		players.append(player)

func _exit_tree() -> void:
	for player in players:
		player.stop(); player.stream = null

func play(kind: String, pitch: float = 1.0) -> void:
	if not streams.has(kind): return
	var now := Time.get_ticks_msec()
	if now - int(last_play.get(kind, -10000)) < int(GAPS.get(kind, 40)): return
	for player in players:
		if player.playing: continue
		last_play[kind] = now
		player.stream = streams[kind] as AudioStream
		player.pitch_scale = clampf(pitch, 0.5, 4.0)
		player.play()
		return

func play_bounce(combo_step: int) -> void:
	var semitone := PENTATONIC[clampi(combo_step, 0, PENTATONIC.size() - 1)]
	play("bounce", pow(2.0, float(semitone) / 12.0))

func play_event(event: Dictionary) -> void:
	match String(event.get("kind", "")):
		"bounce": play_bounce(int(event.get("combo_step", 0)))
		"descending": play_bounce(int(event.get("combo_step", 0)))
		"item_fire": play("fire_core" if int(event.get("size", 1)) >= 2 else "fire_small")
		"charge_bumper": play("charge_bumper")
		"split_prism": play("split_prism")
		"shatter": play("shatter")
		"overload": play("overload")
		"thermal": play("thermal")
		"infuse": play("infuse")
		"poison_tick", "burn_tick": play("poison_tick")
		"explosion", "boss_down": play("explosion")
		"shield_clang", "shield_block": play("shield_clang")
		"fuse_upgrade": play("fuse_upgrade")
		"boss_break": play("boss_break")

func loaded_count() -> int:
	return streams.size()
