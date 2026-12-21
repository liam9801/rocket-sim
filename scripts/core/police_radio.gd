class_name PoliceRadio
extends Node
## Police radio chatter: dispatchers and officers calling out the scene in the
## style of a GTA police scanner.
##
## Voices use the operating system's built-in text-to-speech when it is
## available (iOS / iPadOS AVSpeechSynthesizer through Godot's DisplayServer,
## Windows SAPI, macOS, Linux speech-dispatcher, Android). Godot only lists
## voices when the project setting `audio/general/text_to_speech` is on; it is
## set in project.godot. Every callout is bracketed by short radio squelch
## bursts. When no speech voice exists (for example a headless test or a
## device without English voices) the radio plays the squelch and shows the
## plain-text subtitle, with no unintelligible babble.
##
## Emits `radio_line(text)` when a callout starts, so the HUD can show a
## subtitle. The queue is capped and throttled so the radio never spams.

signal radio_line(text: String)

const MAX_QUEUE: int = 3
const MIN_GAP: float = 2.2
const TTS_VOLUME: int = 92
const DISPATCH_PITCH: float = 0.94
const OFFICER_PITCH: float = 1.04
const SPEAK_RATE: float = 1.0
## Per-scene repeat guard in milliseconds (radio is meant to feel alive, not nag).
const SCENE_COOLDOWN_MS: Dictionary = {
	"wanted": 6000, "backup": 8000, "unit_arriving": 9000, "sight_foot": 5000,
	"sight_vehicle": 5000, "pursuit": 6000, "pursuit_foot": 6000, "search": 6000,
	"custody": 2000, "shots": 6000, "stand_down": 2500, "star_down": 5000,
	"dispatch_shots": 6000, "dispatch_robbery": 5000, "dispatch_theft": 5000,
	"dispatch_assault": 5000, "roadblock": 30000,
}

## GTA-style dispatch and officer lines in plain English (no radio codes).
## %s is replaced with a street or area name.
const LINES: Dictionary = {
	"wanted": [
		"All units, wanted suspect in Port Melbourne, last seen near %s. Emergency response.",
		"Dispatch to all units, a crime is in progress near %s. Use lights and sirens.",
		"All units, suspect running from police near %s. Respond now.",
	],
	"backup": [
		"All units, backup needed near %s. The suspect is getting away.",
		"Dispatch to all available units, more units needed near %s. Respond now.",
	],
	"unit_arriving": [
		"Dispatch, unit is on scene near %s.",
		"Control, we are at the scene near %s.",
		"Dispatch, unit arriving in the area now.",
	],
	"sight_foot": [
		"Dispatch, I have the suspect in sight, on foot near %s.",
		"Control, visual on suspect, running on foot near %s.",
		"All units, suspect is on foot near %s. Moving in.",
	],
	"sight_vehicle": [
		"Dispatch, suspect is in a vehicle and failing to stop. Pursuit in progress.",
		"Control, suspect vehicle is moving and failing to stop near %s. Pursuing.",
		"All units, suspect vehicle moving away from %s. Pursuit in progress.",
	],
	"pursuit": [
		"Suspect is failing to stop. Pursuit in progress, requesting backup.",
		"Suspect is on the move. All units, assist with pursuit.",
	],
	"pursuit_foot": [
		"Suspect is on foot. Officers in pursuit.",
		"Suspect is running. All units, help us box him in.",
	],
	"roadblock": [
		"All units, set up a roadblock ahead of the suspect near %s.",
		"Control, roadblock is in place near %s. Suspect approaching.",
	],
	"search": [
		"Suspect lost. Units, search the area.",
		"We lost visual. Establishing a perimeter.",
		"Suspect out of sight. All units, hold the area.",
	],
	"custody": [
		"Dispatch, suspect is in custody.",
		"Control, one in custody. Scene clear.",
	],
	"shots": [
		"Shots fired! Shots fired! Requesting urgent backup!",
		"Officer needs assistance! Shots fired at police!",
		"All units, shots fired at an officer. Emergency traffic!",
	],
	"stand_down": [
		"All units, stand down. Suspect lost.",
		"Control to all units, return to patrol.",
	],
	"star_down": [
		"Control to units, reduce response level. Suspect still at large.",
		"Units, step down the search. Suspect believed to still be in the area.",
	],
	"dispatch_robbery": [
		"All units, armed robbery in progress near %s. Emergency response.",
		"Dispatch to all units, robbery at %s. Respond with lights and sirens.",
	],
	"dispatch_theft": [
		"All units, car theft in progress near %s. Respond now.",
		"Units respond, stolen car reported near %s.",
	],
	"dispatch_shots": [
		"All units, shots fired near %s. Proceed with caution.",
		"Dispatch, reports of gunfire near %s. All available units respond.",
	],
	"dispatch_assault": [
		"All units, assault in progress near %s. Emergency response.",
		"Units respond, a fight in progress near %s.",
	],
}

var enabled: bool = true

var _queue: Array[Dictionary] = []
var _speaking: float = 0.0
var _gap: float = 0.0
var _current_scene: String = ""
var _current_text: String = ""
var _last_scene_time: Dictionary = {}

var _squelch_player: AudioStreamPlayer

var _has_tts: bool = false
var _voice_ids: Array[String] = []
var _voice_turn: int = 0
var _utterance_id: int = 100


func _ready() -> void:
	_squelch_player = AudioStreamPlayer.new()
	_squelch_player.name = "RadioSquelch"
	_squelch_player.volume_db = -4.0
	add_child(_squelch_player)
	_init_tts()


## Add the radio under a parent node (call before or after adding to the tree).
func attach(parent: Node) -> void:
	if parent != null and get_parent() == null:
		parent.add_child(self)


