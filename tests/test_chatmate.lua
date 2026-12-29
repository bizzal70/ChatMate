-- ChatMate's tests: run by tests/run.py in real Lua 5.1 against wow_stub.lua.

local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end

--------------------------------------------------------------------------
-- The parts of the game ChatMate talks to.
--------------------------------------------------------------------------

-- Values the game hides from addons, by value (tests mark some strings).
SECRETS = {}
issecretvalue = function(value) return SECRETS[value] == true end

-- The game's message filters: event -> list of functions.
FILTERS = {}
ChatFrameUtil = {
    AddMessageEventFilter = function(event, fn)
        FILTERS[event] = FILTERS[event] or {}
        table.insert(FILTERS[event], fn)
    end,
    TryInsertChatLink = function(text) INSERTED = text; return true end,
}

CALLBACKS = {}
EventRegistry = {
    RegisterCallback = function(_, event, fn, owner)
        CALLBACKS[event] = function(...) return fn(owner, ...) end
    end,
}

CVARS = { showTimestamps = "none" }
C_CVar.GetCVar = function(name) if name == "rotateMinimap" then return ROTATE_MINIMAP end return CVARS[name] end
C_CVar.SetCVar = function(name, value) CVARS[name] = value end
TIMESTAMP_FORMAT_HHMM_AMPM = "%I:%M %p "
TIMESTAMP_FORMAT_HHMM_24HR = "%H:%M "

MODIFIED = false
IsModifiedClick = function() return MODIFIED end

-- Chat tabs: a list of lines oldest first, each { text, r, g, b, extra... }
-- with the extra values the game keeps (the 8th value is the event).
NUM_CHAT_WINDOWS = 4
local function ChatFrame(id, name)
    local frame = { lines = {}, id = id, name = "ChatFrame" .. id, visible = true, channelList = {} }
    function frame:GetID() return self.id end
    function frame:GetName() return self.name end
    function frame:IsVisible() return self.visible end
    function frame:IsShown() return self.visible end
    function frame:GetNumMessages() return #self.lines end
    function frame:GetMessageInfo(index)
        local line = self.lines[index]
        if line then return unpack(line, 1, 10) end
    end
    function frame:AddMessage(...) table.insert(self.lines, { ... }) end
    function frame:BackFillMessage(...) table.insert(self.lines, 1, { ... }) end
    _G[frame.name] = frame
    _G[frame.name .. "Tab"] = { GetText = function() return name end }
    return frame
end
local chat1, chat2, chat3 = ChatFrame(1, "General"), ChatFrame(2, "Combat Log"), ChatFrame(3, "Trade")
local chat4 = ChatFrame(4, "Unused")
DEFAULT_CHAT_FRAME, SELECTED_CHAT_FRAME, SELECTED_DOCK_FRAME = chat1, chat1, chat1
IsCombatLog = function(frame) return frame == ChatFrame2 end
WINDOW_INFO = { { "General", true, true }, { "Combat Log", false, true }, { "Trade", false, true }, { "", false, false } }
FCF_GetChatWindowInfo = function(id)
    local info = WINDOW_INFO[id]
    return info[1], 14, 0, 0, 0, 1, info[2], false, info[3], false
end

local ns = LoadAddon(ADDON_DIR, "ChatMate")

--------------------------------------------------------------------------
-- Loading
--------------------------------------------------------------------------

Fire("ADDON_LOADED", "SomeOtherAddon")
check(ChatMateDB == nil, "another addon loading does not set it up")
Fire("ADDON_LOADED", "ChatMate")
check(ns.db == ChatMateDB and ns.charDB == ChatMateCharDB, "saved settings and this character's saved data are set up")
check(ns.db.copyButton and ns.db.links and ns.db.channelNames == "short" and ns.db.history and ns.db.historyWhispers,
    "every feature starts on, channel names Short")
