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
	[0] = { file = "Star.tga", speed = 0.82, size = 1.13, stretch = 1.0, wobble = 0.085, flicker = 8 },
	[1] = { file = "Lightning.tga", speed = 1.42, size = 0.98, stretch = 2.2, wobble = 0.048, flicker = 21 },
	[3] = { file = "Ember.tga", speed = 1.0, size = 1.0, stretch = 1.05, wobble = 0.027, flicker = 4 },
}
local defaultStyle = styles[3]

local tiers = {
	[0] = { height = 0.16, wave = 0.14, glow = 0.39, body = 0.11, interval = 0.63, life = 3.5, moteAlpha = 0.43 },
	[1] = { height = 0.32, wave = 0.24, glow = 0.55, body = 0.24, interval = 0.40, life = 3.0, moteAlpha = 0.64 },
	[2] = { height = 0.53, wave = 0.48, glow = 0.68, body = 0.46, interval = 0.23, life = 2.3, moteAlpha = 0.80 },
	[3] = { height = 1.00, wave = 0.87, glow = 0.83, body = 0.92, interval = 0.105, life = 1.72, moteAlpha = 1.00 },
}
local minFill = 0.12
local glowGrid, glowFrames = 8, 16 -- Four sequences of 16 frames in Glow.tga.
addon.tierLabels = { [0] = "Idle", "33%", "66%", "100%" }
local previewSecondsPerTier = 5
local tierBursts = {
	{ count = 5, spread = 0.27, reach = 0.30, duration = 0.31, flash = 0.19, size = 14 },
	{ count = 9, spread = 0.44, reach = 0.50, duration = 0.42, flash = 0.32, size = 17 },
	{ count = 14, spread = 0.65, reach = 0.78, duration = 0.53, flash = 0.46, size = 20 },
}
local strikeTime = 0.36
local lightningBolts = {
	{ delay = 0.000, lane = -0.20, reach = 0.69, brightness = 0.90 },
	{ delay = 0.028, lane = 0.08, reach = 0.91, brightness = 1.00, mirrored = true },
	{ delay = 0.060, lane = 0.27, reach = 0.53, brightness = 0.72 },
}

local function lightTexture(frame, layer, file, blend)
	local texture = frame:CreateTexture(nil, layer)
	texture:SetTexture(media .. file)
	texture:SetBlendMode(blend or "ADD")
	texture:SetSnapToPixelGrid(false)
	texture:SetTexelSnappingBias(0)
	texture:SetAlpha(0)
	return texture
end

local function place(region, frame, direction, cross, position, width, length)
	if direction.vertical then
		region:SetPoint("CENTER", frame, "CENTER", cross, position)
		region:SetSize(width, length)
	else
		region:SetPoint("CENTER", frame, "CENTER", position, cross)
		region:SetSize(length, width)
	end
end

local function setGlowCell(texture, coords, cell)
	local left = (cell % glowGrid) / glowGrid
	local top = math.floor(cell / glowGrid) / glowGrid
	texture:SetTexCoord(left + coords[1] / glowGrid, top + coords[2] / glowGrid,
		left + coords[3] / glowGrid, top + coords[4] / glowGrid,
		left + coords[5] / glowGrid, top + coords[6] / glowGrid,
		left + coords[7] / glowGrid, top + coords[8] / glowGrid)
end

