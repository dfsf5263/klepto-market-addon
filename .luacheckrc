std = "lua51"
max_line_length = 180
globals = { "KleptoMarketData", "KleptoMarketDB" }
read_globals = { "AuctionHouseFrame", "ButtonFrameTemplate_HidePortrait", "C_AddOns", "C_AuctionHouse", "C_Item", "C_Timer", "C_TooltipInfo", "CreateFrame", "DisenchantValueAuctionPanel", "Enum", "GameTooltip", "GetAddOnMetadata", "GetMoney", "GetMoneyString", "ReloadUI", "TooltipDataProcessor", "UnitFactionGroup", "date", "hooksecurefunc", "issecretvalue", "time" }
files["tests"] = { globals = { "AuctionHouseFrame", "C_AddOns", "C_AuctionHouse", "C_Item", "C_Timer", "C_TooltipInfo", "CreateFrame", "DisenchantValueAuctionPanel", "Enum", "GameTooltip", "GetMoney", "GetMoneyString", "ReloadUI", "TooltipDataProcessor", "UnitFactionGroup", "date", "hooksecurefunc", "time" }, ignore = { "212", "213" } }
files["samples"] = { ignore = { "631" } }
