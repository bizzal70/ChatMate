local addonName, ns = ...

-- The copy window (a chat tab as plain text to copy), the web link box, and
-- the small "Copy" button by the chat window. All three are ChatMate's own
-- frames: nothing is added to or written onto the game's chat windows. The
-- button is only placed next to the main chat window (anchored to it).

local ACCENT_R, ACCENT_G, ACCENT_B = 0.40, 0.78, 1.00
ns.ACCENT = { ACCENT_R, ACCENT_G, ACCENT_B }

--------------------------------------------------------------------------
-- Drawing helpers (plain colours, no texture files), shared with Options.
--------------------------------------------------------------------------

function ns.Fill(frame, r, g, b, a)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

function ns.Outline(frame, alpha)
    local function Edge(point1, point2, isVertical)
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, alpha)
        edge:SetPoint(point1)
        edge:SetPoint(point2)
        if isVertical then edge:SetWidth(1) else edge:SetHeight(1) end
    end
    Edge("TOPLEFT", "TOPRIGHT", false)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", false)
    Edge("TOPLEFT", "BOTTOMLEFT", true)
    Edge("TOPRIGHT", "BOTTOMRIGHT", true)
end

-- A one-line tip under the mouse, or as the controller's cursor arrives.
function ns.ShowTip(owner)
    if not owner.tip then return end
    if not ns.PadHints.Own(owner, "ANCHOR_RIGHT") then return end
    GameTooltip:AddLine(owner.tipTitle or "ChatMate")
    GameTooltip:AddLine(owner.tip, 1, 1, 1, true)
    GameTooltip:Show()
end
function ns.HideTip(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

-- A flat button with centred text.
function ns.TextButton(parent, width, height, text, onClick, tipTitle, tip)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    ns.Fill(button, 1, 1, 1, 0.06)
    ns.Outline(button, 0.35)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER")
    label:SetText(text)
    button.label = label
    button.tipTitle, button.tip = tipTitle, tip
    button:SetScript("OnEnter", ns.ShowTip)
    button:SetScript("OnLeave", ns.HideTip)
    button:SetScript("OnClick", function(self) ns.Try("button", onClick, self) end)
    return button
end

-- A movable window drawn in the suite's style, closed by Escape, its X and
-- the controller's B. `pointKey`: where its place is saved.
local function Window(name, width, height, title, pointKey)
    local window = CreateFrame("Frame", name, UIParent)
    window:SetSize(width, height)
    local saved = ns.db and ns.db[pointKey]
    if type(saved) == "table" and saved[1] then
        window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        window:SetPoint("CENTER")
    end
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        if ns.db then ns.db[pointKey] = { point, relativePoint, x, y } end
    end)
    window:Hide()
    ns.Fill(window, 0.05, 0.05, 0.06, 0.97)
    ns.Outline(window, 0.55)
    tinsert(UISpecialFrames, name)
    ns.CloseWithPadB(window, name)

    local heading = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 14, -12)
    heading:SetText(title)
    window.heading = heading

    local close = CreateFrame("Button", nil, window)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", -2, -2)
    local closeHover = close:CreateTexture(nil, "HIGHLIGHT")
    closeHover:SetAllPoints()
    closeHover:SetColorTexture(0.9, 0.2, 0.2, 0.45)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close:SetScript("OnClick", function() window:Hide() end)
    window.close = close
    return window
end

--------------------------------------------------------------------------
-- Which chat tab: the one you're looking at
--------------------------------------------------------------------------

local function IdOf(frame)
    local id = frame and frame.GetID and frame:GetID()
    if type(id) == "number" and not ns.Secret(id) and id > 0 then return id end
end

-- The chat tab you last clicked or are looking at, or the main one.
function ns.CopySourceId()
    for _, frame in ipairs({ SELECTED_CHAT_FRAME, SELECTED_DOCK_FRAME, DEFAULT_CHAT_FRAME }) do
        local id = IdOf(frame)
        if id and ns.ChatWindowUsable(id) and frame:IsVisible() then return id end
    end
    return 1
end

