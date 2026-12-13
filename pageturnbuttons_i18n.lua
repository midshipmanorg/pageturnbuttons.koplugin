--[[ Translations for the plugin's own strings.

KOReader only loads translations for its own text domain, not for plugins. This wrapper looks up
the plugin's strings in a small built-in table for the current UI language and falls back to
KOReader's gettext. To add a language, add a table keyed by the language prefix of
`gettext.current_lang`.
]]

local ok, gettext = pcall(require, "gettext")
if not ok then gettext = setmetatable({}, { __call = function(_, s) return s end }) end

local catalogs = {
    de = {
        ["Extra Page Turn Buttons"] = "Zusätzliche Blättertasten",
        ["Extra page turn buttons"] = "Zusätzliche Blättertasten",
        ["Makes extra hardware buttons turn pages, e.g. the left-hand buttons of the PocketBook Q. Learn a button: press it, done."] =
            "Belegt zusätzliche Hardwaretasten zum Blättern, z. B. die linken Tasten am PocketBook Q. Taste anlernen: drücken, fertig.",
        ["next page"] = "vorwärts blättern",
        ["previous page"] = "zurück blättern",
        ["next: %1"] = "vor: %1",
        ["previous: %1"] = "zurück: %1",
        ["No extra buttons assigned"] = "Keine zusätzlichen Tasten belegt",
        ["Learn button for next page"] = "Taste für „vorwärts“ anlernen",
        ["Learn button for previous page"] = "Taste für „zurück“ anlernen",
        ["Swap direction"] = "Richtung tauschen",
        ["Button test (show code)"] = "Tastentest (Code anzeigen)",
        ["Restore default"] = "Auf Vorgabe zurücksetzen",
        ["Press the button that should turn to the %1 now…\n\n(cancels after %2 seconds)"] =
            "Jetzt die Taste drücken, die %1 soll …\n\n(Abbruch nach %2 Sekunden)",
        ["Press a button…"] = "Eine Taste drücken …",
        ["No button detected. Maybe this button does not reach KOReader at all?"] =
            "Keine Taste erkannt. Sendet die Taste vielleicht gar kein Signal an KOReader?",
        ["%1 is already used by KOReader: %2.\n\nReassign it to “%3” anyway?"] =
            "%1 ist in KOReader schon belegt: %2.\n\nTrotzdem auf „%3“ umlegen?",
        ["Reassign"] = "Umlegen",
        ["%1\nFunction: %2"] = "%1\nFunktion: %2",
        ["none"] = "keine",
    },
}

local last_lang, last_cat

local function translate(msgid)
    local lang = gettext.current_lang or "C"
    if lang ~= last_lang then
        last_lang = lang
        last_cat = catalogs[lang:match("^(%a%a)") or ""]
    end
    local s = last_cat and last_cat[msgid]
    if s then return s end
    return gettext(msgid)
end

return translate
