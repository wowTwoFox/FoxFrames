local _, addon = ...

local Utils = assert(addon and addon.Utils, "FoxFrames: Utils missing (load order issue)")

local function CapturePointDefaults(frame)
    if not (frame and frame.GetPoint) then
        return nil
    end

    local defaults = {}

    if frame.GetNumPoints then
        local okNum, numPoints = pcall(frame.GetNumPoints, frame)
        if okNum and type(numPoints) == "number" and numPoints > 0 then
            local points = {}
            for i = 1, numPoints do
                local okPoint, point, relativeTo, relativePoint, xOfs, yOfs = pcall(frame.GetPoint, frame, i)
                if okPoint and point then
                    local args = { n = 5, point, relativeTo, relativePoint, xOfs, yOfs }
                    points[#points + 1] = args
                end
            end

            if #points > 0 then
                defaults.points = points
                return defaults
            end
        end
    end

    local okPoint, point, relativeTo, relativePoint, xOfs, yOfs = pcall(frame.GetPoint, frame, 1)
    if okPoint and point then
        local args = { n = 5, point, relativeTo, relativePoint, xOfs, yOfs }
        defaults.points = {
            args,
        }
        return defaults
    end
    return nil
end

local function InstallSafeFrameAnchoringHooks(frame)
    if not (frame and frame.SetPoint and frame.ClearAllPoints) then
        return
    end

    if frame._ffSafeAnchoringHooksInstalled == true then
        return
    end
    frame._ffSafeAnchoringHooksInstalled = true
end

local function EnsureRevertingPointState(frame)
    if not frame then
        return
    end

    if frame._ffSafeAnchoringHooksInstalled ~= true then
        local defaults = CapturePointDefaults(frame)
        if type(defaults) ~= "table" then
            defaults = {}
        end
        if type(defaults.points) ~= "table" then
            defaults.points = {}
        end
        frame._ffPointDefaults = defaults
        InstallSafeFrameAnchoringHooks(frame)
    elseif type(frame._ffPointDefaults) ~= "table" then
        frame._ffPointDefaults = { points = {} }
    elseif type(frame._ffPointDefaults.points) ~= "table" then
        frame._ffPointDefaults.points = {}
    end
end

function Utils:RevertingClearAllPoints(frame)
    if not (frame and frame.ClearAllPoints and frame.SetPoint) then
        return false
    end

    EnsureRevertingPointState(frame)

    frame._ffSafeAnchoringInternal = true
    local ok = pcall(frame.ClearAllPoints, frame)
    frame._ffSafeAnchoringInternal = false

    if ok then
        frame._ffPointCustomized = true
    end

    return ok == true
end

function Utils:SetRevertingPoint(frame, ...)
    if not (frame and frame.ClearAllPoints and frame.SetPoint) then
        return false
    end

    EnsureRevertingPointState(frame)

    frame._ffSafeAnchoringInternal = true
    local ok = pcall(frame.SetPoint, frame, ...)
    frame._ffSafeAnchoringInternal = false

    if ok then
        frame._ffPointCustomized = true
    end

    return ok == true
end

local function CaptureFontDefaults(fontString)
    if not (fontString and fontString.GetFont) then
        return nil
    end

    local okFont, fontFile, size, flags = pcall(fontString.GetFont, fontString)
    if not okFont then
        return nil
    end

    local n = flags ~= nil and 3 or 2
    return { n = n, fontFile, size, flags }
end

local function CaptureFontColorDefaults(fontString)
    if not (fontString and fontString.GetTextColor) then
        return nil
    end

    local okColor, r, g, b, a = pcall(fontString.GetTextColor, fontString)
    if not okColor then
        return nil
    end

    local n = (issecretvalue and issecretvalue(a)) and 4 or (a ~= nil and 4 or 3)
    return { n = n, r, g, b, a }
end

local function InstallRevertingFontHooks(fontString)
    if not fontString then
        return
    end

    if fontString._ffSafeFontHooksInstalled == true then
        return
    end
    fontString._ffSafeFontHooksInstalled = true
end

local function InstallRevertingFontColorHooks(fontString)
    if not fontString then
        return
    end

    if fontString._ffSafeFontColorHooksInstalled == true then
        return
    end
    fontString._ffSafeFontColorHooksInstalled = true
end

function Utils:SetRevertingFont(fontString, ...)
    if not (fontString and fontString.SetFont) then
        return false
    end

    if fontString._ffSafeFontHooksInstalled ~= true then
        if fontString.GetFont then
            local defaults = CaptureFontDefaults(fontString)
            if type(defaults) == "table" then
                fontString._ffFontDefaults = defaults
            end
        end
        InstallRevertingFontHooks(fontString)
    end

    fontString._ffSafeFontInternal = true
    local ok = pcall(fontString.SetFont, fontString, ...)
    fontString._ffSafeFontInternal = false

    if ok then
        fontString._ffFontCustomized = true
    end

    return ok == true
end

function Utils:RevertCustomFont(fontString)
    if not (fontString and fontString.SetFont) then
        return false
    end

    local args = fontString._ffFontDefaults
    if type(args) ~= "table" then
        return false
    end

    local n = args.n
    if type(n) ~= "number" or n <= 0 then
        return false
    end

    fontString._ffSafeFontInternal = true
    pcall(fontString.SetFont, fontString, unpack(args, 1, n))
    fontString._ffSafeFontInternal = false

    fontString._ffFontCustomized = false
    return true
end

function Utils:SetRevertingTextColor(fontString, ...)
    if not (fontString and fontString.SetTextColor) then
        return false
    end

    if fontString._ffSafeFontColorHooksInstalled ~= true then
        local defaults = CaptureFontColorDefaults(fontString)
        if type(defaults) ~= "table" then
            return false
        end
        fontString._ffFontColorDefaults = defaults
        InstallRevertingFontColorHooks(fontString)
    end

    fontString._ffSafeFontInternal = true
    local ok = pcall(fontString.SetTextColor, fontString, ...)
    fontString._ffSafeFontInternal = false

    if ok then
        fontString._ffFontColorCustomized = true
    end

    return ok == true
end

function Utils:RevertCustomFontColor(fontString)
    if not (fontString and fontString.SetTextColor) then
        return false
    end

    local args = fontString._ffFontColorDefaults
    if type(args) ~= "table" then
        return false
    end

    local n = args.n
    if type(n) ~= "number" or n <= 0 then
        return false
    end

    fontString._ffSafeFontInternal = true
    local ok, err = pcall(fontString.SetTextColor, fontString, unpack(args, 1, n))
    fontString._ffSafeFontInternal = false

    if not ok then
        Utils:Log("ERROR: restoring text color failed", err)
        return false
    end
    fontString._ffFontColorCustomized = false
    return true
end

function Utils:RevertCustomPoint(frame)
    if not (frame and frame.ClearAllPoints and frame.SetPoint) then
        return false
    end

    local defaults = frame._ffPointDefaults
    if defaults == nil then
        return false
    end

    local points = type(defaults.points) == "table" and defaults.points or {}

    frame._ffSafeAnchoringInternal = true

    local allOk = true
    local okClear = pcall(frame.ClearAllPoints, frame)
    if not okClear then
        frame._ffSafeAnchoringInternal = false
        return false
    end

    Utils:Log("Reverting to default point for frame", {
        frame = frame,
        points = points
    })

    for i, args in ipairs(points) do
        local n = type(args) == "table" and args.n
        if type(n) == "number" and n > 0 then
            local okPoint, err = pcall(frame.SetPoint, frame, unpack(args, 1, n))
            if not okPoint then
                allOk = false
                Utils:Log("ERROR: SetPoint", {
                    frame = frame,
                    index = i,
                    args = args,
                    error = err,
                })
            end
        end
    end

    frame._ffSafeAnchoringInternal = false

    if allOk then
        frame._ffPointCustomized = false
    end

    return allOk
end
