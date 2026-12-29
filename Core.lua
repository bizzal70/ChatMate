local addonName, ns = ...

-- ChatMate: small helpers for the game's own chat window.
--   * Copy chat: the tab you're looking at as plain text, to copy (Copy.lua).
--   * Web links in chat become clickable, opening the address ready to copy.
--   * Shorter channel names: "[1. General - Elwynn Forest]" -> "[1. General]".
--   * Timestamps: one row that sets the game's own timestamp setting.
--   * Chat kept across /reload and logging in (History.lua).
--
-- How it stays out of the game's way:
--   * Lines are changed only through the game's own message filters
--     (ChatFrameUtil.AddMessageEventFilter), never by replacing a chat
--     window's AddMessage, and nothing is ever written onto the game's frames.
--   * Forever can hide chat text from addons (secret values, as in fights or
--     instances). A hidden message is never compared, joined or kept: it is
--     passed through untouched. The game itself already skips addon filters
--     for those; ChatMate checks again (ns.Secret) in case that changes.

local defaults = {
    copyButton = true,       -- the small "Copy" button on the chat window
    links = true,            -- web addresses in chat become clickable
    channelNames = "short",  -- "off" or "short"
    history = true,          -- keep chat across /reload and logging in
    historyWhispers = true,  -- whispers too (your characters' only, never Battle.net)
}

ns.COPY_LINES = 200          -- lines the copy window shows
ns.KEEP_LINES = 100          -- lines kept per chat tab for next time

function ns.Print(msg)
    print("|cff66c7ffChatMate|r: " .. tostring(msg))
end

-- True when the game hides this value from addons. Such a value can't be
-- compared, joined or kept, so the caller leaves it alone.
function ns.Secret(value)
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, value)
        return not ok or secret and true or false
    end
    return false
end

--------------------------------------------------------------------------
-- Web links
--------------------------------------------------------------------------

-- Characters that end a sentence rather than an address: "see www.x.com."
local TRAILING = { ["."] = true, [","] = true, [";"] = true, [":"] = true, ["!"] = true,
    ["?"] = true, ["'"] = true, ['"'] = true }

local function Count(text, char)
    local n = 0
    for _ in text:gmatch("%" .. char) do n = n + 1 end
    return n
end

-- An address found in plain text, with sentence punctuation taken off the
-- end. A closing bracket stays only when the address opened one itself
-- ("en.wikipedia.org/wiki/Hogger_(NPC)").
local function Trim(url)
    while #url > 0 do
        local last = url:sub(-1)
        if TRAILING[last] then
            url = url:sub(1, -2)
        elseif last == ")" and Count(url, ")") > Count(url, "(") then
            url = url:sub(1, -2)
        elseif last == "]" and Count(url, "]") > Count(url, "[") then
            url = url:sub(1, -2)
        else
            break
        end
    end
    return url
end

