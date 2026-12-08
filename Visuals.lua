local addonName, addon = ...

local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
-- Texture corners in upper-left, lower-left, upper-right, lower-right order.
local directions = {
	UP = { vertical = true, sign = 1, coords = { 0, 0, 0, 1, 1, 0, 1, 1 } },
	DOWN = { vertical = true, sign = -1, coords = { 1, 1, 1, 0, 0, 1, 0, 0 } },
	LEFT = { vertical = false, sign = -1, coords = { 1, 0, 0, 0, 1, 1, 0, 1 } },
	RIGHT = { vertical = false, sign = 1, coords = { 0, 1, 1, 1, 0, 0, 1, 0 } },
}

local styles = {
	[0] = { speed = 0.24, pulse = 0.08, size = 1.00, shimmer = 0.7 }, -- Mana drifts.
	[1] = { speed = 0.32, pulse = 0.21, size = 1.25, shimmer = 1.0 }, -- Rage surges.
	[3] = { speed = 0.53, pulse = 0.12, size = 0.85, shimmer = 1.8 }, -- Energy flickers.
}
local defaultStyle = { speed = 0.30, pulse = 0.10, size = 1, shimmer = 0.9 }

local glowGrid = 4 -- Matches the 4 by 4 Glow.tga atlas.
local glowFrames = glowGrid * glowGrid
local tierLabels = { "Idle", "33%", "66%", "100%" }
local previewSecondsPerTier = 5
local tierBursts = {
	{ count = 5, spread = 0.27, reach = 0.33, duration = 0.31, flash = 0.19, size = 14 },
	{ count = 9, spread = 0.44, reach = 0.50, duration = 0.42, flash = 0.32, size = 17 },
	{ count = 14, spread = 0.65, reach = 0.68, duration = 0.53, flash = 0.46, size = 20 },
}
local strikeTime = 0.36
local lightningBolts = {
	{ delay = 0.000, lane = -0.20, reach = 0.69, brightness = 0.90 },
	{ delay = 0.028, lane = 0.08, reach = 0.91, brightness = 1.00, mirrored = true },
	{ delay = 0.060, lane = 0.27, reach = 0.53, brightness = 0.72 },
}

local function lightTexture(frame, layer, file)
	local texture = frame:CreateTexture(nil, layer)
	texture:SetTexture(media .. file)
	texture:SetBlendMode("ADD")
	texture:SetSnapToPixelGrid(false)
	texture:SetTexelSnappingBias(0)
	texture:SetAlpha(0)
	return texture
end

local function setGlowCell(texture, coords, cell)
	local left = (cell % glowGrid) / glowGrid
	local top = math.floor(cell / glowGrid) / glowGrid
	texture:SetTexCoord(left + coords[1] / glowGrid, top + coords[2] / glowGrid,
		left + coords[3] / glowGrid, top + coords[4] / glowGrid,
		left + coords[5] / glowGrid, top + coords[6] / glowGrid,
		left + coords[7] / glowGrid, top + coords[8] / glowGrid)
end

local function animateField(frame, direction, alpha)
	local phase = (frame.flowTime * 0.63 * glowFrames) % glowFrames
	local cell = math.floor(phase)
	local blend = phase - cell
	if frame.glowCell ~= cell then
		frame.glowCell = cell
		setGlowCell(frame.field, direction.coords, cell)
		setGlowCell(frame.nextField, direction.coords, (cell + 1) % glowFrames)
		setGlowCell(frame.burstFlash, direction.coords, cell)
	end
	-- Additive textures share the same opacity budget through the transition.
	frame.field:SetAlpha(alpha * (1 - blend))
	frame.nextField:SetAlpha(alpha * blend)
end

local function clearTierBurst(frame)
	frame.burstStart = nil
	frame.burstFlash:SetAlpha(0)
	for _, texture in ipairs(frame.burstMotes) do texture:SetAlpha(0) end
end

