-- TRUECHANCEONLYHERE | Username / UserID Avatar Skin Copier
-- Standalone extraction of the target lookup + HumanoidDescription copy workflow.
-- Intended for a LocalScript in an environment where avatar appearance APIs are available.

local Players = game:GetService("Players")
local UserService = game:GetService("UserService")
local LocalPlayer = Players.LocalPlayer

local function getDescription(userId)
    local ok, result = pcall(function()
        return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
    end)
    if not ok then
        ok, result = pcall(function()
            return Players:GetHumanoidDescriptionFromUserId(userId)
        end)
    end
    if not ok or not result then
        error("Could not load avatar description: " .. tostring(result), 0)
    end
    return result
end

local function resolveTarget(input)
    local text = tostring(input or ""):match("^%s*(.-)%s*$")
    text = text:gsub("^@", "")
    if text == "" then return nil, "Enter a username or numeric UserId." end

    local userId = tonumber(text)
    local username
    if userId then
        if userId <= 0 or userId % 1 ~= 0 then
            return nil, "UserId must be a positive whole number."
        end
        local ok, name = pcall(function()
            return Players:GetNameFromUserIdAsync(userId)
        end)
        if not ok then return nil, "UserId not found or Roblox service unavailable." end
        username = name
    else
        if not text:match("^[%w_]+$") or #text < 3 or #text > 20 then
            return nil, "Enter a valid Roblox username or numeric UserId."
        end
        -- Prefer exact live player match, then resolve through Roblox username API.
        for _, player in ipairs(Players:GetPlayers()) do
            if player.Name:lower() == text:lower() then
                userId, username = player.UserId, player.Name
                break
            end
        end
        if not userId then
            local ok, id = pcall(function()
                return Players:GetUserIdFromNameAsync(text)
            end)
            if not ok or type(id) ~= "number" or id <= 0 then
                return nil, "Username not found or Roblox service unavailable."
            end
            userId = id
            username = text
        end
    end
    return {UserId = userId, Username = username}
end

local busy = false
local function copyAvatar(input, rigChoice)
    if busy then return false, "Already loading an avatar." end
    busy = true
    local target, resolveError = resolveTarget(input)
    if not target then busy = false; return false, resolveError end

    local ok, description = pcall(getDescription, target.UserId)
    if not ok then busy = false; return false, tostring(description) end

    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then
        description:Destroy()
        busy = false
        return false, "Your character has no Humanoid."
    end

    -- R15 path: build a genuine R15 model from the fetched description so all
    -- segmented limbs, body proportions, layered accessories and animation IDs
    -- are represented by Roblox's R15 rig builder. The R6/current path below is
    -- intentionally kept as the original ApplyDescription logic.
    local applied, applyError
    if rigChoice == "R15" then
        local model
        applied, applyError = pcall(function()
            model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
            assert(model and model:FindFirstChildOfClass("Humanoid"), "R15 model build failed")
            model.Name = LocalPlayer.Name
            local oldCharacter = LocalPlayer.Character
            local oldRoot = oldCharacter and oldCharacter:FindFirstChild("HumanoidRootPart")
            local newRoot = model:FindFirstChild("HumanoidRootPart")
            if oldRoot and newRoot then newRoot.CFrame = oldRoot.CFrame end
            model.Parent = workspace
            LocalPlayer.Character = model
            if oldCharacter and oldCharacter ~= model then oldCharacter:Destroy() end
        end)
        if not applied and model then pcall(function() model:Destroy() end) end
    else
        -- ORIGINAL R6 / current-rig apply path — deliberately unchanged.
        applied, applyError = pcall(function()
            humanoid:ApplyDescriptionReset(description)
        end)
        if not applied then
            applied, applyError = pcall(function()
                humanoid:ApplyDescription(description)
            end)
        end
    end
    description:Destroy()
    busy = false
    if not applied then return false, "Apply failed: " .. tostring(applyError) end
    return true, string.format("Copied %s avatar: %s (UserId %d)", rigChoice or "current rig", target.Username, target.UserId)
end

