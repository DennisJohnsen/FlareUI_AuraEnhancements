local addonName = ...
local flare = FlareUI
local prefix = "|cffffd100FlareUI - Aura enhancement:|r "
local minePrefix = "AuraEnhancementMine:"
local othersPrefix = "AuraEnhancementOthers:"

if not (flare and flare.AuraPolicy and flare.AuraGroups and flare.AuraLook and flare.UnitFrames) then
    print(prefix .. "Compatible FlareUI aura components were not found. The enhancement is disabled.")
    return
end

local policy, groups = flare.AuraPolicy, flare.AuraGroups
local originalLanes, originalAdd, originalUpdateSide = policy.UnitLanes, groups.Add, policy.UpdateSide
local pendingRefresh, refreshQueued = false, false
local pendingAuraOuterRestore = setmetatable({}, { __mode = "k" })
local editMode = LibStub("FlareEditMode", true)
local warnedEditMode = false
local editModeSettingsExtended = false

local function Scale()
    return FlareUI_AuraEnhancementDB and FlareUI_AuraEnhancementDB.scale or 140
end

local function HideOthersTimer()
    if not FlareUI_AuraEnhancementDB or FlareUI_AuraEnhancementDB.hideOthersTimer == nil then
        return true
    end
    return FlareUI_AuraEnhancementDB.hideOthersTimer == true
end

local function DimOthers()
    return FlareUI_AuraEnhancementDB and FlareUI_AuraEnhancementDB.dimOthers == true
end

local function CopyLane(lane)
    local copy = {}
    for key, value in pairs(lane) do copy[key] = value end
    return copy
end

local function DebuffsFirstAbove(settings)
    local place = settings and settings.buffs
    if not (place and place == settings.debuffs and place:find("^TOP")) then return false end
    if settings.auraOuter == "buffs" then return true end

    -- LayoutAuras reads auraOuter after lane generation; override it for this layout pass only.
    local pending = pendingAuraOuterRestore[settings]
    if pending then
        pending.previous = settings.auraOuter
    else
        pending = { previous = settings.auraOuter }
        pendingAuraOuterRestore[settings] = pending
        C_Timer.After(0, function()
            if settings.buffs == place and settings.debuffs == place and settings.auraOuter == "buffs" then
                settings.auraOuter = pending.previous
            end
            pendingAuraOuterRestore[settings] = nil
        end)
    end
    settings.auraOuter = "buffs"
    return true
end

