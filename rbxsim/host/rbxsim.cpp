// Minimal host for the Roblox simulator: real Luau VM + compiler, no sandbox (getfenv/setfenv stay usable),
// plus a few host functions the Luau-side mock needs (file reading, a monotonic clock, compiling chunks).
#include "lua.h"
#include "lualib.h"
#include "luacode.h"

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>

static bool readAll(const char* path, std::string& out)
{
    std::ifstream f(path, std::ios::binary);
    if (!f)
        return false;
    std::stringstream ss;
    ss << f.rdbuf();
    out = ss.str();
    return true;
}

static int host_readfile(lua_State* L)
{
    const char* path = luaL_checkstring(L, 1);
    std::string data;
    if (!readAll(path, data))
    {
        lua_pushnil(L);
        return 1;
    }
    lua_pushlstring(L, data.data(), data.size());
    return 1;
}

static int host_writefile(lua_State* L)
{
    const char* path = luaL_checkstring(L, 1);
    size_t len = 0;
    const char* data = luaL_checklstring(L, 2, &len);
    std::ofstream f(path, std::ios::binary);
    if (!f)
    {
        lua_pushboolean(L, 0);
        return 1;
    }
    f.write(data, (std::streamsize)len);
    lua_pushboolean(L, 1);
    return 1;
}

static int host_clock(lua_State* L)
{
    using namespace std::chrono;
    static const auto t0 = steady_clock::now();
    lua_pushnumber(L, duration<double>(steady_clock::now() - t0).count());
    return 1;
}

// compile(source, chunkname [, env [, countLines]]) -> function | nil, err
static int host_compile(lua_State* L)
{
    size_t len = 0;
    const char* src = luaL_checklstring(L, 1, &len);
    const char* chunk = luaL_optstring(L, 2, "=chunk");
    lua_CompileOptions opts = {};
    opts.optimizationLevel = 1;
    opts.debugLevel = 2;
    opts.coverageLevel = lua_toboolean(L, 4) ? 1 : 0;
    size_t outSize = 0;
    char* bc = luau_compile(src, len, &opts, &outSize);
    int envIdx = lua_istable(L, 3) ? 3 : 0;
    int status = luau_load(L, chunk, bc, outSize, envIdx);
    free(bc);
    if (status != 0)
    {
        lua_pushnil(L);
        lua_insert(L, -2);
        return 2;
    }
    return 1;
}

static void addHits(void* context, const char*, int, int, const int* hits, size_t size)
{
    auto& total = *static_cast<std::vector<int>*>(context);
    if (total.size() < size)
        total.resize(size, -1);
    for (size_t i = 0; i < size; ++i)
        if (hits[i] >= 0)
            total[i] = std::max(total[i], 0) + hits[i];
}

// lines(f) -> { [line] = how often it ran } for a chunk compiled with countLines; lines without a statement are missing
static int host_lines(lua_State* L)
{
    luaL_checktype(L, 1, LUA_TFUNCTION);
    std::vector<int> total;
    lua_getcoverage(L, 1, &total, addHits);
    lua_newtable(L);
    for (size_t i = 0; i < total.size(); ++i)
        if (total[i] >= 0)
        {
            lua_pushinteger(L, total[i]);
            lua_rawseti(L, -2, (int)i);
        }
    return 1;
}

static double g_deadline = 0;
static double nowSeconds()
{
    using namespace std::chrono;
    static const auto t0 = steady_clock::now();
    return duration<double>(steady_clock::now() - t0).count();
}

static void interruptCb(lua_State* L, int gc)
{
    if (gc >= 0)
        return;
    if (g_deadline > 0 && nowSeconds() > g_deadline)
    {
        g_deadline = 0;
        lua_rawcheckstack(L, 1);
        luaL_error(L, "Script timeout: exhausted allowed execution time");
    }
}

// watchdog(seconds): a single resume running longer than this (real time) raises a timeout error; 0 disables
static int host_watchdog(lua_State* L)
{
    double s = luaL_optnumber(L, 1, 0);
    g_deadline = s > 0 ? nowSeconds() + s : 0;
    return 0;
}

static int host_exit(lua_State* L)
{
    fflush(stdout);
    fflush(stderr);
    std::exit((int)luaL_optinteger(L, 1, 0));
    return 0;
}

static int host_stderr(lua_State* L)
{
    size_t len = 0;
    const char* s = luaL_checklstring(L, 1, &len);
    fwrite(s, 1, len, stderr);
    return 0;
}

// getupvalues(f) -> { [i] = value } for Luau closures (the executor debug.getupvalues the hub probes)
static int host_getupvalues(lua_State* L)
{
    luaL_checktype(L, 1, LUA_TFUNCTION);
    lua_newtable(L);
    for (int i = 1;; ++i)
    {
        const char* name = lua_getupvalue(L, 1, i);
        if (!name)
            break;
        lua_rawseti(L, -2, i);
    }
    return 1;
}

int main(int argc, char** argv)
{
    if (argc < 2)
    {
        fprintf(stderr, "usage: rbxsim <entry.luau> [args...]\n");
        return 2;
    }
    lua_State* L = luaL_newstate();
    luaL_openlibs(L);
    lua_callbacks(L)->interrupt = interruptCb;

    lua_newtable(L);
    lua_pushcfunction(L, host_readfile, "readfile");
    lua_setfield(L, -2, "readfile");
    lua_pushcfunction(L, host_writefile, "writefile");
    lua_setfield(L, -2, "writefile");
    lua_pushcfunction(L, host_clock, "clock");
    lua_setfield(L, -2, "clock");
    lua_pushcfunction(L, host_compile, "compile");
    lua_setfield(L, -2, "compile");
    lua_pushcfunction(L, host_lines, "lines");
    lua_setfield(L, -2, "lines");
    lua_pushcfunction(L, host_watchdog, "watchdog");
    lua_setfield(L, -2, "watchdog");
    lua_pushcfunction(L, host_exit, "exit");
    lua_setfield(L, -2, "exit");
    lua_pushcfunction(L, host_stderr, "stderr");
    lua_setfield(L, -2, "stderr");
    lua_pushcfunction(L, host_getupvalues, "getupvalues");
    lua_setfield(L, -2, "getupvalues");
    lua_newtable(L);
    for (int i = 2; i < argc; i++)
    {
        lua_pushstring(L, argv[i]);
        lua_rawseti(L, -2, i - 1);
    }
    lua_setfield(L, -2, "args");
    lua_setglobal(L, "__host");

    std::string src;
    if (!readAll(argv[1], src))
    {
        fprintf(stderr, "cannot read %s\n", argv[1]);
        return 2;
    }
    lua_CompileOptions opts = {};
    opts.optimizationLevel = 1;
    opts.debugLevel = 2;
    size_t outSize = 0;
    char* bc = luau_compile(src.data(), src.size(), &opts, &outSize);
    std::string chunk = std::string("@") + argv[1];
    if (luau_load(L, chunk.c_str(), bc, outSize, 0) != 0)
    {
        fprintf(stderr, "%s\n", lua_tostring(L, -1));
        free(bc);
        return 3;
    }
    free(bc);
    lua_getglobal(L, "debug");
    lua_getfield(L, -1, "traceback");
    lua_remove(L, -2);
    lua_insert(L, -2);
    if (lua_pcall(L, 0, 0, -2) != 0)
    {
        fprintf(stderr, "entry error: %s\n", lua_tostring(L, -1));
        return 4;
    }
    fflush(stdout);
    return 0;
}
