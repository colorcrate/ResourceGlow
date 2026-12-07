local addonName, addon = ...

addon.name = addonName
addon.version = "0.1.0"
addon.defaults = {
	width = 600,
	height = 300,
	point = "CENTER",
	relativePoint = "CENTER",
	x = 0,
	y = 0,
	direction = "UP",
	displayMode = "ALWAYS",
	spells = { "", "", "" },
}

local powerColors = {
	[0] = { 0.13, 0.43, 1.00 }, -- Mana: deep arcane blue
	[1] = { 1.00, 0.15, 0.12 }, -- Rage: hot red
	[2] = { 1.00, 0.44, 0.12 }, -- Focus
	[3] = { 1.00, 0.76, 0.12 }, -- Energy: vivid gold
	[6] = { 0.25, 0.77, 1.00 }, -- Runic power
	[7] = { 0.67, 0.31, 1.00 }, -- Soul shards
	[8] = { 0.55, 0.38, 1.00 }, -- Lunar power
	[11] = { 0.10, 0.79, 0.91 }, -- Maelstrom
	[12] = { 0.27, 0.93, 0.62 }, -- Chi
	[17] = { 0.73, 0.30, 1.00 }, -- Fury
	[18] = { 1.00, 0.25, 0.19 }, -- Pain
	[19] = { 0.38, 0.77, 1.00 }, -- Essence
}

local function copyDefaults(source)
	local result = {}
	for key, value in pairs(source) do
		if type(value) == "table" then
			result[key] = copyDefaults(value)
		else
			result[key] = value
		end
	end
	return result
end

local function mergeDefaults(saved, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(saved[key]) ~= "table" then
				saved[key] = copyDefaults(value)
			else
				mergeDefaults(saved[key], value)
			end
		elseif saved[key] == nil then
			saved[key] = value
		end
	end
	return saved
end

function addon:GetResourceColor()
	local powerType = UnitPowerType("player")
	local rgb = powerColors[powerType] or powerColors[0]
	return rgb[1], rgb[2], rgb[3]
end

local function isSecret(value)
	return type(issecretvalue) == "function" and issecretvalue(value)
end

function addon:CountReadySpells()
	local highestReady = 0
	for index = 1, 3 do
		local identifier = self.db.spells[index]
		if identifier and identifier ~= "" then
			local ok, usable = pcall(C_Spell.IsSpellUsable, identifier)
			if ok and not isSecret(usable) and usable then
				highestReady = index
			end
		end
	end
	return highestReady
end

function addon:GetIntensity()
	local breakpoint = self:CountReadySpells()
	if breakpoint == 0 then
		return 0.10
	end
	return breakpoint / 3
end

function addon:UpdateState()
	if not self.db or not self.glow then
		return
	end
	local shown = self.db.displayMode == "ALWAYS" or InCombatLockdown()
	self.glow:SetShown(shown)
	if shown then
		self:SetResourceColor(self:GetResourceColor())
		self:SetIntensity(self:GetIntensity())
	end
end

function addon:ApplyPosition()
	local db = self.db
	self.glow:ClearAllPoints()
	self.glow:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
	self.glow:SetSize(db.width, db.height)
end

function addon:SavePosition()
	local point, _, relativePoint, x, y = self.glow:GetPoint(1)
	self.db.point = point or "CENTER"
	self.db.relativePoint = relativePoint or "CENTER"
	self.db.x = math.floor((x or 0) + 0.5)
	self.db.y = math.floor((y or 0) + 0.5)
	self.db.width = math.floor(self.glow:GetWidth() + 0.5)
	self.db.height = math.floor(self.glow:GetHeight() + 0.5)
end

function addon:SetEditable(editable)
	self.glow:SetMovable(editable)
	self.glow:EnableMouse(editable)
	self.glow:SetScript("OnMouseDown", editable and function(frame, button)
		if button == "LeftButton" then
			frame:StartMoving()
		end
	end or nil)
	self.glow:SetScript("OnMouseUp", editable and function(frame)
		frame:StopMovingOrSizing()
		addon:SavePosition()
	end or nil)
	self.glow.resizeGrip:SetShown(editable)
	self.isEditable = editable
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UNIT_DISPLAYPOWER")
events:RegisterEvent("UNIT_POWER_UPDATE")
events:RegisterEvent("SPELL_UPDATE_USABLE")
events:RegisterEvent("SPELLS_CHANGED")
events:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_LOGIN" then
		ResourceGlowDB = mergeDefaults(type(ResourceGlowDB) == "table" and ResourceGlowDB or {}, addon.defaults)
		addon.db = ResourceGlowDB
		addon:CreateGlow()
		addon:CreateOptions()
		addon:ApplyPosition()
		addon:UpdateState()
		print("|cff67c9ffResourceGlow|r loaded. Type |cffffd100/rg|r to configure.")
		return
	end
	if event == "UNIT_DISPLAYPOWER" or event == "UNIT_POWER_UPDATE" then
		if unit and unit ~= "player" then return end
	end
	addon:UpdateState()
end)
