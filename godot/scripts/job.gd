class_name Job
extends RefCounted
## Long work off the main thread, on threads of its own. Not WorkerThreadPool: Godot 4.7.2's render thread is one of its workers, and
## while it waits in the middle of a frame it takes on any job queued there (building the townsfolk froze the picture for 11 s).
## Start, ask after and finish a job from the main thread. Every job must be finished.

static var _jobs := {}   ## number -> its threads
static var _last := -1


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
	for _i in clampi(workers, 1, maxi(n, 1)):
		var t := Thread.new()
		t.start(run)
		threads.append(t)
	_last += 1
	_jobs[_last] = threads
	return _last


static func done(job: int) -> bool:
	return not _jobs[job].any(func(t: Thread): return t.is_alive())


## Waits for the job if it is still going. Its mesh reads wait on the main thread's rendering queue, so that is served meanwhile:
## without it, quitting while the fair's people were still being built hung the game.
static func finish(job: int) -> void:
	while not done(job):
		RenderingServer.force_sync()
		OS.delay_msec(2)
	for t: Thread in _jobs[job]:
		t.wait_to_finish()
	_jobs.erase(job)
