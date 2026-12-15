#pragma once
#include <sys/types.h>

pid_t start_pty(int *master, const char *directory, char *const argv[], char *const env[],
                unsigned short rows, unsigned short cols);
void stop_pty(pid_t pid, int master);

struct lua_State;
int run_provider(struct lua_State *state, int arguments);
int resume_provider(struct lua_State *state, int arguments, int *results);
