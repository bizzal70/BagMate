local addonName, ns = ...

-- BagMate: a bank window of its own, in place of the game's. This file
-- holds the settings, the shared look and the slash command.

local DEFAULTS = {
    enabled = true,
    -- The window (House.lua); its size: "auto", "compact" or "roomy".
    house = true,
    houseSize = "auto",
    -- Close the bags the game opens with its window.
    hideBags = true,
    -- The bags in one tidy window, grouped by kind (HouseBags.lua).
    bags = true,
    -- Past the banker's chat, straight to the bank.
    skipBanker = true,
}
ns.ISSUES = "github.com/bizzal70/BagMate/issues"

function ns.Print(message)
    print("|cffd9a066BagMate|r: " .. tostring(message))
end

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end
ns.Usable = Usable

-- 12345 copper -> "1g 23s 45c".
function ns.Money(copper)
    copper = math.floor(math.abs(copper or 0) + 0.5)
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "g" end
    if silver > 0 then parts[#parts + 1] = silver .. "s" end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. "c" end
    return table.concat(parts, " ")
end

-- Money with the game's coin pictures where it offers them.
function ns.MoneyText(copper)
    local coins = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString
    if coins then
        local ok, text = pcall(coins, math.floor(copper + 0.5))
        if ok and Usable(text) and type(text) == "string" then return text end
    end
    return ns.Money(copper)
end

-- "3 stacks", "1 stack".
function ns.Plural(count, word)
    return ("%d %s%s"):format(count, word, count == 1 and "" or "s")
end

-- "5 min ago".
function ns.Ago(stamp)
    local seconds = math.max(0, time() - (tonumber(stamp) or 0))
    if seconds < 90 then return "just now" end
    if seconds < 5400 then return ("%d min ago"):format(seconds / 60) end
    if seconds < 172800 then return ("%d h ago"):format(seconds / 3600) end
    return ("%d days ago"):format(seconds / 86400)
end

-- How long is left, from a number of days.
function ns.Left(days)
    if days >= 1 then return ns.Plural(math.floor(days), "day") end
    if days * 24 >= 1 then return ns.Plural(math.floor(days * 24), "hour") end
    return ("%d min"):format(math.max(0, math.floor(days * 1440)))
end

----------------------------------------------------------------------------
-- The look shared with the author's other addons
----------------------------------------------------------------------------

local ACCENT_R, ACCENT_G, ACCENT_B = 0.85, 0.63, 0.40

function ns.Fill(frame, r, g, b, a, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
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

-- A label's drawn width, or nil when the game can't say yet.
function ns.TextWidth(label)
    local ok, width = pcall(label.GetStringWidth, label)
    return ok and type(width) == "number" and width > 0 and width or nil
end

-- Another bank addon takes over the same window: stay out of its way.
function ns.OtherBankAddon()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not loaded then return nil end
    for _, name in ipairs({ "Bagnon", "Baganator", "BetterBags", "ArkInventory", "AdiBags", "BagSmith", "LiteBag" }) do
        local ok, yes = pcall(loaded, name)
        if ok and yes then return name end
    end
end

function ns.Active()
    return ns.db ~= nil and ns.db.enabled and not ns.OtherBankAddon()
end

-- The controller's B button (PAD2) closes a small window of BagMate's (the
-- error-copy window, which the shared ErrorLog.lua hands here), as Escape
-- and its X do: while the window is shown, B presses an invisible button
-- that hides it, and gets its usual job back once the window hides. When a
-- fight starts B is handed back at once, and borrowed again after it.
-- (The bank window has its own B, in House.lua.)
local padWindows = {}
local inFight, lootOpen = false, false
local function PadApply(window)
    if not (SetOverrideBindingClick and ClearOverrideBindings) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    ClearOverrideBindings(window)
    -- While the loot window is open B is the loot window's (closing it), as
    -- in AltGlance and GatherLog; it is borrowed again once looting ends.
    if window:IsShown() and not inFight and not lootOpen then
        SetOverrideBindingClick(window, true, "PAD2", window.padCloseName)
    end
end

local padFrame = CreateFrame("Frame")
padFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        -- The last moment the game allows a change: B goes back now, even
        -- with a window still open.
        inFight = true
        for _, window in ipairs(padWindows) do
            if ClearOverrideBindings then pcall(ClearOverrideBindings, window) end
        end
    elseif event == "LOOT_OPENED" or event == "LOOT_CLOSED" then
        lootOpen = event == "LOOT_OPENED"
        for _, window in ipairs(padWindows) do ns.Try("PadApply", PadApply, window) end
    else
        inFight = false
        for _, window in ipairs(padWindows) do ns.Try("PadApply", PadApply, window) end
    end
end)
pcall(padFrame.RegisterEvent, padFrame, "PLAYER_REGEN_DISABLED")
pcall(padFrame.RegisterEvent, padFrame, "PLAYER_REGEN_ENABLED")
pcall(padFrame.RegisterEvent, padFrame, "LOOT_OPENED")
pcall(padFrame.RegisterEvent, padFrame, "LOOT_CLOSED")

-- window: the frame; name: its global name.
function ns.CloseWithPadB(window, name)
    if not window or type(name) ~= "string" or window.padCloseName then return end
    -- Never placed on screen, and not clickable with the mouse.
    window.padCloseName = name .. "PadClose"
    local close = CreateFrame("Button", window.padCloseName, UIParent)
    close:EnableMouse(false)
    close:SetScript("OnClick", function() window:Hide() end)
    window.padClose = close
    padWindows[#padWindows + 1] = window
    window:HookScript("OnShow", function(self) ns.Try("PadApply", PadApply, self) end)
    window:HookScript("OnHide", function(self) ns.Try("PadApply", PadApply, self) end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        local newInstall = BagMateDB == nil
        BagMateDB = BagMateDB or {}
        ns.db = BagMateDB
        ns.db.debugLog, ns.db.debugState = nil, nil   -- left by the test versions
        for key, value in pairs(DEFAULTS) do
            if ns.db[key] == nil then ns.db[key] = value end
        end
        if ns.db.welcomed == nil then ns.db.welcomed = not newInstall end
        -- The window's tips (PadHints.lua): by themselves for a new player only.
        if type(ns.db.firstTips) ~= "table" then ns.db.firstTips = { on = newInstall, seen = {} } end
        if type(ns.db.firstTips.seen) ~= "table" then ns.db.firstTips.seen = {} end
    elseif event == "PLAYER_LOGIN" then
        if not ns.db.welcomed then
            ns.db.welcomed = true
            ns.Print("A clean bank window opens at the bank. Type /bagmate for settings.")
        end
    end
end)

SLASH_BAGMATE1 = "/bagmate"
SlashCmdList.BAGMATE = function(message)
    local command = (message or ""):lower():match("^%s*(%S*)")
    if command == "" or command == "options" then
        ns.OpenOptions()
    elseif command == "on" or command == "off" then
        -- On and off are all of BagMate (its bank window, its bags window and
        -- the banker skip); "window" is only the bank window. Each says so.
        ns.db.enabled = command == "on"
        if ns.db.enabled then
            ns.Print("On: BagMate is back, with your settings as they were (/bagmate for them)."
                .. (ns.db.house == false and " Its bank window is off: /bagmate window turns it on." or ""))
        else
            ns.Print("Off: all of BagMate is off. The game's own bank window and bags, and the banker's chat as usual, until /bagmate on.")
        end
        if ns.bankOpen then ns.H.UseGame(not (ns.db.enabled and ns.db.house ~= false)) end
        if ns.H.ApplyBags then ns.Try("ApplyBags", ns.H.ApplyBags) end
    elseif command == "window" then
        ns.db.house = ns.db.house == false
        ns.Print((ns.db.house and "BagMate's bank window opens at the bank, in place of the game's."
                or "The game's own bank window opens at the bank. BagMate's bags window stays as it is.")
            .. (ns.db.enabled and "" or " BagMate is off, though: /bagmate on."))
        if ns.bankOpen then ns.H.UseGame(not (ns.db.enabled and ns.db.house ~= false)) end
    elseif command == "debug" then
        local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version") or "?"
        ns.Print(("version %s; %s; AltGlance %s; JunkMate %s; other bank addon %s; characters on this side %d."):format(tostring(version),
            ns.db.enabled and "on" or "off", type(AltGlanceDB) == "table" and "yes" or "no",
            ns.JunkMate() and "yes" or "no", tostring(ns.OtherBankAddon() or "none"), #ns.Characters()))
        ns.Print(ns.H.Info())
        for _, entry in ipairs(type(ns.db.blocked) == "table" and ns.db.blocked or {}) do
            ns.Print("blocked: " .. table.concat({ tostring(entry[1]), tostring(entry[2]), tostring(entry[3]), tostring(entry[4]) }, ", "))
        end
    else
        ns.Print("/bagmate - settings")
        ns.Print("/bagmate off - all of BagMate off: the game's own bank window and bags, and the banker's chat (/bagmate on brings it back)")
        ns.Print("/bagmate window - only the bank window: BagMate's or the game's, switching each time")
        ns.Print("/bagmate debug - version and key facts, for a bug report at " .. ns.ISSUES)
    end
end

function BagMate_OnAddonCompartmentClick()
    ns.OpenOptions()
end
