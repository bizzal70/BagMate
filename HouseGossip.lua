local _, ns = ...

-- The banker's chat ("I would like to check my deposit box"): never seen when
-- the bank is what it is for. The game's chat window is kept see-through from
-- login, and shown the moment a chat opens that isn't a banker's; with a
-- banker's, its bank choice is made and nothing is ever drawn. With a quest
-- to give or take, or Shift held, the chat shows as usual.

local H = ns.H
local TINY = 0.001
local BANK_ICON = 132050    -- the game's banker chat icon
local WAIT = 2              -- how long the bank may take before the chat is shown after all
local dark, hidden, savedScale, visit, answered = false, false, nil, 0, nil

local function Count(fn)
    local ok, list = pcall(fn)
    return ok and type(list) == "table" and #list or 0
end

local function Words(option)
    return ns.Usable(option.name) and type(option.name) == "string" and option.name:lower() or ""
end

-- The choice that opens the bank, or nil: by its icon, or by its words when
-- it is the only choice (a guard's "The bank" is one of many).
local function Choice()
    local gossip = C_GossipInfo
    if not (gossip and gossip.GetOptions and gossip.SelectOption) then return nil end
    local ok, options = pcall(gossip.GetOptions)
    if not ok or type(options) ~= "table" then return nil end
    if Count(gossip.GetAvailableQuests) > 0 or Count(gossip.GetActiveQuests) > 0 then return nil end
    for _, option in ipairs(options) do
        if type(option) == "table" and option.gossipOptionID then
            if ns.Usable(option.icon) and option.icon == BANK_ICON then return option end
            local words = Words(option)
            if #options == 1 and (words:find("deposit box", 1, true) or words:find("bank", 1, true)) then return option end
        end
    end
end

local function PadManager()
    return H.PadUI() and type(GamepadMode) == "table" and not (InCombatLockdown and InCombatLockdown()) and GamepadMode.FrameControlsManager or nil
end

local function Wanted()
    return GossipFrame and H.Wanted() and ns.db.skipBanker ~= false
end

-- See-through, ready for the next chat.
local function Dark()
    if not Wanted() then return end
    dark = true
    GossipFrame:SetAlpha(0)
end

local function Show()
    if not GossipFrame then return end
    if hidden then hidden = false; GossipFrame:SetScale(savedScale or 1) end
    dark = false
    GossipFrame:SetAlpha(1)
end

local function Hide()
    GossipFrame:SetAlpha(0)
    dark = true
    if not hidden then
        hidden, savedScale = true, GossipFrame:GetScale()
        GossipFrame:SetScale(TINY)
    end
    -- The controller's pointer would show beside the hidden chat.
    local manager = PadManager()
    if manager and manager.FrameHidden then pcall(manager.FrameHidden, manager, GossipFrame) end
end

-- A chat has opened. Returns true when it is a banker's, dealt with here.
function H.BankerChat()
    if answered == GetTime() then return true end
    local shift = IsShiftKeyDown and IsShiftKeyDown()
    local option = Wanted() and not shift and Choice()
    if not option then Show(); return false end
    answered = GetTime()
    visit = visit + 1
    local mine = visit
    Hide()
    if ns.PadNote then pcall(ns.PadNote, "banker skipped") end

    pcall(C_GossipInfo.SelectOption, option.gossipOptionID)
    C_Timer.After(WAIT, function()
        if mine ~= visit or not hidden then return end
        if GossipFrame:IsShown() and not ns.bankOpen then
            Show()
            if ns.PadNote then pcall(ns.PadNote, "banker chat shown after all") end
            local manager = PadManager()
            if manager and manager.FrameShown then pcall(manager.FrameShown, manager, GossipFrame) end
        end
    end)
    return true
end

-- For JunkMate (0.47.7+), which had the same setting: while BagMate is
-- loaded, this tick is the one that counts, so the two can't undo each
-- other. JunkMate follows it, and does the skip itself when BagMate's own
-- window is off.
function BagMate_SkipBanker()
    return ns.db ~= nil and ns.db.skipBanker ~= false
end

-- For JunkMate, which has the same skip: which of the two hears of the chat
-- first is the game's choice, and whichever it is, this one deals with it.
function BagMate_BankerChat()
    if not ns.db then return false end
    local ok, dealt = pcall(H.BankerChat)
    return ok and dealt or false
end

-- Never left invisible: a chat that comes up and isn't a banker's is shown,
-- however it came up (not only through GOSSIP_SHOW). This used to be a
-- check three times a second for the whole session; now it runs only as
-- the chat window opens, a frame later, once GOSSIP_SHOW has had its say.
local watching = false
local function Watch()
    if watching or not (GossipFrame and GossipFrame.HookScript) then return end
    watching = true
    GossipFrame:HookScript("OnShow", function()
        C_Timer.After(0, function()
            if dark and not hidden and GossipFrame:IsShown() then Show() end
        end)
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "GOSSIP_SHOW", "GOSSIP_CLOSED", "BANKFRAME_CLOSED" }) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    -- The game's chat window exists by login; looked for again in case not.
    Watch()
    if event == "PLAYER_LOGIN" then Dark(); return end
    if event == "GOSSIP_SHOW" then
        local ok, dealt = pcall(H.BankerChat)
        if not ok then Show() end
        return
    end
    -- Once it is gone from the screen: as it was, but see-through again.
    C_Timer.After(0, function()
        if not GossipFrame or GossipFrame:IsShown() then return end
        if hidden then hidden = false; GossipFrame:SetScale(savedScale or 1) end
        Dark()
    end)
end)