local function animateTierBurst(frame, direction, across, along)
	local burst = frame.burst
	local progress = (frame.time - frame.burstStart) / burst.duration
	if progress >= 1 then
		clearTierBurst(frame)
		return
	end

	local fade = (1 - progress) ^ 1.6 * math.min(1, progress * 12)
	local travel = 1 - (1 - progress) ^ 2
	frame.burstFlash:SetAlpha(burst.flash * fade * (1 - progress))
	for index = 1, burst.count do
		local texture = frame.burstMotes[index]
		local lane = (index - 1) / (burst.count - 1) - 0.5
		local speed = 0.56 + ((index * 7) % 9) * 0.052
		local diameter = math.min(math.min(across, along) * 0.14, burst.size + (index % 4) * 2)
		local cross = lane * (0.08 + burst.spread * travel) * (across - diameter)
		local position = (0.20 + travel * burst.reach * speed - 0.5) * (along - diameter) * direction.sign
		if direction.vertical then
			texture:SetPoint("CENTER", frame, "CENTER", cross, position)
		else
			texture:SetPoint("CENTER", frame, "CENTER", position, cross)
		end
		texture:SetSize(diameter, diameter)
		texture:SetAlpha(fade * (0.65 + (index % 4) * 0.10))
	end
end

local function clearLightning(frame)
	frame.strikeStart = nil
	for _, texture in ipairs(frame.bolts) do texture:SetAlpha(0) end
end

