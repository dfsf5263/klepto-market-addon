-- The Refresh button above the auction house window. The game only reads new data when the interface loads, so clicking it reloads.
local _, ns = ...

local GOLD = { 0.95, 0.76, 0.31 }
local button

local function update()
	local text, standOut = ns.ButtonText(KleptoMarketData, ns.loadedAt, time())
	button:SetText(text)
	button:SetWidth(button:GetFontString():GetStringWidth() + 36)
	button.Glow:SetShown(standOut)
	if standOut then button.Pulse:Play() else button.Pulse:Stop() end
	if standOut then button:GetFontString():SetTextColor(1, 0.87, 0.45) else button:GetFontString():SetTextColor(1, 1, 1) end
	if GameTooltip:IsOwned(button) then button:GetScript("OnEnter")(button) end
end

local function create()
	button = CreateFrame("Button", "KleptoMarketRefreshButton", AuctionHouseFrame, "UIPanelButtonTemplate")
	button:SetHeight(26)
	button:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "TOPRIGHT", 0, 2)
	button:SetClampedToScreen(true)

	button.Glow = button:CreateTexture(nil, "OVERLAY")
	button.Glow:SetAllPoints()
	button.Glow:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
	button.Glow:SetBlendMode("ADD")
	button.Pulse = button.Glow:CreateAnimationGroup()
	button.Pulse:SetLooping("BOUNCE")
	local fade = button.Pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.35)
	fade:SetDuration(1.2)

	button:SetScript("OnClick", function() ReloadUI() end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("KleptoMarket")
		for _, line in ipairs(ns.ButtonTip(KleptoMarketData, ns.loadedAt, time())) do GameTooltip:AddLine(line, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- Only runs while the auction house is open.
	local wait = 0
	button:SetScript("OnUpdate", function(_, seconds)
		wait = wait + seconds
		if wait < 5 then return end
		wait = 0
		update()
	end)
end

function ns.ShowRefreshButton()
	if not AuctionHouseFrame then return end
	if not button then create() end
	update()
	return button
end