-- The usable chat tabs, in order, for "Next tab".
local function UsableIds()
    local ids = {}
    local constants = Constants and Constants.ChatFrameConstants
    for id = 1, (constants and constants.MaxChatWindows) or NUM_CHAT_WINDOWS or 10 do
        if ns.ChatWindowUsable(id) then ids[#ids + 1] = id end
    end
    return ids
end

-- A tab's last lines as plain text: the text, how many lines, how many the
-- game kept hidden.
function ns.CopyText(id, max)
    local frame = ns.ChatWindowUsable(id)
    if not frame then return "", 0, 0 end
    local lines, hidden = ns.CollectLines(frame, max or ns.COPY_LINES, { forCopy = true })
    local plain = {}
    for _, line in ipairs(lines) do
        local text = ns.PlainText(line.t)
        if text then plain[#plain + 1] = text end
    end
    return table.concat(plain, "\n"), #plain, hidden
end

--------------------------------------------------------------------------
-- The copy window
--------------------------------------------------------------------------

local copy, copyId, copyText

-- The edit box shows "|" codes as codes: a "|" in the text is doubled so it
-- shows as itself.
local function ForEditBox(text)
    return (text:gsub("|", "||"))
end

local function FillCopy(id)
    copyId = id
    local text, count, hidden = ns.CopyText(id)
    copyText = ForEditBox(text)
    copy.box:SetText(copyText)
    local name = ns.ChatWindowName(id, ns.ChatWindowUsable(id))
    copy.heading:SetText(("Copy chat: %s"):format(name))
    local info
    if count == 0 then
        info = "This tab has no chat to copy yet."
    else
        info = ("The last %d line%s. "):format(count, count == 1 and "" or "s")
            .. (ns.PadHints.PadUI() and "Reading them works here, but copying takes a keyboard: a controller has no Ctrl+C."
            or "Select some and press Ctrl+C, or Select all first.")
    end
    if hidden > 0 then
        info = info .. (" %d line%s the game keeps hidden (in a fight or instance) %s left out."):format(hidden,
            hidden == 1 and "" or "s", hidden == 1 and "is" or "are")
    end
    copy.info:SetText(info)
    copy.nextTab:SetShown(#UsableIds() > 1)
    -- The newest lines are at the bottom: start there.
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            ns.Try("copy scroll", function()
                copy.scroll:SetVerticalScroll(copy.scroll:GetVerticalScrollRange() or 0)
            end)
        end)
    end
end

local function SelectAll()
    copy.box:SetFocus()
    copy.box:HighlightText()
end

local function CreateCopy()
    copy = Window(addonName .. "Copy", 640, 440, "Copy chat", "copyPoint")
    local info = copy:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", 14, -38)
    info:SetPoint("RIGHT", -40, 0)
    info:SetJustifyH("LEFT")
    copy.info = info

    local selectAll = ns.TextButton(copy, 110, 24, "Select all", SelectAll,
        "Select all", "Selects every line, ready for Ctrl+C.")
    selectAll:SetPoint("TOPLEFT", 14, -62)
    copy.selectAll = selectAll
    local nextTab = ns.TextButton(copy, 110, 24, "Next tab", function()
        local ids, nextId = UsableIds(), nil
        for index, id in ipairs(ids) do
            if id == copyId then nextId = ids[index % #ids + 1] end
        end
        FillCopy(nextId or ids[1] or 1)
    end, "Next tab", "Shows the next chat tab's lines instead.")
    nextTab:SetPoint("LEFT", selectAll, "RIGHT", 8, 0)
    copy.nextTab = nextTab

    local scroll = CreateFrame("ScrollFrame", addonName .. "CopyScroll", copy, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -94)
    scroll:SetPoint("BOTTOMRIGHT", -32, 12)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    box:SetWidth(590)
    box:SetScript("OnEscapePressed", function() copy:Hide() end)
    -- Read only: typing puts the chat back as it was.
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput and copyText then self:SetText(copyText) end
    end)
    scroll:SetScrollChild(box)
    copy.scroll, copy.box = scroll, box
    if ns.DPad and ns.DPad.Go then ns.Try("pad go", ns.DPad.Go, selectAll, 1) end
end

-- Opens the copy window on a tab (the one you're looking at by default).
function ns.ShowCopy(id)
    if not copy then CreateCopy() end
    FillCopy(id or ns.CopySourceId())
    copy:Show()
end

function ns.CopyShown()
    return copy and copy:IsShown() or false
end

--------------------------------------------------------------------------
-- The web link box
--------------------------------------------------------------------------

local urlBox, currentURL

local function CreateURLBox()
    urlBox = Window(addonName .. "URL", 460, 112, "Web link", "urlPoint")
    local how = urlBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    how:SetPoint("TOPLEFT", 14, -38)
    how:SetPoint("RIGHT", -14, 0)
    how:SetJustifyH("LEFT")
    urlBox.how = how
    local back = CreateFrame("Frame", nil, urlBox)
    back:SetPoint("TOPLEFT", 14, -68)
    back:SetPoint("BOTTOMRIGHT", -14, 14)
    ns.Fill(back, 0, 0, 0, 0.5)
    ns.Outline(back, 0.35)
    local edit = CreateFrame("EditBox", nil, back)
    edit:SetPoint("TOPLEFT", 6, -2)
    edit:SetPoint("BOTTOMRIGHT", -6, 2)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal or GameFontHighlight)
    edit:SetScript("OnEscapePressed", function() urlBox:Hide() end)
    edit:SetScript("OnEnterPressed", function() urlBox:Hide() end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and currentURL then
            self:SetText(currentURL)
            self:HighlightText()
        end
    end)
    urlBox.edit = edit
end

function ns.ShowURL(url)
    if type(url) ~= "string" or url == "" then return end
    if not urlBox then CreateURLBox() end
    currentURL = url
    urlBox.edit:SetText(ForEditBox(url))
    -- With a controller the address isn't chosen by itself: that would
    -- bring up the on-screen keyboard over it.
    local pad = ns.PadHints.PadUI()
    urlBox.how:SetText("The game can't open web pages. " .. (pad
        and "Copying the address takes a keyboard: a controller has no Ctrl+C. You can type it into your phone instead."
        or "Press Ctrl+C to copy the address, then paste it into your web browser."))
    urlBox:Show()
    if pad then return end
    urlBox.edit:SetFocus()
    urlBox.edit:HighlightText()
end

function ns.URLShown()
    return urlBox and urlBox:IsShown() or false
end

--------------------------------------------------------------------------
-- The "Copy" button by the main chat window
--------------------------------------------------------------------------

local copyButton

local function CreateCopyButton()
    local chat = DEFAULT_CHAT_FRAME or ChatFrame1
    if not chat then return end
    copyButton = CreateFrame("Button", addonName .. "CopyButton", UIParent)
    copyButton:SetSize(40, 16)
    -- Just above the chat window's top right corner, clear of the tabs on
    -- the left. Anchored to it, so it moves with it.
    copyButton:SetPoint("BOTTOMRIGHT", chat, "TOPRIGHT", 0, 4)
    copyButton:SetFrameStrata("MEDIUM")
    ns.Fill(copyButton, 0, 0, 0, 0.45)
    ns.Outline(copyButton, 0.35)
    local label = copyButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("CENTER")
    label:SetText("Copy")
    copyButton:SetAlpha(0.45)
    copyButton.tipTitle = "Copy chat"
    copyButton.tip = "Opens this chat tab's last lines as text you can copy (Ctrl+C). Turn this button off in /chatmate."
    copyButton:SetScript("OnEnter", function(self) self:SetAlpha(1); ns.ShowTip(self) end)
    copyButton:SetScript("OnLeave", function(self) self:SetAlpha(0.45); ns.HideTip(self) end)
    copyButton:SetScript("OnClick", function() ns.Try("copy", ns.ShowCopy) end)
end

-- Shows or hides the button as the setting says.
function ns.UpdateCopyButton()
    if not ns.db then return end
    if ns.db.copyButton and not copyButton then CreateCopyButton() end
    if copyButton then copyButton:SetShown(ns.db.copyButton and true or false) end
end

function ns.CopyButtonShown()
    return copyButton and copyButton:IsShown() or false
end
