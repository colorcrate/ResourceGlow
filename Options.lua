local _, addon = ...

local function label(parent, text, x, y, font)
	local region = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
	region:SetPoint("TOPLEFT", x, y)
	region:SetJustifyH("LEFT")
	region:SetText(text)
	return region
end

local function button(parent, text, width, x, y, onClick)
	local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	control:SetSize(width, 24)
	control:SetPoint("TOPLEFT", x, y)
	control:SetText(text)
	control:SetScript("OnClick", onClick)
	return control
end

local function checkbox(parent, text, x, y, textWidth, onClick)
	local control = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	control:SetPoint("TOPLEFT", x, y)
	control:SetHitRectInsets(0, -textWidth, 0, 0)
	local title = control:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("LEFT", control, "RIGHT", 3, 0)
	title:SetText(text)
	control:SetScript("OnClick", onClick)
	return control
end

local function input(parent, width, x, y)
	local control = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	control:SetSize(width, 24)
	control:SetPoint("TOPLEFT", x, y)
	control:SetAutoFocus(false)
	control:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	control:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	return control
end

local function dropdown(parent, width, x, y, defaultText)
	local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	control:SetSize(width, 24)
	control:SetPoint("TOPLEFT", x, y)
	control:SetDefaultText(defaultText)
	return control
end

local function settingDropdown(panel, key, choices, width, x, y, name, getValue, onChange)
	local control = dropdown(panel, width, x, y, name)
	getValue = getValue or function() return addon.db[key] end
	control:SetupMenu(function(_, menu)
		for _, choice in ipairs(choices) do
			local value = choice[1]
			menu:CreateRadio(choice[2], function() return getValue() == value end, function()
				addon.db[key] = value
				if onChange then onChange() end
				addon:UpdateState()
			end)
		end
	end)
	return control
end

local function slider(parent, x, y, minValue, maxValue)
	local control = CreateFrame("Slider", nil, parent, "UISliderTemplate")
	control:SetSize(168, 17)
	control:SetPoint("TOPLEFT", x, y)
	control:SetMinMaxValues(minValue, maxValue)
	control:SetValueStep(1)
	control:SetObeyStepOnDrag(true)
	return control
end

local function createSizeControls(panel, axis, name, y)
	label(panel, name, 16, y - 6)
	local track = slider(panel, 118, y - 3, addon.minSize, addon.maxSize[axis])
	local control = input(panel, 52, 300, y)
	control:SetNumeric(true)
	control:SetMaxLetters(4)
	local function canEdit()
		return axis ~= "width" or not addon.db.pinToPRD
	end
	local function saveSize(size)
		local setting = addon:GetSizeSetting(axis)
		if size ~= addon.db[setting] then
			addon.db[setting] = size
			addon:ApplyPosition()
		end
	end
	track:SetScript("OnValueChanged", function(_, value, userInput)
		if not userInput or not canEdit() then return end
		local size = addon:ClampSize(axis, value)
		saveSize(size)
		control:SetText(tostring(size))
	end)
	control:SetScript("OnTextChanged", function(self, userInput)
		if not userInput or not canEdit() then return end
		local size = tonumber(self:GetText())
		if size and size == addon:ClampSize(axis, size) then
			saveSize(size)
			track:SetValue(size)
		end
	end)
	control:SetScript("OnEditFocusLost", function(self)
		local size = addon.db[addon:GetSizeSetting(axis)]
		if canEdit() then
			size = addon:ClampSize(axis, tonumber(self:GetText()) or size)
			saveSize(size)
		end
		track:SetValue(size)
		self:SetText(tostring(size))
	end)
	return function()
		local size = addon.db[addon:GetSizeSetting(axis)]
		local editable = canEdit()
		track:SetValue(size)
		control:SetText(tostring(size))
		track:SetEnabled(editable)
		track:SetAlpha(editable and 1 or 0.45)
		control:SetEnabled(editable)
	end
end

