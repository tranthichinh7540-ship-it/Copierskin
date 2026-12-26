-- TRUE Skin Mono: Copier-based R15 replacement
-- Replace the existing copyAvatar function with this version.
-- R6 path is intentionally kept as the original ApplyDescriptionReset/ApplyDescription behavior.

local function buildCopierModel(description, rigType)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(description, rigType)
	end)
	if not ok or not model then
		ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescription(description, rigType)
		end)
	end
	if not ok or not model then
		error("The avatar model could not be created: " .. tostring(model), 0)
	end

	-- Match the original Copier's accessory asset-id tagging.
	pcall(function()
		local modelHumanoid = model:FindFirstChildOfClass("Humanoid")
		local appliedDescription = modelHumanoid
			and modelHumanoid:FindFirstChildOfClass("HumanoidDescription")

		for _, item in ipairs(appliedDescription and appliedDescription:GetChildren() or {}) do
			if item.ClassName == "AccessoryDescription" then
				pcall(function()
					local accessory = item:GetAppliedInstance()
					if accessory and accessory:IsA("Accessory") and tonumber(item.AssetId) then
						accessory:SetAttribute("Lyra_AssetId", tonumber(item.AssetId))
					end
				end)
			end
		end
	end)

	return model
end

local function copyAvatar(input, rigChoice, autoSaveName)
	if copierBusy then return false, "Already loading an avatar." end
	copierBusy = true

	local target, resolveError = resolveTarget(input)
	if not target then
		copierBusy = false
		return false, resolveError
	end

	local ok, description = pcall(getDescription, target.UserId)
	if not ok then
		copierBusy = false
		return false, tostring(description)
	end

	local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		pcall(function() description:Destroy() end)
		copierBusy = false
		return false, "No Humanoid."
	end

	local applied, applyError
	if rigChoice == "R15" then
		local model
		applied, applyError = pcall(function()
			model = buildCopierModel(description, Enum.HumanoidRigType.R15)
			assert(model and model:FindFirstChildOfClass("Humanoid"), "R15 model build failed")

			model.Name = LocalPlayer.Name

			local oldCharacter = LocalPlayer.Character
			local oldRoot = oldCharacter and oldCharacter:FindFirstChild("HumanoidRootPart")
			local newRoot = model:FindFirstChild("HumanoidRootPart")
			if oldRoot and newRoot then
				newRoot.CFrame = oldRoot.CFrame
			end

			model.Parent = Workspace
			LocalPlayer.Character = model

			if oldCharacter and oldCharacter ~= model then
				pcall(function() oldCharacter:Destroy() end)
			end
		end)

		if not applied and model then
			pcall(function() model:Destroy() end)
		end
	else
		-- Original WindUI R6 implementation preserved without changes.
		applied, applyError = pcall(function()
			humanoid:ApplyDescriptionReset(description)
		end)
		if not applied then
			applied, applyError = pcall(function()
				humanoid:ApplyDescription(description)
			end)
		end
	end

	pcall(function() description:Destroy() end)
	copierBusy = false

	if not applied then
		return false, "Apply failed: " .. tostring(applyError)
	end

	if autoSaveName and autoSaveName ~= "" then
		task.delay(0.4, function()
			if not isAlive() then return end
			local skin, info = captureCurrentSkin(LocalPlayer.Character, autoSaveName)
			if skin then
				SavedSkins[autoSaveName] = skin
				SelectedSkinName = autoSaveName
				ActiveSkinName = autoSaveName
				ActiveSkinData = skin
				saveSkinsToDisk()
				if rebuildSavedTab then rebuildSavedTab() end
				setStatus("Copied & saved '" .. autoSaveName .. "' (" .. info .. ")")
			end
		end)
	end

	return true, string.format(
		"Copied %s: %s (%d)",
		rigChoice or "current",
		target.Username,
		target.UserId
	)
end
