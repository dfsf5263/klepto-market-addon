-- Records the user's auction trades for the app: what was bought, posted, sold, expired and cancelled, and what bought items went to
-- a vendor for. It only watches, whichever window or addon makes the trade, and never records another player's name.
local _, ns = ...

local HOURS = { 2, 8, 24 } -- the auction lengths, in the game's order
local FORGET_AFTER = 40 * 86400 -- an auction's mail is gone by then

local buying, posting, cancelling = {}, nil, nil -- asked for, but not confirmed by the game yet
local quote, order -- a price for stackable goods, and the purchase made with it
local vendored = {} -- the last sale of each item to a vendor, in case it is bought back
local taken = {} -- mails already read, because taking one can be asked for twice

-- KleptoMarketDB.ledger: id tells this list from one started over, next is the next trade's number, trades wait for the app,
-- open holds auctions that haven't ended, and bought counts units from the auction house that a vendor could get.
local function ledger()
	local db = KleptoMarketDB
	if not db then return end
	if not db.ledger then db.ledger = { id = time() .. "-" .. math.random(100000, 999999), next = 1, trades = {}, open = {}, bought = {} } end
	return db.ledger
end

local function itemKey(item, variant) return item .. ":" .. variant end

-- First and last name, because only both together are unique in Forever. The last name comes where other versions of the game give a realm.
function ns.Character()
	local first, last = UnitNameUnmodified("player")
	return last and last ~= "" and first .. " " .. last or first
end