local function createOpacitySlider(panel)
	label(panel, "Opacity", 16, -179)
	local track = slider(panel, 118, -176, 0, 100)
	local valueText = label(panel, "", 300, -179, "GameFontHighlightSmall")
	local function showValue(value)
		valueText:SetText(("%d%%"):format(value))
	end
	local function refresh()
		local value = math.floor(addon.db.opacity * 100 + 0.5)
		track:SetValue(value)
		showValue(value)
	end
	refresh()
	track:SetScript("OnValueChanged", function(_, value)
		value = math.floor(value + 0.5)
		showValue(value)
		if value ~= math.floor(addon.db.opacity * 100 + 0.5) then
			addon.db.opacity = value / 100
			addon:UpdateState()
		end
	end)
	return refresh
end

local function createColorPicker(panel)
	label(panel, "Glow color", 16, -209)
	local picker, reset, swatch
	local function refresh()
		local color = addon.db.color
		reset:SetEnabled(color ~= nil)
		swatch:SetShown(color ~= nil)
		if color then
			local r, g, b = unpack(color)
			swatch:SetColorTexture(r, g, b, 1)
		end
	end
	local function setColor(color)
		addon.db.color = color
		refresh()
		addon:UpdateState()
	end
	picker = button(panel, "Choose color", 104, 118, -203, function()
		if not ColorPickerFrame then C_AddOns.LoadAddOn("Blizzard_ColorPicker") end
		local nativePicker = ColorPickerFrame
		if not nativePicker then
			print("ResourceGlow could not open the color picker.")
			return
		end
		if nativePicker:IsShown() then nativePicker:Hide() end
		local settings = addon.db
		local previous = settings.color
		local r, g, b = unpack(addon:GetGlowColor(addon:GetPlayerPowerType()))
		nativePicker:SetupColorPickerAndShow({
			r = r, g = g, b = b, hasOpacity = false,
			swatchFunc = function()
				if addon.db == settings then setColor({ nativePicker:GetColorRGB() }) end
			end,
			cancelFunc = function()
				if addon.db == settings then setColor(previous) end
			end,
		})
	end)
	swatch = panel:CreateTexture(nil, "ARTWORK")
	swatch:SetSize(14, 14)
	swatch:SetPoint("RIGHT", picker, "LEFT", -5, 0)
	reset = button(panel, "Use resource color", 132, 230, -203, function() setColor(nil) end)
	refresh()
	return refresh
end

