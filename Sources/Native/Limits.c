#include "Native.h"
#include <lua.h>
#include <lauxlib.h>

// Keep Lua errors (longjmp) inside a C protected call, never across Swift frames.
struct budget {
    lua_Alloc allocate;
    void *context;
    size_t remaining;
};

static void *bounded_alloc(void *ud, void *ptr, size_t old, size_t size) {
    struct budget *b = ud;
    if (!ptr) old = 0; // For new allocations Lua passes a type tag, not a size.
    if (size > old && size - old > b->remaining) return NULL;
    void *result = b->allocate(b->context, ptr, old, size);
    if (result || size == 0) b->remaining += old - size;
    return result;
}

static void instruction_limit(lua_State *L, lua_Debug *ar) {
    luaL_error(L, "Provider exceeded instruction limit");
}

static int execute(lua_State *L, int arguments, int *results) {
    // Keep a single instruction budget across yields. Include any retained
    // screens and JSON replies in the memory limit on each resume.
    size_t used = (size_t)lua_gc(L, LUA_GCCOUNT) * 1024 + lua_gc(L, LUA_GCCOUNTB);
    if (used >= 8 * 1024 * 1024) return LUA_ERRMEM;
    struct budget b = { .remaining = 8 * 1024 * 1024 - used };
    b.allocate = lua_getallocf(L, &b.context);
    lua_setallocf(L, bounded_alloc, &b);
    if (lua_status(L) != LUA_YIELD) lua_sethook(L, instruction_limit, LUA_MASKCOUNT, 1000000);
    int result = results ? lua_resume(L, NULL, arguments, results) : lua_pcall(L, arguments, 1, 0);
    if (result != LUA_YIELD) lua_sethook(L, NULL, 0, 0);
    lua_setallocf(L, b.allocate, b.context);
    return result;
}

int run_provider(lua_State *L, int arguments) {
    return execute(L, arguments, NULL);
}

int resume_provider(lua_State *L, int arguments, int *results) {
    return execute(L, arguments, results);
}