local function animateField(frame, direction, tier, elapsed, across, along)
	local fill = frame.targetFill
	if frame.fill then
		fill = frame.fill + (fill - frame.fill) * (1 - math.exp(-elapsed * 16))
		if math.abs(fill - frame.targetFill) < 0.001 then fill = frame.targetFill end
	end
	if frame.fill ~= fill or frame.fieldAcross ~= across or frame.fieldAlong ~= along then
		frame.fill, frame.fieldAcross, frame.fieldAlong = fill, across, along
		place(frame.gradient, frame, direction, 0, along * (fill - 1) * 0.5 * direction.sign, across, along * fill)
	end

	frame.waveTime = (frame.waveTime + elapsed * tier.wave * frame.style.speed) % 1
	local phase = frame.waveTime * glowFrames
	local step = math.floor(phase)
	local offset = frame.currentTier * glowFrames
	local cell = offset + step
	if frame.glowCell ~= cell then
		frame.glowCell = cell
		local nextCell = offset + (step + 1) % glowFrames
		setGlowCell(frame.field, direction.coords, cell)
		setGlowCell(frame.nextField, direction.coords, nextCell)
		setGlowCell(frame.body, direction.coords, cell)
		setGlowCell(frame.nextBody, direction.coords, nextCell)
		setGlowCell(frame.burstFlash, direction.coords, cell)
	end
	local blend = phase - step
	frame.field:SetAlpha(tier.glow * (1 - blend))
	frame.nextField:SetAlpha(tier.glow * blend)
	-- The blended body adds pigment on bright backgrounds.
	frame.body:SetAlpha(tier.body * (1 - blend))
	frame.nextBody:SetAlpha(tier.body * blend)
end

local function random(frame)
	-- A private random sequence keeps the two displays independent.
	frame.randomState = (frame.randomState * 16807) % 2147483647
	return frame.randomState / 2147483647
end

local function spawnMote(frame, tier, style)
	for _, mote in ipairs(frame.motes) do
		if not mote.age then
			mote.age = 0
			mote.life = tier.life / style.speed * (0.68 + random(frame) * 0.70)
			mote.lane = (random(frame) - 0.5) * 0.73
			mote.phase = random(frame) * math.pi * 2
			mote.wobble = 2.2 + random(frame) * 3.1
			mote.size = (10 + random(frame) * 12) * style.size
			mote.brightness = 0.66 + random(frame) * 0.34
			mote.reach = frame.fill
			return
		end
	end
end

local function animateMotes(frame, direction, tier, style, elapsed, across, along)
	local sizeScale = math.min(1, math.min(across, along) / 145)
	for _, mote in ipairs(frame.motes) do
		if mote.age then
			mote.age = mote.age + elapsed
			local progress = mote.age / mote.life
			if progress >= 1 then
				mote.age = nil
				mote.texture:SetAlpha(0)
			else
				local width = mote.size * sizeScale
				local length = math.min(width * style.stretch, along * mote.reach * 0.47)
				local cross = (mote.lane + style.wobble * math.sin(mote.phase + mote.age * mote.wobble)) * (across - width)
				local travel = progress * (0.82 + 0.18 * progress)
				local rise = length * 0.5 + travel * (along * mote.reach - length)
				local position = (rise - along * 0.5) * direction.sign
				local fade = math.min(1, progress * 11, (1 - progress) * 4.5)
				local crestFade = math.max(0, math.min(1, (along * frame.fill - rise) / length))
				local shimmer = 0.73 + 0.27 * math.sin(mote.phase + mote.age * style.flicker)
				place(mote.texture, frame, direction, cross, position, width, length)
				mote.texture:SetAlpha(tier.moteAlpha * mote.brightness * shimmer * fade * crestFade)
			end
		end
	end

	frame.spawnDelay = frame.spawnDelay - elapsed
	if frame.spawnDelay <= 0 then
		spawnMote(frame, tier, style)
		frame.spawnDelay = tier.interval / style.speed * (0.50 + random(frame) * 1.14)
	end
end

local function clearMotes(frame)
	for _, mote in ipairs(frame.motes) do
		mote.age = nil
		mote.texture:SetAlpha(0)
	end
	frame.spawnDelay = 0
end

local function clearTierBurst(frame)
	frame.burstStart = nil
	frame.burstFlash:SetAlpha(0)
	for _, mote in ipairs(frame.burstMotes) do mote.texture:SetAlpha(0) end
end

local function startTierBurst(frame, tier)
	clearTierBurst(frame)
	local burst = tierBursts[tier]
	frame.burst = burst
	frame.burstStart = frame.time
	for index = 1, burst.count do
		local mote = frame.burstMotes[index]
		mote.lane = random(frame) - 0.5
		mote.speed = 0.56 + random(frame) * 0.39
		mote.delay = random(frame) * 0.12
		mote.size = burst.size + random(frame) * 5
	end
end

