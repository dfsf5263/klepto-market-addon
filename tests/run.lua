-- Runs outside the game: lua5.1 tests/run.lua
date, time = os.date, os.time
local passed, failed = 0, 0
local function test(name, body)
	local ok, problem = pcall(body)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. "\n  " .. tostring(problem)) end
end
local function same(expected, actual)
	if expected ~= actual then error(("expected %s, got %s"):format(tostring(expected), tostring(actual)), 2) end
end
local function has(text, part)
	if not text:find(part, 1, true) then error(("%q is not in %q"):format(part, text), 2) end
end

-- Just enough of the game to load the addon and click the button.
local function game(data, saved)
	local g = { saved = saved, reloads = 0, tip = {}, named = {}, timers = {}, sent = {}, gold = 1000000 }
	local function widget(scripts)
		local w = { scripts = scripts or {} }
		return setmetatable(w, { __index = function(_, method)
			if method == "SetScript" then return function(self, what, f) self.scripts[what] = f end end
			if method == "HookScript" then return function(self, what, f) self.hooks = self.hooks or {}; self.hooks[what] = f end end
			if method == "SetPoint" then return function(self, ...) self.points = self.points or {}; table.insert(self.points, { ... }) end end
			if method == "GetScript" then return function(self, what) return self.scripts[what] end end
			if method == "SetText" then return function(self, text) self.text = text end end
			if method == "GetStringWidth" then return function() return 100 end end
			if method == "SetShown" then return function(self, shown) self.shown = shown end end
			if method == "Show" then return function(self) self.shown = true end end
			if method == "Hide" then return function(self) local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end end
			if method == "IsShown" then return function(self) return self.shown end end
			if method == "SetEnabled" then return function(self, on) self.enabled = on end end
			if method == "SetNumber" then return function(self, n) self.number = n end end
			if method == "GetNumber" then return function(self) return self.number end end
			if method == "GetFontString" then return function(self) self.font = self.font or widget(); return self.font end end
			if method:find("^Create") then return function() return widget() end end
			for _, verb in ipairs({ "Set", "Get", "Is", "Has", "Enable", "Register", "Play", "Stop", "Clear", "Add" }) do
				if method:find("^" .. verb) then return function() end end
			end
		end })
	end
	g.now = os.time({ year = 2030, month = 1, day = 2, hour = 19, min = 20 })
	time = function(t) return t and os.time(t) or g.now end
	KleptoMarketData, KleptoMarketDB, AuctionHouseFrame, DisenchantValueAuctionPanel = data, nil, nil, nil
	g.widget = widget
	hooksecurefunc = function(where, name, f)
		if type(where) == "string" then where, name, f = _G, where, name end
		local was = where[name]; where[name] = function(...) was(...); f(...) end
	end
	CreateFrame = function(kind, name) local w = widget(); if name then g.named[name] = w else g.frame = g.frame or w end; return w end
	C_Timer = { After = function(wait, f) if wait == 0 then f() else g.timers[#g.timers + 1] = f end end }
	C_AddOns = { GetAddOnMetadata = function() return "0.1.0" end }
	ReloadUI = function() g.reloads = g.reloads + 1 end
	GetMoneyString = function(copper) return copper .. "c" end
	GetMoney = function() return g.gold end
	UnitFactionGroup = function() return g.faction end
	Enum = { TooltipDataType = { Item = 0 }, SendAddonMessageResult = { Success = 0 } }
	TooltipDataProcessor = { AddTooltipPostCall = function(_, f) g.addToTooltip = f end }
	C_Item = { GetItemIconByID = function() return 1 end, GetItemNameByID = function() return "Known by the game" end }
	C_Item.GetItemInfo = function(link) if g.info and g.info[link] then return g.info[link], link, 3, nil, nil, nil, nil, nil, nil, nil, g.vendor end end
	local function record(name) return function(...) g.sent[#g.sent + 1] = { name, ... } end end
	C_AuctionHouse = {
		MakeItemKey = function(item) return { itemID = item, itemLevel = 0, itemSuffix = 0 } end,
		GetItemKeyInfo = function(key) return g.kinds and g.kinds[key.itemID] end,
		HasFullBrowseResults = function() return true end,
		HasFullCommoditySearchResults = function() return not g.partial end,
		HasFullItemSearchResults = function() return not g.partial end,
		GetBrowseResults = function() return g.browse end,
		GetNumCommoditySearchResults = function() return #g.listed end,
		GetCommoditySearchResultInfo = function(_, i) return g.listed[i] end,
		GetNumItemSearchResults = function(key) return #(g.listed[key.itemSuffix] or {}) end,
		GetItemSearchResultInfo = function(key, i) return g.listed[key.itemSuffix][i] end,
	}
	for _, name in ipairs({ "SendSearchQuery", "SendBrowseQuery", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "CancelCommoditiesPurchase", "PlaceBid",
		"PostItem", "ConfirmPostItem", "PostCommodity", "ConfirmPostCommodity", "CancelAuction" }) do
		C_AuctionHouse[name] = record(name)
	end
	-- A place in the bags is its item link here, and mail is a list of { subject, money, invoice, attachments }.
	C_Item.DoesItemExist = function(place) return place ~= nil end
	C_Item.GetItemLink = function(place) return place end
	C_AuctionHouse.GetAuctionInfoByID = function(id) return g.auctions and g.auctions[id] end
	C_AuctionHouse.CalculateCommodityDeposit = function(_, _, units) return units * 2 end
	C_AuctionHouse.CalculateItemDeposit = function() return 30 end
	g.mail, g.bags = {}, {}
	UnitNameUnmodified = function() return "Ann", "Example" end
	GetInboxNumItems = function() return #g.mail end
	GetInboxHeaderInfo = function(i) return nil, nil, "Auction House", g.mail[i].subject, g.mail[i].money or 0, 0, 29.5 end
	GetInboxInvoiceInfo = function(i) return unpack(g.mail[i].invoice or {}, 1, 11) end
	GetInboxItemLink = function(i, slot) local a = (g.mail[i].items or {})[slot]; return a and a[1] end
	GetInboxItem = function(i, slot) local a = (g.mail[i].items or {})[slot]; return nil, nil, nil, a and a[2] end
	TakeInboxMoney, TakeInboxItem, AutoLootMailItem, BuybackItem = function() end, function() end, function() end, function() end
	GetBuybackItemLink = function() return g.buyback end
	C_Container = { UseContainerItem = function() end, GetContainerItemInfo = function(bag, slot) return g.bags[bag .. ":" .. slot] end }
	MerchantFrame = widget()
	function g.last() local l = g.sent[#g.sent]; return l and l[1], l and l[2], l and l[3] end
	function g.elapse() local due = g.timers; g.timers = {}; for _, f in ipairs(due) do f() end end
	GameTooltip = widget()
	rawset(GameTooltip, "SetText", function() g.tip = {} end)
	rawset(GameTooltip, "AddLine", function(_, line) table.insert(g.tip, line) end)
	rawset(GameTooltip, "IsOwned", function() return false end)
	g.said, g.whispered, g.told, g.switches, issecretvalue = {}, {}, {}, {}, nil
	GetTime = function() return g.now end
	GetServerTime = GetTime
	BNIsSelf = function(friend) return friend == 1 end
	C_BattleNet = { SendWhisper = function(...) g.whispered[#g.whispered + 1] = { ... }; return true end }
	C_ChatInfo = {
		RegisterAddonMessagePrefix = function(prefix) g.prefix = prefix end,
		InChatMessagingLockdown = function() return g.locked or false end,
		SendAddonMessage = function(...) g.told[#g.told + 1] = { ... }; return g.refused or 0 end,
		SendChatMessage = function(...) g.said[#g.said + 1] = { ... } end,
	}
	CreateSettingsListSectionHeaderInitializer = function(title) return title end
	Settings = {
		VarType = { Boolean = "boolean" },
		RegisterVerticalLayoutCategory = function(name) return { name = name } end,
		RegisterInitializer = function() end,
		RegisterAddOnSetting = function(_, _, key, store, _, name, default)
			if store[key] == nil then store[key] = default end
			return { key = key, name = name }
		end,
		CreateCheckbox = function(_, setting) g.switches[#g.switches + 1] = setting.name end,
		RegisterAddOnCategory = function(category) g.options = category.name end,
	}
	g.ns = {}
	KleptoMarketDB = g.saved
	for line in io.lines("KleptoMarket.toc") do
		local file = line:match("^(%w+%.lua)%s*$")
		if file then assert(loadfile(file))("KleptoMarket", g.ns) end
	end
	function g.fire(event, ...) g.frame.scripts.OnEvent(g.frame, event, ...) end
	g.fire("ADDON_LOADED", "KleptoMarket")
	return g
end

local function ns_money(copper) return tostring(copper) end
local taken = os.time({ year = 2030, month = 1, day = 2, hour = 19, min = 15 })
local function data(at) return { format = 1, takenAt = at or taken, deals = { {}, {} } } end

test("the next update is an hour on, plus time to arrive", function()
	local ns = game().ns
	same(taken + 3780, ns.NextDue(taken, taken + 300))
	same(false, ns.IsDue(data(), taken + 300, taken + 3779))
	same(true, ns.IsDue(data(), taken + 300, taken + 3780))
end)

test("a refresh that brought nothing new waits for the next one", function()
	local ns = game().ns
	same(taken + 7380, ns.NextDue(taken, taken + 3800))
	same(taken + 7380, ns.NextDue(taken, taken + 3780))
	same(taken + 3780, ns.NextDue(taken, taken - 60)) -- a clock that is a little off
end)

test("the button says how old the prices are", function()
	local g = game(data())
	AuctionHouseFrame = {}
	g.fire("AUCTION_HOUSE_SHOW")
	same("Prices from 7:15 PM", g.named.KleptoMarketRefreshButton.text)
	same(false, g.named.KleptoMarketRefreshButton.Glow.shown)
	g.named.KleptoMarketRefreshButton.scripts.OnEnter(g.named.KleptoMarketRefreshButton)
	same("2 deals and prices from 7:15 PM.", g.tip[1])
	same("The next update is due at about 8:18 PM.", g.tip[2])
	has(g.tip[3], "Clicking reloads")
end)

test("it turns gold by itself while the auction house is open", function()
	local g = game(data())
	AuctionHouseFrame = {}
	g.fire("AUCTION_HOUSE_SHOW")
	g.now = taken + 3780
	g.named.KleptoMarketRefreshButton.scripts.OnUpdate(g.named.KleptoMarketRefreshButton, 4)
	same("Prices from 7:15 PM", g.named.KleptoMarketRefreshButton.text)
	g.named.KleptoMarketRefreshButton.scripts.OnUpdate(g.named.KleptoMarketRefreshButton, 1)
	same("New prices available: click to refresh", g.named.KleptoMarketRefreshButton.text)
	same(true, g.named.KleptoMarketRefreshButton.Glow.shown)
	same(0, g.reloads) -- never by itself
	g.named.KleptoMarketRefreshButton.scripts.OnClick(g.named.KleptoMarketRefreshButton)
	same(1, g.reloads)
end)

test("old, missing and unreadable data are explained", function()
	local g = game(data(taken - 26 * 3600))
	AuctionHouseFrame = {}
	g.fire("AUCTION_HOUSE_SHOW")
	same("Prices from Jan 1, 5:15 PM", g.named.KleptoMarketRefreshButton.text)
	has(g.ns.ButtonTip(KleptoMarketData, g.ns.loadedAt, g.now)[2], "Is the KleptoMarket app open?")
	local ns = game(nil).ns
	same("No prices yet: click to refresh", (ns.ButtonText(nil, 0, 0)))
	same("KleptoMarket needs an update", (ns.ButtonText({ format = 2, takenAt = taken }, taken, taken)))
end)

test("nothing breaks without the auction house window", function()
	local g = game(data())
	g.fire("AUCTION_HOUSE_SHOW")
	same(nil, g.named.KleptoMarketRefreshButton)
end)

test("a note is left for the app on the way out", function()
	local g = game(data())
	g.fire("PLAYER_LOGOUT")
	same("0.1.0", KleptoMarketDB.version)
	same(g.now, KleptoMarketDB.savedAt)
	same(taken, KleptoMarketDB.pricesFrom)
	g = game({ format = 99 })
	g.fire("PLAYER_LOGOUT")
	same(nil, KleptoMarketDB.pricesFrom)
end)

test("the app's sample data can be read", function()
	local g = game()
	dofile("samples/Data.lua")
	same("ok", g.ns.DataState(KleptoMarketData))
	same("Sample Flask", KleptoMarketData.deals[1].name)
	same("string", type(KleptoMarketData.prices[111]))
	same(8500, KleptoMarketData.favorites[1].atOrBelow)
	local lines = g.ns.TooltipLines(KleptoMarketData, 900001, "", KleptoMarketData.writtenAt, ns_money)
	same("Alliance cheapest", lines[2][1])
	same("9000", lines[2][2])
	same("9100", lines[3][2])
	same("Blackwater cheapest", lines[4][1])
	same("Flip deal at Alliance: pay up to", lines[6][1])
	same("7125", lines[6][2])
	same("Favorite: tell me at or below", lines[7][1])
end)

test("the item and its version come from its link", function()
	local from = game().ns.FromLink
	local function check(link, item, variant) local i, v = from(link); same(item, i); same(variant, v) end
	check("|cff1eff00|Hitem:10099::::::::60:1489::1:1:12749:1:28:5238:::::|h[Councillor's Gloves of the Prophet]|h|r", 10099, "12749")
	check("|cnIQ1:|Hitem:14047::::::::60:::::::::|h[Runecloth]|h|r", 14047, "")
	check("item:14047", 14047, "")
	check("|Hspell:13262|h[Disenchant]|h", nil, nil)
	check(nil, nil, nil)
end)

test("a price is found only for exactly that item and version", function()
	local ns = game().ns
	local d = { prices = { [111] = ";140::7:8:9;1404::1:2:3;1404:55:4:5:6;" } }
	same(1, (ns.Price(d, 111, 1404, "")))
	same(6, select(3, ns.Price(d, 111, 1404, "55")))
	same(nil, ns.Price(d, 111, 404, ""))
	same(nil, ns.Price(d, 111, 1404, "5"))
	same(nil, ns.Price(d, 117, 1404, ""))
	same(nil, ns.Price(d, 111, 1404, "5")) -- remembered
	same(10, (ns.Price({ prices = { [111] = ";1404::10:2:3;" } }, 111, 1404, ""))) -- but not across updates
end)

test("tooltips gain lines, and unknown items gain none", function()
	local g = game()
	dofile("samples/Data.lua")
	local shown = {}
	local tooltip = { AddDoubleLine = function(_, left, right) shown[#shown + 1] = left .. " " .. right end }
	g.addToTooltip(tooltip, { hyperlink = "|Hitem:900001::::::::60:::::::::|h[x]|h" })
	has(shown[1], "KleptoMarket")
	same("Alliance cheapest 9000c", shown[2])
	shown = {}
	g.addToTooltip(tooltip, { hyperlink = "item:5" })
	g.addToTooltip(tooltip, {})
	g.addToTooltip({}, { hyperlink = "item:900001" })
	KleptoMarketData = nil
	g.addToTooltip(tooltip, { hyperlink = "item:900001" })
	same(0, #shown)
end)

test("it never picks anything above the limit", function()
	local choose = game().ns.Choose
	local offers = { { price = 10, units = 5 }, { price = 12, units = 5 }, { price = 13, units = 100 } }
	local function check(units, total, limit, wanted) local u, t = choose(offers, limit, wanted); same(units, u); same(total, t) end
	check(7, 74, 12, 7) -- 5 x 10 + 2 x 12
	check(10, 110, 12, 50) -- 5 x 10 + 5 x 12
	check(0, 0, 9, 50)
	check(20, 240, nil, 20) -- 50 + 60 + 10 x 13
	check(0, 0, 12, 0)
	local units, total, auction = choose({ { price = 10, units = 1, total = 10, auction = 1 }, { price = 11, units = 1, total = 11, auction = 2 } }, 12, 5)
	same("1 10 1", units .. " " .. total .. " " .. auction.auction) -- one at a time
end)

local function cloth()
	local g = game(data())
	g.kinds = { [7] = { isCommodity = true } }
	g.listed = { { unitPrice = 10, quantity = 5 }, { unitPrice = 12, quantity = 8, numOwnerItems = 3 }, { unitPrice = 20, quantity = 50 } }
	g.ns.Look({ item = 7, variant = "", name = "Cloth", units = 8 }, 12, 8)
	return g, g.ns.market
end

test("goods that stack are quoted, then confirmed", function()
	local g, m = cloth()
	same("SendSearchQuery", (g.last()))
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 99) -- someone else's search
	same("looking", m.step)
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	same("ready", m.step)
	same(5, m.offers[2].units) -- your own aren't counted
	same("8 for 86c in total", (select(3, g.ns.BuyState())))
	g.ns.Confirm() -- too early: nothing
	g.ns.Buy()
	local name, item, units = g.last()
	same("StartCommoditiesPurchase 7 8", name .. " " .. item .. " " .. units)
	g.fire("COMMODITY_PRICE_UPDATED", 11, 86)
	same("confirm", m.step)
	same("StartCommoditiesPurchase", (g.last())) -- nothing bought yet
	g.ns.Confirm()
	same("ConfirmCommoditiesPurchase", (g.last()))
	g.fire("COMMODITY_PURCHASE_SUCCEEDED")
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	same("Bought 8 for 86c.", m.message)
	same(0, m.wanted)
	same(false, (select(2, g.ns.BuyState())))
end)

test("the game is asked before anything is redrawn, or it blocks the click", function()
	local g = game(data())
	local m = g.ns.market
	local redrawn = false
	g.ns.MarketChanged = function() redrawn = true end
	-- Like the game: a call after a redraw in the same click is blocked.
	local function strict(name)
		local real = C_AuctionHouse[name]
		C_AuctionHouse[name] = function(...)
			if redrawn or g.refuse then return g.fire("ADDON_ACTION_BLOCKED", "KleptoMarket", "UNKNOWN()") end
			real(...)
		end
	end
	for _, name in ipairs({ "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "PlaceBid" }) do strict(name) end
	local function click(f) redrawn = false; f(); same(true, redrawn) end

	g.kinds, g.listed = { [7] = { isCommodity = true }, [8] = { isCommodity = false } }, { { unitPrice = 50, quantity = 3 } }
	g.ns.Look({ item = 7, variant = "" }, nil, 1)
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	click(g.ns.Buy)
	same("StartCommoditiesPurchase", (g.last()))
	same("quoting", m.step)
	g.fire("COMMODITY_PRICE_UPDATED", 50, 50)
	click(g.ns.Confirm)
	same("ConfirmCommoditiesPurchase", (g.last()))
	same("buying", m.step)

	local key = { itemID = 8, itemLevel = 20, itemSuffix = 1 }
	g.browse, g.listed = { { itemKey = key, minPrice = 9 } }, { [1] = { { auctionID = 5, itemLink = "item:8", buyoutAmount = 900, quantity = 1 } } }
	local function look()
		g.ns.Look({ item = 8, variant = "" }, nil, 1)
		g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
		g.fire("ITEM_SEARCH_RESULTS_UPDATED", key)
	end
	look()
	click(g.ns.Buy)
	g.refuse = true
	click(g.ns.Confirm)
	same("ready", m.step)
	has(m.message, "The game blocked that")
	g.refuse = false
	look()
	click(g.ns.Buy) -- a refused auction can be tried again
	click(g.ns.Confirm)
	same("PlaceBid", (g.last()))
	same("buying", m.step)
end)

test("an empty first answer is not believed while more can come", function()
	local g = game(data())
	local m = g.ns.market
	g.kinds, g.listed, g.partial = { [7] = { isCommodity = true } }, {}, true
	g.ns.Look({ item = 7, variant = "" }, nil, 1) -- a favorite without a price
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	same("looking", m.step)
	g.listed, g.partial = { { unitPrice = 50, quantity = 3 } }, false
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	same("ready", m.step)
	same("Buy", (g.ns.BuyState()))
	same(true, (select(2, g.ns.BuyState())))
	g.ns.Buy()
	g.fire("COMMODITY_PRICE_UPDATED", 50, 50)
	g.ns.Confirm()
	same("ConfirmCommoditiesPurchase", (g.last()))
	has(table.concat(KleptoMarketDB.log, "\n"), "confirm clicked confirm 1 50")

	g.listed, g.partial = {}, true
	g.ns.Look({ item = 7, variant = "" }, nil, 1)
	for _ = 1, 3 do g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7); same("looking", m.step); g.elapse() end
	same("ready", m.step) -- asked three times, so there really are none
	same("None are for sale here right now.", (select(3, g.ns.BuyState())))
end)

test("gear with an empty first answer is waited for too", function()
	local g = game(data())
	local key = { itemID = 8, itemLevel = 20, itemSuffix = 1 }
	g.kinds, g.browse, g.listed, g.partial = { [8] = { isCommodity = false } }, { { itemKey = key, minPrice = 9 } }, {}, true
	g.ns.Look({ item = 8, variant = "" }, nil, 1)
	g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
	g.fire("ITEM_SEARCH_RESULTS_UPDATED", key)
	same("looking", g.ns.market.step)
	g.listed = { [1] = { { auctionID = 5, itemLink = "item:8", buyoutAmount = 900, quantity = 1 } } }
	g.fire("ITEM_SEARCH_RESULTS_UPDATED", key)
	same(1, #g.ns.market.offers)
end)

test("a price that went up is never paid", function()
	local g, m = cloth()
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	g.ns.Buy()
	g.fire("COMMODITY_PRICE_UPDATED", 11, 87)
	same("looking", m.step)
	local cancelled
	for _, s in ipairs(g.sent) do cancelled = cancelled or s[1] == "CancelCommoditiesPurchase"; assert(s[1] ~= "ConfirmCommoditiesPurchase") end
	same(true, cancelled)
	g.listed = { { unitPrice = 13, quantity = 5 } }
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	has(select(3, g.ns.BuyState()), "The cheapest now is 13c, above the 12c limit.")
	same(false, (select(2, g.ns.BuyState())))
end)

test("a quote started elsewhere replaces ours, which can then not be confirmed", function()
	for _, answered in ipairs({ false, true }) do
		local g, m = cloth()
		g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
		g.ns.Buy()
		if answered then g.fire("COMMODITY_PRICE_UPDATED", 11, 86) end
		C_AuctionHouse.StartCommoditiesPurchase(99, 1)
		same("ready", m.step)
		g.fire("COMMODITY_PRICE_UPDATED", 1, 1) -- theirs
		g.ns.Confirm()
		g.ns.Leave()
		same("StartCommoditiesPurchase", (g.last())) -- nothing bought, and theirs not cancelled
	end
end)

test("a total that goes up before the second click is never paid", function()
	local g, m = cloth()
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	g.ns.Buy()
	g.fire("COMMODITY_PRICE_UPDATED", 11, 86)
	g.fire("COMMODITY_PRICE_UPDATED", 11, 87)
	same("looking", m.step)
	g.ns.Confirm()
	for _, s in ipairs(g.sent) do assert(s[1] ~= "ConfirmCommoditiesPurchase") end
end)

test("old prices, too little gold and leaving stop a purchase", function()
	local g, m = cloth()
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	g.gold = 85
	g.ns.Buy()
	has(m.message, "enough gold")
	g.gold = 1000
	g.now = g.now + 61
	g.ns.Buy()
	same("SendSearchQuery", (g.last()))
	g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 7)
	g.ns.Buy()
	g.fire("COMMODITY_PRICE_UPDATED", 11, 86)
	g.fire("AUCTION_HOUSE_CLOSED")
	same("CancelCommoditiesPurchase", (g.last()))
	same("idle", m.step)
	g.ns.Confirm()
	same("CancelCommoditiesPurchase", (g.last()))
end)

test("a search that gets no answer is tried three times", function()
	local g, m = cloth()
	for _ = 1, 3 do same("looking", m.step); g.elapse() end
	same("idle", m.step)
	has(m.message, "didn't answer")
	same(3, #g.sent)
end)

test("gear is matched to its exact version and bought one at a time", function()
	local g = game(data())
	local m = g.ns.market
	local function link(bonus) return "|Hitem:8::::::::20:1489::1:1:" .. bonus .. ":1:28:5238:::::|h[Helm]|h" end
	g.kinds = { [8] = { isCommodity = false } }
	local function row(item, suffix, price) return { itemKey = { itemID = item, itemLevel = 20, itemSuffix = suffix }, minPrice = price } end
	g.browse = { row(8, 1, 900), row(9, 3, 100), row(8, 2, 5000) }
	g.listed = { [1] = { { auctionID = 5, itemLink = link(77), buyoutAmount = 900, quantity = 1 } },
		[2] = { { auctionID = 6, itemLink = link(55), buyoutAmount = 1100, quantity = 1 }, { auctionID = 7, itemLink = link(55), buyoutAmount = 1000, quantity = 1 },
			{ auctionID = 8, itemLink = link(55), quantity = 1, bidAmount = 1 }, { auctionID = 9, itemLink = link(55), buyoutAmount = 10, quantity = 1, containsOwnerItem = true } } }
	g.ns.Look({ item = 8, variant = "55", name = "Helm", lowest = 1000, units = 2 }, 1050, 2)
	same("SendBrowseQuery", (g.last()))
	g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
	local _, key = g.last()
	same(1, key.itemSuffix)
	g.fire("ITEM_SEARCH_RESULTS_UPDATED", key)
	_, key = g.last()
	same(2, key.itemSuffix)
	g.fire("ITEM_SEARCH_RESULTS_UPDATED", key)
	same(2, #m.offers)
	g.ns.Buy()
	same("SendSearchQuery", (g.last()))
	same("Buy 1 for 1000c in total?", (select(3, g.ns.BuyState())))
	g.ns.Confirm()
	local name, auction, price = g.last()
	same("PlaceBid 7 1000", name .. " " .. auction .. " " .. price)
	g.fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 7)
	same(1, m.wanted)
	same("SendBrowseQuery", (g.last()))
end)

test("the exact version is searched for first, then the item's own name", function()
	local g = game(data())
	local m = g.ns.market
	g.kinds, g.browse, g.listed = { [8] = { isCommodity = false } }, {}, {}
	g.info = { ["item:8::::::::::::1:55"] = "Known Helm of the Bear" }
	g.ns.Look({ item = 8, variant = "55", name = "Old Helm of the Bear", units = 1 }, 1000, 1)
	for _, name in ipairs({ "Known Helm of the Bear", "Old Helm of the Bear", "Known by the game" }) do
		local kind, query = g.last()
		same("SendBrowseQuery " .. name, kind .. " " .. query.searchString)
		g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
	end
	same("ready", m.step)
	same(0, #m.offers)
	same(3, #g.sent)
end)

test("a version is named in full even when the app only sent the plain name", function()
	local g = game()
	local entry = { item = 8, variant = "55", name = "Helm", quality = "Uncommon" }
	local link, title = "item:8::::::::::::1:55", "Retrieving item information"
	C_TooltipInfo = { GetHyperlink = function(l) same(link, l); return { lines = { { leftText = title } } } end }
	same("|cff1eff00Helm|r", g.ns.ColoredName(entry)) -- not looked up yet
	g.info = { [link] = "Helm" }
	same("|cff1eff00Helm|r", g.ns.ColoredName(entry))
	title = "Helm of the Bear"
	same("|cff1eff00Helm of the Bear|r", g.ns.ColoredName(entry))
	same("Helm of the Bear, Helm, Known by the game", table.concat(g.ns.SearchNames(entry), ", "))
	C_TooltipInfo = nil
end)

test("a missing name comes from the game", function()
	local g = game()
	local entry = { item = 8, variant = "" }
	same("|cffffffffItem 8|r", g.ns.ColoredName(entry))
	g.info = { ["item:8"] = "Waders" }
	same("|cff0070ddWaders|r", g.ns.ColoredName(entry))
	g.fire("GET_ITEM_INFO_RECEIVED", 8) -- nothing is open
end)

local BEAR, OWL = "item:8::::::::::::1:55", "item:8::::::::::::1:56"
local function traded(kind)
	local found = {}
	for _, trade in ipairs(KleptoMarketDB.ledger.trades) do if trade.type == kind then found[#found + 1] = trade end end
	return found
end
local function sold(name, units, total, deposit, cut)
	return { subject = "Auction successful: " .. name, money = total + deposit - cut, invoice = { "seller", name, "Someone", total, total, deposit, cut, 0, 0, 0, units } }
end

test("purchases are recorded once the game says they happened", function()
	local g = game(data())
	g.ns.houseHere = 111
	C_AuctionHouse.StartCommoditiesPurchase(7, 3)
	g.fire("COMMODITY_PRICE_UPDATED", 50, 150)
	same(0, #traded("buy"))
	C_AuctionHouse.ConfirmCommoditiesPurchase(7, 3)
	same(0, #traded("buy"))
	g.fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 0) -- the game says this for stackable goods too
	g.fire("COMMODITY_PURCHASE_SUCCEEDED")
	local buy = traded("buy")[1]
	same("7::3:150:111:Ann Example", table.concat({ buy.item, buy.variant, buy.units, buy.total, buy.house, buy.who }, ":"))
	g.fire("COMMODITY_PURCHASE_SUCCEEDED")
	same(1, #traded("buy"))

	g.auctions = { [5] = { itemLink = BEAR, buyoutAmount = 900 } }
	C_AuctionHouse.PlaceBid(5, 100) -- only a bid
	g.fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 5)
	same(1, #traded("buy"))
	C_AuctionHouse.PlaceBid(5, 900)
	g.fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 5)
	buy = traded("buy")[2]
	same("8:55:1:900:2", table.concat({ buy.item, buy.variant, buy.units, buy.total, buy.n }, ":"))

	C_AuctionHouse.StartCommoditiesPurchase(7, 1)
	g.fire("COMMODITY_PRICE_UPDATED", 50, 50)
	C_AuctionHouse.ConfirmCommoditiesPurchase(7, 1)
	g.fire("COMMODITY_PURCHASE_FAILED")
	g.fire("COMMODITY_PURCHASE_SUCCEEDED")
	same(2, #traded("buy"))
end)

test("a character without a last name is recorded by the first", function()
	local g = game(data())
	UnitNameUnmodified = function() return "Ann" end
	C_AuctionHouse.PostCommodity("item:7", 1, 1, 10)
	g.fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
	same("Ann", traded("post")[1].who)
end)

test("a sale is matched to its auction by name and price", function()
	local g = game(data())
	g.info = { [BEAR] = "Helm of the Bear", [OWL] = "Helm of the Owl" }
	C_Item.GetItemNameByID = function() return "Helm" end
	C_AuctionHouse.PostItem(BEAR, 3, 1, nil, 1000)
	g.fire("AUCTION_HOUSE_AUCTION_CREATED", 21)
	C_AuctionHouse.PostItem(OWL, 1, 1, nil, 2000)
	g.fire("AUCTION_HOUSE_AUCTION_CREATED", 22)
	g.fire("AUCTION_HOUSE_AUCTION_CREATED", 99) -- not ours to know about
	local post = traded("post")[1]
	same("8:55:1:1000:30:24:21", table.concat({ post.item, post.variant, post.units, post.total, post.deposit, post.hours, post.auction }, ":"))
	same(2, traded("post")[2].hours)

	g.mail = { sold("Helm", 1, 2000, 30, 100), sold("Helm of the Bear", 1, 1000, 30, 50), sold("Unknown", 1, 70, 0, 3) }
	TakeInboxMoney(1)
	TakeInboxMoney(1) -- asked for twice
	AutoLootMailItem(2)
	TakeInboxMoney(3)
	local sales = traded("sale")
	same(3, #sales)
	same("8:56:2000:100:30:22", table.concat({ sales[1].item, sales[1].variant, sales[1].total, sales[1].cut, sales[1].deposit, sales[1].auction }, ":"))
	same(nil, sales[1].unsure) -- only the owl was 2000
	same("55", sales[2].variant)
	same(nil, sales[3].item) -- posted before the addon was there, so only its name is known
	same("Unknown", sales[3].name)
	same(0, #KleptoMarketDB.ledger.open)
	for _, line in ipairs(KleptoMarketDB.log) do same(nil, line:find("Someone")) end
end)

test("a sale that could be either version says so", function()
	local g = game(data())
	g.info = { [BEAR] = "Helm of the Bear", [OWL] = "Helm of the Owl" }
	C_Item.GetItemNameByID = function() return "Helm" end
	for i, link in ipairs({ BEAR, OWL }) do
		C_AuctionHouse.PostItem(link, 3, 1, nil, 1000)
		g.fire("AUCTION_HOUSE_AUCTION_CREATED", i)
	end
	g.mail = { sold("Helm", 1, 1000, 30, 50) }
	TakeInboxMoney(1)
	same(true, traded("sale")[1].unsure)
end)

test("part sales, expired and cancelled auctions add up", function()
	local g = game(data())
	g.info = { ["item:7"] = "Cloth" }
	C_AuctionHouse.PostCommodity("item:7", 2, 20, 10)
	g.fire("AUCTION_HOUSE_AUCTION_CREATED", 31)
	same(40, traded("post")[1].deposit)
	g.mail = { sold("Cloth", 5, 50, 10, 3), { subject = "Auction expired: Cloth (15)", items = { { "item:7", 10 }, { "item:7", 5 } } } }
	TakeInboxMoney(1)
	same(15, KleptoMarketDB.ledger.open[1].units)
	TakeInboxItem(2, 1)
	TakeInboxItem(2, 1)
	AutoLootMailItem(2)
	same(2, #traded("expired"))
	same(10, traded("expired")[1].units)
	same(5, traded("expired")[2].units)
	same(0, #KleptoMarketDB.ledger.open)

	C_AuctionHouse.PostCommodity("item:7", 2, 4, 10)
	g.fire("AUCTION_HOUSE_AUCTION_CREATED", 32)
	C_AuctionHouse.CancelAuction(32)
	g.fire("AUCTION_CANCELED", 32)
	same(4, traded("cancelled")[1].units)
	g.mail = { { subject = "Auction cancelled: Cloth (4)", items = { { "item:7", 4 } } } }
	TakeInboxItem(1, 1)
	same(2, #traded("expired"))
end)

test("only what came from the auction house counts at a vendor", function()
	local g = game(data())
	g.info, g.vendor = { ["item:7"] = "Cloth", ["item:9"] = "Loot" }, 12
	C_AuctionHouse.StartCommoditiesPurchase(7, 3)
	g.fire("COMMODITY_PRICE_UPDATED", 5, 15)
	C_AuctionHouse.ConfirmCommoditiesPurchase(7, 3)
	g.fire("COMMODITY_PURCHASE_SUCCEEDED")
	g.bags = { ["0:1"] = { hyperlink = "item:7", stackCount = 5 }, ["0:2"] = { hyperlink = "item:9", stackCount = 5 } }
	C_Container.UseContainerItem(0, 1) -- no vendor is open
	same(0, #traded("vendor"))
	MerchantFrame:Show()
	C_Container.UseContainerItem(0, 2)
	C_Container.UseContainerItem(0, 1)
	C_Container.UseContainerItem(0, 1)
	same(1, #traded("vendor"))
	same("3:36", traded("vendor")[1].units .. ":" .. traded("vendor")[1].total) -- the other 2 were not bought
	g.buyback = "item:7"
	BuybackItem(1)
	BuybackItem(1)
	same(1, #traded("buyback"))
end)

test("trades wait for the app, and go once it has them", function()
	local kept = { ledger = { id = "a", next = 4, trades = { { n = 1 }, { n = 2 }, { n = 3 } }, bought = {},
		open = { { auction = 1, at = 0 }, { auction = 2, at = taken } } } }
	local d = data()
	d.received = { a = 2, b = 9 }
	game(d, kept)
	same(1, #KleptoMarketDB.ledger.trades)
	same(3, KleptoMarketDB.ledger.trades[1].n)
	same(4, KleptoMarketDB.ledger.next)
	same(1, #KleptoMarketDB.ledger.open)
	same(2, KleptoMarketDB.ledger.open[1].auction)
end)

test("this auction house's deals come first", function()
	local ns = game().ns
	local d = { houses = { { id = 111, name = "Alliance" }, { id = 117, name = "Blackwater" } }, deals = { { house = 117 }, { house = 111 }, { house = 117 } } }
	same(111, ns.HouseHere(d, "Alliance"))
	same(117, ns.HouseHere(d, nil))
	same(117, ns.HouseHere(d, "Neutral"))
	same(nil, ns.HouseHere(d, "Horde"))
	same(111, ns.Rows(d, "deals", 111)[1].house)
	same(117, ns.Rows(d, "deals", nil)[1].house)
	same(3, #ns.Rows(d, "deals", 111))
	same(0, #ns.Rows(d, "favorites", 111))
end)

test("the window opens, lists, and closes with the auction house", function()
	local g = game()
	dofile("samples/Data.lua")
	AuctionHouseFrame, g.faction = {}, "Alliance"
	g.kinds = {}
	g.fire("AUCTION_HOUSE_SHOW")
	same(nil, g.named.KleptoMarketPanel) -- never by itself
	g.named.KleptoMarketOpenButton.scripts.OnClick()
	local panel = g.named.KleptoMarketPanel
	same("You are at: Alliance", panel.House.text)
	same(#KleptoMarketData.deals > 0, true)
	panel.Favorites.scripts.OnClick()
	same("Your price", panel.HeadFirst.text)
	g.ns.Look(KleptoMarketData.favorites[1], 8500, 1)
	has(panel.Detail.About.text, "at or below 8500c")
	has(panel.Detail.Name.text, "Sample Flask")
	panel.Deals.scripts.OnClick()
	g.ns.Look(KleptoMarketData.deals[1], 7125, 10)
	has(panel.Detail.About.text, "at the same auction house")
	has(panel.Detail.About.text, "Buy up to 10 for no more than 7125c each.")
	g.named.KleptoMarketOpenButton.scripts.OnClick()
	same(false, panel.shown)
	same(nil, g.ns.market.entry)
end)

test("the window sits beside the auction house and shares the place with KleptoDisenchant", function()
	local g = game()
	dofile("samples/Data.lua")
	AuctionHouseFrame, g.kinds = {}, {}
	DisenchantValueAuctionPanel = g.widget()
	DisenchantValueAuctionPanel:Show()
	g.fire("AUCTION_HOUSE_SHOW")
	same(true, DisenchantValueAuctionPanel.shown)
	g.named.KleptoMarketOpenButton.scripts.OnClick()
	local panel = g.named.KleptoMarketPanel
	same("TOPLEFT TOPRIGHT", panel.points[1][1] .. " " .. panel.points[1][3])
	same(AuctionHouseFrame, panel.points[1][2])
	same(false, DisenchantValueAuctionPanel.shown)
	same(true, panel.shown)
	DisenchantValueAuctionPanel.hooks.OnShow()
	same(false, panel.shown)
end)

-- Price answers in chat
local function link(item, name, variant)
	return "|cnIQ1:|Hitem:" .. item .. "::::::::60::::" .. (variant and "1:" .. variant or "") .. "::::|h[" .. name .. "]|h|r"
end
local FLASK, HELM = link(900001, "Sample Flask"), link(900002, "Sample Helm of the Bear", 12722)

test("a price question needs the command first and one item link", function()
	local ns = game().ns
	for _, text in ipairs({ "!price " .. FLASK, "!pc " .. FLASK, "!PC" .. FLASK, "  !Price  " .. FLASK .. " please" }) do
		local found, item, variant = ns.PriceQuestion(text)
		same(FLASK, found)
		same(900001, item)
		same("", variant)
	end
	same("12722", select(3, ns.PriceQuestion("!pc " .. HELM)))
	same(FLASK:gsub("cnIQ1:", "cffffffff"), (ns.PriceQuestion("!pc " .. FLASK:gsub("cnIQ1:", "cffffffff"))))
	for _, text in ipairs({ "!price", "!price Sample Flask", FLASK, "price " .. FLASK, "?" .. FLASK, "hey !pc " .. FLASK, "!pcs " .. FLASK, "!pc " .. FLASK .. FLASK, "" }) do
		same(nil, (ns.PriceQuestion(text)))
	end
end)

test("money is written out for chat", function()
	local ns = game().ns
	same("4s 90c", ns.PlainMoney(490))
	same("2g 3s 85c", ns.PlainMoney(20385))
	same("260g", ns.PlainMoney(2600000))
	same("5g 1c", ns.PlainMoney(50001))
	same("0c", ns.PlainMoney(0))
end)

local function chatData(at)
	return { format = 1, takenAt = at or taken, houses = { { id = 111, name = "Alliance" }, { id = 117, name = "Blackwater" } }, deals = {}, favorites = {},
		prices = { [111] = ";900001::490:501:2300;900002:12722:60000:62000:3;900004:777:99999999:98989898:1234567;",
			[117] = ";900002:12722:20000:62000:1;900004:777:99999999:98989898:1234567;" } }
end

test("the answer has the prices of both houses, their time and where they come from", function()
	local ns, d = game().ns, chatData()
	same(FLASK .. " Alliance: cheapest 4s 90c, market 5s 1c, 2,300 listed. Blackwater: none listed. (Prices from 18 min ago via Klepto Market)",
		ns.PriceAnswer(d, FLASK, 900001, "", taken + 18 * 60 + 59))
	has(ns.PriceAnswer(d, HELM, 900002, "12722", taken), "Blackwater: cheapest 2g, market 6g 20s, 1 listed.")
	same(HELM .. " isn't listed at Alliance or Blackwater. (Prices from just now via Klepto Market)", ns.PriceAnswer(d, HELM, 900002, "", taken))
	has(ns.PriceAnswer(d, FLASK, 900001, "", taken + 10 * 3600), "(Prices from 10 hours ago via Klepto Market)")
	same(nil, ns.PriceAnswer(d, FLASK, 900001, "", taken + 24 * 3600 + 1))
	same(nil, ns.PriceAnswer(nil, FLASK, 900001, "", taken))
end)

test("the age of the prices is in minutes, then hours", function()
	local ns = game().ns
	for seconds, words in pairs({ [-30] = "just now", [59] = "just now", [60] = "1 min ago",
		[3599] = "59 min ago", [3600] = "1 hour ago", [7199] = "1 hour ago", [7200] = "2 hours ago", [86400] = "24 hours ago" }) do
		same(words, ns.Age(seconds))
	end
end)

test("the longest answer still fits in one message and keeps its ending", function()
	local ns = game().ns
	for size = 5, 70 do
		local name = ("x"):rep(size)
		local text = ns.PriceAnswer(chatData(), link(900004, name, "777"), 900004, "777", taken + 20 * 3600)
		assert(#text <= 255, #text)
		has(text, "[" .. name .. "]")
		same("via Klepto Market)", text:sub(-18))
	end
end)

-- Several members, each with the addon, in one chat. Every PC gets what is said and the hidden messages 0.1 seconds later.
local function members(list)
	local ns = game().ns
	local w = { t = 0, due = {}, said = {}, people = {} }
	local function after(wait, f) w.due[#w.due + 1] = { at = w.t + wait, n = #w.due, f = f } end
	for _, m in ipairs(list) do
		m.takenAt, m.switches = m.takenAt or taken, m.switches or { GUILD = true, PARTY = true, WHISPER = true }
		m.answers = ns.NewAnswers({
			now = function() return w.t end, after = function(wait, f) after(wait, function() if not m.offline then f() end end) end,
			random = function() return m.random or math.random() end, me = function() return m.name end,
			takenAt = function() return m.takenAt end, age = function() return taken + 60 - m.takenAt end,
			on = function(chat) return m.switches[chat] end,
			answer = function(q) return ns.PriceAnswer(chatData(m.takenAt), q.link, q.item, q.variant, taken + 60) end,
			tell = function(_, text)
				if m.trial then return false end
				if m.leaves then m.offline = true end
				for _, other in ipairs(list) do after(m.lag or 0.1, function() if not other.offline then other.answers.Told(text) end end) end
				return true
			end,
			say = function(chat, text, to)
				w.said[#w.said + 1] = { who = m.name, chat = chat, text = text, to = to, at = w.t }
				if chat ~= "WHISPER" then w.say(chat, text, m.name) end
			end,
		})
	end
	function w.say(chat, text, who)
		for _, other in ipairs(list) do after(0.1, function() if not other.offline then other.answers.Heard(chat, text, "Player-" .. who, who) end end) end
	end
	function w.run(seconds)
		local stop = w.t + seconds
		while true do
			table.sort(w.due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.n < b.n end)
			if not w.due[1] or w.due[1].at > stop then break end
			local next = table.remove(w.due, 1)
			w.t = next.at
			next.f()
		end
		w.t = stop
	end
	return w
end

test("only one member answers, in the guild and in a party", function()
	for round = 1, 200 do
		local w = members({ { name = "Ann" }, { name = "Bob" }, { name = "Cat" }, { name = "Dan" }, { name = "Eve" } })
		local chat = round % 2 == 0 and "GUILD" or "PARTY"
		w.say(chat, "!pc " .. FLASK, "Zed")
		w.run(20)
		same(1, #w.said)
		same(chat, w.said[1].chat)
		assert(w.said[1].at < 1.4, w.said[1].at)
	end
end)

test("the newest prices win, also when two claim at once", function()
	for _ = 1, 100 do
		local w = members({ { name = "Ann", takenAt = taken - 3600 }, { name = "Bob" }, { name = "Cat", takenAt = taken - 7200 } })
		w.say("GUILD", "!price " .. FLASK, "Zed")
		w.run(20)
		same(1, #w.said)
		same("Bob", w.said[1].who)
	end
	-- Ann's turn comes at the same moment as Bob's.
	local w = members({ { name = "Ann", takenAt = taken - 3600, random = 0 }, { name = "Bob", random = 1 } })
	w.say("GUILD", "!price " .. FLASK, "Zed")
	w.run(20)
	same(1, #w.said)
	same("Bob", w.said[1].who)
end)

test("two claims with the same prices go to the first name", function()
	local w = members({ { name = "Cat", random = 0.5 }, { name = "Bob", random = 0.5 }, { name = "Dan", random = 0.5 } })
	w.say("PARTY", "!pc " .. FLASK, "Zed")
	w.run(20)
	same(1, #w.said)
	same("Bob", w.said[1].who)
end)

test("a slow connection doesn't cause a second answer", function()
	for _ = 1, 100 do
		local w = members({ { name = "Ann", lag = 0.5 }, { name = "Bob", lag = 0.5 }, { name = "Cat" } })
		w.say("GUILD", "!pc " .. FLASK, "Zed")
		w.run(20)
		same(1, #w.said)
	end
end)

test("the next one steps in when the winner goes offline", function()
	for _ = 1, 100 do
		local w = members({ { name = "Ann", random = 0, leaves = true }, { name = "Bob", random = 0.9 }, { name = "Cat", random = 0.1 } })
		w.say("GUILD", "!pc " .. FLASK, "Zed")
		w.run(30)
		same(1, #w.said)
		same("Cat", w.said[1].who)
		assert(w.said[1].at > 3 and w.said[1].at < 6, w.said[1].at)
	end
end)

test("one that can't send hidden messages leaves it to the others", function()
	local w = members({ { name = "Ann", trial = true, random = 0 }, { name = "Bob", random = 1 } })
	w.say("GUILD", "!pc " .. FLASK, "Zed")
	w.run(20)
	same("Bob", w.said[1].who)
	w = members({ { name = "Ann", trial = true } })
	w.say("GUILD", "!pc " .. FLASK, "Zed")
	w.say("WHISPER", "!pc " .. HELM, "Yan")
	w.run(20)
	same(1, #w.said)
	same("WHISPER", w.said[1].chat)
end)

test("the same item is answered once every 30 seconds in a chat, and a person once every 5", function()
	local w = members({ { name = "Ann" }, { name = "Bob" } })
	w.say("GUILD", "!pc " .. FLASK, "Zed")
	w.say("GUILD", "!pc " .. FLASK, "Yan")
	w.run(3)
	same(1, #w.said)
	w.say("GUILD", "!pc " .. FLASK, "Xia")
	w.say("PARTY", "!pc " .. FLASK, "Wes") -- another chat hasn't seen it
	w.run(6)
	same(2, #w.said)
	w.say("GUILD", "!pc " .. HELM, "Zed")
	w.say("GUILD", "!pc " .. link(900004, "Long Thing", "777"), "Zed")
	w.run(3)
	same(3, #w.said)
	w.run(30)
	w.say("GUILD", "!pc " .. FLASK, "Xia")
	w.run(3)
	same(4, #w.said)
end)

test("whispers are answered at once, to whoever asked", function()
	local w = members({ { name = "Ann" } })
	w.say("WHISPER", "!price " .. FLASK, "Zed")
	w.run(0.2)
	same("Zed", w.said[1].to)
	w.say("WHISPER", "!price " .. HELM, "Zed")
	w.run(1)
	same(1, #w.said)
end)

test("all three chats are answered from the start, and a choice is kept", function()
	game(chatData())
	same(true, KleptoMarketDB.chat.GUILD and KleptoMarketDB.chat.PARTY and KleptoMarketDB.chat.WHISPER)
	game(chatData(), { chat = { PARTY = false } })
	same(false, KleptoMarketDB.chat.PARTY)
	same(true, KleptoMarketDB.chat.GUILD)
end)

test("nothing is answered while its switch is off", function()
	local g = game(chatData(), { chat = { GUILD = false, PARTY = false, WHISPER = false } })
	same("Klepto Market", g.options)
	same("Answer in guild chat, Answer in party chat, Answer whispers", table.concat(g.switches, ", "))
	local function ask(event, flag) g.fire(event, "!pc " .. FLASK, "Zed Example", "", "", "", flag or "", 0, 0, "", 0, 1, "Player-1") end
	ask("CHAT_MSG_GUILD"); ask("CHAT_MSG_PARTY"); ask("CHAT_MSG_WHISPER")
	g.elapse(); g.elapse()
	same(0, #g.said + #g.told)
	KleptoMarketDB.chat.WHISPER = true
	ask("CHAT_MSG_WHISPER", "GM")
	same(0, #g.said)
	g.locked = true; ask("CHAT_MSG_WHISPER"); g.locked = false
	same(0, #g.said)
	ask("CHAT_MSG_WHISPER")
	has(g.said[1][1], "via Klepto Market)")
	same("WHISPER", g.said[1][2])
	same("Zed Example", g.said[1][4])
end)

test("a dungeon or a fight doesn't keep it quiet", function()
	local g = game(chatData(), { chat = { WHISPER = true } })
	local was = { _G.IsInInstance, _G.InCombatLockdown }
	rawset(_G, "IsInInstance", function() return true, "party" end)
	rawset(_G, "InCombatLockdown", function() return true end)
	g.fire("CHAT_MSG_WHISPER", "!price " .. FLASK, "Zed Example", "", "", "", "", 0, 0, "", 0, 1, "Player-1")
	rawset(_G, "IsInInstance", was[1])
	rawset(_G, "InCombatLockdown", was[2])
	same(1, #g.said)
	same("Zed Example", g.said[1][4])
end)

test("a guild question goes through the game's hidden messages", function()
	local g = game(chatData(), { chat = { GUILD = true } })
	local function ask(who) g.fire("CHAT_MSG_GUILD", "!pc " .. FLASK, who, "", "", "", "", 0, 0, "", 0, 1, "Player-" .. who) end
	ask("Zed")
	g.elapse()
	same("KleptoMarket GUILD", g.told[1][1] .. " " .. g.told[1][3])
	g.fire("CHAT_MSG_ADDON", "KleptoMarket", g.told[1][2], "GUILD", "Ann Example") -- its own, coming back
	g.fire("CHAT_MSG_ADDON", "Other", "1;2;3;4", "GUILD", "Bob")
	g.fire("CHAT_MSG_ADDON", "KleptoMarket", "nonsense", "GUILD", "Bob")
	g.elapse()
	same(1, #g.said)
	same("GUILD", g.said[1][2])
	same(nil, g.said[1][4])
	g.now, g.refused = g.now + 60, 11
	ask("Yan")
	g.elapse(); g.elapse()
	same(1, #g.said)
end)

test("a Battle.net friend's whisper is answered as one", function()
	local g = game(chatData())
	local function ask(text, friend) g.fire("CHAT_MSG_BN_WHISPER", text, "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", friend, false) end
	ask("!pc " .. FLASK, 1) -- your own account
	ask("hello", 7)
	KleptoMarketDB.chat.WHISPER = false; ask("!pc " .. FLASK, 7); KleptoMarketDB.chat.WHISPER = true
	g.locked = true; ask("!pc " .. FLASK, 7); g.locked = false
	same(0, #g.whispered)
	ask("!pc " .. FLASK, 7)
	ask("!pc " .. HELM, 7) -- too soon
	ask("!price " .. FLASK:match("|Hitem.-|h.-|h"), 8) -- a link without its color
	same(2, #g.whispered)
	same(7, g.whispered[1][1])
	has(g.whispered[1][2], "via Klepto Market)")
	same(8, g.whispered[2][1])
	same(0, #g.said + #g.told)
end)

test("chat the game hides is left alone", function()
	local g = game(chatData(), { chat = { GUILD = true, WHISPER = true } })
	local secret = setmetatable({}, { __index = function() error("read a hidden value") end })
	issecretvalue = function(value) return value == secret end
	g.fire("CHAT_MSG_WHISPER", secret, secret, "", "", "", "", 0, 0, "", 0, 1, secret)
	g.fire("CHAT_MSG_BN_WHISPER", secret, secret, "", "", "", "", 0, 0, "", 0, 1, secret, secret)
	g.fire("CHAT_MSG_ADDON", "KleptoMarket", secret, "GUILD", secret)
	same(0, #g.said + #g.whispered + #g.told)
end)

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