-- Minimal standalone UI; replace this block with your preferred GUI if desired.
local gui = Instance.new("ScreenGui")
gui.Name = "TRUECHANCEONLYHERE_SkinCopier"
gui.ResetOnSpawn = false
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Name = "Main"
frame.Size = UDim2.fromOffset(350, 390)
frame.Position = UDim2.new(0.5, -175, 0.5, -195)
frame.BackgroundColor3 = Color3.fromRGB(25, 29, 35)
frame.BorderSizePixel = 0
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 28)
title.Position = UDim2.fromOffset(10, 8)
title.BackgroundTransparency = 1
title.Text = "Username / UserId Skin Copier"
title.TextColor3 = Color3.fromRGB(235, 242, 250)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.Parent = frame

local input = Instance.new("TextBox")
input.Size = UDim2.new(1, -24, 0, 34)
input.Position = UDim2.fromOffset(12, 42)
input.BackgroundColor3 = Color3.fromRGB(40, 46, 55)
input.TextColor3 = Color3.fromRGB(255, 255, 255)
input.PlaceholderText = "Username or numeric UserId"
input.PlaceholderColor3 = Color3.fromRGB(160, 170, 182)
input.ClearTextOnFocus = false
input.Font = Enum.Font.Gotham
input.TextSize = 13
input.Parent = frame
Instance.new("UICorner", input).CornerRadius = UDim.new(0, 7)


local rigButton = Instance.new("TextButton")
rigButton.Size = UDim2.new(1, -24, 0, 28)
rigButton.Position = UDim2.fromOffset(12, 80)
rigButton.BackgroundColor3 = Color3.fromRGB(40, 46, 55)
rigButton.TextColor3 = Color3.fromRGB(225, 235, 245)
rigButton.Text = "Rig: R15  |  Tap to switch"
rigButton.Font = Enum.Font.GothamMedium
rigButton.TextSize = 12
rigButton.Parent = frame
Instance.new("UICorner", rigButton).CornerRadius = UDim.new(0, 7)
local selectedRig = "R15"
rigButton.Activated:Connect(function()
    selectedRig = selectedRig == "R15" and "R6" or "R15"
    rigButton.Text = "Rig: " .. selectedRig .. "  |  Tap to switch"
end)

local button = Instance.new("TextButton")
button.Size = UDim2.new(1, -24, 0, 34)
button.Position = UDim2.fromOffset(12, 114)
button.BackgroundColor3 = Color3.fromRGB(65, 170, 135)
button.TextColor3 = Color3.fromRGB(255, 255, 255)
button.Text = "COPY AVATAR"
button.Font = Enum.Font.GothamBold
button.TextSize = 13
button.Parent = frame
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 7)

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -24, 0, 25)
status.Position = UDim2.fromOffset(12, 152)
status.BackgroundTransparency = 1
status.Text = "Enter a username or UserId."
status.TextColor3 = Color3.fromRGB(180, 190, 202)
status.Font = Enum.Font.Gotham
status.TextSize = 11
status.TextWrapped = true
status.Parent = frame

-- Live server roster: tap a player row to copy their avatar directly.
local rosterTitle = Instance.new("TextLabel")
rosterTitle.Size = UDim2.new(1, -100, 0, 22)
rosterTitle.Position = UDim2.fromOffset(12, 184)
rosterTitle.BackgroundTransparency = 1
rosterTitle.Text = "Players in this server"
rosterTitle.TextColor3 = Color3.fromRGB(220, 230, 240)
rosterTitle.Font = Enum.Font.GothamBold
rosterTitle.TextSize = 12
rosterTitle.TextXAlignment = Enum.TextXAlignment.Left
rosterTitle.Parent = frame

local refreshRoster = Instance.new("TextButton")
refreshRoster.Size = UDim2.fromOffset(76, 22)
refreshRoster.Position = UDim2.new(1, -88, 0, 184)
refreshRoster.BackgroundColor3 = Color3.fromRGB(48, 58, 70)
refreshRoster.TextColor3 = Color3.fromRGB(225, 235, 245)
refreshRoster.Text = "REFRESH"
refreshRoster.Font = Enum.Font.GothamBold
refreshRoster.TextSize = 10
refreshRoster.Parent = frame
Instance.new("UICorner", refreshRoster).CornerRadius = UDim.new(0, 6)

