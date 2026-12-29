local addonName, ns = ...

-- A button on the game's Settings page that closes the Settings window and
-- then does `after`. It presses the Settings window's own Close button as a
-- secure click, so the close is the player's own, as if they had pressed it.
-- Closing it from addon code (HideUIPanel) can leave the controller stuck.
local function CloseSettingsThen(button, after)
    button:RegisterForClicks("AnyUp", "AnyDown")
    local function Arm()
        if InCombatLockdown and InCombatLockdown() then return end
        local close = SettingsPanel and SettingsPanel.CloseButton
        button:SetAttribute("type", close and "click" or nil)
        button:SetAttribute("clickbutton", close)
    end
    Arm()
    button:HookScript("OnShow", Arm)
    local last = -1
    button:SetScript("PostClick", function(...)
        local now = GetTime and GetTime() or 0
        if now - last < 0.3 then return end
        last = now
        after(...)
    end)
end

-- The options window, drawn from plain colours (no texture files).

local window, status
local controls = {}

-- A row that reads its text and tick from the saved settings each time it
-- is refreshed, and changes them when clicked. `tip` is its hover line.
local function CreateRow(parent, y, isCheckbox, getText, isTicked, onClick, tipTitle, tip)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(320, 24)
    row.isCheckbox = isCheckbox
    row.tipTitle, row.tip = tipTitle, tip
    row:SetScript("OnEnter", ns.ShowTip)
    row:SetScript("OnLeave", ns.HideTip)
    row:SetPoint("TOPLEFT", 14, y)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.07)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label = label
    local tick
    if isCheckbox then
        local box = CreateFrame("Frame", nil, row)
        box:SetSize(14, 14)
        box:SetPoint("LEFT", 2, 0)
        ns.Fill(box, 0, 0, 0, 0.5)
        ns.Outline(box, 0.7)
        tick = box:CreateTexture(nil, "ARTWORK")
        tick:SetPoint("TOPLEFT", 3, -3)
        tick:SetPoint("BOTTOMRIGHT", -3, 3)
        tick:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1)
        label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    else
        ns.Fill(row, 1, 1, 1, 0.06)
        ns.Outline(row, 0.35)
        label:SetPoint("CENTER")
    end

    function row.Refresh()
        label:SetText(getText())
        if tick then tick:SetShown(isTicked() and true or false) end
    end
    row:SetScript("OnClick", function()
        ns.Try("option", onClick)
        ns.RefreshOptions()
    end)
    controls[#controls + 1] = row
    return row
end

-- The rows, in order: what they say, and what they change. Kept as data so
-- the tests can check each one.
ns.OPTION_ROWS = {
    { checkbox = true, key = "copyButton", title = "Copy button",
      text = function() return "Copy button by the chat window" end,
      click = function() ns.db.copyButton = not ns.db.copyButton; ns.UpdateCopyButton() end,
      tip = "A small \"Copy\" button above the chat window's top right corner opens the chat as text you can copy. /chatmate copy and the key binding work either way." },
    { checkbox = true, key = "links", title = "Clickable web links",
      text = function() return "Clickable web links" end,
      click = function() ns.db.links = not ns.db.links end,
      tip = "Web addresses in chat (http://, https://, www.) turn blue and clickable. Click one for the address, ready to copy; Shift+click puts it in your chat box. New lines only." },
    { key = "channelNames", title = "Channel names",
      text = function() local mode = ns.ChannelMode(); return ("Channel names: %s %s"):format(mode.label, mode.example) end,
      click = function()
          for index, mode in ipairs(ns.CHANNEL_MODES) do
              if mode.key == ns.ChannelMode().key then
                  ns.db.channelNames = ns.CHANNEL_MODES[index % #ns.CHANNEL_MODES + 1].key
                  return
              end
          end
      end,
      tip = "Short drops the zone from the channel name: [1. General] instead of [1. General - Elwynn Forest]. Off shows the game's own names. New lines only." },
    { key = "timestamps", title = "Timestamps",
      text = function() return "Timestamps: " .. ns.TimestampMode().label end,
      click = function() ns.NextTimestamps() end,
      tip = "The game's own chat timestamps (Options > Social), set from here: Off, 12-hour or 24-hour. Press for the next one." },
    { checkbox = true, key = "history", title = "Keep chat",
      text = function() return "Keep chat after /reload and logging in" end,
      click = function() ns.db.history = not ns.db.history end,
      tip = "The last 100 lines of each chat tab are kept for this character and shown grayed at the top next time, above a line saying so. Lines the game hides in fights are never kept." },
    { checkbox = true, key = "historyWhispers", title = "Keep whispers too",
      text = function() return "Keep whispers too" end,
      click = function() ns.db.historyWhispers = not ns.db.historyWhispers end,
      tip = "Whispers with other characters are kept as well. They stay on this computer, in this character's saved data. Battle.net whispers are never kept." },
}

local function CreateWindow()
    window = CreateFrame("Frame", addonName .. "Options", UIParent)
    window:SetSize(348, 300)
    local saved = ns.db.optionsPoint
    if type(saved) == "table" and saved[1] then
        window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        window:SetPoint("CENTER")
    end
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        ns.db.optionsPoint = { point, relativePoint, x, y }
    end)
    window:Hide()
    ns.Fill(window, 0.05, 0.05, 0.06, 1)
    ns.Outline(window, 0.55)
    -- Lets Escape close the window.
    tinsert(UISpecialFrames, addonName .. "Options")
    ns.CloseWithPadB(_G[addonName .. "Options"], addonName .. "Options")

    local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("ChatMate")
    window.title = title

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
    window.how = ns.HowToButton(window, "How to use", 92, 24)
    window.how:SetPoint("RIGHT", close, "LEFT", -4, 0)
    window.how:SetScript("OnClick", function() ns.ShowHowTo(window) end)

    local y = -46
    for _, spec in ipairs(ns.OPTION_ROWS) do
        local row = CreateRow(window, y, spec.checkbox, spec.text,
            function() return spec.checkbox and ns.db[spec.key] end,
            spec.click, spec.title, spec.tip)
        row.key = spec.key
        y = y - (spec.checkbox and 28 or 32)
    end
    CreateRow(window, y - 6, false,
        function() return "Copy chat now" end, nil,
        function() window:Hide(); ns.ShowCopy() end,
        "Copy chat now", "Opens the chat tab you're looking at as text you can copy.").key = "copyNow"

    -- What was kept last time, so the history row shows what it did.
    status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", 16, y - 44)
    status:SetJustifyH("LEFT")

    -- The controller's cursor doesn't hover: a row's tip comes up as the
    -- cursor arrives on it, and goes as it moves on or the window closes.
    local follow = window.SmartNavigationOnSelect
    local focused
    window.SmartNavigationOnSelect = function(self, button)
        if follow then follow(self, button) end
        if focused and focused ~= button then ns.HideTip(focused) end
        focused = button
        if button and button.tip then ns.Try("pad tip", ns.ShowTip, button) end
    end
    window:HookScript("OnHide", function()
        if focused then ns.HideTip(focused) end
        focused = nil
    end)
end

function ns.StatusText()
    if not ns.db.history then return "Chat is not kept (turned off)." end
    local lines, tabs = ns.HistoryCount()
    if lines == 0 then return "Nothing kept yet: chat is kept when you log out or /reload." end
    return ("Kept last time: %d line%s in %d tab%s."):format(lines, lines == 1 and "" or "s", tabs, tabs == 1 and "" or "s")
end

-- As wide as the longest line needs (a bigger text size, or a handheld's
-- scaling, makes the text wider than the window was made for).
local ROW_WIDTH, WINDOW_WIDTH = 320, 348
function ns.FitOptions()
    if not window then return end
    local widest = ROW_WIDTH
    for _, control in ipairs(controls) do
        local width = tonumber((control.label:GetStringWidth())) or 0
        local needed = control.isCheckbox and (2 + 14 + 8 + width + 10) or (width + 24)
        if needed > widest then widest = math.ceil(needed) end
    end
    if status then
        local width = tonumber((status:GetStringWidth())) or 0
        if width + 4 > widest then widest = math.ceil(width + 4) end
    end
    for _, control in ipairs(controls) do control:SetWidth(widest) end
    -- Wide enough for the title beside How to use as well.
    local titleWidth = tonumber((window.title:GetStringWidth())) or 0
    window:SetWidth(math.ceil(math.max(WINDOW_WIDTH, widest + 28, titleWidth + (tonumber((window.how:GetWidth())) or 92) + 66)))
    return widest
end

function ns.OptionsShown()
    return window and window:IsShown() or false
end

function ns.OptionRows()
    return controls
end

function ns.RefreshOptions()
    if not window then return end
    for _, control in ipairs(controls) do control.Refresh() end
    if status then status:SetText(ns.StatusText()) end
    ns.FitOptions()
end

-- The steps "How to use" shows (HowTo.lua): they follow the settings, and
-- whether a controller is used.
ns.HOWTO = {
    title = "How to use ChatMate",
    back = "To open ChatMate's options: the game's Options > AddOns > ChatMate, or type /chatmate. How to use is at the top.",
    steps = function()
        local steps, db, pad = {}, ns.db, ns.PadHints.PadUI()
        local function Step(icon, head, text)
            steps[#steps + 1] = { icon = "Interface\\Icons\\" .. icon, head = head, text = text }
        end
        if db.links then
            Step("INV_Misc_Note_01", "Click a web link",
                "A small box opens with the address. Press Ctrl+C, then paste it into your web browser.")
        end
        Step("INV_Misc_Note_06", "Copy your chat", (pad or not db.copyButton)
            and "Press Copy chat now in ChatMate's options, then Select all. Copying it takes a keyboard: press Ctrl+C."
            or "Press Copy above the chat window, then Select all and Ctrl+C.")
        if db.history then
            Step("INV_Misc_Book_09", "Your chat stays",
                "After /reload or logging in, the last 100 lines of each chat tab are still there, in gray.")
        end
        Step("INV_Misc_PocketWatch_01", "Want the time in front of each line?",
            "Press Timestamps in ChatMate's options.")
        return steps
    end,
}

function ns.ToggleOptions()
    if not window then CreateWindow() end
    if window:IsShown() then
        window:Hide()
    elseif not ns.HowToFirst(window) then
        ns.RefreshOptions()
        window:Show()
        -- Again once the text has been drawn and measured.
        if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Try("FitOptions", ns.FitOptions) end) end
    end
end

-- Listed in the game's own Options > AddOns, with a button that opens this
-- window: that's where many players look first.
local function RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ChatMate")
    local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    text:SetWidth(520)
    text:SetJustifyH("LEFT")
    text:SetText("Chat helpers: copy chat as text, clickable web links, shorter channel names, timestamps, and chat that is still there after a /reload or logging in.")
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate,SecureActionButtonTemplate")
    open:SetSize(220, 26)
    -- A secure button can't be anchored to a line of text (the game refuses
    -- and the page is never listed): to the page, just below the text.
    open:SetPoint("TOPLEFT", text:GetParent(), "TOPLEFT", 16, -58 - math.max(15, text.GetStringHeight and tonumber((text:GetStringHeight())) or 30))
    open:SetText("Open ChatMate's options")
    CloseSettingsThen(open, function()
        ns.ToggleOptions()
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, "ChatMate")
    Settings.RegisterAddOnCategory(category)
end
ns.Try("RegisterSettings", RegisterSettings)
