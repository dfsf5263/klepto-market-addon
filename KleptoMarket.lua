local addonName, ns = ...

local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
for _, event in ipairs(ns.MARKET_EVENTS) do frame:RegisterEvent(event) end
for _, event in ipairs(ns.LEDGER_EVENTS) do frame:RegisterEvent(event) end
for _, event in ipairs(ns.CHAT_EVENTS) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, name, ...)
	if event == "ADDON_LOADED" and name == addonName then
		ns.loadedAt = time()
		KleptoMarketDB = KleptoMarketDB or {}
		ns.TidyLedger()
		ns.AddToTooltips()
		ns.AddOptions()
		ns.StartChat()
	elseif event == "AUCTION_HOUSE_SHOW" then
		-- The auction house window is made the first time it opens, so wait a moment for it.
		C_Timer.After(0, ns.ShowPanelButton)
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		ns.NameArrived(name)
	elseif event == "PLAYER_LOGOUT" then
		-- The game writes this to disk next, on a reload as well as a logout, and the app reads it.
		KleptoMarketDB.format = ns.FORMAT
		KleptoMarketDB.version = getMetadata(addonName, "Version")
		KleptoMarketDB.savedAt = time()
		KleptoMarketDB.pricesFrom = ns.DataState(KleptoMarketData) == "ok" and KleptoMarketData.takenAt or nil
	elseif not ns.ChatEvent(event, name, ...) then
		ns.LedgerEvent(event, name, ...)
		ns.MarketEvent(event, name, ...)
	end
end)
