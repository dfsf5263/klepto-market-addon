-- Answers "!price" and "!pc" with an item link in guild chat, party chat and whispers, also from Battle.net friends. Each has a switch, and all start on.
local _, ns = ...

local CREDIT = "via Klepto Market)" -- the end of every answer, which is also how other copies of the addon notice it
local COMMANDS = { price = true, pc = true }
local MOST_BYTES = 255 -- the game's limit for a chat message
local TOO_OLD = 24 * 3600
local PERSON_EVERY, ITEM_EVERY = 5, 30
-- In seconds: how long a claim can be contested, how long to wait for the answer after one, and when to give up on a question.
local CONTEST, ANSWER_BY, GIVE_UP = 0.7, 3, 12
local PREFIX, VERSION = "KleptoMarket", "1"

-- The link and its item and variant when the text is a price question, which needs the command first and exactly one item link.
function ns.PriceQuestion(text)
	local command, rest = text:match("^%s*!(%a+)%s*(.*)$")
	if not command or not COMMANDS[command:lower()] then return end
	if select(2, rest:gsub("|Hitem:", "")) ~= 1 then return end
	local link = rest:match("|c[^|]*|Hitem:[^|]*|h%[.-%]|h|r") or rest:match("|Hitem:[^|]*|h%[.-%]|h") -- colored or not
	local item, variant = ns.FromLink(link)
	if item then return link, item, variant end
end

