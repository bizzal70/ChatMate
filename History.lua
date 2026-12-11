local addonName, ns = ...

-- Chat kept across /reload and logging in. When the game closes (logging
-- out, /reload), ChatMate reads the last lines of each chat tab, the same
-- way the game itself does when it moves a whisper to its own tab
-- (GetNumMessages / GetMessageInfo), and keeps them for this character.
-- Next time, they are put back at the top of the same tab, greyed, with a
-- line under them saying they're from before.
--
--   * Lines the game hides from addons (secret values) are never kept.
--   * Whispers are kept when "Keep whispers too" is on; Battle.net whispers
--     never are (they carry the friend's real name, and the game's codes for
--     those names don't last past the session).
--   * The combat log tab is left alone.

-- The game keeps extra values with each line; the 8th is the chat event
-- ("CHAT_MSG_WHISPER"). ChatMate marks the lines it puts back with its own
-- word there, so it knows them again and never repeats its divider.
ns.MARK_EARLIER = "CHATMATE_EARLIER"
ns.MARK_EARLIER_WHISPER = "CHATMATE_EARLIER_WHISPER"
ns.MARK_DIVIDER = "CHATMATE_DIVIDER"

local WHISPERS = { CHAT_MSG_WHISPER = true, CHAT_MSG_WHISPER_INFORM = true, [ns.MARK_EARLIER_WHISPER] = true }
local BNET = { CHAT_MSG_BN_WHISPER = true, CHAT_MSG_BN_WHISPER_INFORM = true,
    CHAT_MSG_BN_INLINE_TOAST_ALERT = true, CHAT_MSG_BN_INLINE_TOAST_BROADCAST = true }

local GREY = 0.55

-- The chat tabs that can be kept: ChatFrame1 to ChatFrame10, the ones in
-- use, not the combat log.
local function MaxWindows()
    local constants = Constants and Constants.ChatFrameConstants
    return (constants and constants.MaxChatWindows) or NUM_CHAT_WINDOWS or 10
end

function ns.ChatWindowUsable(id)
    local frame = _G["ChatFrame" .. id]
    if not frame or type(frame.GetNumMessages) ~= "function" or type(frame.GetMessageInfo) ~= "function" then return nil end
    if IsCombatLog and IsCombatLog(frame) then return nil end
    if id ~= 1 and FCF_GetChatWindowInfo then
        local ok, _, _, _, _, _, _, shown, _, docked = pcall(FCF_GetChatWindowInfo, id)
        if ok and not shown and not docked then return nil end
    end
    return frame
end

-- The tab's name ("General", "Whispers").
function ns.ChatWindowName(id, frame)
    if FCF_GetChatWindowInfo then
        local ok, name = pcall(FCF_GetChatWindowInfo, id)
        if ok and type(name) == "string" and name ~= "" and not ns.Secret(name) then return name end
    end
    local tab = frame and frame.GetName and frame:GetName() and _G[frame:GetName() .. "Tab"]
    local text = tab and tab.GetText and tab:GetText()
    if type(text) == "string" and text ~= "" and not ns.Secret(text) then return text end
    return "Chat " .. id
end

-- A line without its colours, for the greyed earlier lines (links stay
-- clickable).
function ns.Greyed(text)
    if type(text) ~= "string" or ns.Secret(text) then return nil end
    text = text:gsub("||", "\001")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
    return (text:gsub("\001", "||"))
end

-- The last `max` lines of a chat tab, oldest first, as { t = text, w = true
-- for a whisper }, and how many lines among them the game keeps hidden
-- (left out). opts.whispers: keep whispers. opts.forCopy: every line
-- (whispers, Battle.net, dividers) except hidden ones.
function ns.CollectLines(frame, max, opts)
    opts = opts or {}
    local lines, hidden = {}, 0
    local ok, count = pcall(frame.GetNumMessages, frame)
    if not ok or type(count) ~= "number" or ns.Secret(count) then return lines, hidden end
    for index = count, 1, -1 do
        if #lines >= max then break end
        local got, text, _, _, _, _, _, _, event = pcall(frame.GetMessageInfo, frame, index)
        if got and text ~= nil and ns.Secret(text) then
            hidden = hidden + 1
        elseif got and type(text) == "string" then
            if ns.Secret(event) or type(event) ~= "string" then event = nil end
            local whisper = event and WHISPERS[event] or false
            local keep = true
            if not opts.forCopy then
                if event == ns.MARK_DIVIDER then keep = false end
                if event and BNET[event] then keep = false end
                if whisper and not opts.whispers then keep = false end
            end
            if keep then lines[#lines + 1] = { t = text, w = whisper or nil } end
        end
    end
    -- Collected newest first; turn it round.
    local ordered = {}
    for index = #lines, 1, -1 do ordered[#ordered + 1] = lines[index] end
    return ordered, hidden
end

-- Every usable tab's last lines, into this character's saved data.
function ns.SaveHistory()
    local db, charDB = ns.db, ns.charDB
    if not (db and charDB) then return end
    if not db.history then
        charDB.history = nil
        return
    end
    local history = {}
    for id = 1, MaxWindows() do
        local frame = ns.ChatWindowUsable(id)
        if frame then
            local lines = ns.CollectLines(frame, ns.KEEP_LINES, { whispers = db.historyWhispers })
            if #lines > 0 then
                history[id] = { savedAt = time(), name = ns.ChatWindowName(id, frame), lines = lines }
            end
        end
    end
    charDB.history = history
end

-- The divider under the earlier lines.
function ns.DividerText(savedAt)
    local when = type(savedAt) == "number" and date and date("%H:%M", savedAt)
    return ("--- earlier chat above%s ---"):format(when and (" (up to " .. when .. ")") or "")
end

-- Puts the kept lines back at the top of their tabs. Once a session.
local restored = false
function ns.RestoreHistory()
    if restored then return 0 end
    restored = true
    local db, charDB = ns.db, ns.charDB
    if not (db and db.history and charDB and type(charDB.history) == "table") then return 0 end
    local total = 0
    for id, saved in pairs(charDB.history) do
        local frame = type(id) == "number" and ns.ChatWindowUsable(id)
        if frame and type(saved) == "table" and type(saved.lines) == "table" and #saved.lines > 0 then
            local lines = {}
            for _, line in ipairs(saved.lines) do
                if type(line) == "table" and type(line.t) == "string" and (db.historyWhispers or not line.w) then
                    lines[#lines + 1] = line
                end
            end
            while #lines > ns.KEEP_LINES do table.remove(lines, 1) end
            if #lines > 0 then
                local divider = ns.DividerText(saved.savedAt)
                local function Line(line)
                    return ns.Greyed(line.t), GREY, GREY, GREY, nil, nil, nil, line.w and ns.MARK_EARLIER_WHISPER or ns.MARK_EARLIER
                end
                if type(frame.BackFillMessage) == "function" then
                    -- Each goes above everything already there: the divider
                    -- first, then the lines newest to oldest.
                    frame:BackFillMessage(divider, GREY, GREY, GREY, nil, nil, nil, ns.MARK_DIVIDER)
                    for index = #lines, 1, -1 do frame:BackFillMessage(Line(lines[index])) end
                else
                    for _, line in ipairs(lines) do frame:AddMessage(Line(line)) end
                    frame:AddMessage(divider, GREY, GREY, GREY, nil, nil, nil, ns.MARK_DIVIDER)
                end
                total = total + #lines
            end
        end
    end
    return total
end

-- What was kept last time: lines and tabs, for the options.
function ns.HistoryCount()
    local lines, tabs = 0, 0
    local history = ns.charDB and ns.charDB.history
    if type(history) == "table" then
        for _, saved in pairs(history) do
            if type(saved) == "table" and type(saved.lines) == "table" and #saved.lines > 0 then
                tabs = tabs + 1
                lines = lines + #saved.lines
            end
        end
    end
    return lines, tabs
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event, isLogin, isReload)
    if event == "PLAYER_LOGOUT" then
        ns.Try("save chat", ns.SaveHistory)
    elseif isLogin or isReload then
        -- A moment later, once the game has set its chat tabs up.
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() ns.Try("restore chat", ns.RestoreHistory) end)
        else
            ns.Try("restore chat", ns.RestoreHistory)
        end
    end
end)
