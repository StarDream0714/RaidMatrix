extends Node
## Raid Matrix 音频管理：双播放器交叉淡入淡出循环 BGM + 6 路复音 SFX + 三总线 0 静音音量控制。

const BGM_DIR := "res://assets/audio/"
const SFX_AUDIO: Array[String] = ["click", "hover", "pickup", "drop", "coin", "reroll", "upgrade", "enchant", "panel",
	"battle_start", "heal", "reload", "victory", "defeat"]
const SFX_V4: Array[String] = ["fire_small", "fire_core", "shield_clang", "charge_bumper", "poison_tick", "thermal",
	"boss_break", "explosion", "overload", "shatter", "fuse_upgrade", "infuse", "bounce", "split_prism"]
const SFX_POOL: int = 6
const SFX_GAP: float = 0.04
const FADE_DB: float = -40.0

var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _bgm_cur: AudioStreamPlayer
var _bgm_key: String = ""
var _bgm_tween: Tween = null
var _bgm_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _sfx_last: Dictionary = {}
var _sfx_cursor: int = 0

func _ready() -> void:
	_bgm_a = _make_player(&"BGM")
	_bgm_b = _make_player(&"BGM")
	_bgm_cur = _bgm_a
	for i: int in SFX_POOL:
		_sfx_players.append(_make_player(&"SFX", 4))
	for key: String in SFX_AUDIO:
		_load_sfx(key, BGM_DIR + "sfx_" + key + ".wav")
	for key: String in SFX_V4:
		_load_sfx(key, "res://assets/v4_sfx/" + key + ".wav")

func _make_player(bus: StringName, polyphony: int = 1) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.max_polyphony = polyphony
	add_child(p)
	return p

func _load_sfx(key: String, path: String) -> void:
	if ResourceLoader.exists(path):
		var s := load(path) as AudioStream
		if s != null:
			_sfx_streams[key] = s

# ── BGM：副本开启 LOOP_FORWARD（按采样帧数），切曲时双播放器交叉淡入淡出 ──────────
func _bgm_stream(scene_key: String) -> AudioStreamWAV:
	if _bgm_cache.has(scene_key):
		return _bgm_cache[scene_key]
	var path: String = BGM_DIR + "bgm_" + scene_key + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var src := load(path) as AudioStreamWAV
	if src == null:
		return null
	var wav := src.duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_bgm_cache[scene_key] = wav
	return wav

func play_bgm(scene_key: String, fade_sec: float = 0.85) -> void:
	if _bgm_a == null:
		return
	var stream: AudioStreamWAV = _bgm_stream(scene_key)
	if stream == null:
		return
	if scene_key == _bgm_key:
		if not _bgm_cur.playing:
			_bgm_cur.volume_db = 0.0
			_bgm_cur.play()
		return
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	var old: AudioStreamPlayer = _bgm_cur
	var nxt: AudioStreamPlayer = _bgm_b if old == _bgm_a else _bgm_a
	var secs: float = maxf(fade_sec, 0.01)
	nxt.stream = stream
	nxt.volume_db = FADE_DB
	nxt.play()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(old, "volume_db", FADE_DB, secs)
	_bgm_tween.tween_property(nxt, "volume_db", 0.0, secs)
	_bgm_tween.chain().tween_callback(old.stop)
	_bgm_cur = nxt
	_bgm_key = scene_key

# ── SFX：6 路轮询 + 同一音效 0.04s 节流 ──────────────────────────────────────
func play_sfx(key: String, pitch_jitter: float = 0.04, vol_db: float = 0.0) -> void:
	if _sfx_players.is_empty():
		return
	var stream := _sfx_streams.get(key) as AudioStream
	if stream == null:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_sfx_last.get(key, -1.0)) < SFX_GAP:
		return
	_sfx_last[key] = now
	var p: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % SFX_POOL
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()

# ── 音量：0 时静音而非 -inf dB，避免卡死/NaN ─────────────────────────────────
func apply_volumes(master_01: float, bgm_01: float, sfx_01: float) -> void:
	for pair: Array in [[&"Master", master_01], [&"BGM", bgm_01], [&"SFX", sfx_01]]:
		var idx: int = AudioServer.get_bus_index(pair[0])
		if idx < 0:
			continue
		var v: float = clampf(float(pair[1]), 0.0, 1.0)
		if v <= 0.001:
			AudioServer.set_bus_mute(idx, true)
		else:
			AudioServer.set_bus_mute(idx, false)
			AudioServer.set_bus_volume_linear(idx, v)
