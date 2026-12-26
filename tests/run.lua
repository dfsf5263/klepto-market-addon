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
local function game(data)
	local g = { events = {}, scripts = {}, reloads = 0, tip = {}, text = nil }
	local function widget(scripts)
		local w = { scripts = scripts or {} }
		return setmetatable(w, { __index = function(_, method)
			if method == "SetScript" then return function(self, what, f) self.scripts[what] = f end end
			if method == "GetScript" then return function(self, what) return self.scripts[what] end end
			if method == "SetText" then return function(self, text) self.text = text end end
			if method == "GetStringWidth" then return function() return 100 end end
			if method == "SetShown" then return function(self, shown) self.shown = shown end end
			if method == "GetFontString" then return function(self) self.font = self.font or widget(); return self.font end end
			if method:find("^Create") then return function() return widget() end end
			if method:find("^%u") then return function() end end
		end })
	end
	g.now = os.time({ year = 2030, month = 1, day = 2, hour = 19, min = 20 })
	time = function(t) return t and os.time(t) or g.now end
	KleptoMarketData, KleptoMarketDB, AuctionHouseFrame = data, nil, nil
	CreateFrame = function(kind, name) local w = widget(); if name then g.button = w else g.frame = w end; return w end
	C_Timer = { After = function(_, f) f() end }
	C_AddOns = { GetAddOnMetadata = function() return "0.1.0" end }
	ReloadUI = function() g.reloads = g.reloads + 1 end
	GameTooltip = widget()
	rawset(GameTooltip, "SetText", function() g.tip = {} end)
	rawset(GameTooltip, "AddLine", function(_, line) table.insert(g.tip, line) end)
	rawset(GameTooltip, "IsOwned", function() return false end)
	g.ns = {}
	for line in io.lines("KleptoMarket.toc") do
		local file = line:match("^(%w+%.lua)%s*$")
		if file then assert(loadfile(file))("KleptoMarket", g.ns) end
	end
	function g.fire(event, ...) g.frame.scripts.OnEvent(g.frame, event, ...) end
	g.fire("ADDON_LOADED", "KleptoMarket")
	return g
end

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
	same("Prices from 7:15 PM", g.button.text)
	same(false, g.button.Glow.shown)
	g.button.scripts.OnEnter(g.button)
	same("2 deals and prices from 7:15 PM.", g.tip[1])
	same("The next update is due at about 8:18 PM.", g.tip[2])
	has(g.tip[3], "Clicking reloads")
end)

test("it turns gold by itself while the auction house is open", function()
	local g = game(data())
	AuctionHouseFrame = {}
	g.fire("AUCTION_HOUSE_SHOW")
	g.now = taken + 3780
	g.button.scripts.OnUpdate(g.button, 4)
	same("Prices from 7:15 PM", g.button.text)
	g.button.scripts.OnUpdate(g.button, 1)
	same("New prices available: click to refresh", g.button.text)
	same(true, g.button.Glow.shown)
	same(0, g.reloads) -- never by itself
	g.button.scripts.OnClick(g.button)
	same(1, g.reloads)
end)

test("old, missing and unreadable data are explained", function()
	local g = game(data(taken - 26 * 3600))
	AuctionHouseFrame = {}
	g.fire("AUCTION_HOUSE_SHOW")
	same("Prices from Jan 1, 5:15 PM", g.button.text)
	has(g.ns.ButtonTip(KleptoMarketData, g.ns.loadedAt, g.now)[2], "Is the KleptoMarket app open?")
	local ns = game(nil).ns
	same("No prices yet: click to refresh", (ns.ButtonText(nil, 0, 0)))
	same("KleptoMarket needs an update", (ns.ButtonText({ format = 2, takenAt = taken }, taken, taken)))
end)

test("nothing breaks without the auction house window", function()
	local g = game(data())
	g.fire("AUCTION_HOUSE_SHOW")
	same(nil, g.button)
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
end)

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
