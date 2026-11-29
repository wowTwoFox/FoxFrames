local _, addon = ...

local RETAIL_DATA_RESET_VERSION = 1

function addon.DB:PrepareSavedVariables()
    if addon.ClientFlavor.interface < 100000 then
        return false
    end
    local saved = _G.FoxFramesDB
    local version = type(saved) == "table" and rawget(saved, "retailDataResetVersion")
    if type(version) == "number" and version >= RETAIL_DATA_RESET_VERSION then
        return false
    end
    local hadSavedData = (type(saved) == "table" and next(saved) ~= nil)
        or (type(_G.FoxFramesGlobalsDB) == "table" and next(_G.FoxFramesGlobalsDB) ~= nil)
    -- Reset before either AceDB instance holds references to the saved tables.
    _G.FoxFramesDB = { retailDataResetVersion = RETAIL_DATA_RESET_VERSION }
    _G.FoxFramesGlobalsDB = {}
    return hadSavedData == true
end