local function record(kind, trade)
	local l = ledger()
	if not l then return end
	trade.type, trade.n, trade.at, trade.who = kind, l.next, time(), ns.Character()
	l.next = l.next + 1
	l.trades[#l.trades + 1] = trade
	ns.Log("ledger", kind, trade.item, trade.variant, "units", trade.units, "total", trade.total)
end

-- On loading: drops what the app says has arrived, and auctions whose mail can't come any more.
function ns.TidyLedger()
	local l = ledger()
	local received = type(KleptoMarketData) == "table" and type(KleptoMarketData.received) == "table" and tonumber(KleptoMarketData.received[l.id]) or 0
	local trades, open = {}, {}
	for _, trade in ipairs(l.trades) do if trade.n > received then trades[#trades + 1] = trade end end
	for _, auction in ipairs(l.open) do if time() - auction.at < FORGET_AFTER then open[#open + 1] = auction end end
	l.trades, l.open = trades, open
end

local function addBought(item, variant, units)
	local bought, key = ledger().bought, itemKey(item, variant)
	local left = (bought[key] or 0) + units
	bought[key] = left > 0 and left or nil
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Buying

local function onPlaceBid(auction, amount)
	local info = C_AuctionHouse.GetAuctionInfoByID(auction)
	local item, variant = ns.FromLink(info and info.itemLink)
	if not item or not info.buyoutAmount or info.buyoutAmount == 0 or amount < info.buyoutAmount then return end -- a bid buys nothing yet
	buying[auction] = { item = item, variant = variant, units = 1, total = amount, auction = auction, house = ns.houseHere }
end

local function bought(trade)
	record("buy", trade)
	addBought(trade.item, trade.variant, trade.units)
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Posting

local function startPosting(location, duration, units, price, isCommodity)
	local link = C_Item.DoesItemExist(location) and C_Item.GetItemLink(location)
	local item, variant = ns.FromLink(link)
	if not item or not price then posting = nil; return end
	if isCommodity then variant = "" end
	local deposit
	if isCommodity then deposit = C_AuctionHouse.CalculateCommodityDeposit(item, duration, units)
	else deposit = C_AuctionHouse.CalculateItemDeposit(location, duration, 1) end
	posting = { item = item, variant = variant, units = isCommodity and units or 1, price = price, deposit = deposit, hours = HOURS[duration],
		house = ns.houseHere, times = isCommodity and 1 or units, name = ns.GameName({ item = item, variant = variant }), plain = C_Item.GetItemNameByID(item) }
end

local function posted(auction)
	local p = posting
	if not p then return end
	p.times = p.times - 1 -- gear is listed one by one
	if p.times <= 0 then posting = nil end
	record("post", { item = p.item, variant = p.variant, units = p.units, total = p.price * p.units, deposit = p.deposit, hours = p.hours, house = p.house, auction = auction })
	local open = ledger().open
	open[#open + 1] = { auction = auction, item = p.item, variant = p.variant, units = p.units, price = p.price, name = p.name, plain = p.plain, at = time(), house = p.house }
end

local function close(auction, units)
	local open = ledger().open
	auction.units = auction.units - units
	if auction.units > 0 then return end
	for i, other in ipairs(open) do if other == auction then table.remove(open, i); return end end
end

local function onCancel(auction)
	cancelling = nil
	for _, open in ipairs(ledger().open) do if open.auction == auction then cancelling = open end end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Mail

-- The invoice only names the item, so this finds the auction it was for: the right name, and if possible the right price.
function ns.SoldAuction(open, name, units, total)
	local sameName
	for _, auction in ipairs(open) do
		if (auction.name == name or auction.plain == name) and auction.units >= units then
			if auction.price * units == total then return auction, true end
			sameName = sameName or auction
		end
	end
	return sameName, false
end

-- True when the name alone, or its price, settles which version it was.
local function certain(open, name, auction, priceMatches)
	if auction.name == name and auction.name ~= auction.plain then return true end
	for _, other in ipairs(open) do
		if other.plain == auction.plain and other.variant ~= auction.variant and (not priceMatches or other.price == auction.price) then return false end
	end
	return true
end

local function firstTime(index, ...)
	local key = table.concat({ index, GetInboxNumItems(), ... }, "|")
	if taken[key] then return false end
	taken[key] = true
	return true
end

local function onMoney(index)
	local _, _, _, subject, money, _, daysLeft = GetInboxHeaderInfo(index)
	if not money or money <= 0 then return end
	local kind, name, _, total, _, deposit, cut, _, _, _, units = GetInboxInvoiceInfo(index)
	if kind ~= "seller" then ns.Log("mail", "not a sale", "kind", kind, "money", money) end -- without the subject, which a player may have written
	if kind ~= "seller" or not name or not total or total <= 0 or not firstTime(index, tostring(subject), money, tostring(daysLeft)) then return end
	ns.Log("mail", subject, "name", name, "total", total, "deposit", deposit, "cut", cut, "units", units, "money", money)
	units = units and units > 0 and units or 1
	local l = ledger()
	local auction, priceMatches = ns.SoldAuction(l.open, name, units, total)
	local sale = { name = name, units = units, total = total, cut = cut or 0, deposit = deposit or 0 }
	if auction then
		sale.item, sale.auction, sale.house = auction.item, auction.auction, auction.house
		sale.variant = auction.variant
		sale.unsure = not certain(l.open, name, auction, priceMatches) or nil
		addBought(auction.item, auction.variant, -units)
		close(auction, units)
	end
	record("sale", sale)
end

local function isExpired(subject)
	local before = (AUCTION_EXPIRED_MAIL_SUBJECT or "Auction expired: %s"):match("^(.-)%%s")
	return type(subject) == "string" and before and before ~= "" and subject:sub(1, #before) == before
end

-- An expired auction comes back as an attachment. Only auctions seen being posted count, and each only once.
local function onItem(index, slot)
	local _, _, _, subject, _, _, daysLeft = GetInboxHeaderInfo(index)
	if not isExpired(subject) then return end
	local item, variant = ns.FromLink(GetInboxItemLink(index, slot))
	local _, _, _, units = GetInboxItem(index, slot)
	if not item or not firstTime(index, slot, tostring(subject), tostring(daysLeft)) then return end
	units = units and units > 0 and units or 1
	ns.Log("mail", subject, "item", item, variant, "units", units)
	local l = ledger()
	while units > 0 do
		local auction
		for _, open in ipairs(l.open) do if open.item == item and open.variant == variant then auction = open; break end end
		if not auction then return end
		local part = math.min(units, auction.units)
		record("expired", { item = item, variant = variant, units = part, auction = auction.auction, house = auction.house })
		close(auction, part)
		units = units - part
	end
end

local function onAutoLoot(index)
	onMoney(index)
	for slot = 1, ATTACHMENTS_MAX_RECEIVE or 16 do if GetInboxItemLink(index, slot) then onItem(index, slot) end end
end

---------------------------------------------------------------------------------------------------------------------------------------
-- Vendors

local function onUseItem(bag, slot)
	if not MerchantFrame or not MerchantFrame:IsShown() then return end
	local info = C_Container.GetContainerItemInfo(bag, slot)
	local item, variant = ns.FromLink(info and info.hyperlink)
	local left = item and ledger().bought[itemKey(item, variant)]
	local price = left and select(11, C_Item.GetItemInfo(info.hyperlink))
	if not price or price == 0 then return end
	local units = math.min(left, info.stackCount or 1)
	record("vendor", { item = item, variant = variant, units = units, total = price * units })
	addBought(item, variant, -units)
	vendored[itemKey(item, variant)] = { units = units, total = price * units }
end

local function onBuyback(slot)
	local item, variant = ns.FromLink(GetBuybackItemLink(slot))
	local key = item and itemKey(item, variant)
	local sold = key and vendored[key]
	if not sold then return end
	record("buyback", { item = item, variant = variant, units = sold.units, total = sold.total })
	addBought(item, variant, sold.units)
	vendored[key] = nil
end

---------------------------------------------------------------------------------------------------------------------------------------

ns.LEDGER_EVENTS = { "COMMODITY_PRICE_UPDATED", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED",
	"AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_CANCELED", "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_CLOSED" }

function ns.LedgerEvent(event, first, second)
	if event == "COMMODITY_PRICE_UPDATED" then
		if quote then quote.total = second end
	elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
		if order then bought(order) end
		order, quote = nil, nil
	elseif event == "COMMODITY_PURCHASE_FAILED" then
		order, quote = nil, nil
	elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
		if buying[first] then bought(buying[first]) end
		buying[first] = nil
	elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
		posted(first)
	elseif event == "AUCTION_CANCELED" then
		local open = cancelling
		if open then
			record("cancelled", { item = open.item, variant = open.variant, units = open.units, auction = open.auction, house = open.house })
			close(open, open.units)
		end
		cancelling = nil
	elseif event == "AUCTION_HOUSE_SHOW_ERROR" or event == "AUCTION_HOUSE_CLOSED" then
		posting, cancelling = nil, nil
	end
end

-- These run after the game's own function, so they can't get in its way.
hooksecurefunc(C_AuctionHouse, "PlaceBid", onPlaceBid)
hooksecurefunc(C_AuctionHouse, "StartCommoditiesPurchase", function(item, units) quote = { item = item, units = units } end)
hooksecurefunc(C_AuctionHouse, "ConfirmCommoditiesPurchase", function(item, units)
	if quote and quote.total and quote.item == item and quote.units == units then
		order = { item = item, variant = "", units = units, total = quote.total, house = ns.houseHere }
	end
end)
local function postItem(location, duration, units, _, buyout) startPosting(location, duration, units, buyout, false) end
local function postCommodity(location, duration, units, price) startPosting(location, duration, units, price, true) end
hooksecurefunc(C_AuctionHouse, "PostItem", postItem)
hooksecurefunc(C_AuctionHouse, "ConfirmPostItem", postItem)
hooksecurefunc(C_AuctionHouse, "PostCommodity", postCommodity)
hooksecurefunc(C_AuctionHouse, "ConfirmPostCommodity", postCommodity)
hooksecurefunc(C_AuctionHouse, "CancelAuction", onCancel)
hooksecurefunc("TakeInboxMoney", onMoney)
hooksecurefunc("TakeInboxItem", onItem)
hooksecurefunc("AutoLootMailItem", onAutoLoot)
hooksecurefunc(C_Container, "UseContainerItem", onUseItem)
hooksecurefunc("BuybackItem", onBuyback)