-- Every web address in `text`: a list of { start, stop, url }. Addresses
-- start with http://, https:// or www. (any case) and run to the next space.
-- A "|" ends one too: the game's text codes start with it.
function ns.FindURLs(text)
    local found = {}
    if type(text) ~= "string" or ns.Secret(text) then return found end
    local lower = text:lower()
    local pos = 1
    while pos <= #text do
        local httpAt = lower:find("https?://", pos)
        local wwwAt = lower:find("www%.", pos)
        -- "www." only counts at the start of a word (not inside "xwww.").
        while wwwAt and wwwAt > 1 and lower:sub(wwwAt - 1, wwwAt - 1):find("[%w%.%-/@]") do
            wwwAt = lower:find("www%.", wwwAt + 1)
        end
        local start = httpAt
        if wwwAt and (not start or wwwAt < start) then start = wwwAt end
        if not start then break end
        local stop = text:find("[%s|\001]", start)
        stop = (stop or #text + 1) - 1
        local url = Trim(text:sub(start, stop))
        local bare = url:lower():gsub("^https?://", ""):gsub("^www%.", "")
        -- Something after the start, with a dot or a slash in it: an address,
        -- not just "http://" or "www." on its own.
        if #bare > 0 and (url:lower():find("^https?://.") or bare:find("%.%w")) then
            found[#found + 1] = { start, start + #url - 1, url }
            pos = start + #url
        else
            pos = start + 1
        end
    end
    return found
end

-- The link the chat window shows for an address. "addon:" links are the
-- client's own way for addon links (LinkTypes.AddOn): clicking one fires
-- the "SetItemRef" event for addons and nothing else happens.
local LINK_PREFIX = "addon:" .. addonName .. ":url:"
ns.LINK_PREFIX = LINK_PREFIX
function ns.URLLink(url)
    return "|cff66c7ff|H" .. LINK_PREFIX .. url .. "|h" .. url .. "|h|r"
end

-- The address in one of ChatMate's links, or nil.
function ns.URLFromLink(link)
    if type(link) ~= "string" or ns.Secret(link) then return nil end
    if link:sub(1, #LINK_PREFIX) ~= LINK_PREFIX then return nil end
    local url = link:sub(#LINK_PREFIX + 1)
    return url ~= "" and url or nil
end

-- `text` with every web address made a clickable link. Links already in the
-- line (items, players, other addons' links) are left exactly as they are.
function ns.LinkifyURLs(text)
    if type(text) ~= "string" or ns.Secret(text) then return text end
    if not (text:lower():find("http", 1, true) or text:lower():find("www.", 1, true)) then return text end
    -- Set existing links aside so nothing inside them is touched.
    local kept = {}
    local work = text:gsub("|H.-|h.-|h", function(link)
        kept[#kept + 1] = link
        return "\001" .. #kept .. "\002"
    end)
    local urls = ns.FindURLs(work)
    if #urls == 0 then return text end
    local parts, last = {}, 1
    for _, found in ipairs(urls) do
        parts[#parts + 1] = work:sub(last, found[1] - 1)
        parts[#parts + 1] = ns.URLLink(found[3])
        last = found[2] + 1
    end
    parts[#parts + 1] = work:sub(last)
    work = table.concat(parts)
    return (work:gsub("\001(%d+)\002", function(n) return kept[tonumber(n)] end))
end

--------------------------------------------------------------------------
-- Channel names
--------------------------------------------------------------------------

ns.CHANNEL_MODES = {
    { key = "short", label = "Short", example = "[1. General]" },
    { key = "off", label = "Off", example = "[1. General - Elwynn Forest]" },
}

function ns.ChannelMode()
    for _, mode in ipairs(ns.CHANNEL_MODES) do
        if ns.db and mode.key == ns.db.channelNames then return mode end
    end
    return ns.CHANNEL_MODES[1]
end

-- "1. General - Elwynn Forest" -> "1. General" (Short). A name with no zone
-- part (a custom channel, "4. LookingForGroup") stays as it is.
function ns.ShortChannel(name, mode)
    if type(name) ~= "string" or ns.Secret(name) then return name end
    if mode ~= "short" then return name end
    local short = name:match("^(%d+%.%s*.-)%s+%-%s+.+$")
    return short or name
end

-- The game matches a line to a channel the chat tab has joined ("General",
-- "LocalDefense"...) by the channel's number or name, and only when the
-- line's channel name is longer than that channel's. So the short name must
-- be longer than the joined channel it belongs to, or the tab drops the
-- line. The other joined channels don't matter (0.1.1 and before compared
-- with all of them, and "1. General" is shorter than "LocalDefense").
-- zoneID and base are the event's own (arg7, arg9): the zone channel's
-- number, and the name without the "1. ".
function ns.SafeChannelName(chatFrame, original, short, zoneID, base)
    if short == original then return original end
    local list = type(chatFrame) == "table" and rawget(chatFrame, "channelList")
    local zones = type(chatFrame) == "table" and rawget(chatFrame, "zoneChannelList")
    if type(list) ~= "table" then return short end
    if ns.Secret(zoneID) or type(zoneID) ~= "number" then zoneID = 0 end
    if ns.Secret(base) or type(base) ~= "string" then base = original:gsub("^%d+%.%s*", "") end
    for index, value in pairs(list) do
        if type(value) == "string" and not ns.Secret(value) and #short <= #value then
            local zone = type(zones) == "table" and zones[index] or nil
            local same = zoneID > 0 and not ns.Secret(zone) and zone == zoneID
            if same or value:upper() == base:upper() then return original end
        end
    end
    return short
end

--------------------------------------------------------------------------
-- The chat filter: one function for every chat event it watches.
--------------------------------------------------------------------------

ns.FILTER_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
}

-- The game calls this for each chat tab a line goes to, with the event's
-- own values. Returning false alone leaves the line as it was; false plus
-- values replaces them.
function ns.Filter(chatFrame, event, message, ...)
    local db = ns.db
    if not db then return false end
    if ns.Secret(message) then return false end
    local count = select("#", ...)
    local rest = { ... }
    local changed = false
    if db.links and type(message) == "string" then
        local linked = ns.LinkifyURLs(message)
        if linked ~= message then message, changed = linked, true end
    end
    -- rest[3] is the channel's name ("1. General - Elwynn Forest").
    if event == "CHAT_MSG_CHANNEL" and db.channelNames ~= "off" then
        local channel = rest[3]
        if type(channel) == "string" and not ns.Secret(channel) then
            local short = ns.SafeChannelName(chatFrame, channel, ns.ShortChannel(channel, db.channelNames), rest[6], rest[8])
            if short ~= channel then rest[3], changed = short, true end
        end
    end
    if not changed then return false end
    return false, message, unpack(rest, 1, count)
end

-- The game's filter list, with the older name as a fall-back.
local function AddFilter(event, fn)
    if ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
        ChatFrameUtil.AddMessageEventFilter(event, fn)
    elseif ChatFrame_AddMessageEventFilter then
        ChatFrame_AddMessageEventFilter(event, fn)
    end
end
-- A filter that fails leaves the line as it was (and notes the error).
local function Pass(ok, ...)
    if not ok then return false end
    return ...
end
local function SafeFilter(...)
    return Pass(ns.Try("chat filter", ns.Filter, ...))
end
for _, event in ipairs(ns.FILTER_EVENTS) do
    ns.Try("AddFilter", AddFilter, event, SafeFilter)
end

--------------------------------------------------------------------------
-- Clicking a web link
--------------------------------------------------------------------------

-- The game sends every click on an "addon:" link to the "SetItemRef" event.
-- A click opens a small box with the address selected, ready to copy (the
-- game can't open a web browser). Shift+click puts it in the chat box.
function ns.OnLinkClicked(link, text, button)
    local url = ns.URLFromLink(link)
    if not url then return false end
    if IsModifiedClick and IsModifiedClick("CHATLINK") then
        local insert = (ChatFrameUtil and ChatFrameUtil.TryInsertChatLink) or ChatEdit_InsertLink
        if insert and insert(url) then return true end
    end
    if ns.ShowURL then ns.ShowURL(url) end
    return true
end
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("SetItemRef", function(_, link, text, button)
        ns.Try("link click", ns.OnLinkClicked, link, text, button)
    end, ns)
end

--------------------------------------------------------------------------
-- Timestamps: the game's own setting (Options > Social > Chat Timestamps),
-- the cvar "showTimestamps". ChatMate offers three of its choices here so
-- it's set in one place; the game keeps doing the work.
--------------------------------------------------------------------------

function ns.TimestampModes()
    return {
        { key = "off", value = "none", label = "Off" },
        { key = "12h", value = TIMESTAMP_FORMAT_HHMM_AMPM or "%I:%M %p ", label = "12-hour (3:27 PM)" },
        { key = "24h", value = TIMESTAMP_FORMAT_HHMM_24HR or "%H:%M ", label = "24-hour (15:27)" },
    }
end

local function GetCVarValue(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
    if GetCVar then return GetCVar(name) end
end

-- The game's timestamp setting now: one of the modes above, or "other" for
-- another of the game's own formats (with seconds, say).
function ns.TimestampMode()
    local value = GetCVarValue("showTimestamps")
    if value == nil or value == "" then value = "none" end
    for _, mode in ipairs(ns.TimestampModes()) do
        if mode.value == value then return mode end
    end
    return { key = "other", value = value, label = "the game's own (" .. tostring(value):gsub("%%", ""):gsub("%s+$", "") .. ")" }
end

function ns.SetTimestamps(key)
    for _, mode in ipairs(ns.TimestampModes()) do
        if mode.key == key then
            if C_CVar and C_CVar.SetCVar then
                C_CVar.SetCVar("showTimestamps", mode.value)
            elseif SetCVar then
                SetCVar("showTimestamps", mode.value)
            end
            return mode
        end
    end
end

function ns.NextTimestamps()
    local modes, current = ns.TimestampModes(), ns.TimestampMode().key
    for index, mode in ipairs(modes) do
        if mode.key == current then return ns.SetTimestamps(modes[index % #modes + 1].key) end
    end
    return ns.SetTimestamps("off")
end

--------------------------------------------------------------------------
-- Plain text, for the copy window
--------------------------------------------------------------------------

-- A chat line as plain words: colours, icons and pictures taken out, links
-- shown as their names ("[Linen Cloth]") and web links as the address.
function ns.PlainText(text)
    if type(text) ~= "string" or ns.Secret(text) then return nil end
    text = text:gsub("||", "\001")                   -- a typed "|" (the game doubles it)
    text = text:gsub("|H.-|h(.-)|h", "%1")           -- links: their names
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")       -- colours
    text = text:gsub("|cn[^:|]*:", "")               -- named colours
    text = text:gsub("|r", "")
    text = text:gsub("|T.-|t", "")                   -- icons
    text = text:gsub("|A.-|a", "")                   -- atlas pictures
    text = text:gsub("|K.-|k", "(friend)")           -- Battle.net names the game keeps hidden
    text = text:gsub("|n", " ")
    text = text:gsub("\001", "|")
    return text
end

--------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------

SLASH_CHATMATE1 = "/chatmate"
-- "/cm" too, unless another addon already uses it.
local cmFree = true
for key, value in pairs(_G) do
    if type(key) == "string" and key:find("^SLASH_") and type(value) == "string" and value:lower() == "/cm" then
        cmFree = false
        break
    end
end
if cmFree then SLASH_CHATMATE2 = "/cm" end

function ns.Help()
    local cmd = cmFree and "/cm" or "/chatmate"
    ns.Print("/chatmate - open the options")
    ns.Print(cmd .. " copy - this chat tab as text you can copy (Ctrl+C)")
    ns.Print(cmd .. " help - this list")
end

SlashCmdList.CHATMATE = function(msg)
    local command = (msg or ""):lower():match("^%s*(%S*)")
    if command == "" or command == "options" then
        ns.ToggleOptions()
    elseif command == "how" or command == "howto" then
        ns.ShowHowTo(ns.OptionsShown() and ChatMateOptions or nil)
    elseif command == "copy" then
        ns.ShowCopy()
    elseif command == "help" or command == "?" then
        ns.Help()
    else
        ns.Print(("Unknown command \"%s\". The commands:"):format(command))
        ns.Help()
    end
end

-- Entry in the minimap's addon list.
function ChatMate_OnAddonCompartmentClick()
    ns.ToggleOptions()
end

-- Key bindings (Key Bindings > AddOns > ChatMate).
BINDING_HEADER_CHATMATE = "ChatMate"
BINDING_NAME_CHATMATE_COPY = "Copy chat (this tab as text)"
BINDING_NAME_CHATMATE_OPTIONS = "Open ChatMate's options"
function ChatMate_Copy() ns.ShowCopy() end
function ChatMate_ToggleOptions() ns.ToggleOptions() end

--------------------------------------------------------------------------
-- Start-up
--------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, loaded)
    if event == "PLAYER_LOGIN" then
        if ns.db and not ns.db.welcomed then
            ns.db.welcomed = true
            ns.Print("On: web links in chat are clickable, channel names are shorter, and chat is kept when you /reload. "
                .. (cmFree and "/cm copy" or "/chatmate copy") .. " copies chat; /chatmate for options.")
        end
        if ns.UpdateCopyButton then ns.Try("copy button", ns.UpdateCopyButton) end
        return
    end
    if loaded ~= addonName then return end
    if type(ChatMateDB) ~= "table" then ChatMateDB = { howToDue = true } end    -- "How to use", once (HowTo.lua)
    for key, value in pairs(defaults) do
        if ChatMateDB[key] == nil then ChatMateDB[key] = value end
    end
    if ChatMateDB.channelNames ~= "off" and ChatMateDB.channelNames ~= "short" then ChatMateDB.channelNames = "short" end
    ns.db = ChatMateDB
    ChatMateCharDB = type(ChatMateCharDB) == "table" and ChatMateCharDB or {}
    ns.charDB = ChatMateCharDB
    self:UnregisterEvent("ADDON_LOADED")
end)
