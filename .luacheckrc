std = "lua51"
max_line_length = 180
globals = { "KleptoMarketData", "KleptoMarketDB" }
read_globals = { "AuctionHouseFrame", "C_AddOns", "C_Timer", "CreateFrame", "GameTooltip", "GetAddOnMetadata", "ReloadUI", "date", "time" }
files["tests"] = { globals = { "AuctionHouseFrame", "C_AddOns", "C_Timer", "CreateFrame", "GameTooltip", "ReloadUI", "date", "time" }, ignore = { "212", "213" } }
files["samples"] = { ignore = { "631" } }
