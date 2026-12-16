#include "Native.h"
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <unistd.h>
#include <util.h>

// macOS holds the app that starts a program responsible for what the program does, and names the
// app when the program reaches for another app's data. A CLI answers for itself instead. Private,
// but used by Terminal and others for this; weak, so a system without it just skips the step.
extern int responsibility_spawnattrs_setdisclaim(posix_spawnattr_t *attrs, int disclaim)
    __attribute__((weak_import));

pid_t start_pty(int *master, const char *directory, char *const argv[], char *const env[],
                unsigned short rows, unsigned short cols) {
    struct winsize size = { .ws_row = rows, .ws_col = cols };
    int slave = -1;
    char name[128];
    if (openpty(master, &slave, name, NULL, &size) != 0) return -1;
    fcntl(*master, F_SETFD, FD_CLOEXEC);

    posix_spawnattr_t attrs;
    posix_spawn_file_actions_t actions;
    posix_spawnattr_init(&attrs);
    posix_spawn_file_actions_init(&actions);

    // Like forkpty: a new session whose controlling terminal is the pty, opened after setsid.
    // Only the pty reaches the CLI; every other descriptor of the app stays closed.
    sigset_t none, all;
    sigemptyset(&none);
    sigfillset(&all);
    posix_spawnattr_setflags(&attrs, POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT
                                         | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF);
    posix_spawnattr_setsigmask(&attrs, &none);
    posix_spawnattr_setsigdefault(&attrs, &all);
    if (responsibility_spawnattrs_setdisclaim) responsibility_spawnattrs_setdisclaim(&attrs, 1);
    posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, name, O_RDWR, 0);
    posix_spawn_file_actions_adddup2(&actions, STDIN_FILENO, STDOUT_FILENO);
    posix_spawn_file_actions_adddup2(&actions, STDIN_FILENO, STDERR_FILENO);
    posix_spawn_file_actions_addchdir_np(&actions, directory);

    pid_t pid = -1;
    int failed = posix_spawn(&pid, argv[0], &actions, &attrs, argv, env);
    posix_spawn_file_actions_destroy(&actions);
    posix_spawnattr_destroy(&attrs);
    close(slave);
    if (failed) {
        close(*master);
        *master = -1;
        errno = failed;
        return -1;
    }
    fcntl(*master, F_SETFL, O_NONBLOCK);
    return pid;
}

void stop_pty(pid_t pid, int master) {
    close(master);
    // The CLI has its own session. Include helpers, not just the launcher.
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
