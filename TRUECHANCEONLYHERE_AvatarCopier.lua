--[[
    TRUECHANCEONLYHERE - Virtual Avatar Copier
    WindUI interface | R6 ApplyDescriptionReset baseline | R15 model rebuild
    Saves virtual skins inside Copier_SavedProfiles.json under the "VirtualSkins" key.
    Existing Copier profile keys are preserved when the file is read and rewritten.

    Executor requirements: loadstring, game:HttpGet, readfile/writefile/isfile (or equivalents).
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local WINDOW_TITLE = "TRUECHANCEONLYHERE"
local SAVE_FILE = "Copier_SavedProfiles.json"
local WINDUI_URL = "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"

local function notify(title, content, duration)
    pcall(function()
        if WindUI and WindUI.Notify then
            WindUI:Notify({
                Title = title or WINDOW_TITLE,
                Content = content or "",
                Duration = duration or 3
            })
        end
    end)
end

local function readProfiles()
    local data = {}
    if isfile and isfile(SAVE_FILE) then
        local ok, raw = pcall(readfile, SAVE_FILE)
        if ok and type(raw) == "string" and raw ~= "" then
            local decodedOk, decoded = pcall(function()
                return HttpService:JSONDecode(raw)
            end)
            if decodedOk and type(decoded) == "table" then
                data = decoded
            end
        end
    end

    -- Keep the legacy Copier profile structure intact.
    data.Version = data.Version or 4
    data.Favorites = data.Favorites or {}
    data.Recent = data.Recent or {}
    data.Looks = data.Looks or {}
    data.Settings = data.Settings or {}
    data.Auto = data.Auto or {}
    data.Promo = data.Promo or {}
    data.ShopFavorites = data.ShopFavorites or {}
    data.EmoteSets = data.EmoteSets or {}
    data.ItemTweaks = data.ItemTweaks or {}
    data.MenuLook = data.MenuLook or {}
    data.VirtualSkins = data.VirtualSkins or {}
    return data
end

local function writeProfiles(data)
    if not writefile then
        error("Executor does not support writefile.")
    end
    local encoded = HttpService:JSONEncode(data)
    writefile(SAVE_FILE, encoded)
end

local Profiles = readProfiles()

local function saveProfiles()
    local ok, err = pcall(writeProfiles, Profiles)
    if not ok then
        notify("Save error", tostring(err), 5)
        return false
    end
    return true
end

local function encodeValue(value)
    local kind = typeof(value)
    if kind == "Color3" then
        return {__type = "Color3", r = value.R, g = value.G, b = value.B}
    elseif kind == "EnumItem" then
        return {__type = "EnumItem", enum = tostring(value.EnumType), name = value.Name}
    elseif kind == "Vector3" then
        return {__type = "Vector3", x = value.X, y = value.Y, z = value.Z}
    elseif kind == "CFrame" then
        return {__type = "CFrame", components = {value:GetComponents()}}
    elseif kind == "NumberRange" then
        return {__type = "NumberRange", min = value.Min, max = value.Max}
    elseif kind == "BrickColor" then
        return {__type = "BrickColor", number = value.Number}
    elseif kind == "table" then
        local out = {}
        for k, v in pairs(value) do
            local ok, converted = pcall(encodeValue, v)
            if ok then out[k] = converted end
        end
        return out
    elseif kind == "number" or kind == "string" or kind == "boolean" or value == nil then
        return value
    end
    return nil
end

local function decodeValue(value)
    if type(value) ~= "table" then return value end
    if value.__type == "Color3" then
        return Color3.new(value.r or 0, value.g or 0, value.b or 0)
    elseif value.__type == "Vector3" then
        return Vector3.new(value.x or 0, value.y or 0, value.z or 0)
    elseif value.__type == "CFrame" and type(value.components) == "table" then
        return CFrame.new(unpack(value.components))
    elseif value.__type == "NumberRange" then
        return NumberRange.new(value.min or 0, value.max or 0)
    elseif value.__type == "BrickColor" then
        return BrickColor.new(value.number or 1)
    elseif value.__type == "EnumItem" then
        local enumName = tostring(value.enum or ""):match("Enum%.(.+)")
        if enumName and value.name then
            local enumType = Enum[enumName]
            if enumType then
                local ok, result = pcall(function() return enumType[value.name] end)
                if ok then return result end
            end
        end
        return nil
    end
    local out = {}
    for k, v in pairs(value) do out[k] = decodeValue(v) end
    return out
end

local function descriptionToData(description)
    local data = {Properties = {}, Accessories = {}}
    for property, value in pairs(description:GetProperties()) do
        local ok, converted = pcall(encodeValue, value)
        if ok and converted ~= nil then
            data.Properties[property] = converted
        end
    end
    local ok, accessories = pcall(function()
        return description:GetAccessories(true)
    end)
    if ok and type(accessories) == "table" then
        for _, accessory in ipairs(accessories) do
            local item = {}
            for k, v in pairs(accessory) do
                local good, converted = pcall(encodeValue, v)
                if good and converted ~= nil then item[k] = converted end
            end
            table.insert(data.Accessories, item)
        end
    end
    return data
end

local function dataToDescription(data)
    local description = Instance.new("HumanoidDescription")
    for property, value in pairs(data.Properties or {}) do
        local decoded = decodeValue(value)
        if decoded ~= nil then
            pcall(function() description[property] = decoded end)
        end
    end
    if type(data.Accessories) == "table" and #data.Accessories > 0 then
        local accessories = {}
        for _, item in ipairs(data.Accessories) do
            local converted = {}
            for k, v in pairs(item) do converted[k] = decodeValue(v) end
            table.insert(accessories, converted)
        end
        pcall(function() description:SetAccessories(accessories, true) end)
    end
    return description
end

local function getDescriptionForUser(userId)
    local ok, result = pcall(function()
        return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
    end)
    if not ok then
        ok, result = pcall(function()
            return Players:GetHumanoidDescriptionFromUserId(userId)
        end)
    end
    if not ok or not result then
        error("Không lấy được avatar: " .. tostring(result))
    end
    return result
end

local function createR15Model(description)
    local ok, model = pcall(function()
        return Players:CreateHumanoidModelFromDescriptionAsync(
            description,
            Enum.HumanoidRigType.R15
        )
    end)
    if not ok then
        ok, model = pcall(function()
            return Players:CreateHumanoidModelFromDescription(
                description,
                Enum.HumanoidRigType.R15
            )
        end)
    end
    if not ok or not model then
        error("Không tạo được model R15: " .. tostring(model))
    end

    -- Preserve asset IDs on accessories for copier-style accessory identification.
    pcall(function()
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        local applied = humanoid and humanoid:FindFirstChildOfClass("HumanoidDescription")
        for _, item in ipairs(applied and applied:GetChildren() or {}) do
            if item.ClassName == "AccessoryDescription" then
                pcall(function()
                    local accessory = item:GetAppliedInstance()
                    if typeof(accessory) == "Instance"
                        and accessory:IsA("Accessory")
                        and tonumber(item.AssetId) then
                        accessory:SetAttribute("Lyra_AssetId", tonumber(item.AssetId))
                    end
                end)
            end
        end
    end)
    return model
end

local function applyAvatar(description)
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then error("Không tìm thấy Humanoid của nhân vật.") end

    if humanoid.RigType == Enum.HumanoidRigType.R6 then
        -- R6 baseline: keep ApplyDescriptionReset first, then ApplyDescription fallback.
        local applied, applyError = pcall(function()
            humanoid:ApplyDescriptionReset(description)
        end)
        if not applied then
            applied, applyError = pcall(function()
                humanoid:ApplyDescription(description)
            end)
        end
        if not applied then error("Không áp dụng được skin R6: " .. tostring(applyError)) end
        return "R6"
    end

    -- R15 follows the copier model-rebuild approach.
    local oldCharacter = character
    local oldRoot = oldCharacter:FindFirstChild("HumanoidRootPart")
    local oldPivot = oldCharacter:GetPivot()
    local model = createR15Model(description)
    local newHumanoid = model:FindFirstChildOfClass("Humanoid")
    local newRoot = model:FindFirstChild("HumanoidRootPart")
    if not newHumanoid or not newRoot then
        model:Destroy()
        error("Model R15 thiếu Humanoid hoặc HumanoidRootPart.")
    end

    model.Name = LocalPlayer.Name
    model:PivotTo(oldPivot)
    model.Parent = workspace
    LocalPlayer.Character = model
    if oldCharacter and oldCharacter ~= model then
        task.defer(function()
            if oldCharacter.Parent then oldCharacter:Destroy() end
        end)
    end
    return "R15"
end

local function getCurrentDescription()
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then error("Không tìm thấy nhân vật hiện tại.") end
    local ok, description = pcall(function()
        return humanoid:GetAppliedDescription()
    end)
    if not ok or not description then
        error("Không đọc được HumanoidDescription hiện tại: " .. tostring(description))
    end
    return description
end

local function cleanName(name)
    name = tostring(name or "Skin"):gsub("[%c]", ""):sub(1, 40)
    if name == "" then name = "Skin" end
    return name
end

local function saveSkin(name)
    name = cleanName(name)
    local description = getCurrentDescription()
    local entry = {
        Name = name,
        CreatedAt = os.time(),
        RigType = (LocalPlayer.Character
            and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            and LocalPlayer.Character:FindFirstChildOfClass("Humanoid").RigType.Name) or "Unknown",
        Description = descriptionToData(description)
    }
    Profiles.VirtualSkins[name] = entry
    if saveProfiles() then
        notify("Đã lưu skin", name .. " → " .. SAVE_FILE)
    end
end

local function applySavedSkin(name)
    local entry = Profiles.VirtualSkins[name]
    if not entry then error("Không tìm thấy skin: " .. tostring(name)) end
    local description
    if entry.Description then
        description = dataToDescription(entry.Description)
    elseif entry.UserId then
        description = getDescriptionForUser(tonumber(entry.UserId))
    else
        error("Dữ liệu skin không hợp lệ.")
    end
    local rig = applyAvatar(description)
    description:Destroy()
    notify("Đã áp dụng skin", name .. " (" .. rig .. ")")
end

local function copyFromUser(userText)
    local userId = tonumber(userText)
    if not userId then
        local ok, id = pcall(function()
            return Players:GetUserIdFromNameAsync(tostring(userText))
        end)
        if not ok then error("Không tìm thấy username: " .. tostring(userText)) end
        userId = id
    end
    local description = getDescriptionForUser(userId)
    local rig = applyAvatar(description)
    description:Destroy()
    notify("Copy thành công", "UserId " .. tostring(userId) .. " • " .. rig)
end

local function listSkinNames()
    local names = {}
    for name in pairs(Profiles.VirtualSkins) do
        table.insert(names, name)
    end
    table.sort(names)
    return names
end

-- Load WindUI
local loaded, winduiResult = pcall(function()
    return loadstring(game:HttpGet(WINDUI_URL))()
end)
if not loaded or not winduiResult then
    warn("[TRUECHANCEONLYHERE] WindUI load failed: " .. tostring(winduiResult))
    return
end
WindUI = winduiResult

local Window = WindUI:CreateWindow({
    Title = WINDOW_TITLE,
    Icon = "shirt",
    Author = "make by truechanceonlyhere",
    Folder = "TRUECHANCEONLYHERE",
    Size = UDim2.fromOffset(560, 430),
    Transparent = true,
    Theme = "Dark",
    Resizable = true,
    SideBarWidth = 170,
    ScrollBarEnabled = true
})

local CopyTab = Window:Tab({
    Title = "Avatar Copier",
    Icon = "copy"
})
local SaveTab = Window:Tab({
    Title = "Saved Skins",
    Icon = "bookmark"
})
local InfoTab = Window:Tab({
    Title = "Information",
    Icon = "info"
})

local selectedSkin = nil
local usernameInput = ""
local skinNameInput = "My Skin"

CopyTab:Input({
    Title = "Username / UserId",
    Desc = "Nhập username Roblox hoặc UserId",
    Value = "",
    Placeholder = "Username hoặc 123456",
    Callback = function(value)
        usernameInput = value
    end
})

CopyTab:Button({
    Title = "Copy Avatar",
    Desc = "Lấy avatar và áp dụng theo rig hiện tại",
    Callback = function()
        task.spawn(function()
            local ok, err = pcall(copyFromUser, usernameInput)
            if not ok then notify("Copy thất bại", tostring(err), 5) end
        end)
    end
})

CopyTab:Input({
    Title = "Tên skin khi lưu",
    Desc = "Tên sẽ hiển thị trong Saved Skins",
    Value = skinNameInput,
    Placeholder = "My Skin",
    Callback = function(value)
        skinNameInput = value
    end
})

CopyTab:Button({
    Title = "Save Current Skin",
    Desc = "Lưu avatar hiện tại vào Copier_SavedProfiles.json",
    Callback = function()
        task.spawn(function()
            local ok, err = pcall(saveSkin, skinNameInput)
            if not ok then notify("Không lưu được", tostring(err), 5) end
        end)
    end
})

CopyTab:Button({
    Title = "Refresh Saved Skins",
    Desc = "Cập nhật danh sách skin đã lưu",
    Callback = function()
        Profiles = readProfiles()
        notify("Đã làm mới", tostring(#listSkinNames()) .. " skin")
    end
})

local function refreshSavedTab()
    SaveTab:Paragraph({
        Title = "Saved file",
        Desc = SAVE_FILE .. " • key: VirtualSkins"
    })
    for _, name in ipairs(listSkinNames()) do
        SaveTab:Button({
            Title = name,
            Desc = "Áp dụng skin đã lưu",
            Callback = function()
                task.spawn(function()
                    local ok, err = pcall(applySavedSkin, name)
                    if not ok then notify("Load thất bại", tostring(err), 5) end
                end)
            end
        })
        SaveTab:Button({
            Title = "Delete: " .. name,
            Desc = "Xóa skin này khỏi danh sách",
            Callback = function()
                Profiles.VirtualSkins[name] = nil
                if saveProfiles() then
                    notify("Đã xóa", name)
                end
            end
        })
    end
    if #listSkinNames() == 0 then
        SaveTab:Paragraph({
            Title = "Chưa có skin",
            Desc = "Copy avatar hoặc lưu skin hiện tại trước."
        })
    end
end

refreshSavedTab()

InfoTab:Paragraph({
    Title = "Rig handling",
    Desc = "R15: tạo model từ HumanoidDescription theo cách Copier. R6: ApplyDescriptionReset, fallback ApplyDescription."
})
InfoTab:Paragraph({
    Title = "Save compatibility",
    Desc = "Skin riêng được lưu ở VirtualSkins. Các mục Version, Favorites, Recent, Looks, Settings và các key Copier cũ được giữ lại khi ghi file."
})
InfoTab:Paragraph({
    Title = "Creator",
    Desc = "TRUECHANCEONLYHERE"
})

notify(WINDOW_TITLE, "Loaded • " .. tostring(#listSkinNames()) .. " saved skins", 4)
