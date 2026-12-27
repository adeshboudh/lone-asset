extends AudioStreamPlayer
# ONE-SHOT SOUND PLAYER (original game script). Whoever wants a sound instances resources/AudioInstance2D.tscn,
# adds it to the tree and calls PlayInstance() with a sound event. It plays one clip and then frees itself.
# Data: none of its own; the clips, volume and randomPitch come from the event (scripts/data/AudioEvent.gd).
# Points to: scripts/data/AudioEvent.gd. Used by: resources/AudioInstance2D.tscn (which scripts/player/
# Controller.gd and scripts/rig/WeaponRig.gd instance).
# Copied from the original Scripts/AudioInstance2D.gd. Changed lines are marked SANDBOX EDIT.

# PlayInstance(): pick one of the event's clips at random and play it.
# LONE-ASSET: speed plays it faster (and higher), in step with a sped-up reload clip.
func PlayInstance(audioEvent: AudioEvent, speed: float = 1.0):

	if audioEvent == null: return   # SANDBOX EDIT: a sound that was never imported is silence

	if audioEvent.audioClips.is_empty(): return


	stream = audioEvent.audioClips.pick_random()


	if audioEvent.randomPitch:
		volume_db = randf_range(audioEvent.volume - 1.0, audioEvent.volume)
		pitch_scale = randf_range(0.9, 1.0)
	else:
		volume_db = audioEvent.volume


	pitch_scale *= speed


	play()

# _process(): once nothing is playing (finished, or nothing to play), remove this node.
func _process(_delta) -> void :
	if !is_playing():
		queue_free()
