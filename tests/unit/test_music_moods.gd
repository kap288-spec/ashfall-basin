extends GutTest
## The music moods: no track that throbs like a vibration, and a stressed or
## charging animal doesn't restart a drone that is already playing.

const AudioDirectorScript := preload("res://autoload/audio_director.gd")

var director: Node


func before_each() -> void:
	director = AudioDirectorScript.new()
	add_child_autofree(director)


func test_no_mood_plays_a_throbbing_track() -> void:
	for mood: String in AudioDirectorScript.MOOD_FILES:
		for track: String in AudioDirectorScript.THROBBING_TRACKS:
			assert_false(track in AudioDirectorScript.MOOD_FILES[mood], "%s plays %s" % [mood, track])


func test_no_random_bird_call_is_the_electronic_trill() -> void:
	for stream: AudioStream in AudioDirectorScript.BIRD_SONGS:
		assert_false(stream.resource_path.ends_with("bird_song_02.wav"))


func test_tense_carries_on_the_uneasy_drone_without_a_restart() -> void:
	director.call(&"set_mood", "uneasy")
	var a: AudioStreamPlayer = director.get(&"_music_a")
	var b: AudioStreamPlayer = director.get(&"_music_b")
	var before := [a.stream, a.playing, b.stream, b.playing]
	director.set(&"_threat", 2)
	director.call(&"_update_music")
	assert_eq([a.stream, a.playing, b.stream, b.playing], before)
	assert_eq(director.get(&"_playing_mood"), "tense")


func test_a_charge_keeps_the_uneasy_drone_too() -> void:
	director.call(&"set_mood", "uneasy")
	var a: AudioStreamPlayer = director.get(&"_music_a")
	var b: AudioStreamPlayer = director.get(&"_music_b")
	var before := [a.stream, a.playing, b.stream, b.playing]
	director.set(&"_threat", 3)
	director.call(&"_update_music")
	assert_eq([a.stream, a.playing, b.stream, b.playing], before)
	assert_eq(director.get(&"_playing_mood"), "threat")
