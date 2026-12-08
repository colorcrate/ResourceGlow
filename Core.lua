local _, addon = ...

addon.energyPower = 3
addon.powers = { { addon.energyPower, "Energy" }, { 0, "Mana" }, { 1, "Rage" } }
addon.directions = { { "UP", "Up" }, { "DOWN", "Down" }, { "LEFT", "Left" }, { "RIGHT", "Right" } }
addon.displayModes = {
	{ "ANY", "In combat or with an attackable target" },
	{ "ALL", "In combat with an attackable target" },
	{ "COMBAT", "In combat" },
	{ "TARGET", "With an attackable target" },
	{ "ALWAYS", "Always" },
}
addon.minSize = 32
addon.maxSize = { width = 1400, height = 900 }

local defaults = {
	width = 600,
	height = 300,
	point = "CENTER",
	relativePoint = "CENTER",
	x = 0,
	y = 0,
	direction = "UP",
	displayMode = "ANY",
	opacity = 1,
	pinToPRD = false,
}
local anchorPoints = {
	TOPLEFT = true, TOP = true, TOPRIGHT = true,
	LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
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

function addon:ClampSize(axis, size)
	return math.max(self.minSize, math.min(self.maxSize[axis], math.floor(size + 0.5)))
end

local function validChoice(choices, value)
	for _, choice in ipairs(choices) do
		if choice[1] == value then return value end
	end
end

local function normalizeSettings(saved)
	local settings = { spellsByPower = {} }
	for key, default in pairs(defaults) do
		settings[key] = type(saved[key]) == type(default) and saved[key] or default
	end
	settings.width = addon:ClampSize("width", settings.width)
	settings.height = addon:ClampSize("height", settings.height)
	settings.opacity = math.max(0, math.min(1, settings.opacity))
	local color = saved.color
	if type(color) == "table" and type(color[1]) == "number" and type(color[2]) == "number" and type(color[3]) == "number" then
		settings.color = {}
		for index = 1, 3 do
			settings.color[index] = math.max(0, math.min(1, color[index]))
		end
	end
	if not anchorPoints[settings.point] then settings.point = defaults.point end
	if not anchorPoints[settings.relativePoint] then settings.relativePoint = defaults.relativePoint end
	settings.direction = validChoice(addon.directions, settings.direction) or defaults.direction
	settings.displayMode = validChoice(addon.displayModes, settings.displayMode) or defaults.displayMode
	for _, power in ipairs(addon.powers) do
		local id = power[1]
		-- The original breakpoint list applied to every resource.
		local list = type(saved.spellsByPower) == "table" and saved.spellsByPower[id] or saved.spells
		local spells = {}
		for index = 1, 3 do
			local spell = type(list) == "table" and list[index]
			spells[index] = (type(spell) == "string" or type(spell) == "number") and tostring(spell) or ""
		end
		settings.spellsByPower[id] = spells
	end
	return settings
end

function addon:ProfileName(input)
	if type(input) ~= "string" then return end
	local name = input:match("^%s*(.-)%s*$")
	local _, length = name:gsub("[^\128-\191]", "")
	if length == 0 or length > 48 or name:find("[%c|]") then return end
	return name
end

function addon:ProfileNames()
	local names = {}
	for name, settings in pairs(ResourceGlowDB.profiles) do
		if type(name) == "string" and self:ProfileName(name) == name and type(settings) == "table" then
			names[#names + 1] = name
		end
	end
	table.sort(names, function(a, b) return a:lower() < b:lower() end)
	return names
end

function addon:FindProfile(input)
	local name = self:ProfileName(input)
	if not name then return end
	for _, saved in ipairs(self:ProfileNames()) do
		if saved:lower() == name:lower() then return saved end
	end
end

function addon:SaveProfile(input)
	local name = self:FindProfile(input) or self:ProfileName(input)
	if not name then return end
	ResourceGlowDB.profiles[name] = normalizeSettings(self.db)
	return name
end

function addon:LoadProfile(input)
	local name = self:FindProfile(input)
	if not name then return end
	if self.isEditable then self:SetEditable(false) end
	self.db = normalizeSettings(ResourceGlowDB.profiles[name])
	ResourceGlowDB.settings = self.db
	self:ApplyPosition()
	self:UpdateState()
	self:RefreshOptions()
	return name
end

local function isSecret(value)
	return type(issecretvalue) == "function" and issecretvalue(value)
end

local function readableNumber(value)
	return not isSecret(value) and type(value) == "number"
end

local prdBars = { "HealthBarsContainer", "PowerBar", "AlternatePowerBar", "ClassFrameContainer" }
local prdTracker = CreateFrame("Frame")
prdTracker:Hide()

local function isVisible(frame)
	local shown = frame and frame:IsVisible()
	return not isSecret(shown) and shown == true
end

local function getPRDAnchor()
	local display = PersonalResourceDisplayFrame
	if not isVisible(display) then return end
	local left, _, width = display:GetRect()
	local displayScale, uiScale = display:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if not readableNumber(left) or not readableNumber(width) or width <= 0
		or not readableNumber(displayScale) or not readableNumber(uiScale) or uiScale <= 0 then
		return
	end
	local top
	for _, name in ipairs(prdBars) do
		local bar = display[name]
		if name == "ClassFrameContainer" then
			bar = isVisible(bar) and display.classFrame or nil
		end
		if isVisible(bar) then
			local barTop, barScale = bar:GetTop(), bar:GetEffectiveScale()
			if readableNumber(barTop) and readableNumber(barScale) then
				barTop = barTop * barScale / uiScale
				top = math.max(top or barTop, barTop)
			end
		end
	end
	if not top then return end
	local scale = displayScale / uiScale
	return (left + width * 0.5) * scale, top - 4, width * scale + 12
end

local function updatePRDPosition(addon)
	local x, y, width = getPRDAnchor()
	local hadPRD = addon.prdWidth ~= nil
	if x ~= addon.prdX or y ~= addon.prdY or width ~= addon.prdWidth then
		addon.prdX, addon.prdY, addon.prdWidth = x, y, width
		if width then
			addon.glow:ClearAllPoints()
			addon.glow:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
			addon.glow:SetSize(width, addon.db.height)
		end
		addon:ResizePreview()
	end
	return hadPRD ~= (width ~= nil)
end

local prdElapsed = 0
prdTracker:SetScript("OnUpdate", function(_, elapsed)
	prdElapsed = prdElapsed + elapsed
	if prdElapsed < 0.05 then return end
	prdElapsed = 0
	if updatePRDPosition(addon) then addon:UpdateState() end
end)

function addon:GetPlayerPowerType()
	local powerType = UnitPowerType("player")
	if not isSecret(powerType) then return powerType end
end

function addon:GetGlowColor(powerType)
	return self.db.color or powerColors[powerType] or powerColors[0]
end

local function getPowerFraction(powerType)
	local power = UnitPower("player", powerType)
	local maximum = UnitPowerMax("player", powerType)
	if readableNumber(power) and readableNumber(maximum) and maximum > 0 then
		return math.max(0, math.min(1, power / maximum))
	end
	if UnitPowerPercent then
		local fraction = UnitPowerPercent("player", powerType)
		if readableNumber(fraction) then return math.max(0, math.min(1, fraction)) end
		if isSecret(fraction) then return nil, fraction end
	end
end

local powerThresholds = { 0.33, 0.66, 1 }

function addon:GetBreakpoint(powerType)
	local spells = self.db.spellsByPower[powerType]
	if not spells then return 0 end
	local fraction, displayFraction
	if spells[1] == "" or spells[2] == "" or spells[3] == "" then
		fraction, displayFraction = getPowerFraction(powerType)
	end
	for index = 3, 1, -1 do
		local identifier = spells[index]
		if identifier == "" then
			if fraction and fraction >= powerThresholds[index] then return index, fraction end
		else
			local ok, usable = pcall(C_Spell.IsSpellUsable, tonumber(identifier) or identifier)
			if ok and not isSecret(usable) and usable then return index, fraction, true, displayFraction end
		end
	end
	return 0, fraction, false, displayFraction
end

function addon:ShouldShow()
	local mode = self.db.displayMode
	if mode == "ALWAYS" then return true end
	local inCombat = InCombatLockdown()
	if mode == "COMBAT" then return inCombat end
	if mode == "ANY" and inCombat then return true end
	if mode == "ALL" and not inCombat then return false end
	local attackable = UnitCanAttack("player", "target")
	return not isSecret(attackable) and not not attackable
end

function addon:UpdateState()
	if not self.db or not self.glow then
		return
	end
	local shown = self:ShouldShow()
	local prdReady = not self.db.pinToPRD or self.prdWidth ~= nil
	local visible = prdReady and (shown or self.isEditable == true)
	local previewVisible = self.preview and self.preview:IsVisible()
	self.glow:SetShown(visible)
	if not visible and not previewVisible then return end
	local powerType = self:GetPlayerPowerType()
	local color = self:GetGlowColor(powerType)
	local nativeFill = false
	if visible then
		local tier, fill, spellReady, displayFraction = self:GetBreakpoint(powerType)
		self:SetGlowState(self.glow, self.db.direction, powerType, color, tier, self.db.opacity, fill, spellReady)
		nativeFill = isSecret(displayFraction)
		self:SetNativeResourceFill(nativeFill, displayFraction)
	end
	if previewVisible then
		self:SetGlowState(self.preview, self.db.direction, powerType, color, self.preview.tier or 0, self.db.opacity)
		local status = shown and "Glow is visible in the world" or "Hidden in the world by display rule"
		if nativeFill then status = "Live resource fill. Automatic tier effects are restricted." end
		if not prdReady then status = "Waiting for Personal Resource Display" end
		if self.db.opacity == 0 then status = "Hidden at 0% opacity" end
		self.previewStatus:SetText(status)
	end
end

function addon:ApplyPosition()
	local db = self.db
	prdTracker:SetShown(db.pinToPRD)
	self.glow:SetClampedToScreen(not db.pinToPRD)
	if db.pinToPRD then
		self.glow:SetHeight(db.height)
		updatePRDPosition(self)
	else
		self.prdX, self.prdY, self.prdWidth = nil, nil, nil
		self.glow:ClearAllPoints()
		self.glow:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
		self.glow:SetSize(db.width, db.height)
	end
	self:ResizePreview()
end

function addon:SavePosition()
	local point, _, relativePoint, x, y = self.glow:GetPoint(1)
	self.db.point = point or "CENTER"
	self.db.relativePoint = relativePoint or "CENTER"
	self.db.x = math.floor((x or 0) + 0.5)
	self.db.y = math.floor((y or 0) + 0.5)
	self.db.width = self:ClampSize("width", self.glow:GetWidth())
	self.db.height = self:ClampSize("height", self.glow:GetHeight())
	self:ApplyPosition()
	self:RefreshOptions()
end

function addon:SetEditable(editable)
	editable = editable and not self.db.pinToPRD
	self.glow:StopMovingOrSizing()
	self.glow:SetFrameStrata(editable and "HIGH" or "BACKGROUND")
	self.glow:SetMovable(editable)
	self.glow:EnableMouse(editable)
	self.glow.editControls:SetShown(editable)
	self.isEditable = editable
	self:UpdateState()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("UNIT_FACTION")
events:RegisterEvent("UNIT_DISPLAYPOWER")
events:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
events:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
events:RegisterEvent("UNIT_MAXPOWER")
events:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
events:RegisterEvent("SPELL_UPDATE_USABLE")
events:RegisterEvent("SPELLS_CHANGED")
events:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_LOGIN" then
		local saved = type(ResourceGlowDB) == "table" and ResourceGlowDB or {}
		addon.db = normalizeSettings(type(saved.settings) == "table" and saved.settings or saved)
		ResourceGlowDB = {
			settings = addon.db,
			profiles = type(saved.profiles) == "table" and saved.profiles or {},
		}
		addon:CreateGlow()
		addon:CreateOptions()
		addon:ApplyPosition()
		addon:UpdateState()
		print("|cff67c9ffResourceGlow|r loaded. Type |cffffd100/rg|r to configure.")
		return
	end
	if event == "UNIT_DISPLAYPOWER" or event == "UNIT_MAXPOWER" then
		if unit ~= "player" then return end
	elseif event == "UNIT_FACTION" and unit ~= "player" and unit ~= "target" then
		return
	end
	addon:UpdateState()
end)
