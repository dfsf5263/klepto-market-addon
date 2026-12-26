-- Finds what the app said about one item. Nothing here touches the screen.
local _, ns = ...

-- The rarity colors the game uses for item names.
local COLORS = { Poor = "9d9d9d", Common = "ffffff", Uncommon = "1eff00", Rare = "0070dd", Epic = "a335ee", Legendary = "ff8000", Artifact = "e5cc80", Heirloom = "00ccff" }
local RARITIES = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Artifact", "Heirloom" }
local TYPES = { Flip = "Flip", BlackwaterToAlliance = "B2A", Vendor = "Vendor", Weekly = "Weekly" }

-- The app explains them with the same words.
local MEANINGS = {
	Flip = "Buy the cheapest ones, then sell them for more at the same auction house. Someone listed them well below the usual price.",
	BlackwaterToAlliance = "Buy at the Blackwater auction house, then sell at the Alliance one, where the same item costs more.",
	Vendor = "Buy auctions that cost less than a vendor pays for the item, then sell them to any vendor.",
	Weekly = "Buy on the day of the week when an item is usually cheapest, then sell on the day it usually costs the most.",
}

function ns.TypeMeaning(deal) return MEANINGS[deal.type] or "" end

-- An item link the game understands, with the version of gear with random stats.
function ns.ItemLink(entry)
	return "item:" .. entry.item .. (entry.variant ~= "" and (":"):rep(12) .. "1:" .. entry.variant or "")
end

-- The game's name and rarity, or nothing while it is still looking them up. Gear with random stats gets its full name, such as
-- "of the Bear", which the title of its tooltip always has.
function ns.GameName(entry)
	local link = ns.ItemLink(entry)
	local name, _, rarity = C_Item.GetItemInfo(link)
	if name and entry.variant ~= "" and C_TooltipInfo then
		local tip = C_TooltipInfo.GetHyperlink(link)
		local title = tip and tip.lines and tip.lines[1] and tip.lines[1].leftText
		if title and title:find(name, 1, true) == 1 then name = title end
	end
	return name, RARITIES[rarity]
end

-- The app's name for it, or else the game's. For gear with random stats the game's comes first, because it always names the version.
function ns.ColoredName(entry)
	local name, quality = entry.name, entry.quality
	if not name or entry.variant ~= "" then
		local known, rarity = ns.GameName(entry)
		name, quality = known or name, quality or rarity
	end
	return "|cff" .. (COLORS[quality] or "ffffff") .. (name or ("Item " .. entry.item)) .. "|r"
end

-- What to type in the auction house's search box, best first: this version's full name, then the item's own name.
function ns.SearchNames(entry)
	local names, seen = {}, {}
	local function add(name)
		if name and not seen[name] then seen[name] = true; names[#names + 1] = name end
	end
	if entry.variant ~= "" then add((ns.GameName(entry))) end
	add(entry.name)
	add((ns.GameName(entry)))
	add(C_Item.GetItemNameByID(entry.item))
	return names
end

function ns.TypeName(deal) return TYPES[deal.type] or "Deal" end

function ns.HouseName(data, id)
	for _, house in ipairs(data.houses or {}) do
		if house.id == id then return house.name end
	end
	return "House " .. tostring(id)
end

-- The item and its "of the Bear" style variant from an item link. The variant is the link's bonus number, which is also what
-- Blizzard's auction data uses.
function ns.FromLink(link)
	local body = type(link) == "string" and link:match("item:([%-%d:]*)")
	if not body then return end
	local fields = {}
	for field in (body .. ":"):gmatch("([^:]*):") do fields[#fields + 1] = field end
	local item = tonumber(fields[1])
	if not item then return end
	local bonuses = tonumber(fields[13]) or 0
	return item, bonuses > 0 and fields[14] or ""
end

-- Looking through a house's text takes about a millisecond, and the game redraws a tooltip several times a second.
local remembered, rememberedFor = {}, nil

-- The cheapest price, the market price and the number listed, or nothing when none are listed.
function ns.Price(data, house, item, variant)
	if rememberedFor ~= data then remembered, rememberedFor = {}, data end
	local key = house .. ":" .. item .. ":" .. variant
	local found = remembered[key]
	if found == nil then
		local text = data.prices and data.prices[house] or ""
		local start = ";" .. item .. ":" .. variant .. ":"
		local _, last = text:find(start, 1, true)
		local lowest, market, units
		if last then lowest, market, units = text:match("^(%d+):(%d+):(%d+);", last + 1) end
		found = lowest and { tonumber(lowest), tonumber(market), tonumber(units) } or false
		remembered[key] = found
	end
	if found then return found[1], found[2], found[3] end
end

-- The entries of a list, such as data.deals, that are for this item.
function ns.For(list, item, variant)
	local found = {}
	for _, entry in ipairs(list or {}) do
		if entry.item == item and entry.variant == variant then found[#found + 1] = entry end
	end
	return found
end

-- What to add to an item's tooltip: a left and a right text for each line, and whether it should stand out.
function ns.TooltipLines(data, item, variant, now, money)
	local lines = {}
	if ns.DataState(data) ~= "ok" then return lines end
	for _, house in ipairs(data.houses or {}) do
		local lowest, market = ns.Price(data, house.id, item, variant)
		if lowest then
			lines[#lines + 1] = { house.name .. " cheapest", money(lowest) }
			lines[#lines + 1] = { house.name .. " market price", money(market) }
		end
	end
	for _, deal in ipairs(ns.For(data.deals, item, variant)) do
		lines[#lines + 1] = { ("%s deal at %s: pay up to"):format(ns.TypeName(deal), ns.HouseName(data, deal.house)), money(deal.mostToPay), true }
	end
	for _, favorite in ipairs(ns.For(data.favorites, item, variant)) do
		if favorite.atOrBelow then lines[#lines + 1] = { "Favorite: tell me at or below", money(favorite.atOrBelow), true } end
	end
	if #lines > 0 then table.insert(lines, 1, { "KleptoMarket", ns.When(data.takenAt, now), true }) end
	return lines
end
