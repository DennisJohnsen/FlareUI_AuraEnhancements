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
local editMode = LibStub("FlareEditMode", true)
local warnedEditMode = false

local function Scale()
    return FlareUI_AuraEnhancementDB and FlareUI_AuraEnhancementDB.scale or 140
end

local function HideOthersTimer()
    if not FlareUI_AuraEnhancementDB or FlareUI_AuraEnhancementDB.hideOthersTimer == nil then
        return true
    end
    return FlareUI_AuraEnhancementDB.hideOthersTimer == true
end

local function CopyLane(lane)
    local copy = {}
    for key, value in pairs(lane) do copy[key] = value end
    return copy
end

-- Separate groups let Blizzard filter restricted auras and lay out differently sized icons.
function policy.UnitLanes(unit, settings, editing)
    local lanes = originalLanes(unit, settings, editing)
    if unit ~= "target" or editing or (Scale() == 100 and not HideOthersTimer()) then return lanes end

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
    if not mine and not hideTimer then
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
    end
    return originalAdd(container, store, lane, signature .. "|AuraEnhancement:" .. Scale() .. ":" .. tostring(hideTimer), filter, modified)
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

local function AddEditModeSetting()
    local frame = FlareUI_UnitFramesAPI and FlareUI_UnitFramesAPI:GetFrame("target")
    if not frame then return end
    local settings = editMode and editMode.GetFrameSettings and editMode:GetFrameSettings(frame)
    local inAuras = false
    if settings then
        for _, setting in ipairs(settings) do
            if setting.auraEnhancementSetting then return end
        end
        local sizeIndex, orderIndex
        for index, setting in ipairs(settings) do
            if setting.editSection then inAuras = setting.editSection == "Auras" end
            if inAuras and setting.name == flare.L["Debuff Size"] then
                sizeIndex = index
            elseif inAuras and setting.name == flare.L["Reverse Order"] then
                orderIndex = index
            end
        end
        if sizeIndex and orderIndex then
            local hidden = settings[sizeIndex].hidden
            table.insert(settings, orderIndex + 1, {
                name = "Show Only Timers on My Debuffs",
                desc = "Hide timer text on target debuffs that are not yours. The cooldown swipe remains visible.",
                kind = editMode.SettingType.Checkbox,
                default = true,
                get = HideOthersTimer,
                set = function(_, value)
                    FlareUI_AuraEnhancementDB.hideOthersTimer = value
                    QueueRefresh()
                end,
                hidden = hidden,
                auraEnhancementSetting = true,
            })
            if orderIndex < sizeIndex then sizeIndex = sizeIndex + 1 end
            table.insert(settings, sizeIndex + 1, {
                name = "My Debuff Size (%)",
                desc = "Your debuff size relative to Debuff Size. Your debuffs appear first, and the maximum applies separately to yours and others. Edit Mode samples keep their normal size.",
                kind = editMode.SettingType.Slider,
                default = 140, minValue = 50, maxValue = 150, valueStep = 1,
                formatter = function(value) return value end,
                get = Scale,
                set = function(_, value) SetScale(value) end,
                hidden = hidden,
                auraEnhancementSetting = true,
            })
            return
        end
    end
    if not warnedEditMode then
        warnedEditMode = true
        print(prefix .. "Could not add the target frame's Edit Mode settings. Check compatibility with your FlareUI version.")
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
        if editMode and editMode.RegisterCallback then
            editMode:RegisterCallback("enter", AddEditModeSetting)
        end
    elseif event == "PLAYER_LOGIN" then
        AddEditModeSetting()
    elseif event == "PLAYER_REGEN_ENABLED" and pendingRefresh then
        Refresh()
    end
end)
