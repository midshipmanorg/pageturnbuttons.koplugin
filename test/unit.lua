-- Unit tests without KOReader:  luajit test/unit.lua   (from the plugin folder)
package.path = "./?.lua;" .. package.path
package.loaded.device = {}               -- no Device.input → core functions only
local M = require("main")

local pass, fail = 0, 0
local function check(name, ok)
    if ok then pass = pass + 1 else fail = fail + 1; print("FAIL " .. name) end
end
local function reset() M.state = { patched = false, learn = nil, swallow = {}, orig = {}, applied = {} } end

-- Fake Device.input: event_map with __index (raw keymap) like the PocketBook driver
local function newInput(raw)
    local seen = {}
    local input = {
        event_map = setmetatable({ [-24] = "LPgBack", [-25] = "LPgFwd", [-23] = "Menu" },
            { __index = raw and raw.keymap or {} }),
        raw_input = raw,
        seen = seen,
    }
    input.handleKeyBoardEv = function(self, ev)
        local k = self.event_map[ev.code]
        if k then table.insert(seen, k .. ":" .. ev.value) end
    end
    return input
end
local queue = {}
local function schedule(fn) table.insert(queue, fn) end
local function flush() local q = queue; queue = {}; for _, f in ipairs(q) do f() end end
local function key(input, code, value) input:handleKeyBoardEv({ code = code, value = value }) end

-- Default: PREV2/NEXT2 only when unused
reset()
local inp = newInput()
local map = M.effectiveMap(nil, inp, true)
check("default maps PREV2/NEXT2", map["-28"] == "LPgBack" and map["-29"] == "LPgFwd")
check("no default without PocketBook", next(M.effectiveMap(nil, inp, false)) == nil)
check("no default in raw mode", next(M.effectiveMap(nil, newInput({ keymap = {} }), true)) == nil)
inp.event_map[-29] = "Home"
check("used code stays untouched", M.effectiveMap(nil, inp, true)["-29"] == nil)
check("saved mapping wins", M.effectiveMap({ ["-5"] = "LPgFwd" }, inp, true)["-28"] == nil)

-- Apply; the default survives applying
reset()
inp = newInput()
M.apply(inp, M.effectiveMap(nil, inp, true))
key(inp, -28, 1); key(inp, -29, 1)
check("left buttons turn pages", inp.seen[1] == "LPgBack:1" and inp.seen[2] == "LPgFwd:1")
check("default stable after apply", M.effectiveMap(nil, inp, true)["-28"] == "LPgBack")
key(inp, -24, 1)
check("right buttons unchanged", inp.seen[3] == "LPgBack:1")

-- Re-applying undoes old entries, the original comes back
reset()
inp = newInput({ keymap = { [104] = "LPgBack" } })
M.apply(inp, { ["104"] = "LPgFwd", ["200"] = "LPgBack" })
check("raw code overridden", inp.event_map[104] == "LPgFwd" and inp.event_map[200] == "LPgBack")
M.apply(inp, {})
check("raw keymap visible again", inp.event_map[104] == "LPgBack" and inp.event_map[200] == nil)
M.apply(inp, { ["-1"] = "Unsinn" })
check("unknown action ignored", inp.event_map[-1] == nil)

-- Learning: press captured, release swallowed, then normal
reset()
inp = newInput()
M.patch(inp, schedule)
local got
M.state.learn = function(code) got = code end
key(inp, 0x14a, 1)                       -- BTN_TOUCH does not count
check("touch button does not end learning", M.state.learn ~= nil)
key(inp, -28, 1); flush()
check("code learned", got == -28 and M.state.learn == nil)
key(inp, -28, 2); key(inp, -28, 0)
check("repeat/release swallowed", #inp.seen == 0)
key(inp, -24, 1)
check("normal afterwards", inp.seen[1] == "LPgBack:1")
M.patch(inp, schedule)
key(inp, -25, 1)
check("patching twice does not double", #inp.seen == 2)

-- Swap and names
local sw = M.swap({ ["-28"] = "LPgBack", ["-29"] = "LPgFwd" })
check("direction swapped", sw["-28"] == "LPgFwd" and sw["-29"] == "LPgBack")
check("code name InkView", M.codeName(-28) == "InkView PREV2 (-28)")
check("code name scan code", M.codeName(104) == "scan code 104")

-- Translations: every msgid used has a German entry
package.loaded.gettext = setmetatable({ current_lang = "de_DE" }, { __call = function(_, s) return s end })
package.loaded.pageturnbuttons_i18n = nil
local tr = require("pageturnbuttons_i18n")
for _, f in ipairs({ "main.lua", "_meta.lua" }) do
    local src = io.open(f):read("*a")
    for id in src:gmatch('_%("(.-)"%)') do
        id = id:gsub("\\n", "\n")
        check("de: " .. id, tr(id) ~= id)
    end
    for id in src:gmatch("_%(%[%[(.-)%]%]%)") do check("de: " .. id, tr(id) ~= id) end
end
for _, a in pairs(M.ACTIONS) do check("de: " .. a, tr(a) ~= a) end
check("T fills placeholders", M.T("%1 / %2", "a", 3) == "a / 3")

print(pass .. " ok, " .. fail .. " failed")
os.exit(fail == 0 and 0 or 1)