func _init_tts() -> void:
	_has_tts = false
	_voice_ids.clear()
	if DisplayServer.get_name() == "headless":
		return
	# Godot turns text-to-speech off unless the project setting is on.
	if not bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)):
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var voices: Array[Dictionary] = DisplayServer.tts_get_voices()
	if voices.is_empty():
		return
	var ranked: Array[Dictionary] = []
	for voice_v: Variant in voices:
		var voice: Dictionary = voice_v as Dictionary
		var vid: String = String(voice.get("id", ""))
		if vid.is_empty():
			continue
		var lang: String = String(voice.get("language", "")).replace("_", "-").to_lower()
		if not lang.begins_with("en"):
			continue
		var rank: int = 3
		if lang.begins_with("en-au"):
			rank = 0
		elif lang.begins_with("en-gb") or lang.begins_with("en-nz"):
			rank = 1
		elif lang.begins_with("en-us"):
			rank = 2
		ranked.append({"rank": rank, "id": vid})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rank"]) < int(b["rank"]))
	for i in range(ranked.size()):
		var voice_id: String = String(ranked[i]["id"])
		if not _voice_ids.has(voice_id):
			_voice_ids.append(voice_id)
		if _voice_ids.size() >= 3:
			break
	_has_tts = not _voice_ids.is_empty()


## True when the operating system text-to-speech voice is used. False means
## the radio only plays squelch and the HUD subtitle carries the call.
func uses_tts() -> bool:
	return _has_tts


func is_speaking() -> bool:
	return _speaking > 0.0


func current_line() -> String:
	return _current_text if _speaking > 0.0 else ""


## Dispatch-style callout. `scene` is a LINES key such as "wanted", "backup",
## "robbery", "theft", "shots" or "assault". "robbery" etc. map to the
## "dispatch_robbery" line set.
func dispatch(scene: String, street: String = "") -> void:
	_enqueue(scene, street)


## Officer-style callout. `scene` is a LINES key such as "sight_foot",
## "sight_vehicle", "pursuit", "pursuit_foot", "search", "custody", "shots",
## "unit_arriving", "stand_down" or "star_down".
func callout(scene: String, extra: String = "") -> void:
	_enqueue(scene, extra)


func stop() -> void:
	_queue.clear()
	_speaking = 0.0
	_gap = 0.0
	_current_scene = ""
	_current_text = ""
	if _squelch_player != null:
		_squelch_player.stop()
	if _has_tts:
		DisplayServer.tts_stop()


func _exit_tree() -> void:
	if _has_tts:
		DisplayServer.tts_stop()


func _estimate_seconds(text: String) -> float:
	var words: int = text.split(" ", false).size()
	return clampf(0.35 + float(words) * 0.33, 0.9, 5.5)


## How long an OS text-to-speech callout needs, with a safety margin so the
## next callout and the closing squelch wait for the voice to finish.
func _tts_seconds(text: String) -> float:
	var words: int = text.split(" ", false).size()
	return clampf(1.2 + float(words) * 0.44, 2.2, 9.5)


func _enqueue(scene: String, place_text: String) -> void:
	if not enabled or _queue.size() >= MAX_QUEUE:
		return
	if _speaking > 0.0 and scene == _current_scene:
		return
	for entry: Dictionary in _queue:
		if String(entry.get("scene", "")) == scene:
			return
	var now: int = Time.get_ticks_msec()
	var cooldown: int = int(SCENE_COOLDOWN_MS.get(scene, 3500))
	if _last_scene_time.has(scene) and now - int(_last_scene_time[scene]) < cooldown:
		return
	var lines_v: Variant = LINES.get(scene, null)
	if lines_v == null:
		lines_v = LINES.get("dispatch_" + scene, null)
	if lines_v == null:
		return
	var lines: Array = lines_v as Array
	if lines.is_empty():
		return
	_last_scene_time[scene] = now
	var line: String = String(lines[randi() % lines.size()])
	var place: String = place_text.strip_edges()
	if place.is_empty():
		place = "Port Melbourne"
	line = line.replace("%s", place)
	_queue.append({"scene": scene, "text": line})


func _process(delta: float) -> void:
	if _speaking > 0.0:
		_speaking = maxf(0.0, _speaking - delta)
		if _speaking <= 0.0:
			_play_squelch("radio_off")
			_gap = MIN_GAP
	if _gap > 0.0:
		_gap = maxf(0.0, _gap - delta)
	if _speaking <= 0.0 and _gap <= 0.0 and not _queue.is_empty() and enabled:
		_start_next()


func _start_next() -> void:
	var entry: Dictionary = _queue.pop_front()
	var text: String = String(entry.get("text", ""))
	_current_scene = String(entry.get("scene", ""))
	_current_text = text
	_play_squelch("radio_on")
	radio_line.emit(text)
	var voice_index: int = _voice_turn
	_voice_turn += 1
	if _has_tts:
		var voice_id: String = _voice_ids[voice_index % _voice_ids.size()]
		var pitch: float = DISPATCH_PITCH if voice_index % 2 == 0 else OFFICER_PITCH
		_utterance_id += 1
		DisplayServer.tts_speak(text, voice_id, TTS_VOLUME, pitch, SPEAK_RATE, _utterance_id, false)
		_speaking = _tts_seconds(text)
	else:
		# No OS voice on this device: no babble. The squelch clicks and the
		# subtitle on the HUD carry the call in plain English.
		_speaking = _estimate_seconds(text) + 0.15


func _play_squelch(kind: String) -> void:
	if _squelch_player == null:
		return
	_squelch_player.stream = Sfx.stream(kind)
	_squelch_player.pitch_scale = randf_range(0.96, 1.05)
	_squelch_player.volume_db = -4.0
	_squelch_player.play()
