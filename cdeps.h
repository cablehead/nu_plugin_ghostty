#include <ghostty/vt.h>
// Windows has no forkpty, ioctl or waitpid: pty_win.zig calls kernel32 itself.
#ifndef _WIN32
// forkpty: <util.h> on macOS, <pty.h> on Linux (in musl's libc, glibc's libutil).
#ifdef __APPLE__
#include <util.h>
#else
#include <pty.h>
#endif
#include <sys/ioctl.h>
#include <sys/wait.h>
#endif
#include <sys/time.h>
#include <unistd.h>
#include <pthread.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
