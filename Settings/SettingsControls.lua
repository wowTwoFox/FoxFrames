local _, addon = ...

local DB = addon.DB

local SettingsLib = LibStub("LibEQOLSettingsMode-1.0")

local SettingsCommon = assert(addon.SettingsCommon, "FoxFrames: SettingsCommon missing (load order issue)")

function SettingsCommon:CreateCheckbox(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local name = (type(opts.name) == "string" and opts.name ~= "" and opts.name)
    local desc = (type(opts.desc) == "string" and opts.desc ~= "" and opts.desc)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    if not (path and name) then
        return nil
    end

    if not DB.storage then
        return nil
    end

    SettingsCommon.ValidateSettingsPath(path)

    local defaultCandidate = DB.storage:GetDefaultAtPath(path)
    if defaultCandidate == nil then
        defaultCandidate = DB.storage:GetValueAtPath(path)
    end

    local defaultValue = defaultCandidate == true

    return SettingsLib:CreateCheckbox(category, {
        key = path,
        name = name,
        default = defaultValue,
        get = function()
            local value = DB.storage:GetValueAtPath(path)
            if value == nil then
                return defaultValue
            end
            return value == true
        end,
        set = function(value)
            if DB.storage:SetValue(path, value == true) and onChanged then
                onChanged(value == true)
            end
        end,
        desc = desc,
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

function SettingsCommon:CreateDropdown(category, options)
    local opts = type(options) == "table" and options or {}
    local key = (type(opts.key) == "string" and opts.key ~= "" and opts.key) or nil
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local name = (type(opts.name) == "string" and opts.name ~= "" and opts.name)
    local desc = (type(opts.desc) == "string" and opts.desc ~= "" and opts.desc)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local values = (type(opts.values) == "table" and opts.values) or (type(opts.options) == "table" and opts.options)
    local optionfunc = type(opts.optionfunc) == "function" and opts.optionfunc or nil
    local sanitize = type(opts.sanitize) == "function" and opts.sanitize or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    -- Non-storage mode: allow callers to centralize dropdown creation without DB.storage.
    -- Requires a unique key plus explicit get/set functions.
    if not path then
        if not (key and name and (values or optionfunc)) then
            return nil
        end

        if not (type(opts.get) == "function" and type(opts.set) == "function") then
            return nil
        end

        return SettingsLib:CreateDropdown(category, {
            key = key,
            name = name,
            default = opts.default,
            values = values,
            order = opts.order,
            optionfunc = optionfunc,
            get = opts.get,
            set = opts.set,
            desc = desc,
            prefix = prefix,
            parent = opts.parent,
            parentCheck = opts.parentCheck,
            expandWith = opts.expandWith,
        })
    end

    if not (path and name and (values or optionfunc)) then
        return nil
    end

    if not DB.storage then
        return nil
    end

    SettingsCommon.ValidateSettingsPath(path)

    local defaultCandidate = DB.storage:GetDefaultAtPath(path)
    if defaultCandidate == nil then
        defaultCandidate = DB.storage:GetValueAtPath(path)
    end

    if defaultCandidate == nil then
        return nil
    end

    local defaultValue = defaultCandidate
    if sanitize then
        defaultValue = sanitize(defaultValue, defaultCandidate) or defaultCandidate
    end

    if defaultValue == nil then
        return nil
    end

    return SettingsLib:CreateDropdown(category, {
        key = path,
        name = name,
        default = defaultValue,
        values = values,
        order = opts.order,
        optionfunc = optionfunc,
        get = function()
            local value = DB.storage:GetValueAtPath(path)
            if value == nil then
                return defaultValue
            end

            if sanitize then
                value = sanitize(value, defaultValue)
            end

            if value == nil then
                return defaultValue
            end

            return value
        end,
        set = function(value)
            local newValue = value
            if sanitize then
                newValue = sanitize(newValue, defaultValue)
            end
            if newValue == nil then
                newValue = defaultValue
            end

            if DB.storage:SetValue(path, newValue) and onChanged then
                onChanged(newValue)
            end
        end,
        desc = desc,
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end

function SettingsCommon:CreateSlider(category, options)
    local opts = type(options) == "table" and options or {}
    local path = (type(opts.path) == "string" and opts.path ~= "" and opts.path)
    local name = (type(opts.name) == "string" and opts.name ~= "" and opts.name)
    local desc = (type(opts.desc) == "string" and opts.desc ~= "" and opts.desc)
    local prefix = (type(opts.prefix) == "string" and opts.prefix ~= "" and opts.prefix) or nil
    local min = type(opts.min) == "number" and opts.min or nil
    local max = type(opts.max) == "number" and opts.max or nil
    local step = type(opts.step) == "number" and opts.step or nil
    local formatter = type(opts.formatter) == "function" and opts.formatter or nil
    local sanitize = type(opts.sanitize) == "function" and opts.sanitize or nil
    local onChanged = type(opts.onChanged) == "function" and opts.onChanged or nil

    if not (path and name and min and max and step) then
        return nil
    end

    if not DB.storage then
        return nil
    end

    SettingsCommon.ValidateSettingsPath(path)

    local defaultCandidate = DB.storage:GetDefaultAtPath(path)
    if defaultCandidate == nil then
        defaultCandidate = DB.storage:GetValueAtPath(path)
    end
    if defaultCandidate == nil then
        defaultCandidate = min
    end

    local defaultValue = defaultCandidate
    if sanitize then
        defaultValue = sanitize(defaultValue, defaultCandidate)
    end
    if defaultValue == nil then
        defaultValue = defaultCandidate
    end

    return SettingsLib:CreateSlider(category, {
        key = path,
        name = name,
        default = defaultValue,
        min = min,
        max = max,
        step = step,
        formatter = formatter,
        get = function()
            local value = DB.storage:GetValueAtPath(path)
            if value == nil then
                return defaultValue
            end

            if sanitize then
                value = sanitize(value, defaultValue)
            end

            if value == nil then
                return defaultValue
            end

            return value
        end,
        set = function(value)
            local newValue = value
            if sanitize then
                newValue = sanitize(newValue, defaultValue)
            end
            if newValue == nil then
                newValue = defaultValue
            end

            if DB.storage:SetValue(path, newValue) and onChanged then
                onChanged(newValue)
            end
        end,
        desc = desc,
        prefix = prefix,
        parent = opts.parent,
        parentCheck = opts.parentCheck,
        expandWith = opts.expandWith,
    })
end
