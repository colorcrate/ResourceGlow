local _, addon = ...

addon.energyPower = 3
addon.powers = { { addon.energyPower, "Energy" }, { 0, "Mana" }, { 1, "Rage" } }
addon.directions = { { "UP", "Up" }, { "DOWN", "Down" }, { "LEFT", "Left" }, { "RIGHT", "Right" } }
addon.glowShapes = { { "FLAT", "Flat base" }, { "NATURAL", "Natural" } }
addon.resourceNumberFormats = { { "PERCENT", "Percent" }, { "VALUE", "Value" } }
addon.resourceNumberFonts = {
	{ "ARIAL", "Arial Narrow", "Fonts\\ARIALN.TTF" },
	{ "FRIZ", "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
	{ "MORPHEUS", "Morpheus", "Fonts\\MORPHEUS.TTF" },
}
addon.resourceNumberFontPaths = {}
for _, font in ipairs(addon.resourceNumberFonts) do addon.resourceNumberFontPaths[font[1]] = font[3] end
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
	pinnedHeight = 75,
	point = "CENTER",
	relativePoint = "CENTER",
	x = 0,
	y = 0,
	direction = "UP",
	displayMode = "ANY",
	opacity = 1,
	pinToPRD = true,
	burstsEnabled = true,
	showResourceNumber = false,
	resourceNumberFormat = "PERCENT",
	resourceNumberPercentSign = true,
	resourceNumberFont = "FRIZ",
	resourceNumberSize = 22,
	resourceNumberShadow = true,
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

function addon:ClampResourceNumberSize(size)
	return math.max(8, math.min(72, math.floor(size + 0.5)))
end

function addon:GetSizeSetting(axis)
	if axis == "height" and self.db.pinToPRD then return "pinnedHeight" end
	return axis
end

local function validChoice(choices, value)
	for _, choice in ipairs(choices) do
		if choice[1] == value then return value end
	end
end

local function normalizeSettings(saved)
	local settings = { spellsByPower = {} }
	for key, default in pairs(defaults) do
		local value = saved[key]
		if type(value) ~= type(default) then value = default end
		settings[key] = value
	end
	settings.width = addon:ClampSize("width", settings.width)
	settings.height = addon:ClampSize("height", settings.height)
	-- Older pinned setups used the same height setting as free-floating mode.
	if type(saved.pinnedHeight) ~= "number" and saved.pinToPRD == true and settings.height ~= defaults.height then
		settings.pinnedHeight = settings.height
	end
	settings.pinnedHeight = addon:ClampSize("height", settings.pinnedHeight)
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
	settings.glowShape = validChoice(addon.glowShapes, saved.glowShape)
	settings.resourceNumberFormat = validChoice(addon.resourceNumberFormats, settings.resourceNumberFormat) or defaults.resourceNumberFormat
	settings.resourceNumberFont = validChoice(addon.resourceNumberFonts, settings.resourceNumberFont) or defaults.resourceNumberFont
	settings.resourceNumberSize = addon:ClampResourceNumberSize(settings.resourceNumberSize)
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
	return (left + width * 0.5) * scale, top, width * scale + 12
end

local function updatePRDPosition(addon)
	local x, y, width = getPRDAnchor()
	local hadPRD = addon.prdWidth ~= nil
	if x ~= addon.prdX or y ~= addon.prdY or width ~= addon.prdWidth then
		addon.prdX, addon.prdY, addon.prdWidth = x, y, width
		if width then
			addon.glow:ClearAllPoints()
			addon.glow:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x, y)
			addon.glow:SetSize(width, addon.db.pinnedHeight)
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

function addon:GetGlowShape()
	return self.db.glowShape or (self.db.pinToPRD and "FLAT" or "NATURAL")
end

local function getPowerFraction(powerType)
	local power = UnitPower("player", powerType)
	local maximum = UnitPowerMax("player", powerType)
	if not readableNumber(maximum) or maximum <= 0 then maximum = nil end
	if maximum and readableNumber(power) then
		return math.max(0, math.min(1, power / maximum)), false, maximum
	end
	if UnitPowerPercent then
		local fraction = UnitPowerPercent("player", powerType)
		if readableNumber(fraction) then return math.max(0, math.min(1, fraction)), false, maximum end
		if isSecret(fraction) then return nil, true, maximum end
	end
