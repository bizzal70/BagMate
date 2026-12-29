local addonName, ns = ...

-- Settings, in the game's own Options > AddOns > BagMate: two rows,
-- drawn from plain colours. Everything here can also be set with
-- /bagmate.

local ACCENT_R, ACCENT_G, ACCENT_B = 0.85, 0.63, 0.40
local rows = {}
local category

local function Fill(frame, r, g, b, a)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

-- A row: a tick box (isTicked given) or a button that cycles a choice.
local function Row(parent, y, getText, isTicked, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(420, 26)
    row:SetPoint("TOPLEFT", 16, y)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.07)
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local mark
    if isTicked then
        local box = CreateFrame("Frame", nil, row)
        box:SetSize(14, 14)
        box:SetPoint("LEFT", 2, 0)
        Fill(box, 0, 0, 0, 0.5)
        mark = box:CreateTexture(nil, "ARTWORK")
        mark:SetPoint("TOPLEFT", 3, -3)
        mark:SetPoint("BOTTOMRIGHT", -3, 3)
        mark:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 1)
        label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    else
        Fill(row, 1, 1, 1, 0.06)
        label:SetPoint("LEFT", 8, 0)
    end
    row.label = label
    function row.Refresh()
        label:SetText(getText())
        if mark then mark:SetShown(isTicked() and true or false) end
    end
    row:SetScript("OnClick", function()
        onClick()
        for _, r in ipairs(rows) do r.Refresh() end
    end)
    rows[#rows + 1] = row
    return row
end

local panel = CreateFrame("Frame")
local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("BagMate")
local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
text:SetWidth(520)
text:SetJustifyH("LEFT")
text:SetText("Opens a clean bank window in place of the game's: move things in a press, put materials in all at once, and see what each of your characters keeps in their bank. It never buys anything without the game's own question.")
local note = panel:CreateFontString(nil, "OVERLAY", "GameFontDisable")
note:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -8)
note:SetWidth(520)
note:SetJustifyH("LEFT")

-- With the bank open, these two switch windows now, as /bagmate on, off
-- and window do, not only at the next visit.
local function ApplyNow()
    if ns.bankOpen and ns.H and ns.H.UseGame then
        ns.H.UseGame(not (ns.db.enabled and ns.db.house ~= false))
    end
end
Row(panel, -110, function() return "BagMate on" end,
    function() return ns.db.enabled end,
    function() ns.db.enabled = not ns.db.enabled; ApplyNow() end)
Row(panel, -140, function() return "BagMate's own bank window, in place of the game's" end,
    function() return ns.db.house ~= false end,
    function() ns.db.house = ns.db.house == false; ApplyNow() end)
Row(panel, -170, function() return "Close the bags when that window opens (it lists what is in them)" end,
    function() return ns.db.hideBags ~= false end,
    function() ns.db.hideBags = ns.db.hideBags == false end)
Row(panel, -200, function()
        return "Straight to the bank, without the banker's chat " .. (ns.PadHints.PadUI()
            and "(untick to see it: a controller can't hold Shift)" or "(hold Shift to see it)")
    end,
    function() return ns.db.skipBanker ~= false end,
    function() ns.db.skipBanker = ns.db.skipBanker == false end)
Row(panel, -230, function() return "The bags in one window, grouped by kind (needs the game's Combined Bags)" end,
    function() return ns.db.bags ~= false end,
    function() ns.db.bags = ns.db.bags == false; ns.H.ApplyBags() end)
panel:SetScript("OnShow", function()
    if not ns.db then return end
    local other = ns.OtherBankAddon()
    note:SetText(other and (other .. " is installed, so BagMate is staying out of its way.") or "")
    for _, row in ipairs(rows) do row.Refresh() end
end)

function ns.OptionRows() return rows end

function ns.OpenOptions()
    if category and Settings and Settings.OpenToCategory then
        local id = category.GetID and category:GetID() or category.ID
        if pcall(Settings.OpenToCategory, id) then return end
    end
    -- No settings window to open: say the settings in chat instead.
    ns.Print((ns.db.enabled and "On" or "Off") .. ". Type /bagmate help for the commands.")
end

if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    pcall(function()
        category = Settings.RegisterCanvasLayoutCategory(panel, "BagMate")
        Settings.RegisterAddOnCategory(category)
    end)
end
