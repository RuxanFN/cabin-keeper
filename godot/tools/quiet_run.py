"""Runs a command whose windows open on a hidden Windows desktop: they never show, and never take the focus or the mouse from what
you are doing (Kevin, 2026-12-29: test runs kept pulling him out of his game). For every test run that draws (shots, films, perf):
    python godot/tools/quiet_run.py godot_console --path godot --audio-driver Dummy --resolution 1280x720 -- --inn --ui-shots <dir> bed
Its output and exit code come through, and it ends with this script. Not for opening the game to play it."""
import ctypes as c
import msvcrt
import shutil
import subprocess
import sys
from ctypes import wintypes as w

k, u = c.WinDLL("kernel32", use_last_error=True), c.WinDLL("user32", use_last_error=True)


class Startup(c.Structure):
    _fields_ = [("cb", w.DWORD), ("r", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR)] + [(n, w.DWORD) for n in ("x", "y", "cx", "cy", "cc", "cr", "fill", "flags")] \
        + [("show", w.WORD), ("cb2", w.WORD), ("r2", c.c_void_p), ("i", w.HANDLE), ("o", w.HANDLE), ("e", w.HANDLE)]


class Info(c.Structure): _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


class Limits(c.Structure):   # JOBOBJECT_EXTENDED_LIMIT_INFORMATION
    _fields_ = [("t", c.c_int64 * 2), ("flags", w.DWORD), ("a", c.c_size_t * 2), ("n", w.DWORD), ("aff", c.c_size_t), ("p", w.DWORD * 2), ("io", c.c_uint64 * 6), ("m", c.c_size_t * 4)]


u.CreateDesktopW.restype = k.CreateJobObjectW.restype = w.HANDLE
u.CreateDesktopW.argtypes = [w.LPCWSTR, c.c_void_p, c.c_void_p, w.DWORD, w.DWORD, c.c_void_p]
k.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, c.c_void_p, c.c_void_p, w.BOOL, w.DWORD, c.c_void_p, w.LPCWSTR, c.c_void_p, c.c_void_p]
k.SetInformationJobObject.argtypes = [w.HANDLE, c.c_int, c.c_void_p, w.DWORD]
k.AssignProcessToJobObject.argtypes = [w.HANDLE, w.HANDLE]
k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
k.GetExitCodeProcess.argtypes = [w.HANDLE, c.c_void_p]
k.ResumeThread.argtypes = [w.HANDLE]
k.SetHandleInformation.argtypes = [w.HANDLE, w.DWORD, w.DWORD]


def need(ok):
    if not ok: raise c.WinError(c.get_last_error())
    return ok


if len(sys.argv) < 2: sys.exit(__doc__)
exe = shutil.which(sys.argv[1]) or sys.exit("not found: " + sys.argv[1])
desktop = need(u.CreateDesktopW("CabinKeeperQa", None, None, 0, 0x10000000, None))   # GENERIC_ALL; opens it if it is there
job, lim = need(k.CreateJobObjectW(None, None)), Limits(flags=0x2000)                 # KILL_ON_JOB_CLOSE: nothing is left running unseen
need(k.SetInformationJobObject(job, 9, c.byref(lim), c.sizeof(lim)))
std = [msvcrt.get_osfhandle(f.fileno()) for f in (sys.stdin, sys.stdout, sys.stderr)]
for h in std: k.SetHandleInformation(h, 1, 1)
si, pi = Startup(cb=c.sizeof(Startup), desktop="CabinKeeperQa", flags=0x100, i=std[0], o=std[1], e=std[2]), Info()
line = c.create_unicode_buffer(subprocess.list2cmdline([exe] + sys.argv[2:]))
need(k.CreateProcessW(None, line, None, None, True, 0x4 | 0x4000, None, None, c.byref(si), c.byref(pi)))   # suspended until it is in the job; below normal priority
need(k.AssignProcessToJobObject(job, pi.process))
k.ResumeThread(pi.thread)
while k.WaitForSingleObject(pi.process, 200): pass
code = w.DWORD(); k.GetExitCodeProcess(pi.process, c.byref(code))
sys.exit(code.value)
