--[[
Extra Page Turn Buttons: make additional hardware buttons turn pages.

KOReader translates key codes into names like "LPgFwd" via Device.input.event_map.
Codes missing from that map are silently dropped by Input:handleKeyBoardEv. On the
PocketBook Q (PB5084) the left-hand buttons send such unknown codes. This plugin adds
them to event_map as
  LPgFwd  = next page, LPgBack = previous page
(both are bound to page turning in ReaderPaging and ReaderRolling).

Without a saved mapping, PocketBook devices get a default: IV_KEY_PREV2 (-28) =
previous, IV_KEY_NEXT2 (-29) = next, but only if KOReader does not use these codes
already. The reliable way is learning: press the button, pick the direction.

Codes: negative in InkView mode (−IV_KEY_*), Linux scan codes in raw mode.
]]

local Device = require("device")
local _ = require("pageturnbuttons_i18n")

local M = {}

M.SETTING = "pageturnbuttons_map"
M.ACTIONS = { LPgFwd = "next page", LPgBack = "previous page" }
M.DEFAULTS = { ["-28"] = "LPgBack", ["-29"] = "LPgFwd" }

local IV_NAMES = {
    [-1] = "POWER", [-6] = "ZOOMOUT", [-7] = "ZOOMIN", [-10] = "OK",
    [-17] = "UP", [-18] = "DOWN", [-19] = "LEFT", [-20] = "RIGHT",
    [-21] = "MINUS", [-22] = "PLUS", [-23] = "MENU", [-24] = "PREV",
    [-25] = "NEXT", [-26] = "HOME", [-27] = "BACK", [-28] = "PREV2",
    [-29] = "NEXT2", [-30] = "MUSIC",
}

-- Session-wide state: the plugin is instantiated per view (file manager, reader),
-- but there is only one Device.input.
M.state = { patched = false, learn = nil, swallow = {}, orig = {}, applied = {} }

--- Replace %1, %2 … in a (translated) string.
function M.T(fmt, ...)
    local args = { ... }
    return (fmt:gsub("%%(%d)", function(i) return tostring(args[tonumber(i)]) end))
end

function M.actionText(action)
    return M.ACTIONS[action] and _(M.ACTIONS[action]) or action
end

function M.codeName(code)
    if code < 0 then
        return "InkView " .. (IV_NAMES[code] or "?") .. " (" .. code .. ")"
    end
    return "scan code " .. code
end

-- Touch and stylus buttons (BTN_*, 0x100–0x15f) are not keys
function M.isButtonCode(code)
    return code >= 0x100 and code <= 0x15f
end

--- Mapping in effect: the saved one, otherwise the default for unused codes.
function M.effectiveMap(saved, input, is_pocketbook)
    if saved then return saved end
    local map = {}
    if is_pocketbook and input and not input.raw_input then
        for code_s, action in pairs(M.DEFAULTS) do
            local code = tonumber(code_s)
            -- free = KOReader does not know the code (our own entries do not count)
            local free = M.state.applied[code] and not M.state.orig[code]
                or (not M.state.applied[code] and input.event_map[code] == nil)
            if free then
                map[code_s] = action
            end
        end
    end
    return map
end

--- Write the mapping into event_map; undo the plugin's previous entries first.
function M.apply(input, map)
    local st = M.state
    if not input or not input.event_map then return end
    for code in pairs(st.applied) do
        rawset(input.event_map, code, st.orig[code] or nil)
    end
    st.applied = {}
    for code_s, action in pairs(map) do
        local code = tonumber(code_s)
        if code and M.ACTIONS[action] then
            if st.orig[code] == nil then
                st.orig[code] = rawget(input.event_map, code) or false
            end
            rawset(input.event_map, code, action)
            st.applied[code] = true
        end
    end
end

--- Wrap handleKeyBoardEv: in learning mode, capture the next key press.
function M.patch(input, schedule)
    local st = M.state
    if st.patched or not input or type(input.handleKeyBoardEv) ~= "function" then return end
    local orig = input.handleKeyBoardEv
    input.handleKeyBoardEv = function(self, ev)
        if st.learn and not M.isButtonCode(ev.code) then
            if ev.value == 1 then
                local cb = st.learn
                st.learn = nil
                st.swallow[ev.code] = true  -- the release still belongs to learning
                schedule(function() cb(ev.code) end)
            end
            return
        end
        if st.swallow[ev.code] and ev.value ~= 1 then
            if ev.value == 0 then st.swallow[ev.code] = nil end
            return
        end
        return orig(self, ev)
    end
    st.patched = true
end

function M.swap(map)
    local out = {}
    for code_s, action in pairs(map) do
        out[code_s] = action == "LPgFwd" and "LPgBack" or "LPgFwd"
    end
    return out
end

-- Without KOReader (tests) the module ends here.
if not Device or not Device.input then
    return M
end

local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local logger = require("logger")

