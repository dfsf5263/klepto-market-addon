local addonName, ns = ...

local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" and name == addonName then
		ns.loadedAt = time()
		KleptoMarketDB = KleptoMarketDB or {}
	elseif event == "AUCTION_HOUSE_SHOW" then
		-- The auction house window is made the first time it opens, so wait a moment for it.
		C_Timer.After(0, ns.ShowRefreshButton)
	elseif event == "PLAYER_LOGOUT" then
		-- The game writes this to disk next, on a reload as well as a logout, and the app reads it.
		KleptoMarketDB.format = ns.FORMAT
		KleptoMarketDB.version = getMetadata(addonName, "Version")
		KleptoMarketDB.savedAt = time()
		KleptoMarketDB.pricesFrom = ns.DataState(KleptoMarketData) == "ok" and KleptoMarketData.takenAt or nil
	end
end)