Fire("PLAYER_LOGIN")
check(PRINTED[#PRINTED]:find("/chatmate for options", 1, true), "a welcome line says what it does, once")
local printedBefore = #PRINTED
Fire("PLAYER_LOGIN")
check(#PRINTED == printedBefore, "and not again")

for _, event in ipairs(ns.FILTER_EVENTS) do
    check(FILTERS[event] and #FILTERS[event] == 1, "a chat filter is registered for " .. event)
end

--------------------------------------------------------------------------
-- Web links
--------------------------------------------------------------------------

local function urls(text)
    local list = {}
    for _, found in ipairs(ns.FindURLs(text)) do list[#list + 1] = found[3] end
    return list
end
local u = urls("see https://www.wowhead.com/forever/guide.")
check(#u == 1 and u[1] == "https://www.wowhead.com/forever/guide", "a full address is found, the sentence's full stop left off")
u = urls("(www.example.com/page), then http://foo.org!")
check(#u == 2 and u[1] == "www.example.com/page" and u[2] == "http://foo.org", "brackets and commas around addresses are left off, two in a line")
u = urls("wiki: https://en.wikipedia.org/wiki/Hogger_(NPC)")
check(u[1] == "https://en.wikipedia.org/wiki/Hogger_(NPC)", "a bracket the address opened itself stays")
u = urls("look at HTTPS://Example.COM/X?y=1&z=2;")
check(u[1] == "HTTPS://Example.COM/X?y=1&z=2", "any case, with its query, the semicolon after it left off")
check(#urls("xwww.foo.com and http:// and www. and nothing") == 0, "www. inside a word, or a bare http:// or www., is no address")
u = urls("https://www.a.com/x")
check(#u == 1, "an https://www. address counts once")
check(#urls("plain chat, no links") == 0, "a line with no address has none")

local item = "|cff9d9d9d|Hitem:2589::::::::1:::::::|h[Linen Cloth]|h|r"
local linked = ns.LinkifyURLs("wts " .. item .. " see www.shop.com now")
check(linked:find(item, 1, true), "an item link in the line is left exactly as it was")
check(linked:find("|Haddon:ChatMate:url:www.shop.com|hwww.shop.com|h", 1, true), "the address becomes a clickable addon link")
check(ns.LinkifyURLs("nothing here") == "nothing here", "a line with no address is returned as it was")
SECRETS["secret www.x.com"] = true
check(ns.LinkifyURLs("secret www.x.com") == "secret www.x.com", "a hidden (secret) line is handed back untouched")

check(ns.URLFromLink("addon:ChatMate:url:https://x.com:8080/a") == "https://x.com:8080/a", "the address comes back out of the link, colons and all")
check(ns.URLFromLink("addon:OtherAddon:thing") == nil and ns.URLFromLink("item:2589") == nil, "other links are not ChatMate's")

CALLBACKS.SetItemRef("addon:ChatMate:url:https://wowhead.com/forever", "x", "LeftButton")
check(ns.URLShown() and ChatMateURL.edit.__text == "https://wowhead.com/forever", "clicking a web link opens the box with the address in it")
ChatMateURL:Hide()
MODIFIED = true
CALLBACKS.SetItemRef("addon:ChatMate:url:https://a.b/c", "x", "LeftButton")
MODIFIED = false
check(INSERTED == "https://a.b/c" and not ns.URLShown(), "Shift+click puts the address in the chat box instead")
CALLBACKS.SetItemRef("addon:Other:url:https://a.b", "x", "LeftButton")
check(not ns.URLShown(), "another addon's link is left to that addon")

--------------------------------------------------------------------------
-- Channel names
--------------------------------------------------------------------------

check(ns.ShortChannel("1. General - Elwynn Forest", "short") == "1. General", "Short drops the zone from General")
check(ns.ShortChannel("2. Trade - City", "short") == "2. Trade", "and from Trade")
check(ns.ShortChannel("5. MyGuildAlts", "short") == "5. MyGuildAlts", "a custom channel without a zone stays as it is")
check(ns.ShortChannel("1. General - Elwynn Forest", "off") == "1. General - Elwynn Forest", "Off leaves the game's own name")
chat1.channelList = { "General", "Trade", "LocalDefense", "LookingForGroup" }
chat1.zoneChannelList = { 1, 2, 22, 26 }
check(ns.SafeChannelName(chat1, "1. General - Elwynn Forest", "1. General") == "1. General", "the short name is used, however long the other joined channels' names are")
check(ns.SafeChannelName(chat1, "1. General - Elwynn Forest", "1. General", 1, "General - Elwynn Forest") == "1. General", "also with the event's own channel number and name")
check(ns.SafeChannelName({ channelList = { "Allgemeine Dinge" }, zoneChannelList = { 1 } }, "1. General - Elwynn Forest", "1. General", 1, "General - Elwynn Forest") == "1. General - Elwynn Forest",
    "a channel matched by its number with a longer name keeps the game's own")
chat3.channelList = { "General - Elwynn Forest" }
check(ns.SafeChannelName(chat3, "1. General - Elwynn Forest", "1. General") == "1. General - Elwynn Forest",
    "otherwise the game's own name stays, so the tab never drops the line")

-- The filter as the game calls it: (chatFrame, event, arg1 ... arg14).
local function run(frame, event, ...)
    return ns.Filter(frame, event, ...)
end
local function pack(...) return { n = select("#", ...), ... } end
local r = pack(run(chat1, "CHAT_MSG_CHANNEL", "lfg www.x.com", "Bob", "Common", "1. General - Elwynn Forest", "Bob", "", 1, 1, "General", 0, 77, "guid", nil, false))
check(r[1] == false and r[2]:find("|Haddon:ChatMate:url:www.x.com", 1, true), "a channel line keeps showing, its address made a link")
check(r[5] == "1. General" and r[3] == "Bob" and r[4] == "Common" and r[12] == 77 and r[13] == "guid" and r.n == 15,
    "the channel name is shortened, every other value handed back in place (gaps and all)")
r = pack(run(chat1, "CHAT_MSG_SAY", "hello there", "Bob"))
check(r.n == 1 and r[1] == false, "a line with nothing to change is left to the game as it was")
SECRETS["hidden words"] = true
r = pack(run(chat1, "CHAT_MSG_CHANNEL", "hidden words", "Bob", "Common", "1. General - Elwynn Forest"))
check(r.n == 1 and r[1] == false, "a secret line is passed through untouched (not even its channel name)")
SECRETS["1. General - Hidden"] = true
r = pack(run(chat1, "CHAT_MSG_CHANNEL", "hi", "Bob", "Common", "1. General - Hidden"))
check(r.n == 1 and r[1] == false, "a secret channel name is left alone too")
ns.db.links = false
r = pack(run(chat1, "CHAT_MSG_SAY", "www.x.com", "Bob"))
check(r.n == 1 and r[1] == false, "with web links off, addresses stay plain")
ns.db.links = true
ns.db.channelNames = "off"
r = pack(run(chat1, "CHAT_MSG_CHANNEL", "hi", "Bob", "Common", "1. General - Elwynn Forest"))
check(r.n == 1, "with channel names off, the game's own name stays")
ns.db.channelNames = "short"
-- The filter as registered goes through the error net and still answers.
r = pack(FILTERS.CHAT_MSG_CHANNEL[1](chat1, "CHAT_MSG_CHANNEL", "hi", "Bob", "Common", "1. General - Elwynn Forest"))
check(r[1] == false and r[5] == "1. General", "the registered filter gives the same answer")
local realFilter = ns.Filter
ns.Filter = function() error("boom") end
r = pack(FILTERS.CHAT_MSG_SAY[1](chat1, "CHAT_MSG_SAY", "hi"))
ns.Filter = realFilter
check(r.n == 1 and r[1] == false and ChatMateDB.errorLog and #ChatMateDB.errorLog == 1, "a filter error leaves the line alone and is noted")
ChatMateDB.errorLog = nil

--------------------------------------------------------------------------
-- Plain text for copying
--------------------------------------------------------------------------

check(ns.PlainText("|cffff0000Red|r words") == "Red words", "color codes are taken out")
check(ns.PlainText("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t pull") == " pull", "icons are taken out")
check(ns.PlainText("[2. Trade] |Hplayer:Bob-Realm:12|h[Bob]|h: wts " .. item) == "[2. Trade] [Bob]: wts [Linen Cloth]",
    "links show as their names")
check(ns.PlainText(ns.URLLink("https://x.com/a")) == "https://x.com/a", "web links show as the plain address")
check(ns.PlainText("a || b") == "a | b", "a typed | is kept as one")
check(ns.PlainText("|cnNORMAL_FONT_COLOR:Named|r color") == "Named color", "named colors are taken out")
check(ns.PlainText("|A:atlas-name:14:14|a ready") == " ready", "atlas pictures are taken out")
SECRETS["shh"] = true
check(ns.PlainText("shh") == nil, "a secret line gives no text at all")

--------------------------------------------------------------------------
-- Timestamps: the game's own setting
--------------------------------------------------------------------------

check(ns.TimestampMode().key == "off", "timestamps start as the game has them (off)")
ns.SetTimestamps("24h")
check(CVARS.showTimestamps == "%H:%M " and ns.TimestampMode().key == "24h", "24-hour sets the game's showTimestamps to its own 24-hour format")
ns.SetTimestamps("12h")
check(CVARS.showTimestamps == "%I:%M %p " and ns.TimestampMode().label:find("12", 1, true), "12-hour sets the game's AM/PM format")
ns.NextTimestamps()
check(CVARS.showTimestamps == "%H:%M ", "pressing goes on to the next (24-hour)")
ns.NextTimestamps()
check(CVARS.showTimestamps == "none", "then off")
CVARS.showTimestamps = "%H:%M:%S "
check(ns.TimestampMode().key == "other" and ns.TimestampMode().label:find("H:M:S", 1, true), "another of the game's formats is shown as the game's own")
ns.NextTimestamps()
check(CVARS.showTimestamps == "none", "and pressing from there turns them off")

--------------------------------------------------------------------------
-- Chat kept across /reload
--------------------------------------------------------------------------

-- 150 lines in General: the first 40 old, then whispers, a Battle.net
-- whisper and a hidden line among the newest.
for i = 1, 150 do
    local event = "CHAT_MSG_SAY"
    if i == 140 then event = "CHAT_MSG_WHISPER" end
    if i == 141 then event = "CHAT_MSG_BN_WHISPER" end
    chat1:AddMessage("|cffffffffline " .. i .. "|r", 1, 1, 1, 1, nil, nil, event, {})
end
SECRETS["the hidden one"] = true
chat1:AddMessage("the hidden one", 1, 1, 1, 1, nil, nil, "CHAT_MSG_SAY", {})
chat2:AddMessage("combat log line")
chat3:AddMessage("wts stuff", 1, 1, 1, 1, nil, nil, "CHAT_MSG_CHANNEL", {})
chat4:AddMessage("not in use")

Fire("PLAYER_LOGOUT")
local history = ChatMateCharDB.history
check(history and history[1] and #history[1].lines == 100, "100 lines of a tab are kept")
check(history[1].lines[100].t == "|cffffffffline 150|r" and history[1].name == "General", "up to the newest, with the tab's name")
local found = {}
for _, line in ipairs(history[1].lines) do found[line.t] = line end
check(not found["the hidden one"], "a hidden line is never kept")
check(not found["|cffffffffline 141|r"], "a Battle.net whisper is never kept")
check(found["|cffffffffline 140|r"] and found["|cffffffffline 140|r"].w, "a whisper is kept, marked as one")
check(not history[2], "the combat log tab is left alone")
check(history[3] and history[3].lines[1].t == "wts stuff", "every tab in use is kept")
check(not history[4], "a tab not in use is skipped")

ns.db.historyWhispers = false
ns.SaveHistory()
found = {}
for _, line in ipairs(ChatMateCharDB.history[1].lines) do found[line.t] = true end
check(not found["|cffffffffline 140|r"], "with whispers off, whispers aren't kept")
ns.db.historyWhispers = true
ns.SaveHistory()

-- A /reload: the tabs start empty but for a line the game added first.
chat1.lines, chat3.lines = {}, {}
chat1:AddMessage("Welcome back", 1, 1, 0)
local lines, tabs = ns.HistoryCount()
check(lines == 101 and tabs == 2, "the options can say what was kept (101 lines in 2 tabs)")
Fire("PLAYER_ENTERING_WORLD", false, true)
for _, fn in ipairs(AFTERS) do fn() end
AFTERS = {}
check(#chat1.lines == 102, "after a reload the kept lines are back, with a divider")
check(chat1.lines[1][1] == "line 50" and chat1.lines[1][2] == 0.55, "at the top, oldest first, grayed and without their colors")
check(chat1.lines[100][1] == "line 150" and chat1.lines[101][1]:find("earlier chat above", 1, true), "the newest just above the divider")
check(chat1.lines[102][1] == "Welcome back", "and the new chat below it")
check(chat1.lines[1][8] == ns.MARK_EARLIER and chat1.lines[101][8] == ns.MARK_DIVIDER, "kept lines carry ChatMate's mark")
check(chat3.lines[1][1] == "wts stuff", "each tab gets its own lines back")
Fire("PLAYER_ENTERING_WORLD", false, true)
for _, fn in ipairs(AFTERS) do fn() end
AFTERS = {}
check(#chat1.lines == 102, "only once a session")

-- The next logout keeps the earlier lines again, but never the divider.
chat1:AddMessage("new line", 1, 1, 1, 1, nil, nil, "CHAT_MSG_SAY", {})
ns.SaveHistory()
history = ChatMateCharDB.history[1].lines
local dividers = 0
for _, line in ipairs(history) do if line.t:find("earlier chat above", 1, true) then dividers = dividers + 1 end end
check(#history == 100 and dividers == 0 and history[100].t == "new line", "a later save keeps the newest 100, without the divider")
local whisperKept = false
for _, line in ipairs(history) do if line.t == "line 140" then whisperKept = line.w end end
check(whisperKept, "an earlier whisper stays marked as a whisper")

ns.db.history = false
Fire("PLAYER_LOGOUT")
check(ChatMateCharDB.history == nil, "with keeping turned off, nothing is kept (and what was is let go)")
ns.db.history = true

--------------------------------------------------------------------------
-- The copy window
--------------------------------------------------------------------------

chat1.lines = {}
chat1:AddMessage("|cff40ff40[Guild] |Hplayer:Ann:1|h[Ann]|h: grats on " .. item .. "|r")
chat1:AddMessage("see " .. ns.URLLink("https://x.com/a||b"))
SECRETS["boss whispers"] = true
chat1:AddMessage("boss whispers")
local text, count, hidden = ns.CopyText(1)
check(text == "[Guild] [Ann]: grats on [Linen Cloth]\nsee https://x.com/a|b" and count == 2 and hidden == 1,
    "the copy text is plain, one line each, hidden lines left out and counted")
SlashCmdList.CHATMATE("copy")
check(ns.CopyShown() and ChatMateCopy.box.__text == "[Guild] [Ann]: grats on [Linen Cloth]\nsee https://x.com/a||b",
    "/chatmate copy opens the window with the text (a | doubled so the box shows it)")
check(ChatMateCopy.heading.__text == "Copy chat: General", "the title names the tab")
check(ChatMateCopy.info.__text:find("1 line the game keeps hidden", 1, true), "it says a hidden line was left out")
ChatMateCopy.box.__scripts.OnTextChanged(ChatMateCopy.box, true)
check(ChatMateCopy.box.__text:find("^%[Guild%]"), "typing in it puts the text back (it's read only)")
ChatMateCopy.nextTab.__scripts.OnClick(ChatMateCopy.nextTab)
check(ChatMateCopy.heading.__text == "Copy chat: Trade", "Next tab moves to the next tab in use (skipping the combat log)")
ChatMateCopy:Hide()
SELECTED_CHAT_FRAME = chat3
SlashCmdList.CHATMATE("copy")
check(ChatMateCopy.heading.__text == "Copy chat: Trade", "it opens on the tab you're looking at")
SELECTED_CHAT_FRAME = chat1
ChatMateCopy:Hide()
SELECTED_CHAT_FRAME = chat2
SlashCmdList.CHATMATE("copy")
check(ChatMateCopy.heading.__text == "Copy chat: General", "not the combat log: then the main tab")
SELECTED_CHAT_FRAME = chat1
ChatMateCopy:Hide()
chat3.lines = {}
ns.ShowCopy(3)
check(ChatMateCopy.info.__text:find("no chat to copy yet", 1, true), "an empty tab says so")
ChatMateCopy:Hide()
ChatMate_Copy()
check(ns.CopyShown(), "the key binding opens it too")
ChatMateCopy:Hide()
check(UISpecialFrames[1] and ChatMateCopyPadClose ~= nil, "Escape and the controller's B close it")

check(ns.CopyButtonShown(), "the Copy button by the chat window is shown")
check(ChatMateCopyButton.__point[2] == chat1, "anchored to the main chat window (ChatMate's own frame, beside it)")
ChatMateCopyButton.__scripts.OnClick(ChatMateCopyButton)
check(ns.CopyShown(), "pressing it opens the copy window")
ChatMateCopy:Hide()

--------------------------------------------------------------------------
-- Options
--------------------------------------------------------------------------

-- "How to use": first, once, for a new player (HowTo.lua).
do
    local page
    local function Heads() local all = {} for _, s in ipairs(page.steps) do local t = s.head:GetText() if t and t ~= "" then all[#all + 1] = t end end return table.concat(all, " / ") end
    local function Text(at) return page.steps[at].text:GetText() end
    local function Close() page:Hide(); page.__scripts.OnHide(page) end      -- the game says so when a window closes
    local function Pad(on, run) local old = ns.PadHints.PadUI; ns.PadHints.PadUI = function() return on end; run(); ns.PadHints.PadUI = old end
    check(ns.db.howToDue == true, "how to use: due for a new install")
    Pad(false, function() SlashCmdList.CHATMATE("") end)
    page = ns.howToPage
    check(page and page:IsShown() and not ns.OptionsShown() and not ns.db.howToDue, "how to use: first, before the options")
    check(Heads() == "Click a web link / Copy your chat / Your chat stays / Want the time in front of each line?", "how to use: its steps: " .. Heads())
    Close()
    check(ChatMateOptions:IsShown(), "how to use: Got it goes on to the options")
    local how = ChatMateOptions.how
    local function Press() how.__scripts.OnClick(how) end
    ns.db.links, ns.db.history = false, false
    Pad(true, function() Press(); check(page.steps[1].text:GetText():find("Copy chat now", 1, true), "how to use: with a controller, where to copy") end)
    check(Heads() == "Copy your chat / Want the time in front of each line?", "how to use: only what is switched on")
    ns.db.links, ns.db.history = true, true
    Close()
    SlashCmdList.CHATMATE("")
    check(not ns.OptionsShown() and not page:IsShown(), "how to use: closed, both")
end
SlashCmdList.CHATMATE("")
check(ns.OptionsShown(), "/chatmate opens the options")
local rows = {}
for _, row in ipairs(ns.OptionRows()) do rows[row.key] = row end
check(#ns.OptionRows() == 7, "six settings and a Copy chat now button")
for _, row in ipairs(ns.OptionRows()) do
    check(type(row.tip) == "string" and #row.tip > 20 and row.tipTitle, "the row " .. row.key .. " explains itself")
end
local function press(key) rows[key].__scripts.OnClick(rows[key]) end
press("copyButton")
check(not ns.db.copyButton and not ns.CopyButtonShown(), "unticking Copy button hides it")
press("copyButton")
check(ns.db.copyButton and ns.CopyButtonShown(), "ticking it shows it again")
press("links")
check(not ns.db.links, "Clickable web links can be turned off")
press("links")
check(rows.channelNames.label.__text == "Channel names: Short [1. General]", "the channel row says what Short looks like")
press("channelNames")
check(ns.db.channelNames == "off" and rows.channelNames.label.__text:find("Off", 1, true), "pressing it turns shortening off")
press("channelNames")
check(ns.db.channelNames == "short", "and back to Short")
check(rows.timestamps.label.__text == "Timestamps: Off", "the timestamp row reads the game's setting")
press("timestamps")
check(CVARS.showTimestamps == "%I:%M %p " and rows.timestamps.label.__text:find("12-hour", 1, true), "pressing it sets the game's own timestamps")
press("timestamps"); press("timestamps")
check(CVARS.showTimestamps == "none", "round to off again")
press("history")
check(not ns.db.history and ns.StatusText():find("not kept", 1, true), "Keep chat can be turned off, and the window says so")
press("history")
press("historyWhispers")
check(not ns.db.historyWhispers, "Keep whispers too can be turned off")
press("historyWhispers")
press("copyNow")
check(ns.CopyShown() and not ns.OptionsShown(), "Copy chat now opens the copy window")
ChatMateCopy:Hide()
check(type(ns.FitOptions) == "function" and ns.FitOptions() >= 320, "the window widens to fit its longest line")
ChatMate_ToggleOptions()
check(ns.OptionsShown(), "the options key binding opens it")
ChatMate_ToggleOptions()
ChatMate_OnAddonCompartmentClick()
check(ns.OptionsShown(), "so does the minimap's addon list")
ChatMate_ToggleOptions()

--------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------

check(SLASH_CHATMATE1 == "/chatmate" and SLASH_CHATMATE2 == "/cm", "/chatmate, and /cm as no other addon has it")
local mark = #PRINTED
SlashCmdList.CHATMATE("help")
local helpText = table.concat(PRINTED, "\n", mark + 1)
check(helpText:find("/chatmate - open the options", 1, true) and helpText:find("/cm copy", 1, true) and helpText:find("errors", 1, true),
    "/chatmate help lists the commands, errors included")
mark = #PRINTED
SlashCmdList.CHATMATE("blah")
check(PRINTED[mark + 1]:find("Unknown command", 1, true), "an unknown command says so and lists the commands")
mark = #PRINTED
SlashCmdList.CHATMATE("errors")
check(PRINTED[mark + 1]:find("No errors noted", 1, true), "/chatmate errors goes to the error log")

-- A texture path in Lua needs doubled backslashes; the TOC's single ones are right.
local toc = io.open(ADDON_DIR .. "/ChatMate.toc"):read("*a")
check(toc:find("## Interface: 16001", 1, true) and toc:find("## Version: 0.4.1", 1, true) and toc:find("## X-Curse-Project-ID: 1866741", 1, true), "the TOC is for Forever, version 0.4.1, with its CurseForge project")

-- What a controller can't do is said, with what to do instead.
do
    local was = ns.PadHints.PadUI
    local function Pad(on) ns.PadHints.PadUI = function() return on end end
    ns.ShowURL("https://example.com")
    local url
    for _, f in ipairs(Frames and Frames() or {}) do if f.__name == "ChatMateURL" then url = f end end
    url = url or _G.ChatMateURL
    local chosen = 0
    url.how = url.how
    Pad(true); ns.ShowURL("https://example.com")
    check(url.how:GetText():find("takes a keyboard", 1, true) and url:IsShown(), "controller: a web address says copying takes a keyboard")
    Pad(false); ns.ShowURL("https://example.com")
    check(url.how:GetText():find("Press Ctrl+C", 1, true), "mouse: a web address as before")
    url:Hide()
    Pad(true); ns.ShowErrorCopy()
    local copy, focus = _G.ChatMateErrorCopy, 0
    copy.box.SetFocus = function() focus = focus + 1 end
    ns.ShowErrorCopy()
    check(copy.how:GetText():find("takes a keyboard", 1, true) and copy.how:GetText():find("screenshot", 1, true) and focus == 0,
        "controller: the bug report page says copying takes a keyboard, and doesn't open one over itself")
    Pad(false); ns.ShowErrorCopy()
    check(copy.how:GetText():find("Press Ctrl+C", 1, true) and focus == 1, "mouse: the bug report page as before")
    copy:Hide()
    ns.PadHints.PadUI = was
end
