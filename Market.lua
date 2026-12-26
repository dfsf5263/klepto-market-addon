-- Checks what one item costs right now and buys it, one confirmed purchase at a time. The panel shows ns.market's fields.
--
-- Goods that stack are sold by the unit ("commodities"): the game quotes a total, and the second click accepts it.
-- Everything else is bought one auction at a time. The game only allows buying inside a click.
local addonName, ns = ...

local ANSWER_WITHIN, TRIES = 3, 3 -- the auction house sometimes drops a request
local FRESH_FOR = 60 -- seconds a live price is trusted for

-- step: "idle", "looking", "ready", "confirm", "quoting", "buying"
local market = { step = "idle", offers = {}, message = "" }
ns.market = market

local waiting -- the request to send when the auction house is ready: { send, event, tries, sent }
local token = 0
local bought = {} -- auctions already bought, which the game can still list for a moment

-- The last steps of looking and buying, saved with the addon's data so a purchase that goes wrong can be explained.
local LOG_LINES = 80
function ns.Log(...)
	if not KleptoMarketDB then return end
	local lines, parts = KleptoMarketDB.log or {}, { date("%H:%M:%S") }
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
	lines[#lines + 1] = table.concat(parts, " ")
	while #lines > LOG_LINES do table.remove(lines, 1) end
	KleptoMarketDB.log = lines
end

local function changed() if ns.MarketChanged then ns.MarketChanged() end end

-- Which offers to buy: cheapest first, never above the limit, and no more than wanted.
function ns.Choose(offers, limit, wanted)
	local units, total, auctions = 0, 0, {}
	for _, offer in ipairs(offers) do
		if units >= wanted or (limit and offer.price > limit) then break end
		local take = offer.auction and offer.units or math.min(offer.units, wanted - units)
		if offer.auction and #auctions > 0 then break end -- one auction for each confirmed purchase
		units, total = units + take, total + (offer.auction and offer.total or take * offer.price)
		if offer.auction then auctions[1] = offer end
	end
	return units, total, auctions[1]
end

local function finish(step, message)
	waiting = nil
	token = token + 1
	market.step, market.message = step, message or ""
	ns.Log(step, #market.offers, "offers", market.message)
	changed()
end

local function try()
	local request = waiting
	if not request or request.sent then return end
	if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then return end
	if request.send() == false then
		-- Waiting for the item's details, which can already have arrived without a message.
		C_Timer.After(1, function() if waiting == request and not request.sent then try() end end)
		return
	end
	request.sent = true
	token = token + 1
	local mine = token
	C_Timer.After(ANSWER_WITHIN, function()
		if mine ~= token or waiting ~= request then return end
		request.sent, request.tries = false, request.tries + 1
		if request.tries < TRIES then try() elseif request.empty then request.empty() else finish("idle", "The auction house didn't answer. Click the item to try again.") end
	end)
end

local function ask(event, send)
	waiting = { event = event, send = send, tries = 0 }
	try()
end

-- The first answer can be empty while the real one is still on its way, so nothing for sale is only believed when the game says
-- that was everything, or after asking again.
local function tooSoon(rows, full, read)
	if rows > 0 or full or waiting.tries >= TRIES then return false end
	waiting.empty = read
	return true
end

local function showOffers(offers)
	table.sort(offers, function(a, b) return a.price < b.price end)
	market.offers, market.checkedAt = offers, time()
	finish("ready", market.note or "")
	market.note = nil
end

local SORT = { { sortOrder = 4, reverseSort = false } } -- buyout, cheapest first

local function searchCommodity()
	local item = market.entry.item
	ask("COMMODITY_SEARCH_RESULTS_UPDATED", function() C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(item), { { sortOrder = 0, reverseSort = false } }, false) end)
end

local readCommodity, readItem
function readCommodity()
	local item, offers = market.entry.item, {}
	local rows = C_AuctionHouse.GetNumCommoditySearchResults(item) or 0
	if tooSoon(rows, C_AuctionHouse.HasFullCommoditySearchResults(item), readCommodity) then return end
	for i = 1, rows do
		local row = C_AuctionHouse.GetCommoditySearchResultInfo(item, i)
		local units = row and row.quantity - (row.numOwnerItems or 0) or 0
		if units > 0 then offers[#offers + 1] = { price = row.unitPrice, units = units } end
	end
	showOffers(offers)
end

-- Each version of a piece of gear is searched for separately, so look at them until one is the right version.
local function searchNextKey()
	market.at = market.at + 1
	local key = market.keys[market.at]
	if not key then
		if market.names[market.nameAt + 1] then return market.searchNextName() end
		return showOffers({})
	end
	market.message = #market.keys > 1 and ("Checking version %d of %d..."):format(market.at, #market.keys) or "Checking the live price..."
	changed()
	ask("ITEM_SEARCH_RESULTS_UPDATED", function()
		if not C_AuctionHouse.GetItemKeyInfo(key) then return false end
		C_AuctionHouse.SendSearchQuery(key, SORT, false)
	end)
end

function readItem()
	local key, offers, right = market.keys[market.at], {}, false
	local rows = C_AuctionHouse.GetNumItemSearchResults(key) or 0
	if tooSoon(rows, C_AuctionHouse.HasFullItemSearchResults(key), readItem) then return end
	for i = 1, rows do
		local row = C_AuctionHouse.GetItemSearchResultInfo(key, i)
		local item, variant = ns.FromLink(row and row.itemLink)
		if item == market.entry.item and variant == market.entry.variant then
			right = true
			local units = row.quantity or 1
			if (row.buyoutAmount or 0) > 0 and not row.containsOwnerItem and not bought[row.auctionID] then
				offers[#offers + 1] = { price = math.ceil(row.buyoutAmount / units), units = units, total = row.buyoutAmount, auction = row.auctionID }
			end
		end
	end
	if right then showOffers(offers) else searchNextKey() end
end

function market.searchNextName()
	market.nameAt, market.more = market.nameAt + 1, 0
	local name = market.names[market.nameAt]
	ask("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
		C_AuctionHouse.SendBrowseQuery({ searchString = name, sorts = {}, filters = {}, itemClassFilters = {} })
	end)
end

local function searchByName()
	market.names, market.nameAt = ns.SearchNames(market.entry), 0
	if #market.names == 0 then return finish("idle", "The game doesn't know this item yet. Try again in a moment.") end
	market.searchNextName()
end

local function readNames(more)
	local keys, near = {}, market.entry.lowest or 0
	for _, row in ipairs(C_AuctionHouse.GetBrowseResults()) do
		if row.itemKey.itemID == market.entry.item then keys[#keys + 1] = row end
	end
	if #keys == 0 and more < 5 and not C_AuctionHouse.HasFullBrowseResults() then
		market.more = more + 1
		return ask("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function() C_AuctionHouse.RequestMoreBrowseResults() end)
	end
	-- The one priced most like the app's figure is probably the right version.
	table.sort(keys, function(a, b) return math.abs((a.minPrice or 0) - near) < math.abs((b.minPrice or 0) - near) end)
	market.keys, market.at = {}, 0
	for i, row in ipairs(keys) do market.keys[i] = row.itemKey end
	if #keys > 1 and market.entry.variant ~= "" then
		market.note = market.note or "The auction house lists every version. The prices here are only for this one."
	end
	searchNextKey()
end

local function cancelQuote()
	if market.quoting then
		market.quoting = nil
		C_AuctionHouse.CancelCommoditiesPurchase()
	end
end

-- Looks up the live price again.
function ns.Check(note)
	if not market.entry then return end
	cancelQuote()
	market.offers, market.keys, market.at, market.more, market.note, market.isCommodity = {}, nil, 0, 0, note, nil
	token = token + 1
	market.step, market.message = "looking", "Checking the live price..."
	waiting = nil
	changed()
	local key = C_AuctionHouse.MakeItemKey(market.entry.item)
	ask("KIND", function()
		local info = C_AuctionHouse.GetItemKeyInfo(key)
		if not info then return end -- answered by ITEM_KEY_ITEM_INFO_RECEIVED
		market.isCommodity = info.isCommodity
		if info.isCommodity then searchCommodity() else searchByName() end
		return false
	end)
end

-- entry: a deal or a favorite. limit: the most to pay for one, or nil when the user set none.
function ns.Look(entry, limit, wanted)
	market.entry, market.limit, market.wanted = entry, limit, wanted or 1
	ns.Log("look", entry.item, entry.variant, "limit", limit, "wanted", market.wanted)
	ns.Check()
end

function ns.Leave()
	cancelQuote()
	market.entry, market.offers = nil, {}
	finish("idle")
end

-- These go around a call the game only allows inside a click. Nothing may be redrawn before the call: once a click has changed its
-- button, the game no longer counts it as a click and blocks the call.
local function calling(step) market.step, market.calling, market.blocked = step, true, nil end
local function called()
	market.calling = nil
	if market.blocked then ns.Log("blocked") end
	return not market.blocked
end

local BLOCKED = "The game blocked that, so nothing was bought. You can still buy it in the auction house's own window."

-- The first click. Asks for a final price where there is one to ask for.
function ns.Buy()
	ns.Log("buy clicked", market.step)
	if market.step ~= "ready" then return end
	if time() - market.checkedAt > FRESH_FOR then return ns.Check("The price was checked again because it was over a minute old.") end
	local units, total, auction = ns.Choose(market.offers, market.limit, market.wanted)
	if units == 0 then return end
	if total > GetMoney() then return finish("ready", "You don't have enough gold for that.") end
	market.units, market.total, market.auction = units, total, auction
	if auction then return finish("confirm") end
	market.quoting = true
	calling("quoting")
	C_AuctionHouse.StartCommoditiesPurchase(market.entry.item, units)
	if not called() then
		market.quoting = nil
		return finish("ready", BLOCKED)
	end
	if market.step ~= "quoting" then return end -- already answered
	finish("quoting", "Asking for the final price...")
	local mine = token
	C_Timer.After(ANSWER_WITHIN * 2, function() if mine == token then ns.Check("The auction house didn't give a price. Try again.") end end)
end

-- The game keeps one quote at a time. If its own window or another addon asks for one, ours is gone, and theirs must not be cancelled.
hooksecurefunc(C_AuctionHouse, "StartCommoditiesPurchase", function()
	if market.calling or not market.quoting then return end
	market.quoting = nil
	finish("ready", "Another purchase was started, so this one was stopped.")
end)

-- The second click.
function ns.Confirm()
	ns.Log("confirm clicked", market.step, market.units, market.total)
	if market.step ~= "confirm" then return end
	local auction = market.auction
	calling("buying")
	if auction then
		bought[auction.auction] = true
		C_AuctionHouse.PlaceBid(auction.auction, auction.total)
	else
		market.quoting = nil
		C_AuctionHouse.ConfirmCommoditiesPurchase(market.entry.item, market.units)
	end
	if not called() then
		if auction then bought[auction.auction] = nil end
		return finish("ready", BLOCKED)
	end
	if market.step ~= "buying" then return end -- already answered
	finish("buying", "Buying...")
	local mine = token
	C_Timer.After(ANSWER_WITHIN * 3, function() if mine == token then ns.Check("The auction house didn't say whether that worked. Check your mail before buying again.") end end)
end

function ns.Cancel()
	if market.step ~= "confirm" and market.step ~= "quoting" then return end
	cancelQuote()
	finish("ready")
end

local function done()
	market.wanted = math.max(0, market.wanted - market.units)
	ns.Check(("Bought %d for %s."):format(market.units, ns.Money(market.total)))
end

local function sameKey(a, b)
	return type(a) == "table" and b and a.itemID == b.itemID and (a.itemLevel or 0) == (b.itemLevel or 0) and (a.itemSuffix or 0) == (b.itemSuffix or 0)
end

function ns.MarketEvent(event, first, second)
	if event == "AUCTION_HOUSE_CLOSED" then return ns.Leave() end
	if not market.entry then return end
	if event:find("PURCHASE") or event:find("PRICE") or event:find("ERROR") or event:find("ACTION") then ns.Log(event, first, second) end
	if event:find("^ADDON_ACTION") then
		if first == addonName and market.calling then market.blocked = true end
		return
	end
	local expected = waiting and waiting.event
	if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" or event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
		if expected == "KIND" and event == "ITEM_KEY_ITEM_INFO_RECEIVED" then waiting.sent = false end
		try()
	elseif event == expected and waiting.sent then
		-- Other addons and the game's own window search too, so make sure the answer is ours.
		if event == "COMMODITY_SEARCH_RESULTS_UPDATED" and first == market.entry.item then readCommodity()
		elseif event == "ITEM_SEARCH_RESULTS_UPDATED" and sameKey(first, market.keys[market.at]) then readItem()
		elseif event:find("BROWSE_RESULTS") then readNames(market.more) end
	elseif market.quoting and event == "COMMODITY_PRICE_UPDATED" then
		if second > market.total then ns.Check("The price just went up, so nothing was bought. This is the price now.")
		else
			market.total = second
			finish("confirm")
		end
	elseif market.quoting and event == "COMMODITY_PRICE_UNAVAILABLE" then
		ns.Check("Someone else was faster, so nothing was bought. This is what is left.")
	elseif market.step == "buying" then
		if event == "COMMODITY_PURCHASE_SUCCEEDED" and not market.auction then done()
		elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" and market.auction and first == market.auction.auction then done()
		elseif (event == "COMMODITY_PURCHASE_FAILED" and not market.auction) or (event == "AUCTION_HOUSE_SHOW_ERROR" and market.auction) then
			if market.auction then bought[market.auction.auction] = nil end
			ns.Check("The auction house refused that, so nothing was bought.")
		end
	end
end

ns.MARKET_EVENTS = {
	"AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "ITEM_KEY_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
	"AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE",
	"COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR",
	"ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED",
}
