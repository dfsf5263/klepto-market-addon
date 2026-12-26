-- What the app wrote, and how old it is. Nothing here touches the screen, so it can be tested outside the game.
local _, ns = ...

-- The shape of data this addon can read. The app writes the same number.
ns.FORMAT = 1

local HOUR = 3600
-- Blizzard's data comes once an hour. It then takes a minute or two to reach this PC's addon folder.
local READY_AFTER = 180
-- Missing one update can happen. Older than this when it was loaded, the app was probably closed.
local OLD_AFTER = 2 * HOUR + READY_AFTER

-- "missing", "unreadable" or "ok"
function ns.DataState(data)
	if type(data) ~= "table" then return "missing" end
	if data.format ~= ns.FORMAT or type(data.takenAt) ~= "number" then return "unreadable" end
	return "ok"
end

-- When the next update should be ready to load. An addon can't see a new file, so this goes by the clock. If a refresh
-- brought nothing new because an update was late, it waits for the one after.
function ns.NextDue(takenAt, loadedAt)
	local updates = math.max(1, math.floor((loadedAt - takenAt - READY_AFTER) / HOUR) + 1)
	return takenAt + updates * HOUR + READY_AFTER
end

function ns.IsDue(data, loadedAt, now)
	return ns.DataState(data) == "ok" and now >= ns.NextDue(data.takenAt, loadedAt)
end

function ns.WasOldWhenLoaded(data, loadedAt)
	return loadedAt - data.takenAt > OLD_AFTER
end

-- "7:15 PM", with the day in front when it wasn't today
function ns.When(at, now)
	local clock = date("%I:%M %p", at):gsub("^0", "")
	if date("%x", at) ~= date("%x", now) then clock = date("%b ", at) .. tonumber(date("%d", at)) .. ", " .. clock end
	return clock
end

-- What the button says, and whether it should stand out.
function ns.ButtonText(data, loadedAt, now)
	local state = ns.DataState(data)
	if state == "missing" then return "No prices yet: click to refresh", false end
	if state == "unreadable" then return "KleptoMarket needs an update", false end
	if ns.IsDue(data, loadedAt, now) then return "New prices available: click to refresh", true end
	return "Prices from " .. ns.When(data.takenAt, now), false
end

-- The hover text, one entry per line.
function ns.ButtonTip(data, loadedAt, now)
	local state = ns.DataState(data)
	local lines = {}
	if state == "missing" then
		lines[1] = "Open the KleptoMarket app on this PC and wait until it shows deals. Then click here."
	elseif state == "unreadable" then
		lines[1] = "The app and this addon are different versions. Look for an update in the app, then click here."
	else
		lines[1] = ("%d deals and prices from %s."):format(#(data.deals or {}), ns.When(data.takenAt, now))
		if ns.IsDue(data, loadedAt, now) then
			lines[2] = "A newer update has probably arrived."
		elseif ns.WasOldWhenLoaded(data, loadedAt) then
			lines[2] = "These were already old when they were loaded. Is the KleptoMarket app open?"
		else
			lines[2] = "The next update is due at about " .. ns.When(ns.NextDue(data.takenAt, loadedAt), now) .. "."
		end
	end
	lines[#lines + 1] = "Clicking reloads the interface, which takes a few seconds and closes the auction house. Your auctions and bids aren't affected."
	return lines
end
