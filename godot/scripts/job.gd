class_name Job
extends RefCounted
## Long work off the main thread, on threads of its own. Not WorkerThreadPool: Godot 4.7.2's render thread is one of its workers, and
## while it waits in the middle of a frame it takes on any job queued there (building the townsfolk froze the picture for 11 s).
## Start, ask after and finish a job from the main thread. Every job must be finished, by its own node's `_exit_tree` if it is still going:
## a thread that outlives its node, or the game (GameState ends those), works on freed memory.

static var _jobs := {}   ## number -> its threads
static var _last := -1
static var what := {}   ## number -> whose it is (tools/hitch_log.gd)


## Runs `f()`, or with `n` `f(0)` to `f(n - 1)` on up to `workers` threads. Returns the job's number, 0 or more.
static func start(f: Callable, n := 0, workers := 1) -> int:
	var run := f
	if n > 0:
		var lock := Mutex.new()
		var next := [0]
		run = func():
			while true:
				lock.lock()
				var i: int = next[0]
				next[0] += 1
				lock.unlock()
				if i >= n:
					return
				f.call(i)
	var threads: Array[Thread] = []
	_last += 1
	_jobs[_last] = threads
	what[_last] = "%s:%s" % [(f.get_object().get_script().resource_path if f.get_object() is Node else str(f.get_object())).get_file(), f.get_method()]
	if DisplayServer.get_name() == "headless":   # its renderer is not safe for two threads: meshes made on both at once crash it, now or on quitting
		run.call()
		return _last
	for _i in clampi(workers, 1, maxi(n, 1)):
		var t := Thread.new()
		t.start(run)
		threads.append(t)
	return _last


static func done(job: int) -> bool:
	return not _jobs.get(job, []).any(func(t: Thread): return t.is_alive())


## Waits for the job if it is still going. One finished before is no harm.
static func finish(job: int) -> void:
	while not done(job):
		RenderingServer.force_sync()   # a job reading a mesh back waits on this thread's drawing
		OS.delay_usec(500)
	for t: Thread in _jobs.get(job, []):
		t.wait_to_finish()
	_jobs.erase(job)
	what.erase(job)


## After building `root` off the tree: nothing under it may be waiting on queue_free(). The main thread frees that at the end of its own
## frame, whatever the worker is doing with it then: it crashed runs while the road streamed in. Use free() there.
static func check_queue(root: Node) -> void:
	for n in root.find_children("*", "", true, false):
		if n.is_queued_for_deletion():
			push_error("%s was left to queue_free() while %s was built on a worker thread: use free()" % [root.get_path_to(n), root.name])


## The game is closing: no job may outlive it.
static func finish_all() -> void:
	for job in _jobs.keys():
		finish(job)
