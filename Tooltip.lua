-- Adds the app's prices to item tooltips everywhere in the game.
local _, ns = ...

function ns.Money(copper) return GetMoneyString(copper, true) end

local function add(tooltip, info)
	if not tooltip.AddDoubleLine or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
	local link = info and info.hyperlink
	if not link and tooltip.GetItem then link = select(2, tooltip:GetItem()) end
	-- In combat the game can hide details from addons, and reading those is an error.
	if not link or (issecretvalue and issecretvalue(link)) then return end
	local item, variant = ns.FromLink(link)
	if not item then return end
	-- A recipe's tooltip can link to what it makes instead.
	if info and type(info.id) == "number" and info.id ~= item then item, variant = info.id, "" end
	for _, line in ipairs(ns.TooltipLines(KleptoMarketData, item, variant, time(), ns.Money)) do
		if line[3] then tooltip:AddDoubleLine(line[1], line[2], 0.95, 0.76, 0.31, 0.95, 0.76, 0.31)
		else tooltip:AddDoubleLine(line[1], line[2], 0.75, 0.78, 0.82, 1, 1, 1) end
	end
end

function ns.AddToTooltips()
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, add)
end
