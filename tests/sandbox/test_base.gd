extends SceneTree
# TEST BASE. Shared helper for headless SceneTree tests (run with: godot --headless -s tests/<file>.gd).
# Subclasses call check() for each assertion and finish() once at the end; finish() prints the
# PASS/FAIL list and quits with exit code 0 (all passed) or 1 (any failure).
# A watchdog fails a suite that is still running after timeout_sec seconds (60). A slow suite raises the limit
# in _initialize(); keep it under the 120 s timeout of tests/run_all.sh.
# For sound checks: call listen() once, then `heard` collects every stream a sound player is given and
# played() asks whether one of a sound event's clips is among them. Clear `heard` before the action tested.
# Points to: scripts/data/AudioEvent.gd (the argument of played()).
# Stands in for: nothing in the original game (test tooling only).

# Every recorded result as a line "PASS: msg" or "FAIL: msg".
var results: Array[String] = []
var failures := 0
# Watchdog: if finish() has not run after this many seconds, fail instead of hanging. A suite may set its own
# value in _initialize(), which runs before the first frame starts the timer.
var timeout_sec := 60.0
var watchdog_started := false
# The streams heard since listen() was called, oldest first.
var heard: Array[AudioStream] = []

func _process(_delta: float) -> bool:
	if not watchdog_started:
		watchdog_started = true
		var t := create_timer(timeout_sec, true, false, true)
		t.timeout.connect(func() -> void:
			print("FAIL: watchdog timeout (test did not call finish)")
			quit(1))
	return false

# listen(): from now on, record in `heard` the stream of every AudioStreamPlayer added to the tree.
func listen() -> void:
	node_added.connect(_on_node_added)

# A player gets its stream after it is added (add_child, then PlayInstance), so read it deferred.
func _on_node_added(node: Node) -> void:
	if node is AudioStreamPlayer:
		_hear.call_deferred(node)

func _hear(player: AudioStreamPlayer) -> void:
	if is_instance_valid(player) and player.stream != null:
		heard.append(player.stream)

# played(): true when one of the event's clips was heard. A missing event (null) was never heard.
func played(event: AudioEvent) -> bool:
	if event == null:
		return false
	for clip in event.audioClips:
		if heard.has(clip):
			return true
	return false

# check(): record one assertion.
func check(cond: bool, msg: String) -> void:
	if cond:
		results.append("PASS: " + msg)
	else:
		results.append("FAIL: " + msg)
		failures += 1

# finish(): print the results and quit with the matching exit code.
func finish() -> void:
	for r in results:
		print(r)
	print("%d checks, %d failed" % [results.size(), failures])
	quit(1 if failures > 0 else 0)