local T = M.T
local LEARN_SECS = 15

local function savedMap()
    return G_reader_settings:readSetting(M.SETTING)
end

local function currentMap()
    return M.effectiveMap(savedMap(), Device.input, Device:isPocketBook())
end

local function applyCurrent()
    M.apply(Device.input, currentMap())
end

local function schedule(fn) UIManager:nextTick(fn) end

-- Hook in once at load time, so the buttons work without opening the menu
M.patch(Device.input, schedule)
applyCurrent()

local PageTurnButtons = WidgetContainer:extend{
    name = "pageturnbuttons",
    is_doc_only = false,
}

function PageTurnButtons:init()
    M.patch(Device.input, schedule)
    applyCurrent()
    self.ui.menu:registerToMainMenu(self)
end

--- Wait for the next key press; cb(code), or cancel after LEARN_SECS.
local function waitForKey(text, cb)
    local msg = InfoMessage:new{ text = text, dismissable = false }
    UIManager:show(msg)
    local cancel
    cancel = function()
        if M.state.learn then
            M.state.learn = nil
            UIManager:close(msg)
            UIManager:show(InfoMessage:new{ text = _("No button detected. Maybe this button does not reach KOReader at all?"), timeout = 4 })
        end
    end
    M.state.learn = function(code)
        UIManager:unschedule(cancel)
        UIManager:close(msg)
        cb(code)
    end
    UIManager:scheduleIn(LEARN_SECS, cancel)
end

local function describe(code)
    local cur = Device.input.event_map[code]
    if cur == nil then return _("none") end
    return M.actionText(cur) .. (M.state.applied[code] and " (" .. _("Extra Page Turn Buttons") .. ")" or "")
end

local function store(map)
    G_reader_settings:saveSetting(M.SETTING, map)
    applyCurrent()
end

local function learn(action, touchmenu)
    waitForKey(T(_("Press the button that should turn to the %1 now…\n\n(cancels after %2 seconds)"), M.actionText(action), LEARN_SECS), function(code)
        local map = {}
        for k, v in pairs(currentMap()) do map[k] = v end
        local function commit()
            map[tostring(code)] = action
            store(map)
            UIManager:show(InfoMessage:new{ text = M.codeName(code) .. "\n→ " .. M.actionText(action), timeout = 3 })
            if touchmenu then touchmenu:updateItems() end
        end
        local cur = Device.input.event_map[code]
        if cur ~= nil and not M.state.applied[code] then
            UIManager:show(ConfirmBox:new{
                text = T(_("%1 is already used by KOReader: %2.\n\nReassign it to “%3” anyway?"), M.codeName(code), M.actionText(cur), M.actionText(action)),
                ok_text = _("Reassign"),
                ok_callback = commit,
            })
        else
            commit()
        end
    end)
end

function PageTurnButtons:addToMainMenu(menu_items)
    menu_items.pageturnbuttons = {
        text = _("Extra page turn buttons"),
        sorting_hint = "physical_buttons_setup",
        sub_item_table_func = function()
            return {
                {
                    text_func = function()
                        local parts = {}
                        for code_s, action in pairs(currentMap()) do
                            local name = M.codeName(tonumber(code_s))
                            table.insert(parts, action == "LPgFwd" and T(_("next: %1"), name) or T(_("previous: %1"), name))
                        end
                        table.sort(parts)
                        return #parts > 0 and table.concat(parts, " · ") or _("No extra buttons assigned")
                    end,
                    enabled_func = function() return false end,
                    separator = true,
                },
                {
                    text = _("Learn button for next page"),
                    keep_menu_open = true,
                    callback = function(touchmenu) learn("LPgFwd", touchmenu) end,
                },
                {
                    text = _("Learn button for previous page"),
                    keep_menu_open = true,
                    callback = function(touchmenu) learn("LPgBack", touchmenu) end,
                },
                {
                    text = _("Swap direction"),
                    keep_menu_open = true,
                    enabled_func = function() return next(currentMap()) ~= nil end,
                    callback = function(touchmenu)
                        store(M.swap(currentMap()))
                        if touchmenu then touchmenu:updateItems() end
                    end,
                    separator = true,
                },
                {
                    text = _("Button test (show code)"),
                    keep_menu_open = true,
                    callback = function()
                        waitForKey(_("Press a button…"), function(code)
                            logger.info("PageTurnButtons: button test", code, Device.input.event_map[code])
                            UIManager:show(InfoMessage:new{
                                text = T(_("%1\nFunction: %2"), M.codeName(code), describe(code)),
                                timeout = 5,
                            })
                        end)
                    end,
                },
                {
                    text = _("Restore default"),
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        G_reader_settings:delSetting(M.SETTING)
                        applyCurrent()
                        if touchmenu then touchmenu:updateItems() end
                    end,
                },
            }
        end,
    }
end

return PageTurnButtons
