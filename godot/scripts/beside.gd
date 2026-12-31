class_name Beside
extends RefCounted
## One thread that is always there, for a piece of number work every frame: `run(f)` early in the frame, `join()` before anybody reads what
## it made. Starting a thread each time (Job) costs as much as the work. Not WorkerThreadPool, for the reason in job.gd. `f` may touch only
## what nobody else does until `join`: no nodes, no rendering. Headless it runs on the spot, so the checks see the same frame by frame.
## End it with `stop()` from its owner's `_exit_tree`.

var _thread: Thread
var _go := Semaphore.new()
var _done := Semaphore.new()
var _f := Callable()
var _busy := false


func run(f: Callable) -> void:
	join()
	if DisplayServer.get_name() == "headless":
		f.call()
		return
	if _thread == null:
		_thread = Thread.new()
		_thread.start(_loop)
	_f = f
	_busy = true
	_go.post()


func join() -> void:
	if _busy:
		_done.wait()
		_busy = false


func stop() -> void:
	join()
	if _thread:
		_f = Callable()
		_go.post()
		_thread.wait_to_finish()
		_thread = null


func _loop() -> void:
	while true:
		_go.wait()
		if not _f.is_valid():
			return
		_f.call()
		_done.post()