local function animateLightning(frame, direction, across, along)
	local elapsed = frame.time - frame.strikeStart
	if elapsed >= strikeTime + lightningBolts[#lightningBolts].delay then
		clearLightning(frame)
		return
	end
	for index, bolt in ipairs(lightningBolts) do
		local texture = frame.bolts[index]
		local age = math.max(0, elapsed - bolt.delay)
		local rise = math.min(1, age / 0.075)
		local fade = math.max(0, 1 - (age / strikeTime)) ^ 2
		local width = math.min(across * 0.37, along * 0.45)
		local length = along * bolt.reach * (0.18 + 0.82 * rise)
		local cross = across * bolt.lane
		local position = (length - along) * 0.5 * direction.sign
		if direction.vertical then
			texture:SetPoint("CENTER", frame, "CENTER", cross, position)
			texture:SetSize(width, length)
		else
			texture:SetPoint("CENTER", frame, "CENTER", position, cross)
			texture:SetSize(length, width)
		end
		texture:SetAlpha(bolt.brightness * fade * math.min(1, age / 0.035))
	end
end

local function animate(frame, elapsed)
	frame.time = frame.time + elapsed
	local direction, style, intensity = frame.direction, frame.style, frame.intensity
	if not direction then return end
	frame.flowTime = frame.flowTime + elapsed * style.speed
	local time = frame.time
	local width, height = frame:GetSize()
	if width <= 0 or height <= 0 then return end
	local across, along = width, height
	if not direction.vertical then across, along = height, width end

	local pulse = 1 - style.pulse * (0.5 - 0.5 * math.sin(time * style.speed * 7))
	-- Breakpoints add brightness on top of a visible idle glow.
	animateField(frame, direction, (0.42 + 0.58 * intensity) * pulse)
	local brightness = (0.52 + 0.42 * intensity) * pulse
	local maxSize = math.min(width, height) * 0.18
	local sizeScale = math.min(1, math.min(width, height) / 180)
	for index, mote in ipairs(frame.motes) do
		local progress = (frame.flowTime * mote.speed + mote.phase) % 1
		local diameter = math.min(maxSize, mote.size * sizeScale * style.size)
		local length = diameter * mote.stretch
		local drift = mote.lane * (0.60 + 0.38 * progress) + 0.047 * math.sin(time * mote.speed + index)
		local cross = drift * (across - diameter)
		local travel = progress * (0.80 + 0.20 * progress)
		local position = (travel - 0.5) * (along - length) * direction.sign
		local fade = math.sin(progress * math.pi) ^ 1.6
		local shimmer = 0.77 + 0.23 * math.sin(time * style.shimmer * mote.speed * 4 + index)

		if direction.vertical then
			mote.texture:SetPoint("CENTER", frame, "CENTER", cross, position)
			mote.texture:SetSize(diameter, length)
		else
			mote.texture:SetPoint("CENTER", frame, "CENTER", position, cross)
			mote.texture:SetSize(length, diameter)
		end
		mote.texture:SetAlpha(brightness * fade * shimmer * mote.brightness)
	end
	if frame.burstStart then animateTierBurst(frame, direction, across, along) end
	if frame.strikeStart then animateLightning(frame, direction, across, along) end
end

local function createVisual(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame.time = 0
	frame.flowTime = 0
	local layers = CreateFrame("Frame", nil, frame)
	layers:SetAllPoints()
	frame.layers = layers
	frame.field = lightTexture(layers, "BACKGROUND", "Glow.tga")
	frame.field:SetAllPoints()
	frame.nextField = lightTexture(layers, "BACKGROUND", "Glow.tga")
	frame.nextField:SetAllPoints()
	frame.burstFlash = lightTexture(layers, "ARTWORK", "Glow.tga")
	frame.burstFlash:SetAllPoints()
	frame.motes = {}
	for index = 1, 14 do
		frame.motes[index] = {
			texture = lightTexture(layers, "ARTWORK", "Ember.tga"),
			lane = ((index * 0.618034) % 1 - 0.5) * 0.86,
			phase = (index * 0.381966) % 1,
			speed = 0.65 + ((index * 7) % 13) * 0.047,
			size = 9 + ((index * 3) % 11),
			stretch = 1.05 + (index % 5) * 0.095,
			brightness = 0.61 + (index % 7) * 0.062,
		}
	end
	frame.burstMotes = {}
	for index = 1, tierBursts[#tierBursts].count do
		frame.burstMotes[index] = lightTexture(layers, "OVERLAY", "Ember.tga")
	end
	frame.bolts = {}
	for index = 1, #lightningBolts do
		frame.bolts[index] = lightTexture(layers, "OVERLAY", "Lightning.tga")
	end
	frame:SetScript("OnUpdate", animate)
	frame:SetScript("OnSizeChanged", function(self) animate(self, 0) end)
	frame:SetScript("OnHide", function(self)
		clearLightning(self)
		clearTierBurst(self)
		self.energyCharged = false
		self.lastTier = nil
	end)
	return frame
end

function addon:SetGlowState(frame, direction, powerType, color, intensity, opacity)
	local orientation = directions[direction]
	local previousIntensity = frame.intensity
	frame.intensity = intensity
	if frame.opacity ~= opacity then
		frame.opacity = opacity
		frame.layers:SetAlpha(opacity)
	end
	local tier = math.floor(intensity * 3 + 0.5)
	if frame.lastTier and tier > frame.lastTier then
		clearTierBurst(frame)
		frame.burst = tierBursts[tier]
		frame.burstStart = frame.time
	end
	frame.lastTier = tier
	local energyCharged = powerType == self.energyPower and intensity == 1
	if energyCharged and not frame.energyCharged and not frame.strikeStart then
		frame.strikeStart = frame.time
	elseif powerType ~= self.energyPower and frame.strikeStart then
		clearLightning(frame)
	end
	frame.energyCharged = energyCharged
	if frame.direction == orientation and frame.color == color and frame.powerType == powerType then
		if intensity ~= previousIntensity then animate(frame, 0) end
		return
	end
	frame.direction, frame.color, frame.powerType = orientation, color, powerType
	frame.style = styles[powerType] or defaultStyle
	local r, g, b = unpack(color)
	frame.glowCell = nil
	frame.field:SetVertexColor(r, g, b)
	frame.nextField:SetVertexColor(r, g, b)
	frame.burstFlash:SetVertexColor(0.25 + 0.75 * r, 0.25 + 0.75 * g, 0.25 + 0.75 * b)
	for _, mote in ipairs(frame.motes) do
		mote.texture:SetTexCoord(unpack(orientation.coords))
		mote.texture:SetVertexColor(0.34 + 0.66 * r, 0.34 + 0.66 * g, 0.34 + 0.66 * b)
	end
	for _, texture in ipairs(frame.burstMotes) do
		texture:SetVertexColor(0.45 + 0.55 * r, 0.45 + 0.55 * g, 0.45 + 0.55 * b)
	end
	local coords = orientation.coords
	for index, bolt in ipairs(lightningBolts) do
		local texture = frame.bolts[index]
		texture:SetVertexColor(0.625 + 0.375 * r, 0.625 + 0.375 * g, 0.625 + 0.375 * b)
		if bolt.mirrored then
			texture:SetTexCoord(1 - coords[1], coords[2], 1 - coords[3], coords[4],
				1 - coords[5], coords[6], 1 - coords[7], coords[8])
		else
			texture:SetTexCoord(unpack(coords))
		end
	end
	animate(frame, 0)
end

function addon:CreateGlow()
	local frame = createVisual(UIParent)
	frame:SetFrameStrata("BACKGROUND")
	frame:SetClampedToScreen(true)
	frame:SetResizable(true)
	frame:SetResizeBounds(self.minSize, self.minSize, self.maxSize.width, self.maxSize.height)
	frame:EnableMouse(false)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		addon:SavePosition()
	end)

	local controls = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	controls:SetAllPoints()
	controls:SetFrameLevel(frame.layers:GetFrameLevel() + 1)
	controls:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	controls:SetBackdropBorderColor(1, 0.82, 0, 0.8)
	controls:Hide()
	frame.editControls = controls

	local grip = CreateFrame("Button", nil, controls)
	grip:SetSize(24, 24)
	grip:SetPoint("BOTTOMRIGHT")
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then frame:StartSizing("BOTTOMRIGHT") end
	end)
	grip:SetScript("OnMouseUp", function(_, button)
		if button == "LeftButton" then
			frame:StopMovingOrSizing()
			addon:SavePosition()
		end
	end)

	local lock = CreateFrame("Button", nil, controls, "UIPanelButtonTemplate")
	lock:SetSize(64, 22)
	lock:SetPoint("BOTTOMLEFT", controls, "TOPLEFT", 0, 2)
	lock:SetClampedToScreen(true)
	lock:SetText("Done")
	lock:SetScript("OnClick", function()
		addon:SetEditable(false)
		addon:OpenOptions()
	end)
	frame:Hide()
	self.glow = frame
end

function addon:CreateGlowPreview(holder)
	self.previewHolder = holder
	local preview = createVisual(holder)
	preview:SetPoint("CENTER")

	local overlay = CreateFrame("Frame", nil, holder)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(preview.layers:GetFrameLevel() + 1)
	local tierText = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	tierText:SetPoint("TOPRIGHT", -8, -8)
	local function resetCycle()
		preview.tier, preview.tierElapsed = 0, 0
		tierText:SetText(tierLabels[1])
	end
	resetCycle()
	preview:HookScript("OnHide", resetCycle)
	preview:SetScript("OnUpdate", function(frame, elapsed)
		animate(frame, elapsed)
		if not frame.direction then return end
		frame.tierElapsed = (frame.tierElapsed + elapsed) % (previewSecondsPerTier * #tierLabels)
		local tier = math.floor(frame.tierElapsed / previewSecondsPerTier)
		if frame.tier ~= tier then
			frame.tier = tier
			tierText:SetText(tierLabels[tier + 1])
			self:SetGlowState(frame, self.db.direction, frame.powerType, frame.color, tier / 3, frame.opacity)
		end
	end)
	holder:SetScript("OnSizeChanged", function() self:ResizePreview() end)
	self.preview = preview
end

function addon:ResizePreview()
	if not self.preview then return end
	local width, height = self.previewHolder:GetSize()
	if width <= 12 or height <= 12 then return end
	local db = self.db
	local scale = math.min((width - 12) / db.width, (height - 12) / db.height, 1)
	self.preview:SetSize(db.width * scale, db.height * scale)
end
