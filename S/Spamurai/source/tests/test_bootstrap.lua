-- Regression for the real client's first-load failure: global time/date,
-- but no standalone os/io/debug libraries. Run from the kit root.
local script = arg and arg[0] or "";
local here = string.gsub(script, "[^\\/]+$", "");
if here == script then here = ""; end
local source = here .. "../addon/Spamurai/Spamurai.lua";
local host = getfenv(0);
local pass = 0;
local function environment(nativeTime, nativeDate, fallback)
    local env = { time = nativeTime, date = nativeDate, os = fallback };
    env._G = env;
    setmetatable(env, { __index = function(_, key)
        if key == "os" or key == "io" or key == "debug"
            or key == "time" or key == "date" or key == "Spamurai" then return nil; end
        return host[key];
    end });
    return env;
end
local function load(env)
    local chunk = assert(loadfile(source));
    setfenv(chunk, env);
    return pcall(chunk);
end

local gameTime = function() return 123456789; end;
local gameDate = function() return "client date"; end;
local game = environment(gameTime, gameDate, nil);
local ok, err = load(game);
assert(ok, tostring(err));
assert(game.os == nil and game.io == nil and game.debug == nil);
assert(game.Spamurai.Clock.time == gameTime and game.Spamurai.Clock.date == gameDate);
assert(type(game.Spamurai.UI) == "table", "Bootstrap must initialize UI before UI/Main.lua loads");
pass = pass + 1;

local offline = environment(nil, nil, { time = host.os.time, date = host.os.date });
ok, err = load(offline);
assert(ok, tostring(err));
assert(offline.Spamurai.Clock.time == host.os.time and offline.Spamurai.Clock.date == host.os.date);
pass = pass + 1;

local missing = environment(nil, nil, nil);
ok, err = load(missing);
assert(not ok and string.find(tostring(err), "no time clock available", 1, true));
pass = pass + 1;

print("PASS " .. pass .. " bootstrap environments (WoW without os/io/debug, standalone, missing clocks)");