local function createPreviewButtons(holder)
	local choices = {
		{ "Cycle" }, { addon.tierLabels[0], 0 }, { addon.tierLabels[1], 1 },
		{ addon.tierLabels[2], 2 }, { "90%", 2, 0.90 }, { addon.tierLabels[3], 3 },
	}
	local buttons = {}
	local function selectButton(index)
		for buttonIndex, control in ipairs(buttons) do
			if buttonIndex == index then control:LockHighlight() else control:UnlockHighlight() end
		end
	end
	for index, choice in ipairs(choices) do
		local choiceIndex = index
		local control = button(holder, choice[1], 36, 0, -7, function()
			selectButton(choiceIndex)
			addon:SetPreviewMode(choice[2], choice[3])
		end)
		control:SetNormalFontObject(GameFontNormalSmall)
		control:SetHighlightFontObject(GameFontHighlightSmall)
		control:ClearAllPoints()
		if index == 1 then
			control:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -7)
		else
			control:SetPoint("LEFT", buttons[index - 1], "RIGHT", 3, 0)
		end
		buttons[index] = control
	end
	local function resize()
		local width = holder:GetWidth()
		local gaps = (#buttons - 1) * 3
		if width <= gaps then return end
		local tierWidth = math.floor((width - gaps) / (#buttons + 0.25))
		buttons[1]:SetWidth(width - gaps - tierWidth * (#buttons - 1))
		for index = 2, #buttons do buttons[index]:SetWidth(tierWidth) end
		addon:ResizePreview()
	end
	selectButton(1)
	holder:SetScript("OnSizeChanged", resize)
	return resize
end

local function createAppearance(panel)
	label(panel, "Appearance", 16, -16, "GameFontNormalLarge")
	label(panel, "Glow direction", 16, -59)
	local direction = settingDropdown(panel, "direction", addon.directions, 124, 118, -53, "Select direction")
	label(panel, "Show glow", 16, -89)
	local display = settingDropdown(panel, "displayMode", addon.displayModes, 242, 118, -83, "Select display rule")
	local refreshWidth = createSizeControls(panel, "width", "Width", -113)
	local refreshHeight = createSizeControls(panel, "height", "Height", -143)
	local refreshOpacity = createOpacitySlider(panel)
	local refreshColor = createColorPicker(panel)
	label(panel, "Shape", 16, -239)
	local shape = settingDropdown(panel, "glowShape", addon.glowShapes, 124, 118, -233, "Select shape", function()
		return addon:GetGlowShape()
	end)

	local previewTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	previewTitle:SetPoint("TOPRIGHT", -16, -20)
	previewTitle:SetText("Live preview")
	local holder = CreateFrame("Frame", nil, panel)
	holder:SetPoint("TOPLEFT", 374, -43)
	holder:SetPoint("TOPRIGHT", -16, -43)
	holder:SetHeight(188)
	local background = holder:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0.035, 0.04, 0.05, 1)
	addon:CreateGlowPreview(holder)
	local resizePreview = createPreviewButtons(holder)
	local status = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	status:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -36)
	status:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", 0, -36)
	addon.previewStatus = status

	return function()
		direction:GenerateMenu()
		display:GenerateMenu()
		shape:GenerateMenu()
		refreshWidth()
		refreshHeight()
		refreshOpacity()
		refreshColor()
		resizePreview()
	end
end

local function createResourceNumberOptions(panel)
	label(panel, "Resource number", 374, -285, "GameFontNormalLarge")
	local enabled = checkbox(panel, "Show resource number", 372, -304, 151, function(self)
		addon.db.showResourceNumber = self:GetChecked() == true
		addon:UpdateState()
	end)
	local sign = checkbox(panel, "Show % sign", 372, -370, 85, function(self)
		addon.db.resourceNumberPercentSign = self:GetChecked() == true
		addon:UpdateState()
	end)
	local function refreshSign()
		sign:SetChecked(addon.db.resourceNumberPercentSign)
		sign:SetEnabled(addon.db.resourceNumberFormat == "PERCENT")
	end
	label(panel, "Format", 374, -345)
	local format = settingDropdown(panel, "resourceNumberFormat", addon.resourceNumberFormats, 139, 456, -339,
		"Select format", nil, refreshSign)
	label(panel, "Typeface", 374, -412)
	local font = settingDropdown(panel, "resourceNumberFont", addon.resourceNumberFonts, 139, 456, -406, "Select typeface")
	label(panel, "Size", 374, -445)
	local size = input(panel, 52, 456, -439)
	size:SetNumeric(true)
	size:SetMaxLetters(2)
	size:SetScript("OnTextChanged", function(self, userInput)
		if not userInput then return end
		local value = tonumber(self:GetText())
		if value and value == addon:ClampResourceNumberSize(value) then
			addon.db.resourceNumberSize = value
			addon:UpdateState()
		end
	end)
	size:SetScript("OnEditFocusLost", function(self)
		local value = tonumber(self:GetText()) or addon.db.resourceNumberSize
		addon.db.resourceNumberSize = addon:ClampResourceNumberSize(value)
		self:SetText(tostring(addon.db.resourceNumberSize))
		addon:UpdateState()
	end)
	local shadow = checkbox(panel, "Drop shadow", 372, -465, 100, function(self)
		addon.db.resourceNumberShadow = self:GetChecked() == true
		addon:UpdateState()
	end)
	return function()
		enabled:SetChecked(addon.db.showResourceNumber)
		format:GenerateMenu()
		refreshSign()
		font:GenerateMenu()
		size:SetText(tostring(addon.db.resourceNumberSize))
		shadow:SetChecked(addon.db.resourceNumberShadow)
	end
end

local function createPosition(panel)
	label(panel, "Position", 16, -268, "GameFontNormalLarge")
	local pin = checkbox(panel, "Pin to top of Personal Resource Display", 14, -288, 250, function(self)
		if addon.isEditable then addon:SetEditable(false) end
		addon.db.pinToPRD = self:GetChecked() == true
		addon:ApplyPosition()
		addon:RefreshOptions()
		addon:UpdateState()
	end)
	local move = button(panel, "Move / Resize", 126, 16, -322, function()
		if addon.isEditable then
			addon:SetEditable(false)
			addon:RefreshOptions()
			return
		end
		securecallfunction(SettingsPanel.Close, SettingsPanel, true)
		if not SettingsPanel:IsShown() then addon:SetEditable(true) end
	end)
	local reset = button(panel, "Reset position", 126, 150, -322, function()
		addon.db.point, addon.db.relativePoint = "CENTER", "CENTER"
		addon.db.x, addon.db.y = 0, 0
		addon:ApplyPosition()
	end)
	local moveHint = label(panel, "", 16, -352, "GameFontHighlightSmall")
	return function()
		local pinned = addon.db.pinToPRD
		pin:SetChecked(pinned)
		move:SetEnabled(not pinned)
		reset:SetEnabled(not pinned)
		move:SetText(addon.isEditable and "Finish moving" or "Move / Resize")
		moveHint:SetText(pinned and "Width follows the Personal Resource Display."
			or "Drag the glow or its bottom-right handle, then click Done.")
	end
end

local function createBreakpoints(panel)
	label(panel, "Burst breakpoint abilities", 16, -379, "GameFontNormalLarge")
	local enable = checkbox(panel, "Enable bursts", 14, -397, 100, function(self)
		addon.db.burstsEnabled = self:GetChecked() == true
		addon:RefreshOptions()
		addon:UpdateState()
	end)
	label(panel, "Enter spell names or IDs. Bursts fire when you reach the spell's resource cost.", 16, -430, "GameFontHighlightSmall")
	label(panel, "Empty slots use 33%, 66%, and 100%.", 16, -446, "GameFontHighlightSmall")
	local tabs = CreateFrame("Frame", nil, panel)
	tabs:SetPoint("TOPLEFT", 16, -467)
	tabs:SetSize(330, 128)
	tabs.minTabWidth = 82
	local pages, fields = {}, {}
	local function selectTab(index)
		PanelTemplates_SetTab(tabs, index)
		for pageIndex, page in ipairs(pages) do
			page:SetShown(pageIndex == index)
		end
	end

	for index, power in ipairs(addon.powers) do
		local id, name = power[1], power[2]
		local tab = CreateFrame("Button", nil, tabs, "PanelTopTabButtonTemplate")
		tab:SetID(index)
		tab:SetText(name)
		PanelTemplates_TabResize(tab, nil, nil, tabs.minTabWidth)
		if index == 1 then
			tab:SetPoint("TOPLEFT")
		else
			tab:SetPoint("LEFT", tabs.Tabs[index - 1], "RIGHT", 5, 0)
		end
		tab:SetScript("OnClick", function(self) selectTab(self:GetID()) end)
		local page = CreateFrame("Frame", nil, tabs)
		page:SetPoint("TOPLEFT", 0, -36)
		page:SetSize(330, 92)
		pages[index] = page
		fields[id] = {}
		for slot = 1, 3 do
			local y = -(slot - 1) * 32
			local spell = input(page, 246, 72, y)
			label(page, "Burst " .. slot, 0, y - 6)
			local slotIndex = slot
			spell:SetScript("OnTextChanged", function(self, userInput)
				if not userInput then return end
				addon.db.spellsByPower[id][slotIndex] = self:GetText():match("^%s*(.-)%s*$")
				addon:UpdateState()
			end)
			fields[id][slot] = spell
		end
	end
	PanelTemplates_SetNumTabs(tabs, #pages)
	selectTab(1)

	return function()
		enable:SetChecked(addon.db.burstsEnabled)
		for id, spells in pairs(fields) do
			for index, spell in ipairs(spells) do
				spell:SetText(addon.db.spellsByPower[id][index])
				if addon.db.burstsEnabled then spell:Enable() else spell:Disable() end
			end
		end
	end
end

local function createProfiles(panel)
	label(panel, "Profiles", 16, -16, "GameFontNormalLarge")
	label(panel, "Save a copy of your settings under a name and load it on any character on this account.",
		16, -46, "GameFontHighlightSmall")
	label(panel, "Saved profile", 16, -89)
	local picker = dropdown(panel, 218, 128, -83, "Select a profile")
	label(panel, "Profile name", 16, -129)
	local name = input(panel, 218, 128, -123)
	name:SetMaxLetters(48)
	local status = label(panel, "", 16, -171, "GameFontHighlightSmall")
	local selected

	local load = button(panel, "Load profile", 116, 358, -83, function()
		local loaded = addon:LoadProfile(selected)
		if loaded then status:SetText("Loaded " .. loaded .. ".") end
	end)
	local function saveProfile()
		local saved = addon:SaveProfile(name:GetText())
		if saved then
			selected = saved
			name:SetText(saved)
			name:ClearFocus()
			picker:GenerateMenu()
			load:SetEnabled(true)
			status:SetText("Saved " .. saved .. ".")
		end
	end
	local save = button(panel, "Save profile", 116, 358, -123, saveProfile)
	local function refreshSave()
		local text = name:GetText()
		save:SetEnabled(addon:ProfileName(text) ~= nil)
		save:SetText(addon:FindProfile(text) and "Update profile" or "Save profile")
	end
	picker:SetupMenu(function(_, menu)
		for _, savedName in ipairs(addon:ProfileNames()) do
			local profile = savedName
			menu:CreateRadio(profile, function() return selected == profile end, function()
				selected = profile
				name:SetText(profile)
				load:SetEnabled(true)
			end)
		end
	end)
	name:SetScript("OnEnterPressed", saveProfile)
	name:SetScript("OnTextChanged", refreshSave)
	panel:SetScript("OnShow", function()
		picker:GenerateMenu()
		load:SetEnabled(addon:FindProfile(selected) ~= nil)
		refreshSave()
	end)
end

function addon:OpenOptions()
	securecallfunction(Settings.OpenToCategory, self.optionsCategory:GetID())
end

function addon:CreateOptions()
	local panel = CreateFrame("Frame", nil, UIParent)
	panel:Hide()
	local refreshAppearance = createAppearance(panel)
	local refreshResourceNumber = createResourceNumberOptions(panel)
	local refreshPosition = createPosition(panel)
	local refreshBreakpoints = createBreakpoints(panel)
	function self:RefreshOptions()
		refreshAppearance()
		refreshResourceNumber()
		refreshPosition()
		refreshBreakpoints()
	end
	panel:SetScript("OnShow", function()
		self:RefreshOptions()
		self:UpdateState()
	end)
	self.optionsCategory = Settings.RegisterCanvasLayoutCategory(panel, "ResourceGlow")
	Settings.RegisterAddOnCategory(self.optionsCategory)

	local profiles = CreateFrame("Frame", nil, UIParent)
	profiles:Hide()
	createProfiles(profiles)
	local profileCategory = Settings.RegisterCanvasLayoutSubcategory(self.optionsCategory, profiles, "Profiles")
	Settings.RegisterAddOnCategory(profileCategory)

	SLASH_RESOURCEGLOW1 = "/resourceglow"
	SLASH_RESOURCEGLOW2 = "/rg"
	SlashCmdList.RESOURCEGLOW = function() self:OpenOptions() end
end