local function animateTierBurst(frame, direction, across, along)
	local burst = frame.burst
	local progress = (frame.time - frame.burstStart) / burst.duration
	if progress >= 1 then
		clearTierBurst(frame)
		return
	end

	local fade = (1 - progress) ^ 1.6 * math.min(1, progress * 12)
	frame.burstFlash:SetAlpha(burst.flash * fade * (1 - progress))
	for index = 1, burst.count do
		local mote = frame.burstMotes[index]
		local age = math.max(0, progress - mote.delay)
		local travel = 1 - (1 - age) ^ 2
		local width = math.min(math.min(across, along) * 0.14, mote.size)
		local length = math.min(width * frame.style.stretch, along * frame.fill * 0.47)
		local cross = mote.lane * (0.11 + burst.spread * travel) * (across - width)
		local reach = math.min(frame.fill, burst.reach)
		local position = ((length - along) * 0.5 + travel * (along * reach - length) * mote.speed) * direction.sign
		place(mote.texture, frame, direction, cross, position, width, length)
		mote.texture:SetAlpha(math.min(1, age * 13) * (1 - progress) ^ 1.7 * mote.speed)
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
		local age = math.max(0, elapsed - bolt.delay)
		local rise = math.min(1, age / 0.075)
		local fade = math.max(0, 1 - (age / strikeTime)) ^ 2
		local width = math.min(across * 0.37, along * 0.45)
		local length = along * bolt.reach * (0.18 + 0.82 * rise)
		local position = (length - along) * 0.5 * direction.sign
		local texture = frame.bolts[index]
		place(texture, frame, direction, across * bolt.lane, position, width, length)
		texture:SetAlpha(bolt.brightness * fade * math.min(1, age / 0.035))
	end
end

local function animate(frame, elapsed)
	frame.time = frame.time + elapsed
	local direction = frame.direction
	if not direction then return end
	local width, height = frame:GetSize()
	if width <= 0 or height <= 0 then return end
	local across, along = width, height
	if not direction.vertical then across, along = height, width end
	local tier = tiers[frame.currentTier]
	animateField(frame, direction, tier, elapsed, across, along)
	animateMotes(frame, direction, tier, frame.style, elapsed, across, along)
	if frame.burstStart then animateTierBurst(frame, direction, across, along) end
	if frame.strikeStart then animateLightning(frame, direction, across, along) end
end

