local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local UserService = game:GetService("UserService")
local MarketplaceService = game:GetService("MarketplaceService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local player = LocalPlayer
local lp = LocalPlayer

local TITLE_NAME = "服装"
local AUTHOR_TEXT = "make by truechanceonlyhere"
local SAVE_FILE = "SavedSkins_TRUE.json"

local Config = {
	VirtualSkin = true,
	AutoReapply = true,
	SkipMorph = true,
	AnimResync = true,
}

if type(_G.TRUE_SkinMono_Cleanup) == "function" then pcall(_G.TRUE_SkinMono_Cleanup) end
_G.TRUE_SkinMono_Gen = (_G.TRUE_SkinMono_Gen or 0) + 1
local SCRIPT_GEN = _G.TRUE_SkinMono_Gen
local function isAlive() return _G.TRUE_SkinMono_Gen == SCRIPT_GEN end

local SavedSkins = {}
local AccessoryClones = {}
local SelectedSkinName = nil
local ActiveSkinName = nil
local ActiveSkinData = nil

local activeGen = 0
local charConns = {}
local allConns = {}
local morphPausedUntil = 0
local statusParagraph = nil
local rebuildSavedTab = nil
local copierBusy = false

local MORPH_KEYWORDS = { "morph", "transform", "disguise", "shift", "fuse", "evol", "titan", "boss" }
local BD = {
	Head = 1, HumanoidRootPart = 1, UpperTorso = 1, LowerTorso = 1,
	LeftFoot = 1, LeftLowerLeg = 1, LeftUpperLeg = 1, RightFoot = 1, RightLowerLeg = 1, RightUpperLeg = 1,
	LeftHand = 1, LeftLowerArm = 1, LeftUpperArm = 1, RightHand = 1, RightLowerArm = 1, RightUpperArm = 1,
	Torso = 1, ["Left Arm"] = 1, ["Right Arm"] = 1, ["Left Leg"] = 1, ["Right Leg"] = 1,
}

local function regConn(conn)
	table.insert(allConns, conn)
	return conn
end

local function clearCharConns()
	for i = #charConns, 1, -1 do
		pcall(function() charConns[i]:Disconnect() end)
		charConns[i] = nil
	end
end

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local function applyMonoTheme()
	pcall(function()
		WindUI:AddTheme({
			Name = "Mono",
			Accent = Color3.fromRGB(240, 240, 240),
			Dialog = Color3.fromRGB(16, 16, 16),
			Outline = Color3.fromRGB(68, 68, 68),
			Text = Color3.fromRGB(244, 244, 244),
			Placeholder = Color3.fromRGB(130, 130, 130),
			Background = Color3.fromRGB(10, 10, 10),
			Button = Color3.fromRGB(26, 26, 26),
			Icon = Color3.fromRGB(225, 225, 225),
		})
		WindUI:SetTheme("Mono")
	end)
end
applyMonoTheme()

local function notify(title, content, duration)
	pcall(function()
		WindUI:Notify({
			Title = tostring(title),
			Content = tostring(content),
			Icon = "sparkles",
			Duration = duration or 3,
		})
	end)
end

local function setStatus(msg)
	local s = tostring(msg)
	if statusParagraph then pcall(function() statusParagraph:SetDesc(s) end) end
end

local function colorToTbl(c)
	if typeof(c) ~= "Color3" then return { 255, 226, 205 } end
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function tblToColor(t)
	if type(t) ~= "table" then return Color3.fromRGB(255, 226, 205) end
	return Color3.fromRGB(tonumber(t[1]) or 255, tonumber(t[2]) or 226, tonumber(t[3]) or 205)
end

local function toAssetUrl(v)
	local s = tostring(v or "")
	if s == "" or s == "0" then return "" end
	if string.find(s, "rbxassetid://", 1, true) or string.find(s, "http", 1, true) then return s end
	local num = string.match(s, "(%d+)")
	return num and ("rbxassetid://" .. num) or ""
end

local function saveSkinsToDisk()
	if not (writefile and HttpService) then return false end
	return pcall(function() writefile(SAVE_FILE, HttpService:JSONEncode(SavedSkins)) end)
end

local function loadSkinsFromDisk()
	if not (isfile and readfile and HttpService) then return end
	local ok, data = pcall(function()
		if isfile(SAVE_FILE) then return HttpService:JSONDecode(readfile(SAVE_FILE)) end
	end)
	if ok and type(data) == "table" then SavedSkins = data end
end

local Rig = {}
function Rig.links(model)
	local links = {}
	local function add(object, a, b, c0, c1, transform)
		if a and b and a:IsA("BasePart") and b:IsA("BasePart") and a:IsDescendantOf(model) and b:IsDescendantOf(model) then
			table.insert(links, { Object = object, A = a, B = b, C0 = c0, C1 = c1, Transform = transform or CFrame.new() })
		end
	end
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("JointInstance") then
			add(item, item.Part0, item.Part1, item.C0, item.C1, item:IsA("Motor6D") and item.Transform or nil)
		elseif item:IsA("WeldConstraint") then
			local a, b = item.Part0, item.Part1
			if a and b then add(item, a, b, a.CFrame:ToObjectSpace(b.CFrame), CFrame.new()) end
		elseif item:IsA("AnimationConstraint") or item:IsA("RigidConstraint") then
			local a, b = item.Attachment0, item.Attachment1
			if a and b then add(item, a.Parent, b.Parent, a.CFrame, b.CFrame, item:IsA("AnimationConstraint") and item.Transform or nil) end
		end
	end
	return links
end

function Rig.reachable(model, pose)
	local root = model:FindFirstChild("HumanoidRootPart")
	assert(root and root:IsA("BasePart"), "Model has no HumanoidRootPart.")
	local known = { [root] = true }
	local links = Rig.links(model)
	for _ = 1, #links + 1 do
		local changed = false
		for _, link in ipairs(links) do
			local a, b = link.A, link.B
			if known[a] and not known[b] then
				if pose then b.CFrame = a.CFrame * link.C0 * link.Transform * link.C1:Inverse() end
				known[b] = true; changed = true
			elseif known[b] and not known[a] then
				if pose then a.CFrame = b.CFrame * link.C1 * link.Transform:Inverse() * link.C0:Inverse() end
				known[a] = true; changed = true
			end
		end
		if not changed then break end
	end
	return known
end

local R6Rest = {}
do
	local function turn(...) return CFrame.new(0, 0, 0, ...) end
	local back, right, left = turn(-1, 0, 0, 0, 0, 1, 0, 1, 0), turn(0, 0, 1, 0, 1, 0, -1, 0, 0), turn(0, 0, -1, 0, 1, 0, 1, 0, 0)
	R6Rest = {
		Head = { A = "Torso", R = back, P0 = function(t) return Vector3.new(0, t.Y / 2, 0) end, P1 = function(_, b) return Vector3.new(0, -b.Y / 2, 0) end },
		Torso = { A = "HumanoidRootPart", R = back, P0 = function() return Vector3.zero end, P1 = function() return Vector3.zero end },
		["Right Arm"] = { A = "Torso", R = right, P0 = function(t) return Vector3.new(t.X / 2, t.Y / 4, 0) end, P1 = function(_, b) return Vector3.new(-b.X / 2, b.Y / 4, 0) end },
		["Left Arm"] = { A = "Torso", R = left, P0 = function(t) return Vector3.new(-t.X / 2, t.Y / 4, 0) end, P1 = function(_, b) return Vector3.new(b.X / 2, b.Y / 4, 0) end },
		["Right Leg"] = { A = "Torso", R = right, P0 = function(t) return Vector3.new(t.X / 2, -t.Y / 2, 0) end, P1 = function(_, b) return Vector3.new(b.X / 2, b.Y / 2, 0) end },
		["Left Leg"] = { A = "Torso", R = left, P0 = function(t) return Vector3.new(-t.X / 2, -t.Y / 2, 0) end, P1 = function(_, b) return Vector3.new(-b.X / 2, b.Y / 2, 0) end },
	}
end

local function getTrueRigType(ch)
	if not ch then return nil end
	if ch:FindFirstChild("UpperTorso") then return Enum.HumanoidRigType.R15 end
	if ch:FindFirstChild("Torso") then return Enum.HumanoidRigType.R6 end
	local hm = ch:FindFirstChildOfClass("Humanoid")
	return hm and hm.RigType or nil
end

local function repairR6Joints(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local torso = char and char:FindFirstChild("Torso")
	if not (root and torso) then return end
	for name, spec in pairs(R6Rest) do
		local part = char:FindFirstChild(name)
		local parent = char:FindFirstChild(spec.A)
		if part and parent and part:IsA("BasePart") and parent:IsA("BasePart") then
			local motor = torso:FindFirstChild(name) or part:FindFirstChildWhichIsA("Motor6D")
			if motor and motor:IsA("Motor6D") then
				motor.Part0 = parent
				motor.Part1 = part
				motor.C0 = CFrame.new(spec.P0(parent.Size, part.Size)) * spec.R
				motor.C1 = CFrame.new(spec.P1(parent.Size, part.Size)) * spec.R
			end
		end
	end
end

local function hasMorphKeyword(name)
	local low = string.lower(tostring(name or ""))
	for _, kw in ipairs(MORPH_KEYWORDS) do
		if string.find(low, kw, 1, true) then return true end
	end
	return false
end

local function isMorphPartCandidate(obj)
	if not obj or not obj:IsA("BasePart") then return false end
	if hasMorphKeyword(obj.Name) then return true end
	local parent = obj.Parent
	if parent and (parent:IsA("Model") or parent:IsA("Folder")) and hasMorphKeyword(parent.Name) then return true end
	return false
end

local function isCharacterMorphed(char, skinData)
	if not Config.SkipMorph or not char then return false, nil end
	if os.clock() < morphPausedUntil then return true, "Morph cooldown" end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and skinData then
		if skinData.rigType and hum.RigType.Name ~= skinData.rigType then return true, "Rig changed (" .. hum.RigType.Name .. ")" end
		if tonumber(skinData.baseMaxHealth) and math.abs(hum.MaxHealth - skinData.baseMaxHealth) > 1 then return true, "HP changed" end
	end
	if char:GetAttribute("Morphed") == true or char:GetAttribute("IsMorph") == true or hasMorphKeyword(char.Name) then
		return true, "Morph attribute/name"
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root then
		for _, d in ipairs(Workspace:GetDescendants()) do
			if isMorphPartCandidate(d) and (d.Position - root.Position).Magnitude <= 7 then
				return true, "Near morph part"
			end
		end
	end
	return false, nil
end

local function cleanupVirtualSkin(char)
	local oldFolder = Workspace:FindFirstChild("VirtualSkin_" .. player.Name)
	if oldFolder then pcall(function() oldFolder:Destroy() end) end
	local target = char or player.Character
	if target then
		for _, child in ipairs(target:GetChildren()) do
			if child.Name == "VirtualAcc" or child.Name == "SpawnedAcc" or string.sub(child.Name, 1, 11) == "SpawnedAcc_" then
				pcall(function() child:Destroy() end)
			end
		end
		local head = target:FindFirstChild("Head")
		if head then
			for _, d in ipairs(head:GetChildren()) do
				if d:IsA("Decal") then pcall(function() d.Transparency = 0 end) end
			end
		end
	end
end

local function hideOriginalFaces(head, keepDecal)
	if not head then return end
	for _, d in ipairs(head:GetChildren()) do
		if d:IsA("Decal") and d ~= keepDecal then pcall(function() d.Transparency = 1 end) end
	end
end

local function getAccessoryAssetId(acc)
	for _, attr in ipairs({ "AssetId", "Id", "ItemId", "AccessoryId", "CatalogId", "Lyra_AssetId" }) do
		local v = acc:GetAttribute(attr)
		if v and tonumber(v) then return tonumber(v) end
	end
	for _, d in ipairs(acc:GetDescendants()) do
		if d:IsA("IntValue") or d:IsA("NumberValue") then
			local n = string.lower(d.Name)
			if string.find(n, "asset", 1, true) or string.find(n, "id", 1, true) then
				if tonumber(d.Value) then return tonumber(d.Value) end
			end
		end
	end
	return nil
end

local function sanitizeAccessory(acc)
	for _, d in ipairs(acc:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false; d.Massless = true; d.Anchored = false
			pcall(function() d.LocalTransparencyModifier = 0 end)
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			pcall(function() d:Destroy() end)
		end
	end
end

local function captureCurrentSkin(char, skinName)
	char = char or player.Character
	if not char then return nil, "No character" end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return nil, "No humanoid" end

	local data = {
		rigType = (getTrueRigType(char) or hum.RigType).Name,
		baseMaxHealth = hum.MaxHealth,
		bodyColors = {},
		shirt = "", pants = "", tshirt = "", face = "",
		headMesh = nil, bodyMeshes = {}, r15Parts = {}, scales = {}, accessories = {},
	}

	local bc = char:FindFirstChildOfClass("BodyColors")
	if bc then
		data.bodyColors = {
			Head = colorToTbl(bc.HeadColor3), Torso = colorToTbl(bc.TorsoColor3),
			LeftArm = colorToTbl(bc.LeftArmColor3), RightArm = colorToTbl(bc.RightArmColor3),
			LeftLeg = colorToTbl(bc.LeftLegColor3), RightLeg = colorToTbl(bc.RightLegColor3),
		}
	end

	local shirt = char:FindFirstChildOfClass("Shirt")
	if shirt then data.shirt = toAssetUrl(shirt.ShirtTemplate) end
	local pants = char:FindFirstChildOfClass("Pants")
	if pants then data.pants = toAssetUrl(pants.PantsTemplate) end
	local tshirt = char:FindFirstChildOfClass("ShirtGraphic")
	if tshirt then data.tshirt = toAssetUrl(tshirt.Graphic) end

	local head = char:FindFirstChild("Head")
	if head then
		for _, d in ipairs(head:GetChildren()) do
			if d:IsA("Decal") and string.lower(d.Name) == "face" then
				data.face = toAssetUrl(d.Texture)
			elseif d:IsA("SpecialMesh") then
				data.headMesh = {
					meshType = d.MeshType.Name, meshId = toAssetUrl(d.MeshId), textureId = toAssetUrl(d.TextureId),
					scale = { d.Scale.X, d.Scale.Y, d.Scale.Z }, offset = { d.Offset.X, d.Offset.Y, d.Offset.Z },
				}
			end
		end
	end

	for _, cm in ipairs(char:GetChildren()) do
		if cm:IsA("CharacterMesh") then
			table.insert(data.bodyMeshes, {
				bodyPart = cm.BodyPart.Name, meshId = cm.MeshId,
				baseTextureId = cm.BaseTextureId, overlayTextureId = cm.OverlayTextureId,
			})
		end
	end

	if data.rigType == "R15" then
		for _, name in ipairs({ "BodyDepthScale", "BodyHeightScale", "BodyProportionScale", "BodyTypeScale", "BodyWidthScale", "HeadScale" }) do
			local v = hum:FindFirstChild(name)
			if v and v:IsA("NumberValue") then data.scales[name] = v.Value end
		end
		for _, part in ipairs(char:GetChildren()) do
			if part:IsA("MeshPart") and part.Name ~= "HumanoidRootPart" then
				data.r15Parts[part.Name] = {
					meshId = toAssetUrl(part.MeshId), textureId = toAssetUrl(part.TextureID),
					color = colorToTbl(part.Color), transparency = part.Transparency,
				}
			end
		end
	else
		for _, name in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
			local p = char:FindFirstChild(name)
			if p and p:IsA("BasePart") then data.r15Parts[name] = { transparency = p.Transparency } end
		end
	end

	local clones = {}
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle") or acc:FindFirstChildWhichIsA("BasePart", true)
			if handle then
				local okClone, cloned = pcall(function() return acc:Clone() end)
				if okClone and cloned then table.insert(clones, cloned) end
				local att = handle:FindFirstChildWhichIsA("Attachment")
				local attachName = att and att.Name or ""
				local attachTo = "Head"
				if attachName ~= "" then
					for _, bp in ipairs(char:GetChildren()) do
						if bp:IsA("BasePart") and bp:FindFirstChild(attachName) then attachTo = bp.Name; break end
					end
				end
				local sm = handle:FindFirstChildOfClass("SpecialMesh")
				table.insert(data.accessories, {
					name = acc.Name, assetId = getAccessoryAssetId(acc), attachTo = attachTo, attachName = attachName,
					isMeshPart = handle:IsA("MeshPart"),
					meshId = handle:IsA("MeshPart") and toAssetUrl(handle.MeshId) or (sm and toAssetUrl(sm.MeshId) or ""),
					textureId = handle:IsA("MeshPart") and toAssetUrl(handle.TextureID) or (sm and toAssetUrl(sm.TextureId) or ""),
					size = { handle.Size.X, handle.Size.Y, handle.Size.Z }, color = colorToTbl(handle.Color),
					material = handle.Material.Name, transparency = handle.Transparency,
					meshScale = sm and { sm.Scale.X, sm.Scale.Y, sm.Scale.Z } or nil,
					meshOffset = sm and { sm.Offset.X, sm.Offset.Y, sm.Offset.Z } or nil,
					attCF = att and { att.CFrame:GetComponents() } or nil,
				})
			end
		end
	end

	if skinName then AccessoryClones[skinName] = clones end
	return data, "Copied " .. #data.accessories .. " acc"
end

local function spawnAccessoryDirect(char, hum, folder, entry, cloneObj, gen)
	if gen ~= activeGen or not folder.Parent then return false end
	if entry.assetId and tonumber(entry.assetId) then
		local okObj, objs = pcall(function() return game:GetObjects("rbxassetid://" .. tostring(entry.assetId)) end)
		if okObj and type(objs) == "table" and #objs > 0 then
			local model = objs[1]
			if model and model:IsA("Accessory") then
				sanitizeAccessory(model)
				model.Name = "SpawnedAcc_" .. (entry.name or "Item")
				if pcall(function() hum:AddAccessory(model) end) and model.Parent == char then return true end
				local handle = model:FindFirstChild("Handle") or model:FindFirstChildWhichIsA("BasePart", true)
				local targetPart = char:FindFirstChild(entry.attachTo) or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
				if handle and targetPart then
					local charAtt = (entry.attachName and entry.attachName ~= "") and targetPart:FindFirstChild(entry.attachName) or nil
					local itemAtt = (entry.attachName and entry.attachName ~= "") and handle:FindFirstChild(entry.attachName, true) or handle:FindFirstChildWhichIsA("Attachment", true)
					handle.CFrame = (charAtt and itemAtt) and (charAtt.WorldCFrame * itemAtt.CFrame:Inverse()) or targetPart.CFrame
					model.Parent = folder
					local weld = Instance.new("WeldConstraint"); weld.Part0 = targetPart; weld.Part1 = handle; weld.Parent = handle
					return true
				end
			end
		end
	end
	if cloneObj then
		local ok, acc = pcall(function() return cloneObj:Clone() end)
		if ok and acc then
			sanitizeAccessory(acc)
			for _, w in ipairs(acc:GetDescendants()) do
				if w:IsA("Weld") or w:IsA("WeldConstraint") or w:IsA("Motor6D") then w:Destroy() end
			end
			local handle = acc:FindFirstChild("Handle") or acc:FindFirstChildWhichIsA("BasePart", true)
			local targetPart = char:FindFirstChild(entry.attachTo) or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
			if handle and targetPart then
				acc.Name = "SpawnedAcc_" .. (entry.name or "Item")
				if pcall(function() hum:AddAccessory(acc) end) and acc.Parent == char then return true end
				local charAtt = (entry.attachName and entry.attachName ~= "") and targetPart:FindFirstChild(entry.attachName) or nil
				local itemAtt = (entry.attachName and entry.attachName ~= "") and handle:FindFirstChild(entry.attachName, true) or handle:FindFirstChildWhichIsA("Attachment", true)
				handle.CFrame = (charAtt and itemAtt) and (charAtt.WorldCFrame * itemAtt.CFrame:Inverse()) or targetPart.CFrame
				acc.Parent = folder
				local weld = Instance.new("WeldConstraint"); weld.Part0 = targetPart; weld.Part1 = handle; weld.Parent = handle
				return true
			end
		end
	end
	if entry.meshId and entry.meshId ~= "" then
		local targetPart = char:FindFirstChild(entry.attachTo) or char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
		if not targetPart then return false end
		local handle = entry.isMeshPart and Instance.new("MeshPart") or Instance.new("Part")
		if entry.isMeshPart then
			pcall(function() handle.MeshId = entry.meshId; handle.TextureID = entry.textureId or "" end)
		else
			local sm = Instance.new("SpecialMesh")
			pcall(function()
				sm.MeshId = entry.meshId; sm.TextureId = entry.textureId or ""
				if entry.meshScale then sm.Scale = Vector3.new(entry.meshScale[1], entry.meshScale[2], entry.meshScale[3]) end
				if entry.meshOffset then sm.Offset = Vector3.new(entry.meshOffset[1], entry.meshOffset[2], entry.meshOffset[3]) end
			end)
			sm.Parent = handle
		end
		handle.Name = entry.name or "AccessoryHandle"
		if entry.size then handle.Size = Vector3.new(entry.size[1], entry.size[2], entry.size[3]) end
		if entry.color then handle.Color = tblToColor(entry.color) end
		handle.Transparency = tonumber(entry.transparency) or 0
		handle.CanCollide = false; handle.Massless = true; handle.Anchored = false
		pcall(function() handle.LocalTransparencyModifier = 0 end)
		local charAtt = (entry.attachName and entry.attachName ~= "") and targetPart:FindFirstChild(entry.attachName) or nil
		handle.CFrame = (charAtt and entry.attCF and #entry.attCF == 12) and (charAtt.WorldCFrame * CFrame.new(table.unpack(entry.attCF)):Inverse()) or targetPart.CFrame
		handle.Parent = folder
		local weld = Instance.new("WeldConstraint"); weld.Part0 = targetPart; weld.Part1 = handle; weld.Parent = handle
		return true
	end
	return false
end

local function applyFullSkin(char, skinData, skinName)
	activeGen = activeGen + 1
	local gen = activeGen
	clearCharConns()

	skinData = skinData or ActiveSkinData
	skinName = skinName or ActiveSkinName
	if not Config.VirtualSkin or not skinData then cleanupVirtualSkin(char); return end

	char = char or player.Character
	if not char then return end
	local hum = char:WaitForChild("Humanoid", 6)
	if not hum or gen ~= activeGen then return end

	local morphed, reason = isCharacterMorphed(char, skinData)
	if morphed then cleanupVirtualSkin(char); setStatus("Skipped (Morph): " .. tostring(reason)); return end

	local function pauseForMorph(msg)
		activeGen = activeGen + 1; morphPausedUntil = os.clock() + 3; clearCharConns(); cleanupVirtualSkin(char)
		setStatus("Skipped (Morph): " .. tostring(msg))
	end

	table.insert(charConns, hum:GetPropertyChangedSignal("RigType"):Connect(function()
		if Config.SkipMorph and skinData.rigType and hum.RigType.Name ~= skinData.rigType then pauseForMorph("RigType") end
	end))
	table.insert(charConns, hum:GetPropertyChangedSignal("MaxHealth"):Connect(function()
		if Config.SkipMorph and tonumber(skinData.baseMaxHealth) and math.abs(hum.MaxHealth - skinData.baseMaxHealth) > 1 then pauseForMorph("MaxHealth") end
	end))
	table.insert(charConns, char.AttributeChanged:Connect(function(attr)
		if Config.SkipMorph and (attr == "Morphed" or attr == "IsMorph") and char:GetAttribute(attr) == true then pauseForMorph(attr) end
	end))
	local root = char:FindFirstChild("HumanoidRootPart")
	if root then
		table.insert(charConns, root.Touched:Connect(function(hit)
			if Config.SkipMorph and isMorphPartCandidate(hit) then pauseForMorph("Touched " .. hit.Name) end
		end))
	end

	cleanupVirtualSkin(char)

	local bc = char:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors"); bc.Parent = char
	if skinData.bodyColors then
		pcall(function()
			bc.HeadColor3 = tblToColor(skinData.bodyColors.Head); bc.TorsoColor3 = tblToColor(skinData.bodyColors.Torso)
			bc.LeftArmColor3 = tblToColor(skinData.bodyColors.LeftArm); bc.RightArmColor3 = tblToColor(skinData.bodyColors.RightArm)
			bc.LeftLegColor3 = tblToColor(skinData.bodyColors.LeftLeg); bc.RightLegColor3 = tblToColor(skinData.bodyColors.RightLeg)
		end)
		for partName, key in pairs({
			["Head"] = "Head", ["Torso"] = "Torso", ["UpperTorso"] = "Torso", ["LowerTorso"] = "Torso",
			["Left Arm"] = "LeftArm", ["LeftUpperArm"] = "LeftArm", ["LeftLowerArm"] = "LeftArm", ["LeftHand"] = "LeftArm",
			["Right Arm"] = "RightArm", ["RightUpperArm"] = "RightArm", ["RightLowerArm"] = "RightArm", ["RightHand"] = "RightArm",
			["Left Leg"] = "LeftLeg", ["LeftUpperLeg"] = "LeftLeg", ["LeftLowerLeg"] = "LeftLeg", ["LeftFoot"] = "LeftLeg",
			["Right Leg"] = "RightLeg", ["RightUpperLeg"] = "RightLeg", ["RightLowerLeg"] = "RightLeg", ["RightFoot"] = "RightLeg",
		}) do
			local p = char:FindFirstChild(partName)
			if p and p:IsA("BasePart") and skinData.bodyColors[key] then p.Color = tblToColor(skinData.bodyColors[key]) end
		end
	end

	for _, oldCm in ipairs(char:GetChildren()) do
		if oldCm:IsA("CharacterMesh") then pcall(function() oldCm:Destroy() end) end
	end
	for _, m in ipairs(skinData.bodyMeshes or {}) do
		pcall(function()
			local cm = Instance.new("CharacterMesh")
			cm.BodyPart = Enum.BodyPart[m.bodyPart]; cm.MeshId = tonumber(m.meshId) or 0
			cm.BaseTextureId = tonumber(m.baseTextureId) or 0; cm.OverlayTextureId = tonumber(m.overlayTextureId) or 0
			cm.Parent = char
		end)
	end

	local rigType = getTrueRigType(char) or hum.RigType
	if rigType == Enum.HumanoidRigType.R15 and skinData.scales then
		for sName, sVal in pairs(skinData.scales) do
			local v = hum:FindFirstChild(sName)
			if v and v:IsA("NumberValue") then pcall(function() v.Value = tonumber(sVal) or v.Value end) end
		end
	end
	for pName, pInfo in pairs(skinData.r15Parts or {}) do
		local p = char:FindFirstChild(pName)
		if p and p:IsA("BasePart") then
			if type(pInfo.transparency) == "number" then p.Transparency = pInfo.transparency end
			if pInfo.color then p.Color = tblToColor(pInfo.color) end
			if p:IsA("MeshPart") and pInfo.meshId and pInfo.meshId ~= "" then
				pcall(function() p.MeshId = pInfo.meshId; if pInfo.textureId then p.TextureID = pInfo.textureId end end)
			end
		end
	end

	if skinData.shirt and skinData.shirt ~= "" then
		local s = char:FindFirstChildOfClass("Shirt") or Instance.new("Shirt"); s.ShirtTemplate = skinData.shirt; s.Parent = char
	end
	if skinData.pants and skinData.pants ~= "" then
		local p = char:FindFirstChildOfClass("Pants") or Instance.new("Pants"); p.PantsTemplate = skinData.pants; p.Parent = char
	end
	if skinData.tshirt and skinData.tshirt ~= "" then
		local g = char:FindFirstChildOfClass("ShirtGraphic") or Instance.new("ShirtGraphic"); g.Graphic = skinData.tshirt; g.Parent = char
	end

	local head = char:FindFirstChild("Head")
	if head then
		local activeFace = nil
		if skinData.face and skinData.face ~= "" then
			activeFace = head:FindFirstChild("face") or head:FindFirstChildOfClass("Decal") or Instance.new("Decal")
			activeFace.Name = "face"; activeFace.Face = Enum.NormalId.Front; activeFace.Texture = skinData.face; activeFace.Transparency = 0; activeFace.Parent = head
		end
		hideOriginalFaces(head, activeFace)
		table.insert(charConns, head.ChildAdded:Connect(function(child)
			if gen == activeGen and Config.VirtualSkin and child:IsA("Decal") and child ~= activeFace then
				pcall(function() child.Transparency = 1 end)
			end
		end))
		if skinData.headMesh then
			local sm = head:FindFirstChildOfClass("SpecialMesh")
			if sm then
				pcall(function()
					if skinData.headMesh.meshType then sm.MeshType = Enum.MeshType[skinData.headMesh.meshType] end
					if skinData.headMesh.meshId then sm.MeshId = skinData.headMesh.meshId end
					if skinData.headMesh.textureId then sm.TextureId = skinData.headMesh.textureId end
					if skinData.headMesh.scale then sm.Scale = Vector3.new(skinData.headMesh.scale[1], skinData.headMesh.scale[2], skinData.headMesh.scale[3]) end
					if skinData.headMesh.offset then sm.Offset = Vector3.new(skinData.headMesh.offset[1], skinData.headMesh.offset[2], skinData.headMesh.offset[3]) end
				end)
			end
		end
	end

	if rigType == Enum.HumanoidRigType.R6 then
		pcall(repairR6Joints, char)
	end

	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Accessory") then pcall(function() child:Destroy() end) end
	end

	local folder = Instance.new("Folder"); folder.Name = "VirtualSkin_" .. player.Name; folder.Parent = Workspace
	local clones = skinName and AccessoryClones[skinName] or nil
	local okCount = 0
	for i, entry in ipairs(skinData.accessories or {}) do
		if spawnAccessoryDirect(char, hum, folder, entry, clones and clones[i] or nil, gen) then okCount = okCount + 1 end
	end
	setStatus("Applied [" .. rigType.Name .. "]: " .. tostring(skinName or "Active") .. " (" .. okCount .. "/" .. #(skinData.accessories or {}) .. ")")
end

local function getDescription(userId)
	local ok, result = pcall(function() return Players:GetHumanoidDescriptionFromUserIdAsync(userId) end)
	if not ok then ok, result = pcall(function() return Players:GetHumanoidDescriptionFromUserId(userId) end) end
	if not ok or not result then error("Could not load avatar description: " .. tostring(result), 0) end
	return result
end

local function resolveTarget(input)
	local text = tostring(input or ""):match("^%s*(.-)%s*$"):gsub("^@", "")
	if text == "" then return nil, "Enter a username or numeric UserId." end
	local userId = tonumber(text)
	local username
	if userId then
		if userId <= 0 or userId % 1 ~= 0 then return nil, "UserId must be a positive whole number." end
		local ok, name = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
		if not ok then return nil, "UserId not found." end
		username = name
	else
		if not text:match("^[%w_]+$") or #text < 3 or #text > 20 then return nil, "Invalid username or UserId." end
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Name:lower() == text:lower() then userId, username = p.UserId, p.Name; break end
		end
		if not userId then
			local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(text) end)
			if not ok or type(id) ~= "number" or id <= 0 then return nil, "Username not found." end
			userId, username = id, text
		end
	end
	return { UserId = userId, Username = username }
end

local function copyAvatarByInput(input, autoSaveName)
	if copierBusy then return false, "Already loading an avatar." end
	copierBusy = true
	local target, resolveError = resolveTarget(input)
	if not target then copierBusy = false; return false, resolveError end

	local ok, description = pcall(getDescription, target.UserId)
	if not ok then copierBusy = false; return false, tostring(description) end

	local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then description:Destroy(); copierBusy = false; return false, "No Humanoid." end

	local applied, applyError = pcall(function() hum:ApplyDescriptionReset(description) end)
	if not applied then applied, applyError = pcall(function() hum:ApplyDescription(description) end) end
	description:Destroy()
	copierBusy = false
	if not applied then return false, "Apply failed: " .. tostring(applyError) end

	if autoSaveName and autoSaveName ~= "" then
		task.delay(0.35, function()
			if not isAlive() then return end
			local skin, info = captureCurrentSkin(LocalPlayer.Character, autoSaveName)
			if skin then
				SavedSkins[autoSaveName] = skin; SelectedSkinName = autoSaveName; ActiveSkinName = autoSaveName; ActiveSkinData = skin
				saveSkinsToDisk()
				if rebuildSavedTab then rebuildSavedTab() end
				setStatus("Copied & saved '" .. autoSaveName .. "' (" .. info .. ")")
			end
		end)
	end
	return true, string.format("Copied: %s (%d)", target.Username, target.UserId)
end

_G.TRUECHANCEONLYHERE_SkinCopier = {
	ResolveTarget = resolveTarget,
	GetDescription = getDescription,
	CopyAvatar = function(q) return copyAvatarByInput(q, nil) end,
}

local function buildWindGui()
	local Window = WindUI:CreateWindow({
		Title = TITLE_NAME,
		Icon = "shirt",
		Author = AUTHOR_TEXT,
		Folder = "TrueSkin_Mono",
		Size = UDim2.fromOffset(530, 390),
		Theme = "Mono",
		Transparent = true,
		Resizable = true,
		SideBarWidth = 145,
		OpenButton = { Title = TITLE_NAME, Icon = "shirt", Enabled = true },
	})

	local SkinTab = Window:Tab({ Title = "Skin", Icon = "sparkles" })
	local CopierTab = Window:Tab({ Title = "Copier", Icon = "user-plus" })
	local SavedTab = Window:Tab({ Title = "Saved", Icon = "bookmark" })

	local skinNameInput = "CatalogFit1"
	SkinTab:Input({ Title = "Skin Name", Placeholder = "CatalogFit1", Callback = function(v) skinNameInput = tostring(v or "") end })

	SkinTab:Button({
		Title = "Copy & Save (Body + Acc)",
		Icon = "copy",
		Callback = function()
			local name = skinNameInput:match("^%s*(.-)%s*$")
			if name == "" then name = "Skin_" .. tostring(os.time() % 10000) end
			local skin, info = captureCurrentSkin(player.Character, name)
			if not skin then setStatus(info); notify("Error", info); return end
			SavedSkins[name] = skin; SelectedSkinName = name; ActiveSkinName = name; ActiveSkinData = skin
			local wrote = saveSkinsToDisk()
			if rebuildSavedTab then rebuildSavedTab() end
			local msg = "Saved '" .. name .. "' (" .. info .. (wrote and ", disk ok)" or ")")
			setStatus(msg); notify("Saved", msg)
		end,
	})

	SkinTab:Button({
		Title = "Apply Selected Skin",
		Icon = "check",
		Callback = function()
			local name = SelectedSkinName or ActiveSkinName
			if not name or not SavedSkins[name] then setStatus("No saved skin selected"); return end
			ActiveSkinName = name; ActiveSkinData = SavedSkins[name]; Config.VirtualSkin = true
			task.spawn(applyFullSkin, player.Character, ActiveSkinData, ActiveSkinName)
		end,
	})

	SkinTab:Button({
		Title = "Repair R6 Joints",
		Icon = "wrench",
		Callback = function()
			if player.Character then pcall(repairR6Joints, player.Character); setStatus("R6 joints repaired") end
		end,
	})

	SkinTab:Button({
		Title = "Clear Virtual Skin",
		Icon = "trash-2",
		Callback = function()
			activeGen = activeGen + 1; ActiveSkinData = nil; ActiveSkinName = nil
			cleanupVirtualSkin(player.Character); setStatus("Cleared virtual skin")
		end,
	})

	SkinTab:Toggle({
		Title = "Virtual Skin Enabled",
		Value = Config.VirtualSkin,
		Callback = function(v)
			Config.VirtualSkin = v
			if v and ActiveSkinData then task.spawn(applyFullSkin, player.Character, ActiveSkinData, ActiveSkinName)
			else activeGen = activeGen + 1; cleanupVirtualSkin(player.Character) end
		end,
	})

	SkinTab:Toggle({
		Title = "Skip Morph (Biến hình / Part)",
		Value = Config.SkipMorph,
		Callback = function(v) Config.SkipMorph = v end,
	})

	SkinTab:Toggle({
		Title = "Auto Reapply on Respawn",
		Value = Config.AutoReapply,
		Callback = function(v) Config.AutoReapply = v end,
	})

	statusParagraph = SkinTab:Paragraph({ Title = "Status", Desc = "Ready — Mono UI loaded" })

	local targetInput = ""
	local autoSaveAfterCopy = true
	CopierTab:Input({ Title = "Username or UserId", Placeholder = "Nhập username hoặc ID...", Callback = function(v) targetInput = tostring(v or "") end })
	CopierTab:Toggle({ Title = "Save to Virtual Skins after Copy", Value = true, Callback = function(v) autoSaveAfterCopy = v end })
	CopierTab:Button({
		Title = "Copy Target Avatar",
		Icon = "download",
		Callback = function()
			local q = targetInput:match("^%s*(.-)%s*$")
			if q == "" then notify("Copier", "Nhập username hoặc ID trước."); return end
			setStatus("Fetching " .. q .. "...")
			task.spawn(function()
				local saveName = autoSaveAfterCopy and (skinNameInput:match("%S") and skinNameInput or q) or nil
				local ok, msg = copyAvatarByInput(q, saveName)
				setStatus(msg); notify("Copier", msg)
			end)
		end,
	})

	local savedSection = SavedTab:Section({ Title = "Saved Skins" })
	local savedElements = {}

	rebuildSavedTab = function()
		for _, el in ipairs(savedElements) do pcall(function() el:Destroy() end) end
		table.clear(savedElements)
		local names = {}
		for k in pairs(SavedSkins) do table.insert(names, k) end
		table.sort(names)
		if #names == 0 then
			table.insert(savedElements, savedSection:Paragraph({ Title = "Empty", Desc = "No saved skins yet." }))
			return
		end
		for _, name in ipairs(names) do
			local row = SavedSkins[name]
			local accCount = #(row.accessories or {})
			local rigLabel = tostring(row.rigType or "?")
			local p = savedSection:Paragraph({
				Title = name,
				Desc = rigLabel .. " · " .. accCount .. " acc",
				Buttons = {
					{
						Title = "Apply",
						Callback = function()
							SelectedSkinName = name; ActiveSkinName = name; ActiveSkinData = SavedSkins[name]; Config.VirtualSkin = true
							SkinTab:Select()
							task.spawn(applyFullSkin, player.Character, ActiveSkinData, ActiveSkinName)
						end,
					},
					{
						Title = "Del",
						Callback = function()
							SavedSkins[name] = nil; AccessoryClones[name] = nil
							if SelectedSkinName == name then SelectedSkinName = nil end
							saveSkinsToDisk(); rebuildSavedTab(); setStatus("Deleted: " .. name)
						end,
					},
				},
			})
			table.insert(savedElements, p)
		end
	end

	rebuildSavedTab()
	Window:SelectTab(1)
end

loadSkinsFromDisk()
buildWindGui()

regConn(player.CharacterAdded:Connect(function(char)
	if Config.AutoReapply and Config.VirtualSkin and ActiveSkinData then
		task.delay(0.3, function()
			if isAlive() then applyFullSkin(char, ActiveSkinData, ActiveSkinName) end
		end)
	end
end))

regConn(RunService.RenderStepped:Connect(function()
	local folder = Workspace:FindFirstChild("VirtualSkin_" .. player.Name)
	if folder then
		for _, p in ipairs(folder:GetDescendants()) do
			if p:IsA("BasePart") then pcall(function() p.LocalTransparencyModifier = 0 end) end
		end
	end
end))

_G.TRUE_SkinMono_Cleanup = function()
	activeGen = activeGen + 1
	clearCharConns()
	for i = #allConns, 1, -1 do pcall(function() allConns[i]:Disconnect() end); allConns[i] = nil end
	cleanupVirtualSkin(player.Character)
end
