extends Resource
class_name AudioEvent
# SOUND EVENT (original game script). One sound as the game names it: a list of wav variants, a volume (dB),
# and whether to randomize pitch (and the volume by up to 1 dB). The .tres files of this class are the events
# below audio/ and weapons/<id>/audio/, copied by tools/copy_audio.py with their clips beside them.
# Points to: nothing. Used by: scripts/audio/AudioInstance2D.gd (plays one), scripts/audio/AudioLibrary.gd
# (names the shared ones) and the data scripts: ItemData.gd has `@export var audio: AudioEvent`; WeaponData
# fields such as fireSemi are typed `Resource` and hold these.

@export var audioClips: Array[AudioStreamWAV]
@export_range(-20.0, 20.0, 1.0) var volume = 0.0
@export var randomPitch = false