local function createVisual(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame.time, frame.waveTime = 0, 0
	frame.randomState = math.random(1, 2147483646)
	frame.spawnDelay = 0
	local layers = CreateFrame("Frame", nil, frame)
	layers:SetAllPoints()
	frame.layers = layers
	local gradient = CreateFrame("Frame", nil, layers)
	gradient:SetFrameLevel(layers:GetFrameLevel())
	frame.gradient = gradient
	frame.body = lightTexture(gradient, "BACKGROUND", "Glow.tga", "BLEND")
	frame.nextBody = lightTexture(gradient, "BACKGROUND", "Glow.tga", "BLEND")
	frame.field = lightTexture(gradient, "BORDER", "Glow.tga")
	frame.nextField = lightTexture(gradient, "BORDER", "Glow.tga")
	frame.burstFlash = lightTexture(gradient, "ARTWORK", "Glow.tga")
	for _, texture in ipairs({ frame.body, frame.nextBody, frame.field, frame.nextField, frame.burstFlash }) do
		texture:SetAllPoints()
	end
	frame.motes = {}
	for index = 1, 30 do
		frame.motes[index] = { texture = lightTexture(layers, "ARTWORK", "Ember.tga") }
	end
	frame.burstMotes = {}
	for index = 1, tierBursts[#tierBursts].count do
		frame.burstMotes[index] = { texture = lightTexture(layers, "OVERLAY", "Ember.tga") }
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
		clearMotes(self)
		self.energyCharged = false
		self.currentTier, self.fill = nil, nil
		self.direction, self.glowCell = nil, nil
	end)
	return frame
end

local function styleParticles(particles, file, coords, r, g, b, retintTexture)
	for _, mote in ipairs(particles) do
		local texture = mote.texture
		if retintTexture then texture:SetTexture(media .. file) end
		texture:SetTexCoord(unpack(coords))
		texture:SetVertexColor(r, g, b)
	end
end

function addon:SetGlowState(frame, direction, powerType, color, tier, opacity, fraction, spellReady)
	local orientation = directions[direction]
	local look = tiers[tier]
	local fill = fraction or look.height
	if spellReady then fill = math.max(fill, look.height) end
	frame.targetFill = math.max(minFill, fill)
	if frame.opacity ~= opacity then
		frame.opacity = opacity
		frame.layers:SetAlpha(opacity)
	end
	local previousTier = frame.currentTier
	frame.currentTier = tier
	if previousTier and tier > previousTier then
		startTierBurst(frame, tier)
		frame.spawnDelay = 0
	end
	local energyCharged = powerType == self.energyPower and tier == 3
	if energyCharged and not frame.energyCharged and not frame.strikeStart then
		frame.strikeStart = frame.time
	elseif powerType ~= self.energyPower and frame.strikeStart then
		clearLightning(frame)
	end
	frame.energyCharged = energyCharged

	local style = styles[powerType] or defaultStyle
	if frame.direction == orientation and frame.color == color and frame.powerType == powerType then
		if tier ~= previousTier then animate(frame, 0) end
		return
	end
	if frame.direction ~= orientation then frame.fieldAcross = nil end
	local styleChanged = frame.style ~= style
	if styleChanged then clearMotes(frame) end
	frame.direction, frame.color, frame.powerType, frame.style = orientation, color, powerType, style
	local r, g, b = unpack(color)
	frame.glowCell = nil
	frame.body:SetVertexColor(0.57 * r, 0.57 * g, 0.57 * b)
	frame.nextBody:SetVertexColor(0.57 * r, 0.57 * g, 0.57 * b)
	frame.field:SetVertexColor(r, g, b)
	frame.nextField:SetVertexColor(r, g, b)
	frame.burstFlash:SetVertexColor(0.25 + 0.75 * r, 0.25 + 0.75 * g, 0.25 + 0.75 * b)
	local coords = orientation.coords
	styleParticles(frame.motes, style.file, coords, 0.34 + 0.66 * r, 0.34 + 0.66 * g, 0.34 + 0.66 * b, styleChanged)
	styleParticles(frame.burstMotes, style.file, coords, 0.45 + 0.55 * r, 0.45 + 0.55 * g, 0.45 + 0.55 * b, styleChanged)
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
	function preview:SetTier(tier)
		self.tier = tier
		tierText:SetText(addon.tierLabels[tier])
	end
	local function resetCycle()
		preview.tierElapsed = 0
		preview:SetTier(preview.heldTier or 0)
	end
	resetCycle()
	preview:HookScript("OnHide", resetCycle)
	preview:SetScript("OnUpdate", function(frame, elapsed)
		animate(frame, elapsed)
		if not frame.direction or frame.heldTier ~= nil then return end
		frame.tierElapsed = frame.tierElapsed + elapsed
		if frame.tierElapsed >= previewSecondsPerTier then
			local steps = math.floor(frame.tierElapsed / previewSecondsPerTier)
			frame.tierElapsed = frame.tierElapsed % previewSecondsPerTier
			frame:SetTier(((frame.tier or 0) + steps) % 4)
			self:SetGlowState(frame, self.db.direction, frame.powerType, frame.color, frame.tier, frame.opacity)
		end
	end)
	self.preview = preview
end

function addon:SetPreviewMode(heldTier)
	local preview = self.preview
	preview.heldTier, preview.tierElapsed = heldTier, 0
	if heldTier ~= nil then preview:SetTier(heldTier) end
	self:UpdateState()
end

function addon:ResizePreview()
	if not self.preview then return end
	local width, height = self.previewHolder:GetSize()
	if width <= 12 or height <= 12 then return end
	local db = self.db
	local glowWidth = self.prdWidth or db.width
	local scale = math.min((width - 12) / glowWidth, (height - 12) / db.height, 1)
	self.preview:SetSize(glowWidth * scale, db.height * scale)
end