local roster = Instance.new("ScrollingFrame")
roster.Name = "ServerPlayerList"
roster.Size = UDim2.new(1, -24, 0, 158)
roster.Position = UDim2.fromOffset(12, 210)
roster.BackgroundColor3 = Color3.fromRGB(32, 37, 45)
roster.BorderSizePixel = 0
roster.ScrollBarThickness = 5
roster.CanvasSize = UDim2.new(0, 0, 0, 0)
roster.Parent = frame
Instance.new("UICorner", roster).CornerRadius = UDim.new(0, 7)
local rosterLayout = Instance.new("UIListLayout")
rosterLayout.Padding = UDim.new(0, 4)
rosterLayout.SortOrder = Enum.SortOrder.LayoutOrder
rosterLayout.Parent = roster
local rosterPadding = Instance.new("UIPadding")
rosterPadding.PaddingTop = UDim.new(0, 5)
rosterPadding.PaddingLeft = UDim.new(0, 5)
rosterPadding.PaddingRight = UDim.new(0, 5)
rosterPadding.Parent = roster

local function refreshPlayers()
    for _, child in ipairs(roster:GetChildren()) do
        if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end
    end
    local list = Players:GetPlayers()
    table.sort(list, function(a, b) return a.Name:lower() < b.Name:lower() end)
    if #list == 0 then
        local empty = Instance.new("TextLabel")
        empty.Size = UDim2.new(1, -8, 0, 28)
        empty.BackgroundTransparency = 1
        empty.Text = "No players found"
        empty.TextColor3 = Color3.fromRGB(160, 170, 182)
        empty.Font = Enum.Font.Gotham
        empty.TextSize = 11
        empty.Parent = roster
    end
    for index, targetPlayer in ipairs(list) do
        local row = Instance.new("TextButton")
        row.Name = "Player_" .. targetPlayer.UserId
        row.Size = UDim2.new(1, -8, 0, 29)
        row.LayoutOrder = index
        row.BackgroundColor3 = Color3.fromRGB(43, 50, 60)
        row.TextColor3 = Color3.fromRGB(235, 242, 250)
        row.Text = string.format("  %s  |  ID: %d  |  COPY", targetPlayer.DisplayName, targetPlayer.UserId)
        row.TextXAlignment = Enum.TextXAlignment.Left
        row.Font = Enum.Font.GothamMedium
        row.TextSize = 11
        row.Parent = roster
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)
        row.Activated:Connect(function()
            input.Text = tostring(targetPlayer.UserId)
            button.Active = false
            button.Text = "LOADING..."
            status.TextColor3 = Color3.fromRGB(230, 210, 140)
            status.Text = "Copying " .. targetPlayer.Name .. "..."
            local success, message = copyAvatar(targetPlayer.UserId, selectedRig)
            status.Text = message
            status.TextColor3 = success and Color3.fromRGB(120, 225, 175) or Color3.fromRGB(255, 145, 145)
            button.Active = true
            button.Text = "COPY AVATAR"
        end)
    end
    task.defer(function()
        roster.CanvasSize = UDim2.new(0, 0, 0, rosterLayout.AbsoluteContentSize.Y + 10)
    end)
end
refreshRoster.Activated:Connect(refreshPlayers)
Players.PlayerAdded:Connect(refreshPlayers)
Players.PlayerRemoving:Connect(refreshPlayers)
refreshPlayers()

button.Activated:Connect(function()
    button.Active = false
    button.Text = "LOADING..."
    status.TextColor3 = Color3.fromRGB(230, 210, 140)
    status.Text = "Fetching avatar..."
    local ok, message = copyAvatar(input.Text, selectedRig)
    status.Text = message
    status.TextColor3 = ok and Color3.fromRGB(120, 225, 175) or Color3.fromRGB(255, 145, 145)
    button.Active = true
    button.Text = "COPY AVATAR"
end)

-- Expose the core functions for integration into another GUI.
_G.TRUECHANCEONLYHERE_SkinCopier = {
    ResolveTarget = resolveTarget,
    GetDescription = getDescription,
    CopyAvatar = copyAvatar,
    GUI = gui,
}
