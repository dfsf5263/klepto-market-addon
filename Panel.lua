-- The deals and favorites window. It opens to the right of the auction house window, and never by itself.
local _, ns = ...

local PANEL_WIDTH, ROW_HEIGHT, LIST_WIDTH, OFFERS_SHOWN = 800, 24, 486, 8
local panel, openButton
local rows = {}
local tab = "deals"

-- Which of the app's houses this auctioneer belongs to. Nil when it can't be told, and then nothing is marked as elsewhere.
function ns.HouseHere(data, faction)
	local other
	for _, house in ipairs(data.houses or {}) do
		if house.name == faction then return house.id end
		if house.name ~= "Alliance" and house.name ~= "Horde" then other = house.id end
	end
	if faction == nil or faction == "Neutral" then return other end
end

-- The rows to show: this auction house's first, otherwise in the app's order.
function ns.Rows(data, which, here)
	local near, far = {}, {}
	for _, entry in ipairs(which == "deals" and data.deals or data.favorites or {}) do
		local list = (not here or entry.house == here) and near or far
		list[#list + 1] = entry
	end
	for _, entry in ipairs(far) do near[#near + 1] = entry end
	return near
end

-- The two figures on a row.
function ns.RowFigures(data, which, entry)
	if which == "deals" then return ns.Money(entry.mostToPay), ns.Money(entry.profit) end
	local lowest = ns.Price(data, entry.house, entry.item, entry.variant)
	return entry.atOrBelow and ns.Money(entry.atOrBelow) or "-", lowest and ns.Money(lowest) or "None listed"
end

-- The app's words about the chosen entry.
function ns.About(data, which, entry)
	if which == "deals" then
		return ("%s deal, %s confidence\n|cff9aa3ad%s|r\nBuy up to %d for no more than %s each.\nSells for about %s each.\nExpected profit for all of them: %s"):format(
			ns.TypeName(entry), entry.confidence:lower(), ns.TypeMeaning(entry), entry.units, ns.Money(entry.mostToPay), ns.Money(entry.sell), ns.Money(entry.profit))
	end
	local lowest, market = ns.Price(data, entry.house, entry.item, entry.variant)
	return (lowest and ("Market price %s\nCheapest at the last update %s"):format(ns.Money(market), ns.Money(lowest)) or "None were listed at the last update.")
		.. (entry.atOrBelow and "\nYour price: at or below " .. ns.Money(entry.atOrBelow) or "\nNo price set. You can set one in the app.")
end

-- The live part: what the button says, whether it can be pressed, and a line above it.
function ns.BuyState()
	local m = ns.market
	if m.step == "confirm" then return "Confirm", true, ("Buy %d for %s in total?"):format(m.units, ns.Money(m.total)) end
	if m.step ~= "ready" then return "Buy", false, m.message end
	if #m.offers == 0 then return "Buy", false, m.message .. (m.message ~= "" and "\n" or "") .. "None are for sale here right now." end
	local units, total = ns.Choose(m.offers, m.limit, m.wanted)
	local note = m.message ~= "" and m.message .. "\n" or ""
	if units == 0 and m.wanted > 0 then return "Buy", false, note .. ("The cheapest now is %s, above the %s limit."):format(ns.Money(m.offers[1].price), ns.Money(m.limit)) end
	if units == 0 then return "Buy", false, note .. "Enter how many to buy." end
	return "Buy", true, note .. ("%d for %s in total"):format(units, ns.Money(total))
end

local function text(parent, font, width, justify)
	local t = parent:CreateFontString(nil, "OVERLAY", font)
	if width then t:SetWidth(width) end
	t:SetJustifyH(justify or "LEFT")
	return t
end

local function showDetail()
	local entry = ns.market.entry
	local d = panel.Detail
	d.Hint:SetShown(not entry)
	d.Live:SetShown(entry ~= nil)
	if not entry then
		d.Name:SetText("")
		d.About:SetText("")
		return
	end
	d.Name:SetText(ns.ColoredName(entry))
	d.About:SetText(ns.About(KleptoMarketData, tab, entry))
	local lines = {}
	for i, offer in ipairs(ns.market.offers) do
		if i > OFFERS_SHOWN then break end
		local within = not ns.market.limit or offer.price <= ns.market.limit
		lines[i] = ("%s%d at %s each|r"):format(within and "|cff5fd38d" or "|cff9aa3ad", offer.units, ns.Money(offer.price))
	end
	d.Offers:SetText(table.concat(lines, "\n"))
	local label, enabled, note = ns.BuyState()
	d.Buy:SetText(label)
	d.Buy:SetEnabled(enabled)
	d.Note:SetText(note)
	d.Cancel:SetShown(ns.market.step == "confirm" or ns.market.step == "quoting")
	d.Quantity:SetShown(ns.market.isCommodity == true)
	d.QuantityLabel:SetShown(ns.market.isCommodity == true)
	if not d.Quantity:HasFocus() then d.Quantity:SetNumber(ns.market.wanted) end
	d.Quantity:SetEnabled(ns.market.step == "ready")
end

local function choose(entry)
	local limit = entry.mostToPay or entry.atOrBelow
	ns.Look(entry, limit, entry.units or 1)
end

local function createRow(i)
	local row = CreateFrame("Button", nil, panel.List)
	row:SetSize(LIST_WIDTH, ROW_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
	row.Back = row:CreateTexture(nil, "BACKGROUND")
	row.Back:SetAllPoints()
	row.Back:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
	row.Chosen = row:CreateTexture(nil, "BORDER")
	row.Chosen:SetAllPoints()
	row.Chosen:SetColorTexture(0.95, 0.76, 0.31, 0.18)
	local hover = row:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.08)
	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(18, 18)
	row.Icon:SetPoint("LEFT", 4, 0)
	row.Name = text(row, "GameFontHighlightSmall", 202)
	row.Name:SetWordWrap(false)
	row.Name:SetPoint("LEFT", 28, 0)
	row.Kind = text(row, "GameFontDisableSmall", 62)
	row.Kind:SetPoint("LEFT", 232, 0)
	row.First = text(row, "GameFontHighlightSmall", 90, "RIGHT")
	row.First:SetPoint("LEFT", 294, 0)
	row.Second = text(row, "GameFontHighlightSmall", 90, "RIGHT")
	row.Second:SetPoint("LEFT", 392, 0)
	row:SetScript("OnClick", function(self) choose(self.entry) end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(ns.ItemLink(self.entry))
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return row
end

local function showList()
	local ok = ns.DataState(KleptoMarketData) == "ok"
	local entries = ok and ns.Rows(KleptoMarketData, tab, ns.houseHere) or {}
	for i, entry in ipairs(entries) do
		rows[i] = rows[i] or createRow(i)
		local row = rows[i]
		row.entry = entry
		row.Icon:SetTexture(C_Item.GetItemIconByID(entry.item) or 134400)
		row.Name:SetText(ns.ColoredName(entry))
		local elsewhere = ns.houseHere and entry.house ~= ns.houseHere
		row.Kind:SetText(elsewhere and ns.HouseName(KleptoMarketData, entry.house) or tab == "deals" and ns.TypeName(entry) or "")
		row:SetAlpha(elsewhere and 0.5 or 1)
		local first, second = ns.RowFigures(KleptoMarketData, tab, entry)
		row.First:SetText(first)
		row.Second:SetText(second)
		row.Chosen:SetShown(ns.market.entry == entry)
		row:Show()
	end
	for i = #entries + 1, #rows do rows[i]:Hide() end
	panel.List:SetHeight(math.max(1, #entries * ROW_HEIGHT))
	panel.Empty:SetText(#entries > 0 and "" or not ok and "There are no prices to show. Is the KleptoMarket app open? Then click the refresh button."
		or tab == "deals" and "No deals right now." or "No favorites yet. Star an item in the KleptoMarket app, then click the refresh button.")
	panel.HeadFirst:SetText(tab == "deals" and "Pay up to" or "Your price")
	panel.HeadSecond:SetText(tab == "deals" and "Profit" or "Cheapest")
	panel.Deals:SetEnabled(tab ~= "deals")
	panel.Favorites:SetEnabled(tab ~= "favorites")
	panel.House:SetText("You are at: " .. (ns.houseHere and ns.HouseName(KleptoMarketData, ns.houseHere) or "Any auction house"))
end

function ns.MarketChanged()
	if not panel or not panel:IsShown() then return end
	for _, row in ipairs(rows) do row.Chosen:SetShown(row.entry == ns.market.entry) end
	showDetail()
end

-- The game has looked up an item it didn't know a moment ago.
function ns.NameArrived(item)
	if not panel or not panel:IsShown() then return end
	for _, row in ipairs(rows) do
		if row.entry and row.entry.item == item then row.Name:SetText(ns.ColoredName(row.entry)) end
	end
	if ns.market.entry and ns.market.entry.item == item then showDetail() end
end

local function switch(to)
	tab = to
	ns.Leave()
	showList()
	panel.Scroll:SetVerticalScroll(0)
end

-- The next house, for when the addon guessed wrong.
local function nextHouse()
	local houses = ns.DataState(KleptoMarketData) == "ok" and KleptoMarketData.houses or {}
	local at = 0
	for i, house in ipairs(houses) do if house.id == ns.houseHere then at = i end end
	ns.houseHere = houses[at + 1] and houses[at + 1].id or nil
	showList()
end

local function button(parent, width, label, click)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 24)
	b:SetText(label)
	b:SetScript("OnClick", click)
	return b
end

local function createDetail()
	local d = CreateFrame("Frame", nil, panel)
	d:SetPoint("TOPLEFT", LIST_WIDTH + 46, -62)
	d:SetPoint("BOTTOMRIGHT", -16, 14)
	panel.Detail = d
	d.Hint = text(d, "GameFontDisable", 230)
	d.Hint:SetPoint("TOPLEFT", 0, -8)
	d.Hint:SetText("Choose an item to check its live price.")
	d.Name = text(d, "GameFontNormalLarge", 240)
	d.Name:SetPoint("TOPLEFT")
	d.About = text(d, "GameFontHighlightSmall", 240)
	d.About:SetSpacing(4)
	d.About:SetPoint("TOPLEFT", d.Name, "BOTTOMLEFT", 0, -10)

	d.Live = CreateFrame("Frame", nil, d)
	d.Live:SetAllPoints()
	local title = text(d.Live, "GameFontNormal")
	title:SetPoint("TOPLEFT", d.About, "BOTTOMLEFT", 0, -16)
	title:SetText("For sale right now")
	d.Offers = text(d.Live, "GameFontHighlightSmall", 240)
	d.Offers:SetSpacing(3)
	d.Offers:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

	d.Buy = button(d.Live, 110, "Buy", function() if ns.market.step == "confirm" then ns.Confirm() else ns.Buy() end end)
	d.Buy:SetPoint("BOTTOMLEFT")
	d.Cancel = button(d.Live, 90, "Cancel", ns.Cancel)
	d.Cancel:SetPoint("LEFT", d.Buy, "RIGHT", 8, 0)
	d.Again = button(d.Live, 90, "Check again", function() ns.Check() end)
	d.Again:SetPoint("BOTTOMLEFT", d.Buy, "TOPLEFT", 0, 6)
	d.QuantityLabel = text(d.Live, "GameFontHighlightSmall")
	d.QuantityLabel:SetText("How many")
	d.QuantityLabel:SetPoint("LEFT", d.Again, "RIGHT", 12, 0)
	d.Quantity = CreateFrame("EditBox", nil, d.Live, "InputBoxTemplate")
	d.Quantity:SetSize(56, 20)
	d.Quantity:SetPoint("LEFT", d.QuantityLabel, "RIGHT", 10, 0)
	d.Quantity:SetAutoFocus(false)
	d.Quantity:SetNumeric(true)
	d.Quantity:SetScript("OnTextChanged", function(self, byUser)
		if not byUser then return end
		ns.market.wanted = self:GetNumber()
		showDetail()
	end)
	d.Quantity:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	d.Quantity:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	d.Note = text(d.Live, "GameFontNormalSmall", 240)
	d.Note:SetSpacing(3)
	d.Note:SetPoint("BOTTOMLEFT", d.Again, "TOPLEFT", 0, 10)
end

local function create()
	panel = CreateFrame("Frame", "KleptoMarketPanel", AuctionHouseFrame, "ButtonFrameTemplate")
	panel:SetWidth(PANEL_WIDTH)
	panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT")
	panel:SetPoint("BOTTOMLEFT", AuctionHouseFrame, "BOTTOMRIGHT")
	panel:EnableMouse(true)
	if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(panel) end
	if panel.Inset then panel.Inset:Hide() end
	if panel.SetTitle then panel:SetTitle("KleptoMarket") end
	panel:SetScript("OnHide", ns.Leave)

	panel.Deals = button(panel, 90, "Deals", function() switch("deals") end)
	panel.Deals:SetPoint("TOPLEFT", 14, -30)
	panel.Favorites = button(panel, 90, "Favorites", function() switch("favorites") end)
	panel.Favorites:SetPoint("LEFT", panel.Deals, "RIGHT", 6, 0)
	panel.House = button(panel, 200, "", nextHouse)
	panel.House:SetPoint("LEFT", panel.Favorites, "RIGHT", 20, 0)

	panel.HeadFirst = text(panel, "GameFontNormalSmall", 90, "RIGHT")
	panel.HeadFirst:SetPoint("TOPLEFT", 14 + 294, -62)
	panel.HeadSecond = text(panel, "GameFontNormalSmall", 90, "RIGHT")
	panel.HeadSecond:SetPoint("TOPLEFT", 14 + 392, -62)

	panel.Scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	panel.Scroll:SetPoint("TOPLEFT", 14, -78)
	panel.Scroll:SetPoint("BOTTOMLEFT", 14, 14)
	panel.Scroll:SetWidth(LIST_WIDTH)
	panel.List = CreateFrame("Frame", nil, panel.Scroll)
	panel.List:SetSize(LIST_WIDTH, 1)
	panel.Scroll:SetScrollChild(panel.List)
	panel.Empty = text(panel, "GameFontDisable", LIST_WIDTH - 40, "CENTER")
	panel.Empty:SetPoint("TOP", panel.Scroll, "TOP", 0, -60)
	createDetail()
	panel:Hide()
end

-- KleptoDisenchant's window goes in the same place, so only one of the two is open at a time.
local function makeRoom()
	local other = DisenchantValueAuctionPanel
	if not other then return end
	if not panel.sharing then
		panel.sharing = true
		other:HookScript("OnShow", function() panel:Hide() end)
	end
	other:Hide()
end

local function toggle()
	if not panel then create() end
	if panel:IsShown() then return panel:Hide() end
	makeRoom()
	panel:Show()
	showList()
	showDetail()
end

-- The button that opens the window, beside the Refresh button.
function ns.ShowPanelButton()
	local refresh = ns.ShowRefreshButton()
	if not refresh then return end
	if not openButton then
		openButton = CreateFrame("Button", "KleptoMarketOpenButton", AuctionHouseFrame, "UIPanelButtonTemplate")
		openButton:SetSize(150, 26)
		openButton:SetPoint("RIGHT", refresh, "LEFT", -4, 0)
		openButton:SetScript("OnClick", toggle)
	end
	openButton:SetText("Deals and favorites")
	if ns.DataState(KleptoMarketData) == "ok" then ns.houseHere = ns.HouseHere(KleptoMarketData, (UnitFactionGroup("npc"))) end
	if panel then panel:Hide() end
end
