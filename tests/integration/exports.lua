-- Appended to a private copy of the compiled bundle, never to the release.
-- cspell:ignore lualib
local lib = require("lualib_bundle")
if TRS_EDITION == "abp" then
    return {
        move = require("afterbirth").testFloor,
        result = require("legacyMenu").lastSearch,
        set = function() return lib.__TS__New(lib.Set) end,
    }
end
local menu = require("modConfigMenu")
return {
    locale = TRS_CASE == "languages" and require("localization") or nil,
    config = menu.config,
    result = menu.lastSearch,
    move = require("moveTreasure").moveTreasure,
    prefer = require("classicStart").preferredDestination,
    matches = require("quickStart").matchesRooms,
    set = function() return lib.__TS__New(lib.Set) end,
}
