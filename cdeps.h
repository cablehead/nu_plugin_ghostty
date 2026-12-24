#include <ghostty/vt.h>
// forkpty: <util.h> on macOS, <pty.h> on Linux (in musl's libc, glibc's libutil).
#ifdef __APPLE__
#include <util.h>
#else
#include <pty.h>
#endif
#include <unistd.h>
#include <pthread.h>
#include <sys/ioctl.h>
#include <sys/time.h>
#include <signal.h>
#include <sys/wait.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
