-- The Klepto Market page in the game's own Options, under AddOns.
local _, ns = ...

local SWITCHES = {
	{ "GUILD", "Answer in guild chat", "When someone types !price or !pc and an item link in guild chat, answer there. If several members have this on, only one answers." },
	{ "PARTY", "Answer in party chat", "When someone types !price or !pc and an item link in party chat, answer there. If several members have this on, only one answers." },
	{ "WHISPER", "Answer whispers", "When anyone whispers you !price or !pc and an item link, from a character or as a Battle.net friend, whisper the prices back." },
}

function ns.AddOptions()
	KleptoMarketDB.chat = KleptoMarketDB.chat or {}
	local category = Settings.RegisterVerticalLayoutCategory("Klepto Market")
	Settings.RegisterInitializer(category, CreateSettingsListSectionHeaderInitializer("Price answers in chat"))
	for _, switch in ipairs(SWITCHES) do
		local key, name, about = unpack(switch)
		local setting = Settings.RegisterAddOnSetting(category, "KLEPTOMARKET_CHAT_" .. key, key, KleptoMarketDB.chat, Settings.VarType.Boolean, name, true)
		Settings.CreateCheckbox(category, setting, about .. " It also answers in dungeons and fights, unless the game blocks it.")
	end
	Settings.RegisterAddOnCategory(category)
end