-- Chat can't show the game's coin pictures.
function ns.PlainMoney(copper)
	local parts = {}
	local function add(amount, letter) if amount > 0 then parts[#parts + 1] = ("%d%s"):format(amount, letter) end end
	add(math.floor(copper / 10000), "g")
	add(math.floor(copper / 100) % 100, "s")
	add(copper % 100, "c")
	return #parts > 0 and table.concat(parts, " ") or "0c"
end

-- An age rather than a time, because the others can be in another time zone.
function ns.Age(seconds)
	local minutes = math.floor(math.max(0, seconds) / 60)
	if minutes < 1 then return "just now" end
	if minutes < 60 then return minutes .. " min ago" end
	local hours = math.floor(minutes / 60)
	return hours == 1 and "1 hour ago" or hours .. " hours ago"
end

local function count(units)
	local text = ("%d"):format(units):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

local function join(names)
	if #names < 2 then return names[1] or "the auction house" end
	return table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
end

-- What to answer, or nothing when the prices are missing or more than a day old.
function ns.PriceAnswer(data, link, item, variant, now)
	if ns.DataState(data) ~= "ok" or now - data.takenAt > TOO_OLD then return end
	local names, full, short, listed = {}, {}, {}, false
	for _, house in ipairs(data.houses or {}) do
		local lowest, market, units = ns.Price(data, house.id, item, variant)
		names[#names + 1] = house.name
		if lowest then
			listed = true
			local prices = ("%s: cheapest %s, market %s"):format(house.name, ns.PlainMoney(lowest), ns.PlainMoney(market))
			full[#full + 1] = ("%s, %s listed."):format(prices, count(units))
			short[#short + 1] = prices .. "."
		else
			full[#full + 1] = house.name .. ": none listed."
			short[#short + 1] = full[#full]
		end
	end
	local ending = (" (Prices from %s %s"):format(ns.Age(now - data.takenAt), CREDIT)
	if not listed then return ("%s isn't listed at %s.%s"):format(link, join(names), ending) end
	-- A long name with prices in gold at both houses can be too much for one message. The number listed goes first, then the link.
	local answer = link .. " " .. table.concat(full, " ") .. ending
	if #answer > MOST_BYTES then answer = link .. " " .. table.concat(short, " ") .. ending end
	if #answer > MOST_BYTES then answer = link:match("%[.-%]") .. " " .. table.concat(short, " ") .. ending end
	return answer
end

-- Decides who answers. In guild and party chat, the copies of the addon agree on one through hidden messages. "game" is everything it
-- needs from outside: now, after, random, me, takenAt, on, answer, tell (a hidden message) and say.
function ns.NewAnswers(game)
	local open, claims = {}, {} -- by question: the ones not answered yet, and the last claim from someone else
	local askedAt, answeredAt = {}, {} -- by person, and by chat and item

	local function forgetOld(now)
		for key, claim in pairs(claims) do if now - claim.at > GIVE_UP then claims[key] = nil end end
		for person, at in pairs(askedAt) do if now - at >= PERSON_EVERY then askedAt[person] = nil end end
		for place, at in pairs(answeredAt) do if now - at >= ITEM_EVERY then answeredAt[place] = nil end end
		for key, question in pairs(open) do if now - question.at > GIVE_UP then open[key] = nil end end
	end

	-- Newer prices go first. The random part makes it unlikely that two claim at the same moment.
	local function turn()
		local hours = math.floor(math.max(0, game.age()) / 3600)
		return 0.2 + 0.2 * math.min(hours, 5) + 0.2 * game.random()
	end

	local function beats(claim)
		local mine, me = game.takenAt(), game.me()
		return claim.takenAt > mine or (claim.takenAt == mine and claim.from < me)
	end

	local function answer(question)
		open[question.key] = nil
		local text = game.on(question.chat) and game.answer(question)
		if not text then return end
		answeredAt[question.place] = game.now()
		game.say(question.chat, text, question.from)
	end

	local function try(question)
		local now = game.now()
		if open[question.key] ~= question then return end
		if now - question.at > GIVE_UP then open[question.key] = nil; return end
		local claim = claims[question.key]
		local left = claim and claim.at + ANSWER_BY - now or 0
		if left > 0 then
			game.after(left + turn(), function() try(question) end)
			return
		end
		-- Without a claim that arrives, two could answer. So whoever can't send one leaves it to the others.
		if not game.on(question.chat) or not game.tell(question.chat, table.concat({ VERSION, game.takenAt(), game.me(), question.key }, ";")) then
			open[question.key] = nil
			return
		end
		question.mine = true
		game.after(CONTEST, function() if question.mine and open[question.key] == question then answer(question) end end)
	end

	local answers = {}

	-- Something said in guild chat, party chat or a whisper. "person" is the same on every PC, and "from" is where a whisper goes back to.
	function answers.Heard(chat, text, person, from)
		if not game.on(chat) then return end
		local now = game.now()
		forgetOld(now)
		if text:sub(-#CREDIT) == CREDIT then
			for key, question in pairs(open) do
				if question.chat == chat and text:find(question.name, 1, true) then
					open[key], answeredAt[question.place] = nil, now
				end
			end
			local item, variant = ns.FromLink(text)
			if item then answeredAt[chat .. ":" .. item .. ":" .. variant] = now end
			return
		end
		local link, item, variant = ns.PriceQuestion(text)
		if not link or askedAt[person] then return end
		local place = chat .. ":" .. item .. ":" .. variant
		local question = { chat = chat, link = link, name = link:match("%[.-%]"), item = item, variant = variant, from = from, at = now,
			place = place, key = person .. ":" .. item .. ":" .. variant }
		if chat ~= "WHISPER" then
			if answeredAt[place] then return end
			for _, other in pairs(open) do if other.place == place then return end end
		end
		if not game.answer(question) then return end
		askedAt[person] = now
		if chat == "WHISPER" then
			game.say(chat, game.answer(question), from)
		else
			open[question.key] = question
			game.after(turn(), function() try(question) end)
		end
	end

	-- A hidden message from another copy, or this one's own coming back.
	function answers.Told(text)
		local version, takenAt, from, key = text:match("^(%d+);(%d+);([^;]+);(.+)$")
		if version ~= VERSION or from == game.me() then return end
		local claim = { takenAt = tonumber(takenAt), from = from, at = game.now() }
		claims[key] = claim
		local question = open[key]
		if question and question.mine and beats(claim) then
			question.mine = false
			game.after(ANSWER_BY + turn(), function() try(question) end)
		end
	end

	return answers
end

-- From here on, the game itself.
local CHATS = { CHAT_MSG_GUILD = "GUILD", CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY", CHAT_MSG_WHISPER = "WHISPER" }
ns.CHAT_EVENTS = { "CHAT_MSG_GUILD", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_ADDON" }

local answers

-- The game can stop addons from sending chat for a while. Only that keeps the addon quiet, not where you are or whether you're fighting.
local function locked()
	return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() or false
end

-- It can also hide what is said from addons, and trying to read it is an error.
local function hidden(...)
	for i = 1, issecretvalue and select("#", ...) or 0 do
		if issecretvalue((select(i, ...))) then return true end
	end
	return false
end

function ns.StartChat()
	C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
	answers = ns.NewAnswers({
		now = GetTime,
		after = C_Timer.After,
		random = math.random,
		me = ns.Character,
		takenAt = function() return KleptoMarketData.takenAt end,
		age = function() return GetServerTime() - KleptoMarketData.takenAt end,
		on = function(chat) return KleptoMarketDB.chat[chat] == true and not locked() end,
		answer = function(question) return ns.PriceAnswer(KleptoMarketData, question.link, question.item, question.variant, GetServerTime()) end,
		tell = function(chat, text) return C_ChatInfo.SendAddonMessage(PREFIX, text, chat) == Enum.SendAddonMessageResult.Success end,
		say = function(chat, text, to)
			if type(to) == "number" then C_BattleNet.SendWhisper(to, text); return end -- a Battle.net friend
			C_ChatInfo.SendChatMessage(text, chat, nil, chat == "WHISPER" and to or nil)
		end,
	})
end

-- Whether it was a chat event.
function ns.ChatEvent(event, ...)
	if event == "CHAT_MSG_ADDON" then
		local prefix, text = ...
		if not hidden(prefix, text) and prefix == PREFIX then answers.Told(text) end
		return true
	end
	if event == "CHAT_MSG_BN_WHISPER" then
		local text, friend = ..., (select(13, ...))
		if hidden(text, friend) or type(friend) ~= "number" or BNIsSelf(friend) then return true end
		answers.Heard("WHISPER", text, "friend " .. friend, friend)
		return true
	end
	local chat = CHATS[event]
	if not chat then return false end
	local text, from, _, _, _, flag, _, _, _, _, _, person = ...
	if hidden(text, from, flag, person) or not person or flag == "GM" or flag == "DEV" then return true end
	answers.Heard(chat, text, person, from)
	return true
end
