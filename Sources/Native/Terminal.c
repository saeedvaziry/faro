#include "Native.h"
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <unistd.h>
#include <util.h>

pid_t start_pty(int *master, const char *directory, char *const argv[], char *const env[],
                unsigned short rows, unsigned short cols) {
    struct winsize size = { .ws_row = rows, .ws_col = cols };
    pid_t pid = forkpty(master, NULL, NULL, &size);
    if (pid == 0) {
        // No Swift, Foundation or shell in the child between fork and exec.
        if (chdir(directory) != 0) _exit(126);
        execve(argv[0], argv, env);
        _exit(127);
    }
    if (pid > 0) {
        fcntl(*master, F_SETFD, FD_CLOEXEC);
        fcntl(*master, F_SETFL, O_NONBLOCK);
    }
    return pid;
}

void stop_pty(pid_t pid, int master) {
    close(master);
    // forkpty gives the CLI its own session. Include helpers, not just the launcher.
    kill(-pid, SIGHUP);
    for (int i = 0; i < 10; i++) {
        pid_t status = waitpid(pid, NULL, WNOHANG);
        if (status == pid || (status < 0 && errno == ECHILD)) return;
        usleep(10000);
    }
    kill(-pid, SIGKILL);
    kill(pid, SIGKILL);
    while (waitpid(pid, NULL, 0) == -1 && errno == EINTR) {}
}