end

addon.powerThresholds = { [0] = 0, 0.33, 0.66, 1 }

local function spellCost(identifier, powerType)
	if not C_Spell or not C_Spell.GetSpellPowerCost then return end
	local ok, costs = pcall(C_Spell.GetSpellPowerCost, tonumber(identifier) or identifier)
	if not ok or isSecret(costs) or type(costs) ~= "table" or (canaccesstable and not canaccesstable(costs)) then return end
	local baseCost
	for _, entry in ipairs(costs) do
		if not isSecret(entry) and type(entry) == "table" and (not canaccesstable or canaccesstable(entry))
			and readableNumber(entry.type) and entry.type == powerType then
			local aura, cost = entry.requiredAuraID, entry.minCost
			if not isSecret(cost) and cost == nil then cost = entry.cost end
			if readableNumber(cost) and not isSecret(aura) then
				if not aura or aura == 0 then
					baseCost = cost
				elseif not isSecret(entry.hasRequiredAura) and entry.hasRequiredAura then
					return cost
				end
			end
		end
	end
	return baseCost
end

local function burstThresholds(addon, powerType, maximum)
	local spells = addon.db.spellsByPower[powerType]
	if not addon.db.burstsEnabled or not spells then return end
	local thresholds = {}
	for index = 1, 3 do
		local identifier = spells[index]
		if identifier == "" then
			thresholds[index] = addon.powerThresholds[index]
		elseif maximum then
			local cost = spellCost(identifier, powerType)
			if cost and cost > 0 and cost <= maximum then thresholds[index] = cost / maximum end
		end
	end
	return thresholds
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

function addon:UpdateResourceNumber(frame, powerType, color, fraction, preview)
	local db = self.db
	if not db.showResourceNumber then
		self:SetResourceNumber(frame)
		return
	end
	local percent = db.resourceNumberFormat == "PERCENT"
	local amount
	if percent then
		if fraction then
			amount = fraction * 100
		elseif UnitPowerPercent and CurveConstants and CurveConstants.ScaleTo100 then
			local ok, result = pcall(UnitPowerPercent, "player", powerType, false, CurveConstants.ScaleTo100)
			if ok then amount = result end
		end
	elseif preview then
		local maximum = UnitPowerMax("player", powerType)
		if not readableNumber(maximum) or maximum <= 0 then maximum = 100 end
		amount = math.floor(fraction * maximum + 0.5)
	else
		amount = UnitPower("player", powerType)
	end
	self:SetResourceNumber(frame, amount, percent and db.resourceNumberPercentSign and "%d%%" or "%d", color)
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
	local shape = self:GetGlowShape()
	if visible then
		local fraction, restricted, maximum = getPowerFraction(powerType)
		local thresholds = burstThresholds(self, powerType, maximum)
		local tier = 0
		for index = 1, 3 do
			if fraction and fraction >= self.powerThresholds[index] then tier = index end
		end
		self:SetGlowState(self.glow, self.db.direction, powerType, color, tier, self.db.opacity, fraction or 0, shape)
		self:UpdateResourceBursts(powerType, fraction, thresholds)
		self:SetNativeResourceGlow(restricted, powerType, thresholds)
		self:SetCombatHeartbeat(InCombatLockdown())
		self:UpdateResourceNumber(self.glow, powerType, color, fraction)
	end
	if previewVisible then
		local tier = self.preview.tier or 0
		local fraction = self.preview.fraction or self.powerThresholds[tier]
		self:SetGlowState(self.preview, self.db.direction, powerType, color, tier, self.db.opacity, fraction, shape)
		self:UpdateResourceNumber(self.preview, powerType, color, fraction, true)
		local status = shown and "Glow is visible in the world" or "Hidden in the world by display rule"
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
		self.glow:SetHeight(db.pinnedHeight)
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
events:RegisterUnitEvent("UNIT_AURA", "player")
events:RegisterEvent("UNIT_MAXPOWER")
events:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
events:RegisterEvent("SPELL_DATA_LOAD_RESULT")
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