-- Separate groups let Blizzard filter restricted auras and lay out differently sized icons.
function policy.UnitLanes(unit, settings, editing)
    local sharedTopPlace = settings and settings.buffs
    local debuffsFirst = DebuffsFirstAbove(settings)
    local lanes = originalLanes(unit, settings, editing)
    if debuffsFirst then
        local farIsDebuff = false
        for _, lane in ipairs(lanes) do
            if lane.place == sharedTopPlace and lane.isDebuff == farIsDebuff then
                lane.joinPrevious = false
                break
            end
        end
    end
    if unit ~= "target" or editing or (Scale() == 100 and not HideOthersTimer() and not DimOthers()) then return lanes end

    local result = {}
    for _, lane in ipairs(lanes) do
        if lane.isDebuff then
            local mine, others = CopyLane(lane), CopyLane(lane)
            mine.key = minePrefix .. lane.key
            mine.filter = "HARMFUL|PLAYER"
            mine.enemyFilter = lane.enemyFilter and mine.filter or nil
            others.key = othersPrefix .. lane.key
            others.filter = "HARMFUL|!PLAYER"
            others.enemyFilter = lane.enemyFilter and others.filter or nil
            others.auraEnhancementHideOnEnemy = lane.enemyFilter ~= nil
            others.joinPrevious = true
            result[#result + 1] = mine
            result[#result + 1] = others
        else
            result[#result + 1] = lane
        end
    end
    return result
end

function policy.UpdateSide(frame, unit)
    originalUpdateSide(frame, unit)
    if unit ~= "target" or not frame.auraLive then return end
    local enemy = policy.IsEnemy(unit)
    for _, record in ipairs(frame.auraLive.enemy) do
        if record.lane.auraEnhancementHideOnEnemy then
            record.container:SetAuraGroupEnabled(record.key, not enemy)
        end
    end
end

function groups.Add(container, store, lane, signature, filter, options)
    local mine = lane:sub(1, #minePrefix) == minePrefix
    local hideTimer = lane:sub(1, #othersPrefix) == othersPrefix and HideOthersTimer()
    local dimOthers = lane:sub(1, #othersPrefix) == othersPrefix and DimOthers()
    if not mine and not hideTimer and not dimOthers then
        return originalAdd(container, store, lane, signature, filter, options)
    end

    local db = flare.db.profile.unitframes
    local size = options.layout.elementWidth * (mine and Scale() / 100 or 1)
    local timer = hideTimer and "none" or (db.auraTimer or "none")
    local look = flare.AuraLook.ForUnit(size, true, false, db.auraStyle or "square", "both", timer, "target")
    if hideTimer then look.cellHeight = options.layout.elementHeight end
    local initialize = options.initializeFrame
    local modified = {}
    for key, value in pairs(options) do modified[key] = value end
    modified.layout = {}
    for key, value in pairs(options.layout) do modified.layout[key] = value end
    modified.layout.elementWidth = size
    modified.layout.elementHeight = look.cellHeight
    modified.initializeFrame = function(button)
        initialize(button)
        flare.AuraLook.Style(button, look)
        flare.AuraLook.Hook(button, look)
        button.FlareUI_Icon:SetVertexColor(dimOthers and 0.25 or 1, dimOthers and 0.25 or 1, dimOthers and 0.25 or 1)
    end
    return originalAdd(container, store, lane, signature .. "|AuraEnhancement:" .. Scale() .. ":" .. tostring(hideTimer) .. ":" .. tostring(dimOthers), filter, modified)
end

local function Refresh()
    if InCombatLockdown() then
        pendingRefresh = true
        return
    end
    pendingRefresh = false
    flare.UnitFrames:Refresh()
end

local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0, function()
        refreshQueued = false
        Refresh()
    end)
end

local function SetScale(value)
    value = math.max(50, math.min(150, math.floor(value + 0.5)))
    if value ~= Scale() then
        FlareUI_AuraEnhancementDB.scale = value
        QueueRefresh()
    end
end

local function BuildEditModeSettings()
    local sectionName, isOpen = "Aura Enhancements", false
    local function IsHidden()
        return not isOpen
    end
    local settings = {
        {
            name = sectionName,
            kind = editMode.SettingType.Expander,
            default = false,
            editSection = sectionName,
            get = function() return isOpen end,
            set = function(_, value, fromReset)
                if not fromReset then isOpen = value and true or false end
            end,
        },
    }
    local function AddSetting(setting)
        setting.hidden = IsHidden
        setting.inSection = sectionName
        setting.ownHidden = false
        setting.openSection = function() isOpen = true end
        settings[#settings + 1] = setting
    end
    AddSetting({
        name = "Show Only Timers on My Debuffs",
        desc = "Hide timer text on target debuffs that are not yours. The cooldown swipe remains visible.",
        kind = editMode.SettingType.Checkbox,
        default = true,
        get = HideOthersTimer,
        set = function(_, value)
            FlareUI_AuraEnhancementDB.hideOthersTimer = value
            QueueRefresh()
        end,
    })
    AddSetting({
        name = "Dim Other Debuffs",
        desc = "Darken the icons of target debuffs that are not yours.",
        kind = editMode.SettingType.Checkbox,
        default = false,
        get = DimOthers,
        set = function(_, value)
            FlareUI_AuraEnhancementDB.dimOthers = value
            QueueRefresh()
        end,
    })
    AddSetting({
        name = "My Debuff Size (%)",
        desc = "Your debuff size relative to Debuff Size. Your debuffs appear first, and the maximum applies separately to yours and others. Edit Mode samples keep their normal size.",
        kind = editMode.SettingType.Slider,
        default = 140, minValue = 50, maxValue = 150, valueStep = 1,
        formatter = function(value) return value end,
        get = Scale,
        set = function(_, value) SetScale(value) end,
    })
    return settings
end

local function AddEditModeSetting()
    if editModeSettingsExtended then return end
    if not (editMode and editMode.ExtendFrameSettings and editMode.SettingType) then
        if not warnedEditMode then
            warnedEditMode = true
            print(prefix .. "FlareEditMode does not support extending the target frame's settings.")
        end
        return
    end
    local frame = FlareUI_UnitFramesAPI and FlareUI_UnitFramesAPI:GetFrame("target")
    if not frame then return end
    editModeSettingsExtended = editMode:ExtendFrameSettings(frame, BuildEditModeSettings)
    if editModeSettingsExtended and editMode.RefreshFrameSettings then
        editMode:RefreshFrameSettings(frame)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, loaded)
    if event == "ADDON_LOADED" and loaded == addonName then
        if type(FlareUI_AuraEnhancementDB) ~= "table" then FlareUI_AuraEnhancementDB = {} end
        local scale = FlareUI_AuraEnhancementDB.scale
        if type(scale) ~= "number" or scale ~= scale then scale = 140 end
        FlareUI_AuraEnhancementDB.scale = math.max(50, math.min(150, math.floor(scale + 0.5)))
        if type(FlareUI_AuraEnhancementDB.hideOthersTimer) ~= "boolean" then
            FlareUI_AuraEnhancementDB.hideOthersTimer = true
        end
        if type(FlareUI_AuraEnhancementDB.dimOthers) ~= "boolean" then
            FlareUI_AuraEnhancementDB.dimOthers = false
        end
        if editMode and editMode.RegisterCallback then
            editMode:RegisterCallback("enter", AddEditModeSetting)
        end
    elseif event == "PLAYER_LOGIN" then
        AddEditModeSetting()
    elseif event == "PLAYER_REGEN_ENABLED" and pendingRefresh then
        Refresh()
    end
end)
